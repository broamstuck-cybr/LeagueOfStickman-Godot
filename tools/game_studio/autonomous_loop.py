#!/usr/bin/env python3
"""Crash-proof 24-hour GitHub-bridged autonomous loop for League of Stickman FM.

Runs strictly on verified free OpenCode worker models and local Godot 4.7.2 / Python
checks so studio progress continues uninterrupted even when Gemini/Neon hits quota.
Polls GitHub Issues & PRs from Conductor Meta Muse (muse.ai), verifies PR branches in
isolated worktrees, executes Work Orders, rotates across the 30-role guild roster,
and logs every cycle cleanly to .studio/loop/, SQLite telemetry, and Obsidian.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import os
import shutil
import signal
import subprocess
import sys
import time
import traceback
import tempfile
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from dispatch import _extract_opencode_json_text, estimate_tokens, is_forbidden_model
from github_sync import post_github_comment, sync_github_to_obsidian
from telemetry import (
    export_obsidian_report,
    get_db_path,
    get_repo_root,
    load_config,
    load_env,
    record_run,
    utc_now_iso,
)

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = get_repo_root()
LOOP_DIR = REPO_ROOT / ".studio" / "loop"
REPORTS_DIR = LOOP_DIR / "reports"
PROPOSALS_DIR = LOOP_DIR / "proposals"
STATE_FILE = LOOP_DIR / "state.json"
RUN_LOG_FILE = LOOP_DIR / "run-log.jsonl"
VERIFIED_PRS_FILE = LOOP_DIR / "verified_prs.json"
HANDLED_ISSUES_FILE = LOOP_DIR / "handled_issues.json"
PID_FILE = LOOP_DIR / "daemon.pid"
STOP_FILE = LOOP_DIR / "STOP"

_STOP_REQUESTED = False


def _handle_signal(_signum: int, _frame: Any) -> None:
    global _STOP_REQUESTED
    _STOP_REQUESTED = True


def _ensure_dirs() -> None:
    LOOP_DIR.mkdir(parents=True, exist_ok=True)
    REPORTS_DIR.mkdir(parents=True, exist_ok=True)
    PROPOSALS_DIR.mkdir(parents=True, exist_ok=True)


def _read_json(path: Path, default: Any) -> Any:
    if not path.is_file():
        return default
    try:
        return json.loads(path.read_text(encoding="utf-8", errors="ignore"))
    except Exception:
        return default


def _write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")


def _append_log(entry: Dict[str, Any]) -> None:
    with RUN_LOG_FILE.open("a", encoding="utf-8") as fh:
        fh.write(json.dumps(entry, ensure_ascii=False) + "\n")


def resolve_vault_dir(env: Dict[str, str]) -> Optional[Path]:
    raw = (env.get("OBSIDIAN_VAULT_DIR") or "").strip()
    if raw:
        cand = Path(raw)
        if cand.is_dir():
            return cand
    fallback = Path.home() / "Documents" / "Obsidian Vault"
    if fallback.is_dir():
        return fallback
    return None


def load_roster() -> Dict[str, Any]:
    return json.loads((SCRIPT_DIR / "studio_roster.json").read_text(encoding="utf-8"))


def _free_disk_gb(path: Path) -> float:
    usage = shutil.disk_usage(str(path))
    return usage.free / (1024.0**3)


def _clip_bytes(text: str, max_bytes: int) -> str:
    raw = text.encode("utf-8")
    if len(raw) <= max_bytes:
        return text
    return raw[:max_bytes].decode("utf-8", errors="ignore").rstrip()


def _run_opencode_standalone(model_id: str, prompt: str, timeout_s: int) -> Tuple[int, str, Optional[int], Optional[int], str]:
    opencode_bin = shutil.which("opencode")
    if not opencode_bin:
        return 127, "", None, None, "opencode binary not found"
    scratch = Path(tempfile.gettempdir()) / "los_opencode_scratch"
    scratch.mkdir(parents=True, exist_ok=True)
    cmd = [opencode_bin, "run", "--standalone", "--auto", "--format", "json", "-m", model_id, prompt]
    try:
        proc = subprocess.run(
            cmd,
            cwd=str(scratch),
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            timeout=timeout_s,
            check=False,
        )
    except subprocess.TimeoutExpired:
        return 124, "", None, None, f"Timed out after {timeout_s}s"
    text, in_tok, out_tok = _extract_opencode_json_text(proc.stdout)
    err = proc.stderr.strip()[:200] if proc.returncode != 0 else ""
    if proc.returncode != 0 and not err and text:
        err = text[:200]
    if proc.returncode == 0 and not text:
        return 1, "", in_tok, out_tok, "Empty response from opencode"
    return proc.returncode, text, in_tok, out_tok, err


def _run_with_free_pool(
    prompt: str,
    preferred_models: List[str],
    free_models: List[str],
    strikes: Dict[str, int],
    max_strikes: int,
    cfg: Dict[str, Any],
    task_name: str,
    role_id: str,
    _cwd: Path,
) -> Dict[str, Any]:
    candidates: List[str] = []
    for m in preferred_models + free_models:
        if m not in candidates and not is_forbidden_model(m, cfg):
            candidates.append(m)

    healthy = [m for m in candidates if int(strikes.get(m, 0)) < max_strikes]
    if not healthy:
        for m in candidates:
            strikes[m] = 0
        healthy = candidates

    bounded_prompt = _clip_bytes(prompt, int(cfg.get("budgets", {}).get("max_context_bytes", 1800)))
    fallback_used = False
    last_err = "no free model succeeded"
    for idx, model_id in enumerate(healthy[:3]):
        if idx > 0:
            fallback_used = True
        t0 = time.monotonic()
        start_iso = utc_now_iso()
        rc, reply, in_tok, out_tok, err = _run_opencode_standalone(model_id, bounded_prompt, 45)
        end_iso = utc_now_iso()
        ms = int((time.monotonic() - t0) * 1000)
        est_in = in_tok if isinstance(in_tok, int) else estimate_tokens(bounded_prompt)
        est_out = out_tok if isinstance(out_tok, int) else estimate_tokens(reply)
        ok = (rc == 0 and bool(reply.strip()))
        record_run(
            task_name=task_name,
            role=role_id,
            requested_model=healthy[0],
            resolved_model=model_id,
            provider="opencode",
            fallback_used=fallback_used,
            prompt_text=bounded_prompt,
            response_text=(reply or err),
            est_input_tokens=est_in,
            est_output_tokens=est_out,
            duration_ms=ms,
            status="OK" if ok else "ERROR",
            exit_code=rc,
            error_note=err,
            start_ts_utc=start_iso,
            end_ts_utc=end_iso,
            repo_root=REPO_ROOT,
        )
        if ok:
            strikes[model_id] = 0
            return {"ok": True, "model": model_id, "reply": reply.strip(), "duration_ms": ms}
        strikes[model_id] = int(strikes.get(model_id, 0)) + 1
        last_err = f"{model_id}: {err or 'empty'}"
    return {"ok": False, "model": "", "reply": "", "error": last_err[:240]}


def run_godot_tests(project_dir: Path) -> Dict[str, Any]:
    godot_bin = shutil.which("godot4") or shutil.which("godot")
    if not godot_bin:
        return {"ok": False, "passed": 0, "failed": 1, "summary": "godot4 binary missing"}
    t0 = time.monotonic()
    try:
        cache_cfg = project_dir / ".godot" / "global_script_class_cache.cfg"
        if not cache_cfg.is_file():
            subprocess.run(
                [godot_bin, "--headless", "--path", str(project_dir), "--import"],
                cwd=str(project_dir.parent),
                capture_output=True,
                text=True,
                timeout=120,
                check=False,
            )
        proc = subprocess.run(
            [godot_bin, "--headless", "--path", str(project_dir), "--script", "res://tests/test_runner.gd"],
            cwd=str(project_dir.parent),
            capture_output=True,
            text=True,
            timeout=90,
            check=False,
        )
        ms = int((time.monotonic() - t0) * 1000)
        combined = (proc.stdout or "") + "\n" + (proc.stderr or "")
        summary = ""
        passed = 0
        failed = 0
        for line in combined.splitlines():
            if "TEST SUMMARY:" in line:
                summary = line.strip()
                parts = summary.replace("TEST SUMMARY:", "").strip().split(",")
                if len(parts) >= 2:
                    passed = int("".join(c for c in parts[0] if c.isdigit()) or "0")
                    failed = int("".join(c for c in parts[1] if c.isdigit()) or "0")
        leaks = 1 if "ObjectDB instances were leaked" in combined else 0
        return {
            "ok": proc.returncode == 0 and failed == 0 and passed > 0,
            "passed": passed,
            "failed": failed,
            "leaks": leaks,
            "duration_ms": ms,
            "summary": summary or f"rc={proc.returncode}",
        }
    except Exception as exc:
        return {"ok": False, "passed": 0, "failed": 1, "leaks": 0, "duration_ms": 0, "summary": str(exc)[:180]}


def run_deterministic_audit(cycle_num: int) -> Tuple[str, Path, str]:
    mode = (cycle_num - 1) % 3
    db_dir = REPO_ROOT / "game" / "data" / "db"
    if mode == 0:
        out_path = REPORTS_DIR / "balance_sim.md"
        heroes_doc = _read_json(db_dir / "heroes.json", {})
        heroes = heroes_doc.get("heroes", {})
        missions_doc = _read_json(db_dir / "missions.json", {})
        missions = missions_doc.get("missions", {})
        rows: List[str] = []
        for hid in ["1001", "1003", "1005", "1036", "1042", "1043"]:
            h = heroes.get(hid, {})
            if not h:
                continue
            lv = 30
            star = int(h.get("star", 1))
            eff_star = max(float(star), 1.0 + min(2.2, (lv - 1) * 0.08))
            sm = 1.0 + (eff_star - 1.0) * 0.12
            atk = (float(h.get("base_atk", 10)) + (lv - 1) * float(h.get("atk_up", 6))) * sm
            hp = (float(h.get("base_hp", 200)) + (lv - 1) * float(h.get("hp_up", 100))) * sm
            rows.append(f"- {h.get('en_name', hid)} ({hid}, {star}*): Lv30 eff_star={eff_star:.2f} -> ATK={atk:.0f}, HP={hp:.0f}")
        content = "\n".join([
            f"# Audit 0: 30-Hero & 615-Mission Balance Simulation (Cycle {cycle_num})",
            f"- Total Heroes: {len(heroes)} | Total Missions: {len(missions)}",
            "",
            "## Starter vs High-Star Late-Game Parity (Lv 30)",
            *rows,
        ])
        out_path.write_text(content + "\n", encoding="utf-8")
        excerpt = f"30 heroes, {len(missions)} missions; Rose/Gus/Athy Lv30 parity curve simulated."
        return "balance_sim", out_path, excerpt

    if mode == 1:
        out_path = REPORTS_DIR / "asset_integrity.md"
        roles_dir = REPO_ROOT / "game" / "data" / "roles"
        skins = _read_json(db_dir / "skins.json", {})
        role_files = list(roles_dir.glob("*.json")) if roles_dir.is_dir() else []
        playable_alt = sum(1 for arr in skins.values() for sk in arr if sk.get("playable") and sk.get("skin_id") not in skins)
        missing_stand = []
        for rf in role_files[:80]:
            doc = _read_json(rf, {})
            if "stand" not in doc.get("states", {}):
                missing_stand.append(rf.stem)
        content = "\n".join([
            f"# Audit 1: Role Frame-Data & Skin Integrity Scan (Cycle {cycle_num})",
            f"- Role JSON files scanned: {len(role_files)} (sample 80 missing 'stand': {len(missing_stand)})",
            f"- Alternate playable skins tracked: {playable_alt}",
            f"- Missing stand states sample: {missing_stand[:10]}",
        ])
        out_path.write_text(content + "\n", encoding="utf-8")
        excerpt = f"{len(role_files)} role JSONs scanned; missing stand sample={len(missing_stand)}; playable_alt={playable_alt}."
        return "asset_integrity", out_path, excerpt

    out_path = REPORTS_DIR / "economy_audit.md"
    eq = _read_json(db_dir / "equipment.json", {})
    rn = _read_json(db_dir / "runes.json", {})
    en = _read_json(db_dir / "endless.json", {})
    items = eq.get("items", {})
    sets = eq.get("sets", {})
    runes = rn.get("runes", {})
    floors = en.get("floors", [])
    bosses = en.get("boss_pool", [])
    content = "\n".join([
        f"# Audit 2: Equipment, Shared Runes & Endless Economy Audit (Cycle {cycle_num})",
        f"- Equipment items={len(items)}, sets={len(sets)}, drops={len(eq.get('drops', {}))}",
        f"- Shared runes={len(runes)}, rune_suits={len(rn.get('suits', {}))}",
        f"- Endless floors={len(floors)}, verified armored boss pool={len(bosses)}",
    ])
    out_path.write_text(content + "\n", encoding="utf-8")
    excerpt = f"Equip={len(items)} ({len(sets)} sets), Runes={len(runes)}, Endless={len(floors)} floors, BossPool={len(bosses)}."
    return "economy_audit", out_path, excerpt


def sync_and_process_github(
    vault_dir: Optional[Path],
    cfg: Dict[str, Any],
    roster: Dict[str, Any],
    strikes: Dict[str, int],
) -> Dict[str, Any]:
    summary: Dict[str, Any] = {"synced": False, "prs_verified": 0, "issues_handled": 0, "notes": []}
    if not shutil.which("gh"):
        summary["notes"].append("gh binary missing")
        return summary

    try:
        sync_res = sync_github_to_obsidian(REPO_ROOT, str(vault_dir) if vault_dir else None)
        summary["synced"] = True
        summary["open_issues"] = int(sync_res.get("open_issues", 0))
        summary["open_prs"] = int(sync_res.get("open_prs", 0))
    except Exception as exc:
        summary["notes"].append(f"gh-sync err: {str(exc)[:140]}")
        return summary

    # Auto-verify open PRs via isolated detached worktrees
    if cfg.get("autonomous_loop", {}).get("github_pr_auto_verify", True):
        verified_prs: Dict[str, str] = _read_json(VERIFIED_PRS_FILE, {})
        try:
            pr_proc = subprocess.run(
                ["gh", "pr", "list", "--state", "open", "--limit", "10", "--json", "number,title,headRefName,headRefOid"],
                cwd=str(REPO_ROOT),
                capture_output=True,
                text=True,
                timeout=30,
                check=False,
            )
            prs = json.loads(pr_proc.stdout or "[]") if pr_proc.returncode == 0 else []
            for pr in prs:
                pnum = str(pr["number"])
                head_oid = str(pr.get("headRefOid", ""))
                if not head_oid or verified_prs.get(pnum) == head_oid:
                    continue
                wt_dir = REPO_ROOT / ".worktrees" / f"pr-{pnum}"
                try:
                    subprocess.run(["git", "fetch", "origin", f"pull/{pnum}/head"], cwd=str(REPO_ROOT), capture_output=True, timeout=45, check=True)
                    if wt_dir.exists():
                        subprocess.run(["git", "worktree", "remove", "--force", str(wt_dir)], cwd=str(REPO_ROOT), capture_output=True, timeout=30)
                    subprocess.run(["git", "worktree", "add", "--detach", str(wt_dir), "FETCH_HEAD"], cwd=str(REPO_ROOT), capture_output=True, timeout=45, check=True)
                    # Link game/assets, game/data, and game/addons read-only for headless verification
                    for sub in ["assets", "data", "addons"]:
                        src_sub = REPO_ROOT / "game" / sub
                        dst_sub = wt_dir / "game" / sub
                        if src_sub.is_dir() and not dst_sub.exists():
                            os.symlink(src_sub, dst_sub)
                    res = run_godot_tests(wt_dir / "game")
                    msg = (
                        f"[Automated 24H Local Godot Verifier] Commit `{head_oid[:8]}`\n"
                        f"- Result: `{res['summary']}` | Leaks flagged: `{res.get('leaks', 0)}` | Duration: `{res.get('duration_ms', 0)} ms`"
                    )
                    post_github_comment(REPO_ROOT, int(pnum), msg, is_pr=True)
                    verified_prs[pnum] = head_oid
                    _write_json(VERIFIED_PRS_FILE, verified_prs)
                    summary["prs_verified"] += 1
                except Exception as exc:
                    summary["notes"].append(f"PR #{pnum} verify err: {str(exc)[:140]}")
                finally:
                    if wt_dir.exists():
                        subprocess.run(["git", "worktree", "remove", "--force", str(wt_dir)], cwd=str(REPO_ROOT), capture_output=True, timeout=30)
        except Exception as exc:
            summary["notes"].append(f"pr list err: {str(exc)[:120]}")

    # Process open ready-for-worker Issues (max 1-2 per cycle)
    handled: Dict[str, str] = _read_json(HANDLED_ISSUES_FILE, {})
    free_models: List[str] = list(roster.get("free_worker_models", []))
    roles_list: List[Dict[str, Any]] = list(roster.get("roles", []))
    max_strikes = int(cfg.get("autonomous_loop", {}).get("circuit_breaker_strikes", 3))
    try:
        iss_proc = subprocess.run(
            ["gh", "issue", "list", "--state", "open", "--limit", "15", "--json", "number,title,labels,body,updatedAt"],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
            timeout=30,
            check=False,
        )
        issues = json.loads(iss_proc.stdout or "[]") if iss_proc.returncode == 0 else []
        for iss in issues:
            if summary["issues_handled"] >= 1:
                break
            inum = str(iss["number"])
            upd = str(iss.get("updatedAt", ""))
            lbls = [str(l.get("name", "")) for l in iss.get("labels", [])]
            is_wo = ("status:ready-for-worker" in lbls) or ("type:work-order" in lbls)
            if not is_wo or handled.get(inum) == upd:
                continue
            role = roles_list[(int(inum) - 1) % max(1, len(roles_list))]
            wo_prompt = (
                f"Role: {role['title']} ({role['guild']}) on League of Stickman FM (Godot 4.7.2 2D silhouette brawler).\n"
                f"Task Issue #{inum}: {iss['title']}\nDetails: {str(iss.get('body') or '')[:650]}\n"
                "Rules: pure 2D dark-silhouette LoS 1 style, zero P2W/VIP, strict Godot 4 static typing.\n"
                "IMPORTANT: Do NOT invoke any file, read, search, or shell tools. Reply directly in 5 concise Markdown bullets covering implementation steps, edge cases, and test checks."
            )
            res = _run_with_free_pool(
                wo_prompt,
                list(role.get("preferred_models", [])),
                free_models,
                strikes,
                max_strikes,
                cfg,
                f"gh-issue-{inum}",
                role["id"],
                REPO_ROOT,
            )
            if res["ok"]:
                prop_path = PROPOSALS_DIR / f"gh_issue_{inum}.md"
                prop_path.write_text(
                    f"# GitHub Issue #{inum} Worker Analysis ({role['title']} via {res['model']})\n\n{res['reply']}\n",
                    encoding="utf-8",
                )
                comment_body = (
                    f"[Automated Guild Worker: `{role['title']}` via `{res['model']}`]\n\n"
                    f"{res['reply'][:1400]}\n"
                )
                post_github_comment(REPO_ROOT, int(inum), comment_body, is_pr=False)
                handled[inum] = upd
                _write_json(HANDLED_ISSUES_FILE, handled)
                summary["issues_handled"] += 1
    except Exception as exc:
        summary["notes"].append(f"issue worker err: {str(exc)[:140]}")

    return summary


def write_obsidian_cycle_report(
    vault_dir: Optional[Path],
    state: Dict[str, Any],
    cycle_info: Dict[str, Any],
) -> Optional[Path]:
    if not vault_dir:
        return None
    out_dir = vault_dir / "00-Dieu-Hanh"
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / "Bao-Cao-Tu-Dong-24H.md"

    start_ts = float(state.get("started_epoch", time.time()))
    hours_target = float(state.get("hours_target", 24.0))
    elapsed_h = max(0.0, (time.time() - start_ts) / 3600.0)
    pct = min(100.0, (elapsed_h / max(0.1, hours_target)) * 100.0)
    cycles = int(state.get("cycles_completed", 0))
    godot_res = cycle_info.get("godot", {})
    gh_res = cycle_info.get("github", {})

    lines = [
        "---",
        "tags: [studio-loop, autonomous-24h, telemetry]",
        f"updated_at: {utc_now_iso()}",
        "---",
        "# Báo Cáo Chạy Tự Động 24H — League of Stickman FM",
        "",
        "> Chạy độc lập 100% bằng **6 model OpenCode miễn phí + Godot 4.7.2** (không dùng hạn mức Gemini), đồng bộ trực tiếp với **Nhạc Trưởng Meta Muse** trên GitHub.",
        "",
        f"- **Tiến độ thời gian:** `{elapsed_h:.2f}h / {hours_target:.1f}h` (**{pct:.1f}%**)",
        f"- **Tổng chu kỳ đã hoàn tất:** `{cycles}`",
        f"- **Kiểm thử Godot 4.7.2 mới nhất:** `{godot_res.get('summary', 'pending')}` (rò rỉ bộ nhớ: `{godot_res.get('leaks', 0)}`)",
        f"- **Đồng bộ GitHub Meta Muse:** Issue đang mở `{gh_res.get('open_issues', 0)}` · PR đã kiểm tự động `{gh_res.get('prs_verified', 0)}` · Phiếu việc xử lý `{gh_res.get('issues_handled', 0)}`",
        f"- **Kiểm toán dữ liệu chu kỳ này:** `{cycle_info.get('audit_name', '-')}` — {cycle_info.get('audit_excerpt', '')}",
        f"- **Dung lượng đĩa trống:** `{cycle_info.get('free_disk_gb', 0.0):.2f} GB`",
        "",
        "## Các Vai Trò Vừa Làm Việc Trong Chu Kỳ Này",
        "",
        "| Vai trò | Model miễn phí | Trạng thái | Ghi chú kết quả |",
        "|---|---|---|---|",
    ]
    for w in cycle_info.get("workers", []):
        lines.append(
            f"| {w.get('title', w.get('role_id'))} | `{w.get('model') or 'fallback'}` | {'Xong' if w.get('ok') else 'Lỗi'} | `{w.get('file', '')}` |"
        )
    lines.extend([
        "",
        "## Lệnh Theo Dõi / Dừng Nhanh",
        "",
        "```bash",
        "python3 tools/game_studio/autonomous_loop.py status",
        "touch .studio/loop/STOP   # Dừng an toàn sau khi xong bước hiện tại",
        "```",
        "",
    ])
    out_path.write_text("\n".join(lines), encoding="utf-8")

    export_obsidian_report(get_db_path(REPO_ROOT), vault_dir, load_config(REPO_ROOT), load_env(REPO_ROOT), REPO_ROOT)
    return out_path


def run_single_cycle(hours_target: float = 24.0) -> int:
    _ensure_dirs()
    env = load_env(REPO_ROOT)
    cfg = load_config(REPO_ROOT)
    roster = load_roster()
    vault_dir = resolve_vault_dir(env)
    free_models: List[str] = list(roster.get("free_worker_models", []))
    roles_list: List[Dict[str, Any]] = list(roster.get("roles", []))
    loop_cfg = cfg.get("autonomous_loop", {})
    max_workers = mini(3, int(loop_cfg.get("max_concurrent_workers", 2)))
    max_strikes = int(loop_cfg.get("circuit_breaker_strikes", 3))
    min_disk = float(loop_cfg.get("min_free_disk_gb", 1.5))

    state: Dict[str, Any] = _read_json(
        STATE_FILE,
        {
            "started_epoch": time.time(),
            "hours_target": hours_target,
            "cycles_completed": 0,
            "role_cursor": 0,
            "strikes": {},
        },
    )
    state["cycles_completed"] = int(state.get("cycles_completed", 0)) + 1
    cycle_num = int(state["cycles_completed"])
    strikes: Dict[str, int] = dict(state.get("strikes", {}))

    disk_gb = _free_disk_gb(REPO_ROOT)
    if disk_gb < min_disk:
        STOP_FILE.write_text(f"Paused cleanly: low free disk {disk_gb:.2f} GB\n", encoding="utf-8")
        return 2

    # 1. Deterministic Python audit
    audit_name, audit_path, audit_excerpt = run_deterministic_audit(cycle_num)

    # 2. GitHub bridge (sync + PR verify + Work Order execution)
    gh_res = {"synced": False, "open_issues": 0, "open_prs": 0, "prs_verified": 0, "issues_handled": 0, "notes": []}
    try:
        gh_res = sync_and_process_github(vault_dir, cfg, roster, strikes)
    except Exception as exc:
        gh_res["notes"].append(traceback.format_exc().splitlines()[-1][:160])

    # 3. Parallel Guild Sprint (max 2 free OpenCode workers across 30-role roster)
    cursor = int(state.get("role_cursor", 0))
    chosen_roles: List[Dict[str, Any]] = []
    for offset in range(max_workers):
        chosen_roles.append(roles_list[(cursor + offset) % len(roles_list)])
    state["role_cursor"] = (cursor + max_workers) % len(roles_list)

    def _run_role(role: Dict[str, Any]) -> Dict[str, Any]:
        prompt = (
            f"Role: {role['title']} ({role['guild']} Guild) on League of Stickman FM (Godot 4.7.2).\n"
            f"Scope: {role['specialty']} ({role['target_scope']}).\n"
            f"Latest audit ({audit_name}): {audit_excerpt}\n"
            "Rules: pure 2D black-silhouette LoS 1 feel, zero P2W/VIP/stamina, crisp hitstop/dodge weight.\n"
            "IMPORTANT: Do NOT call any tools (no file read/write/bash/grep). Reply immediately in 3 concrete Markdown bullets + 2 test assertions (max 180 words)."
        )
        res = _run_with_free_pool(
            prompt,
            list(role.get("preferred_models", [])),
            free_models,
            strikes,
            max_strikes,
            cfg,
            f"guild-c{cycle_num}-{role['id']}",
            role["id"],
            REPO_ROOT,
        )
        prop_rel = ""
        if res["ok"]:
            prop_path = PROPOSALS_DIR / f"cycle_{cycle_num:03d}_{role['id']}.md"
            prop_path.write_text(
                f"# Cycle {cycle_num} — {role['title']} ({res['model']})\n\nTarget: `{role['target_scope']}`\n\n{res['reply']}\n",
                encoding="utf-8",
            )
            prop_rel = str(prop_path.relative_to(REPO_ROOT))
        return {
            "role_id": role["id"],
            "title": role["title"],
            "model": res.get("model", ""),
            "ok": bool(res.get("ok")),
            "file": prop_rel,
            "error": res.get("error", ""),
        }

    worker_results: List[Dict[str, Any]] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=max_workers) as pool:
        futs = [pool.submit(_run_role, r) for r in chosen_roles]
        for fut in futs:
            try:
                worker_results.append(fut.result())
            except Exception as exc:
                worker_results.append({"role_id": "unknown", "ok": False, "error": str(exc)[:140]})

    # 4. Local Godot headless invariant test check
    godot_res = run_godot_tests(REPO_ROOT / "game")

    state["strikes"] = strikes
    state["last_cycle_ts"] = utc_now_iso()
    state["last_godot"] = godot_res
    _write_json(STATE_FILE, state)

    cycle_info = {
        "ts": utc_now_iso(),
        "cycle": cycle_num,
        "audit_name": audit_name,
        "audit_excerpt": audit_excerpt,
        "github": gh_res,
        "workers": worker_results,
        "godot": godot_res,
        "free_disk_gb": round(disk_gb, 2),
    }
    _append_log(cycle_info)
    try:
        write_obsidian_cycle_report(vault_dir, state, cycle_info)
    except Exception as exc:
        _append_log({"ts": utc_now_iso(), "obsidian_err": str(exc)[:180]})
    print(
        f"[CYCLE {cycle_num}] godot={godot_res['summary']} | workers={sum(1 for w in worker_results if w.get('ok'))}/{len(worker_results)} | gh_prs={gh_res['prs_verified']} | gh_issues={gh_res['issues_handled']}"
    )
    return 0


def mini(a: int, b: int) -> int:
    return a if a < b else b


def cmd_status() -> int:
    _ensure_dirs()
    state = _read_json(STATE_FILE, {})
    pid_txt = PID_FILE.read_text(encoding="utf-8").strip() if PID_FILE.is_file() else ""
    alive = False
    if pid_txt.isdigit():
        try:
            os.kill(int(pid_txt), 0)
            alive = True
        except OSError:
            alive = False
    print(json.dumps({
        "daemon_pid": int(pid_txt) if pid_txt.isdigit() else None,
        "daemon_alive": alive,
        "stop_file_present": STOP_FILE.is_file(),
        "cycles_completed": state.get("cycles_completed", 0),
        "role_cursor": state.get("role_cursor", 0),
        "last_cycle_ts": state.get("last_cycle_ts", ""),
        "last_godot": state.get("last_godot", {}),
        "free_disk_gb": round(_free_disk_gb(REPO_ROOT), 2),
    }, ensure_ascii=False, indent=2))
    return 0


def cmd_start(hours: float, interval_sec: int) -> int:
    _ensure_dirs()
    if STOP_FILE.is_file():
        STOP_FILE.unlink()
    signal.signal(signal.SIGTERM, _handle_signal)
    signal.signal(signal.SIGINT, _handle_signal)
    PID_FILE.write_text(str(os.getpid()), encoding="utf-8")

    started = time.time()
    deadline = started + max(0.05, hours) * 3600.0
    state = _read_json(STATE_FILE, {})
    if not state.get("started_epoch"):
        state["started_epoch"] = started
    state["hours_target"] = hours
    _write_json(STATE_FILE, state)

    try:
        while not _STOP_REQUESTED and not STOP_FILE.is_file() and time.time() < deadline:
            try:
                rc = run_single_cycle(hours_target=hours)
                if rc == 2:
                    break
            except Exception:
                _append_log({"ts": utc_now_iso(), "error": traceback.format_exc()[-500:]})
            wait_left = min(float(max(60, interval_sec)), max(0.0, deadline - time.time()))
            while wait_left > 0.0 and not _STOP_REQUESTED and not STOP_FILE.is_file():
                step = min(10.0, wait_left)
                time.sleep(step)
                wait_left -= step
    finally:
        if PID_FILE.is_file():
            try:
                PID_FILE.unlink()
            except OSError:
                pass
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="24-hour GitHub-bridged autonomous game studio loop")
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("status", help="Show loop daemon health and latest cycle summary")
    sub.add_parser("run-once", help="Run 1 full deterministic audit + 2-worker free sprint + Godot test cycle")
    p_start = sub.add_parser("start", help="Run continuous loop until --hours deadline or STOP sentinel")
    p_start.add_argument("--hours", type=float, default=24.0)
    p_start.add_argument("--interval-sec", type=int, default=900)

    args = parser.parse_args()
    if args.cmd == "status":
        return cmd_status()
    if args.cmd == "run-once":
        return run_single_cycle()
    if args.cmd == "start":
        return cmd_start(args.hours, args.interval_sec)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())

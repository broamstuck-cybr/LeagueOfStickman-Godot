#!/usr/bin/env python3
"""Quota-adaptive Meta Muse runner, event-log memory, and parallel git worktree fleet."""

from __future__ import annotations

import concurrent.futures
import json
import os
import re
import shutil
import subprocess
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any, Callable, Dict, List, Optional, Tuple


EXIT_MUSE_UNAVAILABLE = 75
META_API_BASE = "https://api.meta.ai/v1"


def find_muse_pool() -> Optional[str]:
    cand = shutil.which("muse-pool")
    if cand:
        return cand
    fallback = Path.home() / ".local" / "bin" / "muse-pool"
    if fallback.is_file():
        return str(fallback)
    return None


def _muse_subprocess_env(env: Dict[str, str]) -> Dict[str, str]:
    sub = os.environ.copy()
    for k in ("META_API_KEY_1", "META_API_KEY_2", "META_API_KEY", "MODEL_API_KEY"):
        val = env.get(k, "").strip()
        if val:
            sub[k] = val
    custom_dir = env.get("MUSE_PROFILES_DIR", "").strip()
    if custom_dir:
        sub["MUSE_POOL_DIR"] = custom_dir
    return sub


def get_muse_readiness(env: Dict[str, str]) -> Dict[str, Any]:
    pool_bin = find_muse_pool()
    if pool_bin:
        try:
            proc = subprocess.run(
                [pool_bin, "status", "--json"],
                env=_muse_subprocess_env(env),
                capture_output=True,
                text=True,
                timeout=12,
                check=False,
            )
            if proc.returncode == 0 and proc.stdout.strip():
                return json.loads(proc.stdout)
        except Exception:
            pass

    has_k1 = bool(env.get("META_API_KEY_1") or env.get("META_API_KEY") or env.get("MODEL_API_KEY"))
    has_k2 = bool(env.get("META_API_KEY_2"))
    return {
        "official_cli_installed": False,
        "any_authenticated": has_k1 or has_k2,
        "any_ready": has_k1 or has_k2,
        "accounts": [
            {"slot": "acct1", "oauth_logged_in": False, "has_api_key": has_k1, "cooldown_remaining_s": 0, "ready": has_k1},
            {"slot": "acct2", "oauth_logged_in": False, "has_api_key": has_k2, "cooldown_remaining_s": 0, "ready": has_k2},
        ],
    }


def _memory_file(repo_root: Path) -> Path:
    mem_dir = repo_root / ".studio" / "muse_memory"
    mem_dir.mkdir(parents=True, exist_ok=True)
    return mem_dir / "events.jsonl"


def append_event(repo_root: Path, event: Dict[str, Any]) -> Path:
    mf = _memory_file(repo_root)
    with mf.open("a", encoding="utf-8") as fh:
        fh.write(json.dumps(event, ensure_ascii=False) + "\n")
    return mf


def format_recent_memory(repo_root: Path, max_events: int = 5, max_bytes: int = 900) -> str:
    mf = _memory_file(repo_root)
    if not mf.is_file():
        return ""
    lines = [ln.strip() for ln in mf.read_text(encoding="utf-8", errors="ignore").splitlines() if ln.strip()]
    if not lines:
        return ""
    tail = lines[-max_events:]
    bullets: List[str] = []
    for raw in tail:
        try:
            ev = json.loads(raw)
        except json.JSONDecodeError:
            continue
        bullets.append(
            f"- [{ev.get('ts', '')[:19]}] {ev.get('task', '')} ({ev.get('model', '')} -> {ev.get('status', '')}): {str(ev.get('summary', ''))[:120]}"
        )
    if not bullets:
        return ""
    block = "[RECENT STUDIO EVENT MEMORY]\n" + "\n".join(bullets) + "\n[/RECENT STUDIO EVENT MEMORY]\n\n"
    raw_b = block.encode("utf-8")[:max_bytes]
    return raw_b.decode("utf-8", errors="ignore")


def _direct_api_call(api_key: str, model: str, prompt: str, timeout_s: int) -> Tuple[int, str, Optional[int], Optional[int], str]:
    req = urllib.request.Request(
        f"{META_API_BASE}/chat/completions",
        data=json.dumps({
            "model": model,
            "messages": [{"role": "user", "content": prompt}],
        }).encode("utf-8"),
        headers={
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json",
            "User-Agent": "los-game-studio-muse/1.0",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout_s) as resp:
            raw = json.loads(resp.read().decode("utf-8", errors="ignore"))
        choices = raw.get("choices") or []
        text = ((choices[0].get("message") or {}).get("content") or "").strip() if choices else ""
        usage = raw.get("usage") or {}
        return (
            0 if text else 1,
            text,
            usage.get("prompt_tokens"),
            usage.get("completion_tokens"),
            "" if text else "Empty Meta API response",
        )
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", errors="ignore")
        return exc.code, "", None, None, f"HTTP {exc.code}: {body[:140]}"
    except Exception as exc:
        return 1, "", None, None, str(exc)[:140]


def run_muse_adaptive(
    *,
    prompt: str,
    model: str,
    effort: str,
    cwd: Path,
    timeout_s: int,
    env: Dict[str, str],
    yolo: bool = False,
) -> Tuple[int, str, Optional[int], Optional[int], str, str]:
    clean_model = model.removeprefix("meta/").removeprefix("muse/") or env.get("MUSE_MODEL") or "muse-spark-1.3"
    eff = effort or env.get("MUSE_REASONING_EFFORT") or "medium"
    pool_bin = find_muse_pool()

    if pool_bin:
        cmd = [
            pool_bin,
            "exec",
            "--model",
            clean_model,
            "--reasoning-effort",
            eff,
            "--cwd",
            str(cwd),
            "--timeout",
            str(timeout_s),
            "--json",
        ]
        if yolo:
            cmd.append("--yolo")
        cmd.append(prompt)
        try:
            proc = subprocess.run(
                cmd,
                cwd=str(cwd),
                env=_muse_subprocess_env(env),
                capture_output=True,
                text=True,
                timeout=timeout_s + 10,
                check=False,
            )
        except subprocess.TimeoutExpired:
            return 124, "", None, None, "muse-pool", f"Timed out after {timeout_s}s"

        data: Dict[str, Any] = {}
        try:
            data = json.loads(proc.stdout.strip()) if proc.stdout.strip() else {}
        except json.JSONDecodeError:
            pass

        if proc.returncode == 0 and data.get("text"):
            in_tok = data.get("input_tokens")
            out_tok = int(data.get("output_tokens") or 0) + int(data.get("reasoning_tokens") or 0)
            acct = str(data.get("account") or "acct1")
            return 0, str(data["text"]), in_tok, (out_tok if out_tok > 0 else data.get("output_tokens")), acct, ""

        err = str(data.get("error") or proc.stderr.strip() or "Muse unavailable")[:200]
        return proc.returncode, "", None, None, "muse-pool", err

    # Fallback direct Meta API rotation if muse-pool is not installed globally
    keys = [
        ("acct1", env.get("META_API_KEY_1") or env.get("META_API_KEY") or env.get("MODEL_API_KEY") or ""),
        ("acct2", env.get("META_API_KEY_2") or ""),
    ]
    configured = [(slot, k.strip()) for slot, k in keys if k and k.strip()]
    if not configured:
        return EXIT_MUSE_UNAVAILABLE, "", None, None, "muse-api", "No Muse credentials configured"

    last_err = ""
    for slot, key in configured:
        rc, text, in_tok, out_tok, err = _direct_api_call(key, clean_model, prompt, timeout_s)
        if rc == 0 and text:
            return 0, text, in_tok, out_tok, slot, ""
        last_err = err
    return EXIT_MUSE_UNAVAILABLE, "", None, None, "muse-api", last_err


def _safe_slug(path_str: str) -> str:
    stem = Path(path_str).stem.lower()
    slug = re.sub(r"[^a-z0-9]+", "-", stem).strip("-")
    return slug[:32] or "task"


def run_muse_fleet(
    *,
    repo_root: Path,
    work_orders: List[Path],
    config: Dict[str, Any],
    env: Dict[str, str],
    dry_run: bool,
    worker_fn: Callable[[Path, Path, str], Dict[str, Any]],
) -> Tuple[int, List[Dict[str, Any]]]:
    fleet_cfg = config.get("muse_fleet", {})
    max_par = max(1, int(fleet_cfg.get("max_parallel_worktrees", 3)))
    selected = work_orders[:max_par]

    chk = subprocess.run(["git", "check-ignore", "-q", ".worktrees/probe"], cwd=str(repo_root), check=False)
    if chk.returncode != 0:
        raise RuntimeError(".worktrees/ must be listed in .gitignore before launching worktree fleet.")

    ts_tag = time.strftime("%Y%m%d-%H%M%S", time.gmtime())
    plans: List[Tuple[Path, Path, str, str]] = []
    wt_root = repo_root / ".worktrees"

    for idx, wo in enumerate(selected, start=1):
        slug = _safe_slug(wo.name)
        wt_dir = wt_root / f"muse-{idx}-{slug}"
        branch = f"muse/{slug}-{ts_tag}-{idx}"
        plans.append((wo, wt_dir, branch, slug))

    if dry_run:
        summary = [
            {
                "work_order": str(wo),
                "worktree": str(wt_dir),
                "branch": branch,
                "status": "DRY_RUN",
            }
            for wo, wt_dir, branch, _ in plans
        ]
        return 0, summary

    wt_root.mkdir(parents=True, exist_ok=True)
    created: List[Tuple[Path, Path, str]] = []
    for wo, wt_dir, branch, _ in plans:
        if wt_dir.exists():
            raise RuntimeError(f"Worktree already exists: {wt_dir}")
        res = subprocess.run(
            ["git", "worktree", "add", str(wt_dir), "-b", branch],
            cwd=str(repo_root),
            capture_output=True,
            text=True,
            check=False,
        )
        if res.returncode != 0:
            raise RuntimeError(f"git worktree add failed for {wt_dir}: {res.stderr.strip()}")
        created.append((wo, wt_dir, branch))

    results: List[Dict[str, Any]] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=len(created)) as pool:
        futs = [pool.submit(worker_fn, wo, wt_dir, branch) for wo, wt_dir, branch in created]
        for fut in concurrent.futures.as_completed(futs):
            results.append(fut.result())

    any_fail = any(r.get("status") != "OK" for r in results)
    return (1 if any_fail else 0), results

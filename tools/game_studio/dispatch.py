#!/usr/bin/env python3
"""Lean Game Studio orchestrator for League of Stickman FM.

Keeps high-cost reasoning models reserved for architecture/review while routing
execution work through Colab remote, free OpenCode models, Qwen CLI, or manual
Freebuff sessions with strict token budgets and local + Langfuse telemetry.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from github_sync import (
    init_labels,
    open_studio_pr,
    post_github_comment,
    sync_github_to_obsidian,
)
from muse_director import (
    build_director_pack,
    copy_to_clipboard,
    ingest_director_reply,
    read_from_clipboard,
)
from muse_runner import (
    EXIT_MUSE_UNAVAILABLE,
    append_event,
    format_recent_memory,
    get_muse_readiness,
    run_muse_adaptive,
    run_muse_fleet,
)
from telemetry import (
    colab_configured,
    export_obsidian_report,
    get_db_path,
    get_repo_root,
    get_telemetry_dir,
    get_today_usage,
    init_db,
    langfuse_configured,
    load_config,
    load_env,
    record_run,
    send_langfuse_health_ping,
    serve_dashboard,
    sync_pending_langfuse,
    utc_now_iso,
)


def estimate_tokens(text: str) -> int:
    if not text:
        return 0
    return max(1, (len(text) + 3) // 4)


def is_forbidden_model(model_id: str, config: Dict[str, Any]) -> bool:
    low = model_id.lower()
    for term in config.get("forbidden_models", []):
        if term.lower() in low:
            return True
    return False


def is_claude_model(model_id: str, config: Dict[str, Any]) -> bool:
    low = model_id.lower()
    if "claude" in low:
        return True
    reserve = config.get("emergency_reserve", {}).get("models", [])
    return any(low == m.lower() for m in reserve)


def read_clipped_work_order(work_order_path: Path, max_bytes: int) -> str:
    text = work_order_path.read_text(encoding="utf-8", errors="ignore")
    raw = text.encode("utf-8")[:max_bytes]
    clipped = raw.decode("utf-8", errors="ignore").rstrip()
    return f"[WORK ORDER <= {max_bytes}B ({work_order_path.name})]\n{clipped}\n[/WORK ORDER]\n\n"


def _probe_colab(env: Dict[str, str], timeout_s: int) -> Dict[str, Any]:
    start = time.monotonic()
    if not colab_configured(env):
        return {
            "model_id": "colab_remote",
            "provider": "colab",
            "status": "NOT_CONFIGURED",
            "latency_ms": 0,
            "note": "Set COLAB_LLM_BASE_URL in .env when tunnel is online",
        }
    base = env["COLAB_LLM_BASE_URL"].rstrip("/")
    fmt = (env.get("COLAB_LLM_API_FORMAT") or "openai").lower()
    path = "/api/tags" if fmt == "ollama" else "/v1/models"
    headers = {"User-Agent": "los-game-studio/1.0"}
    api_key = env.get("COLAB_LLM_API_KEY", "").strip()
    if api_key:
        headers["Authorization"] = f"Bearer {api_key}"
    req = urllib.request.Request(f"{base}{path}", headers=headers, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=min(timeout_s, 10)) as resp:
            ms = int((time.monotonic() - start) * 1000)
            return {
                "model_id": "colab_remote",
                "provider": "colab",
                "status": "ALIVE" if resp.getcode() == 200 else f"HTTP_{resp.getcode()}",
                "latency_ms": ms,
                "note": f"model={env.get('COLAB_LLM_MODEL') or 'auto'} ({fmt})",
            }
    except Exception as exc:
        ms = int((time.monotonic() - start) * 1000)
        return {
            "model_id": "colab_remote",
            "provider": "colab",
            "status": "DEAD",
            "latency_ms": ms,
            "note": str(exc)[:140],
        }


def _extract_opencode_json_text(stdout_text: str) -> Tuple[str, Optional[int], Optional[int]]:
    texts: List[str] = []
    in_tok: Optional[int] = None
    out_tok: Optional[int] = None
    parsed_any = False

    for line in stdout_text.splitlines():
        s = line.strip()
        if not s or not s.startswith("{"):
            continue
        try:
            ev = json.loads(s)
        except json.JSONDecodeError:
            continue
        parsed_any = True
        ev_type = ev.get("type")
        part = ev.get("part") or {}
        if ev_type == "text" and isinstance(part.get("text"), str):
            texts.append(part["text"])
        elif ev_type == "step_finish":
            tokens = part.get("tokens") or ev.get("tokens") or {}
            if isinstance(tokens, dict):
                if isinstance(tokens.get("input"), int):
                    in_tok = tokens["input"]
                if isinstance(tokens.get("output"), int):
                    out_tok = tokens["output"]
        elif ev_type == "error":
            err_msg = ev.get("error") or part.get("text") or "opencode error event"
            texts.append(f"[ERROR] {err_msg}")

    if texts:
        return "\n".join(texts).strip(), in_tok, out_tok
    if parsed_any:
        return "", in_tok, out_tok
    return stdout_text.strip(), None, None


def _run_opencode(model_id: str, prompt: str, timeout_s: int, cwd: Path) -> Tuple[int, str, Optional[int], Optional[int], str]:
    if not shutil.which("opencode"):
        return 127, "", None, None, "opencode binary not found"
    cmd = ["opencode", "run", "--auto", "--format", "json", "-m", model_id, prompt]
    try:
        proc = subprocess.run(
            cmd,
            cwd=str(cwd),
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


def _run_colab(prompt: str, timeout_s: int, env: Dict[str, str]) -> Tuple[int, str, Optional[int], Optional[int], str]:
    if not colab_configured(env):
        return 2, "", None, None, "COLAB_LLM_BASE_URL not configured"
    base = env["COLAB_LLM_BASE_URL"].rstrip("/")
    model = (env.get("COLAB_LLM_MODEL") or "").strip()
    fmt = (env.get("COLAB_LLM_API_FORMAT") or "openai").lower()
    api_key = env.get("COLAB_LLM_API_KEY", "").strip()

    headers = {"Content-Type": "application/json", "User-Agent": "los-game-studio/1.0"}
    if api_key:
        headers["Authorization"] = f"Bearer {api_key}"

    if fmt == "ollama":
        url = f"{base}/api/chat"
        body: Dict[str, Any] = {
            "model": model or "qwen2.5-coder:32b",
            "messages": [{"role": "user", "content": prompt}],
            "stream": False,
        }
    else:
        url = f"{base}/v1/chat/completions"
        body = {
            "model": model or "default",
            "messages": [{"role": "user", "content": prompt}],
            "temperature": 0.2,
        }

    req = urllib.request.Request(url, data=json.dumps(body).encode("utf-8"), headers=headers, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=timeout_s) as resp:
            raw = json.loads(resp.read().decode("utf-8", errors="ignore"))
    except urllib.error.HTTPError as exc:
        return 1, "", None, None, f"Colab HTTP {exc.code}: {str(exc.reason)[:120]}"
    except Exception as exc:
        return 1, "", None, None, f"Colab error: {str(exc)[:140]}"

    if fmt == "ollama":
        text = ((raw.get("message") or {}).get("content") or "").strip()
        in_tok = raw.get("prompt_eval_count")
        out_tok = raw.get("eval_count")
        return (0 if text else 1), text, in_tok, out_tok, "" if text else "Empty ollama response"

    choices = raw.get("choices") or []
    text = ((choices[0].get("message") or {}).get("content") or "").strip() if choices else ""
    usage = raw.get("usage") or {}
    return (0 if text else 1), text, usage.get("prompt_tokens"), usage.get("completion_tokens"), "" if text else "Empty OpenAI-compat response"


def _run_qwen(prompt: str, timeout_s: int, cwd: Path) -> Tuple[int, str, Optional[int], Optional[int], str]:
    if not shutil.which("qwen"):
        return 127, "", None, None, "qwen binary not found"
    try:
        proc = subprocess.run(
            ["qwen", "-p", prompt],
            cwd=str(cwd),
            capture_output=True,
            text=True,
            timeout=timeout_s,
            check=False,
        )
    except subprocess.TimeoutExpired:
        return 124, "", None, None, f"Timed out after {timeout_s}s"
    out = proc.stdout.strip()
    err = proc.stderr.strip()[:200] if proc.returncode != 0 else ""
    return proc.returncode, out, None, None, err


def _probe_qwen() -> Dict[str, Any]:
    if not shutil.which("qwen"):
        return {"model_id": "qwen-cli", "provider": "qwen", "status": "NOT_INSTALLED", "latency_ms": 0, "note": "qwen missing"}
    settings_path = Path.home() / ".qwen" / "settings.json"
    if not settings_path.is_file():
        return {"model_id": "qwen-cli", "provider": "qwen", "status": "UNAUTH", "latency_ms": 0, "note": "Run 'qwen' once interactively to select auth"}
    start = time.monotonic()
    rc, out, _, _, err = _run_qwen("Reply OK", 15, Path.cwd())
    ms = int((time.monotonic() - start) * 1000)
    if rc == 0 and out:
        return {"model_id": "qwen-cli", "provider": "qwen", "status": "ALIVE", "latency_ms": ms, "note": out[:80]}
    return {"model_id": "qwen-cli", "provider": "qwen", "status": "UNAUTH_OR_FAIL", "latency_ms": ms, "note": (err or out)[:140]}


def _probe_freebuff() -> Dict[str, Any]:
    if not shutil.which("freebuff"):
        return {"model_id": "freebuff", "provider": "freebuff", "status": "NOT_INSTALLED", "latency_ms": 0, "note": "freebuff missing"}
    start = time.monotonic()
    try:
        proc = subprocess.run(["freebuff", "--version"], capture_output=True, text=True, timeout=8, check=False)
        ms = int((time.monotonic() - start) * 1000)
        if proc.returncode == 0:
            return {
                "model_id": "freebuff",
                "provider": "freebuff",
                "status": "ALIVE_TUI",
                "latency_ms": ms,
                "note": f"v{proc.stdout.strip()} (interactive TUI: freebuff --cwd game)",
            }
        return {"model_id": "freebuff", "provider": "freebuff", "status": "DEAD", "latency_ms": ms, "note": proc.stderr[:120]}
    except Exception as exc:
        return {"model_id": "freebuff", "provider": "freebuff", "status": "DEAD", "latency_ms": 0, "note": str(exc)[:120]}


def cmd_probe(args: argparse.Namespace) -> int:
    root = get_repo_root()
    env = load_env(root)
    config = load_config(root)
    results: List[Dict[str, Any]] = []

    print(f"Probing worker pool (timeout={args.timeout}s)...")
    for item in config.get("worker_pool", []):
        mid = item["id"]
        prov = item["provider"]
        if prov == "muse":
            start = time.monotonic()
            st_muse = get_muse_readiness(env)
            ms = int((time.monotonic() - start) * 1000)
            if st_muse.get("any_ready"):
                ready_slots = [a["slot"] for a in st_muse.get("accounts", []) if a.get("ready")]
                res = {
                    "model_id": mid,
                    "provider": prov,
                    "status": "ALIVE",
                    "latency_ms": ms,
                    "note": f"ready={','.join(ready_slots)} ({st_muse.get('cli_version') or 'api'})",
                }
            elif st_muse.get("any_authenticated"):
                res = {
                    "model_id": mid,
                    "provider": prov,
                    "status": "RATE_LIMITED",
                    "latency_ms": ms,
                    "note": "Authenticated accounts currently cooling down",
                }
            else:
                res = {
                    "model_id": mid,
                    "provider": prov,
                    "status": "UNAUTH",
                    "latency_ms": ms,
                    "note": "Run 'muse-pool login 1' or 'muse-pool set-key 1'",
                }
        elif prov == "colab":
            res = _probe_colab(env, args.timeout)
        elif prov == "opencode":
            start = time.monotonic()
            rc, out, _, _, err = _run_opencode(mid, "Reply with OK only.", args.timeout, root)
            ms = int((time.monotonic() - start) * 1000)
            res = {
                "model_id": mid,
                "provider": prov,
                "status": "ALIVE" if rc == 0 else "DEAD",
                "latency_ms": ms,
                "note": (out[:60] if rc == 0 else err)[:140],
            }
        elif prov == "qwen":
            res = _probe_qwen()
        elif prov == "freebuff":
            res = _probe_freebuff()
        else:
            continue
        results.append(res)
        print(f"  {res['model_id']:<38} {res['status']:<16} {res['latency_ms']:>5}ms  {res['note'][:60]}")

    out_path = get_telemetry_dir(root) / "model_health.json"
    out_path.write_text(
        json.dumps({"checked_at": utc_now_iso(), "models": results}, indent=2, ensure_ascii=False),
        encoding="utf-8",
    )

    vault_dir = env.get("OBSIDIAN_VAULT_DIR", "").strip()
    if vault_dir and Path(vault_dir).is_dir():
        export_obsidian_report(get_db_path(root), Path(vault_dir), config, env, root)

    alive_auto = [r for r in results if r["status"] == "ALIVE"]
    print(f"Saved health report ({len(alive_auto)} auto workers ALIVE) -> {out_path}")
    return 0 if alive_auto else 1


def _load_health_status(root: Path) -> Dict[str, str]:
    hf = get_telemetry_dir(root) / "model_health.json"
    if not hf.is_file():
        return {}
    try:
        data = json.loads(hf.read_text(encoding="utf-8"))
        return {m["model_id"]: m.get("status", "UNKNOWN") for m in data.get("models", [])}
    except Exception:
        return {}


def _build_candidates(
    requested_model: Optional[str],
    role: str,
    allow_claude: bool,
    config: Dict[str, Any],
    env: Dict[str, str],
    health: Dict[str, str],
) -> List[Tuple[str, str, int]]:
    if requested_model:
        if is_claude_model(requested_model, config):
            target = requested_model
            if target.lower() in {"claude", "claude-sonnet", "claude-opus"}:
                target = config["emergency_reserve"]["default_opencode_target"]
            return [(target, "opencode", 90)]
        for item in config.get("worker_pool", []):
            if item["id"] == requested_model:
                cands = [(item["id"], item["provider"], int(item.get("timeout_s", 90)))]
                if item["provider"] == "muse":
                    cands.extend(
                        (w["id"], w["provider"], int(w.get("timeout_s", 90)))
                        for w in config.get("worker_pool", [])
                        if not w.get("interactive_only") and w["provider"] == "opencode" and health.get(w["id"], "ALIVE") != "DEAD"
                    )
                return cands
        prov = (
            "muse"
            if requested_model.startswith(("muse/", "meta/", "muse-"))
            else ("colab" if requested_model == "colab_remote" else ("qwen" if requested_model == "qwen-cli" else "opencode"))
        )
        return [(requested_model, prov, 180 if prov == "muse" else 90)]

    pool = [item for item in config.get("worker_pool", []) if not item.get("interactive_only")]
    alive_first: List[Any] = []
    fallback_rest: List[Any] = []
    muse_ready = bool(get_muse_readiness(env).get("any_ready"))

    for item in sorted(pool, key=lambda x: int(x.get("priority", 99))):
        mid = item["id"]
        prov = item["provider"]
        if prov == "colab" and not colab_configured(env):
            continue
        if prov == "muse" and not muse_ready:
            continue
        st = "ALIVE" if (prov == "muse" and muse_ready) else health.get(mid, "UNKNOWN")
        if st in {"NOT_CONFIGURED", "NOT_INSTALLED", "UNAUTH", "RATE_LIMITED"}:
            continue
        fits_role = role in item.get("role_fit", [])
        score_key = (0 if fits_role else 1, int(item.get("priority", 99)))
        entry = (score_key, item)
        if st == "ALIVE":
            alive_first.append(entry)
        elif st != "DEAD":
            fallback_rest.append(entry)

    ordered = [x[1] for x in sorted(alive_first, key=lambda t: t[0])] + [  # type: ignore[index]
        x[1] for x in sorted(fallback_rest, key=lambda t: t[0])  # type: ignore[index]
    ]
    if not ordered:
        for item in pool:
            if item["provider"] == "opencode":
                ordered.append(item)
    return [(x["id"], x["provider"], int(x.get("timeout_s", 90))) for x in ordered]


def _execute_once(
    model_id: str,
    provider: str,
    full_prompt: str,
    timeout_s: int,
    workdir: Path,
    config: Dict[str, Any],
    env: Dict[str, str],
    yolo: bool = False,
) -> Tuple[int, str, Optional[int], Optional[int], str, str]:
    if provider == "muse":
        fleet_cfg = config.get("muse_fleet", {})
        effort = str(fleet_cfg.get("default_reasoning_effort", "medium"))
        rc, reply, real_in, real_out, acct, err = run_muse_adaptive(
            prompt=full_prompt,
            model=model_id,
            effort=effort,
            cwd=workdir,
            timeout_s=timeout_s,
            env=env,
            yolo=yolo,
        )
        resolved = f"{model_id}@{acct}" if acct else model_id
        return rc, reply, real_in, real_out, resolved, err
    if provider == "colab":
        rc, reply, real_in, real_out, err = _run_colab(full_prompt, timeout_s, env)
        return rc, reply, real_in, real_out, model_id, err
    if provider == "opencode":
        rc, reply, real_in, real_out, err = _run_opencode(model_id, full_prompt, timeout_s, workdir)
        return rc, reply, real_in, real_out, model_id, err
    if provider == "qwen":
        rc, reply, real_in, real_out, err = _run_qwen(full_prompt, timeout_s, workdir)
        return rc, reply, real_in, real_out, model_id, err
    return 2, "", None, None, model_id, f"Unsupported provider: {provider}"


def cmd_run(args: argparse.Namespace) -> int:
    root = get_repo_root()
    env = load_env(root)
    config = load_config(root)
    db_path = get_db_path(root)
    init_db(db_path).close()

    budgets = config.get("budgets", {})
    req_model = args.model.strip() if args.model else ""

    if req_model and is_forbidden_model(req_model, config):
        print(f"Blocked: model '{req_model}' is permanently disabled in this studio (forbidden_models).", file=sys.stderr)
        return 2

    if req_model and is_claude_model(req_model, config):
        if not args.allow_claude:
            print("Blocked: Claude is emergency-reserve only. Pass --allow-claude explicitly if truly needed.", file=sys.stderr)
            return 2
        usage = get_today_usage(db_path)
        claude_cap = int(budgets.get("daily_claude_calls_cap", 2))
        if usage["claude_calls"] >= claude_cap:
            print(f"Blocked: daily Claude emergency cap reached ({usage['claude_calls']}/{claude_cap}).", file=sys.stderr)
            return 2

    usage = get_today_usage(db_path)
    calls_cap = int(budgets.get("daily_worker_calls_cap", 60))
    tok_cap = int(budgets.get("daily_est_tokens_cap", 300000))
    if usage["calls"] >= calls_cap or usage["est_tokens"] >= tok_cap:
        print(
            f"Blocked: daily budget exhausted (calls={usage['calls']}/{calls_cap}, tokens={usage['est_tokens']}/{tok_cap}).",
            file=sys.stderr,
        )
        return 2

    ratio = float(budgets.get("warn_threshold_ratio", 0.8))
    if usage["calls"] >= int(calls_cap * ratio) or usage["est_tokens"] >= int(tok_cap * ratio):
        print(
            f"Warning: nearing daily budget ({usage['calls']}/{calls_cap} calls, {usage['est_tokens']}/{tok_cap} tokens).",
            file=sys.stderr,
        )

    if req_model == "freebuff":
        print("freebuff v0.2.38 is an interactive TUI. Run directly: freebuff --cwd game --trust-agents", file=sys.stderr)
        return 2

    max_ctx = int(budgets.get("max_context_bytes", 1800))
    prefix = ""
    if args.work_order:
        wo_path = Path(args.work_order)
        if not wo_path.is_file():
            wo_path = root / args.work_order
        if not wo_path.is_file():
            print(f"Work order file not found: {args.work_order}", file=sys.stderr)
            return 2
        prefix = read_clipped_work_order(wo_path, max_ctx)

    mem_prefix = ""
    if args.role == "long_horizon" or args.with_memory:
        fleet_cfg = config.get("muse_fleet", {})
        mem_prefix = format_recent_memory(
            root,
            max_events=int(fleet_cfg.get("event_memory_max_events", 5)),
            max_bytes=int(fleet_cfg.get("event_memory_max_bytes", 900)),
        )

    full_prompt = mem_prefix + prefix + args.prompt
    health = _load_health_status(root)
    candidates = _build_candidates(req_model or None, args.role, args.allow_claude, config, env, health)

    if not candidates:
        print("No runnable worker models found. Run `python3 tools/game_studio/dispatch.py probe` first.", file=sys.stderr)
        return 1

    max_attempts = 1 + int(budgets.get("max_retries_per_task", 2))
    selected = candidates[:max_attempts]

    if args.dry_run:
        print(json.dumps({
            "task": args.task,
            "role": args.role,
            "prompt_bytes": len(full_prompt.encode("utf-8")),
            "memory_injected": bool(mem_prefix),
            "candidates": [c[0] for c in selected],
        }, indent=2))
        return 0

    for idx, (model_id, provider, default_timeout) in enumerate(selected):
        tout = args.timeout or default_timeout
        fallback_used = idx > 0 or (bool(req_model) and model_id != req_model)
        start_iso = utc_now_iso()
        t0 = time.monotonic()

        rc, reply, real_in, real_out, resolved_model, err = _execute_once(
            model_id, provider, full_prompt, tout, root, config, env, yolo=args.yolo
        )

        dur_ms = int((time.monotonic() - t0) * 1000)
        end_iso = utc_now_iso()
        in_tok = real_in if real_in is not None else estimate_tokens(full_prompt)
        out_tok = real_out if real_out is not None else estimate_tokens(reply)
        if rc == 0:
            status = "OK"
        elif rc == EXIT_MUSE_UNAVAILABLE:
            status = "SKIPPED"
        elif rc == 124:
            status = "TIMEOUT"
        else:
            status = "FAIL"

        record_run(
            task_name=args.task,
            role=args.role,
            requested_model=req_model or "auto",
            resolved_model=resolved_model,
            provider=provider,
            fallback_used=fallback_used,
            prompt_text=full_prompt,
            response_text=reply,
            est_input_tokens=in_tok if status != "SKIPPED" else 0,
            est_output_tokens=out_tok if status != "SKIPPED" else 0,
            duration_ms=dur_ms,
            status=status,
            exit_code=rc,
            error_note=err,
            start_ts_utc=start_iso,
            end_ts_utc=end_iso,
            repo_root=root,
        )

        if rc == 0:
            if args.role == "long_horizon" or provider == "muse" or args.with_memory:
                append_event(root, {
                    "ts": end_iso,
                    "task": args.task,
                    "role": args.role,
                    "model": resolved_model,
                    "status": "OK",
                    "summary": reply.splitlines()[0][:140] if reply else "OK",
                })
            print(f"[{resolved_model} | {dur_ms}ms | ~{in_tok + out_tok} tok]", file=sys.stderr)
            print(reply)
            return 0
        print(f"Worker skipped/failed ({resolved_model}: {status} - {err}); trying next fallback...", file=sys.stderr)

    print("All candidate workers failed within retry budget.", file=sys.stderr)
    return 1


def cmd_budget(_args: argparse.Namespace) -> int:
    root = get_repo_root()
    env = load_env(root)
    cfg = load_config(root)
    db_path = get_db_path(root)
    usage = get_today_usage(db_path)
    b = cfg.get("budgets", {})
    mst = get_muse_readiness(env)
    ready_slots = [a["slot"] for a in mst.get("accounts", []) if a.get("ready")]
    muse_label = (
        f"Ready ({', '.join(ready_slots)})"
        if ready_slots
        else ("Cooldown" if mst.get("any_authenticated") else "Unauthenticated (run 'muse-pool login 1')")
    )
    print("=== GAME STUDIO BUDGET (UTC TODAY) ===")
    print(f"  Director       : {cfg.get('director')}")
    print(f"  Creative Dir   : {cfg.get('creative_director', 'meta-muse-web (muse.ai 2B via director-pack/ingest)')}")
    print(f"  Forbidden      : {', '.join(cfg.get('forbidden_models', []))}")
    print(f"  Muse Pool      : {muse_label}")
    print(f"  Worker calls   : {usage['calls']} / {b.get('daily_worker_calls_cap', 60)}")
    print(f"  Est tokens     : {usage['est_tokens']:,} / {b.get('daily_est_tokens_cap', 300000):,}")
    print(f"  Claude reserve : {usage['claude_calls']} / {b.get('daily_claude_calls_cap', 2)} (--allow-claude only)")
    print(f"  Errors today   : {usage['errors']}")
    print(f"  Langfuse Cloud : {'Configured' if langfuse_configured(env) else 'Keys not set in .env'}")
    print(f"  Colab Remote   : {env.get('COLAB_LLM_MODEL') or 'Not set'}")
    print(f"  Obsidian Vault : {env.get('OBSIDIAN_VAULT_DIR') or 'Not set'}")
    return 0


def cmd_muse_status(_args: argparse.Namespace) -> int:
    root = get_repo_root()
    env = load_env(root)
    print(json.dumps(get_muse_readiness(env), indent=2, ensure_ascii=False))
    return 0


def cmd_muse_fleet(args: argparse.Namespace) -> int:
    root = get_repo_root()
    env = load_env(root)
    config = load_config(root)
    db_path = get_db_path(root)
    init_db(db_path).close()

    budgets = config.get("budgets", {})
    max_ctx = int(budgets.get("max_context_bytes", 1800))
    health = _load_health_status(root)
    candidates = _build_candidates(args.model or None, "long_horizon", False, config, env, health)
    if not candidates:
        print("No runnable workers available for fleet.", file=sys.stderr)
        return 1

    wo_paths: List[Path] = []
    for raw_p in args.tasks:
        p = Path(raw_p)
        if not p.is_file():
            p = root / raw_p
        if not p.is_file():
            print(f"Work order not found: {raw_p}", file=sys.stderr)
            return 2
        wo_paths.append(p)

    mem_block = format_recent_memory(
        root,
        max_events=int(config.get("muse_fleet", {}).get("event_memory_max_events", 5)),
        max_bytes=int(config.get("muse_fleet", {}).get("event_memory_max_bytes", 900)),
    )

    def _run_slice(wo: Path, wt_dir: Path, branch: str) -> Dict[str, Any]:
        brief = read_clipped_work_order(wo, max_ctx)
        prompt = mem_block + brief + (args.prompt or "Complete the assigned work order cleanly inside this git worktree, run checks, and summarize modified files.")
        for idx, (mid, prov, default_tout) in enumerate(candidates[:3]):
            tout = args.timeout or default_tout
            start_iso = utc_now_iso()
            t0 = time.monotonic()
            rc, reply, real_in, real_out, resolved, err = _execute_once(mid, prov, prompt, tout, wt_dir, config, env, yolo=args.yolo)
            dur_ms = int((time.monotonic() - t0) * 1000)
            end_iso = utc_now_iso()
            in_tok = real_in if real_in is not None else estimate_tokens(prompt)
            out_tok = real_out if real_out is not None else estimate_tokens(reply)
            status = "OK" if rc == 0 else ("SKIPPED" if rc == EXIT_MUSE_UNAVAILABLE else ("TIMEOUT" if rc == 124 else "FAIL"))
            record_run(
                task_name=f"fleet:{wo.stem}",
                role="long_horizon",
                requested_model=args.model or "auto-fleet",
                resolved_model=resolved,
                provider=prov,
                fallback_used=idx > 0,
                prompt_text=prompt,
                response_text=reply,
                est_input_tokens=in_tok if status != "SKIPPED" else 0,
                est_output_tokens=out_tok if status != "SKIPPED" else 0,
                duration_ms=dur_ms,
                status=status,
                exit_code=rc,
                error_note=err,
                start_ts_utc=start_iso,
                end_ts_utc=end_iso,
                repo_root=root,
            )
            if rc == 0:
                append_event(root, {
                    "ts": end_iso,
                    "task": f"fleet:{wo.stem}",
                    "role": "long_horizon",
                    "model": resolved,
                    "status": "OK",
                    "summary": f"branch={branch} ({reply.splitlines()[0][:100]})",
                })
                return {"work_order": wo.name, "branch": branch, "worktree": str(wt_dir), "model": resolved, "status": "OK", "summary": reply[:200]}
        return {"work_order": wo.name, "branch": branch, "worktree": str(wt_dir), "model": "none", "status": "FAIL", "summary": "All candidates failed"}

    rc, results = run_muse_fleet(
        repo_root=root,
        work_orders=wo_paths,
        config=config,
        env=env,
        dry_run=args.dry_run,
        worker_fn=_run_slice,
    )
    print(json.dumps(results, indent=2, ensure_ascii=False))
    return rc


def cmd_director_pack(args: argparse.Namespace) -> int:
    root = get_repo_root()
    env = load_env(root)
    vault_dir = env.get("OBSIDIAN_VAULT_DIR", "").strip()
    pack_path, prompt_text = build_director_pack(
        repo_root=root,
        topic=args.topic,
        goal=args.goal,
        extra_files=args.files,
        vault_dir=vault_dir,
    )
    clip_msg = "skipped (--no-copy)"
    if not args.no_copy:
        ok, msg = copy_to_clipboard(prompt_text)
        clip_msg = msg if ok else f"not copied ({msg})"
    print(f"Director pack written -> {pack_path}")
    print(f"Prompt size: {len(prompt_text):,} chars | Clipboard: {clip_msg}")
    return 0


def cmd_director_ingest(args: argparse.Namespace) -> int:
    root = get_repo_root()
    env = load_env(root)
    vault_dir = env.get("OBSIDIAN_VAULT_DIR", "").strip()
    reply_text = ""
    if args.file:
        fp = Path(args.file)
        if not fp.is_file():
            print(f"Reply file not found: {args.file}", file=sys.stderr)
            return 2
        reply_text = fp.read_text(encoding="utf-8", errors="ignore")
    elif args.from_clipboard or not sys.stdin.isatty():
        if args.from_clipboard:
            ok, content = read_from_clipboard()
            if not ok:
                print(f"Could not read clipboard: {content}", file=sys.stderr)
                return 2
            reply_text = content
        else:
            reply_text = sys.stdin.read()
    else:
        ok, content = read_from_clipboard()
        if not ok:
            print(f"Pass --file or copy Muse reply to clipboard first ({content}).", file=sys.stderr)
            return 2
        reply_text = content

    if not reply_text.strip():
        print("Empty Muse director reply.", file=sys.stderr)
        return 2

    t0 = utc_now_iso()
    res = ingest_director_reply(
        repo_root=root,
        topic=args.topic,
        reply_text=reply_text,
        vault_dir=vault_dir,
    )
    record_run(
        task_name=f"director:{res['topic']}",
        role="director",
        requested_model="meta-muse-web",
        resolved_model="meta-muse-web-director",
        provider="muse-web",
        fallback_used=False,
        prompt_text=f"Director decision ingest for {res['topic']}",
        response_text=reply_text[:800],
        est_input_tokens=0,
        est_output_tokens=estimate_tokens(reply_text),
        duration_ms=1,
        status="OK",
        exit_code=0,
        error_note="",
        start_ts_utc=t0,
        end_ts_utc=utc_now_iso(),
        repo_root=root,
    )
    print(json.dumps(res, indent=2, ensure_ascii=False))
    return 0


def cmd_gh_init_labels(_args: argparse.Namespace) -> int:
    root = get_repo_root()
    created = init_labels(root)
    print(f"Synced {len(created)} Studio labels on GitHub: {', '.join(created)}")
    return 0


def cmd_gh_sync(_args: argparse.Namespace) -> int:
    root = get_repo_root()
    env = load_env(root)
    vault_dir = env.get("OBSIDIAN_VAULT_DIR", "").strip()
    res = sync_github_to_obsidian(root, vault_dir)
    print(json.dumps(res, indent=2, ensure_ascii=False))
    return 0


def cmd_gh_comment(args: argparse.Namespace) -> int:
    root = get_repo_root()
    if bool(args.issue) == bool(args.pr):
        print("Pass exactly one of --issue <N> or --pr <N>.", file=sys.stderr)
        return 2
    num = args.pr or args.issue
    out = post_github_comment(root, int(num), args.body, is_pr=bool(args.pr))
    print(out or f"Posted comment on #{num}")
    return 0


def cmd_gh_open_pr(args: argparse.Namespace) -> int:
    root = get_repo_root()
    out = open_studio_pr(
        root,
        title=args.title,
        body=args.body,
        issue_number=args.issue,
        draft=args.draft,
    )
    print(out)
    return 0


def cmd_report(_args: argparse.Namespace) -> int:
    root = get_repo_root()
    env = load_env(root)
    cfg = load_config(root)
    vault_dir = env.get("OBSIDIAN_VAULT_DIR", "").strip()
    if not vault_dir or not Path(vault_dir).is_dir():
        print("OBSIDIAN_VAULT_DIR not configured or missing.", file=sys.stderr)
        return 1
    out = export_obsidian_report(get_db_path(root), Path(vault_dir), cfg, env, root)
    print(f"Updated Obsidian token report -> {out}")
    return 0


def cmd_sync_langfuse(_args: argparse.Namespace) -> int:
    root = get_repo_root()
    env = load_env(root)
    synced, failed, msg = sync_pending_langfuse(get_db_path(root), env)
    print(f"Langfuse sync: synced={synced}, failed={failed}" + (f" ({msg})" if msg else ""))
    return 0 if failed == 0 else 1


def cmd_langfuse_test(_args: argparse.Namespace) -> int:
    root = get_repo_root()
    env = load_env(root)
    ok, msg = send_langfuse_health_ping(env)
    print(f"Langfuse ping: {'OK' if ok else 'NOT SYNCED'} ({msg})")
    return 0 if ok else 1


def cmd_dashboard(args: argparse.Namespace) -> int:
    serve_dashboard(port=args.port, repo_root=get_repo_root())
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Lean Game Studio Dispatcher & Telemetry")
    sub = parser.add_subparsers(dest="command", required=True)

    p_probe = sub.add_parser("probe", help="Check live health of configured workers")
    p_probe.add_argument("--timeout", type=int, default=20)
    p_probe.set_defaults(func=cmd_probe)

    p_run = sub.add_parser("run", help="Dispatch a work order to a worker model")
    p_run.add_argument("--task", required=True, help="Short task slug for telemetry")
    p_run.add_argument("--work-order", default="", help="Markdown brief path (clipped <=1.8KB)")
    p_run.add_argument("--model", default="", help="Optional explicit worker model ID")
    p_run.add_argument("--role", default="coder", choices=["architect", "long_horizon", "coder", "qa", "data", "copy"])
    p_run.add_argument("--allow-claude", action="store_true", help="Explicitly unlock emergency Claude reserve")
    p_run.add_argument("--with-memory", action="store_true", help="Inject compact event-log memory summary")
    p_run.add_argument("--yolo", action="store_true", help="Allow workspace writes/shell for verified worktree runs")
    p_run.add_argument("--dry-run", action="store_true", help="Show resolved prompt size and model candidates only")
    p_run.add_argument("--timeout", type=int, default=0, help="Override timeout seconds")
    p_run.add_argument("prompt", help="Task prompt for the worker")
    p_run.set_defaults(func=cmd_run)

    p_ms = sub.add_parser("muse-status", help="Show Meta Muse 2-account pool readiness")
    p_ms.set_defaults(func=cmd_muse_status)

    p_mf = sub.add_parser("muse-fleet", help="Run up to 3 work orders in isolated git worktrees")
    p_mf.add_argument("--tasks", nargs="+", required=True, help="Work order markdown files")
    p_mf.add_argument("--model", default="", help="Optional explicit worker model ID")
    p_mf.add_argument("--prompt", default="", help="Optional shared execution instruction")
    p_mf.add_argument("--timeout", type=int, default=0)
    p_mf.add_argument("--yolo", action="store_true")
    p_mf.add_argument("--dry-run", action="store_true")
    p_mf.set_defaults(func=cmd_muse_fleet)

    p_budget = sub.add_parser("budget", help="Show today's token budget & connections")
    p_budget.set_defaults(func=cmd_budget)

    p_report = sub.add_parser("report", help="Regenerate Obsidian token report markdown")
    p_report.set_defaults(func=cmd_report)

    p_sync = sub.add_parser("sync-langfuse", help="Push unsynced local traces to Langfuse Cloud")
    p_sync.set_defaults(func=cmd_sync_langfuse)

    p_lftest = sub.add_parser("langfuse-test", help="Send a test trace to Langfuse Cloud")
    p_lftest.set_defaults(func=cmd_langfuse_test)

    p_dash = sub.add_parser("dashboard", help="Serve local web telemetry viewer on 127.0.0.1")
    p_dash.add_argument("--port", type=int, default=8787)
    p_dash.set_defaults(func=cmd_dashboard)

    p_dp = sub.add_parser("director-pack", help="Build a strategy/GDD prompt pack for Meta Muse (muse.ai)")
    p_dp.add_argument("--topic", required=True, help="Short slug for this decision pack")
    p_dp.add_argument("--goal", required=True, help="Decision or design question for Meta Muse")
    p_dp.add_argument("--files", nargs="*", default=[], help="Optional project or Obsidian files to embed")
    p_dp.add_argument("--no-copy", action="store_true", help="Do not copy prompt to Wayland clipboard")
    p_dp.set_defaults(func=cmd_director_pack)

    p_di = sub.add_parser("director-ingest", help="Save Meta Muse reply to Obsidian and split into Work Orders")
    p_di.add_argument("--topic", required=True, help="Matching topic slug")
    p_di.add_argument("--from-clipboard", action="store_true", help="Read Muse reply from Wayland clipboard")
    p_di.add_argument("--file", default="", help="Read Muse reply from markdown/text file")
    p_di.set_defaults(func=cmd_director_ingest)

    p_gli = sub.add_parser("gh-init-labels", help="Create/update Co-Director GitHub labels")
    p_gli.set_defaults(func=cmd_gh_init_labels)

    p_gs = sub.add_parser("gh-sync", help="Sync open GitHub Issues & PRs into Obsidian board & Work Orders")
    p_gs.set_defaults(func=cmd_gh_sync)

    p_gc = sub.add_parser("gh-comment", help="Post status or review comment to a GitHub Issue or PR")
    p_gc.add_argument("--issue", type=int, default=0)
    p_gc.add_argument("--pr", type=int, default=0)
    p_gc.add_argument("--body", required=True)
    p_gc.set_defaults(func=cmd_gh_comment)

    p_gp = sub.add_parser("gh-open-pr", help="Open a GitHub Pull Request for Cross-Director review")
    p_gp.add_argument("--title", required=True)
    p_gp.add_argument("--issue", type=int, default=None)
    p_gp.add_argument("--body", default="")
    p_gp.add_argument("--draft", action="store_true")
    p_gp.set_defaults(func=cmd_gh_open_pr)

    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())

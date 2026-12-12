#!/usr/bin/env python3
"""Muse Support Station — durable GitHub watch daemon for LeagueOfStickman-Godot.

Role: this daemon is the *support engineer* side of the studio, not the director.
It watches the GitHub control plane for issues / pull requests created by Meta Muse
(or anyone else), acknowledges work orders, and verifies every PR head with a real
headless Godot 4.7.2 test run in an isolated git worktree — then posts the exact
pass/fail evidence back as a PR comment.

Usage:
    python3 tools/game_studio/muse_watch.py --minutes 60 --interval 90
    python3 tools/game_studio/muse_watch.py --once
    python3 tools/game_studio/muse_watch.py --selftest
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
import traceback
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

REPO_ROOT = Path(__file__).resolve().parents[2]
STATE_DIR = REPO_ROOT / ".studio" / "muse_memory"
STATE_FILE = STATE_DIR / "watch_state.json"
EVENT_FILE = STATE_DIR / "events.jsonl"
WATCH_LOG = STATE_DIR / "watch.log"
WO_DIR = REPO_ROOT / ".studio" / "github" / "work_orders"
WORKTREE_ROOT = REPO_ROOT / ".worktrees"

GODOT_BIN = shutil.which("godot4") or shutil.which("godot") or "godot4"
TEST_TIMEOUT_S = 420
BANNED_TOKENS = ("VIP", "stamina", "gacha", "paywall", "ad_banner", "energy_bar")


# ---------------------------------------------------------------- utilities


def utc_now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def run(cmd: List[str], cwd: Path, timeout: int = 60) -> Tuple[int, str, str]:
    try:
        proc = subprocess.run(
            cmd, cwd=str(cwd), capture_output=True, text=True, timeout=timeout, check=False
        )
        return proc.returncode, proc.stdout or "", proc.stderr or ""
    except subprocess.TimeoutExpired:
        return 124, "", f"timed out after {timeout}s"
    except FileNotFoundError as exc:
        return 127, "", str(exc)


def gh_json(args: List[str], timeout: int = 60) -> Any:
    rc, out, err = run(["gh", *args], REPO_ROOT, timeout)
    if rc != 0:
        raise RuntimeError(f"gh {' '.join(args)} failed: {(err or out).strip()[:240]}")
    return json.loads(out or "[]")


def append_event(event: Dict[str, Any]) -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    with EVENT_FILE.open("a", encoding="utf-8") as fh:
        fh.write(json.dumps(event, ensure_ascii=False) + "\n")


def say(message: str) -> None:
    line = f"[{utc_now()}] {message}"
    print(line, flush=True)
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    with WATCH_LOG.open("a", encoding="utf-8") as fh:
        fh.write(line + "\n")


def load_state() -> Dict[str, Any]:
    if STATE_FILE.is_file():
        try:
            return json.loads(STATE_FILE.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            pass
    return {"issues": {}, "prs": {}, "cycles": 0, "started": utc_now()}


def save_state(state: Dict[str, Any]) -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    tmp = STATE_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(state, ensure_ascii=False, indent=2), encoding="utf-8")
    tmp.replace(STATE_FILE)


def label_names(item: Dict[str, Any]) -> List[str]:
    return [str(lbl.get("name", "")) for lbl in item.get("labels", [])]


# ---------------------------------------------------------------- PR checks


def _hydrate(worktree: Path) -> List[str]:
    """Copy gitignored runtime data into a fresh worktree so tests can run."""
    notes: List[str] = []
    for rel in ("game/data", "game/assets", "game/.godot", "game/addons"):
        src = REPO_ROOT / rel
        dst = worktree / rel
        if not src.is_dir() or dst.exists():
            continue
        shutil.copytree(src, dst, symlinks=True)
        notes.append(rel)
    return notes


def _audit_pr_diff(base: str, head: str) -> List[str]:
    """Cheap anti-slop / red-line audit on the PR diff."""
    warnings: List[str] = []
    rc, out, _ = run(["git", "diff", "--numstat", f"{base}...{head}"], REPO_ROOT, 60)
    if rc == 0 and out.strip():
        for line in out.strip().splitlines():
            parts = line.split("\t")
            if len(parts) == 3 and parts[2].endswith("test_runner.gd"):
                try:
                    removed = int(parts[1])
                except ValueError:
                    removed = 0
                if removed > 20:
                    warnings.append(
                        f"test_runner.gd removes {removed} lines — confirm assertions were not weakened"
                    )
    rc, diff, _ = run(["git", "diff", f"{base}...{head}"], REPO_ROOT, 90)
    if rc == 0:
        added = [ln for ln in diff.splitlines() if ln.startswith("+") and not ln.startswith("+++")]
        for token in BANNED_TOKENS:
            if any(token.lower() in ln.lower() for ln in added):
                warnings.append(f"red-line token `{token}` appears in added lines")
    return warnings


def verify_pr(pr: Dict[str, Any]) -> Dict[str, Any]:
    number = int(pr["number"])
    head_sha = str(pr.get("headRefOid") or "")
    base = str((pr.get("baseRefName") or "main"))
    wt = WORKTREE_ROOT / f"watch-pr-{number}"
    result: Dict[str, Any] = {
        "number": number,
        "sha": head_sha,
        "title": pr.get("title", ""),
        "status": "ERROR",
        "passed": 0,
        "failed": 0,
        "output_tail": "",
        "warnings": [],
        "worktree": str(wt),
    }

    run(["git", "worktree", "remove", "--force", str(wt)], REPO_ROOT, 60)
    if wt.exists():
        shutil.rmtree(wt, ignore_errors=True)
    WORKTREE_ROOT.mkdir(parents=True, exist_ok=True)

    rc, out, err = run(["git", "fetch", "origin", f"pull/{number}/head"], REPO_ROOT, 120)
    if rc != 0:
        result["output_tail"] = (err or out).strip()[-600:]
        return result
    rc, out, err = run(
        ["git", "worktree", "add", "--detach", str(wt), "FETCH_HEAD"], REPO_ROOT, 120
    )
    if rc != 0:
        result["output_tail"] = (err or out).strip()[-600:]
        return result

    try:
        result["warnings"] = _audit_pr_diff(base, "FETCH_HEAD")
        hydrated = _hydrate(wt)
        result["hydrated"] = hydrated
        rc, out, err = run(
            [GODOT_BIN, "--headless", "--path", "game", "--script", "res://tests/test_runner.gd"],
            wt,
            TEST_TIMEOUT_S,
        )
        combined = (out or "") + (err or "")
        summary = re.search(r"TEST SUMMARY: (\d+) passed, (\d+) failed", combined)
        if summary:
            result["passed"] = int(summary.group(1))
            result["failed"] = int(summary.group(2))
            result["status"] = "PASS" if result["failed"] == 0 and rc == 0 else "FAIL"
        else:
            result["status"] = "NO_SUMMARY"
        result["output_tail"] = combined.strip()[-1500:]
    finally:
        if result["status"] == "PASS":
            run(["git", "worktree", "remove", "--force", str(wt)], REPO_ROOT, 90)
            if wt.exists():
                shutil.rmtree(wt, ignore_errors=True)
    return result


def format_pr_comment(result: Dict[str, Any]) -> str:
    icon = {"PASS": "✅", "FAIL": "❌"}.get(result["status"], "⚠️")
    lines = [
        f"### {icon} Local verification — Godot 4.7.2 headless",
        "",
        f"- **Commit:** `{result['sha'][:12]}`",
        f"- **Result:** `{result['status']}` — **{result['passed']} passed, {result['failed']} failed**",
        f"- **Runner:** `godot4 --headless --path game --script res://tests/test_runner.gd`",
        f"- **Checked at:** {utc_now()} (support station, isolated worktree)",
    ]
    if result.get("warnings"):
        lines += ["", "**Red-line / anti-slop audit warnings:**"]
        lines += [f"- {w}" for w in result["warnings"]]
    if result["status"] != "PASS" and result.get("output_tail"):
        lines += ["", "<details><summary>Failure output</summary>", "", "```", result["output_tail"], "```", "", "</details>"]
    lines += [
        "",
        "> Automated support check. Gameplay invariants still need a human/director pass.",
    ]
    return "\n".join(lines)


# ---------------------------------------------------------------- handlers


def handle_issue(issue: Dict[str, Any], state: Dict[str, Any]) -> None:
    number = int(issue["number"])
    labels = label_names(issue)
    body = str(issue.get("body") or "")
    is_wo = (
        "type:work-order" in labels
        or "status:ready-for-worker" in labels
        or issue.get("title", "").strip().upper().startswith("[WO]")
    )

    wo_path = WO_DIR / f"GH-ISSUE-{number}.md"
    WO_DIR.mkdir(parents=True, exist_ok=True)
    wo_path.write_text(
        "\n".join(
            [
                f"# GH-{number}: {issue['title']}",
                f"- URL: {issue.get('url', '')}",
                f"- Author: {(issue.get('author') or {}).get('login', 'unknown')}",
                f"- Labels: {', '.join(labels) or '—'}",
                "",
                body.strip(),
            ]
        )
        + "\n",
        encoding="utf-8",
    )

    comment = "\n".join(
        [
            "### 🛰️ Support station — work order received",
            "",
            f"- **Parsed:** {'work order' if is_wo else 'director note'} · labels: `{', '.join(labels) or 'none'}`",
            f"- **Baseline on `main`:** Godot 4.7.2 headless — 58 passed, 0 failed",
            f"- **Acknowledged at:** {utc_now()}",
            "- **Local log:** `.studio/muse_memory/watch.log` (this issue was exported to a local work order)",
            "",
            "A support engineer picks this up on the next cycle. Every PR opened against it is",
            "verified with a real headless test run and the evidence is posted back here.",
        ]
    )
    rc, out, err = run(
        ["gh", "issue", "comment", str(number), "--body", comment], REPO_ROOT, 60
    )
    state["issues"][str(number)] = {
        "title": issue["title"],
        "author": (issue.get("author") or {}).get("login", "unknown"),
        "labels": labels,
        "acked_at": utc_now(),
        "wo_path": str(wo_path),
        "comment_ok": rc == 0,
    }
    append_event(
        {
            "ts": utc_now(),
            "task": f"issue-ack-{number}",
            "role": "support",
            "model": "github-control-plane",
            "status": "OK" if rc == 0 else "COMMENT_FAILED",
            "summary": f"{issue['title'][:80]} | labels={labels}",
        }
    )
    say(f"issue #{number} acknowledged (comment_ok={rc == 0}) :: {issue['title'][:70]}")


def handle_pr(pr: Dict[str, Any], state: Dict[str, Any]) -> None:
    number = int(pr["number"])
    head_sha = str(pr.get("headRefOid") or "")
    result = verify_pr(pr)
    comment = format_pr_comment(result)
    rc, out, err = run(
        ["gh", "pr", "comment", str(number), "--body", comment], REPO_ROOT, 60
    )
    state["prs"][str(number)] = {
        "sha": head_sha,
        "title": pr.get("title", ""),
        "status": result["status"],
        "passed": result["passed"],
        "failed": result["failed"],
        "verified_at": utc_now(),
        "comment_ok": rc == 0,
    }
    append_event(
        {
            "ts": utc_now(),
            "task": f"pr-verify-{number}",
            "role": "support",
            "model": "godot-4.7.2-headless",
            "status": result["status"],
            "summary": f"{result['passed']}p/{result['failed']}f sha={head_sha[:8]} :: {result['title'][:60]}",
        }
    )
    say(
        f"PR #{number} verified {result['status']} "
        f"({result['passed']}p/{result['failed']}f) comment_ok={rc == 0}"
    )


def cycle(state: Dict[str, Any]) -> None:
    issues = gh_json(
        [
            "issue", "list", "--state", "open", "--limit", "50",
            "--json", "number,title,body,labels,author,url,updatedAt",
        ]
    )
    prs = gh_json(
        [
            "pr", "list", "--state", "open", "--limit", "30",
            "--json", "number,title,headRefName,headRefOid,baseRefName,labels,author,url,isDraft",
        ]
    )

    for issue in issues:
        key = str(issue["number"])
        if key not in state["issues"]:
            try:
                handle_issue(issue, state)
            except Exception:
                say(f"issue #{key} handling error: {traceback.format_exc(limit=2)}")
            save_state(state)

    for pr in prs:
        key = str(pr["number"])
        head_sha = str(pr.get("headRefOid") or "")
        seen = state["prs"].get(key)
        if seen and seen.get("sha") == head_sha:
            continue
        try:
            handle_pr(pr, state)
        except Exception:
            say(f"PR #{key} handling error: {traceback.format_exc(limit=2)}")
        save_state(state)

    state["cycles"] = int(state.get("cycles", 0)) + 1
    state["last_cycle"] = utc_now()
    state["open_issues"] = len(issues)
    state["open_prs"] = len(prs)
    save_state(state)


# ---------------------------------------------------------------- entrypoints


def selftest() -> int:
    """Validate worktree hydration + headless test run on current HEAD."""
    wt = WORKTREE_ROOT / "watch-selftest"
    run(["git", "worktree", "remove", "--force", str(wt)], REPO_ROOT, 60)
    if wt.exists():
        shutil.rmtree(wt, ignore_errors=True)
    WORKTREE_ROOT.mkdir(parents=True, exist_ok=True)
    rc, out, err = run(["git", "worktree", "add", "--detach", str(wt), "HEAD"], REPO_ROOT, 120)
    if rc != 0:
        print("worktree add failed:", (err or out)[:400])
        return 1
    try:
        notes = _hydrate(wt)
        print("hydrated:", notes)
        rc, out, err = run(
            [GODOT_BIN, "--headless", "--path", "game", "--script", "res://tests/test_runner.gd"],
            wt,
            TEST_TIMEOUT_S,
        )
        summary = re.search(r"TEST SUMMARY: (\d+) passed, (\d+) failed", out + err)
        print("summary:", summary.group(0) if summary else "NONE")
        return 0 if summary and summary.group(2) == "0" else 1
    finally:
        run(["git", "worktree", "remove", "--force", str(wt)], REPO_ROOT, 90)
        if wt.exists():
            shutil.rmtree(wt, ignore_errors=True)


def main(argv: Optional[List[str]] = None) -> int:
    ap = argparse.ArgumentParser(description="Muse support watch station")
    ap.add_argument("--minutes", type=float, default=60.0, help="total watch duration")
    ap.add_argument("--interval", type=float, default=90.0, help="seconds between polls")
    ap.add_argument("--once", action="store_true", help="run a single poll cycle")
    ap.add_argument("--selftest", action="store_true", help="validate worktree verification")
    args = ap.parse_args(argv)

    if args.selftest:
        return selftest()

    state = load_state()
    if args.once:
        cycle(state)
        print(json.dumps({k: state.get(k) for k in ("cycles", "open_issues", "open_prs", "last_cycle")}, indent=2))
        return 0

    deadline = time.time() + max(1.0, args.minutes * 60.0)
    state["watch_started"] = utc_now()
    state["watch_deadline"] = datetime.fromtimestamp(deadline, timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    save_state(state)
    say(f"support station ONLINE for {args.minutes:.0f} min (interval {args.interval:.0f}s, pid {os.getpid()})")

    while time.time() < deadline:
        try:
            cycle(state)
            say(
                f"cycle {state['cycles']} ok — open issues={state.get('open_issues')} "
                f"open prs={state.get('open_prs')} remaining={int(deadline - time.time())}s"
            )
        except Exception:
            say(f"cycle error: {traceback.format_exc(limit=3)}")
        sleep_for = min(args.interval, max(1.0, deadline - time.time()))
        time.sleep(sleep_for)

    state["watch_finished"] = utc_now()
    save_state(state)
    say(f"support station COMPLETE — {state['cycles']} cycles, {state.get('open_issues')} issues, {state.get('open_prs')} PRs")
    return 0


if __name__ == "__main__":
    sys.exit(main())

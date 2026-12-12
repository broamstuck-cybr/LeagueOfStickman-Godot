#!/usr/bin/env python3
"""GitHub control-plane sync between Equal Co-Directors (Meta Muse <-> Local/Obsidian)."""

from __future__ import annotations

import json
import re
import shutil
import subprocess
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from muse_runner import append_event


STUDIO_LABELS: List[Tuple[str, str, str]] = [
    ("director:muse", "7B2CBF", "Initiated or reviewed by Meta Muse Co-Director"),
    ("director:neon", "0EA5E9", "Initiated or reviewed by Gemini 4 Neon Co-Director"),
    ("sprint:phase-1", "1D4ED8", "Phase 1 Core Faithful preservation work"),
    ("sprint:phase-2", "059669", "Phase 2 2D Silhouette Next evolution"),
    ("sprint:phase-3", "D97706", "Phase 3 Original IP independence"),
    ("type:work-order", "0F766E", "Scoped execution work order for studio workers"),
    ("type:director-rfc", "9333EA", "Strategic, GDD, or architectural RFC"),
    ("status:ready-for-worker", "16A34A", "Ready for local worker execution via dispatch.py"),
    ("status:ready-for-review", "EAB308", "Ready for Cross-Director GitHub PR review"),
]


def _utc_now_iso() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def _clip_bytes(text: str, max_bytes: int) -> str:
    raw = text.encode("utf-8")
    if len(raw) <= max_bytes:
        return text
    return raw[:max_bytes].decode("utf-8", errors="ignore").rstrip()


def _require_gh() -> str:
    gh_bin = shutil.which("gh")
    if not gh_bin:
        raise RuntimeError("GitHub CLI ('gh') is not installed on PATH.")
    return gh_bin


def _run_gh(args: List[str], cwd: Path, timeout_s: int = 30) -> str:
    gh_bin = _require_gh()
    proc = subprocess.run(
        [gh_bin, *args],
        cwd=str(cwd),
        capture_output=True,
        text=True,
        timeout=timeout_s,
        check=False,
    )
    if proc.returncode != 0:
        err = (proc.stderr or proc.stdout or "gh command failed").strip()
        raise RuntimeError(err[:280])
    return proc.stdout


def get_remote_slug(repo_root: Path) -> str:
    proc = subprocess.run(
        ["git", "config", "--get", "remote.origin.url"],
        cwd=str(repo_root),
        capture_output=True,
        text=True,
        check=False,
    )
    url = (proc.stdout or "").strip()
    m = re.search(r"[:/]([^/]+/[^/]+?)(?:\.git)?$", url)
    return m.group(1) if m else "origin"


def init_labels(repo_root: Path) -> List[str]:
    created: List[str] = []
    for name, color, desc in STUDIO_LABELS:
        _run_gh(["label", "create", name, "--color", color, "--description", desc, "--force"], repo_root)
        created.append(name)
    return created


def _resolve_board_and_wo_dirs(repo_root: Path, vault_dir: Optional[str]) -> Tuple[Path, Path]:
    if vault_dir and Path(vault_dir).is_dir():
        vp = Path(vault_dir)
        return vp / "00-Dieu-Hanh", vp / "04-Phieu-Giao-Viec-AI"
    base = repo_root / ".studio" / "github"
    return base, base / "work_orders"


def sync_github_to_obsidian(repo_root: Path, vault_dir: Optional[str] = None) -> Dict[str, Any]:
    slug = get_remote_slug(repo_root)
    issues_raw = _run_gh(
        [
            "issue",
            "list",
            "--state",
            "open",
            "--limit",
            "50",
            "--json",
            "number,title,labels,author,url,body,updatedAt",
        ],
        repo_root,
    )
    prs_raw = _run_gh(
        [
            "pr",
            "list",
            "--state",
            "open",
            "--limit",
            "30",
            "--json",
            "number,title,headRefName,labels,author,url,isDraft,updatedAt",
        ],
        repo_root,
    )
    issues: List[Dict[str, Any]] = json.loads(issues_raw or "[]")
    prs: List[Dict[str, Any]] = json.loads(prs_raw or "[]")

    board_dir, wo_dir = _resolve_board_and_wo_dirs(repo_root, vault_dir)
    board_dir.mkdir(parents=True, exist_ok=True)
    wo_dir.mkdir(parents=True, exist_ok=True)
    board_path = board_dir / "GitHub-Studio-Board.md"

    now_iso = _utc_now_iso()
    lines: List[str] = [
        "---",
        "tags: [github, studio-board, co-directors]",
        f"synced_at: {now_iso}",
        f"repo: {slug}",
        "---",
        f"# Bảng Điều Phối GitHub — `{slug}`",
        "",
        "Tổng hành dinh đồng bộ giữa **Meta Muse** (qua GitHub Connector) và **Gemini 4 Neon** (trên máy local).",
        "",
        "## Pull Requests Đang Mở",
        "",
        "| PR | Tiêu đề | Nhánh | Tác giả | Nhãn | Cập nhật |",
        "|---|---|---|---|---|---|",
    ]

    if prs:
        for pr in prs:
            lbls = ", ".join(l.get("name", "") for l in pr.get("labels", [])) or "—"
            author = (pr.get("author") or {}).get("login", "unknown")
            draft = " (Draft)" if pr.get("isDraft") else ""
            lines.append(
                f"| [#{pr['number']}]({pr['url']}) | {pr['title']}{draft} | `{pr['headRefName']}` | `{author}` | `{lbls}` | `{str(pr.get('updatedAt', ''))[:10]}` |"
            )
    else:
        lines.append("| — | *(chưa có Pull Request nào đang mở)* | — | — | — | — |")

    lines.extend([
        "",
        "## GitHub Issues Đang Mở",
        "",
        "| Issue | Tiêu đề | Tác giả | Nhãn | Phiếu việc cục bộ |",
        "|---|---|---|---|---|",
    ])

    exported_wos: List[str] = []
    if issues:
        for iss in issues:
            label_names = [l.get("name", "") for l in iss.get("labels", [])]
            lbls = ", ".join(label_names) or "—"
            author = (iss.get("author") or {}).get("login", "unknown")
            num = int(iss["number"])
            is_wo = (
                "type:work-order" in label_names
                or "status:ready-for-worker" in label_names
                or str(iss.get("title", "")).strip().upper().startswith("[WO]")
            )
            wo_ref = "—"
            if is_wo:
                wo_path = wo_dir / f"GH-ISSUE-{num}.md"
                wo_body = _clip_bytes(
                    "\n".join([
                        f"# GH-{num}: {iss['title']}",
                        f"- GitHub URL: {iss['url']}",
                        f"- Labels: {lbls}",
                        "",
                        str(iss.get("body") or "").strip(),
                    ]),
                    1800,
                )
                wo_path.write_text(wo_body + "\n", encoding="utf-8")
                exported_wos.append(str(wo_path))
                wo_ref = f"`GH-ISSUE-{num}.md`"
            lines.append(f"| [#{num}]({iss['url']}) | {iss['title']} | `{author}` | `{lbls}` | {wo_ref} |")
    else:
        lines.append("| — | *(chưa có Issue nào đang mở)* | — | — | — |")

    lines.extend([
        "",
        "## Lệnh Đồng Bộ & Phản Hồi Nhanh",
        "",
        "```bash",
        "# Đồng bộ Issue/PR mới nhất từ GitHub vào Obsidian & xuất phiếu việc",
        "python3 tools/game_studio/dispatch.py gh-sync",
        "",
        "# Bình luận tiến độ / kết quả test lên Issue hoặc PR",
        "python3 tools/game_studio/dispatch.py gh-comment --issue 1 --body \"Đã kiểm tra ổn trên Godot 4.7.2.\"",
        "",
        "# Mở PR gắn sẵn Issue và nhãn chờ Co-Director duyệt",
        "python3 tools/game_studio/dispatch.py gh-open-pr --title \"Fix multi-projectile split\" --issue 1",
        "```",
        "",
    ])
    board_path.write_text("\n".join(lines), encoding="utf-8")

    append_event(repo_root, {
        "ts": now_iso,
        "task": "github-sync",
        "role": "director",
        "model": "github-control-plane",
        "status": "OK",
        "summary": f"open_issues={len(issues)}, open_prs={len(prs)}, exported_wos={len(exported_wos)}",
    })

    return {
        "repo": slug,
        "board_path": str(board_path),
        "open_issues": len(issues),
        "open_prs": len(prs),
        "exported_work_orders": exported_wos,
    }


def post_github_comment(repo_root: Path, number: int, body: str, is_pr: bool = False) -> str:
    kind = "pr" if is_pr else "issue"
    return _run_gh([kind, "comment", str(number), "--body", body], repo_root).strip()


def open_studio_pr(
    repo_root: Path,
    *,
    title: str,
    body: str = "",
    issue_number: Optional[int] = None,
    draft: bool = False,
) -> str:
    pr_body = body.strip()
    if issue_number is not None:
        close_line = f"Closes #{issue_number}"
        pr_body = f"{close_line}\n\n{pr_body}".strip() if pr_body else close_line
    if not pr_body:
        pr_body = "Submitted via Game Studio Co-Director workflow. Pending peer Co-Director review."
    args = ["pr", "create", "--title", title, "--body", pr_body, "--label", "status:ready-for-review"]
    if draft:
        args.append("--draft")
    return _run_gh(args, repo_root, timeout_s=45).strip()

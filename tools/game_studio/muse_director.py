#!/usr/bin/env python3
"""Meta Muse Co-Director pack/ingest workflow (clipboard + Obsidian + event log)."""

from __future__ import annotations

import os
import re
import shutil
import subprocess
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from muse_runner import append_event, format_recent_memory


WO_HEADER_RE = re.compile(r"(?m)^###\s+\[WO-[^\]]+\].*$")
H2_HEADER_RE = re.compile(r"(?m)^##\s+")


def _utc_now_iso() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def _slugify(raw: str) -> str:
    slug = re.sub(r"[^a-z0-9]+", "-", raw.lower()).strip("-")
    return slug[:48] or "session"


def _clip_chars(text: str, max_chars: int) -> str:
    if len(text) <= max_chars:
        return text
    return text[:max_chars].rstrip() + "\n...(trimmed)"


def _clip_bytes(text: str, max_bytes: int) -> str:
    raw = text.encode("utf-8")
    if len(raw) <= max_bytes:
        return text
    return raw[:max_bytes].decode("utf-8", errors="ignore").rstrip()


def copy_to_clipboard(text: str) -> Tuple[bool, str]:
    wl_copy = shutil.which("wl-copy")
    if not wl_copy or not os.environ.get("WAYLAND_DISPLAY"):
        return False, "wl-copy or WAYLAND_DISPLAY unavailable"
    try:
        proc = subprocess.run(
            [wl_copy],
            input=text,
            text=True,
            capture_output=True,
            timeout=5,
            check=False,
        )
        if proc.returncode == 0:
            return True, "copied via wl-copy"
        return False, (proc.stderr or "wl-copy failed").strip()[:120]
    except Exception as exc:
        return False, str(exc)[:120]


def read_from_clipboard() -> Tuple[bool, str]:
    wl_paste = shutil.which("wl-paste")
    if not wl_paste or not os.environ.get("WAYLAND_DISPLAY"):
        return False, "wl-paste or WAYLAND_DISPLAY unavailable"
    try:
        proc = subprocess.run(
            [wl_paste, "--no-newline"],
            text=True,
            capture_output=True,
            timeout=5,
            check=False,
        )
        if proc.returncode == 0 and proc.stdout.strip():
            return True, proc.stdout
        return False, (proc.stderr or "Clipboard is empty").strip()[:120]
    except Exception as exc:
        return False, str(exc)[:120]


def _resolve_director_dirs(repo_root: Path, vault_dir: Optional[str]) -> Tuple[Path, Path]:
    if vault_dir and Path(vault_dir).is_dir():
        vpath = Path(vault_dir)
        d_dir = vpath / "00-Dieu-Hanh" / "Giam-Doc-Muse"
        wo_dir = vpath / "04-Phieu-Giao-Viec-AI"
    else:
        d_dir = repo_root / ".studio" / "director"
        wo_dir = repo_root / ".studio" / "director" / "work_orders"
    d_dir.mkdir(parents=True, exist_ok=True)
    wo_dir.mkdir(parents=True, exist_ok=True)
    return d_dir, wo_dir


def build_director_pack(
    *,
    repo_root: Path,
    topic: str,
    goal: str,
    extra_files: Optional[List[str]] = None,
    vault_dir: Optional[str] = None,
) -> Tuple[Path, str]:
    slug = _slugify(topic)
    d_dir, _ = _resolve_director_dirs(repo_root, vault_dir)
    pack_path = d_dir / f"PACK-{slug}.md"

    sections: List[str] = []
    research_file = repo_root / "docs" / "RESEARCH_AND_VISION.md"
    if research_file.is_file():
        r_text = _clip_chars(research_file.read_text(encoding="utf-8", errors="ignore"), 4500)
        sections.append(f"### Tài liệu nghiên cứu gốc (`docs/RESEARCH_AND_VISION.md`)\n{r_text}")

    roadmap_file = repo_root / "docs" / "ROADMAP.md"
    if roadmap_file.is_file():
        m_text = _clip_chars(roadmap_file.read_text(encoding="utf-8", errors="ignore"), 2500)
        sections.append(f"### Lộ trình hiện tại (`docs/ROADMAP.md`)\n{m_text}")

    recent_mem = format_recent_memory(repo_root, max_events=5, max_bytes=900)
    if recent_mem:
        sections.append(f"### Nhật ký tiến độ gần nhất\n{recent_mem.strip()}")

    for raw_f in extra_files or []:
        fp = Path(raw_f)
        if not fp.is_file():
            fp = repo_root / raw_f
        if fp.is_file():
            f_text = _clip_chars(fp.read_text(encoding="utf-8", errors="ignore"), 6000)
            sections.append(f"### Tệp đính kèm (`{fp.name}`)\n```markdown\n{f_text}\n```")

    context_blob = "\n\n".join(sections) if sections else "(Chưa có tệp ngữ cảnh bổ sung)"

    prompt_text = "\n".join([
        f"# HỒ SƠ CHỈ ĐẠO STUDIO — CHỦ ĐỀ: {topic}",
        "",
        "Bạn đang đóng vai **Giám Đốc Chiến Lược & Thiết Kế Game (Creative Director)** cho dự án **League of Stickman FM (Godot 4.7.2)**, phối hợp cùng **Gemini 4 Neon** (Giám đốc Kỹ thuật duyệt code cuối).",
        "",
        "## Quy tắc bất biến phải giữ",
        "1. Giữ nguyên linh hồn **2D bóng đen + nền nhiều lớp (parallax) + chiêu thức tương phản cao** của Bản 1 (`v6.1.6`). Tuyệt đối không bẻ sang 3D mecha hay hình AI nhòe.",
        "2. Không hệ thống VIP, không tường thể lực, không ép nạp hay tẩy dòng RNG chồng chéo.",
        "3. Mọi đề xuất phải ngắn gọn, thực dụng để đội thợ (Godot 4 / OpenCode / Colab) thi công ngay.",
        "",
        "## Mục tiêu phiên họp này",
        goal.strip(),
        "",
        "## Ngữ cảnh dự án hiện tại",
        context_blob,
        "",
        "## Định dạng trả lời BẮT BUỘC (để hệ thống tự động tách phiếu vào Obsidian)",
        "Hãy trả lời hoàn toàn bằng tiếng Việt rõ ràng theo đúng 3 tiêu đề cấp 2 sau:",
        "",
        "## 1. Quyết Định & Phản Biện (Director Verdict)",
        "- Chốt phương án tốt nhất và lý do tâm lý người chơi.",
        "",
        "## 2. Rủi Ro & Điểm Mù Cần Tránh",
        "- Liệt kê các lỗi thiết kế, cân bằng hoặc kỹ thuật có thể làm hỏng cảm giác đánh Bản 1.",
        "",
        "## 3. Phiếu Giao Việc Cho Đội Thợ",
        "- Tách thành 1–3 phiếu ngắn gọn (mỗi phiếu <= 1.5 KB), BẮT ĐẦU MỖI PHIẾU bằng đúng tiêu đề dạng:",
        "### [WO-1] <Tiêu đề ngắn gọn>",
        "- Tệp được phép sửa:",
        "- Yêu cầu đo được & lệnh kiểm tra Godot 4 (`godot4 --headless --path game --script res://tests/test_runner.gd`)",
        "",
    ])

    pack_path.write_text(prompt_text, encoding="utf-8")
    return pack_path, prompt_text


def _extract_work_orders(reply_text: str) -> List[Tuple[str, str]]:
    matches = list(WO_HEADER_RE.finditer(reply_text))
    extracted: List[Tuple[str, str]] = []
    for idx, match in enumerate(matches):
        start = match.start()
        next_wo = matches[idx + 1].start() if idx + 1 < len(matches) else len(reply_text)
        h2_after = H2_HEADER_RE.search(reply_text, pos=match.end(), endpos=next_wo)
        end = h2_after.start() if h2_after else next_wo
        block = reply_text[start:end].strip()
        if block:
            header_line = match.group(0).strip()
            extracted.append((header_line, _clip_bytes(block, 1800)))
    return extracted


def ingest_director_reply(
    *,
    repo_root: Path,
    topic: str,
    reply_text: str,
    vault_dir: Optional[str] = None,
) -> Dict[str, Any]:
    slug = _slugify(topic)
    now_iso = _utc_now_iso()
    d_dir, wo_dir = _resolve_director_dirs(repo_root, vault_dir)

    decision_path = d_dir / f"DECISION-{slug}.md"
    decision_doc = "\n".join([
        "---",
        "tags: [director, muse, decision]",
        f"topic: {slug}",
        f"ingested_at: {now_iso}",
        "source: meta-muse-web",
        "---",
        "",
        reply_text.strip(),
        "",
    ])
    decision_path.write_text(decision_doc, encoding="utf-8")

    wo_blocks = _extract_work_orders(reply_text)
    wo_paths: List[str] = []
    for idx, (header_line, block) in enumerate(wo_blocks, start=1):
        wo_file = wo_dir / f"MUSE-{slug}-WO-{idx}.md"
        wo_content = "\n".join([
            "---",
            "tags: [work-order, muse-director]",
            f"source_decision: DECISION-{slug}",
            f"created_at: {now_iso}",
            "---",
            "",
            block,
            "",
        ])
        wo_file.write_text(wo_content, encoding="utf-8")
        wo_paths.append(str(wo_file))

    first_nonempty = next((ln.strip("# ").strip() for ln in reply_text.splitlines() if ln.strip()), "Decision recorded")
    summary = f"{first_nonempty[:100]} (work_orders={len(wo_paths)})"
    append_event(repo_root, {
        "ts": now_iso,
        "task": f"director:{slug}",
        "role": "director",
        "model": "meta-muse-web-director",
        "status": "OK",
        "summary": summary,
    })

    return {
        "topic": slug,
        "decision_path": str(decision_path),
        "work_order_paths": wo_paths,
        "work_order_count": len(wo_paths),
        "summary": summary,
    }

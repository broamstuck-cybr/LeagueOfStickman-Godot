#!/usr/bin/env python3
"""Deterministic installer for pinned pure-GDScript Godot 4 addons listed in addons.lock.json."""

from __future__ import annotations

import argparse
import json
import shutil
import sys
import tarfile
import tempfile
import urllib.request
from pathlib import Path
from typing import Any, Dict, List


GAME_DIR = Path(__file__).resolve().parent.parent
LOCK_FILE = GAME_DIR / "addons.lock.json"


def _safe_rel_path(member_name: str, marker: str) -> Path | None:
    clean = member_name.lstrip("./")
    if marker not in clean:
        return None
    idx = clean.find(marker)
    sub = clean[idx + len(marker) :].lstrip("/")
    if not sub:
        return None
    rel = Path(sub)
    if rel.is_absolute() or ".." in rel.parts:
        raise ValueError(f"Unsafe archive path detected: {member_name}")
    return rel


def install_addon(entry: Dict[str, Any], force: bool = False) -> bool:
    name = entry["name"]
    repo = entry["repo"]
    tag = entry["tag"]
    source_subdir = entry["source_subdir"].strip("/")
    target_dir = GAME_DIR / entry["target_dir"]
    stamp_file = target_dir / ".installed_tag"

    if not force and stamp_file.is_file() and stamp_file.read_text(encoding="utf-8").strip() == tag:
        print(f"  [OK] {name} ({tag}) already installed")
        return True

    url = f"https://github.com/{repo}/archive/refs/tags/{tag}.tar.gz"
    print(f"  [DL] Downloading {name} {tag} from {repo}...")

    with tempfile.TemporaryDirectory() as tmp_dir_str:
        tmp_dir = Path(tmp_dir_str)
        tgz_path = tmp_dir / f"{name}.tar.gz"
        req = urllib.request.Request(url, headers={"User-Agent": "los-fm-addon-installer/1.0"})
        with urllib.request.urlopen(req, timeout=60) as resp, tgz_path.open("wb") as out_fh:
            shutil.copyfileobj(resp, out_fh)

        stage_dir = tmp_dir / "stage"
        stage_dir.mkdir(parents=True, exist_ok=True)
        marker = f"/{source_subdir}/"
        extracted = 0

        with tarfile.open(tgz_path, "r:gz") as tf:
            for member in tf.getmembers():
                if member.issym() or member.islnk():
                    continue
                rel = _safe_rel_path(member.name, marker)
                if rel is None:
                    continue
                dest = stage_dir / rel
                if member.isdir():
                    dest.mkdir(parents=True, exist_ok=True)
                elif member.isfile():
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    src_fh = tf.extractfile(member)
                    if src_fh is None:
                        continue
                    with src_fh, dest.open("wb") as out_fh:
                        shutil.copyfileobj(src_fh, out_fh)
                    extracted += 1

        if extracted == 0 or not (stage_dir / "plugin.cfg").is_file():
            raise RuntimeError(f"Expected plugin.cfg not found in {repo}@{tag}:{source_subdir}")

        if target_dir.exists():
            shutil.rmtree(target_dir)
        target_dir.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(stage_dir, target_dir)
        (target_dir / ".installed_tag").write_text(tag + "\n", encoding="utf-8")
        print(f"  [OK] Installed {name} ({tag}, {extracted} files) -> {target_dir.relative_to(GAME_DIR)}")
        return True


def check_addons(entries: List[Dict[str, Any]]) -> int:
    missing = 0
    for entry in entries:
        target_dir = GAME_DIR / entry["target_dir"]
        stamp = target_dir / ".installed_tag"
        tag = entry["tag"]
        cfg_ok = (target_dir / "plugin.cfg").is_file()
        tag_ok = stamp.is_file() and stamp.read_text(encoding="utf-8").strip() == tag
        if cfg_ok and tag_ok:
            print(f"  [OK] {entry['name']} ({tag})")
        else:
            print(f"  [MISSING] {entry['name']} ({tag})")
            missing += 1
    return 0 if missing == 0 else 1


def main() -> int:
    parser = argparse.ArgumentParser(description="Install pinned Godot 4 addons into game/addons/")
    parser.add_argument("--force", action="store_true", help="Re-download and overwrite existing addons")
    parser.add_argument("--check", action="store_true", help="Verify installed addons against addons.lock.json")
    args = parser.parse_args()

    if not LOCK_FILE.is_file():
        print(f"Lock file missing: {LOCK_FILE}", file=sys.stderr)
        return 1

    data = json.loads(LOCK_FILE.read_text(encoding="utf-8"))
    entries = data.get("addons", [])

    if args.check:
        return check_addons(entries)

    print(f"Installing {len(entries)} pinned Godot addons from addons.lock.json...")
    for entry in entries:
        install_addon(entry, force=args.force)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

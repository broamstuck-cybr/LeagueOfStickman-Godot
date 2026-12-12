#!/usr/bin/env python3
"""Split >1 MB JSON DBs into <400 KB read-only shards under docs/db_shards/ for GitHub web readers."""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any, Dict, List

REPO_ROOT = Path(__file__).resolve().parents[2]
DB_DIR = REPO_ROOT / "game" / "data" / "db"
SHARD_DIR = REPO_ROOT / "docs" / "db_shards"
MAX_BYTES = 380_000


def write_dict_shards(
    prefix: str,
    section_name: str,
    mapping: Dict[str, Any],
    out_files: List[Dict[str, Any]],
) -> None:
    keys = list(mapping.keys())
    chunk: Dict[str, Any] = {}
    part_idx = 1

    def flush(cur: Dict[str, Any], idx: int) -> None:
        fname = f"{prefix}_{section_name}_{idx:02d}.json"
        payload = json.dumps({section_name: cur}, ensure_ascii=False, indent=2) + "\n"
        target = SHARD_DIR / fname
        target.write_text(payload, encoding="utf-8")
        out_files.append({"file": fname, "bytes": target.stat().st_size, "count": len(cur)})

    for k in keys:
        chunk[k] = mapping[k]
        est = len(json.dumps({section_name: chunk}, ensure_ascii=False))
        if est >= MAX_BYTES and len(chunk) > 1:
            last_v = chunk.pop(k)
            flush(chunk, part_idx)
            part_idx += 1
            chunk = {k: last_v}

    if chunk:
        flush(chunk, part_idx)


def main() -> int:
    SHARD_DIR.mkdir(parents=True, exist_ok=True)
    for old in SHARD_DIR.glob("*.json"):
        old.unlink()

    manifest: List[Dict[str, Any]] = []

    equip = json.loads((DB_DIR / "equipment.json").read_text(encoding="utf-8"))
    write_dict_shards("equipment", "sets", equip.get("sets", {}), manifest)
    write_dict_shards("equipment", "items", equip.get("items", {}), manifest)
    write_dict_shards("equipment", "drops", equip.get("drops", {}), manifest)

    missions = json.loads((DB_DIR / "missions.json").read_text(encoding="utf-8"))
    chapters_path = SHARD_DIR / "missions_chapters_01.json"
    chapters_path.write_text(
        json.dumps({"chapters": missions.get("chapters", [])}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    manifest.append(
        {"file": chapters_path.name, "bytes": chapters_path.stat().st_size, "count": len(missions.get("chapters", []))}
    )
    write_dict_shards("missions", "missions", missions.get("missions", {}), manifest)

    lines = [
        "# Sharded DB Reference (`< 400 KB` per file for GitHub Readers)",
        "",
        "Godot runtime reads the full `game/data/db/equipment.json` and `game/data/db/missions.json`.",
        "This directory provides identical read-only slices under `400 KB` so web-based agents (such as Meta Muse via GitHub Connector) can inspect every record without hitting the `1 MB` file size limit.",
        "",
        "| File | Entries | Size (KB) |",
        "|---|---|---|",
    ]
    for entry in manifest:
        lines.append(f"| [`{entry['file']}`]({entry['file']}) | {entry['count']} | {entry['bytes'] / 1024:.1f} |")

    (SHARD_DIR / "README.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Generated {len(manifest)} shards under {SHARD_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

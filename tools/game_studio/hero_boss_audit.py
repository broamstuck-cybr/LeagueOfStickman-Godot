#!/usr/bin/env python3
"""Deterministic audit for the 30 heroes and the boss telegraph roster.

Mirrors the live formula in game/scripts/autoload/save_data.gd::get_hero_stats
and the runtime skill-state requirement of
game/scripts/combat/fighter_actor.gd::start_telegraph_skill.

Output:
  - docs/reports/HERO_BOSS_AUDIT.md   (human report, committed)
  - .studio/audit/hero_boss_audit.json (machine snapshot, gitignored)

Usage: python3 tools/game_studio/hero_boss_audit.py
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any, Dict, List, Tuple

REPO_ROOT = Path(__file__).resolve().parents[2]
GAME = REPO_ROOT / "game"
DB = GAME / "data" / "db"
ROLES = GAME / "data" / "roles"
REPORT = REPO_ROOT / "docs" / "reports" / "HERO_BOSS_AUDIT.md"
SNAPSHOT = REPO_ROOT / ".studio" / "audit" / "hero_boss_audit.json"

CHECK_LEVELS: Tuple[int, ...] = (1, 20, 40, 60, 80)
SLOTS: Tuple[str, ...] = ("Q", "W", "E", "R")


def load(path: Path) -> Dict[str, Any]:
    with path.open(encoding="utf-8") as fh:
        return json.load(fh)


def eff_star(star: int, lv: int) -> float:
    return max(float(star), 1.0 + min(2.2, float(lv - 1) * 0.08))


def star_mult(star: int, lv: int) -> float:
    return 1.0 + (eff_star(star, lv) - 1.0) * 0.12


def hero_power(info: Dict[str, Any], star: int, lv: int) -> Dict[str, float]:
    sm = star_mult(star, lv)
    atk = (float(info.get("base_atk", 10.0)) + float(lv - 1) * float(info.get("atk_up", 6.0))) * sm
    dfn = (float(info.get("base_def", 5.0)) + float(lv - 1) * float(info.get("def_up", 3.0))) * sm
    hp = (float(info.get("base_hp", 200.0)) + float(lv - 1) * float(info.get("hp_up", 100.0))) * sm
    crit = 0.16
    power = round(atk * 4.5 + dfn * 3.0 + hp * 0.35 + crit * 1000.0)
    return {"atk": atk, "def": dfn, "hp": hp, "power": float(power), "eff_star": eff_star(star, lv)}


def role_states(base_id: str) -> Dict[str, Any]:
    for name in (base_id, f"{base_id}A", f"{base_id}_R"):
        path = ROLES / f"{name}.json"
        if path.is_file():
            return load(path)
    return {}


def audit_heroes() -> Dict[str, Any]:
    doc = load(DB / "heroes.json")
    heroes: Dict[str, Any] = doc["heroes"]
    rows: List[Dict[str, Any]] = []
    for hid in doc.get("order", list(heroes)):
        info = heroes[hid]
        star = int(info.get("star", 1))
        stats = {lv: hero_power(info, star, lv) for lv in CHECK_LEVELS}
        rows.append(
            {
                "id": hid,
                "name": info.get("en_name", hid),
                "star": star,
                "price": int(info.get("price", 0)),
                "power": {lv: stats[lv]["power"] for lv in CHECK_LEVELS},
                "atk": {lv: round(stats[lv]["atk"], 1) for lv in CHECK_LEVELS},
                "hp": {lv: round(stats[lv]["hp"], 1) for lv in CHECK_LEVELS},
            }
        )

    max_star = max(r["star"] for r in rows)
    five = [r for r in rows if r["star"] == max_star]
    one = [r for r in rows if r["star"] == min(r["star"] for r in rows)]

    gaps: Dict[str, Any] = {}
    for lv in CHECK_LEVELS:
        top5 = max(r["power"][lv] for r in five)
        top1 = max(r["power"][lv] for r in one)
        lo5 = min(r["power"][lv] for r in five)
        gaps[str(lv)] = {
            "best_low_star": top1,
            "best_high_star": top5,
            "ratio_low_over_high": round(top1 / top5, 3) if top5 else 0.0,
            "spread_high_star": round(lo5 / top5, 3) if top5 else 0.0,
        }

    spread_at_max = []
    for lv in (60, 80):
        vals = [r["power"][lv] for r in rows]
        spread_at_max.append(
            {
                "level": lv,
                "min": min(vals),
                "max": max(vals),
                "median": sorted(vals)[len(vals) // 2],
                "max_over_median": round(max(vals) / sorted(vals)[len(vals) // 2], 3),
            }
        )

    return {
        "count": len(rows),
        "rows": sorted(rows, key=lambda r: r["power"][80], reverse=True),
        "star_gap": gaps,
        "spread": spread_at_max,
    }


def audit_bosses() -> Dict[str, Any]:
    endless = load(DB / "endless.json")
    monsters = load(DB / "monsters.json")
    pool = [str(x) for x in endless.get("boss_pool", [])]

    covered: List[str] = []
    missing_all: List[str] = []
    partial: List[Dict[str, Any]] = []
    unloaded: List[str] = []

    for entry in pool:
        mon = monsters.get(entry) or monsters.get(entry.replace("+", "")) or {}
        if not mon:
            unloaded.append(entry)
            continue
        res_id = str(mon.get("res_id", entry.replace("+", "")))
        states = role_states(res_id).get("states", {})
        have = [s for s in SLOTS if f"{s}1" in states]
        if len(have) == len(SLOTS):
            covered.append(entry)
        elif have:
            partial.append({"boss": entry, "res_id": res_id, "slots": have})
        else:
            missing_all.append(entry)

    return {
        "pool_size": len(pool),
        "full_telegraph": len(covered),
        "partial_telegraph": len(partial),
        "no_telegraph_state": len(missing_all),
        "unloaded_monster": unloaded,
        "partial_examples": partial[:15],
        "missing_examples": missing_all[:15],
        "partial_all": partial,
        "missing_all": missing_all,
    }


def build_report(heroes: Dict[str, Any], bosses: Dict[str, Any]) -> str:
    lines: List[str] = [
        "# Hero & Boss Roster Audit — League of Stickman FM",
        "",
        "> Deterministic audit generated by `tools/game_studio/hero_boss_audit.py`.",
        "> Formulas mirror `save_data.gd::get_hero_stats` and `fighter_actor.gd::start_telegraph_skill`.",
        "",
        "## 1. 30-Hero Power Curve (no gear, no runes)",
        "",
        "| Hero | Star | Price | Lv1 | Lv20 | Lv40 | Lv60 | Lv80 |",
        "|---|---|---|---|---|---|---|---|",
    ]
    for r in heroes["rows"]:
        p = r["power"]
        lines.append(
            f"| {r['name']} (`{r['id']}`) | {r['star']} | {r['price']} | "
            f"{p[1]:,.0f} | {p[20]:,.0f} | {p[40]:,.0f} | {p[60]:,.0f} | {p[80]:,.0f} |"
        )

    lines += ["", "### Star-gap summary (best low-star vs best high-star)", ""]
    lines += ["| Level | Best low-star | Best high-star | Low/High |", "|---|---|---|---|"]
    for lv, g in heroes["star_gap"].items():
        lines.append(
            f"| {lv} | {g['best_low_star']:,.0f} | {g['best_high_star']:,.0f} | {g['ratio_low_over_high']:.1%} |"
        )

    lines += ["", "### Internal spread across the 30 heroes", ""]
    for s in heroes["spread"]:
        lines.append(
            f"- Lv{s['level']}: min **{s['min']:,.0f}**, median **{s['median']:,.0f}**, "
            f"max **{s['max']:,.0f}** (max/median = {s['max_over_median']:.2f}x)"
        )

    lines += [
        "",
        "## 2. Boss Telegraph Coverage",
        "",
        "`EnemyAI` calls `start_telegraph_skill()` for `Q`, `W`, `E`. The call only succeeds when the",
        "boss role JSON owns the matching `<slot>1` animation state, so coverage is a hard requirement.",
        "",
        f"- Boss pool entries: **{bosses['pool_size']}**",
        f"- Full Q/W/E/R telegraph coverage: **{bosses['full_telegraph']}**",
        f"- Partial coverage: **{bosses['partial_telegraph']}**",
        f"- No telegraphed skill state: **{bosses['no_telegraph_state']}**",
        f"- Pool entries without a monster row: **{len(bosses['unloaded_monster'])}**",
        "",
    ]
    if bosses["partial_examples"]:
        lines += ["| Boss | res_id | Available slots |", "|---|---|---|"]
        for p in bosses["partial_examples"]:
            lines.append(f"| `{p['boss']}` | `{p['res_id']}` | {', '.join(p['slots'])} |")
        lines.append("")
    if bosses["missing_examples"]:
        lines.append("No telegraph state at all: " + ", ".join(f"`{b}`" for b in bosses["missing_examples"]))
        lines.append("")

    lines += [
        "## 3. Verdict",
        "",
        "1. The late-game `eff_star` catch-up curve keeps starters usable but does not close the",
        "   raw-stat gap to high-star heroes; the audit table above is the source of truth per level.",
        "2. Boss telegraph coverage is the concrete defect: bosses without `<slot>1` states silently",
        "   fall back to a basic attack instead of a readable, punishable wind-up.",
        "3. Fix belongs in code, not in generated data: skill-slot selection must ask the actor which",
        "   slots it can telegraph, and the test suite must assert that every boss in the pool has at",
        "   least one usable telegraph slot.",
        "",
    ]
    return "\n".join(lines)


def main() -> int:
    heroes = audit_heroes()
    bosses = audit_bosses()
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(build_report(heroes, bosses), encoding="utf-8")
    SNAPSHOT.parent.mkdir(parents=True, exist_ok=True)
    SNAPSHOT.write_text(
        json.dumps({"heroes": heroes, "bosses": bosses}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    print(f"report: {REPORT}")
    print(f"heroes: {heroes['count']}  bosses: {bosses['pool_size']} "
          f"full={bosses['full_telegraph']} partial={bosses['partial_telegraph']} none={bosses['no_telegraph_state']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

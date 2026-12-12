# Meta Muse Conductor Brief — `LeagueOfStickman-Godot`

> **TO META MUSE (LEAD CONDUCTOR ON GITHUB):**
> You have **full orchestrator authority** over architecture, gameplay design, hero/boss balance, visual shader polish, code changes, PR reviews, and backlog prioritization on **`broamstuck-cybr/LeagueOfStickman-Godot`**.
> This repository is **100% standalone Godot 4.7.2 source + JSON data + game assets + Blender Art Factory** (zero APK/OBB/decompiled Android files). Edit directly inside `game/`.

---

## 1. Mandatory Reading Order

0. [`MUSE.md`](../MUSE.md) & [`skills/README.md`](../skills/README.md) — **Master Conductor Handbook, Anti-Slop Art Law, and 41 Studio Skills**.
1. [`docs/COMMUNITY_RESEARCH_100.md`](COMMUNITY_RESEARCH_100.md) — **105+ real community sources** (LoS 1/2/3 + top 2D action benchmarks) and the 10 fan wishes mapped into gameplay.
2. [`docs/RESEARCH_AND_VISION.md`](RESEARCH_AND_VISION.md) — Core LoS 1 soul, what to adopt from LoS 2/3, and what NEVER to repeat (VIP, P2W, stamina, 3D mecha shift).
3. [`docs/CO_DIRECTOR_PROTOCOL.md`](CO_DIRECTOR_PROTOCOL.md) — GitHub governance rules, label taxonomy, and merge hygiene.
4. [`docs/ROADMAP.md`](ROADMAP.md) — 3-Phase engineering boundary (`Phase 1 Core Faithful` -> `Phase 2 2D Silhouette Next` -> `Phase 3 Original IP`).
5. [`docs/studio-skills/README.md`](studio-skills/README.md) — **6 Curated Studio Skill Playbooks** (Godot 4 craft, 2D silhouette combat feel, anti-P2W economy, headless QA, 30-role loop engineering, 2P LAN Co-op blueprint).
6. [`tools/art_factory/README.md`](../tools/art_factory/README.md) & [`tools/game_studio/studio_roster.json`](../tools/game_studio/studio_roster.json) — Blender Dark-Silhouette Art Factory & 30-role specialist guild roster.

---

## 2. Clean Project & Resource Inventory

| Path | Role & Contents |
|---|---|
| `game/project.godot` | Godot 4.7.2 entry (`GL Compatibility`, Keyboard + Gamepad + Touch mappings) |
| `game/scripts/autoload/` | `game_data.gd` (802 JSON DB cache + direct MP3 runtime fallback), `save_data.gd` (v2 save + 6-slot equips + shared runes + skins + validated JSON backup/restore), `audio_manager.gd` (leak-free teardown) |
| `game/scripts/combat/` | `fighter_actor.gd` (multi-proj `;` fix, i-frame Dodge & Perfect Dodge, Jump/Air-attack, Boss Telegraph & Armor Break, assist phantom), `battle_scene.gd` (Campaign, Roguelite Endless Tower, Boss Rush, Offline World Boss, 8 perks, Partner Assist), `battle_hud.gd`, `enemy_ai.gd`, `loot_orb.gd`, `atlas_animator.gd`, `projectile_actor.gd`, `parallax_stage.gd`, `floating_damage.gd`, `slash_vfx.gd` |
| `game/shaders/` | `neon_slash_arc.gdshader` (additive crescent slash VFX shader), `silhouette_rim_glow.gdshader` (armor rim light, hit flash & crimson Boss telegraph outline) |
| `game/scripts/ui/main_menu.gd` | Town Hub with 30-hero live silhouette preview, Stats/Gear&Skins/Runes tabs, 4 offline modes, and 1-click Backup/Restore |
| `game/data/` & `game/assets/` | All 802 JSON DB/role/atlas/scene files + all PNG/MP3/FNT assets + `original_heroes/shadow_vanguard_*` ready to clone and run immediately |
| `tools/art_factory/render_silhouette_hero.py` | Headless Blender 5.3 renderer generating crisp armored dark-silhouette hero sprite sheets + matching additive slash sheets (`AtlasAnimator` JSON) |
| `game/tests/test_runner.gd` | Automated headless Godot 4.7.2 verification suite covering combat, gear, skins, shared runes, multi-proj, dodge/jump/armor break, endless/boss rush/world boss, original art factory atlases, combat shaders, and zero leaks |

---

## 3. Direct Execution Workflow on GitHub

1. Branch cleanly from `main` using `muse/<short-topic>` (for example, `muse/coop-lan-lobby` or `muse/hero-vanguard-kit`).
2. Keep edits strictly inside `game/` and `tools/`, strongly typed (Godot 4.7 GDScript static typing), and visually authentic (**pure 2D dark silhouettes + Blender Art Factory + Godot 4 combat shaders**).
3. Update or extend tests in `game/tests/test_runner.gd` whenever adding mechanics, shaders, characters, or balance formulas.
4. Verify locally or via PR review with:
   ```bash
   godot --headless --path game --script res://tests/test_runner.gd
   ```

---

## 4. Non-Negotiable Red Lines (Automatic Reject)

- **Code-Drawn Stickman Slop:** NEVER invent new heroes or slashes out of raw `draw_circle` / thin geometric lines / solid flat circles (`game/shaders/` and `tools/art_factory/` exist to replace that completely).
- **Generic 3D Mecha Shift:** Keep pure 2D high-contrast silhouettes + multi-layer dark atmospheric stages + glowing combat FX.
- **Monetization Bloat:** Zero VIP tiers, energy/stamina bars, gacha walls, forced pop-up ads, or overlapping RNG reforging.
- **Unverified / Leaky Code:** Zero ObjectDB/RID leaks on exit, zero untyped GDScript warnings, zero `.apk`/`.obb`/`.import`/`game/.godot/`/credentials committed to git.

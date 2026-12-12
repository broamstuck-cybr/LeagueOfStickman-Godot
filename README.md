# League of Stickman (Godot 4 Edition)

Standalone **Godot 4.7.2** 2D dark-silhouette action RPG workspace built cleanly from structured JSON game databases, frame-accurate sprite sheets, Godot 4 additive combat shaders, and a Blender 3D-to-2D armored silhouette art factory.

> **Mandatory Context for All Contributors & AI Agents:**
> Read [`MUSE.md`](MUSE.md), [`docs/COMMUNITY_RESEARCH_100.md`](docs/COMMUNITY_RESEARCH_100.md), [`docs/RESEARCH_AND_VISION.md`](docs/RESEARCH_AND_VISION.md), and [`skills/README.md`](skills/README.md) before modifying gameplay, balance, visuals, or UI systems.

## Highlights

- **Pure 2D High-Contrast Dark-Silhouette Combat:** Pitch-black hero/enemy silhouettes over layered atmospheric backdrops with vivid additive slash trails, camera impact kick, hitstop freeze frames, floating damage numbers, and 60 FPS input responsiveness.
- **Complete Offline RPG & Roguelite Modes:**
  - **Campaign:** Structured multi-chapter stages with multi-wave combat and Boss fights (`game/data/db/missions.json`).
  - **Roguelite Endless Tower:** 180 floors with 3-card Shadow Blessing picks (`8` perks) every wave milestone.
  - **Boss Rush & Offline World Boss:** Sequential 5-boss gauntlets and offline boss damage challenges.
  - **6-Slot Equipment, 12 Playable Alt Skins & Shared Account Runes:** Ground-drop loot orbs, 2/4/6 set bonuses, and transparent offline save backup/restore (`SaveData`).
- **Modern Combat Depth (Zero P2W / Zero VIP / Zero Stamina):**
  - Cancel-window **Dash / Dodge (`0.28s` i-frames)** and **Perfect Dodge** (`-1.5s` cooldown + `+35%` counter bonus).
  - **Jump & Air-Dive Attacks**, **Partner Assist**, crimson **Boss Telegraphs**, and **Gold Armor Break** staggers (`2.4s`, `1.5x` damage).
  - Native **Keyboard + Gamepad + Touch** input mappings.
- **Clean Original Visual Pipeline (`tools/art_factory/` + `game/shaders/`):**
  - Headless Blender script (`tools/art_factory/render_silhouette_hero.py`) renders new armored dark-silhouette heroes and matching additive slash sheets straight into `AtlasAnimator` format (`shadow_vanguard` included as the flagship template).
  - GL-Compatibility-safe Godot 4 shaders (`game/shaders/neon_slash_arc.gdshader`, `game/shaders/silhouette_rim_glow.gdshader`) and reusable `SlashVFX` node replace crude code-drawn shapes.

## Repository Structure

```text
game/
  project.godot                 Godot 4.7.2 project definition (GL Compatibility)
  addons.lock.json              Pinned open-source addons (beehave, gdUnit4, phantom_camera)
  scenes/                       MainMenu & BattleScene (.tscn)
  scripts/
    autoload/                   GameData, SaveData (v2 + backup/restore), AudioManager
    combat/                     FighterActor, EnemyAI, BattleScene, BattleHUD, AtlasAnimator,
                                ProjectileActor, LootOrb, ParallaxStage, FloatingDamage, SlashVFX
    ui/                         MainMenu Town Hub
  shaders/                      neon_slash_arc.gdshader, silhouette_rim_glow.gdshader
  tests/                        Headless verification suite (res://tests/test_runner.gd)
  data/                         802 structured JSON databases, roles, atlases, and scenes
  assets/                       Sprites, UI textures, parallax layers, SFX/BGM, and original_heroes/
tools/
  art_factory/                  Headless Blender 3D-to-2D silhouette & slash generator
  game_studio/                  30-role studio roster, GitHub sync, and verification runners
docs/                           Community research (105+ sources), vision, roadmap, playbooks
skills/                         41 curated Godot 4 & game craft skill manuals
MUSE.md                         Lead Conductor handbook and visual anti-slop rules
```

## Quick Start (Zero Extraction Needed)

1. Run the game directly in **Godot 4.7+**:

```bash
godot --path game
```

2. Run the automated headless verification suite (on a fresh clone, run `--import` once first so Godot caches global script classes):

```bash
godot --headless --path game --import
godot --headless --path game --script res://tests/test_runner.gd
```

3. Generate a new armored dark-silhouette hero sprite sheet via headless Blender:

```bash
blender --background --factory-startup --python tools/art_factory/render_silhouette_hero.py -- \
  --hero-id shadow_vanguard \
  --accent-hex 1CE6FF \
  --out-dir game
```

## Studio Governance & Quality Checks

- **Zero AI Slop Graphics:** Agents must never draw characters, enemies, or weapon slashes using bare `draw_circle` or plain stick `Polygon2D` wireframes. Use `tools/art_factory/render_silhouette_hero.py` for new character sprites and `game/shaders/` for combat VFX.
- **Zero P2W Mechanics:** Never introduce VIP tiers, stamina walls, gacha lockouts, or forced ads.
- **License:** Original Godot code, shaders, tooling, and documentation are licensed under the MIT License (`LICENSE`).

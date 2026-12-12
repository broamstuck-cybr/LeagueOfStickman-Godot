# Blender Dark-Silhouette Hero Art Factory (`tools/art_factory/`)

Headless Blender 5.x 3D-to-2D sprite sheet generator for **League of Stickman (Godot 4 Edition)**.
Replaces crude procedural `draw_circle` / thin stick geometry with consistent armored dark-silhouette heroes and synchronized additive neon slash trails ready for `AtlasAnimator`.

## Generate a Hero Sprite Sheet Pair (`role` + `effup`)

Run from the repository root:

```bash
blender --background --factory-startup --python tools/art_factory/render_silhouette_hero.py -- \
  --hero-id shadow_vanguard \
  --accent-hex 1CE6FF \
  --out-dir game
```

### Arguments

| Flag | Default | Description |
|---|---|---|
| `--hero-id` | `shadow_vanguard` | Output prefix for PNG sprite sheets and atlas JSON files |
| `--accent-hex` | `1CE6FF` | Glow color (eyes, scarf, pauldron rim, blade edge, slash arc) |
| `--out-dir` | `game` | Target Godot directory (`assets/original_heroes/` and `data/atlases/`) |
| `--frame-size` | `256` | Pixel size per animation frame cell (`256x256`) |
| `--samples` | `12` | Cycles CPU samples per frame |

### Output Files

- `game/assets/original_heroes/<hero_id>_role.png` — 16 armored silhouette frames (`stand_00`..`stand_07`, `attack_00`..`attack_07`)
- `game/assets/original_heroes/<hero_id>_effup.png` — 5 synchronized glowing crescent slash frames (`attack_02`..`attack_06`)
- `game/data/atlases/<hero_id>_role.json` — `AtlasAnimator`-ready metadata
- `game/data/atlases/<hero_id>_effup.json` — `AtlasAnimator`-ready additive slash metadata

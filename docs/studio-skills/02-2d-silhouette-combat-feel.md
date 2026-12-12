# Playbook 02 — Pure 2D Silhouette Combat Feel & Anti-Slop UI

## Core Aesthetic & Game Feel Rules

1. **Pure 2D Black Silhouette Identity:**
   - Keep sharp black stickman silhouettes (`AtlasAnimator`) over atmospheric dark parallax stages (`parallax_stage.gd`) with high-contrast skill trails, grounded oval contact shadows (scaling dynamically with `_air_y`), and zero generic 3D mecha clutter.
2. **Input Flow & Cancel Windows:**
   - Normal combo chains (`A1 -> A2 -> A3 -> A4 -> A5`) honor early input buffering (`_combo_buffered`) and `c` cancel flags.
   - `request_dodge()` may cancel basic attacks and late recovery frames cleanly, granting `0.28s` i-frames and triggered **Perfect Dodge** (`+35%` counter damage buff + `1.5s` skill CD shave + brief dramatic slow-mo).
3. **Readable Boss Craft (Zero Unfair 1-Shots):**
   - Heavy Boss skills enter `start_telegraph_skill(slot)` for `~0.42s` with a high-contrast crimson ring (`_telegraph_ring`) and HUD alert before active hitboxes spawn.
   - Bosses & heavy elites initialize a Gold Armor bar (`max_armor = maxf(80.0, max_hp * 0.28)`). Breaking Armor inflicts `2.4s` Stagger (`1.5x` incoming damage + hitstop + shake `"3"`).
4. **Hitstop & Camera Shake:**
   - Honor original `combat_fx.json` `hit_levels` (`freeze_frames / 60.0`) and discrete `shake` waveforms paired with damped forward camera lead (`75 px` ahead of player facing).
5. **Anti-Slop UI Craft:**
   - Keep combat HUD buttons unambiguous (`ATK`, `Q/W/E/R`, `DODGE`, `JUMP`, `SWAP`, `ASSIST`), well-spaced to avoid accidental mis-taps, and free of popup spam or marketing copy.

# Playbook 01 — Godot 4.7.2 & GDScript Craft

## Non-Negotiable Coding Standards

1. **Strict Static Typing:** Type all member vars, parameters, return values, and explicit `.get()` casts (`var stats: Dictionary = ...`, `float(...)`, `int(...)`). Never leave `Variant` type inference errors that fail headless loading.
2. **Preload Over Global Cache Reliance:** New helper scripts instantiated dynamically from `battle_scene.gd` or tests should be loaded via `const MyScript := preload("res://...")` so CI or fresh clones without an imported `.godot/global_script_class_cache.cfg` parse cleanly on first launch.
3. **JSON Error Safety:** Validate save/config JSON payloads with `var parser := JSON.new(); if parser.parse(raw) != OK: return false` before applying mutations.
4. **Zero-Leak Teardown:**
   - Stop and clear audio streams in `AudioManager.stop_all()` during automated teardown.
   - Free runtime texture/audio caches via `GameData.clear_runtime_caches()` before quitting tests.
   - Guard `.tick_combat()` against `is_queued_for_deletion()` because Godot frees queued nodes at end-of-frame.
5. **Preserve Layer Separation:**
   - Gameplay logic lives strictly in `game/scripts/`.
   - Structured assets (`game/assets/`) and JSON databases (`game/data/`) live directly inside this standalone repository so Godot runs cleanly on a fresh clone with zero extra extraction steps.
   - Never hardcode local machine paths in `.gd` or `.py` files; always use `res://`, `user://`, or `Path(__file__).resolve()`.

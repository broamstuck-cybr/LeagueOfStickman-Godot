---
name: game-systems-craft
description: "Commercial 3D/2D game systems craft: Core Game Loop, Game Feel/Juice, economy balance, Vertical Slice architecture (Three.js/WebGL, Godot 4, Unity), and Blender MCP .glb asset contracts."
---

# Game Systems Craft (Three.js/WebGL · Godot 4 · Unity)

Commercial-grade game design & engineering discipline for solo/multi-agent studios. Goal: ship a **playable, responsive, cohesive Vertical Slice** — never disconnected boilerplate or unplayable AI slop.

## 1. Mandatory Pre-Code Contract (`.studio/DESIGN_BIBLE.md`)
Before writing gameplay or generating 3D assets, lock a `<= 2.5 KB` contract covering:
- **Core Loop (30 seconds):** Action -> Immediate Feedback (visual + audio + tactile) -> Reward/Progression -> Next Decision.
- **Game Feel ("Juice") Baseline:** Input buffering, coyote time (platformers), subtle camera shake/easing, hitstop/impact flash, distinct SFX hooks, crisp HUD contrast.
- **Target Engine & Constraints:**
  - **Three.js / WebGL (Default Web):** 60 FPS on mid-range laptop, draw calls `< 100`, single `.glb` `< 15 MB`, prop `< 10k tris`, hero `< 30k tris`, DPR capped `<= 2`, `ResizeObserver` + `prefers-reduced-motion`.
  - **Godot 4 (Default Native/Desktop/Mobile):** Clean scene tree (`.tscn`), typed GDScript/C#, signal-driven decoupling (call down, signal up), autoload singletons only for global buses/state, `.glb` auto-import with collision shapes.
  - **Unity (Optional):** ScriptableObjects for tunable balance data, clean prefab boundaries, Addressables/URP budgets.

## 2. Two-Tier Asset-to-Engine Boundary (Blender MCP <-> Engine)
- **Blender MCP tier (`blender-3d-artist`):** Owns modeling, CC0 import, PBR materials, UV, transform apply (`scale=1`), glTF 2.0 Y-up export (`1 unit = 1m`), and `scripts/godot4-headless-test` exit `0`.
- **Engine tier (`web-frontend-builder` / `code-surgeon`):** Owns physics, input controller, camera rig, lighting/post-processing, HUD, audio triggers, save/load, and performance telemetry (FPS / draw calls / heap).
- **Never mix responsibilities:** Engine code loads versioned `.glb` paths defined in the contract; placeholder primitives (`BoxGeometry` / `CSGBox3D`) are strictly tagged `[PLACEHOLDER]` and replaced before vertical-slice sign-off.

## 3. Commercial Blind Spots Specific to Games
- **Difficulty & Economy Tuning:** Extract all speeds, cooldowns, HP, prices, and drop rates into a single JSON/config table (never hardcoded magic numbers).
- **Save/Load & State Integrity:** Versioned save schema (`schemaVersion`), safe fallback on corrupt save, pause/resume on tab blur (`visibilitychange`).
- **Controls & Accessibility:** Remappable/clear controls overlay, mouse/keyboard + touch/gamepad fallback where applicable, audio mute toggle, colorblind-safe silhouettes.
- **Asset Licensing:** Log license origin (`procedural` / `CC0 PolyHaven` / `generated`) in `.studio/ASSET_MANIFEST.json` for every commercial asset.

## 4. Verification Gate (Vertical Slice Proof)
1. `python3 <STUDIO_ROOT>/scripts/godot4-headless-test --project <dir>` -> `exit 0`.
2. `godot4-headless-test game-3d --project <dir>` -> `exit 0` (build/typecheck/tests + 3D asset gate).
3. Zero console/runtime errors, playable 60s core loop verified visually (Playwright/viewport screenshots) and playtested by human before merge.

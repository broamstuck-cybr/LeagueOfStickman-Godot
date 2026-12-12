# Playbook 06 — 2P LAN Co-op & Phase 3 Original IP Blueprint

## 1. Phase 2 Frontier: Responsive 2-Player Co-op (`ENetMultiplayerPeer`)

When Conductor Muse architects real 2P Co-op, keep it lightweight, offline-capable (LAN/Wi-Fi), and faithful to the original canceled local Bluetooth promise:
- **Authority Model:** Host peer (`server`, ID `1`) runs authoritative wave progression, RNG loot drops, and enemy AI; Client peer sends local inputs (`move`, `attack`, `dodge`, `jump`, `Q/W/E/R`) and runs responsive local animation prediction.
- **Keep Offline Single-Player Untouched:** Co-op lobbies must live behind an opt-in **"LAN Co-op (Host / Join)"** panel so offline solo Campaign/Endless/Boss Rush launches with zero extra clicks or network permissions required.
- **State Sync Packet (30 Hz tick):** Broadcast compact snapshots: hero positions, state names, HP/Armor, active Boss telegraph state, and deterministic seed IDs.

## 2. Phase 3 Horizon: Clean Original IP Separation (`Original IP`)

Because `game/scripts/` is completely data-driven:
1. Keep all script behavior driven by JSON keys (`roles/*.json`, `heroes.json`, `monsters.json`) instead of hardcoded character IDs wherever possible (move any leftover starter IDs like `"1042"` into `heroes.json` flags such as `"starter": true` as Phase 3 nears).
2. Before any public commercial release on Steam, itch.io, or mobile stores: replace `game/assets/` and `game/data/` with original 2D black-silhouette rigs, original SFX, and original lore while reusing 100% of the Godot combat engine and headless test suite.

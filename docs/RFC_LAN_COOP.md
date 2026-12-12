# RFC — Opt-in 2P LAN Co-op for League of Stickman FM (Phase 2)

Status: **Proposed** · Owner: support engineering · Scope: `game/scripts/net/` (new), opt-in only

## 1. Non-negotiable constraints

1. **Offline single-player is the default path and stays byte-identical.** No autoload opens a socket
   unless the player picks *LAN Co-op → Host* or *Join*. Campaign, Endless, Boss Rush and World Boss
   keep launching with zero network permission prompts.
2. No accounts, no telemetry, no WAN relay. `ENetMultiplayerPeer` binds to the local interface only.
3. The 2D silhouette feel is untouched: hitstop, shake, camera zoom and frame data stay host-local
   and are **not** networked as effects, only as state.
4. Zero P2W surface: co-op does not change drop rates, currency or hero power.

## 2. Authority model

| Role | Peer ID | Owns |
|---|---|---|
| Host | `1` | Wave progression, enemy AI, RNG seeds, loot rolls, boss armor state, damage resolution |
| Client | `2..N` | Its own input sampling, local animation prediction, HUD |

The client never mutates shared state. It sends inputs; the host resolves them and broadcasts
snapshots. This keeps the existing `FighterActor`/`EnemyAI` code authoritative on one machine.

## 3. Transport

```gdscript
# game/scripts/net/coop_session.gd (sketch)
var peer := ENetMultiplayerPeer.new()

func host(port: int = 24590) -> Error:
    return peer.create_server(port, 1)          # 1 client for v1

func join(ip: String, port: int = 24590) -> Error:
    return peer.create_client(ip, port)

# call once, only when the co-op panel is confirmed:
multiplayer.multiplayer_peer = peer
```

* Tick rate: **30 Hz** snapshots, inputs sent every render frame with sequence numbers.
* Channels: `0` = reliable (lobby, wave start, perk choice), `1` = unreliable-ordered (inputs, snapshots).

## 4. Packet structures

### 4.1 Client→Host input (unreliable, ~20 B)

```text
u8   type = 1
u16  seq                 # monotonically increasing, wraps
u8   flags               # bit0 move_dir sign, bit1 attack, bit2 dodge, bit3 jump
u8   skill_mask          # bit0 Q, bit1 W, bit2 E, bit3 R
u8   assist              # bit0 partner assist
u8   facing              # -1 | +1 encoded as 0 | 1
```

The host applies inputs to the client's `FighterActor` exactly as local input would.

### 4.2 Host→Client snapshot (unreliable, variable length)

```text
u8   type = 2
u16  server_tick
u32  rng_seed            # authoritative seed for loot / wave rolls
u8   actor_count
repeat actor_count:
    u8   actor_id        # stable slot index, not raw hero id
    u8   flags           # bit0 team, bit1 dead, bit2 telegraphing, bit3 staggered
    i16  x_q             # world x * 4, fixed point (0.25 px precision)
    i16  y_q             # air offset * 4
    u16  hp_q            # hp / max_hp * 1000
    u16  armor_q         # armor / max_armor * 1000, 0 when no armor
    u8   state_len
    ...  state_name      # ASCII, e.g. "A2", "W1"
    u8   telegraph_ticks # 0 unless flags.bit2
u8   wave_index
u8   enemy_count_hint
```

Budget: 4 local actors + ~8 enemies ≈ **180 B/snapshot** → ~5.4 KB/s at 30 Hz, comfortably inside a
LAN MTU budget with room for 2 clients.

### 4.3 Reliable events (channel 0)

| Event | Payload | Why reliable |
|---|---|---|
| `wave_start` | `wave_index`, `seed` | Desync prevention |
| `loot_drop` | `actor_slot`, `item_id`, `uid` | Host owns inventory writes |
| `perk_choice` | `floor`, `perk_id` | Roguelite state must match |
| `boss_armor_break` | `boss_slot`, `server_tick` | Drives client callout timing |
| `session_end` | `reason` | Clean teardown |

## 5. Feel preservation

* **Client-side prediction:** the client advances its own `FighterActor` immediately on input, then
  reconciles to the snapshot only when positional error exceeds 6 px. No rubber-banding inside combos.
* **Remote actor interpolation:** render remote actors 100 ms behind the newest snapshot, lerping
  position and state. State-name changes snap; sub-frame motion is smoothed.
* **Effects stay local:** hitstop, shake, zoom punch and floating damage are triggered by the locally
  observed state change (HP delta / armor break), never replayed from the network. This protects the
  hand-authored frame feel and avoids double-triggered hitstop.
* **Boss telegraph:** the host sends `telegraph_ticks` so the client draws the red ring with the same
  remaining duration instead of guessing.

## 6. Failure handling

| Failure | Behaviour |
|---|---|
| Client disconnects mid-wave | Host pauses 2 s, shows "Partner lost", continues solo; no save corruption |
| Host disconnects | Client shows "Session ended", returns to Town Hub with its local save intact |
| Packet loss > 20 % | Host drops snapshot rate to 20 Hz and widens interpolation to 150 ms |
| Version mismatch | Lobby handshake compares a protocol version byte; mismatch refuses to join with a clear message |

Host migration is explicitly **out of scope** for v1 — LAN sessions are short and co-op is opt-in.

## 7. Acceptance criteria

1. Solo boot opens zero sockets (verified by a test that asserts no `MultiplayerPeer` is set).
2. 2 clients on the same LAN complete Campaign wave 1 with < 6 px positional divergence in the
   headless harness.
3. Perfect Dodge, armor break and roguelite perk selection stay in sync across host and client.
4. Existing 61 headless assertions keep passing with the co-op autoload disabled.

## 8. Implementation order

1. `coop_session.gd` handshake + version byte, no gameplay hooks (1 PR).
2. Input packet + host application for the client's hero (1 PR).
3. Snapshot encode/decode + interpolation for enemies (1 PR).
4. Reliable events: wave start, loot, perk choice (1 PR).
5. Co-op panel in `main_menu.gd`, opt-in, with Host/Join and a clear "offline only unless you press
   this" microcopy (1 PR).

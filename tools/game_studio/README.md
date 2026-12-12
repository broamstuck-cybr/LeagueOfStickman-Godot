# Game Studio Orchestrator (`tools/game_studio/`)

Lightweight multi-model dispatcher and telemetry tracker built specifically for developing **League of Stickman FM** without wasting high-quota reasoning models on routine execution.

## Operating Principles

1. **Meta Muse Web Conductor + 30-Role Free-Model Local Arm (Zero Gemini Dependency):**
   - **Lead Conductor (`meta-muse-conductor` / `muse.ai` web via GitHub Connector):** Leads architecture, GDD critique, boss/hero balance, GitHub Issues (`director:muse`), direct edits via `muse/*` branches + Pull Requests, and line-by-line PR reviews using the curated playbooks in `docs/studio-skills/` and research in `docs/COMMUNITY_RESEARCH_100.md`.
   - **Crash-Proof 24H Local Loop (`autonomous_loop.py` + `run_24h_watchdog.sh`):** Rotates all **30 specialist roles across 6 Guilds** (`studio_roster.json`, max 2 parallel workers/cycle) exclusively on free OpenCode workers (`hy4-flash-free`, `mimo-v2.6-flash-free`, `nemotron-3.5-lightning-free`, `deepseek-v4.1-flash-free`, `subq-savant-1.4-free`, `flint-v1.1-free`), polls GitHub Issues/PRs every 15 minutes, verifies Muse's open PR branches headlessly in Godot 4.7.2, and comments test results directly back onto GitHub.
   - **Remote & Interactive Extras:** `colab_remote` (when set in `.env`), `qwen-cli`, `freebuff --cwd game --trust-agents`.
   - **Emergency Reserve:** Claude requires explicit `--allow-claude` and is capped at 2 calls/day.
   - **Disabled Models:** `argon` and `carbon` are blocked automatically.
2. **Zero-Docker Telemetry (SQLite + Langfuse Cloud + Obsidian):**
   - Every dispatch logs tokens, duration, fallbacks, and errors to `.studio/telemetry/telemetry.sqlite`.
   - Updates `Bao-Cao-Token-Hom-Nay.md` in your configured `OBSIDIAN_VAULT_DIR`.
   - Streams traces to **Langfuse Cloud** (`https://cloud.langfuse.com`) when `LANGFUSE_PUBLIC_KEY` and `LANGFUSE_SECRET_KEY` are present in `.env`.

## Quick Commands

```bash
# 1. Probe which Muse accounts, Colab, and free workers are currently ready
python3 tools/game_studio/dispatch.py probe
python3 tools/game_studio/dispatch.py muse-status

# 2. Check daily budget and integrations
python3 tools/game_studio/dispatch.py budget

# 3. Dispatch a bounded long-horizon or coding work order (adapts automatically on quota)
python3 tools/game_studio/dispatch.py run \
  --task athy-multiproj \
  --role long_horizon \
  --work-order "/path/to/SPRINT-01.md" \
  "Implement ; splitting for multi-projectile launch names and add a unit test."

# 4. Launch isolated parallel git worktree runs (up to 3 slices)
python3 tools/game_studio/dispatch.py muse-fleet --dry-run --tasks "/path/to/SPRINT-01.md"

# 5. Shared GitHub Studio Control Plane (Equal Co-Directors: Meta Muse <-> Neon)
python3 tools/game_studio/dispatch.py gh-init-labels
python3 tools/game_studio/dispatch.py gh-sync
python3 tools/game_studio/dispatch.py gh-comment --issue 1 --body "Verified on Godot 4.7.2 headless tests."
python3 tools/game_studio/dispatch.py gh-open-pr --title "Sprint 01 fix" --issue 1

# 6. Pack a GDD/strategy brief for Meta Muse (muse.ai) and ingest its decision back into Obsidian
python3 tools/game_studio/dispatch.py director-pack --topic phase2-boss --goal "Design 3 telegraphed boss armor-break mechanics."
python3 tools/game_studio/dispatch.py director-ingest --topic phase2-boss --from-clipboard

# 6. Start / monitor the crash-proof 24-hour free-model & GitHub-bridged studio loop
python3 tools/game_studio/autonomous_loop.py status
python3 tools/game_studio/autonomous_loop.py run-once
nohup tools/game_studio/run_24h_watchdog.sh 24 900 </dev/null >/dev/null 2>&1 &

# 7. Sync traces to Langfuse Cloud / view local web dashboard
python3 tools/game_studio/dispatch.py langfuse-test
python3 tools/game_studio/dispatch.py sync-langfuse
python3 tools/game_studio/dispatch.py dashboard --port 8787
```

## Activating Meta Muse (2 Accounts)

- Browser OAuth (per isolated account): run `muse-pool login 1` and `muse-pool login 2`.
- Or hidden API key entry: run `muse-pool set-key 1` and `muse-pool set-key 2` (or set `META_API_KEY_1` / `META_API_KEY_2` inside `.env`).

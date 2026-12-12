# Playbook 04 — Headless QA & Root-Cause Debugging

## Evidence-First Debugging Protocol

1. **Reproduce Red Before Touching Logic:**
   - Add or run a failing headless assertion in `game/tests/test_runner.gd` first.
   - Never mask bugs with broad silent fallbacks or swallowed errors.
2. **Fix the True Data or Lifecycle Cause:**
   - Example: Multi-projectile bugs (`Athy W1`, `Taoist E1`) stemmed from not splitting `;` in `fighter_actor.gd`; fix at spawn rather than faking damage numbers.
   - Example: Projectile array OOB occurred because `queue_free()` defers deletion past same-frame ticks; add explicit `_finished` + `is_queued_for_deletion()` guards.
3. **Mandatory Verification Commands (Zero Token Cost):**
   - `godot --headless --path game --import` (required once on a fresh clone)
   - `godot --headless --quit --path game`
   - `godot --headless --path game --script res://tests/test_runner.gd`
   - Confirm `0 failed` AND zero unhandled `SCRIPT ERROR` lines.
4. **Diff Hygiene on PRs:**
   - Keep each Pull Request focused on one vertical slice or system.
   - Verify no untracked binaries, `.studio/` state, `.env`, or local workstation paths enter `git diff`.

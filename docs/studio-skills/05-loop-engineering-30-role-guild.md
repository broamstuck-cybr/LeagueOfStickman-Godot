# Playbook 05 — 24H Loop Engineering & 30-Role Guild Orchestration

## Operating Rules for Conductor & Automated Studio Workers

1. **GitHub as Single Source of Truth:**
   - Conductor Meta Muse creates Issues (Work Orders `[WO]` with `director:muse`, `type:work-order`, `status:ready-for-worker`) and PRs (`director:muse`, `status:ready-for-review`).
   - Local daemon `tools/game_studio/autonomous_loop.py` syncs GitHub every 15 minutes, verifies open PR branches in isolated `.worktrees/` via real `godot4 --headless`, and comments exact test output back on the PR.
2. **Guild Specialization (`tools/game_studio/studio_roster.json`):**
   - **30 roles across 6 Guilds** (Research, Combat & Frame, Economy & Balance, 2D Silhouette Art & UI, QA & Invariants, Ops & Release) rotate continuously without hitting proprietary model quotas by running strictly on free OpenCode endpoints (`hy4`, `mimo`, `nemotron`, `deepseek`, `subq-savant`, `flint`).
3. **Golden Loop Discipline:**
   - **Compact Briefs (`<= 1800 B`):** Keep every Work Order crisp: Goal, Target Files, Invariants, Acceptance Command.
   - **Safe Concurrency:** Cap local parallel LLM workers at **2** to protect host RAM/disk.
   - **3-Strike Circuit Breaker:** After 3 consecutive failures on a free endpoint, automatically rotate to the next healthy worker instead of spinning indefinitely.
   - **Zero Unverified Merges:** Automated local edits are reverted immediately if Godot headless tests fail.

---
name: loop-engineering
description: "Execute autonomous loops and measure Loop Ready Score using Loop Engineering (@cobusgreyling/loop). Triggers on: 'loop engineering', 'hãy loop engerneering', 'chạy loop', 'thiết kế vòng lặp', 'loop ready', 'tự động hóa vòng lặp', 'loop triage', 'loop doctor'."
---

# Loop Engineering Skill

## Overview
Autonomous engineering loop system based on `cobusgreyling/loop-engineering`.
Stop prompting, design the loop, get a score.

## Trigger Phrases
- "hãy loop engerneering" / "loop engineering"
- "chạy loop" / "thiết kế vòng lặp" / "loop audit" / "loop doctor"

## Core Workflow When Triggered
1. **Inspection & Health Check**:
   Run `loop doctor .` in the target project to check Loop Ready score, drift, and sync state.
2. **Scaffold Loop If Needed**:
   If uninitialized, run `loop init . --pattern daily-triage --tool claude`.
3. **Audit Loop Ready Score**:
   Run `loop audit . --suggest` to assess whether the codebase is ready for autonomous subagents.
4. **Follow 4 Golden Loop Rules**:
   - Week One Rule: Report-only mode first.
   - Work Discovery: Detect broken tests, outdated docs, dead code.
   - Circuit Breaker: Max 3 fix attempts before stopping.
   - State Persistence: Maintain progress in `STATE.md` and `loop-run-log.md`.

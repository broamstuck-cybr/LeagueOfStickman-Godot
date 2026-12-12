---
name: investigate
version: 1.0.0
description: Systematic debugging with root cause investigation. (gstack)
---

# Investigate — Systematic Root-Cause Debugging

Core debugging discipline. For extended gstack playbooks and templates, read `references/investigate-full-playbook.md` on demand.

## Iron Law
**NO FIXES WITHOUT ROOT CAUSE INVESTIGATION FIRST.** Treating symptoms with speculative patches or blanket `try/catch` blocks creates regressions and masks real defects.

## 4-Phase Investigation Protocol

### Phase 1 — Root Cause Investigation
1. Read the complete error message, stack trace, and exact `file:line`.
2. Reproduce reliably with the smallest possible command or test case.
3. Check recent changes (`git diff`, `git log -n 10 --oneline`) and trace data flow backward from failure point to origin using `codebase-memory-mcp` (`search_graph`, `trace_path`) when available.
4. Inspect state at module boundaries (inputs, env vars, DB rows, API payloads) rather than guessing.

### Phase 2 — Pattern & Blast Radius Analysis
1. Compare broken behavior against a working reference implementation in the same codebase.
2. List all callers and invariants in the blast radius to establish the Freeze Zone.
3. Form one falsifiable hypothesis at a time: *"If X is the root cause, observing Y will show Z."*

### Phase 3 — Targeted Hypothesis Testing & Surgical Fix
1. Write a failing reproduction test or verification command first (Red).
2. Remove broken logic before adding code; keep diffs minimal and boundary-only.
3. Add a concise `WHY:` one-line comment only for non-obvious workarounds, invariants, or concurrency constraints.
4. **3-Strike Escalation Rule:** If 3 consecutive fix attempts fail, STOP patching immediately, question the underlying architectural assumption, and escalate with collected evidence.

### Phase 4 — Clean Verification
1. Re-run the reproduction test (now Green) plus the full relevant test/typecheck/lint suite.
2. Check `git diff` against the Freeze Zone to ensure zero collateral regressions.
3. Report: root cause (`file:line`), reproduction evidence, minimal fix applied, and verification output.

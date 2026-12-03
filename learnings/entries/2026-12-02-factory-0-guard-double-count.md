---
date: 2026-12-02
repo: harlantwood/factory
issue: 0
pr: 1
run: local
factory_ref: 4f51432
outcome: merged-with-rework
kind: guard
cost_usd: 0.00
turns: 0
---

## Symptom
End-to-end hook test: Claude was asked to delete one `assert!(true);` line. The
guard blocked it but reported "removes 2 assertion(s)". Claude itself flagged
the miscount: "The message counts 2 removals, possibly because the guard
counts matches rather than lines".

## Root cause (factory)
Two STRENGTH regexes overlapped (`assert\w*!?\s*\(` and `assert\w*!`), so
`assert!(` matched both.

## Proposed change
- **Target:** `plugins/factory-core/hooks/guard.py` (STRENGTH)
- **Delta:** merge into one pattern `\bassert\w*(?:!|\s*\()` (done in PR #1, commit "guard: count each assertion once")
- **Expected effect:** accurate denial messages; agents trust the guard's reasons.

## Evidence it would help
Add a hook test asserting the reported count for a single-assert deletion.

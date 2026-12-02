---
date: YYYY-MM-DD
repo: trustgraph/trustgraph-rust-cli
issue: 0
pr: 0                 # 0 if no PR
run: <run URL or "local">
factory_ref: <sha>
outcome: merged | merged-with-rework | changes-requested | closed | blocked | gate-gave-up | budget-hit | in-review
kind: skill-gap | context-gap | tooling | guard | product-bug | oracle-gap | cost | success-pattern
cost_usd: 0.00
turns: 0
---

## Symptom
<What happened, with the 1-5 lines of evidence quoted: error, reviewer finding, human comment.>

## Root cause (factory)
<Which skill step, context, tool or guard was missing or wrong. One paragraph.>

## Proposed change
- **Target:** `plugins/<plugin>/skills/<skill>/SKILL.md` (step N)
- **Delta:** <the exact sentence(s) to add, change or remove>
- **Expected effect:** <what metric or failure this should move>

## Evidence it would help
<A golden task or eval case that would catch this, existing or proposed.>

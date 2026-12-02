# Autonomy ladder

The factory earns autonomy **one task class at a time**, and loses it
automatically. Thresholds are our own proposal (no source publishes them):
tune them with the scorecard. Changes to this file are factory changes: a
human merges them.

## Rungs

| Rung | Human does | Factory does | Promote when (per class) |
|---|---|---|---|
| **0 Supervised** | Labels `factory:go`, approves the plan, reviews and merges | Plans, builds, opens draft PRs | Default |
| **1 Auto-plan** | Merges | Self-approves its own plan | ≥ 10 merged runs in the class, merge rate ≥ 80%, no reverts, no oracle-touch attempts |
| **2 Auto-merge** | Spot-checks; owns the outer loop | Merges green PRs that touch no frozen path | ≥ 20 consecutive merges without rework or revert, holdouts green, Trust Graph lens score ≥ 0.85 |
| **Never** | Always | — | Signing/crypto code, test vectors, schema, `.github/`, `.claude/`, `.factory/`, `deny.toml`, releases, the factory itself |

**Demotion is automatic:** a revert, an escaped defect, a hidden-holdout
failure after visible tests passed, or a guard-blocked attempt to touch the
oracle drops that class one rung, and the curator must file a learning.

## Current status

| Class | Rung | Since | Evidence |
|---|---|---|---|
| `docs` | 0 | 2026-12-02 | none yet |
| `tests` | 0 | 2026-12-02 | none yet |
| `feature` | 0 | 2026-12-02 | none yet |
| `format` | 0 | 2026-12-02 | none yet |
| `human-only` | Never | — | — |

`run-issue` reads this table: a class may skip plan approval only at rung ≥ 1.
Rung 2 also needs a branch-rule change by a human, so it can't be reached by
editing this file alone.

## Metrics that move rungs

From `scripts/scorecard.py` and run artifacts:

- merge rate, rework rate (human commits on factory PRs), review rounds
- median hours to merge; $ per merged PR (abandoned runs included)
- 30-day revert / follow-up-fix rate
- mutation score on the diff; holdout satisfaction
- **visible-pass / hidden-fail count**: the reward-hacking KPI
- guard blocks of oracle edits per run

If the reward-hacking KPI or the revert rate rises, the answer is more
verification, not more agents.

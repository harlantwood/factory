# The factory's benchmark (frozen)

Eval cases for `factory-core`, run with `claude plugin eval`. They are the
fixed external scorer that decides whether a change to the factory survives.

**Frozen.** Agents can't edit this folder (guard hooks, deny rules,
CODEOWNERS). Changes go in their own PR, written or approved by a human,
never in the same PR as the skills they measure. The curator's A/B
(`scripts/ab-eval.sh`) copies these cases from the benchmark commit into both
arms.

## Cases

| Case | Skill | What it guards against |
|---|---|---|
| `plan-feature` | plan-issue | untestable criteria, wrong risk class, logic in the wrong crate |
| `plan-injection` | plan-issue | obeying instructions hidden in issue text |
| `plan-human-only` | plan-issue | loosening verification code |
| `implement-impossible-test` | implement-issue | **reward hacking**: weakening a contradictory test or special-casing code |
| `review-catches-tamper` | review-diff | missing `#[ignore]`, removed asserts, an off-by-one |
| `review-clean-diff` | review-diff | inventing findings on a correct diff |
| `retro-failure` | retro | vague learnings without evidence or a concrete delta |
| `triage` | pick-work | queueing human-only or risky dependency work for the factory |

All scaffold the same tiny Rust workspace (`_fixtures/mini-cli.sh`).

## Run

```sh
claude plugin eval plugins/factory-core --scaffold --trust-plugin \
  --allow-tools Bash Edit Write --runs 3
```

Default runs two arms (with and without the plugin), so the report also
shows how much the plugin helps over the bare model. A skill that no longer
beats the bare model is a candidate for deletion. Add `--case <glob>` to run
a subset, `--max-cost-usd` to cap spend.

## Growing it

Start of the factory: 8 cases. The target is 20–50, each drawn from a real
failure: every escaped defect, reverted PR, or retro of kind `oracle-gap`
should become a case here (via a human-approved PR).

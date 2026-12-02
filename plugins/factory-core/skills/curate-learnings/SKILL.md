---
name: curate-learnings
description: The factory's outer self-improvement loop. Harvests retro learnings and human review comments, clusters them, drafts 1-3 small delta edits to skills, hooks or CLAUDE.md, A/B tests them on the frozen benchmark against the current factory tag, and opens a factory PR with the scorecard for a human to approve. Use on the weekly curator run or when asked to improve the factory from its learnings.
---

# Curate learnings into factory changes

Generator → Reflector → **Curator**. Small, measured, human-approved deltas.
Never rewrite a skill wholesale: full rewrites erode hard-won detail.

## 1. Harvest

- `learnings/entries/*.md` not yet referenced by a merged curator PR
  (`learnings/INDEX.md` lists consumed entries).
- Learning artifacts from product-repo runs:
  `gh run list -R <repo> --workflow factory.yml --json databaseId` →
  `gh run download <id> -R <repo> -n <artifact>` for each `factory-run-*`.
- Human review comments on factory PRs in the last period:
  `gh pr list -R <repo> --label ai-generated --state all --json number,reviews,comments`.
- The scorecard (`scripts/scorecard.py`) for trend context.

## 2. Cluster and choose

- Group entries by root cause. A cluster needs **≥ 2 independent
  occurrences**, or 1 that caused an escaped defect or oracle-touch attempt.
- Rank by (frequency × cost of the failure). Pick at most **3** clusters.
- Prefer, in order: guard/tooling fixes (deterministic) > context in
  `CLAUDE.md`/templates > skill wording. Deterministic beats persuasive.
- Also look for **deletions**: skills or steps the benchmark shows no longer
  help (run with and without; if equal, propose removing it).

## 3. Draft deltas

For each cluster, one minimal edit on a branch `factory/curate-<date>`:
- Change as few lines as possible; cite the learning entries in a comment in
  the PR body (not in the skill).
- Never touch `evals/` (frozen) or loosen a guard. A curator PR that changes a
  guard must only make it **stricter**.

## 4. Measure

Compare the candidate against the current release tag `factory-vN`:

```sh
scripts/ab-eval.sh factory-vN origin/main --runs 3
```

The script gives both arms the **same** cases and graders from
`plugins/factory-core/evals/` at the benchmark commit (`origin/main`), never
from your branch, and exits 1 if the candidate regresses on any case. Keep a
change only if it is **not worse on any case** and better on the cases its
learnings target (pass rate, and pass^k for consistency). Record cost and
turns too: a change that wins by spending 3x more is not a win. If the
benchmark has no case covering a learning, say so in the PR and propose one
(in a separate benchmark PR, written or approved by a human).

## 5. Propose

Open a PR with label `factory:curation`:
- **Summary**: each delta, the learnings behind it (links), expected effect.
- **Scorecard** table: case, baseline, candidate, Δ; plus cost/turns.
- **Risks**: what could regress that the benchmark doesn't cover.
- Append consumed entries to `learnings/INDEX.md`.

A human reviews and merges. After merge, a human tags `factory-vN+1`; product
repos adopt it by bumping their pin.

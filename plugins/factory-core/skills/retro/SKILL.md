---
name: retro
description: "Writes one structured learning entry after a factory run (success or failure): symptom, root cause, the factory change it suggests, and evidence. Never edits skills directly. Use at the end of every run-issue, after a human rejects or reworks a factory PR, or when asked for a factory retro."
---

# Retro: one run, one learning

The inner loop never edits the factory. It leaves **evidence** for the outer
loop (`curate-learnings`), which proposes measured changes for a human to
approve. Unvetted self-written instructions make agents worse on average;
distilled lessons from many runs make them better.

## When

- End of every `run-issue`, **including failures** (blocked plan, gate loop
  gave up, reviewer still blocking, budget hit).
- When a human merges a factory PR **with their own commits** on it (rework),
  requests changes, closes it unmerged, or reverts it later.

## Write one entry

Copy `references/learning-template.md`. Fill every field; keep it under 25
lines. Then:

- **In a product-repo run (CI):** write it to `.factory-out/learning.md`.
  The workflow uploads it as an artifact; the factory's curator harvests it.
  Product jobs never get write access to the factory repo.
- **Locally, in the factory repo:** save it as
  `learnings/entries/<YYYY-MM-DD>-<repo>-<issue>-<slug>.md` and include it in
  your PR.

## What makes a useful learning

- **Specific symptom**, quoted: the failing command and its error, the
  reviewer finding, the human's review comment.
- **Root cause in the factory**, not just the product: which skill step was
  missing, wrong, or ignored? Which context was missing from `CLAUDE.md`?
- **One proposed change** with a target file, as a small delta ("add to
  `implement-issue` step 4: run `cargo test -p <crate>` before the full
  workspace"). No rewrites.
- **Kind**: `skill-gap` | `context-gap` | `tooling` | `guard` | `product-bug` |
  `oracle-gap` | `cost` | `success-pattern`. Record success patterns too.
- If nothing went wrong and nothing was learned, write the entry anyway with
  kind `success-pattern` and what made it smooth. Silence teaches nothing.

## Never

- Edit skills, agents, hooks, `CLAUDE.md` or `evals/` from a retro.
- Write secrets, tokens, or full logs into an entry; quote the 1–5 lines that
  matter.

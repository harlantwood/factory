# Learnings

The factory's memory. Append-only.

- `entries/`: one file per run or human intervention, written by the
  `retro` skill (format: `plugins/factory-core/skills/retro/references/learning-template.md`).
  Product-repo runs upload theirs as artifacts; the curator copies them here.
- `INDEX.md`: which entries each curator PR consumed, so nothing is counted
  twice.

Entries are evidence, not instructions. Nothing here is loaded into an
agent's context automatically; the `curate-learnings` skill turns clusters of
entries into small, benchmarked edits to skills, which a human approves.

# Factory: working on the factory itself

This repo is a **Claude Code plugin marketplace** that holds an autonomous,
self-improving software factory. Product repos install these plugins; the
factory's code never lives in a product repo.

**The factory is project-agnostic.** Nothing here is specific to any one
product: no product names, crate names, domain knowledge or real-project
examples. A product repo brings in the factory and overrides or complements
its skills with its own (in its `.claude/skills/` and `CLAUDE.md`). Examples
and fixtures use a made-up project.

## Layout

- `.claude-plugin/marketplace.json`: the marketplace (name `factory`).
- `plugins/factory-core/`: the pipeline (backlog → spec → build → verify → PR →
  retro), the self-improvement loop, and guard hooks.
- `plugins/rust-cli/`: Rust CLI craft: build, test, try out, UX review.
- `plugins/factory-core/evals/`: the factory's own benchmark (`claude plugin eval`). **Frozen**: see below.
- `templates/`: files a product repo copies in to adopt the factory.
- `docs/`: design notes and research.
- `learnings/`: append-only log of lessons from factory runs (`retro` skill).
- `docs/autonomy.md`: the autonomy ladder and each task class's current rung.
- `scripts/`: `validate.sh`, `oracle-diff.py`, `ab-eval.sh` (A/B on the benchmark), `scorecard.py`.

## Rules

- **Never edit `evals/`** (`plugins/*/evals/`) in the same PR as the skills it measures. The
  evaluator must stay out of reach of the thing being evaluated. Changes to
  `evals/` go in their own PR, reviewed by a human.
- **Every change to the factory is a PR** that a human merges. The factory
  never merges its own changes.
- Small, incremental edits to skills beat rewrites (rewrites erode hard-won
  detail). Say *why* in the PR, citing the learning or eval result behind it.
- Keep `SKILL.md` files short; put detail in `references/` next to them
  (progressive disclosure).
- Run `scripts/validate.sh` before pushing. CI runs it too.
- Plugin versions follow semver; bump `version` in a plugin's `plugin.json`
  when its behavior changes, and tag releases with `claude plugin tag`.

---
name: implement-issue
description: Implements one approved factory plan test-first on a factory/* branch, runs the repo's gates until green, commits with disclosure trailers, and opens a draft PR. Use when building an approved plan, when the implementer subagent runs, or when fixing reviewer findings on a factory PR.
---

# Implement an approved plan

## 1. Set up

- Find the approved plan: the issue comment starting `<!-- factory:plan`,
  with the issue labeled `factory:plan-approved`. No approved plan: stop.
- Branch from the default branch: `git switch -c factory/<issue>-<slug>`.
  For reviewer-fix rounds, reuse the PR's branch.
- Read `CLAUDE.md`/`AGENTS.md` for build and test commands. Read
  `.factory/stop-gate` if present: it's the gate you must pass.

## 2. Tests first

- For each acceptance criterion, add a test that fails now: unit or property
  tests next to the code, CLI behavior as a transcript or `assert_cmd` test.
  (For Rust CLIs see `rust-cli:trycmd-transcript` and `rust-cli:rust-verify`.)
- Run them and confirm they fail **for the right reason**.
- Tests are append-only. You may add tests and assertions. You may not delete,
  weaken, skip or re-baseline existing ones, nor edit snapshots, vectors or
  golden files. The guard hooks enforce this; CI enforces it again.

## 3. Code

- Smallest change that meets the criteria, in the plan's files only.
- Follow the repo's architecture rules (Trust Graph: protocol logic in the
  pure core, no I/O there; JSON/NDJSON in and out; standards over invention).
- No new dependencies unless the plan names them. If you add one, say why in
  the PR (the dep-change hook will remind you).

## 4. Gates

Run the repo's gate (`.factory/stop-gate`, or the CI commands in
`CLAUDE.md`) and loop until green. When something fails:

1. Read the failure. Assume the code is wrong.
2. Fix the code. Rerun.
3. If you are sure a test or check is wrong, **stop**: don't touch it.
   Explain in the PR under "Needs a human".

Before you finish, run the full gate once more from a clean state.

## 5. Commit and PR

- Small commits with imperative subjects. End every commit message with:
  ```
  Assisted-by: Claude Code (factory-core <version>)
  Factory-Run: <run URL, or "local">
  ```
  plus any attribution trailers the session requires.
- `git push -u origin factory/<issue>-<slug>` (never `main`, never `--force`).
- `gh pr create --draft --label ai-generated --title "<title>" --body-file pr.md`
  using `references/pr-template.md`. Link the issue (`Closes #<n>`).
- Don't mark the PR ready and don't request reviewers; `run-issue` does that
  after review and green CI.

## Done means

Every acceptance criterion has a test that failed before and passes now, the
gate is green, and the PR body says exactly what was and wasn't verified.

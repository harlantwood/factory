---
name: mutants-triage
description: Run cargo-mutants on the functions a branch changed (`cargo mutants --in-diff`), read mutants.out/ (caught, missed, timeout, unviable), decide for each missed mutant whether it needs a new test or is genuinely equivalent, and write the killing test. Use when L3 of rust-verify fails, when asked "are these tests any good", "mutation testing", "cargo mutants", "missed mutants", "test strength", or before claiming new Rust code is well tested. Zero missed mutants is a hard gate for the crates the project names (typically a pure core library) and warn-only elsewhere. Includes a .cargo/mutants.toml template.
---

# mutants-triage

cargo-mutants plants small bugs in your code, for example by replacing a
function body with `Ok(Default::default())`, flipping `==` to `!=`, swapping
`&&` for `||`, or deleting a `!`. It then runs the tests. A **missed** mutant
is a bug the tests can't see. This is L3 of `rust-verify`.

## Run it on your diff

cargo-mutants must already be installed (in CI, `taiki-e/install-action`).
`cargo install` is blocked for the agent. If it's missing, report L3 as
SKIPPED and say so in the PR.

```sh
BASE=$(git merge-base origin/HEAD HEAD)   # origin/HEAD = the default branch
git diff "$BASE" > "$TMPDIR/pr.diff"
cargo mutants --list --in-diff "$TMPDIR/pr.diff"        # scope only: what would be mutated
cargo mutants --in-diff "$TMPDIR/pr.diff"               # run; results in mutants.out/
cargo mutants --in-diff "$TMPDIR/pr.diff" -p <core-crate>    # one crate
```

- Don't export `RUSTFLAGS=-D warnings` for this. Mutated code often has unused
  variables, which would turn real mutants into "unviable".
- By default only the mutated package's tests run. The CLI crate's tests
  (e.g. `tests/cli.rs`) cover CLI code, and core code needs core tests. Add `--test-workspace=true` to let CLI
  tests count for core mutants, but the gate is what core's own tests catch.
- If a later run doesn't use `--in-diff`, scope it with `-f <file>` or `-F <regex>`.
  A full run over the workspace is the nightly job's work, not yours.

## Read mutants.out/

| File | Meaning | Action |
|---|---|---|
| `missed.txt` | Tests passed with the bug in place | **Triage each line** (below) |
| `caught.txt` | A test failed: good | None |
| `timeout.txt` | Tests hung, usually a loop made infinite (`+=` → `-=`) | Counts as caught. Check that `timeout_multiplier` isn't hiding slowness |
| `unviable.txt` | Mutant didn't compile | Ignore |
| `outcomes.json`, `mutants.json` | Machine-readable results and the mutant list | For scripts and summaries |
| `log/<mutant>.log` | Build and test output for one mutant | See which tests ran |
| `diff/<mutant>.diff` | The exact code change | Start every triage here |

A `missed.txt` line looks like
`crates/<cli-crate>/src/main.rs:34:5: replace is_broken_pipe -> bool with false`.

## Triage each missed mutant

1. **Read the diff.** Ask what a user, caller or pipe would observe if this
   bug shipped.
2. **Observable → write the killing test.** Find an input where the original
   and the mutant give different results, and assert the original's result
   exactly.
   - Core logic: add a `#[test]` in that file's `#[cfg(test)] mod tests`,
     or a proptest in `crates/<core-crate>/tests/`.
   - CLI behavior: add an assert_cmd test to `crates/<cli-crate>/tests/`
     (reuse the project's test helpers), or a trycmd transcript.
   - Tests are append-only. Add a **new** test; don't edit existing assertions.
3. **Check that it kills.** Rerun just that mutant:
   `cargo mutants --in-diff "$TMPDIR/pr.diff" -F 'is_broken_pipe'`. Then
   confirm the new test passes on the real code: `cargo test -p <crate> <test_name>`.
4. **Not observable → argue equivalence.** Write it up in the PR: the mutant
   line, why no input can tell the two apart, and what you tried. Ask a human
   to add an `exclude_re` entry to `.cargo/mutants.toml`. That file is frozen,
   and you never add `#[mutants::skip]` yourself.
5. **Not sure?** Treat it as observable. Most "equivalent" mutants turn out
   to be untested edge cases: boundaries, empty input, error paths, broken pipes.

Worked examples (including a real missed mutant, `is_broken_pipe -> false`, and its killing test), and patterns for each kind of mutant, are in
[references/triage.md](references/triage.md).

## The gate

The project names its hard-gated crates (in its CLAUDE.md or a project skill).
Typically:

- `crates/<core-crate>/**`: zero lines in `missed.txt` (hard).
- `crates/<cli-crate>/**`: missed mutants are reported in the PR (warn-only).
  Kill the cheap ones anyway.
- Paste the summary counts (caught / missed / timeout / unviable) and each
  remaining missed line, with its disposition, into the PR body.

## Config

[templates/mutants.toml](templates/mutants.toml) goes to `.cargo/mutants.toml`
(a human installs it; the path is frozen). It uses nextest, has a slot for
excluding crates tested from another language (e.g. JS bindings, which
cargo-mutants can't run), an `exclude_re` list for human-accepted equivalent
mutants, and a timeout multiplier for slow debug-mode tests.

## Never

- Weaken, delete or `#[ignore]` a test to make a mutant "unviable" or "caught".
- Add `#[mutants::skip]`, or `exclude_re` / `exclude_globs` entries.
- Write a test that asserts the mutant's behavior, or one that only checks
  "doesn't panic" when the output can be checked exactly.

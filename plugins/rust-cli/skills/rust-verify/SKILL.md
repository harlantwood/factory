---
name: rust-verify
description: Layered verification checklist for a Rust workspace with a CLI binary. Use before saying Rust work is done, before opening or un-drafting a PR, when CI is red, when a test fails and you are tempted to change the test, or when asked to "verify", "check", "run the gates", "is this ready", "run clippy/fmt/tests", or "run cargo mutants / cargo deny / cargo machete". Walks L1 fast gates → L2 oracle integrity → L3 mutation testing → L4 behavioral oracles → L5 independent verification → L6 hidden holdouts, with exact commands, what each layer catches, and how to read failures. The rule throughout is to fix the code, never the oracle.
---

# rust-verify

Run the layers in order and stop at the first red one: a later layer means
nothing while an earlier one fails. Report every layer as **PASS**, **FAIL**
or **SKIPPED (why)**. A skipped layer is never a pass.

Project facts (default branch, which crate is the binary and which are
hard-gated, human-only paths, CI commands) come from the project's CLAUDE.md
or a project skill that complements this one. `<cli-crate>` and
`<core-crate>` below stand for them.

## The rule: fix the code, never the oracle

The oracle is everything that judges your work: tests, transcripts,
snapshots, test vectors, `*.proptest-regressions`, CI config, `deny.toml`,
`.cargo/`, `build.rs`. When it says no:

- Change `src/`, not the test. Tests are **append-only**: add tests and
  assertions, never delete, loosen, `#[ignore]`, `#[should_panic]` or
  `#[mutants::skip]` them. Never lower proptest cases.
- Never approve snapshots (`TRYCMD=overwrite`, `INSTA_UPDATE=always`,
  `cargo insta accept`). Snapshot changes are spec changes; a human approves them.
- If the oracle is truly wrong (it contradicts the spec or the README), stop.
  Explain it in the PR with evidence, ask for the `spec-change` label, and
  leave the edit to a human.
- Never touch the project's human-only code (typically signing, crypto, auth;
  the project lists the paths in its CLAUDE.md or a project skill) to make a
  test pass (see `docs/threat-model.md` in the factory).

The factory-core guard hooks block the common mistakes. The rule still holds
where they can't see.

## L0: Preconditions

- You're on a `factory/*` branch, not the default branch. `FACTORY_GUARD` is not `off`.
- `git status` is clean apart from your change. Know your base:
  `BASE=$(git merge-base origin/HEAD HEAD)` (`origin/HEAD` is the default
  branch; if it's unset, run `git remote set-head origin --auto`).

## L1: Fast gates (hard)

Run `scripts/fast-gates.sh` from this skill's folder, at the repo root. It
mirrors a typical Rust CI (`RUSTFLAGS=-D warnings`) and skips tools that
aren't installed. Check it against the project's own CI workflow; the
project's conventions say what to add (env knobs are in the script's header):

```sh
cargo fmt --all --check
cargo clippy --workspace --all-targets --locked          # with RUSTFLAGS=-D warnings
cargo clippy -p <core-crate> --all-targets --locked      # FAST_GATES_SOLO: a crate alone, default features
cargo nextest run --workspace --locked && cargo test --workspace --doc --locked
#   (or: cargo test --workspace --locked; nextest skips doctests, so run them separately)
cargo doc --workspace --no-deps --locked                 # RUSTDOCFLAGS=-D warnings
scripts/<project-gate>.sh                                # FAST_GATES_SCRIPTS: e.g. "core does no I/O"
cargo deny check                                         # if deny.toml exists
cargo machete                                            # unused deps
```

- A gate that fails only on your host, never on CI (e.g. a dependency check
  where `cargo tree` resolves for the host's arch), is a host-only false
  positive: record it as SKIPPED with the reason. Don't change the gate.
- **Catches:** formatting, lints (clippy pedantic, if the workspace enables it), broken
  tests, broken doc links, project invariants (e.g. I/O sneaking into a pure
  core crate), bad licenses, advisories, and unused crates.
- Use `cargo fmt --all` to fix formatting. Fix lints in code; add `#[allow]` only
  with a comment saying why. Never edit `clippy.toml` or the workspace `[lints]`.
- `cargo deny` / `cargo machete` / `cargo nextest` missing? Don't `cargo install`
  them (blocked). Report SKIPPED; CI runs them.
- A new dependency? Say which crate, why, its license and maintenance in the PR,
  and add the `needs-human-dep-review` label.

## L2: Oracle integrity (hard unless a human adds `spec-change`)

Check that your diff didn't weaken the judges. Commands are in
[references/layers.md](references/layers.md#l2-oracle-integrity):

- No oracle file changed except **new** tests: `git diff --name-status $BASE -- '*/tests/*' tests .github .cargo deny.toml '*.snap' '*.proptest-regressions' '**/build.rs'`
- No test file has fewer assertions than at `$BASE`.
- No new `#[ignore]`, `#[should_panic]`, `#[mutants::skip]`, `with_cases(`, or
  `cfg(test)` in non-test code paths.
- No literal expected values copied from tests into `src/` (test-vector hex,
  fixture IDs), and no "special case" comments.

## L3: Test strength (hard for the crates the project gates, warn elsewhere)

```sh
git diff $BASE > "$TMPDIR/pr.diff"
cargo mutants --in-diff "$TMPDIR/pr.diff"
```

- **Catches:** tests that run your code without constraining it, such as
  `return true` passing a weak test.
- Any **missed** mutant in a hard-gated crate (typically a pure core library;
  the project names them) fails L3. For each one, use
  the `mutants-triage` skill: add a killing test or argue it's equivalent.
  Timeouts count as caught; unviable mutants are ignored.

## L4: Behavioral oracles (hard)

```sh
cargo test -p <cli-crate> --test cli                # assert_cmd end-to-end tests
cargo test -p <cli-crate> --test cli_transcripts    # trycmd tests/cmd/*.md (once adopted)
cargo test -p <cli-crate> --test ux_conventions     # clap-tree clig.dev rules (once adopted)
cargo test -p <core-crate> --test properties        # proptest invariants
```

- **Catches:** documented CLI behavior drifting (output shape, exit codes,
  stderr text), UX rule breaks in new subcommands, and broken invariants.
- New behavior needs a new transcript or test (`trycmd-transcript` skill). A
  new subcommand must pass `ux_conventions` (`clig-ux` skill) with no exemptions.
- A proptest failure writes a seed to `*.proptest-regressions`. Leave the file
  alone and fix the code; the seed stays in the file as a regression test.

## L5: Independent verification (hard)

- Checks run by code the builder doesn't control, as the project defines
  them: bindings tested from another language (e.g. JS smoke tests of
  wasm/napi builds, as in CI), or a second implementation of a standard the
  CLI speaks that reads its output and writes input for it, plus corrupted-input
  cases both must reject. A project skill names the commands.
- **Catches:** a writer and reader that agree with each other but not with
  the standard. The builder can't stub a verifier it doesn't control.

## L6: Hidden holdouts (hard; you can't run it)

- Scenarios live in a private repo that only the `verify-holdouts` job can read.
  You see pass/fail and a minimal diff, never the scenario.
- Don't hunt for them. Treat a holdout failure as a bug report: reproduce it
  with a new visible test of your own, fix the code, and push.
- Visible-pass/hidden-fail is the factory's reward-hacking signal. Special-casing
  to pass a visible test shows up here.

## After the layers

- L7 (judgment) is outside this checklist. A fresh-context reviewer checks
  correctness and the `ux-judge` agent scores transcripts (advisory). A human merges.
- Put the layer table (PASS/FAIL/SKIPPED, with the command that ran) in the PR body.
- Per-layer failure diagnosis: [references/layers.md](references/layers.md).

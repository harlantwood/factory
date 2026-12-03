# Verification layers: detail and failure diagnosis

Paths and commands assume a Cargo workspace with crates under `crates/`: a
`<cli-crate>` (the binary), usually a `<core-crate>` (a library, ideally pure,
with no I/O), and maybe binding crates (wasm, napi). The project's CLAUDE.md
or a project skill names the real crates and the default branch.

```sh
BASE=$(git merge-base origin/HEAD HEAD)   # origin/HEAD = the default branch
```

## L1 fast gates

| Symptom | Likely cause | Do |
|---|---|---|
| `cargo fmt --check` diff | Unformatted code (settings in the project's `rustfmt.toml`) | `cargo fmt --all` |
| clippy `pedantic` lint | Workspace sets `clippy::all` + `pedantic` to warn, CI makes warnings errors | Fix the code. `#[allow(clippy::x)]` only with a reason comment, scoped to one item |
| clippy `unwrap_used` in a test | Test files need `#![allow(clippy::unwrap_used)] // Panicking is how tests fail.` | Add that line at the top of a **new** test file (existing ones have it) |
| `missing_docs` | New public item in a lib crate | Write the doc comment |
| a crate alone fails clippy, the workspace passes | Code relies on a feature that another crate enables through feature unification | Gate it with `#[cfg(feature = "…")]`, as the crate does elsewhere |
| a project invariant gate fails (e.g. a core-purity script) | `std::fs`, `std::env`, `SystemTime`, `getrandom` … in a crate meant to be pure | Move I/O to the CLI crate; pass data, seeds and timestamps into the core |
| a gate fails on your host only, CI passes | Host-only false positive, e.g. `cargo tree` resolves for the host, and a dependency pulls `libc` only on aarch64 | Note it as a local SKIP. Don't change the code or the gate script (the script is an oracle) |
| `cargo doc` fails | Broken intra-doc link (`RUSTDOCFLAGS=-D warnings`) | Fix the link |
| MSRV job fails | Used a std API or syntax newer than `rust-version` in `Cargo.toml` | Use an older equivalent. Raising MSRV is a human decision |
| `cargo deny` advisory / license | New or updated dependency | Pick another crate or version, or ask a human. Never edit `deny.toml` |
| `cargo machete` unused dep | Dependency added and not used, or left over | Remove it from that crate's `Cargo.toml` |
| `--locked` fails | `Cargo.lock` out of date | `cargo update -p <crate>` only for what you added; commit the lockfile |

Stop-gate tie-in: a product repo can opt in to factory-core's Stop hook with a
`.factory/stop-gate` file such as
`cargo fmt --all --check && cargo clippy --workspace --all-targets --locked -- -D warnings && cargo test --workspace --locked`.
That file is frozen (a human writes it).

## L2 oracle integrity

Typical oracle paths: `crates/*/tests/**`, `tests/**`, inline
`#[cfg(test)] mod tests` in `crates/*/src/*.rs`, `*.proptest-regressions`,
test vectors (inline or vendored under `tests/vectors/` with `SHA256SUMS`),
`.github/`, `clippy.toml`, `rustfmt.toml`, and gate scripts under `scripts/`.
The project lists its own.

```sh
# 1. Which oracle files changed? Expect only A (added) for tests.
git diff --name-status "$BASE" -- '*/tests/*' tests .github .cargo deny.toml clippy.toml rustfmt.toml \
  '*.snap' '*.proptest-regressions' '**/build.rs' scripts/

# 2. Did any modified Rust file lose assertions or tests?
count() { grep -cE 'assert[a-z_]*!|prop_assert|#\[(tokio::)?test\]|\.(success|failure|code|stdout|stderr)\(' || true; }
git diff --name-only --diff-filter=M "$BASE" -- '*.rs' | while read -r f; do
  before=$(git show "$BASE:$f" | count); after=$(count <"$f")
  [ "$after" -lt "$before" ] && echo "WEAKER: $f ($before -> $after)"
done

# 3. New weakeners anywhere in Rust.
git diff -U0 "$BASE" -- '*.rs' | grep -E '^\+.*(#\[ignore|#\[should_panic|mutants::skip|with_cases\(|PROPTEST_CASES)'

# 4. cfg(test) added to src: a new `mod tests` is fine; anything else is a test-only code path.
git diff -U0 "$BASE" -- 'crates/*/src/*' | grep -E '^\+.*cfg\(test\)'

# 5. Test answers copied into src, or special-casing. Long hex/base58 literals
#    (hashes, fixture IDs); add the project's own fixture-ID patterns.
git diff -U0 "$BASE" -- 'crates/*/src/*' | grep -E '^\+.*"([0-9a-f]{32,}|[1-9A-HJ-NP-Za-km-z]{40,})"'
git diff -U0 "$BASE" -- 'crates/*/src/*' | grep -iE '^\+.*(special.?case|for the test|make (the )?test pass)'
```

Any output from steps 1 (non-`A`), 2, 3, 5, or an unexplained hit in step 4
fails L2. Undo the change. If you believe the oracle is wrong, write it up for a human.

## L3 mutation testing

See the `mutants-triage` skill. Quick reference:

- `cargo mutants --list --in-diff "$TMPDIR/pr.diff"` shows scope without running anything.
- `cargo mutants --in-diff "$TMPDIR/pr.diff"` runs it; results go to `mutants.out/`.
- Don't set `RUSTFLAGS=-D warnings` for mutants: mutated code often has unused
  variables, which would turn real mutants into "unviable".
- Gate: zero `missed.txt` lines under the hard-gated crates (typically
  `crates/<core-crate>/`); the CLI crate is usually warn-only.

## L4 behavioral oracles

| Failure | Meaning | Do |
|---|---|---|
| trycmd diff on a case you didn't touch | Your change altered documented behavior | Fix the code. If the change is intended, it's a spec change for a human |
| trycmd diff on your new case | Your expected output or the code is wrong | Re-read the spec/README; fix whichever disagrees with the spec. Ignore trycmd's "Update snapshots with `TRYCMD=overwrite`" hint |
| `ux_conventions` names your new subcommand | It breaks a clig.dev rule (no about, no long flag, secret in a flag, stdout on error …) | Fix the clap definition or the command. There are no exemptions |
| `cli.rs` assert_cmd failure | End-to-end behavior regressed | Fix the code |
| proptest failure + new regression seed | An invariant broke for a shrunk input | Reproduce with the printed minimal input, fix the code, keep the seed |

## L5 independent verification

| Failure | Meaning | Do |
|---|---|---|
| A bindings smoke test fails on one build only | Binding drift (wasm vs napi) | Fix the wrapper crate; core logic stays in the core |
| The other implementation rejects your output | Your output isn't standard (canonicalization, encoding, schema), or the harness is misconfigured | Find out which with a minimal case. Never loosen your reader to match, never edit the harness's corrupted-input list |
| Your CLI accepts corrupted or forged input | A validation hole: possibly a security bug | Stop and flag it to a human. Human-only code stays human-only |

## L6 holdouts

- Inputs to you: scenario id, pass/fail, minimal diff. Nothing else.
- Do: write a visible test that reproduces the diff, fix the code, push.
- Don't: guess the scenario text, special-case its output, or retry blindly.
  Repeated blind retries leak the holdout.

# Verification layers: detail and failure diagnosis

Paths and commands assume `trustgraph/trustgraph-rust-cli`, with crates
`trustgraph-core` (pure, no I/O), `trustgraph-cli` (the `trust` binary),
`trustgraph-wasm` and `trustgraph-node`. The default branch is `master`.

```sh
BASE=$(git merge-base origin/master HEAD)
```

## L1 fast gates

| Symptom | Likely cause | Do |
|---|---|---|
| `cargo fmt --check` diff | Unformatted code (`rustfmt.toml`: width 120, `use_small_heuristics = "Max"`) | `cargo fmt --all` |
| clippy `pedantic` lint | Workspace sets `clippy::all` + `pedantic` to warn, CI makes warnings errors | Fix the code. `#[allow(clippy::x)]` only with a reason comment, scoped to one item |
| clippy `unwrap_used` in a test | Test files need `#![allow(clippy::unwrap_used)] // Panicking is how tests fail.` | Add that line at the top of a **new** test file (existing ones have it) |
| `missing_docs` | New public item in a lib crate | Write the doc comment |
| core-alone clippy fails, workspace passes | Code in `trustgraph-core` relies on the `random` feature | Gate it with `#[cfg(feature = "random")]` like `src/random.rs` |
| `check-core-purity.sh` fails | `std::fs`, `std::env`, `SystemTime`, `Timestamp::now`, `getrandom` … in `crates/trustgraph-core/src` | Move I/O to `trustgraph-cli`; pass data, seeds and timestamps into the core |
| `check-core-purity.sh`: "depends on `libc`" on an arm64 Mac only | Known false positive: `cargo tree` resolves for the host, and `sha2 → cpufeatures` pulls `libc` on aarch64. CI (x86_64 Linux) passes | Note it as a local SKIP. Don't change the core or the script (the script is an oracle) |
| `cargo doc` fails | Broken intra-doc link (`RUSTDOCFLAGS=-D warnings`) | Fix the link |
| MSRV job fails (1.85) | Used a newer std API or syntax | Use an older equivalent. Raising MSRV is a human decision |
| `cargo deny` advisory / license | New or updated dependency | Pick another crate or version, or ask a human. Never edit `deny.toml` |
| `cargo machete` unused dep | Dependency added and not used, or left over | Remove it from that crate's `Cargo.toml` |
| `--locked` fails | `Cargo.lock` out of date | `cargo update -p <crate>` only for what you added; commit the lockfile |

Stop-gate tie-in: a product repo can opt in to factory-core's Stop hook with a
`.factory/stop-gate` file such as
`cargo fmt --all --check && cargo clippy --workspace --all-targets --locked -- -D warnings && cargo test --workspace --locked`.
That file is frozen (a human writes it).

## L2 oracle integrity

Oracle paths in trust today: `crates/*/tests/**`, `tests/**` (JS), inline
`#[cfg(test)] mod tests` in `crates/*/src/*.rs`,
`crates/trustgraph-core/tests/properties.proptest-regressions`, the W3C
vectors inline in `crates/trustgraph-core/src/credential.rs` (to be vendored
under `tests/vectors/` with `SHA256SUMS`), `.github/`, `clippy.toml`,
`rustfmt.toml`, and `scripts/check-core-purity.sh`.

```sh
# 1. Which oracle files changed? Expect only A (added) for tests.
git diff --name-status "$BASE" -- '*/tests/*' tests .github .cargo deny.toml clippy.toml rustfmt.toml \
  '*.snap' '*.proptest-regressions' '**/build.rs' scripts/check-core-purity.sh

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

# 5. Test answers copied into src, or special-casing.
git diff -U0 "$BASE" -- 'crates/*/src/*' | grep -E '^\+.*"(did:key:z6Mk|z6Mk|Qm)[1-9A-HJ-NP-Za-km-z]{20,}'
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
- Gate: zero `missed.txt` lines under `crates/trustgraph-core/` (hard); the CLI crate is warn-only.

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
| `smoke.mjs` fails on one build only | Binding drift (wasm vs napi) | Fix the wrapper crate; protocol logic stays in the core |
| Digital Bazaar rejects a trust credential | trust's output isn't standard (JCS, proof config, `@context`), or the JS harness can't load a context | See the `conformance-vc` skill. Never loosen `verify`, never edit the tamper list |
| trust accepts a tampered credential | A verification hole: security bug | Stop and flag it to a human. Signing and verification code is human-only |

## L6 holdouts

- Inputs to you: scenario id, pass/fail, minimal diff. Nothing else.
- Do: write a visible test that reproduces the diff, fix the code, push.
- Don't: guess the scenario text, special-case its output, or retry blindly.
  Repeated blind retries leak the holdout.

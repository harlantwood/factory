# Triage patterns and worked examples (trustgraph-rust-cli)

## Patterns by mutant kind

| Mutant (as named in `missed.txt`) | Usually means | Killing test shape |
|---|---|---|
| `replace f -> bool with true` / `with false` | Only one branch of a predicate is tested | One test where it must be true, one where it must be false |
| `replace f -> Result<T> with Ok(Default::default())` | Tests check `is_ok()`, not the value | `assert_eq!(f(x).unwrap(), expected)` |
| `replace f -> Result<T> with Err(...)`, caught | Fine | None |
| `replace f -> Vec<T> with vec![]` / `String::new()` / `0` / `1` | Output is never compared, only its type or length | Assert the exact contents |
| `replace f with ()` (unit fn) | The side effect is never observed (store write, file perms, flush) | Observe it: read the store back, `stat` the file, check stdout |
| `replace > with >=` / `< with <=` / `== with !=` | No test at the boundary | Test the exact boundary value and its neighbors |
| `replace && with \|\|` / `\|\| with &&` | Only one operand is ever false | Inputs where exactly one side is true |
| `delete !` | The negated condition is untested in one direction | Both directions |
| `replace + with -` / `* with /` (scores, decay) | Arithmetic isn't pinned by an exact expected number | Assert exact scores, as `lens_and_rollups` does (`score == 0.8`, `confidence == 0.5`) |
| `delete match arm` | That variant is never exercised | One test per variant (`Format::Atom/Credential/Canonical`) |

## Worked example 1: a real gap, verified by hand

`crates/trustgraph-cli/src/main.rs` treats a closed stdout as success:

```rust
/// Being piped into `head` or similar is not an error.
fn is_broken_pipe(err: &anyhow::Error) -> bool { /* any cause is io::ErrorKind::BrokenPipe */ }
```

The mutant `replace is_broken_pipe -> bool with false` makes
`trust query | head -1` print `error: Broken pipe (os error 32)` and exit 1. We
applied it by hand to trustgraph-rust-cli `6c824a0`: the whole existing suite
(unit tests, `tests/cli.rs`) still passed, so the mutant is **missed**. (The
`with true` mutant is caught, because many tests expect failures.) This test
kills it: it passes on the real code and fails on the mutant.

```rust
// crates/trustgraph-cli/tests/pipe.rs
#![allow(clippy::unwrap_used)] // Panicking is how tests fail.

use std::fmt::Write as _;
use std::io::{BufRead, BufReader};
use std::process::{Command, Stdio};

#[test]
fn closed_stdout_is_not_an_error() {
    // `trust query | head -1`: the reader goes away early; trust must exit 0, silently.
    let home = tempfile::tempdir().unwrap();
    let mut atoms = String::new();
    for i in 0..3000 {
        writeln!(atoms, r#"{{"source":"alice","target":"t{i}"}}"#).unwrap();
    }
    assert_cmd::Command::cargo_bin("trust")
        .unwrap()
        .env("TRUST_HOME", home.path())
        .arg("add")
        .write_stdin(atoms)
        .assert()
        .success();

    // ~120 KB of NDJSON: more than a pipe buffer, so trust is still writing when we hang up.
    let mut child = Command::new(env!("CARGO_BIN_EXE_trust"))
        .env("TRUST_HOME", home.path())
        .arg("query")
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    let mut first = String::new();
    BufReader::new(child.stdout.take().unwrap()).read_line(&mut first).unwrap(); // reader dropped here
    let out = child.wait_with_output().unwrap();

    assert!(first.contains("\"target\":\"t0\""), "first line: {first}");
    assert!(out.status.success(), "exit {:?}, stderr {}", out.status, String::from_utf8_lossy(&out.stderr));
    assert!(out.stderr.is_empty(), "stderr: {}", String::from_utf8_lossy(&out.stderr));
}
```

Lessons: the output must be bigger than the OS pipe buffer (64 KiB), or the
child finishes before the reader hangs up and the test passes vacuously.
Build the input with `writeln!`, not `format!` + `collect` (clippy pedantic
flags `format_collect`).

## Worked example 2: probably equivalent (argue it, don't skip it)

`replace Output<W>::flush -> Result<()> with Ok(())` in `crates/trustgraph-cli/src/io.rs`.

- stdout is a `StdoutLock`, which is line-buffered, and every record ends with
  `\n`. Rust's runtime also flushes stdout on a normal exit. So no output is lost.
- The one difference would be a flush error (EPIPE) being reported, and a
  broken pipe is mapped to success anyway (example 1).
- Disposition: argue equivalence in the PR, with this reasoning and the
  `log/` showing which tests ran. A human may add
  `"replace Output<W>::flush -> Result<\\(\\)> with Ok\\(\\(\\)\\)"` to `exclude_re`.
  Before arguing, try to kill it: a test with stdout redirected to a full
  device (`/dev/full` on Linux) would tell the two apart, so it's only
  "equivalent" on platforms without one. Say so.

## Worked example 3: redundant guards make equivalent mutants (verified by hand)

In `TrustGraph::lens` (`crates/trustgraph-core/src/graph.rs`), the reach loop
skips non-positive edges (`if value <= 0.0 || target == root`), and the
scoring loop skips zero-weight agents (`if agent == root || weight <= 0.0`)
and zero voices (`if voice <= 0.0`). We hand-applied these on `6c824a0` and
ran `cargo test -p trustgraph-core -p trustgraph-cli`:

| Mutant | Result | Why |
|---|---|---|
| reach loop: `value <= 0.0` → `value < 0.0` | survived | Zero-trust edges now enter `reach`, but with weight 0, and the scoring loop drops weight-0 agents. Output is identical: equivalent |
| scoring loop: `weight <= 0.0` → `weight < 0.0` | survived | A weight-0 agent only arises with `--decay 0` or float underflow, and then `voice = weight * decay` is 0 and the `voice` guard drops it: equivalent |
| `let factor = if agent == root` → `agent != root` | caught by `cli.rs::lens_and_rollups` | Exact score assertions (`score == 0.8`, `confidence == 0.5`) |

Disposition: argue equivalence for both in the PR (no input distinguishes
them, and say which guard backstops each). Don't write a test that pokes at
internals to tell them apart. Note the overlap for a human (weight 0
implies voice 0, so the guards back each other up): fewer overlapping guards
would mean fewer equivalent mutants, but simplifying them is a code change for
a human to decide on. The README promise "distrust is shown but never
passed along" has its own test (`graph.rs::distrust_is_visible_but_not_transitive`),
and the `value <= 0.0` → `value > 0.0` mutant is caught by it and seven other core tests.

## Writing the test: checklist

- [ ] It fails on the mutant (`cargo mutants ... -F '<name>'` shows it caught).
- [ ] It passes on the real code (`cargo test -p <crate> <name>`).
- [ ] It asserts exact values (output line, score, exit code, stderr text), not just success.
- [ ] Its name states the behavior (`zero_trust_is_not_passed_along`), not the mutant.
- [ ] It's in a new `#[test]` (append-only), in the crate whose code was mutated.
- [ ] Test files start with `#![allow(clippy::unwrap_used)] // Panicking is how tests fail.`
      and pass clippy pedantic with `-D warnings`.

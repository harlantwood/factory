# Triage patterns and worked examples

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
| `replace + with -` / `* with /` (scores, totals) | Arithmetic isn't pinned by an exact expected number | Assert exact numbers (`score == 0.8`, `count == 3`), not ranges or signs |
| `delete match arm` | That variant is never exercised | One test per variant (`Format::Json/Ndjson/Markdown`) |

## Worked example 1: a real gap

Found in a real Rust CLI and verified by hand there; shown here on `notes`, a
made-up note-taking CLI. The pattern is common. `crates/<cli-crate>/src/main.rs`
treats a closed stdout as success:

```rust
/// Being piped into `head` or similar is not an error.
fn is_broken_pipe(err: &anyhow::Error) -> bool { /* any cause is io::ErrorKind::BrokenPipe */ }
```

The mutant `replace is_broken_pipe -> bool with false` makes
`notes list | head -1` print `error: Broken pipe (os error 32)` and exit 1.
With it applied by hand, the whole existing suite (unit tests and assert_cmd
tests) still passed, so the mutant was **missed**. (The `with true` mutant is
caught, because many tests expect failures.) This test kills it: it passes on
the real code and fails on the mutant.

```rust
// crates/<cli-crate>/tests/pipe.rs
#![allow(clippy::unwrap_used)] // Panicking is how tests fail.

use std::fmt::Write as _;
use std::io::{BufRead, BufReader};
use std::process::{Command, Stdio};

#[test]
fn closed_stdout_is_not_an_error() {
    // `notes list | head -1`: the reader goes away early; notes must exit 0, silently.
    let home = tempfile::tempdir().unwrap();
    let mut input = String::new();
    for i in 0..3000 {
        writeln!(input, r#"{{"title":"t{i}"}}"#).unwrap();
    }
    assert_cmd::Command::cargo_bin("notes")
        .unwrap()
        .env("NOTES_HOME", home.path())
        .arg("import")
        .write_stdin(input)
        .assert()
        .success();

    // ~120 KB of NDJSON: more than a pipe buffer, so notes is still writing when we hang up.
    let mut child = Command::new(env!("CARGO_BIN_EXE_notes"))
        .env("NOTES_HOME", home.path())
        .arg("list")
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    let mut first = String::new();
    BufReader::new(child.stdout.take().unwrap()).read_line(&mut first).unwrap(); // reader dropped here
    let out = child.wait_with_output().unwrap();

    assert!(first.contains("\"title\":\"t"), "first line: {first}");
    assert!(out.status.success(), "exit {:?}, stderr {}", out.status, String::from_utf8_lossy(&out.stderr));
    assert!(out.stderr.is_empty(), "stderr: {}", String::from_utf8_lossy(&out.stderr));
}
```

Lessons: the output must be bigger than the OS pipe buffer (64 KiB), or the
child finishes before the reader hangs up and the test passes vacuously.
Build the input with `writeln!`, not `format!` + `collect` (clippy pedantic
flags `format_collect`).

## Worked example 2: probably equivalent (argue it, don't skip it)

`replace Output<W>::flush -> Result<()> with Ok(())` in `crates/<cli-crate>/src/io.rs`.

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

## Worked example 3: redundant guards make equivalent mutants

Seen in a real scoring function: two loops, each with a guard, where one guard
backstops the other. Shown here as a `notes search` ranking:

```rust
for (note, weight) in candidates {
    if weight <= 0.0 { continue; }        // guard A: skip non-positive weights
    reach.push((note, weight));
}
for (note, weight) in reach {
    let score = weight * boost(note);
    if score <= 0.0 { continue; }         // guard B: skip zero scores
    results.push((note, score));
}
```

| Mutant | Result | Why |
|---|---|---|
| guard A: `weight <= 0.0` → `weight < 0.0` | survives | Zero-weight notes now enter `reach`, but their score is 0 and guard B drops them. Output is identical: equivalent |
| guard B: `score <= 0.0` → `score < 0.0` | may survive | If a zero score can only come from a zero weight, guard A already removed it: equivalent |
| guard A: `weight <= 0.0` → `weight > 0.0` | caught | Any test with a positive weight sees its results vanish |

Disposition: argue equivalence for each survivor in the PR (no input
distinguishes them, and say which guard backstops each). Don't write a test
that pokes at internals to tell them apart. Note the overlap for a human:
fewer overlapping guards would mean fewer equivalent mutants, but simplifying
them is a code change for a human to decide on. Make sure the documented
promise behind the guards (e.g. "negative weights are never ranked") has its
own test, so the mutants that matter are caught.

## Writing the test: checklist

- [ ] It fails on the mutant (`cargo mutants ... -F '<name>'` shows it caught).
- [ ] It passes on the real code (`cargo test -p <crate> <name>`).
- [ ] It asserts exact values (output line, score, exit code, stderr text), not just success.
- [ ] Its name states the behavior (`negative_weights_are_never_ranked`), not the mutant.
- [ ] It's in a new `#[test]` (append-only), in the crate whose code was mutated.
- [ ] Test files start with `#![allow(clippy::unwrap_used)] // Panicking is how tests fail.`
      and pass clippy pedantic with `-D warnings`.

---
name: trycmd-transcript
description: Write and run trycmd/snapbox CLI transcript tests (tests/cmd/*.md and *.toml) for a Rust CLI such as `trust`. Use when adding or changing a subcommand, flag, output shape, error message or exit code; when turning a bug report or dogfood session into a regression test; when documenting CLI behavior as executable examples; or when asked for "snapshot tests", "golden output", "CLI transcripts", "trycmd", "snapbox", or "insta for JSON". Covers the harness file, sandboxed TRUST_HOME, JSON/NDJSON output, `[..]` and `...` wildcards for timestamps, DIDs and content IDs, exit codes, and the rule that only humans approve snapshot overwrites.
---

# trycmd-transcript

A transcript is a markdown file of console sessions that renders as docs and
runs as a test. In the factory it is a **behavioral oracle (L4)**: once merged,
its expected output is the spec.

## The approval rule

- **Only humans approve snapshot output.** Never run `TRYCMD=overwrite`,
  `INSTA_UPDATE=always|new|unseen`, `INSTA_FORCE_PASS`, `cargo insta accept`, or
  `cargo insta review` (the guard blocks them).
- When a case fails, trycmd prints "Update snapshots with `TRYCMD=overwrite`".
  **Ignore it.** Fix the code.
- **New** cases are yours to write. Derive every expected line from the spec,
  README or `--help`, not from whatever the binary prints. `TRYCMD=dump`
  writes actual output to `dump/` for reading. Check each line against the spec
  before it becomes an expected line, and flag anything doubtful in the PR.
- Changing expected output in an **existing** case is a spec change. Stop,
  explain why in the PR, and ask for the `spec-change` label. A human edits it.

## One-time setup in trustgraph-rust-cli (a human reviews this)

1. Add `trycmd = "1.2"` to `[workspace.dependencies]`, and `trycmd.workspace = true`
   under `[dev-dependencies]` in `crates/trustgraph-cli/Cargo.toml`. This is a new
   dependency, so label the PR `needs-human-dep-review`.
2. Copy [templates/cli_transcripts.rs](templates/cli_transcripts.rs) to
   `crates/trustgraph-cli/tests/cli_transcripts.rs`.
3. Copy [templates/cmd/](templates/cmd/) to `crates/trustgraph-cli/tests/cmd/`.

These templates pass against trustgraph-rust-cli `6c824a0` with trycmd 1.2.1,
under `cargo clippy --all-targets` with `-D warnings` and `cargo fmt --check`.

## Layout

```
crates/trustgraph-cli/tests/
  cli_transcripts.rs            # harness: sets TRUST_HOME=home, TRUST_KEY=default, NO_COLOR=1
  cmd/
    first-rating.md             # the transcript
    first-rating.in/friend.json # fixtures; becomes the working directory
    first-rating.out/.keep      # turns on the sandbox (temp copy of .in/)
    verify-tampered.toml        # one command: args, status
    verify-tampered.stdin       # its stdin
    verify-tampered.stdout      # its expected stdout (add .stderr to check stderr)
```

- **Any case that writes state** (`key new`, `add`) needs `<case>.out/.keep`.
  Otherwise `TRUST_HOME=home` lands in the source tree.
- Cases without a sandbox must be read-only: `verify`, `id`, `convert`, `--help`.

## Writing a case

1. Name it after the user story: `import-friends.md`, `rollup-pipeline.md`, `verify-tampered.toml`.
2. Make output deterministic first, and use wildcards only for what can't be:

   | Varies | Make it fixed | Or elide |
   |---|---|---|
   | atom timestamp | `--timestamp 2026-01-01T00:00:00Z` or `--no-timestamp` | `"timestamp":"[..]"` |
   | proof time | `trust sign --created 2026-01-01T00:00:00Z` | `"created":"[..]"` |
   | DID from `key new` | a fixture signed by a fixed DID | `did:key:z6Mk[..]` |
   | content ID | fixed input gives a fixed `Qm…` | `Qm[..]` |
   | proofValue | fixed key, input and `--created` | `"proofValue":"z[..]"` |
   | paths (`trust info`) | n/a | `[ROOT]`, `[CWD]` |
   | long help text | n/a | `...` on its own line |

3. Mark exit codes: `? 1` for runtime failure or invalid credentials in `verify`,
   `? 2` for clap usage errors. No marker means success.
4. Elide as little as possible. `{"valid":false,"error":"[..]"}` still checks the
   shape and the verdict, but a bare `...` checks nothing.
5. Put a blank line before the closing fence: output ends in a newline, and
   trycmd drops one before the fence.

## JSON and NDJSON output

- `trust` prints compact JSON, one object per line, in a fixed key order
  (serde_json `preserve_order`). Expected lines can be exact.
- Use `--pretty` only in a case that is *about* `--pretty`.
- If key order or float formatting isn't stable, or you need to redact nested
  fields, use an insta JSON snapshot instead. See
  [references/format.md](references/format.md#insta-for-json).

## Pipes and stdin

trycmd runs no shell: `|`, `>` and `$(...)` don't work.

- Turn `a | b` into a fixture file in `<case>.in/` and pass it as `FILE`.
- Or write a `.toml` case with a `.stdin` file.
- Keep true pipeline tests, such as `trust lens --rollup | trust sign | trust add`,
  in assert_cmd (`tests/cli.rs`, the `Env::run(args, stdin)` helper).

## Run

```sh
cargo test -p trustgraph-cli --test cli_transcripts
cargo test -p trustgraph-cli --test cli_transcripts -- cli_transcripts trycmd=first-rating
TRYCMD=dump cargo test -p trustgraph-cli --test cli_transcripts   # read-only look at actual output, in dump/
```

Syntax details, `.toml` keys, and the insta setup are in
[references/format.md](references/format.md).

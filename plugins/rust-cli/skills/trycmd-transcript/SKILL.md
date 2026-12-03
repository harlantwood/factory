---
name: trycmd-transcript
description: Write and run trycmd/snapbox CLI transcript tests (tests/cmd/*.md and *.toml) for a Rust CLI. Use when adding or changing a subcommand, flag, output shape, error message or exit code; when turning a bug report or dogfood session into a regression test; when documenting CLI behavior as executable examples; or when asked for "snapshot tests", "golden output", "CLI transcripts", "trycmd", "snapbox", or "insta for JSON". Covers the harness file, a sandboxed data dir, JSON/NDJSON output, `[..]` and `...` wildcards for timestamps, random and content IDs, exit codes, and the rule that only humans approve snapshot overwrites.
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

## One-time setup in a product repo (a human reviews this)

1. Add `trycmd = "1.2"` to `[workspace.dependencies]`, and `trycmd.workspace = true`
   under `[dev-dependencies]` in `crates/<cli-crate>/Cargo.toml`. This is a new
   dependency, so label the PR `needs-human-dep-review`.
2. Copy [templates/cli_transcripts.rs](templates/cli_transcripts.rs) to
   `crates/<cli-crate>/tests/cli_transcripts.rs`, and set the env it pins to
   your CLI's own variables (data dir, profile, anything a developer's shell
   could leak in; the project's conventions list them).
3. Write your first cases in `crates/<cli-crate>/tests/cmd/`, modelled on
   [templates/cmd/](templates/cmd/). Those are written for `notes`, a made-up
   note-taking CLI, so they show the shapes and won't pass as-is.

The harness and the case shapes were checked on a real clap workspace with
trycmd 1.2.1, under `cargo clippy --all-targets` with `-D warnings` and
`cargo fmt --check`.

## Layout

```
crates/<cli-crate>/tests/
  cli_transcripts.rs            # harness: sets NOTES_HOME=home, NOTES_NOTEBOOK=default, NO_COLOR=1
  cmd/
    first-note.md               # the transcript
    first-note.in/shared.json   # fixtures; becomes the working directory
    first-note.out/.keep        # turns on the sandbox (temp copy of .in/)
    check-corrupted.toml        # one command: args, status
    check-corrupted.stdin       # its stdin
    check-corrupted.stdout      # its expected stdout (add .stderr to check stderr)
```

- **Any case that writes state** (`add`, `import`) needs `<case>.out/.keep`.
  Otherwise `NOTES_HOME=home` lands in the source tree.
- Cases without a sandbox must be read-only: `check`, `export`, `--help`.

## Writing a case

1. Name it after the user story: `import-shared.md`, `export-pipeline.md`, `check-corrupted.toml`.
2. Make output deterministic first, and use wildcards only for what can't be:

   | Varies | Make it fixed | Or elide |
   |---|---|---|
   | timestamp | a flag such as `--created 2026-01-01T00:00:00Z` | `"created":"[..]"` |
   | random ID (UUID, generated key) | a fixture made once with a fixed seed | `"id":"[..]"` |
   | content hash / ID | fixed input gives a fixed hash | `"sha256":"[..]"` |
   | signature | fixed key, input and timestamp | `"signature":"[..]"` |
   | paths (`notes info`) | n/a | `[ROOT]`, `[CWD]` |
   | long help text | n/a | `...` on its own line |

   A project skill adds rows for its own identifiers (key formats, URIs).

3. Mark exit codes: `? 1` for runtime failure or a negative verdict (`check` found invalid input),
   `? 2` for clap usage errors. No marker means success.
4. Elide as little as possible. `{"valid":false,"error":"[..]"}` still checks the
   shape and the verdict, but a bare `...` checks nothing.
5. Put a blank line before the closing fence: output ends in a newline, and
   trycmd drops one before the fence.

## JSON and NDJSON output

- A CLI that prints compact JSON, one object per line, in a fixed key order
  (serde_json `preserve_order`) can have exact expected lines.
- Use `--pretty` only in a case that is *about* `--pretty`.
- If key order or float formatting isn't stable, or you need to redact nested
  fields, use an insta JSON snapshot instead. See
  [references/format.md](references/format.md#insta-for-json).

## Pipes and stdin

trycmd runs no shell: `|`, `>` and `$(...)` don't work.

- Turn `a | b` into a fixture file in `<case>.in/` and pass it as `FILE`.
- Or write a `.toml` case with a `.stdin` file.
- Keep true pipeline tests, such as `notes export | notes import`, in
  assert_cmd (`tests/cli.rs`, with a helper like `run(args, stdin)`).

## Run

```sh
cargo test -p <cli-crate> --test cli_transcripts
cargo test -p <cli-crate> --test cli_transcripts -- cli_transcripts trycmd=first-note
TRYCMD=dump cargo test -p <cli-crate> --test cli_transcripts   # read-only look at actual output, in dump/
```

Syntax details, `.toml` keys, and the insta setup are in
[references/format.md](references/format.md).

---
name: clig-ux
description: CLI UX review for Rust/clap command-line tools such as `trust`, distilled from clig.dev and the trust CLI's own conventions (JSON/NDJSON in and out, stdout for data and stderr for messages, exit codes 0/1/2, `--help` with examples, NO_COLOR, `-` for stdin, no secrets in flags, global `--pretty`, composable pipes). Use when adding or renaming a subcommand or flag, changing output or error messages, reviewing a CLI PR for usability, or asked to "review the UX", "check CLI conventions", "is this command well designed", or "add a UX test". Includes a clap-tree integration test template (Cli::command()) that checks every subcommand automatically.
---

# clig-ux

Two halves:

1. **Mechanical rules**, enforced for every subcommand by
   [templates/ux_conventions.rs](templates/ux_conventions.rs), which walks clap's
   command tree. A new subcommand is checked the moment it exists, with nothing
   to opt into and no exemption list.
2. **Judgment rules**: you check these in review, or the `ux-judge` agent
   checks them from transcripts. The full rubric with rule IDs U1–U23 and
   trust's current status is in [references/checklist.md](references/checklist.md).

## Install the UX test (once per repo)

- Copy the template to `crates/trustgraph-cli/tests/ux_conventions.rs`. It needs
  no new dependencies (assert_cmd and tempfile are already dev-deps).
- `trust` is a binary-only crate, so the test pulls in the clap definition with
  `#[path = "../src/cli.rs"] mod cli;`. That means `src/cli.rs` must keep
  compiling on its own: imports from `trustgraph_core`, clap and jiff only, no
  `crate::` paths. Its inline unit tests also run a second time in this test
  binary, which is harmless.
- Run it with `cargo test -p trustgraph-cli --test ux_conventions`. It passes
  against trustgraph-rust-cli `6c824a0`. Planting `#[arg(long = "signedOnly")]`,
  an arg without help, or `--api-token` makes it fail with one line per violation.

What it asserts, for every command path (`trust`, `trust key`, `trust key new`, …):

- `Cli::command().debug_assert()` (clap's own consistency checks)
- Every command has an about with no trailing period. Every arg has help.
  Every flag has a kebab-case long form, and command names are kebab-case.
- No value-taking flag named like `*secret*`, `*password*`, `*token*`,
  `*private*`, `*seed*` (unless it's `--*-file`).
- Positional `FILE` args say that `-` reads stdin.
- `-h` and `--help`: exit 0, output on stdout, empty stderr, no ANSI escapes.
- An unknown flag exits 2, prints `Usage:` on stderr and nothing on stdout.
- Commands that read JSON, given empty or broken stdin: non-zero exit, empty
  stdout, and stderr starting with `error: `, with no panic.

## Review checklist (judgment)

Use [references/checklist.md](references/checklist.md) and check each rule
against `--help` output and real runs, not against the code's intent. The
ones that most often go wrong on trust:

- **U4/U22 partial output and partial state.** Does a failure halfway through
  NDJSON input leave half the work done? (`trust add` does today.) New
  commands should validate everything first, or document per-item semantics.
- **U9 actionable errors.** Say what failed and the next command to run, as
  `no key named x; create one with trust key new x` does.
- **U12 short flags.** `-v` is `--value` in `trust atom`. Don't add `-v`
  elsewhere with another meaning, and use `--verbose`/`-q` for chattiness.
- **U17 output contract.** Adding a JSON field is fine. Renaming or removing
  one, or changing a value's type (`value` is a string, scores are numbers),
  is a breaking spec change.
- **U19 composability.** Can the output of the new command be piped into
  `trust add`, `trust sign` or `jq`? Show it in the PR with a real pipeline.
- **U20 empty results.** Print nothing and exit 0 is right for pipes. Any hint
  for humans goes to stderr, and only on a TTY.

## When a rule fails

- Mechanical failure: fix the clap definition or the command. Never weaken
  the test or add exemptions; it's an oracle, and append-only.
- Judgment failure: fix it if it's in your change's scope. Otherwise file an
  issue with the rule ID and a transcript excerpt (see `dogfood-cli`).
- A rule seems wrong for trust: say so in the PR with the rule ID. A human
  decides, and updates both `checklist.md` and `agents/ux-judge.md`.

## Sources

- clig.dev (streams, help, flags, output, robustness, compatibility).
- The Heroku CLI style guide (descriptions without trailing periods,
  grep-friendly output, stable `--json`).
- trust's README ("JSON in, JSON out, one item per line") and its
  `crates/trustgraph-cli/src/{cli,main,io}.rs` behavior.

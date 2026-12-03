---
name: clig-ux
description: CLI UX review for Rust/clap command-line tools, distilled from clig.dev and the Heroku CLI style guide, with conventions for JSON-first CLIs (JSON/NDJSON in and out, stdout for data and stderr for messages, exit codes 0/1/2, `--help` with examples, NO_COLOR, `-` for stdin, no secrets in flags, global `--pretty`, composable pipes). Use when adding or renaming a subcommand or flag, changing output or error messages, reviewing a CLI PR for usability, or asked to "review the UX", "check CLI conventions", "is this command well designed", or "add a UX test". Includes a clap-tree integration test template (Cli::command()) that checks every subcommand automatically.
---

# clig-ux

Two halves:

1. **Mechanical rules**, enforced for every subcommand by
   [templates/ux_conventions.rs](templates/ux_conventions.rs), which walks clap's
   command tree. A new subcommand is checked the moment it exists, with nothing
   to opt into and no exemption list.
2. **Judgment rules**: you check these in review, or the `ux-judge` agent
   checks them from transcripts. The full rubric with rule IDs U1–U23 is in
   [references/checklist.md](references/checklist.md).

The project's own conventions (domain terms, known exceptions such as a
short flag with a non-standard meaning, current status per rule) live in its
CLAUDE.md or a project skill that complements this one. Examples here use
`notes`, a made-up note-taking CLI.

## Install the UX test (once per repo)

- Copy the template to `crates/<cli-crate>/tests/ux_conventions.rs`, and set
  `BIN` and the env in `cli_cmd()` to your CLI's. It needs only `assert_cmd`
  and `tempfile` as dev-deps (adding either is a new dependency for review).
- For a binary-only crate, the test pulls in the clap definition with
  `#[path = "../src/cli.rs"] mod cli;`. That means `src/cli.rs` must keep
  compiling on its own: imports from external crates (clap, your core
  library) only, no `crate::` paths. Its inline unit tests also run a second
  time in this test binary, which is harmless. If the crate has a lib target,
  import `Cli` from it instead.
- Run it with `cargo test -p <cli-crate> --test ux_conventions`. It was checked
  on a real clap workspace: planting `#[arg(long = "sortBy")]`, an arg without
  help, or `--api-token` makes it fail with one line per violation.

What it asserts, for every command path (`notes`, `notes notebook`, `notes notebook new`, …):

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
ones that most often go wrong:

- **U4/U22 partial output and partial state.** Does a failure halfway through
  NDJSON input leave half the work done? New commands should validate
  everything first, or document per-item semantics.
- **U9 actionable errors.** Say what failed and the next command to run, as
  `no notebook named x; create one with notes notebook new x` does.
- **U12 short flags.** If the project already gives a conventional short
  (`-v`, `-q`, `-f`) another meaning (its conventions list such exceptions),
  don't add that short elsewhere with yet another meaning. Use
  `--verbose`/`-q` for chattiness.
- **U17 output contract.** Adding a JSON field is fine. Renaming or removing
  one, or changing a value's type (an ID that's a string stays a string,
  counts stay numbers), is a breaking spec change.
- **U19 composability.** Can the output of the new command be piped into the
  CLI's input commands (`notes import`) or `jq`? Show it in the PR with a
  real pipeline.
- **U20 empty results.** Print nothing and exit 0 is right for pipes. Any hint
  for humans goes to stderr, and only on a TTY.

## When a rule fails

- Mechanical failure: fix the clap definition or the command. Never weaken
  the test or add exemptions; it's an oracle, and append-only.
- Judgment failure: fix it if it's in your change's scope. Otherwise file an
  issue with the rule ID and a transcript excerpt (see `dogfood-cli`).
- A rule seems wrong for this project: say so in the PR with the rule ID. A human
  decides, and updates both `checklist.md` and `agents/ux-judge.md`.

## Sources

- clig.dev (streams, help, flags, output, robustness, compatibility).
- The Heroku CLI style guide (descriptions without trailing periods,
  grep-friendly output, stable `--json`).
- Conventions proven on a real JSON-first Rust CLI ("JSON in, JSON out, one
  item per line"). A project adds its own in a project skill.

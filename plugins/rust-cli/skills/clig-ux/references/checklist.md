# CLI UX checklist (clig.dev + conventions for JSON-first CLIs)

Each rule is binary: PASS, FAIL, or N/A, with evidence. **How** says whether
`templates/ux_conventions.rs` checks it (*mech*), a transcript can show it
(*transcript*), or it needs judgment (*judge*). Examples use `notes`, a
made-up note-taking CLI.

A project tracks its own status per rule, and any accepted exceptions, in its
CLAUDE.md or a project skill, not here.

The `ux-judge` agent carries a compact copy of these IDs and pass criteria.
**When you change a rule here, change `agents/ux-judge.md` in the same PR.**

## Streams and exit codes

| ID | Rule | How |
|---|---|---|
| U1 | stdout carries only data: JSON/NDJSON, or bare values such as one ID per line. Messages, warnings and progress go to stderr | transcript, judge |
| U2 | An error is one `error: <what happened>` line on stderr (the anyhow chain `{err:#}`), plus clap's usage for usage errors. No panics, backtraces, `ERR`/`WARN` log prefixes or color | mech (bad input), transcript |
| U3 | Exit 0 = success; 1 = runtime failure or a negative verdict (`notes check` found invalid input); 2 = usage error (clap). Broken pipe (`notes list \| head -1`) exits 0 silently | mech (usage), transcript |
| U4 | On failure, stdout holds no garbage or half-written lines. It's either empty or complete NDJSON records for items that really succeeded | mech (empty and invalid input), transcript |

## Help and discoverability

| ID | Rule | How |
|---|---|---|
| U5 | Every command and subcommand has a one-line about, without a trailing period | mech |
| U6 | Every argument and flag has help text; defaults are shown (`[default: …]`) | mech (help exists), judge (defaults) |
| U7 | Root `--help` ends with an `Examples:` block of real pipelines. A new workflow adds an example line | mech (block exists), judge (coverage) |
| U8 | `-h`/`--help` work on every command, exit 0 and print to stdout. `--version` prints `<bin> X.Y.Z` | mech |
| U9 | Errors are actionable: what failed, why, and the next step. Example: "no notebook named `x`; create one with `notes notebook new x`" | judge |
| U10 | Typos get a suggestion and are never auto-run (clap: "tip: a similar subcommand exists: 'list'") | transcript |

## Flags and arguments

| ID | Rule | How |
|---|---|---|
| U11 | Every flag has a long form in kebab-case (`--sort-by`, `--title-prefix`) | mech |
| U12 | Short flags are reserved for the most common flags, and never take on a conventional short's meaning in new code. A project's existing exception (e.g. `-v` meaning something other than `--verbose`) is documented by the project and never spreads | judge |
| U13 | No secrets in flag values or env vars. Secrets come from stdin or a `--*-file`; secret output only on explicit request; secret files `0600` | mech (name heuristic), judge |
| U14 | Commands that read input take `FILE` or stdin, with `-` meaning stdin, and the help says so. They accept one JSON document, NDJSON, or concatenated JSON | mech (help mentions `-`), transcript |
| U15 | Never hang waiting on a terminal: if input is expected and stdin is a TTY, fail with a hint (e.g. "expected JSON on stdin; pipe some in, or pass a file name") | judge (needs a pty) |
| U16 | Flags beat env, and env beats defaults (`--home` > `NOTES_HOME`, `--notebook` > `NOTES_NOTEBOOK`). Env names appear in `--help` | transcript |

## Output

| ID | Rule | How |
|---|---|---|
| U17 | JSON is the default (and always the default when stdout isn't a TTY): compact, one object per line. Global `--pretty` is for humans. Field names are a contract: adding is fine, renaming or removing is a spec change. A later `--format table` for TTYs must keep JSON as the piped default | transcript, judge |
| U18 | No color or ANSI escapes when `NO_COLOR` is set, `TERM=dumb`, or the stream isn't a TTY | mech (help output) |
| U19 | Composable: where it makes sense, one command's output is valid input to the next (`notes export \| notes import`, `notes list \| jq`). A record shape the input commands reject (e.g. `unknown field id`) is a FAIL, or needs a documented `jq` step | transcript (dogfood), judge |
| U20 | Empty results print nothing and exit 0, so pipes work. A human-facing hint, if any, goes to stderr and only when stderr is a TTY | transcript, judge |

## Safety and state

| ID | Rule | How |
|---|---|---|
| U21 | Overwriting or destructive operations need an explicit flag (`--force`) and fail without it, naming the flag. Example: "notebook `work` already exists (use --force to replace it)" | transcript |
| U22 | Validate all input before changing state, or document per-item semantics. A bad item 2 of 3 that leaves item 1 stored, undocumented, is a FAIL | transcript (dogfood) |
| U23 | Names are consistent: lowercase kebab-case commands, noun groups with verb subcommands (`notebook new`), and the same domain terms (the project lists them; for `notes`: note, notebook, tag) in help, errors and README | mech (kebab), judge (terms) |

## Mechanical vs judged

- *mech* rules are enforced for every subcommand by `ux_conventions.rs`. A
  violation is a test failure, and the fix goes in the clap definition or the
  command, never an exemption list.
- *judge* and *transcript* rules go to the `ux-judge` agent, which reads
  transcripts only. Its verdicts are advisory: a human decides.

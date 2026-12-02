---
name: dogfood-cli
description: Try out a CLI the way a real user would, in an isolated scratch HOME/TRUST_HOME. Run persona tasks (new user creates an identity, rates, vouches, imports friends' atoms, views their lens), record the session as a trycmd transcript, note friction, then file findings as issues and new tests. Use when asked to "try it out", "dogfood", "kick the tires", "test like a user", "explore the CLI", or "find UX problems"; after a feature lands, before a release, or when a change touches output, errors or help. Ships 5 persona scenarios for the `trust` CLI and a session recorder (scripts/rec.sh).
---

# dogfood-cli

Unit tests check what the author thought of. Dogfooding checks what a user
runs into. Every session produces **artifacts that become tests**: a
transcript, friction notes, issues, and new transcript cases.

## Ground rules

- **Be the user, not the author.** Learn only from `trust --help`, the
  subcommands' `--help`, and the README. Don't read `src/` during a session; if
  you need the code to understand an error, that's a finding.
- **Isolate everything.** Never touch the real keystore or store. `rec.sh`
  points `HOME`, `TRUST_HOME` and the `XDG_*` dirs at a fresh temp dir, unsets
  `TRUST_KEY`, and sets `NO_COLOR=1`.
- **Write friction down when it happens**, as expected vs. got, before you
  work around it.
- **Don't fix things mid-session.** Finish the persona, then triage.

## Run a session

```sh
cargo build -p trustgraph-cli                     # debug build is fine
export PATH="$PWD/target/debug:$PATH"
mkdir -p target/dogfood                           # target/ is gitignored
source <this skill>/scripts/rec.sh "$PWD/target/dogfood/p1-new-user.md" "Persona 1: new user"

rec trust --help
rec trust key new
rec trust atom --target https://sushi.example --content sushi --value 0.9 --sign
rec_sh 'trust atom -t https://sushi.example -c sushi -v 0.9 --sign | trust add'
rec trust lens --topic ramen
note "friction: lens printed nothing and exited 0; I couldn't tell 'no data' from 'wrong topic'"
```

- `rec CMD…` runs one command and writes a `console` block: the command,
  `? <exit>` if non-zero, and stdout then stderr. A comment after the block
  records `exit=… stdout=…B stderr=…B`, which shows stream mix-ups at a glance.
- `rec_sh '…'` runs a pipeline under `bash -o pipefail` and records an `sh` block.
  trycmd skips `sh` blocks: they're for the judge and for humans.
- `note …` adds a `> **Note:**` line.
- Paths under the scratch dir are written as `[ROOT]`. With `rec`, everything
  stays in one shell, so `TRUST_HOME` persists across commands.
- The recorder's `console` blocks run unchanged as trycmd cases. This was
  checked against trust `6c824a0`: a recorded session passed as
  `tests/cmd/*.md`, apart from random DIDs and timestamps, which you elide.

## Personas

Five scenarios for `trust` are in
[references/personas.md](references/personas.md):

1. New user, first ten minutes
2. Vouching between friends
3. Importing friends' atoms (and forgeries)
4. Scripting and pipes power user
5. Key custodian moving machines

Run them in order the first time; later, pick the ones a change touches. Each
persona lists a goal, a starting point, probes that must happen, and what the
README promises.

## Triage findings

Sort each note into one bucket:

| Finding | Bucket | Output |
|---|---|---|
| Behavior contradicts README or `--help` | **bug** | A failing transcript or assert_cmd test reproducing it (a new file), plus an issue linking it |
| Works as documented but confused you (silent empty output, unclear error, missing example) | **friction** | Issue labelled `ux`, with the transcript excerpt and the clig-ux rule ID (U1–U23) |
| Docs are missing or wrong | **docs** | Issue, or a doc fix in the same PR if it's in scope |
| Crash, panic, data loss, partial state | **bug, high** | Failing test first, then the issue. Signing or verify problems go straight to a human |

Then:

1. **Judge.** Hand the transcript paths to the `ux-judge` agent. It sees only
   the transcripts and scores them against the clig-ux rubric. Its verdicts
   are advisory, so put them in the PR or issue, not in a gate.
2. **Promote.** Turn clean `console` blocks into `tests/cmd/<persona>.md`
   (see `trycmd-transcript`). Elide or pin DIDs, IDs and timestamps, add
   `<case>.out/.keep` for the sandbox, and turn `sh` pipelines into fixture
   files. Promotions are new files only; a human reviews them.
3. **File issues** in the product repo only (never third-party repos), one
   finding per issue:
   `gh issue create --title "dogfood: <one line>" --label dogfood --body-file <file>`,
   with the persona, the exact commands, expected vs. got, the rule ID, and
   the transcript excerpt. Search open issues first (`gh issue list --label dogfood`)
   to avoid duplicates.

## Report

End with a short table: persona, commands run, findings (bug / friction /
docs), issues filed, transcripts promoted. Attach the session files from
`target/dogfood/` to the PR or issue; never commit them as-is.

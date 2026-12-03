# rust-cli

Rust command-line craft for the factory: verify, test, try out, and
UX-review CLIs. For any Cargo workspace with a clap binary. It implements
PR 4 ("Rust CLI verification kit") of the
[research report](https://harlantwood.github.io/factory/)'s plan.

| Skill | What it does |
|---|---|
| [`rust-verify`](skills/rust-verify) | The layered checklist: L1 fast gates (`scripts/fast-gates.sh`) → L2 oracle integrity → L3 mutants → L4 behavioral → L5 independent → L6 holdouts. Fix the code, never the oracle |
| [`trycmd-transcript`](skills/trycmd-transcript) | Markdown CLI transcripts (`tests/cmd/*.md`, `*.toml`): harness, a sandboxed data dir, wildcards for IDs/timestamps. Only humans approve snapshot changes |
| [`mutants-triage`](skills/mutants-triage) | `cargo mutants --in-diff`, reading `mutants.out/`, killing test vs. equivalent, and a `.cargo/mutants.toml` template |
| [`clig-ux`](skills/clig-ux) | The CLI UX rubric (U1–U23), plus a clap-tree test that checks every subcommand |
| [`dogfood-cli`](skills/dogfood-cli) | Persona sessions in a scratch home, recorded as trycmd transcripts (`scripts/rec.sh`), turned into issues and tests |

| Agent | What it does |
|---|---|
| [`ux-judge`](agents/ux-judge.md) | Scores transcripts against U1–U23, with a binary verdict per rule. Never sees code. Advisory |

Examples throughout use `notes`, a made-up note-taking CLI (`notes add`,
`notes list`, `notes export`, …), so the templates show shapes rather than
passing as-is.

## What the product repo supplies

These skills hold no project facts. A product repo supplies them in its
`CLAUDE.md` or in a project skill that complements these (Claude Code loads
both):

- the default branch, if `origin/HEAD` isn't set
- the crates: which is the binary (`<cli-crate>`), which are hard-gated for
  mutants (`<core-crate>`), which are bindings tested from another language
- human-only paths (signing, crypto, auth) the agent never edits
- the CI commands to mirror, and `FAST_GATES_SOLO` / `FAST_GATES_SCRIPTS` for
  `fast-gates.sh`
- env vars for isolation: the data-dir variable and anything a developer's
  shell could leak in (`REC_BIN`, `REC_HOME_VAR`, `REC_UNSET` for `rec.sh`)
- UX conventions: domain terms, accepted exceptions to the rubric, and its
  current status per rule
- its own personas, transcript fixtures, and independent (L5) checks

## What was checked

The harness and test templates were run against a real clap workspace (a
binary-only CLI crate plus a pure core crate) with trycmd 1.2.1, in that
project's form, and passed under `cargo test`, `cargo fmt --check` and
`cargo clippy --all-targets` with `-D warnings`:

- the trycmd harness and example cases
- the `ux_conventions.rs` clap-tree test (which also fails as expected on
  planted violations)
- the broken-pipe killing test in `mutants-triage/references/triage.md`
- `rec.sh` output, run unchanged as a trycmd case

`fast-gates.sh` was also run there; the only red gate was a known host-only
false positive on arm64, documented in the skill.

Since then the templates have been made project-agnostic: the `notes` examples
are illustrative and haven't been run. Not run at all: `cargo mutants` (the
mutants examples were applied by hand; cargo-mutants itself wasn't installed).

## Install

```sh
claude plugin marketplace add harlantwood/factory
claude plugin install rust-cli@factory
```

Pair it with `factory-core`: its guard hooks enforce the rules these skills
state (frozen oracle paths, append-only tests, no snapshot approval, no
`cargo install`).

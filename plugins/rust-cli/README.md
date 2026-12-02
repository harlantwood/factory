# rust-cli

Rust command-line craft for the factory: verify, test, try out, and
UX-review CLIs. Written for
[`trustgraph/trustgraph-rust-cli`](https://github.com/trustgraph/trustgraph-rust-cli)
(the `trust` CLI) and usable on any Cargo workspace with a clap binary. It
implements PR 4 ("Rust CLI verification kit") of the
[research report](https://harlantwood.github.io/factory/)'s plan.

| Skill | What it does |
|---|---|
| [`rust-verify`](skills/rust-verify) | The layered checklist: L1 fast gates (`scripts/fast-gates.sh`) → L2 oracle integrity → L3 mutants → L4 behavioral → L5 independent → L6 holdouts. Fix the code, never the oracle |
| [`trycmd-transcript`](skills/trycmd-transcript) | Markdown CLI transcripts (`tests/cmd/*.md`, `*.toml`): harness, sandboxed `TRUST_HOME`, wildcards for DIDs/IDs/timestamps. Only humans approve snapshot changes |
| [`mutants-triage`](skills/mutants-triage) | `cargo mutants --in-diff`, reading `mutants.out/`, killing test vs. equivalent, and a `.cargo/mutants.toml` template |
| [`clig-ux`](skills/clig-ux) | The CLI UX rubric (U1–U23), plus a clap-tree test that checks every subcommand |
| [`dogfood-cli`](skills/dogfood-cli) | Persona sessions in a scratch home, recorded as trycmd transcripts (`scripts/rec.sh`), turned into issues and tests |
| [`conformance-vc`](skills/conformance-vc) | trust ↔ Digital Bazaar `eddsa-jcs-2022` sign/verify plus tamper tests. **Template, not run yet**: needs a spike |

| Agent | What it does |
|---|---|
| [`ux-judge`](agents/ux-judge.md) | Scores transcripts against U1–U23, with a binary verdict per rule. Never sees code. Advisory |

## What was checked

These templates were run against a scratch copy of trustgraph-rust-cli at
`6c824a0` with trycmd 1.2.1, and passed under `cargo test`, `cargo fmt --check`
and `cargo clippy --all-targets` with `-D warnings`:

- the trycmd harness and example cases
- the `ux_conventions.rs` clap-tree test (which also fails as expected on
  planted violations)
- the broken-pipe killing test in `mutants-triage/references/triage.md`
- `rec.sh` output, run unchanged as a trycmd case

`fast-gates.sh` was also run there; core-purity was the only red gate, a
known false positive on arm64 hosts that is documented in the skill.

Not run: `cargo mutants` and `conformance.mjs`. The mutants examples were
applied by hand; cargo-mutants itself wasn't installed.

## Install

```sh
claude plugin marketplace add harlantwood/factory
claude plugin install rust-cli@factory
```

Pair it with `factory-core`: its guard hooks enforce the rules these skills
state (frozen oracle paths, append-only tests, no snapshot approval, no
`cargo install`).

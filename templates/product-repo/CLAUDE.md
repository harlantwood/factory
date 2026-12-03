# <project>: notes for agents

<One paragraph: what this repo is, its main crates or packages, and where the
architecture and roadmap docs live.>

## Build and test

```sh
cargo fmt --all --check
cargo clippy --workspace --all-targets --locked -- -D warnings
cargo test --workspace --locked
# <any project-specific checks>
```

The same gate lives in `.factory/stop-gate`. <MSRV, extra targets, and where
CI defines them.>

## Crate map

- `crates/<core>`: <what it holds; any purity rules, e.g. no I/O>.
- `crates/<cli>`: <the binary: parsing, stdin/stdout, all I/O>.

## Rules

- **Sensitive code is human-gated.** <Signing, crypto, schema or other files
  agents must not edit> are frozen for agents (`.factory/frozen-paths`).
  Propose changes there in the PR; a human makes them.
- **Tests are append-only** for agents: add tests, never weaken them.
- <Lint policy, output conventions, standards to follow.>
- <Project skills in `.claude/skills/` that complement or override the
  factory's, and when to use them.>

## Factory

This repo is worked on by the [factory](https://github.com/harlantwood/factory).
Maintainers start a run by labeling an issue `factory:go`; the factory posts a
plan; `factory:plan-approved` starts the build; a human merges. See
`CONTRIBUTING-AI.md`.

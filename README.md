# Factory

An autonomous, self-improving software factory, packaged as Claude Code plugins.

📊 **[Research](docs/research/)**: what the best software factories do, and
how they improve themselves.

The factory plans, builds, tests and proposes changes to the product repos
that adopt it. It also improves its own skills and processes, under human
review. It is project-agnostic: a product repo installs these plugins and
overrides or complements them with its own project skills.

## How it works

- **Light factory.** Agents plan, build, test and open **draft PRs**. A
  human approves plans and merges. Autonomy is earned one task class at a
  time, never for signing code.
- **Protected oracle first.** The agent cannot edit its judges: tests are
  append-only, vectors, snapshots, CI and agent config are frozen, and CI
  reruns everything itself.
- **Two loops.** The inner loop ships product changes; an outer loop turns
  retro learnings into small, benchmarked edits to the factory itself.

## What's here

This repo is a [Claude Code plugin marketplace](https://code.claude.com/docs/en/plugin-marketplaces):

| Plugin | What it holds |
|---|---|
| [`factory-core`](plugins/factory-core) | The pipeline, the self-improvement loop, and guard hooks |
| [`rust-cli`](plugins/rust-cli) | Rust CLI craft: layered verification, trycmd transcripts, mutation triage, clig.dev UX review, dogfooding |

Design notes: [threat model](docs/threat-model.md), [etiquette](docs/etiquette.md).

## Use it

```sh
claude plugin marketplace add harlantwood/factory
claude plugin install factory-core@factory
```

Product repos pin the marketplace to a commit in `.claude/settings.json`
rather than following `main`, so a factory change only reaches a product
after a reviewed pin bump. To put a repo on the factory, copy in
[`templates/product-repo/`](templates/product-repo) and follow its README.

### The pipeline

```
issue + factory:go ─▶ planner ─▶ plan comment ─▶ factory:plan-approved (human)
   ─▶ implementer (tests first, guard hooks, stop gate) ─▶ draft PR
   ─▶ reviewer (read-only, fresh context) ─▶ CI + oracle-diff ─▶ human merges ─▶ retro
```

Runs happen in the product repo's Actions via the reusable
[`agent-run.yml`](.github/workflows/agent-run.yml): sandboxed, budget-capped,
with a single-repo GitHub App token and the factory loaded from a pinned
commit. Locally, the same skills run in any Claude Code session:
`/factory-core:run-issue 42`.

## Develop it

```sh
scripts/validate.sh   # manifests, frontmatter, shellcheck, hook tests
```

See [CLAUDE.md](CLAUDE.md) for the rules (the big one: never change `evals/`
in the same PR as the skills it measures).

## License

Apache-2.0

# Factory

An autonomous, self-improving software factory for [Trust Graph](https://trustgraph.net).

📊 **[Read the research report](https://harlantwood.github.io/factory/)**: what
the best software factories do, and the decisions behind this one.

The factory plans, builds, tests and proposes changes to Trust Graph's Rust
command-line tools, starting with
[`trustgraph/trustgraph-rust-cli`](https://github.com/trustgraph/trustgraph-rust-cli)
(the `trust` CLI). It also improves its own skills and processes, under human
review.

## How it works

- **Light factory.** Agents plan, build, test and open **draft PRs**. A
  human approves plans and merges. Autonomy is earned one task class at a
  time, never for signing code.
- **Protected oracle first.** The agent cannot edit its judges: tests are
  append-only, vectors, snapshots, CI and agent config are frozen, and CI
  reruns everything itself.
- **Two loops.** The inner loop ships product changes; an outer loop turns
  retro learnings into small, benchmarked edits to the factory itself.
- **Dogfoods Trust Graph.** Work is provenance-signed, and maintainers rate
  the factory with Trust Atoms.

## What's here

This repo is a [Claude Code plugin marketplace](https://code.claude.com/docs/en/plugin-marketplaces):

| Plugin | What it holds |
|---|---|
| [`factory-core`](plugins/factory-core) | The pipeline, the self-improvement loop, and guard hooks |
| [`rust-cli`](plugins/rust-cli) | Rust CLI craft: build, verify, try out, UX review |
| [`trust-ecosystem`](plugins/trust-ecosystem) | W3C VC 2.0, DIDs, Trust over IP, and other trust-tech knowledge |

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

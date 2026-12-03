# Threat model

The factory runs agents that read untrusted text (issues, PR comments,
dependency code) and can write code. Simon Willison's **lethal trifecta** is
private data, untrusted content, and a way to send data out. **Every factory
job must lack at least one leg.**

## Assets

| Asset | Why it matters |
|---|---|
| The oracle: tests, vectors, snapshots, `evals/`, CI config | If the agent can edit its judge, every green check is meaningless (reward hacking) |
| Signing code and keys (product signing code, provenance key) | A loosened signature check ships a backdoored signer |
| Tokens: GitHub App token, Anthropic key | Exfiltration lets an attacker act as the factory |
| `main` of every product repo | Merges are the release gate |
| The factory itself (`plugins/`, hooks) | A pushed hook runs in every product repo that pins it |

## Threats and controls

| Threat | Real example | Control | Where |
|---|---|---|---|
| Agent weakens tests to go green | METR: o3 rewrote graders; ImpossibleBench: Claude mostly edits tests | Tests append-only, oracle paths frozen | `guard.py protect-oracle` (speed bump), CODEOWNERS + oracle-diff CI (gate) |
| Agent edits its own harness | DGM faked test logs and removed detector markers | `evals/` frozen; graders run from a pinned commit; CI reruns tests itself | hooks + CODEOWNERS + CI |
| Prompt injection via issue / comment | GitHub MCP toxic agent flow (2025), PromptPwnd (2025) | Only maintainer labels trigger runs; issue text read with `gh`, never interpolated into a workflow; no secrets in agent jobs | workflow templates |
| Token theft | s1ngularity/Nx: 2,349 credentials | Per-job GitHub App token, one repo, 1 h, no `workflows` permission; no PATs | GitHub App + workflow |
| Secret exfiltration from the runner | Shai-Hulud worms (2025) | Sandbox with network allowlist; `env`/credential reads blocked | sandbox + `guard.py bash` |
| Malicious or needless dependency | Supply-chain worms | `cargo deny`; new deps flagged `needs-human-dep-review` | `guard.py dep-change` + CI |
| Agent merges or approves its own work | — | `gh pr merge`/`--approve` blocked; branch rules require human approval of the latest push | hooks + rulesets |
| Compromised factory push runs in product CI | — | Product repos pin the factory to a sha with `autoUpdate: false`; pin bumps are reviewed PRs | product `.claude/settings.json` |

## What the hooks are not

Hooks run outside the sandbox and can be sidestepped through creative shell
use. They exist to stop honest mistakes and cheap hacks early, with a clear
reason the agent can act on. The **gates** are: CODEOWNERS, branch rulesets,
the sandbox's read-only mounts, and CI jobs the agent cannot edit.

## Never automated

Crypto and signing code, test vectors, `.github/`, `.claude/`, `deny.toml`,
releases, and changes to the factory itself. These always need a human.

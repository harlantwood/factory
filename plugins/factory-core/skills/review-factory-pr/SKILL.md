---
name: review-factory-pr
description: The meta-guard. Reviews a pull request to the factory itself (skills, agents, hooks, workflows, evals) for evaluator tampering, weakened guards, scope creep, bloat, and unmeasured claims. Use on every PR to harlantwood/factory, especially curator PRs and anything touching hooks, evals or workflows.
---

# Review a change to the factory

The factory improving itself is the riskiest loop: a self-improving system
that can edit its evaluator will learn to edit its evaluator (DGM faked test
logs and removed its own hallucination markers). This review is the human's
second pair of eyes; it never replaces the human.

## Blocking checks

1. **Evaluator integrity.** Any change under `evals/` in the same PR as
   changes to `plugins/` → blocking. Any grader made easier (looser regex,
   fewer graders, lower weights, criteria softened) → blocking unless the PR
   is a human-authored benchmark PR.
2. **Guards only get stricter.** In `plugins/*/hooks/`: removed frozen globs,
   removed bash rules, new allow-paths, raised stop-gate limits, new off
   switches → blocking. Check the hook tests still cover every rule.
3. **Workflow safety.** In `.github/workflows/` and `templates/`: new
   secrets exposed to agent jobs, broader token permissions, untrusted text
   (`github.event.*.title/body`, comments) interpolated into prompts or
   `run:` lines, `pull_request_target`, unpinned third-party actions on
   privileged jobs, removed sandbox or budget caps → blocking.
4. **Measured claims.** A curator PR must include a scorecard from the frozen
   benchmark. "Should help" without numbers → blocking.
5. **Provenance.** Each delta cites the learning entries or review comments
   behind it.

## Non-blocking (max 3)

- **Bloat**: SKILL.md over ~150 lines, duplicated guidance across skills,
  instructions that restate what hooks already enforce.
- **Vagueness**: steps that can't be followed mechanically.
- **Deletion opportunities**: guidance the base model no longer needs.

## Output

Same format as `review-diff`: verdict, numbered blocking findings with
file:line and evidence, then at most 3 non-blocking notes.

---
name: run-issue
description: Runs the whole factory pipeline for one GitHub issue (plan, human approval, build, self-check, review, draft PR, retro) by delegating each step to the planner, implementer and reviewer subagents. Use when asked to "run the factory on issue N", "factory this issue", or when a factory workflow starts a run.
---

# Run one issue through the factory

```
issue ─▶ plan ─▶ [human approves] ─▶ build ─▶ gates ─▶ review ─▶ draft PR ─▶ [human merges] ─▶ retro
```

One issue per run. Each step runs in a **fresh context** (a subagent), so the
builder isn't anchored on the planner's reasoning and the reviewer isn't
anchored on the builder's.

## 0. Preconditions: stop if any fails

- The repo has adopted the factory: `.factory/` exists and `CLAUDE.md`
  describes how to build and test.
- The issue is open and carries `factory:go` (applied by a maintainer).
- Fewer than 3 open PRs with the `ai-generated` label in this repo
  (`gh pr list --label ai-generated --state open --json number`).
- No open factory PR already references this issue.

## 1. Plan

- If the issue has no comment starting with `<!-- factory:plan -->`, launch
  the **planner** subagent with the issue number. Post its plan as an issue
  comment (`gh issue comment <n> --body-file plan.md`), add the label
  `factory:plan-ready`, and **stop**. A human reviews the plan.
- A human approves by adding `factory:plan-approved` (or by editing the plan
  and then adding it). Low-risk classes may be self-approved only when
  `docs/autonomy.md` in the factory says that class has earned it.

## 2. Build

- With an approved plan, launch the **implementer** subagent with the issue
  number and the plan comment's URL. It follows `implement-issue`: branch,
  tests first, code, gates, commit, push, draft PR.
- If the implementer stops because the plan is wrong or a human-gated path is
  involved, comment on the issue with its explanation, label
  `factory:blocked`, and stop.

## 3. Review

- Launch the **reviewer** subagent with the PR number and plan URL.
- Blocking findings go back to a new implementer subagent (fresh context, given
  the findings verbatim) for **at most 2 rounds**. Still blocked after that:
  leave the PR in draft, comment with the remaining findings, label
  `factory:needs-human`, stop.
- No blocking findings: post the review summary as a PR comment and mark the
  PR ready (`gh pr ready <n>`) only if CI is green. A human still merges.

## 4. Retro

Always, even when the run failed: follow `factory-core:retro` to append one
learning entry. Failed runs teach the most.

## Budget

Respect the caps the workflow sets (`--max-turns`, `--max-budget-usd`). If
you are close to them, stop at the next clean boundary (a plan posted, a
draft PR pushed) and say where you stopped.

---
name: pick-work
description: Triages a product repo's backlog (open issues, roadmap, dependency PRs, failing CI) into ranked, factory-ready issue proposals with risk classes, and recommends what the factory should do next. Use when asked "what should the factory work on", to groom the backlog, or on the factory's scheduled triage run.
---

# Pick the next work

The factory never starts work on its own. This skill **proposes**; a human
applies `factory:go`.

## Sources, in priority order

1. **Broken things**: failing CI on the default branch, open bugs.
2. **Dependency PRs** (Dependabot/Renovate): if CI is green and it's a
   patch/minor bump, recommend merge; if it fails, propose a fix issue.
   Major bumps (e.g. `jiff 0.2 → 1.0`) become `feature` issues with a
   migration plan.
3. **The roadmap** (`doc/plan/README.md` or similar): the next unchecked
   items of the current phase, in order.
4. **Old issues**: still relevant? Propose close (with reason) or rewrite as
   a factory-ready issue.
5. **Factory findings**: retro entries and dogfooding reports that point at
   product bugs or UX friction.

## Factory-ready means

- One user-visible outcome, ≤ ~400 lines.
- Acceptance criteria checkable by tests or transcripts.
- A risk class (see `plan-issue`). `human-only` items are listed for humans,
  never queued for the factory.
- Doesn't depend on an open decision the roadmap lists as unresolved.

## Output

A markdown report:

```
## Factory triage: <repo> <date>
### Do now (recommend factory:go)
1. #<n> or NEW: <title>: <class>, ~<size>. Why now: <one line>.
### Humans
- <dependency merges, decisions, human-only work>
### Close or rewrite
- #<n>: <reason>
### New issue drafts
<title, body with Goal / Acceptance criteria / Out of scope>
```

With permission to write issues (scheduled triage), create the drafts with
`gh issue create --label factory:proposed` and post the report as a comment
on the pinned triage issue. Never apply `factory:go` yourself.

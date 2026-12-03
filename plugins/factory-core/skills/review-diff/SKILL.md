---
name: review-diff
description: Reviews a factory PR diff against its approved plan for correctness bugs, oracle tampering and scope creep, reporting only real, evidenced findings. Use when the reviewer subagent runs, when asked to review a factory PR, or before a factory PR leaves draft.
---

# Review a factory diff

You have the plan (issue comment `<!-- factory:plan`), the PR diff, and
read access to the repo. You cannot edit anything.

## Gather

- `gh pr view <n> --json title,body,files,headRefName,url` and
  `gh pr diff <n>` (if Bash is unavailable, the caller passes them in).
- The plan's acceptance criteria and file list.
- The code around each hunk; follow calls into the core.

## Check, in this order

1. **Oracle integrity** (blocking, always):
   - assertions removed or loosened (`assert_eq!` → `assert!`, exact → `contains`)
   - new `#[ignore]`, `#[should_panic]`, `.skip`, fewer proptest cases
   - edits to snapshots, vectors, golden files, `.github/`, `.claude/`,
     `build.rs`, `.cargo/`, `deny.toml`
   - tests that can't fail (assert on constants, no assertion at all)
   - `cfg(test)` or env-var shortcuts in `src/` that make tests pass
2. **Acceptance criteria**: for each one, find the test that proves it and
   check the test would fail without the change. Missing: blocking.
3. **Correctness**: wrong results, panics on valid input (`unwrap` on user
   data), error paths that exit 0, stdout polluted with logs, broken
   round-trips (sign → verify, export → import), canonicalization or hashing
   changes that alter IDs or signatures.
4. **Scope**: files outside the plan, new dependencies, public API or JSON
   shape changes not in the plan.

## Report

```
## Factory review: <PR title>
**Verdict:** No blocking findings | <n> blocking finding(s)

### Blocking
1. <file:line>: <what is wrong>. Evidence: <input → actual vs expected, or the removed assertion>. Fix: <one line>.

### Non-blocking (max 3)
- <only if clearly worth a human's time>
```

No style or naming comments. If nothing is wrong, say so in one line; an
empty review is a good review.

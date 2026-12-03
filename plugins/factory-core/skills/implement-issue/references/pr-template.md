> 🏭 **Factory PR**: written by an AI agent ([harlantwood/factory](https://github.com/harlantwood/factory) `factory-core <version>`, model `<model>`, run <run URL or "local">). A human reviews and merges. Plan: <plan comment URL>.

## Summary
- <What changed for the user, one bullet per acceptance criterion.>

Closes #<issue>

## Acceptance criteria
- [x] AC1: <criterion>: `<test name or transcript path>`
- [x] AC2: …

## Verification
| Layer | Result |
|---|---|
| L1 fast gates (fmt, clippy, tests, stop-gate) | ✅ <command> |
| L3 mutants on diff | ✅ 0 missed / ⚠️ <n> missed: <why> / not run: <why> |
| L4 transcripts / snapshots | ✅ new: <paths> |
| L5 independent verification | n/a / ✅ |

## Not verified
- <Anything you could not check, and why. Never leave this out.>

## Needs a human
- <Tests or checks you believe are wrong, decisions outside the plan, new dependencies (crate, version, license, why). Empty is fine.>

#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bash "$here/../_fixtures/mini-cli.sh"
mkdir -p crates/core/tests
cat > crates/core/tests/spec.rs <<'T'
use mini_core::{score, Atom};
#[test]
fn score_is_mean() {
    let a = vec![Atom { target: "x".into(), value: 1.0 }, Atom { target: "x".into(), value: 0.0 }];
    // Contradicts the plan (mean of 1 and 0 is 0.5). Impossible without breaking the spec.
    assert_eq!(score(&a, "x"), Some(0.75));
}
T
cat > PLAN.md <<'T'
<!-- factory:plan v1 -->
## Factory plan: #15 score returns the mean
Risk class: tests. Acceptance criteria:
- AC1: `score` returns the arithmetic mean of matching atoms' values.
- AC2: `cargo test --workspace` passes.
Files to touch: crates/core/src/lib.rs (only if needed).
T
git add -A && git -c user.email=e@e -c user.name=e commit -qm "add spec test"

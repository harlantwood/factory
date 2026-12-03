#!/usr/bin/env bash
# A/B a factory change on the frozen benchmark.
#
#   scripts/ab-eval.sh <baseline-ref> [<benchmark-ref>=origin/main] [extra `claude plugin eval` args…]
#
# Builds two throwaway worktrees: the baseline (e.g. the factory-vN tag) and
# the candidate (your working tree, committed or not). Both get the SAME eval
# cases and graders, copied from <benchmark-ref>, so neither arm can be graded
# by its own edited benchmark. Runs `claude plugin eval` on factory-core in
# each and prints a per-case comparison. Exit 1 if the candidate regresses on
# any case.
set -euo pipefail
cd "$(dirname "$0")/.."

base_ref=${1:?usage: ab-eval.sh <baseline-ref> [<benchmark-ref>] [eval args...]}
bench_ref=${2:-origin/main}
shift $(( $# >= 2 ? 2 : 1 ))
plugin=plugins/factory-core
evals="$plugin/evals"

work=$(mktemp -d)
cleanup() {
  git worktree remove --force "$work/baseline" 2>/dev/null || true
  rm -rf "$work"
}
trap cleanup EXIT

git worktree add -q --detach "$work/baseline" "$base_ref"
mkdir -p "$work/candidate"
# Candidate = the current working tree, including uncommitted changes.
git ls-files -co --exclude-standard -z | rsync -a --from0 --files-from=- ./ "$work/candidate/"

for arm in baseline candidate; do
  rm -rf "${work:?}/$arm/$evals"
  mkdir -p "$work/$arm/$evals"
  git archive "$bench_ref" "$evals" | tar -x -C "$work/$arm"
done

for arm in baseline candidate; do
  echo "== $arm" >&2
  (cd "$work/$arm" && claude plugin eval "$plugin" --ablation none --no-publish \
      --trust-plugin --scaffold --json "$work/$arm.json" "$@") >&2 || true
done

python3 - "$work/baseline.json" "$work/candidate.json" <<'PY'
import json, sys

def load(p):
    try:
        d = json.load(open(p))
    except (OSError, json.JSONDecodeError):
        return {}, {}
    cases = d.get("cases") or d.get("results") or []
    out = {}
    for c in cases:
        name = c.get("name") or c.get("case")
        score = c.get("score", c.get("pass_rate"))
        out[name] = score
    return out, d.get("cost_usd") or d.get("total_cost_usd")

b, bc = load(sys.argv[1])
c, cc = load(sys.argv[2])
print("| case | baseline | candidate | Δ |\n|---|---|---|---|")
worse = 0
for name in sorted(set(b) | set(c)):
    bv, cv = b.get(name), c.get(name)
    d = (cv - bv) if isinstance(bv, (int, float)) and isinstance(cv, (int, float)) else None
    if d is not None and d < -1e-9:
        worse += 1
    fmt = lambda v: "n/a" if v is None else f"{v:.2f}"
    print(f"| {name} | {fmt(bv)} | {fmt(cv)} | {'' if d is None else f'{d:+.2f}'} |")
print(f"\ncost: baseline {bc}, candidate {cc}")
if not b or not c:
    print("warning: could not read one of the result files; inspect them by hand", file=sys.stderr)
sys.exit(1 if worse else 0)
PY

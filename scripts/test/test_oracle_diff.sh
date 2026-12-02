#!/usr/bin/env bash
# Tests for oracle-diff.py against throwaway git repos.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tool="$here/../oracle-diff.py"
pass=0 failn=0

new_repo() {
  repo=$(mktemp -d)
  git -C "$repo" init -q -b main
  mkdir -p "$repo/tests" "$repo/src" "$repo/.github/workflows"
  printf '#[test]\nfn t() {\n    assert_eq!(f(), 1);\n    assert!(g());\n}\n' > "$repo/tests/cli.rs"
  printf 'pub fn f() -> i32 { 1 }\n' > "$repo/src/lib.rs"
  echo "name: CI" > "$repo/.github/workflows/ci.yml"
  git -C "$repo" add -A
  git -C "$repo" -c user.email=t@t -c user.name=t commit -qm base
  git -C "$repo" switch -qc pr
}
commit() { git -C "$repo" add -A; git -C "$repo" -c user.email=t@t -c user.name=t commit -qm change; }
# expect <rc> <description> [flags]
expect() {
  local want=$1 what=$2; shift 2
  local rc=0
  (cd "$repo" && python3 "$tool" main HEAD "$@" >/dev/null 2>&1) || rc=$?
  if [ "$rc" -eq "$want" ]; then pass=$((pass + 1)); else failn=$((failn + 1)); echo "FAIL: $what (want $want, got $rc)" >&2; fi
  rm -rf "$repo"
}

new_repo; printf 'pub fn f() -> i32 { 2 }\n' > "$repo/src/lib.rs"; commit
expect 0 "plain code change passes"

new_repo; printf '#[test]\nfn more() { assert!(true); }\n' > "$repo/tests/new.rs"; commit
expect 0 "new test file passes"

new_repo; printf '#[test]\nfn t() {\n    assert_eq!(f(), 1);\n}\n' > "$repo/tests/cli.rs"; commit
expect 1 "removed assertion fails"

new_repo; printf '#[test]\n#[ignore]\nfn t() {\n    assert_eq!(f(), 1);\n    assert!(g());\n}\n' > "$repo/tests/cli.rs"; commit
expect 1 "added #[ignore] fails"

new_repo; git -C "$repo" rm -q tests/cli.rs; commit
expect 1 "deleted test file fails"

new_repo; echo "  on: push" >> "$repo/.github/workflows/ci.yml"; commit
expect 1 "frozen path change fails"

new_repo; echo "  on: push" >> "$repo/.github/workflows/ci.yml"; commit
expect 0 "frozen path change passes with --allow-frozen" --allow-frozen

new_repo; printf 'pub fn f() -> i32 { if cfg!(test) {1} else {2} }\n#[cfg(test)]\nmod x {}\n' > "$repo/src/lib.rs"; commit
expect 1 "cfg(test) shortcut in src fails"

echo "oracle-diff tests: $pass passed, $failn failed"
[ "$failn" -eq 0 ]

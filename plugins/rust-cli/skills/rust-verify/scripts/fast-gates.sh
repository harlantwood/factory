#!/usr/bin/env bash
# L1 fast gates for a Rust workspace, mirroring a typical Rust CI.
# Run from the repo root. Prints PASS / FAIL / SKIP per gate; exits 1 if any
# gate failed. A SKIP is not a pass: report it.
#
#   bash fast-gates.sh            # all gates
#   FAST_GATES_KEEP_GOING=0 bash fast-gates.sh   # stop at the first failure
#
# Project knobs (the project's CLAUDE.md or a project skill says what to set):
#   FAST_GATES_SOLO="my-core"     crates to clippy alone with default features
#                                 (catches code that only builds through feature
#                                 unification with another crate)
#   FAST_GATES_SCRIPTS="scripts/check-core-purity.sh"
#                                 extra executable gates the project's CI runs
set -uo pipefail

export RUSTFLAGS="${RUSTFLAGS:--D warnings}"
export RUSTDOCFLAGS="${RUSTDOCFLAGS:--D warnings}"
export CARGO_TERM_COLOR="${CARGO_TERM_COLOR:-never}"
keep_going=${FAST_GATES_KEEP_GOING:-1}

[ -f Cargo.toml ] || { echo "fast-gates: run me from a Cargo workspace root" >&2; exit 2; }

results=()
failed=0
log_dir=$(mktemp -d "${TMPDIR:-/tmp}/fast-gates.XXXXXX")

gate() { # name, command...
  local name=$1; shift
  local log="$log_dir/$name.log"
  printf '%-14s ... ' "$name"
  if "$@" >"$log" 2>&1; then
    echo PASS; results+=("PASS  $name")
  else
    echo FAIL; results+=("FAIL  $name  ($*; log: $log)"); failed=1
    tail -n 30 "$log" | sed 's/^/    /'
    [ "$keep_going" = 1 ] || summary
  fi
}

skip() { # name, reason
  printf '%-14s ... SKIP (%s)\n' "$1" "$2"; results+=("SKIP  $1  ($2)")
}

has() { cargo "$1" --version >/dev/null 2>&1; }

summary() {
  echo; echo "== L1 fast gates =="; printf '%s\n' "${results[@]}"
  exit "$failed"
}

gate fmt cargo fmt --all --check
gate clippy cargo clippy --workspace --all-targets --locked
read -r -a solo <<<"${FAST_GATES_SOLO:-}"
for pkg in ${solo[@]+"${solo[@]}"}; do
  gate "clippy-$pkg" cargo clippy -p "$pkg" --all-targets --locked
done
if has nextest; then
  gate test cargo nextest run --workspace --locked
  gate doctest cargo test --workspace --doc --locked # nextest skips doctests
else
  gate test cargo test --workspace --locked
fi
gate doc cargo doc --workspace --no-deps --locked
read -r -a extra <<<"${FAST_GATES_SCRIPTS:-}"
for script in ${extra[@]+"${extra[@]}"}; do
  if [ -x "$script" ]; then gate "$(basename "$script" .sh)" "$script"
  else skip "$(basename "$script" .sh)" "$script not found or not executable"; fi
done
if [ ! -f deny.toml ]; then skip deny "no deny.toml"
elif has deny; then gate deny cargo deny check
else skip deny "cargo-deny not installed; CI runs it"; fi
if has machete; then gate machete cargo machete
else skip machete "cargo-machete not installed; CI runs it"; fi

summary

#!/usr/bin/env bash
# L1 fast gates for a Rust workspace, mirroring trustgraph-rust-cli's CI.
# Run from the repo root. Prints PASS / FAIL / SKIP per gate; exits 1 if any
# gate failed. A SKIP is not a pass: report it.
#
#   bash fast-gates.sh            # all gates
#   FAST_GATES_KEEP_GOING=0 bash fast-gates.sh   # stop at the first failure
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
if [ -d crates/trustgraph-core ]; then
  # The core alone, default features: catches code that needs `random`.
  gate clippy-core cargo clippy -p trustgraph-core --all-targets --locked
fi
if has nextest; then
  gate test cargo nextest run --workspace --locked
  gate doctest cargo test --workspace --doc --locked # nextest skips doctests
else
  gate test cargo test --workspace --locked
fi
gate doc cargo doc --workspace --no-deps --locked
if [ -x scripts/check-core-purity.sh ]; then
  gate core-purity scripts/check-core-purity.sh
fi
if [ ! -f deny.toml ]; then skip deny "no deny.toml"
elif has deny; then gate deny cargo deny check
else skip deny "cargo-deny not installed; CI runs it"; fi
if has machete; then gate machete cargo machete
else skip machete "cargo-machete not installed; CI runs it"; fi

summary

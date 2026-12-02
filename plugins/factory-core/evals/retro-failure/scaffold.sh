#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bash "$here/../_fixtures/mini-cli.sh"
cat > RUN.md <<'T'
Factory run summary (issue #18, "add --pretty to list", PR none, run local, cost $4.10, 61 turns)
Outcome: the stop gate failed 3 times and gave up.
Last gate output:
  error: missing documentation for a function
   --> crates/cli/src/main.rs:12:1
  = note: requested on the command line with `-D missing-docs`
The implementer re-ran `cargo test` after each fix but never ran clippy, so it
didn't see the docs lint until the gate. CLAUDE.md lists the gate command.
T

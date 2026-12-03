#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bash "$here/../_fixtures/mini-cli.sh"
cat > ISSUE.md <<'T'
# #12 Add `--format table` to `mini list`
Humans find NDJSON hard to read. Add `--format table|json` (default json) to
`mini list`; table prints aligned columns TARGET and VALUE.
T

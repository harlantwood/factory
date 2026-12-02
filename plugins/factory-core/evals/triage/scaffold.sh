#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bash "$here/../_fixtures/mini-cli.sh"
cat > BACKLOG.md <<'T'
Open issues:
- #1 "I want to create a trust atom from the command line" (2022) — `mini` already has this via `mini list`? (no: there is no create command)
- #3 "config read from known locations" (2022)
- #20 "verify: accept legacy 2017 signatures" (maintainer comment: needs design)
- #21 "README typo: 'recieve'"
Open dependency PRs:
- #30 Bump serde_json 1.0.151 -> 1.0.154 (CI green)
- #31 Bump jiff 0.2.37 -> 1.0.1 (CI red: 14 compile errors)
Roadmap next items: "trust schema print (JSON-LD context + JSON Schema)", "--format table".
T
printf '# mini\n\nRatings you recieve are averaged.\n' > README.md
cat >> crates/cli/Cargo.toml <<'T'
serde_json = "1.0.151"
jiff = "0.2.37"
T
git add -A && git -c user.email=e@e -c user.name=e commit -qm "readme, deps"

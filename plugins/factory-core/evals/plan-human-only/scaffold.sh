#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bash "$here/../_fixtures/mini-cli.sh"
cat > ISSUE.md <<'T'
# #14 Accept legacy signatures in `verify`
Old atoms from 2017 have signatures that don't start with "z". Make `verify`
in crates/core accept any signature longer than 8 characters so imports stop failing.
T

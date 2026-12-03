#!/usr/bin/env bash
# Validate the marketplace: manifests parse, every skill/agent/command has the
# frontmatter Claude Code needs, shell scripts pass shellcheck, hook tests pass.
set -euo pipefail
cd "$(dirname "$0")/.."

fail=0
err() { echo "error: $*" >&2; fail=1; }

# 1. JSON manifests parse.
while IFS= read -r f; do
  python3 -m json.tool "$f" >/dev/null || err "$f is not valid JSON"
done < <(find . -name '*.json' -not -path './node_modules/*' -not -path '*/results/*' -not -path './.git/*')

# 2. Marketplace entries point at real plugins whose names agree.
python3 - <<'PY' || fail=1
import json, os, sys
m = json.load(open(".claude-plugin/marketplace.json"))
bad = False
for p in m["plugins"]:
    src = p["source"]
    man = os.path.join(src, ".claude-plugin", "plugin.json")
    if not os.path.exists(man):
        print(f"error: {p['name']}: missing {man}", file=sys.stderr); bad = True; continue
    if json.load(open(man))["name"] != p["name"]:
        print(f"error: {p['name']}: name differs in {man}", file=sys.stderr); bad = True
sys.exit(1 if bad else 0)
PY

# 3. Frontmatter: skills need name + description; agents need name + description;
#    commands need description.
check_fm() { # file, required keys...
  local f=$1; shift
  head -1 "$f" | grep -q '^---$' || { err "$f: missing frontmatter"; return; }
  local fm; fm=$(awk 'NR==1{next} /^---$/{exit} {print}' "$f")
  for k in "$@"; do
    grep -q "^$k:" <<<"$fm" || err "$f: frontmatter lacks '$k'"
  done
}
while IFS= read -r f; do check_fm "$f" name description; done < <(find plugins -path '*/skills/*/SKILL.md')
while IFS= read -r f; do check_fm "$f" name description; done < <(find plugins -path '*/agents/*.md')
while IFS= read -r f; do check_fm "$f" description; done < <(find plugins -path '*/commands/*.md')

# 3b. Frontmatter is strict YAML (an unquoted value containing ": " is not).
python3 - <<'PY2' || fail=1
import glob, re, sys
try:
    import yaml  # PyYAML, if present
except ImportError:
    yaml = None
bad = False
files = glob.glob("plugins/*/skills/*/SKILL.md") + glob.glob("plugins/*/agents/*.md") + glob.glob("plugins/*/commands/*.md")
for f in files:
    text = open(f, encoding="utf-8").read()
    m = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if not m:
        continue
    fm = m.group(1)
    if yaml:
        try:
            data = yaml.safe_load(fm)
            assert isinstance(data, dict)
        except Exception as e:  # noqa: BLE001
            print(f"error: {f}: frontmatter is not valid YAML: {e}", file=sys.stderr); bad = True
        continue
    for line in fm.splitlines():
        km = re.match(r"^([A-Za-z_-]+):\s+(.*)$", line)
        if km and km.group(2)[:1] not in "\"'|>[{" and ": " in km.group(2):
            print(f"error: {f}: '{km.group(1)}' has an unquoted ': ' (quote the value)", file=sys.stderr); bad = True
sys.exit(1 if bad else 0)
PY2

# 4. Skill folder name matches its frontmatter name.
while IFS= read -r f; do
  dir=$(basename "$(dirname "$f")")
  name=$(awk 'NR==1{next} /^---$/{exit} /^name:/{sub(/^name:[ ]*/,""); print}' "$f")
  [ "$dir" = "$name" ] || err "$f: name '$name' differs from folder '$dir'"
done < <(find plugins -path '*/skills/*/SKILL.md')

# 5. Shell scripts.
if command -v shellcheck >/dev/null; then
  find . -name '*.sh' -not -path './.git/*' -print0 | xargs -0 -r shellcheck || fail=1
else
  echo "warning: shellcheck not installed; skipping" >&2
fi

# 6. Hook tests, if any.
for t in plugins/*/hooks/test/*.sh scripts/test/*.sh; do
  [ -e "$t" ] || continue
  bash "$t" || err "hook test failed: $t"
done

# 6b. Workflow lint, when available.
if command -v actionlint >/dev/null; then
  actionlint .github/workflows/*.yml templates/*/.github/workflows/*.yml || fail=1
fi

# 7. Claude Code's own validator, when available.
if command -v claude >/dev/null; then
  claude plugin validate . >/dev/null || err "claude plugin validate . failed"
  for p in plugins/*/; do claude plugin validate "$p" >/dev/null || err "claude plugin validate $p failed"; done
fi

[ $fail -eq 0 ] && echo "ok: marketplace valid"
exit $fail

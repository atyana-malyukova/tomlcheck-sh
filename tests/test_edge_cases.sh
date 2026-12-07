#!/usr/bin/env bash
# Extra regression cases for array-of-tables and repeated keys.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT/bin/tomlcheck"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

cat >"$WORK/arrays.toml" <<'EOF'
[[job]]
name = "first"

[[job]]
name = "second"
EOF

cat >"$WORK/repeat.toml" <<'EOF'
[job]
name = "first"
name = "second"
EOF

"$CHECK" "$WORK/arrays.toml" >/dev/null 2>&1
if [ $? -ne 0 ]; then
  printf 'FAIL: array-of-tables should not collide\n' >&2
  exit 1
fi

"$CHECK" "$WORK/repeat.toml" >/dev/null 2>&1
if [ $? -ne 1 ]; then
  printf 'FAIL: repeated key in one table should fail\n' >&2
  exit 1
fi

printf 'ok: edge cases\n'

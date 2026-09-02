#!/usr/bin/env bash
# Regression tests for bin/tomlcheck.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT/bin/tomlcheck"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0

expect_status() {
  local want="$1"
  local name="$2"
  shift 2
  "$@" >"$WORK/out.txt" 2>"$WORK/err.txt"
  local got=$?
  if [ "$got" -eq "$want" ]; then
    pass=$((pass + 1))
    printf 'ok   %s\n' "$name"
  else
    fail=$((fail + 1))
    printf 'FAIL %s (expected %s, got %s)\n' "$name" "$want" "$got"
    sed 's/^/     /' "$WORK/err.txt"
  fi
}

cat >"$WORK/clean.toml" <<'EOF'
title = "sample"

[server]
host = "127.0.0.1"
port = 8080
tags = ["alpha", "beta"]

[[job]]
name = "first"

[[job]]
name = "second"
EOF

cat >"$WORK/duplicate.toml" <<'EOF'
[server]
port = 8080
port = 9090
EOF

cat >"$WORK/broken.toml" <<'EOF'
[server
host = "127.0.0.1"
port 8080
name = "unterminated
EOF

cat >"$WORK/comment.toml" <<'EOF'
note = "value # not a comment"
port = 1 # trailing comment
EOF

expect_status 0 "clean file passes" "$CHECK" "$WORK/clean.toml"
expect_status 1 "duplicate keys fail" "$CHECK" "$WORK/duplicate.toml"
expect_status 1 "syntax problems fail" "$CHECK" "$WORK/broken.toml"
expect_status 0 "hash inside strings is data" "$CHECK" "$WORK/comment.toml"
expect_status 0 "quiet mode keeps status" "$CHECK" -q "$WORK/clean.toml"
expect_status 2 "usage error without files" "$CHECK"
expect_status 2 "unknown option rejected" "$CHECK" --nope "$WORK/clean.toml"

"$CHECK" "$WORK/duplicate.toml" >"$WORK/out.txt" 2>"$WORK/err.txt" || true
if grep -q "duplicate key 'server.port'" "$WORK/err.txt"; then
  pass=$((pass + 1))
  printf 'ok   duplicate message names the table\n'
else
  fail=$((fail + 1))
  printf 'FAIL duplicate message missing table scope\n'
fi

printf '%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]

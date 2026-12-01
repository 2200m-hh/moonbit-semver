#!/usr/bin/env bash
# Downstream CI gate example.
#
# Run from anywhere: it resolves its own directory and the toolchain path.
# The JS target has no filesystem API, so file contents are passed as
# arguments; the MoonBit side does all validation and exits non-zero on a
# failed gate. This is the shape a real repository would wire into CI.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOON="${MOON:-$HOME/.moon/bin/moon}"

if [ ! -x "$MOON" ]; then
  echo "MoonBit toolchain not found at $MOON" >&2
  exit 2
fi

cd "$HERE"

echo "== 1. type check =="
"$MOON" check

echo "== 2. unit tests =="
"$MOON" test --target js

echo "== 3. solve manifest -> lockfile =="
SOLVED="$("$MOON" run src --target js -- solve "$(cat manifest.json)")"
echo "$SOLVED"

echo "== 4. check committed lockfile =="
"$MOON" run src --target js -- check "$(cat manifest.json)" "$(cat lockfile.txt)"

echo "== 5. enforce release policy =="
"$MOON" run src --target js -- policy '1.0.0,1.1.0,1.1.1'

echo "== 6. combined gate =="
"$MOON" run src --target js -- all \
  "$(cat manifest.json)" \
  "$(cat lockfile.txt)" \
  '1.0.0,1.1.0,1.1.1'

echo "GATE SCRIPT: PASS"

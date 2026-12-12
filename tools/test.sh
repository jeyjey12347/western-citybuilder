#!/usr/bin/env bash
# alle tests ohne fenster. aufruf: tools/test.sh   (godot-pfad per GODOT=... änderbar)
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$(./start.sh --nur-pfad)}"
"$GODOT" --headless --path . --import >/dev/null 2>&1
out="$(timeout 300 "$GODOT" --headless --path . -s res://tests/run_tests.gd 2>&1)"
code=$?
echo "$out"
if echo "$out" | grep -qE 'SCRIPT ERROR|Parse Error'; then
	echo "skriptfehler in der ausgabe"
	exit 1
fi
exit $code

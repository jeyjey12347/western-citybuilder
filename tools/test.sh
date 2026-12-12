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
# mauszeiger und echte klicks gehen nur mit einer anzeige; xvfb zeigt nichts auf dem bildschirm
if command -v xvfb-run >/dev/null 2>&1; then
	clicks="$(timeout 600 xvfb-run -a -s '-screen 0 1920x1080x24' "$GODOT" --path . --audio-driver Dummy -s res://tools/klicktest.gd 2>&1)"
	click_code=$?
	echo "$clicks" | grep -E 'klicktest|SCRIPT ERROR'
	if [ $click_code -ne 0 ] || echo "$clicks" | grep -qE 'SCRIPT ERROR|Parse Error'; then
		exit 1
	fi
else
	echo "klicktest übersprungen (xvfb-run fehlt)"
fi
exit $code

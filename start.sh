#!/usr/bin/env bash
# startet das spiel ohne editor. nimmt godot 4.8; fehlt es, wird nach rückfrage
# die offizielle datei von github geladen und mit der prüfsumme verglichen.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

NAME=Godot_v4.8-stable_linux.x86_64
URL=https://github.com/godotengine/godot/releases/download/4.8-stable/$NAME.zip
SHA512=3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b

if [ -n "${GODOT:-}" ]; then
	bin=$GODOT
elif [ -x ".godot-bin/$NAME" ]; then
	bin="$PWD/.godot-bin/$NAME"
elif command -v godot >/dev/null && godot --version 2>/dev/null | grep -q '^4\.8\.'; then
	bin=godot
else
	read -r -p "godot 4.8 fehlt. jetzt nach .godot-bin/ herunterladen? [j/n] " answer
	case "$answer" in j|J|y|Y|ja|Ja|JA) ;; *) echo "abgebrochen."; exit 1 ;; esac
	mkdir -p .godot-bin
	curl -fL -o .godot-bin/godot.zip "$URL"
	echo "$SHA512  .godot-bin/godot.zip" | sha512sum -c -
	unzip -o -q .godot-bin/godot.zip -d .godot-bin
	rm .godot-bin/godot.zip
	bin="$PWD/.godot-bin/$NAME"
fi

[ "${1:-}" = "--nur-pfad" ] && { echo "$bin"; exit 0; }
"$bin" --headless --path . --import >/dev/null 2>&1 || true
exec "$bin" --path . "$@"

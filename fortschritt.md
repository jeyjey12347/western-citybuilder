# fortschritt

## stand (12.12.2026)
- design und roadmap freigegeben.
- phase 1 ist gebaut und **abgenommen**. rückmeldung: gelände und einstellungen passen; bis 1400 fps ohne grenze (leere testkarte); gewünscht und umgesetzt: sprinten mit zweimal `umschalt` statt `q`, sichtbarer mond.
- **phase 2 läuft.**
- 80 automatische tests laufen ohne fenster (`tools/test.sh`). bildschirmfotos wurden mit software-grafik kontrolliert (`tools/screenshot.gd`).

## noch nicht geprüft (braucht den zielrechner)
spielgefühl, maus, fps auf der rx 6750 xt, fsr, vollbild und auflösungswechsel unter wayland, deutsche tastatur.

## bekannte lücken
- alle formen sind platzhalter. kein ton, deshalb noch kein lautstärkeregler.
- einstellungen "sichtweite" und "schwierigkeit" kommen, wenn es etwas zu steuern gibt.
- kein speichern des spielstands (phase 2), nur einstellungen.
- wasser ist nur optik, noch kein schwimmen oder nass werden.
- mitwandernder nullpunkt: erst vorbereitet (alles hängt unter `World`), umsetzung in 6.1.

## nächste schritte
1. phase 2 nach `docs/superpowers/plans/` umsetzen.

## für eine neue sitzung
- lies: diese datei, `design.md`, `roadmap.md`, `docs/superpowers/plans/`.
- auftraggeber: hat godot noch nie benutzt, testet etwa 8 h/woche, will kleinschreibung.
- zielrechner: cachyos, ryzen 7 5800xt, rx 6750 xt, 32 gb ram. auflösungen 720p bis 4k. ziel 120 fps, grenze wählbar (60, 75, 100, 120, unbegrenzt).
- regeln: kleine schritte; nach jeder phase startbar und spielbar; stopp und auf rückmeldung warten; nichts "fertig" nennen, was platzhalter ist; nicht selbst testbares mit testanleitung benennen; assets nur cc0, quelle und lizenz in `assets.md`.
- godot **4.8-stable** festgelegt. tests: `tools/test.sh` (nimmt `GODOT=...` oder die datei aus `start.sh`).
- aufbau: regeln in `sim/` und `core/`, darstellung in `world/`, `player/`, `ui/`; skripte per `preload`, keine autoloads.

## entscheidungen
- reale region gallatin-tal (montana), erfundenes seitental "larkspur-tal" (arbeitsname), start frühjahr 1865.
- stadt/wirtschaft und leben in der stadt gleich wichtig; kampf schlank.
- alles selbst machbar, delegieren wächst mit der stadt.
- stadt kann scheitern, figur stirbt nicht endgültig. tag 24 min, einstellbar. jahreszeit 15 spieltage, hauptspiel 1865 bis ende 1905, bahn 1883.
- jahre überspringen ist wahlweise; ereignisse 1883–1905 stehen in design.md 15; schnellreise zu bekannten orten.
- karte 15 × 15 km; braucht mitwandernden nullpunkt und erzeugtes gelände.
- tempo und ausdauer nach vorgabe (design.md 5.7).
- gebäude werden teil für teil nach bauplan gebaut.

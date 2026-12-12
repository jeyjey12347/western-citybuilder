# fortschritt

## stand (12.12.2026)
- design und roadmap freigegeben.
- phase 1 ist gebaut und **abgenommen**. rückmeldung: gelände und einstellungen passen; bis 1400 fps ohne grenze (leere testkarte); gewünscht und umgesetzt: sprinten mit zweimal `umschalt` statt `q`, sichtbarer mond.
- **phase 2 ist gebaut (2.1–2.8) und wartet auf rückmeldung.** testanleitung in der README.
- 159 automatische tests laufen ohne fenster (`tools/test.sh`). dazu `tools/klicktest.gd`: spielt mit echten tasten und mausklicks in einer unsichtbaren anzeige (xvfb). bildschirmfotos mit software-grafik (`tools/screenshot.gd`, `tools/screenshot_bau.gd`).
- erste spielprobe phase 2: in inventar, baumenü und wagenfenster verschwand beim klicken der mauszeiger. behoben; die alten tests hatten knöpfe direkt ausgelöst. merke: bedienung immer auch mit echten eingaben testen.

## noch nicht geprüft (braucht den zielrechner)
spielgefühl, maus (auch zeiger in der ansicht von oben und in menüs), fps auf der rx 6750 xt, fsr, vollbild und auflösungswechsel unter wayland, deutsche tastatur.

## bekannte lücken
- alle formen sind platzhalter. kein ton, deshalb noch kein lautstärkeregler.
- einstellungen "sichtweite" und "schwierigkeit" fehlen noch ("entspannt" ist in den regeln vorbereitet).
- bauplatz: höchstens 0,6 m höhenunterschied statt 12°, solange es keine fundamente gibt.
- schlafen geht bis 6 uhr (mindestens 6 stunden); die weckzeit ist noch nicht wählbar. kein "warten".
- lagerfeuer wärmt nur, kochen fehlt. brunnen und bach wirken gleich.
- ochsen ziehen nur den wagen, keine einzelnen stämme.
- ansicht von oben: ansehen und platzieren; abreissen, aufträge und übersichten kommen später.
- wasser ist nur optik, noch kein schwimmen oder nass werden.
- mitwandernder nullpunkt: erst vorbereitet (alles hängt unter `World`), umsetzung in 6.1.

## nächste schritte
1. rückmeldung zu phase 2 einarbeiten.
2. erst nach dem ok: phase 3 (erste bewohner) planen.

## für eine neue sitzung
- lies: diese datei, `design.md`, `roadmap.md`, `docs/superpowers/plans/`.
- auftraggeber: hat godot noch nie benutzt, testet etwa 8 h/woche, schreibt selbst klein und will antworten klein geschrieben; **texte im spiel aber in korrekter deutscher groß- und kleinschreibung mit ß** (geprüft von `tests/test_german_texts.gd`).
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

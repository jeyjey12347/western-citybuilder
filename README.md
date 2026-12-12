# western-citybuilder

ein einzelspieler-citybuilder in ego-perspektive: um 1865 mit dem planwagen in ein leeres tal, daraus wird über viele stunden eine stadt.

- [design.md](design.md): alle spielsysteme
- [roadmap.md](roadmap.md): die schritte je phase
- [fortschritt.md](fortschritt.md): stand und wie es weitergeht

**stand:** phase 2. du kannst bäume fällen, steine brechen, sägen, tragen, fünf gebäude teil für teil bauen, mit dem planwagen fahren, speichern und von oben planen. hunger, durst, müdigkeit und kälte wirken. alle formen sind platzhalter. ton und bewohner gibt es noch nicht.

## starten auf cachyos

einmalig:

```bash
sudo pacman -S --needed git github-cli curl unzip
gh auth login
git clone https://github.com/jeyjey12347/western-citybuilder.git
```

spielen:

```bash
cd western-citybuilder
./start.sh
```

beim ersten mal fragt das skript, ob es godot 4.8 herunterladen darf (mit `j` bestätigen). neue stände holst du mit `git pull`.

## tasten

| taste | wirkung |
|---|---|
| w a s d, maus | laufen, umsehen |
| e | aufheben, ablegen, öffnen, trinken, schlafen |
| linke maustaste halten | fällen, brechen, sägen, teil festmachen |
| g | getragenes ablegen |
| i | inventar, zustand, essen, ablegen |
| b | baumenü |
| r oder mausrad / rechte maustaste | bauplan drehen / abbrechen |
| tab | ansicht von oben an und aus |
| von oben: leertaste, rechte oder mittlere maustaste, mausrad | pause, drehen, zoomen |
| f5 / f9 | schnell speichern / laden |
| umschalt halten | joggen |
| umschalt zweimal drücken und halten | sprinten |
| leertaste / strg | springen / ducken |
| esc | pause, einstellungen, tasten |
| f3 | leistungsanzeige |
| t (halten) | zeitraffer, nur zum testen |

## test von phase 2

das ziel: vom leeren platz zur ersten hütte. bitte sag mir zu jedem punkt kurz, wie es sich anfühlt. das kann ich selbst nicht prüfen.

1. **wagen:** hingehen, `e`. nimm die plane und etwas verpflegung.
2. **zelt:** `b`, "zelt" wählen, platz anschauen, linksklick. mit der plane in der hand den umriss ansehen und links halten.
3. **bäume:** linke maustaste halten (ein baum dauert etwa 25 sekunden). stamm mit `e` aufheben, du kannst immer nur einen tragen. ist das zu zäh?
4. **blockhütte:** 24 stämme, also 12 bäume. umriss ansehen, links halten (7,5 sekunden je stamm). macht das setzen spass?
5. **bretter und steine:** liegenden stamm ansehen und links halten (sägen). am felsen links halten (brechen). damit gehen brunnen und vorratsschuppen.
6. **wagen fahren:** `e` am wagen, "auf den kutschbock", `w`/`s` fahren, `a`/`d` lenken, `e` absteigen. vorher den stamm aus der hand legen.
7. **ansicht von oben:** `tab`, schieben, drehen, zoomen, mit `leertaste` pausieren, mit `b` in ruhe etwas platzieren. passt der mauszeiger zum bauplatz?
8. **versorgen:** am bach `e` (trinken), im inventar essen, abends am zelt oder an der hütte `e` (schlafen). ist der verbrauch zu schnell oder zu langsam?
9. **speichern:** `f5`, spiel beenden, neu starten, `f9`. steht alles noch da? auch über das menü (`esc`) probieren.

mit `t` (halten) läuft die zeit und die arbeit 30-mal schneller, falls dir das sammeln zum testen zu lange dauert.

## entwickeln

`tools/test.sh` führt alle tests ohne fenster aus. der ordner `sim/` enthält die regeln ohne grafik, `data/` die zahlen und texte.

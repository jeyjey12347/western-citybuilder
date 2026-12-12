# western-citybuilder

ein einzelspieler-citybuilder in ego-perspektive: um 1865 mit dem planwagen in ein leeres tal, daraus wird über viele stunden eine stadt.

- [design.md](design.md): alle spielsysteme
- [roadmap.md](roadmap.md): die schritte je phase
- [fortschritt.md](fortschritt.md): stand und wie es weitergeht

**stand:** phase 1. du kannst über eine testkarte laufen, ein tag vergeht, einstellungen und tasten sind änderbar. alle formen sind platzhalter. ton, ressourcen, bauen und bewohner gibt es noch nicht.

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
| umschalt halten | joggen |
| umschalt zweimal drücken und halten | sprinten |
| leertaste / strg | springen / ducken |
| esc | pause, einstellungen, tasten |
| f3 | leistungsanzeige |
| t (halten) | zeitraffer, nur zum testen |

## test von phase 1

bitte ausprobieren und mir zu jedem punkt kurz sagen, wie es sich anfühlt. das kann ich selbst nicht prüfen.

1. **laufen:** gehen, joggen (`umschalt` halten), sprinten (zweimal `umschalt`). sind die tempos angenehm? reicht die ausdauer (sprint 20 sekunden, joggen gut 3 minuten)?
2. **maus:** ist die empfindlichkeit gut? stört etwas beim umsehen oder springen?
3. **gelände:** durch den bach laufen, die hänge hoch, um die bäume herum. bleibst du irgendwo hängen?
4. **tag und nacht:** `t` halten und einen tag durchlaufen lassen. ist die nacht zu dunkel oder zu hell?
5. **leistung:** `f3` drücken, herumlaufen und ein bildschirmfoto machen. ziel sind 120 fps.
6. **einstellungen:** auflösung, vollbild, fps-grenze und eine taste ändern, spiel beenden, neu starten. ist alles noch da? sind die schriften lesbar?

## entwickeln

`tools/test.sh` führt alle tests ohne fenster aus. der ordner `sim/` enthält die regeln ohne grafik, `data/` die zahlen und texte.

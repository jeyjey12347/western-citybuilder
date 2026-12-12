# western-citybuilder

ein einzelspieler-citybuilder in ego-perspektive: um 1865 mit dem planwagen in ein leeres tal, daraus wird über viele stunden eine stadt.

- [design.md](design.md): alle spielsysteme
- [roadmap.md](roadmap.md): die schritte je phase
- [fortschritt.md](fortschritt.md): stand und wie es weitergeht

**stand:** phase 3. du kannst sammeln und bauen (phase 2), und es gibt die ersten bewohner: sie ziehen zu, haben name und geschichte, folgen einem tagesablauf, lassen sich als tagelöhner anheuern und reden mit dir. landschaft mit freien modellen; figuren, wagen und gebäude sind noch platzhalter. ton gibt es noch nicht.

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

## test der neuen landschaft

erst den neuen stand holen: `git pull`, dann `./start.sh`.

1. **umsehen:** vom start zum bach und in den wald laufen, abends und nachts noch einmal. gefällt dir der stil (bäume, felsen, gras, wasser, berge)? was stört?
2. **bildrate:** `f3` drücken, grenze auf "unbegrenzt", vsync aus. wie viele fps hast du im tal, im wald und von oben (`tab`)? ziel: mindestens 120.
3. **sichtweite:** `esc` → einstellungen → "Sichtweite" (50 bis 400 %, standard 150 %). sie gilt für gras, blumen, büsche, schilf, figuren und schatten. pflanzen wachsen am rand weich heran. siehst du trotzdem noch etwas aufspringen? wie viele fps kostet 400 %?
4. **fällen und bauen:** verschwindet der richtige baum und bleibt ein stumpf? wächst in zelt und hütte kein gras?

noch platzhalter: figuren, planwagen, ochsen und gebäude. die kommen als nächste schritte.

## test von phase 3

erst den neuen stand holen: `git pull`, dann `./start.sh`.

bitte sag mir zu jedem punkt kurz, wie es aussieht und sich anfühlt.

1. **leute herholen:** `esc` → "testhilfe" → "10 Bewohner herbeirufen". bewegen sie sich glaubwürdig? laufen sie irgendwo hängen oder durch wände?
2. **reden:** jemanden ansehen, `e`. frag "wie geht es dir?" und "was fehlt hier?".
3. **anheuern:** erst eine blockhütte abstecken (`b`). dann vier leute "Bäume fällen", vier "Material holen", zwei "Bauen" geben. lohn: 1 $ am abend (du hast 120 $). angeheuert wird bis 17 uhr, jeden siebten tag gar nicht. mit `t` (halten) kannst du zusehen, wie die hütte wächst.
4. **zuzug (ohne testhilfe, neues spiel):** ein zelt aufbauen und schlafen. am morgen um 8 uhr sollte jemand im tal ankommen. weitere kommen, wenn betten frei sind und es den leuten gut geht.
5. **tagesablauf:** folge jemandem: 12 uhr essen am lager, 19–22 uhr am feuer, ab 22 uhr schlafen.
6. **anliegen:** manchmal bittet jemand um verpflegung oder bretter. geben oder ablehnen ändert seine meinung über dich.
7. **speichern:** `f5`, beenden, neu starten, `f9`. sind die leute noch da?
8. **lasttest:** in den einstellungen die bildrate auf "unbegrenzt" und vsync aus. `f3` drücken. notiere die fps ohne bewohner, dann `esc` → "testhilfe" → "Lasttest mit 500 Bewohnern" und notiere sie wieder, auch in der ansicht von oben (`tab`). danach "Lasttest beenden". ziel: mindestens 120.

einen spielstand zum spielen solltest du vor der testhilfe anlegen: herbeigerufene leute bleiben und werden mitgespeichert (die 500 aus dem lasttest nicht).

## entwickeln

`tools/test.sh` führt alle tests ohne fenster aus. der ordner `sim/` enthält die regeln ohne grafik, `data/` die zahlen und texte.

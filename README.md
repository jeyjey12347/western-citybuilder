# western-citybuilder

ein einzelspieler-citybuilder in ego-perspektive: um 1865 mit dem planwagen in ein leeres tal, daraus wird über viele stunden eine stadt.

- [design.md](design.md): alle spielsysteme
- [roadmap.md](roadmap.md): die schritte je phase
- [fortschritt.md](fortschritt.md): stand und wie es weitergeht

**stand:** phase 4 ganz gebaut: sägemühle, lager und träger, dazu felder, mühle, bäckerei, steinbruch, schmiede, schreinerei, daueraufträge und vorratsziele. die zweite hälfte wartet auf deinen test. figuren, wagen und gebäude sind noch platzhalter. ton gibt es noch nicht.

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

## test von phase 4, zweite hälfte

erst den neuen stand holen: `git pull`, dann `./start.sh`. der alte spielstand lässt sich weiter laden.

**wichtig:** deine leute bedienen sich nie aus dem planwagen. essen, saatgut, roheisen und kohle musst du selbst in ein lager (oder direkt ins feld oder in den betrieb) bringen.

1. **abkürzungen:** `esc` → "testhilfe": "Baumaterial hinlegen", "10 Bewohner herbeirufen", "Zur nächsten Jahreszeit springen". mit `t` (halten) läuft die zeit 30-mal so schnell.
2. **feld (im frühling):** `b` → "Feld 20 × 20 m" abstecken (kostet nichts). pflügen: linke maustaste halten. danach saatgut in die hände, feld ansehen, `e`, und wieder linke maustaste. selbst dauert pflügen 3½ minuten und säen 2½ (pflegen und ernten je 3½); du kannst auch jemandem "Feldarbeit" geben. im fenster des felds (`e`) wählst du getreide oder gemüse.
3. **ernte:** zweimal "zur nächsten jahreszeit springen" (sommer, herbst), dann ernten oder ernten lassen. wer im winter nicht geerntet hat, verliert alles. ungepflegt gibt es nur die halbe ernte.
4. **brot:** mühle und bäckerei bauen, je einem "Mahlen" und "Backen" geben, einen vorratsschuppen mit träger dazu. ohne vorgabe backt der bäcker nur so viel, wie am tag gebraucht wird.
5. **steinbruch, schmiede, schreinerei:** der steinbruch muss nah an einem fels stehen. in der schmiede wählst du zwischen nägeln und werkzeug. mit einem werkzeug in der hand: `i` → "Neues Werkzeug einsetzen".
6. **daueraufträge:** jemandem arbeit geben, noch einmal ansprechen → "Jeden Tag so weitermachen".
7. **übersicht:** `i` → "Übersicht", oder in der ansicht von oben (`tab`) direkt `i`. dort stellst du vorratsziele mit − und + ein und siehst leute, betriebe und felder.

bitte sag mir: verstehst du die fenster? läuft jemand fest? ist das tempo auf dem feld angenehm? reicht dir das essen?

gut zu wissen:
- eine person braucht am tag 1 nahrungseinheit: brot hat 2, gemüse 8, verpflegung 1.
- brot hält 3 tage, gemüse 8, mehl 1 jahr, getreide 3 jahre. draußen und im wagen halb so lang.
- zwei getreidefelder und ein gemüsefeld machen 5 leute nach der ersten ernte fast das ganze jahr satt. bis zur ersten ernte reicht der proviant nicht.
- möbel kann man bauen, aber noch zu nichts gebrauchen. roheisen und kohle gibt es nur einmal, bis der handel da ist.

## test von phase 4, erste hälfte

erst den neuen stand holen: `git pull`, dann `./start.sh`. der alte spielstand lässt sich weiter laden.

1. **abkürzung zum testen:** `esc` → "testhilfe" → "Baumaterial hinlegen" (liegt ein paar schritte vor dir) und "10 Bewohner herbeirufen".
2. **sägemühle:** `b` → sägemühle abstecken (10 stein, 20 stämme, 4 nagelpakete). selbst bauen oder leute "Material holen" und "Bauen" lassen.
3. **selbst sägen:** stamm in den händen, mühle ansehen, `e` (einlegen), dann linke maustaste halten: ein stamm gibt 6 bretter in etwa 30 sekunden. ohne stamm in den händen öffnet `e` das fenster (bretter nehmen).
4. **arbeiter:** jemanden ansprechen → "Sägen". er holt sich stämme selbst, wenn keiner sie bringt. bei 36 fertigen brettern hört er auf.
5. **lager und träger:** einen vorratsschuppen bauen, dann jemandem "Waren tragen" geben. träger versorgen zuerst die mühle, bringen dann bretter ins lager und räumen alles ein, was herumliegt.
6. **handkarren:** `b` → handkarren (6 bretter, 1 nagelpaket). ein träger holt ihn sich und schiebt 18 bretter statt 3.
7. **verfolgen:** `i` → "Warenübersicht" zeigt, wo wie viel ist. im fenster des schuppens stellst du ein, was träger dorthin bringen.

bitte sag mir: läuft jemand fest oder macht etwas sinnloses? ist das tempo beim sägen und tragen angenehm? sind die fenster verständlich?

gut zu wissen:
- träger räumen auch dinge ein, die du selbst abgelegt hast.
- aus deinem planwagen nimmt niemand etwas.
- ein handkarren, den keiner mehr braucht, steht sofort wieder an seinem platz (er wird noch nicht zurückgeschoben).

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

# western-citybuilder

ein einzelspieler-citybuilder in ego-perspektive: um 1865 mit dem planwagen in ein leeres tal, daraus wird über viele stunden eine stadt.

- [design.md](design.md): alle spielsysteme
- [roadmap.md](roadmap.md): die schritte je phase
- [fortschritt.md](fortschritt.md): stand und wie es weitergeht

**stand:** phase 5, erste hälfte gebaut: geld mit cent, löhne und erspartes, miete, general store mit preisen, handel in bozeman und mit dem fahrenden händler, träger am planwagen. wartet auf deinen test. figuren, wagen und gebäude sind noch platzhalter. ton gibt es noch nicht.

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

## balancing-schnelllauf (phase 5.5, nur für die entwicklung)
- start: `godot --headless --path . -s res://tools/schnelllauf.gd -- tage=300 csv=/tmp/lauf.csv` (mehr optionen im kopf der datei). ergebnis: eine zeile je 60 spieltage.
- 300 tage mit sieben bewohnern dauern etwa eine minute, alle 2 460 tage etwa 12 minuten.

## test von phase 5.6 (historische steuern, nachwachsende bäume)

erst den neuen stand holen: `git pull`, dann `./start.sh`. alte spielstände laden weiter; die steuersätze aus 5.4 stehen darin aber in alten einheiten, stell sie im fenster "Stadtkasse" einmal neu ein.

1. **steuern:** `i` → "Übersicht" → "Stadtkasse". die sätze gelten jetzt für ein **jahr** (vermögensteuer in % auf häuser, betriebskassen und erspartes; lizenz in $ je betrieb; straßen-kopfsteuer in $ je bewohner). eingezogen wird am ersten tag jeder jahreszeit ein viertel. die voreinstellung ist die damals übliche höhe. mit "Steuern einziehen" in der testhilfe siehst du sofort, was kommt.
2. **bäume:** fälle einen baum. es bleibt der stumpf, nach etwa 6 tagen wächst daneben ein setzling, nach einem jahr (60 tage, vier jahreszeiten) steht wieder ein baum. zum schnellen prüfen: `esc` → "testhilfe" → "Jahreszeit überspringen" (viermal) und dann zurück zum baum gehen.
3. ein setzling ist kein hindernis und lässt sich noch nicht fällen. unter einem haus wächst kein baum.

bitte sag mir: ist das wachstum gut zu sehen? sind die steuersätze (1,5 % / 12 $ / 2 $) als start in ordnung? wichtig: die genauen sätze von 1865 habe ich nicht gefunden, das sind schätzungen auf grundlage der damaligen steuerarten.

## test von phase 5.4 (stadtkasse, steuern, bank)

erst den neuen stand holen: `git pull`, dann `./start.sh`. der alte spielstand lässt sich weiter laden.

1. **steuern:** `i` → "Übersicht" → "Stadtkasse". dort stellst du grundsteuer, gewerbesteuer und kopfsteuer mit − und + ein. mit dem schalter darunter zahlt die stadtkasse die löhne deiner leute, solange sie reicht.
2. **einziehen:** am ersten tag jeder jahreszeit von selbst. zum testen: `esc` → "testhilfe" → "Steuern einziehen" (sofort) oder "Stadtkasse füllen" (+50 $ für die kasse). die kopfsteuer zahlen nur richtige bewohner, die schon etwas erspart haben. grund- und gewerbesteuer zahlen betriebe in fremder hand (siehe 5.3: "Pächter rufen").
3. **meinung:** jede erhöhung kostet die bewohner meinung. sprich jemanden an und vergleiche vor und nach dem erhöhen.
4. **bank:** `b` → "Bank" (ganz unten) bauen. sie steht aus stein, holz und nägeln. es ist noch ein platzhalter. am fertigen haus `e`: einzahlen, abheben, leihen, zurückzahlen.
5. **kredit:** wie viel du leihen darfst und zu welchem zins steht im bankfenster. nach 100 tagen ohne rückzahlung kommt eine mahnung, nach 120 tagen pfändet die bank (mit `t` halten oder "Jahreszeit überspringen" in der testhilfe kommst du dahin).

bitte sag mir: ist das einstellen der steuern verständlich? merkst du, was erhöhte steuern bewirken? ist es sinnvoll, dass die stadtkasse die löhne zahlen darf?

gut zu wissen:
- die steuern sind klein: sehr wenig geld, solange nur wenige betriebe und leute da sind (in 5.6 auf historische sätze umgestellt).
- ausgaben der stadt (sheriff, lehrer, wege, bahn) gibt es erst später. bis dahin dienen die einnahmen den löhnen.
- die bank hängt nur am gebäude. die stufe "boomtown" gibt es noch nicht.

## test von phase 5.3 (betriebe der bewohner)

erst den neuen stand holen: `git pull`, dann `./start.sh`. der alte spielstand lässt sich weiter laden.

1. **material:** `esc` → "testhilfe" → "Baumaterial hinlegen". damit liegt genug für eine sägemühle da.
2. **grundstück:** `b` → "Grundstück für Bewohner" (unten in der liste), abstecken wie ein haus. dann das schild ansehen und `e`: verpachten oder verkaufen.
3. **pächter:** von selbst kommt er erst im dorf (41 leute, general store, sägemühle). zum testen: `esc` → "testhilfe" → "Pächter rufen".
4. **bau:** er holt sich dein material und baut selbst. `e` auf seine baustelle zeigt, wie weit er ist und was fehlt. es dauert etwa 5 spieltage (`t` halten zum vorspulen).
5. **betrieb:** jeden morgen verkauft er nach bozeman und zahlt dir die pacht. `i` → "Übersicht" zeigt "Pacht" und "Verkauf an Betriebe". `e` am fertigen haus: kasse, was fehlt, bei ihm kaufen.
6. **pleite:** liegen keine stämme mehr bei dir, wartet er. erst wenn seine kasse leer ist, gibt er auf; bei voller kasse dauert das sehr lange.

bitte sag mir: ist klar, wem was gehört? ist es in ordnung, dass er sich dein material von selbst holt? lohnt sich verpachten für dich genug?

gut zu wissen:
- er nimmt stämme und bretter auch aus deinen lagern, wenn du sie selbst noch brauchst. er zahlt dafür den talpreis.
- seine sägemühle verkauft bretter nach bozeman und drückt damit auch deinen brettpreis.

## test von phase 5, erste hälfte

erst den neuen stand holen: `git pull`, dann `./start.sh`. der alte spielstand lässt sich weiter laden.

1. **kasse:** `i` → "Übersicht". oben stehen kasse, was heute und gestern herein- und hinausging, und je ware der preis im tal und was bozeman zahlt.
2. **nach bozeman:** am planwagen `e` → "Nach Bozeman fahren". verkaufen kannst du nur, was im wagen liegt. menge mit + und − wählen, dann "Losfahren (2 Tage)". unterwegs arbeiten deine leute weiter (und wollen ihren lohn).
3. **träger laden:** im fenster des planwagens stellst du je ware "Wird geladen" ein. dann bringt jemand mit "Waren tragen" sie aus dem lager in den wagen. mit "ausladen: ja" räumen träger gekauftes ins lager.
4. **general store:** `b` → "General Store" (8 stein, 8 stämme, 32 bretter, 3 nagelpakete). ein träger legt essen für einen tag hinein. wer geld hat, kauft dort und zahlt an dich.
5. **händler:** er kommt von selbst erst ab der siedlung (11 leute, 1 brunnen, 3 blockhütten). zum testen: `esc` → "testhilfe" → "Händler rufen". er steht von 8 bis 18 uhr mit einem wagen neben deinem, `e` zum handeln.
6. **erspartes:** jemanden ansprechen, oben im fenster.

bitte sag mir: findest du dich in den handelsfenstern zurecht? fühlen sich die preise richtig an? macht der handel gewinn oder verlust, wo du es erwartest?

gut zu wissen:
- **preise wie damals:** preise und miete gelten für 1865 und folgen der historischen preisentwicklung. bis 1896 fallen sie fast auf die hälfte. der tagelohn (1865: 1,48 $) hat seine eigene historische reihe und fällt viel weniger. beides siehst du in der übersicht. ein neues spiel beginnt mit 180 $; ein alter spielstand behält seine kasse.
- **das geld wird knapp.** im probelauf reichen 180 $ bei 5 leuten mit dauerauftrag etwa 30 spieltage, wenn du nichts verkaufst. ohne geld fangen daueraufträge nicht an.
- bisher fliesst nur essen und miete zu dir zurück, den rest sparen die leute. die balance kommt in 5.5.
- **bretter** kosten so viel wie im goldlager (0,85 $), bozeman zahlt 68 cent. ein voller wagen (125 bretter) bringt beim ersten mal etwa 70 $.
- **testhilfe:** `esc` → "testhilfe" → "100 Dollar geben".
- wer viel auf einmal verkauft, drückt den preis; er erholt sich in ein paar tagen.

## test von phase 4, zweite hälfte

erst den neuen stand holen: `git pull`, dann `./start.sh`. der alte spielstand lässt sich weiter laden.

**wichtig:** deine leute bedienen sich nie aus dem planwagen. essen, saatgut, roheisen und kohle musst du selbst in ein lager (oder direkt ins feld oder in den betrieb) bringen.

1. **abkürzungen:** `esc` → "testhilfe": "Baumaterial hinlegen", "10 Bewohner herbeirufen", "Zur nächsten Jahreszeit springen". mit `t` (halten) läuft die zeit 30-mal so schnell.
2. **feld (im frühling):** `b` → "Feld 20 × 20 m" abstecken (kostet nichts). pflügen: linke maustaste halten. danach saatgut in die hände, feld ansehen, `e`, und wieder linke maustaste. selbst dauert pflügen 3½ minuten und säen 2½ (pflegen 3½, ernten 5); du kannst auch jemandem "Feldarbeit" geben. im fenster des felds (`e`) wählst du getreide oder gemüse.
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
- möbel kann man bauen und verkaufen.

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
3. **anheuern:** erst eine blockhütte abstecken (`b`). dann vier leute "Bäume fällen", vier "Material holen", zwei "Bauen" geben. lohn: 1,48 $ am abend (du hast 180 $). angeheuert wird bis 17 uhr, jeden siebten tag gar nicht. mit `t` (halten) kannst du zusehen, wie die hütte wächst.
4. **zuzug (ohne testhilfe, neues spiel):** ein zelt aufbauen und schlafen. am morgen um 8 uhr sollte jemand im tal ankommen. weitere kommen, wenn betten frei sind und es den leuten gut geht.
5. **tagesablauf:** folge jemandem: 12 uhr essen am lager, 19–22 uhr am feuer, ab 22 uhr schlafen.
6. **anliegen:** manchmal bittet jemand um verpflegung oder bretter. geben oder ablehnen ändert seine meinung über dich.
7. **speichern:** `f5`, beenden, neu starten, `f9`. sind die leute noch da?
8. **lasttest:** in den einstellungen die bildrate auf "unbegrenzt" und vsync aus. `f3` drücken. notiere die fps ohne bewohner, dann `esc` → "testhilfe" → "Lasttest mit 500 Bewohnern" und notiere sie wieder, auch in der ansicht von oben (`tab`). danach "Lasttest beenden". ziel: mindestens 120.

einen spielstand zum spielen solltest du vor der testhilfe anlegen: herbeigerufene leute bleiben und werden mitgespeichert (die 500 aus dem lasttest nicht).

## entwickeln

`tools/test.sh` führt alle tests ohne fenster aus. der ordner `sim/` enthält die regeln ohne grafik, `data/` die zahlen und texte.

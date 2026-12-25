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

## testliste für ganz phase 5 (stand 5.8)

erst den neuen stand holen: `git pull`, dann `./start.sh`. am besten mit einem neuen spiel anfangen; alte spielstände laden weiter, haben aber teils alte werte (steuersätze, bank-schalter). `esc` → "testhilfe" hat knöpfe zum abkürzen (100 Dollar geben, Baumaterial hinlegen, Händler rufen, Pächter rufen, Steuern einziehen, Stadtkasse füllen, Jahreszeit überspringen). mit `t` gedrückt läuft die zeit schneller.

**geld und preise (5.1)**
- [ ] `i` → "Übersicht": kasse, heute/gestern, preise im tal und was bozeman zahlt, preisstand 1865 (100 %), tagelohn 1,48 $.
- [ ] ein neues spiel startet mit 180 $.
- [ ] jemanden ansprechen: oben steht sein erspartes. nach einem werktag mit lohn ist es gestiegen.
- [ ] leute ohne geld und ohne essen fangen keinen dauerauftrag an; mit essen arbeiten sie "für kost".
- [ ] der general store (`b` → "General Store") bekommt essen, leute mit geld kaufen dort und zahlen an dich.

**handel (5.2)**
- [ ] planwagen `e` → "Nach Bozeman fahren": mengen mit + und −, "Losfahren (2 Tage)". das geld stimmt mit der anzeige überein.
- [ ] viel auf einmal verkaufen drückt den preis, nach ein paar tagen erholt er sich.
- [ ] im wagenfenster "Wird geladen" und "ausladen" einstellen: träger bringen waren zum wagen bzw. ins lager.
- [ ] händler rufen (testhilfe): `e` am händlerwagen, einkaufen, keine fahrt nötig.

**grundstücke und eigene betriebe (5.3)**
- [ ] `b` → "Grundstück für Bewohner": abstecken, am schild verpachten oder verkaufen.
- [ ] "Pächter rufen" (testhilfe): er holt dein material, baut selbst, verkauft morgens, zahlt pacht. `e` am haus zeigt kasse und was fehlt.
- [ ] bei ihm kaufen geht, sein haus kannst du nicht anfassen. ohne geld fünf tage in folge: das haus gehört wieder dir.
- [ ] von selbst eröffnen nur gewerbe, die sich wirklich lohnen (5.7). seit 5.8 lohnen sich auch mühle, bäckerei, schmiede und schreinerei, weil sie auf anteil arbeiten (siehe unten).
- [ ] neu in 5.8: bei mühle, bäckerei, schmiede und schreinerei **kauft der besitzer kein material mehr und verkauft nichts im eigenen namen**: du oder deine träger bringen das material, der besitzer behält einen anteil (mühle ein achtel des mehls, bäckerei 30 % der brote, schmiede 37,5 % der nagelpakete, schreinerei 20 % der möbel), den rest legt er vor die tür für deine träger. `e` am haus zeigt kasse und was fehlt.

**stadtkasse, steuern, bank (5.4, 5.6)**
- [ ] `i` → "Übersicht" → "Stadtkasse": sätze je jahr (vermögensteuer in %, lizenz in $ je betrieb, straßen-kopfsteuer in $ je bewohner), voreinstellung 1,5 % / 12 $ / 2 $.
- [ ] "Steuern einziehen" (testhilfe): es kommt etwas in die stadtkasse, erspartes und betriebskassen werden besteuert.
- [ ] sätze über der voreinstellung kosten meinung (ansprechen und vergleichen); niedrigere bringen keinen bonus.
- [ ] schalter "Löhne zahlt zuerst die Stadtkasse" ändert, wer den lohn zahlt.
- [ ] bank bauen, am fertigen haus `e`: einzahlen, abheben, leihen, zurückzahlen, zinsen steigen mit der zeit.
- [ ] neu in 5.7: schalter "Kredit deckt Löhne bei leerer Kasse". bei leerer kasse und leerer stadtkasse leiht die bank von selbst für ein paar tage lohn, überschüssiges geld geht morgens zurück.
- [ ] 100 tage ohne rückzahlung: mahnung, 120 tage: pfändung (mit "Jahreszeit überspringen" erreichbar).

**ausgaben der bewohner (5.8)**
- [ ] bau einen general store. in der übersicht stehen jetzt kleidung, whiskey und kohle. bring sie aus bozeman mit (händler rufen oder fahrt) und leg sie ins lager: träger füllen die regale für gut zehn tage.
- [ ] bewohner mit geld kaufen kleidung (ein satz alle 45 tage), whiskey (eine flasche alle 5 tage) und im winter kohle (alle 3 tage). `i` → übersicht, kasse: "Laden" steigt. ein bewohner kauft nie, wenn danach weniger als fünf tageslöhne übrig blieben.
- [ ] ohne ware im laden kauft keiner etwas.

**fuhrmann (5.8)**
- [ ] im wagenfenster (`e` am wagen) ein paar marktfähige waren zum verkauf markieren, ein lager und einen bewohner haben. ansprechen → "Fuhrmann nach Bozeman" (auch als dauerauftrag).
- [ ] er geht zum wagen und fährt. der wagen verschwindet für zwei tage; `e` am (unsichtbaren) platz geht nicht, das wagenfenster sagt "Der Wagen ist unterwegs und kommt in … Tagen zurück", handeln geht dann nicht.
- [ ] nach zwei tagen ist der wagen wieder da, er hat verkauft, was du markiert hast, und gekauft, was fehlte (essen, material, saatgut, laden-ware). sein lohn (zwei tageslöhne) kommt aus deiner kasse.
- [ ] lohnt sich keine fahrt (kleine ladung, kein hunger), sagt die anheuern-meldung "Eine Fahrt lohnt sich gerade nicht." und ein dauerauftrag ruht.
- [ ] speichern, während er unterwegs ist, und laden: wagen bleibt weg, er kommt zur selben zeit zurück.

**bäume (5.6)**
- [ ] baum fällen: stumpf, nach etwa 6 tagen ein setzling, nach 60 tagen (4 jahreszeiten) wieder ein baum. setzlinge sind kein hindernis. unter einem haus wächst nichts.

**zuzug (5.7)**
- [ ] ab 6 bewohnern kommt nur noch jemand, wenn mindestens 70 % satt sind, dein geld plus stadtkasse (plus kreditspielraum, wenn der schalter an ist) drei tage lohn für alle trägt und essen für drei tage im lager liegt. fehlt etwas, sagt die übersicht ("Zuzug gebremst: ...").

**allgemein**
- [ ] speichern, beenden, laden: kasse, bank, steuersätze, gefällte bäume und betriebe sind wie vorher.
- [ ] keine fehlenden oder falsch geschriebenen texte in den fenstern (groß- und kleinschreibung, ß).
- [ ] fps mit `F3` im blick behalten (ziel: weit über 100).

bitte sag mir bei jedem punkt nur "geht" oder was komisch ist.

## test von phase 5.7 (wachstum und betriebe)

1. **zuzug:** dörfer mit mehr als 6 bewohnern wachsen nur bei genug essen, geld und satten leuten. öffne `i` → "Übersicht" und sieh nach, ob eine meldung "Zuzug gebremst" kommt und ob sie stimmt.
2. **bank-schalter:** bank bauen, `e`: "Kredit deckt Löhne bei leerer Kasse". kasse leer machen (alles einzahlen), dann arbeitstag abwarten: die schuld steigt um ein paar tage lohn, bei wieder gefüllter kasse sinkt sie am nächsten morgen.
3. **betriebe:** die gründungen von selbst sind seltener geworden (nur sägemühle und laden). "Pächter rufen" geht weiter, die so entstandenen mühle, bäckerei, schmiede oder schreinerei machen nach der pleite 30 tage lang keinen nachfolger auf.

gut zu wissen: die werte stehen in `data/economy.json` (`growth`, `business`) und lassen sich ohne programmieren ändern.

## test von 7.1a (waffen)

`git pull`, `./start.sh`, testhilfe "Schießstand aufbauen": alle vier waffen geladen in der leiste (6 bis 9), eine zielscheibe 20 m vor dir.

1. **zielen und schießen:** rechte maustaste halten, linke schießt. kimme und korn stehen genau dort, wo der schuss hingeht.
2. **ringe:** die meldung nennt ring und entfernung, das loch bleibt zu sehen. an der scheibe klebt `e` die löcher zu.
3. **laden:** `r`. das gewehr braucht 20 sekunden, der alte revolver 10 je kammer, der colt von 1873 nur 2,5. rennen und zielen halten das laden an.
4. **entfernung:** geh weiter weg. auf 100 m wird es mit dem revolver schwer.
5. **jagd:** testhilfe "Gewehr, Patronen und Wild vor die Füße". ein wapiti fällt mit dem gewehr sofort, mit dem revolver erst beim zweiten treffer.
6. **hindernis:** schieß gegen eine hauswand oder einen baum: es staubt, dahinter passiert nichts.
7. **kaufen:** in bozeman gibt es jetzt das repetiergewehr, ab 1873 auch den patronenrevolver.

bekannt: keine töne. auf bewohner kann man noch nicht schießen.

## test von 6.5d (viehseuchen)

`git pull`, `./start.sh`. du brauchst eine koppel (testhilfe "Baumaterial hinlegen" hilft beim bauen), dann testhilfe "Vieh krank machen". fehlen tiere, stellt sie welche dazu.

1. **ansehen:** einige schafe haben kahle, rosa stellen, ein totes rind liegt auf der weide.
2. **fenster der koppel** (`e` am zaun): es sagt, wie viele schafe befallen sind und wie viel räudebad ein bad braucht. der verkaufspreis der schafe ist halbiert.
3. **kadaver:** "Kadaver verbrennen" wählen, einen stamm einlegen, linke maustaste halten.
4. **baden:** räudebad in bozeman kaufen (planwagen, handel), "Schafe baden" wählen, einlegen, arbeiten. nach zwei tagen noch einmal: die räude ist weg.
5. **hirte:** jemand mit dem auftrag "Vieh hüten" holt das räudebad selbst aus dem lager, wenn "Schafe baden" gewählt ist.
6. **zu spät:** das zweite bad erst nach fünf tagen: es zählt wieder als erstes.

bekannt: impfen gibt es erst ab 1897. ein badebecken sieht man noch nicht.

## test von 6.5c (verfall, ausbessern und feuer)

`git pull`, `./start.sh`. testhilfen: "Gebäude altern lassen", "Feuer im nächsten Haus", "Dorf mit 45 Bewohnern", "Baumaterial hinlegen".

1. **verfall:** "Gebäude altern lassen" drücken. das holz wird grauer, der hinweis am haus nennt den zustand, die übersicht (`i`) hat unten eine liste "Auszubessern".
2. **ausbessern:** hammer in die hand, den genannten baustoff in die hände, am haus linke maustaste halten.
3. **ausbessern lassen:** jemanden ansprechen, "Gebäude ausbessern". baustoff muss irgendwo liegen.
4. **unbrauchbar:** zweimal altern lassen (unter 20 %): dort schläft und arbeitet niemand mehr.
5. **feuer:** neben ein haus stellen, "Feuer im nächsten Haus". am brunnen oder bach `e` (eimer füllen), am haus `e` (löschen), mehrmals. oben links steht, wo es brennt.
6. **mit dorf:** dasselbe mit "Dorf mit 45 Bewohnern": nach ein paar sekunden laufen alle hin.
7. **bei wind:** "Nächstes Wetter" bis chinook, häuser dicht beieinander: springt das feuer über?
8. **fps mit `F3`** während eines großen feuers.

bekannt: keine töne, keine sichtbaren eimer bei den helfern, vom abgebrannten haus bleibt nichts stehen. leute retten, präriefeuer und feuerwehrgeräte gibt es noch nicht.

## test von 6.6 (karte und schnellreise)

`git pull`, `./start.sh`.

1. **`m` drücken:** nur die talmitte ist gezeichnet. mausrad zoomt, ziehen verschiebt, `m` oder esc schließt.
2. **hinausreiten:** nach ein, zwei kilometern wieder `m`: der weg ist jetzt gezeichnet.
3. **ort entdecken** (oder testhilfe "Zum nächsten Ort im Tal springen"), auf der karte anklicken, dauer lesen, "Aufbrechen". verpflegung mitnehmen, weite wege dauern tage.
4. **pferd weit weg lassen** und reisen: du gehst zu fuß, es bleibt stehen.
5. **im schneesturm** (testhilfe "Nächstes Wetter") lässt sich nicht aufbrechen.
6. **speichern und laden:** das gezeichnete bleibt.

bekannt: keine eigenen notizen auf der karte, keine reise mit dem planwagen, unterwegs begegnet dir niemand.

## test von 6.3b (wetter wirkt auf das dorf)

`git pull`, `./start.sh`. am schnellsten mit den testhilfen "Dorf mit 45 Bewohnern", "Baumaterial hinlegen", "Zur nächsten Jahreszeit springen" und "Hagel, Hochwasser, Dürre, Frost (reihum)".

1. **feld am bach:** feld höchstens 45 m vom bach anlegen, säen, testhilfe bis "Dürre" drücken. das feldfenster (`e`) zeigt den boden und die erwartete ernte. bewässern (schaufel, linke maustaste) oder jemanden mit "Feldarbeit" beauftragen.
2. **hagel:** die erwartete ernte sinkt.
3. **hochwasser:** ein paar bretter ans ufer legen, testhilfe bis "Hochwasser": sie sind weg, der bach ist breit und braun.
4. **winter:** bewohner in hütten, übersicht: "Brennholz". ohne stämme im lager kommt die meldung, dass es kalt ist; frag jemanden, wie es ihm geht.
5. **schneesturm** (testhilfe "Nächstes Wetter"): alle gehen nach hause. nach bozeman kommst du nicht.

bekannt: gebäude nehmen keinen schaden. am spielanfang im märz brauchen auch zelte schon etwas holz und nehmen es sich von stapeln am boden.

## test von 6.3a (wetter)

`git pull`, `./start.sh`. oben links stehen jetzt wetter, temperatur und schneehöhe. die testhilfe "Nächstes Wetter" zeigt reihum jede art.

1. **ansehen:** jedes wetter einmal, bei tag und bei nacht (`t` hält die zeit schnell).
2. **dach:** bei regen in eine blockhütte gehen: drinnen ist es trocken.
3. **schneesturm:** draußen stehen bleiben: "Wärme" sinkt. am lagerfeuer oder im haus steigt sie wieder.
4. **tiefer schnee:** gehen, reiten und mit dem wagen fahren: alles langsamer, das pferd kommt am besten durch.
5. **ein winter im echten spiel:** testhilfe "Zur nächsten Jahreszeit springen" bis zum winter, dann ein paar tage spielen.
6. **messen:** `F3` bei klarem himmel, regen und schneesturm an derselben stelle.

bekannt: auf dächern, wagen und felsen liegt kein schnee. kein ton.

## test der bodentexturen

`git pull`, `./start.sh` (der erste start importiert die neuen bilder und dauert etwas länger).

1. **ansehen:** wiese am start, kies am bach, hang am rand der mitte; mit der testhilfe "Zum nächsten Ort im Tal springen" canyon, stollen und hangwald.
2. **reiten:** 1 bis 2 km geradeaus. das muster am boden darf nie springen oder flimmern.
3. **messen:** `F3`, an derselben stelle die fps mit und ohne "Texturen auf Boden und Bergen" (Esc, Einstellungen).

boden und berge sind fotos, nur der waldboden (hangwald) ist gemalt.

bekannt: bäume, felsblöcke, gebäude und tiere haben noch keine texturen.

## test von 6.1b (draußen leben)

`git pull`, `./start.sh`. testhilfe "Zum nächsten Ort im Tal springen" bringt dich mit dem pferd hinaus.

1. **fällen:** im hangwald einen baum fällen (axt, linke maustaste halten). stumpf und stämme bleiben, reite weg und komm zurück: der baum fehlt noch. nach 60 tagen steht er wieder.
2. **steine:** im canyon oder in der prärie einen felsblock mit der spitzhacke brechen.
3. **bauen:** `b`, zelt oder blockhütte draußen aufstellen, bauen und darin schlafen. die meldung sagt, dass dir dort niemand hilft.
4. **jagen:** in der prärie warten: gabelböcke und wapiti tauchen in 200 bis 400 m auf. ein erlegtes tier passt in satteltaschen oder wagen.
5. **wagen:** mit dem planwagen aus der talmitte fahren (meldung), draußen beladen, zurückfahren. steile hänge nimmt er nicht.
6. **dorf:** solange der wagen draußen ist, beladen ihn träger nicht und der fuhrmann fährt nicht. ist er zurück, geht es weiter.
7. **speichern und laden** draußen: gefällte bäume, hütte und wagen bleiben.

bekannt: bewohner kommen nicht hinaus, es gibt keine straßen, der wagen fährt langsam und holpert nicht. herden erscheinen in der ferne auch mal im freien blick.

## test von 6.1a (das große tal erkunden)

`git pull`, `./start.sh`. alte spielstände gehen weiter: die mitte ist unverändert, das tal liegt drumherum. in den ersten sekunden nach dem start baut sich die ferne auf.

1. **losreiten:** nimm das pferd und reite in irgendeine richtung über den alten kartenrand hinaus. oben links stehen blickrichtung und der weg zurück zum planwagen.
2. **orte:** canyon (südwesten, 5 km), stollen (nordwesten, 6,5 km), flusswiesen (süden, 3,6 km), hangwald (osten, 5 km), talausgang (norden, 7 km). schneller geht es mit der testhilfe "Zum nächsten Ort im Tal springen", das pferd kommt mit.
3. **ruckler:** galoppiere eine minute durch die prärie und durch den hangwald, mit `F3` offen. stockt es, wenn neues gelände kommt? welche bilder pro sekunde siehst du am start, in der prärie und im hangwald?
4. **zittern:** bleib weit draußen stehen, sieh auf deine hand und auf nahe steine. alle 1000 m rückt der nullpunkt nach: merkst du dabei einen sprung?
5. **ferne:** springen berge, wald oder boden sichtbar um, wenn du näher kommst?
6. **speichern** weit draußen und laden.

bekannt: zu fuß dauert eine durchquerung drei stunden echte zeit. der stollen ist ein platzhalter. eine karte gibt es erst mit 6.6.

## test von 6.2 (pferd und reiten)

`git pull`, `./start.sh`. dein pferd steht hinter dir beim planwagen, auch in alten spielständen.

1. **aufsitzen:** geh hin, `e`. w vorwärts, s bremsen und rückwärts, a und d lenken, maus umsehen. `e` zum absitzen (erst langsam werden).
2. **gangarten:** ohne taste schritt, umschalt halten trab, zweimal drücken und halten galopp. der braune balken ist die ausdauer des pferds: der galopp hält etwa eine minute, der trab gut zehn. ist er leer, geht es nur noch im schritt, bis er bei 25 ist.
3. **gelände:** reite durch den bach (nur schritt) und den hang hinauf (kostet mehr). gegen einen baum oder ein haus bleibt es stehen.
4. **rufen:** steig ab, geh 30 bis 50 m weg, `h`: es kommt angetrabt.
5. **pflege:** linke maustaste am pferd halten = striegeln (einmal am tag). `h` am pferd öffnet satteltaschen, vertrauen und futter; mit heu in der hand kannst du füttern.
6. **winter:** leg heu in die satteltaschen oder lass das pferd bei deiner koppel mit heu. ohne heu ist es nach vier tagen kraftlos.
7. **speichern** im sattel und laden: du stehst neben dem pferd.

bitte achte aufs **reitgefühl**: tempo, wendigkeit, auf und ab des blicks. das kann ich nicht selbst beurteilen.

bekannt: platzhalter-modell; kein schießen und kein bauen vom sattel; schüsse können das pferd nicht verletzen. 

## test von 6.5b (raubtiere: wolf, puma, bär)

`git pull`, `./start.sh`. testhilfe: menü → "Testhilfe" → "Bär und Wölfe in die Nähe, Gewehr dazu".

1. **wölfe:** geh auf das rudel zu: es flieht. zielen (rechte maustaste) und schießen; ein treffer tötet. am toten tier linke maustaste halten: du bekommst ein wolfsfell.
2. **bär:** schieß ihn an. der erste treffer tötet nicht, er greift an und verletzt dich (gesundheit −45), dann lässt er ab. der zweite treffer tötet. geduckt anschleichen (näher als 12 m) reizt ihn auch.
3. **koppel ohne schutz:** koppel mit schafen, dann mehrmals schlafen oder "Zur nächsten Jahreszeit springen". angriffe stehen in der meldung beim aufwachen. ohne schutz sind es rund vier angriffe im jahr (60 tage), es kann also dauern.
4. **schutz:** `e` an der koppel: "Hütehund kaufen" (5 $), der hund läuft mit. `b` → "Nachtpferch" (8 stämme, 16 bretter) neben die koppel bauen: ab 20 uhr gehen die tiere hinein, ab 6 uhr wieder heraus. einen bewohner mit "Vieh hüten" beauftragen. das fenster zählt auf, was schützt.
5. **ruhe nach der jagd:** nach einem angriff streift das rudel zwei tage bei der koppel. erlegst du eines, steht im fenster, dass ruhe ist (15 tage).
6. **prämie:** erst ab 1883 (1 $ je wolf, 8 $ je puma oder bär), vorher nur das fell.

bekannt: alles platzhalter-kästchen; tiere gehen durch den zaun in den pferch (kein tor); angriffe sieht man nicht, nur die folgen. werte und belege: `design.md` 9.18.

## test von 6.5a (viehzucht: schafe und rinder)

`git pull`, `./start.sh`. testhilfe: menü → "Testhilfe" → "Tutorial überspringen"; "100 Dollar geben" für das vieh (rind 20 $, schaf 4 $).

1. **koppel bauen:** `b` → "Koppel" (64 × 64 m, 16 stämme und 24 bretter, zaun aus pfosten und riegeln). stell es auf ebenen boden und baue es teil für teil.
2. **tiere kaufen:** `e` am fertigen koppel. oben steht die weide ("x von 16 plätzen"; ein rind belegt 1, ein schaf 0,2). "Rind kaufen" und "Schaf kaufen" setzen tiere auf die weide, verkaufen bringt 85 %. sie laufen langsam über die koppel (platzhalter-kästchen).
3. **scheren und schlachten:** wähle oben im fenster den auftrag ("Schafe scheren", "Rind schlachten", "Schaf schlachten") und arbeite mit der maus. wolle wächst täglich nach; ab einer einheit kannst du scheren. mindestens 2 rinder und 4 schafe bleiben stehen. fleisch und haut kommen in den ausgang ("Mitnehmen").
4. **heu:** auftrag "Heu machen" nur im sommer und herbst. im winter fressen die tiere heu aus dem lager des koppels (ein rind 30 einheiten, ein schaf 1,25). ohne heu gehen im winter 3 % der tiere verloren, mit heu 0,5 %. lege heu aus den händen mit "Heu einlegen" ins koppel.
5. **nachwuchs und überbesatz:** mitten im frühling gibt es junge tiere (meldung oben). ist die weide im herbst voll, verhungern die überzähligen (meldung).
6. **harter winter:** etwa jeder zehnte; ohne heu geht die hälfte der tiere verloren (historisch: winter 1886/87), mit heu 3 %.
7. **hüten lassen:** `t` auf einen bewohner → "Vieh hüten" (auftrag erscheint, wenn ein koppel steht). er arbeitet den auftrag ab, der gerade im fenster gewählt ist.
8. **bauern:** wächst die stadt über 45 esser, gründet ein bewohner auf einem freien grundstück selbst ein koppel (mit startherde 8 rinder, 36 schafe). er schlachtet nur den zuwachs und behält sein heu für den winter.
9. **speichern und laden:** herde, wolle und heu bleiben.

20 jahre ohne grafik: `godot --headless --path . -s res://tools/vieh_lauf.gd -- jahre=20` (mit `heu=0` ohne winterfutter).

bekannt: tiere sind platzhalter-kästchen ohne eigene wege um hindernisse; kein tor am zaun, keine hirten- oder hundefigur; preise, geburtenraten und weideplätze sind schätzungen (siehe `design.md` 9.17); keine raubtiere (kommen in 6.5b: wolf, puma, bär).

## test von 6.4c (waren in plätzen, kisten)

`git pull`, `./start.sh`. testhilfe: menü → "Testhilfe" → "Tutorial überspringen".

1. **waren im inventar:** nimm vom wagen verpflegung und eine plane. `i` zeigt sie als farbige kästchen mit menge unten rechts, auch in der leiste unten. sie belegen plätze; ein stapel verpflegung fasst 20, ein stapel bretter 10. zieh sie auf andere plätze.
2. **plätze und gewicht:** stapel dir bretter auf (8 kg das stück): bei 30 kg am körper ist schluss, auch wenn noch plätze frei sind. umgekehrt: viele verschiedene waren füllen die 27 plätze.
3. **kiste bauen:** `b` → "Kiste" (6 bretter, 1 nagelpaket, 30 minuten). stell sie hin, `e`: oben die kiste mit 18 plätzen, darunter dein rucksack und die leiste. zieh einen stapel mit der maus hinein, auch auf einen bestimmten platz; doppelklick schickt ihn auf die andere seite. werkzeuge lassen sich nicht hineinlegen (meldung).
4. **wagen und schuppen:** `e` am wagen: 63 plätze statt der liste. der vorratsschuppen hat 72. laden, saloon und waffenschmiede bleiben bei der liste mit knöpfen.
5. **kisten gehören dir:** träger, fuhrmann und händler holen nichts aus einer kiste und legen nichts hinein. in der übersicht (`i` → "Übersicht") stehen kisten als eigener ort.
6. **speichern und laden:** inhalt und anordnung von kisten, wagen und schuppen bleiben, ebenso die plätze am körper.

bekannt: kisten sind fest, nicht zum mitnehmen; halbe stapel ziehen geht noch nicht; essen aus der leiste geht noch nicht (weiter über das inventar); waren sind platzhalter-kästchen ohne bilder. die stapelgrößen stehen in `data/goods.json` (`stack`), spezifikation in `design.md` 9.16.

## test von 6.4b (leiste, inventar, gewehr zielen)

`git pull`, `./start.sh`. das tutorial hat jetzt einen schritt für die leiste. wer es nicht braucht: menü → "Testhilfe" → "Tutorial überspringen" (der kasten oben rechts verschwindet; "Tutorial von vorn" holt es zurück).

1. **leiste:** unten im bild liegen neun plätze (1 axt, 2 hammer, 3 säge, 4 schaufel, 5 spitzhacke). der gewählte hat einen goldenen rand und seinen namen kurz darüber. der grüne balken zeigt, wie abgenutzt das werkzeug ist. wähle mit den zahlentasten 1 bis 9 oder dem mausrad; in der hand siehst du das werkzeug.
2. **werkzeug muss in der hand sein:** versuche mit dem hammer in der hand einen baum zu fällen: es kommt eine meldung. mit der axt (1) fällt er. bauen geht mit dem hammer (2), steine sammeln mit der spitzhacke (5), pflügen und pflegen mit der schaufel (4), sägen mit der säge (3).
3. **inventar:** `i` zeigt oben den rucksack (zwei reihen) und die leiste. zieh ein werkzeug mit der maus auf einen anderen platz: es tauscht oder landet auf einem freien platz. lege die axt in den rucksack und versuche zu fällen: sie ist nicht in der hand. leg sie zurück in die leiste und wähle sie.
4. **gewehr:** testhilfe "Gewehr, Patronen und Wild vor die Füße" (oder gewehr vom wagen nehmen): es liegt auf dem nächsten freien platz (6) und ist in der hand. das gewehr hat holz- und stahltexturen.
5. **zielen:** rechte maustaste halten: das bild rückt heran, das gewehr kommt vor das auge, du siehst kimme (zwei backen) und korn (ein pfosten) in der bildmitte. leg das korn in die kerbe und auf das tier. beim zielen gehst du nur langsam, das gewehr zittert leicht (in der hocke weniger, erschöpft mehr).
6. **schießen:** linke maustaste. aus der hüfte (ohne rechte maustaste) streut der schuss auf 100 m stark: probier es aus, dann gezielt. nach dem schuss 2 sekunden nachladen, das gewehr schlägt hoch.
7. **aufbrechen mit dem gewehr in der hand:** am erlegten tier bricht die linke maustaste auf, statt zu schießen.
8. **speichern und laden:** die belegung der plätze bleibt.

bekannt: (waren liegen seit 6.4c ebenfalls in plätzen, siehe unten) es gibt noch kein messer, keinen revolver in der hand und keine entfernungsstellung am visier. die werte der streuung stehen in `design.md` 9.15.

## test von phase 6.4 (wild und jagd)

erst den neuen stand holen: `git pull`, dann `./start.sh`. am schnellsten geht es mit der testhilfe.

1. **wild sehen:** `esc` → "Testhilfe" → "Gewehr, Patronen und Wild vor die Füße". vor dir steht in etwa 45 m ein rudel wapiti (graue kästen als platzhalter), du hast gewehr und patronen in den händen. im normalen spiel liegen gewehr und 10 packungen patronen auf dem wagen: nimm sie dir.
2. **anschleichen:** gehe langsam auf das rudel zu: ab etwa 90 m heben sie den kopf (sie bleiben stehen), unter etwa 45 m fliehen sie. mit joggen (umschalt) oder sprinten fliehen sie schon viel früher, mit ducken (strg) kommst du näher.
3. **schießen:** nimm das gewehr in die hand (zahlentaste 6, die testhilfe macht das für dich), dann linke maustaste (oder `f`), zielpunkt ist die bildmitte. mehr zum zielen steht unten bei 6.4b. nach dem schuss lädst du 2 sekunden nach. treffer: "Getroffen: Wapiti", daneben: "Daneben"; jeder knall scheucht alle herden im umkreis von 250 m. ohne gewehr oder ohne patronen kommt eine meldung. eine packung patronen reicht für 20 schuss.
4. **aufbrechen:** schau auf das erlegte tier: "Maustaste 1: Wapiti aufbrechen und abziehen". halte die taste, bis der balken voll ist (wapiti 90 spielminuten, mit `t` im zeitraffer schneller). danach liegen 7 stapel-einheiten frischfleisch (je 10 kg) und eine haut am boden. nimm sie mit `e` auf (du trägst höchstens 30 kg; mit dem handkarren oder wagen geht es leichter).
5. **verderb:** frischfleisch verdirbt nach zwei tagen (im winter nach sechs), ein nicht aufgebrochenes tier nach einem tag (im winter drei). im wagen verdirbt es doppelt so schnell wie im lager.
6. **verkaufen:** händler rufen oder zur stadt: frischfleisch 1,44 $ und haut 0,56 $ je einheit (80 % von 1,80 $ und 0,70 $). ein wapiti bringt rund 10,60 $. essen kannst du frischfleisch auch (inventar, "essen").
7. **jahreszeiten:** testhilfe "Zur nächsten Jahreszeit springen": im sommer wächst der bestand, im winter stehen die wapiti im tal und nicht am hang.
8. **bestand:** wer sehr viele tiere derselben art erlegt, findet nach einiger zeit keine mehr. die zahlen dazu stehen in `design.md` 9.14 (simulation: `tools/wild_lauf.gd`).
9. **speichern:** mit erlegten tieren speichern und laden: kadaver und bestand bleiben.

bekannt: die tiere sind kästen (platzhalter); raubtiere, bison und jagdaufträge für bewohner gibt es noch nicht; das wild lebt im 300-m-fenster des tals, bis die große karte (6.1) kommt. wenn dir ein scheuabstand zu groß oder klein vorkommt, sag es: die zahlen stehen in `data/wildlife.json`.

## test von phase 5.11 (tutorial)

erst den neuen stand holen: `git pull`, dann `./start.sh`. ein **neues spiel** starten (alte spielstände haben kein tutorial).

1. **kasten:** oben rechts steht "Tutorial · Schritt 1 von 14" mit dem ersten ziel. die tasten im text sind die, die du in den einstellungen hast (probier es mit einer anderen taste für "bauen").
2. **schritte der reihe nach:** umsehen und gehen → joggen (umschalt) → wagen öffnen (`e`) → essen (inventar) → baum fällen → stamm aufheben → lagerfeuer planen → feuer bauen → ansicht von oben (Tab) → blockhütte planen → bauen → schlafen → siedler ansprechen → schluss. bei jedem erledigten ziel kommt kurz "Geschafft!".
3. **nichts springt falsch:** schritte, die du schon vorher gemacht hast, zählen sofort (zum beispiel wagen öffnen, bevor es dran ist). gefällte bäume, die nachwachsen, nehmen nichts zurück.
4. **abschalten:** `esc` → "Einstellungen" → "Tutorial einblenden" aus: der kasten verschwindet, wieder an: er kommt zurück.
5. **von vorn:** `esc` → "Testhilfe" → "Tutorial von vorn".
6. **speichern:** mitten im tutorial speichern und laden: der schritt bleibt.

wenn dir ein text zu lang oder die reihenfolge komisch vorkommt: sag mir den schritt. texte stehen in `data/texte_de.json` (`TUT_...`), die schritte und ihre bedingungen in `data/tutorial.json`.

## test von phase 5.10 (goldmine: seifengold)

erst den neuen stand holen: `git pull`, dann `./start.sh`. alte spielstände laden weiter.

1. **der fund:** geh vom start den bach entlang nach norden (etwa 110 m, der gelb-weiße pfahl steht am ufer). beim betreten kommt der hinweis "Hier schimmert Gold im Bachkies".
2. **bauen:** im bau-menü (`b`) die "Goldwäsche" wählen. im tal geht es nicht ("braucht den Goldfund am Bach"), im fund schon. sie ist groß (24 × 12 m): bretter, stämme und steine kommen wie bei anderen bauten. teile mit `e` setzen oder bewohner bauen lassen.
3. **arbeiten:** `e` am bewohner → "Gold waschen" (Bergmannslohn 4 $ am Tag statt 1,48 $, so war es in Montana). bis zu fünf mann arbeiten zusammen an der schleuse; im Winter oder ohne Gold heuert niemand an. im werk-fenster (`e` am werk) stehen restgold, ertrag je mann und tag und der frost.
4. **jahreszeiten:** im frühjahr geht es am besten (schmelzwasser), im sommer schlechter, im herbst normal, **im winter ruht die arbeit** (gefroren). mit `esc` → "testhilfe" → "Jahreszeit überspringen" oder `t` (zeitraffer) siehst du das.
5. **verkaufen:** goldstaub holst du mit "Einsammeln" aus dem werk und verkaufst ihn am händler-wagen (etwa 16 $ je unze, kaum preisverfall, der preis folgt der inflation nicht).
6. **speichern und laden:** das restgold im kies bleibt erhalten.

die plätze und die gestalt sind platzhalter. werte stehen in `data/jobs.json` (`gold_waschen`), `data/goods.json` (`goldstaub`), `data/buildings.json` (`goldwaesche`) und in `sim/placer.gd` (jahreszeiten).

## goldwäsche-simulation (phase 5.10, nur für die entwicklung)
- `godot --headless --path . -s res://tools/gold_lauf.gd -- jahre=5 mann=5`: eine mannschaft arbeitet jahrelang am fund; gibt unzen je jahreszeit, restgold, umsatz und unzen je mann und werktag aus (rund 20 sekunden).

## test von phase 5.9 (schneiderei, saloon, waffenschmiede, fuhrmann nach fracht)

erst den neuen stand holen: `git pull`, dann `./start.sh`. alte spielstände laden weiter.

1. **dorf zum ausprobieren:** `esc` → "testhilfe" → "Dorf mit 45 Bewohnern" (ruft bewohner mit etwas erspartem; ein zweites mal kommt niemand dazu). bau dazu im bau-menü (`b`) einen vorratsschuppen, einen general store und eine sägemühle und gib ihnen waren (testhilfe "Material").
2. **saloon:** bau einen "Saloon" und stell dort whiskey ins regal (Händler, oder `e` am Händler-Wagen). abends ab 19 uhr gehen viele bewohner hin und trinken (ein glas kostet 0,13 $, siehe fenster mit `e`). am nächsten morgen sind sehr betrunkene langsamer (kater). samstags gibt es manchmal eine meldung über eine schlägerei; wer beteiligt war, sitzt zwei tage am lager.
3. **waffenschmiede:** bau eine "Waffenschmiede", der händler (und der fuhrmann) bringen revolver, gewehre und patronen. etwa die hälfte der bewohner kauft einmal einen revolver (14,50 $ plus ladenaufschlag), wer eine waffe hat, kauft alle 30 tage patronen. schüsse im saloon sind sehr selten (nur mit waffe, etwa 1 von 25 schlägereien). dafür musst du viele samstage abwarten: "Jahreszeit überspringen" hilft nicht, dann hilft am besten die stunden-vorspulen-taste `t`.
4. **schneiderei:** bau eine "Schneiderei". im fenster stellst du ein, ob sie aus wolle oder aus baumwolle näht (wolle ist billiger). material liegt im lager oder kommt vom händler; fertige kleidung geht in den laden.
5. **fuhrmann:** hire einen fuhrmann (`e` am bewohner). sein lohn steht beim abfahren fest: ein tageslohn plus 1,2 cent je kilo ladung. kleine fahrten lohnen sich jetzt schon ab etwa 12 $.

die plätze sind platzhalter (saloon, waffenschmiede und schneiderei sehen aus wie laden und schmiede). werte stehen in `data/goods.json`, `data/buildings.json` und `data/economy.json` (`carter`), die saloon-zahlen in `sim/saloon.gd` oben.

## test von phase 5.8 (lohnarbeit, ausgaben der bewohner, fuhrmann)

1. **mühle auf anteil:** "Pächter rufen" (testhilfe) → mühle. leg getreide ins lager: träger bringen es zur mühle (der besitzer zahlt dafür nichts), ein achtel des mehls geht an ihn, der rest liegt bei der mühle und wird eingelagert. am nächsten morgen steht sein verkauf in der kasse des hauses (`e`).
2. **historische ausbeute:** eine bäckerei macht aus 1 mehl jetzt 13 brote (vorher 8).
3. **laden und ausgaben:** general store bauen, kleidung und whiskey vom händler holen. nach ein paar tagen sinkt das erspartes der bewohner, deine ladenkasse steigt.
4. **fuhrmann:** siehe testliste.

die werte stehen in `data/buildings.json` (`toll`), `data/goods.json` (`habit`) und `data/economy.json` (`carter`).

## saloon-simulation (phase 5.9, nur für die entwicklung)
- `godot --headless --path . -s res://tools/saloon_lauf.gd -- tage=196` (optional `ohnewaffen`): dorf mit 45 bewohnern, fertigem saloon und fertiger waffenschmiede; zählt kater, schlägereien (nach wochentag), schüsse, tote und einnahmen. 196 tage dauern etwa eine minute.

## balancing-schnelllauf (phase 5.5, nur für die entwicklung)
- neu in 5.8: `fuhrmann=an` (ab zwölf arbeitern fährt ein bewohner statt des bots; der bot fuhr vorher gratis, der fuhrmann kostet zwei tageslöhne je fahrt).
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

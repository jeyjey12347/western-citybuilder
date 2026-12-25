# western-citybuilder – game-design-dokument

stand: 12.12.2026 · status: **freigegeben am 12.12.2026**, wird mit dem spiel weitergepflegt · arbeitstitel des tals: *larkspur-tal*

alle zahlen sind **startwerte**. sie stehen später in datendateien und werden beim testen angepasst.

---

## 0. das solltest du zuerst prüfen

diese punkte habe ich selbst festgelegt. sag, wenn etwas davon nicht passt.

1. **zeit:** 1 echte sekunde = 1 spielminute. eine jahreszeit hat 15 spieltage, ein jahr also 60. 1865 bis ende 1905 sind 2 460 spieltage, rund 980 stunden, mit durchgeschlafenen nächten eher 740. das ist ein sehr langes spiel. wer will, kann deshalb jahre überspringen (abschnitt 3).
2. **folge davon:** wege dauern in spielzeit lang. die stadt ist deshalb kompakt gebaut, und tagesabläufe sind in groben blöcken geplant. auf der 15 × 15 km grossen karte dauert eine durchquerung zu pferd (trab mit pausen) etwa 68 echte minuten, also knapp 3 spieltage. auch 200 m in der stadt sind zu fuss gut 2 spielstunden.
3. **zwei kassen:** dein geld und die stadtkasse sind getrennt.
4. **andere dürfen betriebe besitzen:** ab „dorf“ eröffnen bewohner eigene läden. du musst nicht alles selbst verwalten.
5. **dialoge** sind geschriebene textbausteine, die auf den spielstand reagieren. keine ki zur laufzeit, also begrenzte abwechslung.
6. **bahnhof ist nicht sicher:** die bahn kommt 1883, hält aber nur, wenn deine stadt das bis 1880 vorbereitet hat.
7. **die crow** sind eine eigenständige partei mit eigenem willen, kein gegner-typ und keine ressource.
8. **kampf** bleibt schlank.

---

## 1. vision und leitlinien

du kommst im frühjahr 1865 mit einem planwagen in ein seitental des gallatin-tals (montana) und baust daraus eine lebendige stadt. du erlebst alles aus der ego-perspektive und kannst zum planen nach oben umschalten.

**die zwei wichtigsten säulen (gleichrangig):**
- **stadt und wirtschaft:** waren entstehen sichtbar, werden getragen, gelagert, verkauft.
- **leben in der stadt:** bewohner sind wiedererkennbare personen mit alltag, meinung und beziehungen.

**grundregeln**
- **alles selbst machbar:** jede arbeit, die ein bewohner tut, kannst du auch tun.
- **delegieren wächst mit der stadt:** erst tagelöhner, dann betriebe, dann ein verwalter.
- **nichts aus dem nichts:** baumaterial und waren werden wirklich bewegt.
- **folgen sind sichtbar:** mangel, streit, verfall und wohlstand sieht man in der stadt.

**nicht-ziele:** mehrspieler, offene welt ausserhalb des tals, taktische gefechte, vertonte dialoge, mobile oder konsole.

**das spiel wäre gescheitert, wenn** die bewohner austauschbare figuren sind, man nur menüs bedient, oder viele systeme da sind, von denen keines tief ist.

---

## 2. technischer ansatz

| ansatz | idee | vorteil | nachteil |
|---|---|---|---|
| a) jeder bewohner ist eine szene mit eigener logik | der übliche godot-weg | schnell gebaut | bricht bei einigen hundert bewohnern ein |
| **b) simulationskern getrennt von der darstellung (gewählt)** | bewohner sind daten; figuren werden nur für nahe bewohner erzeugt | 500 bewohner machbar, ohne grafik testbar | mehr aufwand am anfang |
| c) kern von anfang an in c++ (gdextension) | maximale leistung | sehr schnell | schwerer zu ändern, zusätzlicher bauschritt |

**b** ist gewählt. c++ kommt nur für einzelne teile, wenn der lasttest in phase 3 das verlangt.

---

## 3. zeit und kalender

| einheit | wert |
|---|---|
| 1 spielminute | 1 echte sekunde |
| 1 spieltag | 24 echte minuten (einstellbar 12–60) |
| 1 jahreszeit | 15 spieltage |
| 1 jahr | 60 spieltage |
| hauptspiel | frühjahr 1865 bis ende 1905, bahn 1883 |
| danach | freies weiterspielen |

- **schlafen** springt bis zur gewählten uhrzeit; die simulation rechnet die stunden durch.
- **warten** beschleunigt bis 8×, nur ohne gefahr in der nähe.
- **ansicht von oben** kann pausiert werden.
- **jahre überspringen (wahlweise):** am jahresende kannst du 1 bis 3 jahre allein weiterrechnen lassen. deine stadt arbeitet nach den bestehenden aufträgen weiter, baut aber nichts neues. vorher siehst du eine warnung, wenn vorräte oder geld nicht reichen. bei feuer, überfall oder einem grossen ereignis hält die zeit an. wer alles selbst spielt und nur jedes dritte jahr, braucht rund 980 oder 340 stunden.
- **takt:** die simulation rechnet in festen schritten von 1 spielminute, mit festem zufallsstartwert (wiederholbar und testbar).
- **alter:** bewohner altern 1 jahr je 60 spieltage. wer 1866 geboren wird, ist 1882 erwachsen (ab 16).

---

## 4. welt

### 4.1 karte
15 × 15 km, ein seitental. das gelände wird einmal mit einem werkzeug und festem startwert erzeugt (in jedem spiel gleich), wichtige orte werden von hand gestaltet. geladen wird in kacheln um die figur.

| einmal quer (15 km), ohne schlafen | echte zeit | spielzeit |
|---|---|---|
| gehen | 179 min | gut 7 tage |
| joggen, erholung im gehen | 93 min | knapp 4 tage |
| pferd im trab, erholung im schritt | 68 min | knapp 3 tage |
| pferd im galopp, erholung im schritt | 50 min | gut 2 tage |
| planwagen (angenommen 1,0 m/s) | 250 min | gut 10 tage |

**schnellreise:** zu orten, die du schon besucht hast, kannst du über die karte reisen. die spielzeit läuft dabei wie im trab weiter, hunger und müdigkeit auch. nicht möglich bei gefahr, mit einem stamm auf der schulter oder im schneesturm. gebaut in 6.6, siehe 9.25.

| gebiet | lage | rohstoffe und besonderheiten |
|---|---|---|
| talboden (prärie) | mitte | bauland, weide, ackerboden |
| larkspur creek | von süd nach nord | wasser, lehm, pappeln, biber, hochwasser im frühjahr |
| hangwald | west und ost | kiefer, douglasie, espe; wild |
| canyon | südwest | stein, engpass für überfälle |
| stollen | nordwest | kohle, etwas gold |
| flusswiesen | süd | saisonales lager der crow |
| talausgang | nord | weg nach bozeman, später bahntrasse |

ausserhalb der karte: bozeman (1 reisetag), virginia city (3 tage), fort ellis (ab 1867), crow-agentur (ab 1869).

### 4.2 tag und nacht
sonnenstand nach jahreszeit (tageslicht sommer 5–21 uhr, winter 8–17 uhr). nachts braucht man licht; sichtweite und sicherheit sinken.

### 4.3 jahreszeiten und klima
werte gerundet nach den [klimamitteln von bozeman 1991–2020](https://www.climate-zone.com/climate/us/bozeman/). sie sind nur eine näherung für 1865–1883.

| jahreszeit | tag/nacht °c | niederschlag (chance je tag) | wirkung |
|---|---|---|---|
| frühling | 8 bis 17 / −4 bis 4 | 45 % | aussaat, schlamm (wege −20 % tempo), hochwasser |
| sommer | 22 bis 28 / 8 bis 11 | 38 % (vor allem juni) | wachstum, dürre- und brandgefahr ab juli |
| herbst | 22 bis 6 / 6 bis −6 | 33 % | ernte, vorräte anlegen |
| winter | 1 bis 3 / −9 bis −8 | 34 %, meist schnee | heizen, kein wachstum, tiefschnee |

**wetter:** gebaut in 6.3a mit monatswerten, siehe 9.23. die wirkung auf felder, wege, vieh und bewohner steht in 9.24.

### 4.4 nachwachsen
- gefällte bäume wachsen in 4 jahreszeiten (60 tagen, ein jahr) nach (so gebaut in 5.6): erst bleibt nur der stumpf (etwa 6 tage), dann wächst ein setzling neben ihm, der stumpf verschwindet bei 60 % und am ende steht wieder ein ausgewachsener baum. das wachsen ist sichtbar und fliesst mit der tageszeit (`regrowth()` in `sim/world_state.gd`, anzeige in `world/state_view.gd`). ein setzling ist kein hindernis und lässt sich nicht fällen. unter einem gebäude wächst nichts.
- ohne pflanzen wächst der wald am rand um 3 % je jahreszeit.
- kahlschlag an hängen erhöht hochwasser und vertreibt wild.

---

## 5. spielerfigur

### 5.1 zustände (0–100)

| zustand | veränderung | bei 0 |
|---|---|---|
| gesundheit | heilt 2/stunde, wenn satt und warm | bewusstlos (siehe 5.5) |
| ausdauer | siehe 5.7; schwere arbeit −1/s | nur gehen und langsam arbeiten |
| hunger | −4/spielstunde | ausdauer halbiert, gesundheit −1/stunde |
| durst | −6/spielstunde | gesundheit −3/stunde |
| müdigkeit | −5/stunde wach, +12/stunde schlaf | tempo −30 % |
| wärme | sinkt draussen unter 0 °c | gesundheit −5/stunde |

im schwierigkeitsgrad „entspannt“ laufen hunger, durst und müdigkeit halb so schnell.

### 5.2 inventar
- am körper: 30 kg, schwere last (stamm) nur eine, auf der schulter, tempo −50 %
- satteltaschen: 40 kg
- planwagen: 1000 kg, braucht ochsen oder pferde
- ochsengespann ohne wagen: zieht 2 stämme

### 5.3 startausrüstung (frühjahr 1865)
planwagen, 2 ochsen, 1 pferd, axt, hammer, säge, schaufel, spitzhacke, gewehr mit 20 schuss, verpflegung für 30 tage, 2 säcke saatgut, 10 nagelpakete, zeltplane, 180 $.

werkzeug hat haltbarkeit 100, je einsatz −0,2; reparatur in der schmiede.

### 5.4 fähigkeiten
holz, bau, bergbau, landwirtschaft, jagd, reiten, handel, schiessen, reden. stufe 1–10. jede stufe +5 % tempo oder ertrag. erfahrung entsteht durch tun: stufe *n* braucht 100 × *n*^1,5 punkte, 1 punkt je arbeitsminute.

### 5.5 niederlage der figur
bei gesundheit 0: du wachst beim arzt oder im wagen auf. kosten: 10 % deines bargelds, die getragene ware, 1 tag.

### 5.6 pferd
tempo und ausdauer siehe 5.7, vertrauen 0–100 (wächst durch pflege; unter 30 scheut es bei schüssen). braucht 1 heu je tag im winter. gebaut in 6.2, einzelheiten in 9.19.

### 5.7 tempo und ausdauer

mensch und pferd haben je einen **ausdauerbalken** (0–100).

| gangart | realer bereich | im spiel | ausdauer je echter sekunde | hält aus voll |
|---|---|---|---|---|
| mensch, gehen | ca. 1,4 m/s (5 km/h) | 1,4 m/s | +2 | unbegrenzt |
| mensch, joggen | 2,5–3,5 m/s (9–13 km/h) | 3,0 m/s | −0,5 | 200 s ≈ 600 m |
| mensch, sprinten (untrainiert) | 5–7 m/s (18–25 km/h) | 6,0 m/s | −5 | 20 s ≈ 120 m |
| pferd, schritt | – | 1,7 m/s | +1 | unbegrenzt |
| pferd, traben | 3–4,5 m/s (11–16 km/h) | 4,0 m/s | −0,15 | 11 min ≈ 2,7 km |
| pferd, galoppieren | 7–13 m/s (25–47 km/h) | 10,0 m/s | −1,5 | 67 s ≈ 670 m |

- im stehen erholt sich der mensch mit +5, das pferd mit +2 je sekunde.
- bei 0 geht es nur noch im gehen oder schritt weiter, bis der balken wieder bei 25 ist.
- schwere last, steigung, tiefschnee und hunger erhöhen den verbrauch. pflege und fähigkeit (reiten) senken ihn beim pferd.
- ein stamm auf der schulter erlaubt nur gehen mit halbem tempo.

---

## 6. arbeit (das herzstück)

jede tätigkeit ist ein **auftrag** aus einer datendatei:

```
id, ort/station, eingänge, ausgänge, werkzeug, arbeitsminuten (AM), fähigkeit
```

derselbe auftrag gilt für dich und für bewohner. dadurch ist „alles selbst machen“ keine sonderlösung.

- **du:** hingehen, taste halten, sichtbare bewegung; der fortschritt bleibt, wenn du abbrichst.
- **bewohner:** holen sich aufträge ihres betriebs nach priorität: versorgung > bau > produktion > transport.
- **arbeitszeit bewohner:** 10 stunden = 600 AM, davon realistisch 60–70 % produktiv (wege, pausen).

| stufe | delegation |
|---|---|
| lager | niemand, gefährten helfen nur beim tragen |
| siedlung | tagelöhner für 1 tag anheuern |
| dorf | betriebsleiter, auftragslisten („halte 40 bretter vorrätig“) |
| boomtown | verwalter führt bauliste und einkauf nach deinen regeln |
| stadt | bürgermeisteramt: steuern, gesetze, öffentliche bauten |

---

## 7. bauen

### 7.1 platzieren
frei mit drehung; wände und zäune rasten aneinander ein. verboten bei hangneigung über 12°, überschneidung, wasser, fremdem grundstück. vorschau zeigt grün oder rot mit grund.

### 7.2 ablauf
`abgesteckt → material wird angeliefert → teil für teil setzen → fertig`

**gebäude entstehen stück für stück:** jeder stamm, jedes brett, jeder stein, jedes ziegelpaket und jede glasscheibe wird einzeln gesetzt.

1. du steckst den platz ab. dort erscheint der bauplan als durchsichtige umrisse.
2. material wird neben die baustelle geliefert und liegt dort als sichtbarer stapel.
3. du nimmst ein teil vom stapel (1 stamm, 1 stein, 1 ziegelpaket, 1 glasscheibe oder bis zu 3 bretter).
4. du gehst zum markierten platz, das teil rastet ein, und du hämmerst oder mauerst es fest.

- die reihenfolge folgt der statik: erst fundament und untere lagen, dann wände, dann dach, dann innenausbau. alle gerade möglichen plätze leuchten, du wählst selbst.
- ein teil ist aus bis zu 3 m erreichbar, leitern brauchst du nicht.
- solange das gebäude nicht fertig ist, kannst du teile ohne verlust wieder abnehmen.
- nägel werden beim festmachen automatisch verbraucht.
- die arbeitsminuten aus 7.3 verteilen sich auf die teile. bei der blockhütte sind das 24 stämme zu je 7,5 sekunden, beim saloon 108 teile, beim bahnhof 270.
- bewohner bauen genauso, teil für teil und sichtbar. bis 4 personen arbeiten gleichzeitig an verschiedenen teilen.
- jeder bauplan ist eine datendatei (teile, position, reihenfolge).

### 7.3 gebäude

material: st = stamm, br = brett, sn = stein, zg = ziegelpaket, ng = nagelpaket, gl = glasscheibe.

| gebäude | ab stufe | material | AM | arbeitsplätze | wirkung |
|---|---|---|---|---|---|
| zelt | lager | plane | 30 | – | 2 schlafplätze, wenig wärme |
| lagerfeuer | lager | 2 st | 10 | – | wärme, kochen |
| blockhütte | lager | 24 st | 180 | – | 4 schlafplätze |
| brunnen | lager | 10 sn, 4 br | 300 | – | sauberes wasser, löschen |
| vorratsschuppen | lager | 10 st, 10 br | 240 | 1 | lager 2 000 kg |
| abort | siedlung | 6 br, 1 ng | 90 | – | hygiene; abstand zum brunnen 20 m |
| holzfällerhütte | siedlung | 16 st | 240 | 3 | holz |
| sägemühle | siedlung | 20 st, 4 ng, 10 sn | 600 | 2 | bretter |
| feld 20×20 m | siedlung | saatgut | siehe 8.3 | 1 | getreide oder gemüse |
| koppel und stall | siedlung | 12 st, 20 br | 360 | 1 | pferde, vieh |
| pension | siedlung | 20 st, 60 br, 4 ng, 4 gl | 900 | 2 | 12 schlafplätze |
| general store | siedlung | 16 st, 50 br, 4 ng, 4 gl | 700 | 2 | verkauf, fernbestellung |
| schmiede | siedlung | 20 sn, 20 br, 3 ng | 600 | 2 | werkzeug, nägel |
| mühle | dorf | 20 st, 30 br, 20 sn | 900 | 2 | mehl |
| bäckerei | dorf | 30 br, 30 zg | 600 | 2 | brot |
| saloon | dorf | 20 st, 80 br, 6 ng, 8 gl | 1 200 | 3 | gesellschaft, gerüchte |
| sheriffbüro mit zelle | dorf | 30 st, 20 sn, 4 ng | 900 | 2 | sicherheit, recht |
| arztpraxis | dorf | 16 st, 40 br, 6 gl | 700 | 1 | heilung, seuchen |
| schreinerei | dorf | 16 st, 40 br, 3 ng | 600 | 2 | möbel |
| kirche | dorf | 20 st, 80 br, 8 gl | 1 500 | 1 | sinn, versammlungen |
| schule | dorf | 16 st, 60 br, 8 gl | 1 200 | 1 | kinder, fähigkeiten |
| ranch | dorf | 30 st, 60 br | 900 | 4 | rinder, schafe |
| steinbruch | dorf | 10 st | 200 | 4 | stein |
| brennerei | dorf | 20 br, 20 sn, 2 ng | 600 | 2 | whiskey |
| gerberei | dorf | 16 st, 20 br | 500 | 2 | leder |
| sattlerei | boomtown | 30 br, 2 ng, 4 gl | 500 | 2 | sättel |
| schneiderei | boomtown | 30 br, 2 ng, 4 gl | 500 | 2 | stoff, kleidung |
| ziegelei | boomtown | 20 sn, 20 br | 600 | 3 | ziegel |
| mine | boomtown | 40 st, 6 ng | 1 500 | 6 | kohle, gold |
| fuhrhof | boomtown | 20 st, 40 br | 700 | 6 | träger und wagen |
| bank | boomtown | 100 zg, 30 br, 8 ng, 8 gl | 1 800 | 2 | einlagen, kredite |
| telegrafenamt | boomtown | 40 br, 4 gl, gerät (50 $) | 600 | 1 | preise von aussen, fernhandel |
| rathaus | boomtown | 80 zg, 60 br, 10 gl | 2 000 | 3 | steuern, wahlen |
| bahnhof | boomtown | 150 zg, 120 br, 20 ng | 4 000 | 6 | bahnanschluss |

alle gebäude mit dach sind begehbar. wege und brücken sind eigene bauobjekte (brücke: 30 st, 20 br).

### 7.4 verfall, reparatur, feuer
gebaut in 6.5c, gültige werte und regeln: 9.26.
- zustand 0–100. holz −0,07 je tag, stein und ziegel −0,03; sturm zusätzlich −0 bis −2.
- unter 50: zufriedenheit und ertrag sinken. unter 20: unbenutzbar. 0: ruine.
- reparatur kostet 50 % des materials anteilig zum fehlenden zustand.
- **brandrisiko je gebäude und tag:** 0,007 %; schmiede, bäckerei, saloon 0,027 %; dürre ×3.
- **ausbreitung je spielstunde:** 15 % auf gebäude im abstand bis 8 m, mit dem wind ×2; stein und ziegel ×0,3.
- **löschen:** eimerkette vom brunnen oder bach. jeder helfer senkt die brandstärke. du kannst mitlöschen und personen retten.

---

## 8. waren und produktion

### 8.1 waren (grundpreis in $, stand 1865; herkunft siehe 9.8)

| ware | kg | preis | verdirbt | quelle |
|---|---|---|---|---|
| stamm | 120 | 0,40 | – | wald |
| brett | 8 | 0,85 | – | sägemühle |
| stein | 25 | 0,15 | – | steinbruch |
| ton | 20 | 0,08 | – | bachufer |
| ziegelpaket | 20 | 0,30 | – | ziegelei |
| nagelpaket | 1 | 0,50 | – | schmiede, import |
| roheisen | 10 | 2,00 | – | nur import |
| kohle | 10 | 0,50 | – | mine, import |
| werkzeug | 3 | 5,00 | – | schmiede, import |
| glasscheibe | 3 | 1,00 | – | nur import |
| möbel | 25 | 7,00 | – | schreinerei |
| getreide | 10 | 1,50 | 3 jahre | feld |
| mehl | 10 | 2,20 | 1 jahr | mühle |
| brot | 1 | 0,30 | 3 tage | bäckerei, lagerfeuer |
| gemüse | 10 | 1,10 | 8 tage (keller 16) | feld |
| frischfleisch | 10 | 1,80 | 2 tage (winter 6) | jagd, ranch |
| trockenfleisch | 5 | 1,80 | 2 jahre | lagerfeuer, rauchhaus |
| haut | 15 | 0,70 | 8 tage | jagd, ranch |
| leder | 8 | 1,60 | – | gerberei |
| sattel | 12 | 8,00 | – | sattlerei |
| wolle | 5 | 0,80 | – | ranch |
| stoff | 5 | 1,60 | – | schneiderei |
| kleidung | 3 | 7,00 | – | schneiderei, import (ein arbeitsanzug samt stiefeln; schätzung) |
| heu | 20 | 0,15 | 2 jahre | wiese |
| whiskey | 1 | 0,40 | – | brennerei, import (eine flasche; schätzung) |
| medizin | 1 | 1,00 | – | nur import |
| kaffee, zucker | 1 | 0,50 | – | nur import |
| gold (unze) | 0,03 | 20,00 | – | stollen, bach |

### 8.2 rezepte

| auftrag | station | eingang | ausgang | AM |
|---|---|---|---|---|
| fällen | wald | baum | 2 stämme | 25 |
| sägen | sägemühle (von hand: 90) | 1 stamm | 6 bretter | 30 |
| stein brechen | steinbruch (lose sammeln: 60) | – | 1 stein | 30 |
| nägel schmieden | schmiede | 1 roheisen, 1 kohle | 10 nagelpakete | 120 |
| fleisch trocknen | lagerfeuer, rauchhaus | 1 frischfleisch | 1 trockenfleisch | 30 |
| möbel bauen | schreinerei | 6 bretter, 1 nagelpaket | 1 möbel | 120 |
| mahlen | mühle (von hand: 90) | 1 getreide | 1 mehl | 30 |
| backen | bäckerei (lagerfeuer: 150) | 1 mehl (10 kg) | 13 brote (je 1 kg) | 60 |
| gerben | gerberei | 1 haut | 1 leder | 90 |
| sattel nähen | sattlerei | 3 leder, 1 nagelpaket | 1 sattel | 300 |
| weben | schneiderei | 1 wolle | 1 stoff | 90 |
| nähen | schneiderei | 1 stoff | 1 kleidung | 120 |
| brennen | brennerei | 1 getreide | 8 whiskey | 90 |
| schmieden | schmiede | 1 roheisen, 2 kohle | 1 werkzeug | 150 |
| ziegel brennen | ziegelei | 2 ton | 1 ziegelpaket | 40 |

### 8.3 landwirtschaft
- ein feld (400 m², grössere felder rechnen mit der fläche): aussaat im frühling, ernte im herbst, einmal je jahr.
- arbeit je jahr: pflügen 210 (mit ochsen), säen 150, pflegen 210, ernten 300 AM (nach dem test von phase 4 verkürzt). so schaffst du das erste feld neben dem bauen selbst.
- ertrag: 8 getreide oder 8 gemüse, saatgutbedarf 1.
- dürre −50 %, hagel −30 %, fruchtwechsel +10 %, ohne wechsel −10 % je jahr (höchstens −30 %).

### 8.4 nahrung
ein erwachsener braucht 1 nahrungseinheit (NE) je tag, ein kind 0,5.
brot 2 NE, frischfleisch 12, trockenfleisch 10, gemüse 8. getreide und mehl zählen erst gebacken. abwechslung (2 sorten) +5 zufriedenheit.

kontrolle bei 500 bewohnern: 30 000 NE je jahr ≈ 234 feldeinheiten zu 400 m² (gut 9 hektar) ≈ 3 % der arbeitskraft für den feldbau, falls nur brot gegessen wird. mahlen und backen kommen dazu.

**heizen (gebaut in 6.3b, siehe 9.24):** jedes bewohnte haus braucht 0,5 stämme je wintertag. bei 125 häusern sind das etwa 2 holzfäller.

### 8.5 lager und transport
- jedes lager hat plätze in kg und eine warenliste.
- transportaufträge entstehen automatisch: ausgang voll → ins lager; station leer → nachschub.
- träger 30 kg, handkarren 150 kg, wagen 1 000 kg. wege machen 30 % schneller.
- verderbliches ohne passendes lager verdirbt doppelt so schnell.

---

## 9. wirtschaft und handel

### 9.1 preisbildung im tal
```
soll = verbrauch der letzten 5 tage (mindestens 10)
ziel = grundpreis × begrenzen( wurzel(soll / max(bestand,1)), 0,5 … 2,5 )
preis bewegt sich je tag 20 % in richtung ziel
```

### 9.2 handel mit aussen
| | vor der bahn | mit bahn |
|---|---|---|
| du verkaufst zu | 80 % des grundpreises | 95 % |
| du kaufst zu | 125 % | 105 % |
| lieferzeit | 2 tage hin und zurück | am selben tag |

**markttiefe:** jeder aussenmarkt nimmt nur begrenzt auf. nach *t* verkauften einheiten sinkt der preis um 25 % (bretter 100, stämme 40, möbel 8, sättel 3). er erholt sich 30 % je tag. das begrenzt, was eine fahrt und jede weitere danach einbringt.

händler kommen ab „siedlung“ alle 4 tage ins tal. du kannst ab dem ersten tag auch selbst mit dem wagen nach bozeman fahren und dort nägel, glas oder kohle holen.

### 9.3 löhne und haushalte
- tagelohn (stand 1865): ungelernt 1,48 $, gelernt 2,25 $. der lohn folgt danach seiner eigenen historischen reihe (9.8). arbeitslosigkeit über 10 % senkt den marktlohn um 2 % je tag, offene stellen heben ihn.
- typische ausgaben je erwachsenem und tag: essen 0,15, miete 0,15–0,25, heizen und haushalt 0,10, kleidung 0,10, saloon 0,15.
- zahlst du nicht, sinkt die meinung stark; nach 2 tagen kündigen leute.

### 9.4 besitz
jedes gebäude gehört dir, einem bewohner oder der stadt. ab „dorf“ eröffnen bewohner betriebe, wenn nachfrage besteht und du ein grundstück vergibst (verkauf oder pacht). sie führen eine eigene kasse und können pleitegehen.

so ist es gebaut (5.3):

- **grundstück** (9 × 8 m) im baumenü. es kostet nichts und wird nur abgesteckt. auf dem schild wählst du verpachten (0,20 $ je tag, geschätzt) oder verkaufen (10 $ einmal: mindestpreis für ein stadtgrundstück nach dem [gesetz vom 1. juli 1864](https://www.govinfo.gov/content/pkg/STATUTE-13/pdf/STATUTE-13-Pg343-2.pdf)). beide folgen dem preisindex.
- **gründung:** ab „dorf“ (41 leute, general store, sägemühle) meldet sich morgens ein freier bewohner, wenn es nachfrage gibt: ein betrieb fehlt, seine ware ist knapp, oder ein laden hat mehr als 20 esser. er nimmt das, was am meisten einbringt: sägemühle, schmiede, schreinerei, mühle, bäckerei oder general store.
- **startgeld:** material, lohn und pacht für den bau (vier teile am tag, ein besitzer allein) und 5 tage danach, zuerst aus seinem ersparten, den rest bringt er von daheim mit. (5.5: vorher nur 5 tage, das reichte nie bis zum fertigen haus.)
- **betrieb:** er bestellt nur so viel, wie für die durchgänge reicht, die sein lagerplatz für das größte teil zulässt (5.5), und kauft material und rohstoffe bei dir zum talpreis (aus lagern, betrieben und was am boden liegt, nie aus wagen oder händen), sonst für 125 % aus bozeman. er baut und arbeitet allein. jeden morgen verkauft er nach bozeman, zahlt die pacht und sich selbst einen tagelohn.
- **kaufen:** bei ihm kaufst du zum talpreis, deine leute in seinem laden mit 25 % aufschlag. sonst ist sein haus für dich und deine leute tabu.
- **pleite:** nach 5 tagen ohne pacht oder lohn gibt er auf; haus und bestand gehören dir. ebenso, wenn er wegzieht.
- abweichungen: der marktlohn bewegt sich nicht (du wolltest historische löhne), „gehört der stadt“ kommt erst mit den öffentlichen ausgaben (phase 7), lieferungen aus bozeman sind für betriebe sofort da.

### 9.5 stadtkasse
historisch (so gebaut in 5.6, wunsch „so wie sie in amerika zu der zeit waren“): die städte und territorien lebten von der **general property tax**, einer steuer auf alles besitzbare (häuser, land, vieh, geld und forderungen), meist 1–2 % im jahr bei oft nur teilweiser schätzung. dazu kamen **lizenzgebühren** für gewerbe und die **straßen-kopfsteuer** (poll tax) für männer von 21 bis 50, in montana etwa 2 $ im jahr, oft in arbeit abzugelten. eine einkommensteuer gab es nur auf bundesebene 1862–72 und wird nicht nachgebildet.

- einnahmen: vermögensteuer, gewerbelizenz, straßen-kopfsteuer, strafen, landverkauf.
- ausgaben: sheriff, lehrer, pflege öffentlicher bauten, wege, bahnanleihe.
- hohe steuern (über den damals üblichen) senken zuzug und meinung.

so ist es gebaut (5.6; 5.4 hatte moderne sätze je jahreszeit):

- **sätze gelten für ein jahr** (60 tage) und werden am ersten tag jeder jahreszeit zu einem viertel eingezogen. voreinstellung = damals üblich: vermögensteuer 1,5 %, gewerbelizenz 12 $, kopfsteuer 2 $. höchstwerte 4 %, 48 $, 6 $; stufen 0,5 %, 4 $, 0,50 $.
- **kasse:** die stadtkasse ist getrennt von deinem geld. als bürgermeister zahlst du keine steuern. ein rathaus gibt es noch nicht, deshalb stellst du die sätze in der übersicht („Stadtkasse“) ein.
- **vermögensteuer:** auf den bauwert der fertigen häuser in fremder hand, auf die kasse der betriebe in fremder hand und auf das ersparte der bewohner. damit kostet geld horten etwas.
- **lizenz** je betrieb in fremder hand, aus der betriebskasse. **kopfsteuer** je bewohner aus dem ersparten. wer weniger hat, zahlt, was er hat.
- **wirkung:** jede erhöhung kostet jeden bewohner meinung (−2 je prozentpunkt bzw. je stufe, aus 10.6). zufriedenheit und zuzug leiden erst, wenn ein satz über dem damals üblichen liegt; niedriger als üblich bringt keinen bonus. alle sätze am anschlag senken „einkommen“ in der zufriedenheit um 30 punkte (10.3).
- **ausgaben:** sheriff, lehrer, wege und bahnanleihe gibt es noch nicht. schon jetzt zahlt die stadtkasse auf wunsch (schalter) die löhne deiner leute, solange sie reicht, danach du.
- **alte spielstände:** sätze aus 5.4 stehen in den alten einheiten und werden nicht umgerechnet. im fenster „Stadtkasse“ einmal neu einstellen.

### 9.9 wachstum und betriebe (5.7)
beschlossen am 19.12. nach dem schnelllauf von 5.5 (schnelles wachstum bricht ein, betriebe gehen pleite). alle werte in `data/economy.json`:

- **zuzug** (`growth`): ab 6 bewohnern kommt nur jemand, wenn mindestens 70 % satt sind (`min_fed`), dein geld plus stadtkasse (plus kreditspielraum bei eingeschaltetem bank-schalter) drei tage lohn für alle samt dem neuen trägt (`wage_days`) und für drei tage essen im lager liegt (`food_days`). warum es gerade stockt, steht in der übersicht.
- **bank als puffer:** schalter „Kredit deckt Löhne bei leerer Kasse“ (standard aus, weil schulden zinsen kosten und nach 120 tagen gepfändet wird). dann leiht die bank bei leerer kasse und stadtkasse von selbst ein paar tage lohn, im rahmen der kreditgrenze, und nimmt überschuss jeden morgen zurück.
- **betriebe:** der gewinn rechnet mit dem ertrag eines ganzen tages (die preise fallen beim verkaufen) und dem echten einkauf (eingeführtes zu bozeman-preisen mit aufschlag). nötig sind: gewinn mindestens das 1,5-fache von lohn und pacht (`margin`), ein nicht zugeschütteter markt (`min_demand`), stämme und bretter für zwei arbeitstage vor ort (`supply_days`), die hälfte des startkapitals aus eigenem ersparten (`own_share`) und keine pleite des gleichen gewerbes in den letzten 30 tagen (`lockout_days`).
- **was das für die preise hieß:** in 5.7 lohnten sich zu den preisen von 1865 nur laden und sägemühle. mühle (−1,60 $ am tag), bäckerei (−4,35 $), schmiede (+1,68 $) und schreinerei (−2,40 $) machten verlust; das war auch der grund für die vielen pleiten in 5.5. die lösung steht in 9.10 (lohnarbeit).
- **export:** der bot fährt alle zwei tage und ab 25 $ ladung. den fuhrmann, der fahrten ohne dich macht, gibt es seit 5.8 (9.10).

### 9.10 lohnarbeit, ausgaben der bewohner, fuhrmann (5.8)
beschlossen am 19.12. nach dem bericht zu 5.7. leitlinie des spielers: **der historische fokus steht vor dem balancing.** werte in `data/buildings.json` (`toll`), `data/goods.json` (`habit`) und `data/economy.json` (`carter`).

**1. lohnarbeit statt ein- und verkauf.** im 19. jahrhundert arbeiteten müller, bäcker, schmiede und tischler überwiegend für kunden: man brachte sein getreide, sein eisen oder sein holz und zahlte mit einem anteil oder einem lohn. so stand es auch in den quellen:

- müller nahmen als mühlenabgabe ein achtel des getreides ([nebraska state historical society](https://usgennet.org/usa/ne/topic/resources/NSHS/EDLFT/edlft17.html)). eine kleine montana-mühle mahlte etwa ein dutzend bushel am tag (museumstafel, svcalt.mt.gov). im gallatin-tal gab es 1866 schon drei mühlen für etwa 20 000 bushel weizen der ernte von 1865 (bozeman magazine, „gallatin agricultural history“).
- der preisrahmen der goldlager: 1863 in bannack mehl 25 $ je 100 pfund, tagelohn 5 $ (arbeiter) und 6–8 $ (handwerker), bauholz 150–400 $ je 1000 brettfuß (sammlung der university of utah library, id 308856). mehlsäcke zu 98 pfund kosteten im winter 1864/65 in virginia city 22–26,50 $ (washington historical quarterly, „historic bread riot in virginia city“). weizen kostete in walla walla 5 $ je bushel (trexler, [„flour and wheat in the montana gold camps 1862–1870“](https://archive.org/details/cu31924013918218)).

so ist es gebaut: mühle, bäckerei, schmiede und schreinerei sind betriebe **auf anteil** (`toll`). der besitzer kauft nichts und verkauft nichts im eigenen namen: das material bringst du oder deine träger, es kostet den besitzer nichts, und aus dem fertigen behält er seinen anteil (verkauft in bozeman). den rest legt er für dich vor die tür.

| betrieb | anteil des besitzers | herkunft |
|---|---|---|
| mühle | 1/8 des mehls | belegt (siehe oben) |
| bäckerei | 30 % der brote | schätzung |
| schmiede | 37,5 % der nagelpakete | schätzung (viel arbeit, wenig material) |
| schreinerei | 20 % der möbel | schätzung |
| sägemühle, laden | – | kaufen und verkaufen selbst |

die sägemühle verkauft ihre bretter selbst (im tal und nach bozeman) und bleibt deshalb bei kauf und verkauf. die anteile sind so gewählt, dass jeder betrieb mindestens das anderthalbfache von lohn und pacht bringt (test `test_every_trade_pays_at_1865_prices`).

dazu zwei korrekturen an den rezepten: 10 kg mehl geben **13 brote zu 1 kg** (statt 8; schätzung nach der üblichen bäckerregel, dass aus mehl etwa ein drittel mehr brot wird). die ausbeute der mühle (in wirklichkeit etwa 72 %) haben wir **nicht** nachgebildet, weil es kein abfallprodukt (kleie, viehfutter) im spiel gibt; der müller bekommt sein achtel, das ist die abgabe.

**2. ausgaben der bewohner.** das gesparte floss bisher nicht zurück. jetzt gehen bewohner in den laden:

| ware | wann | preis | herkunft |
|---|---|---|---|
| kleidung | alle 45 tage ein satz | 7,00 $ | schätzung. arbeitskleidung war in den lagern sehr teuer ([old missoula, hell gate store](https://oldmissoula.com/?p=1863)), im osten viel billiger |
| whiskey | alle 5 tage eine flasche | 0,40 $ | schätzung. in den goldlagern kostete er 10–20 $ je gallone (hell gate store) |
| heizkohle | im winter alle 3 tage | 0,50 $ | wie die kohle im spiel |

die regeln: ein bewohner kauft nur, wenn nach dem kauf noch fünf tageslöhne bleiben (`spend_cushion_days`); der laden verkauft zum ladenpreis (besitzer: mit aufschlag, sonst in deine kasse, ledger „laden“). ist nichts da, kauft er nichts und wartet. träger füllen die regale aus deinen lagern (für zehn tage), ein privater ladenbesitzer bestellt selbst. der händler in bozeman führt kleidung und whiskey.

**3. der fuhrmann.** auftrag „fuhrmann nach bozeman“ (wie fällen oder tragen, auch als dauerauftrag). der bewohner geht zum wagen, handelt dort und fährt **zwei tage**; der wagen ist weg (nicht zu sehen, nicht im weg, nicht benutzbar). bei der rückkehr bekommt er zwei tageslöhne aus deiner kasse (`wage_factor` 1,0).

- verkauft wird nur, was du im wagenfenster zum verkauf markiert hast.
- gekauft wird, was fehlt: verpflegung für vier tage je esser, material für die betriebe (zwanzig einheiten), saatgut für die felder und waren für den laden (für zwanzig tage), nie mehr als 60 % der kasse für essen und nie unter sechs tageslöhne für alle.
- eine fahrt lohnt sich (`Carter.plan`), wenn die ladung 25 $ bringt, die leute hungern (essen für mindestens einen tag für alle), lange nichts gefahren wurde (20 tage) oder ein dringender einkauf mindestens 12,50 $ kostet, **und** ladung plus einkauf mindestens das doppelte seines lohns ausmachen. sonst fährt er nicht und der dauerauftrag ruht.
- du kannst den wagen selbst fahren, solange du auf ihm sitzt (der fuhrmann lässt ihn dann stehen). ist er unterwegs, kann niemand handeln.
- gespeichert werden die abwesenheit des fuhrmanns, die rückkehr und der wagenzustand.

**ergebnisse des schnelllaufs (19.12., bot `tools/schnelllauf.gd`, ehrgeizig, bank an):**

- **1200 tage mit den normalen zuzugsregeln, handwerke den bewohnern überlassen (`betriebe=privat`):** das dorf bleibt bei 6 bewohnern (die zuzugsbremse verlangt ein lohnpolster, das die bot-kasse nie erreicht). der laden bringt im ersten jahr 180 $ je 60 tage (die bewohner geben ihr erspartes aus), dann sinkt es auf etwa 8 $ je 60 tage, weil die löhne mangels verkäufen schrumpfen. keine gründungen (unter 41 bewohnern). das ersparte steht bei 270 $, es wächst nicht mehr.
- **mit freiem zuzug (`zuzug=frei`), gleiche einstellung:** 30 bewohner nach 119 tagen, 63 nach 239, 72 nach 299 (dann nur noch 11 % satt, weil die stadt schneller wächst als essen und löhne). der laden nimmt 110–175 $ je 60 tage ein, das ersparte bleibt trotz 63–72 bewohnern bei 170–200 $ (ohne ausgaben wuchs es mit 27 bewohnern in 239 tagen auf 560 $): die ausgaben der bewohner ziehen das geld wirklich zurück. betriebe: in 300 tagen vier gründungen (drei läden, eine schreinerei) und vier pleiten.
- **warum keine mühle, bäckerei, schmiede:** bei 72 bewohnern bringt die mühle 2,29 $ am tag (nötig 2,52 $, weil der lohn gestiegen ist), bäckerei, schmiede und schreinerei haben kein material im lager (mehl, roheisen, kohle, bretter müssten erst dort liegen).
- **fuhrmann im bot:** mit echtem fahrtlohn (zwei tageslöhne) und kleinen dörfern (unter etwa 15 bewohnern, wenig zu verkaufen) fährt der fuhrmann kaum und das dorf gerät in eine armutsfalle. er lohnt erst, wenn der wagen voll wird.

### 9.11 schneiderei, saloon, waffenschmiede, fuhrmann nach fracht (5.9)
beschlossen am 19.12. abends nach dem bericht zu 5.8. leitlinie bleibt: **der historische fokus steht vor dem balancing.** wo es keine belegte zahl gibt, steht „schätzung“. werte in `data/goods.json`, `data/buildings.json`, `data/jobs.json`, `data/economy.json` und in den konstanten von `sim/saloon.gd`.

**1. kleidung selbst herstellen (schneiderei).** auftrag des spielers: kleidung soll sich aus wolle oder aus eingeführter baumwolle herstellen lassen. die schneiderei ist ein betrieb auf anteil (`toll` 0,3, schätzung) mit zwei rezepten: 1 wolle → 1 satz kleidung oder 1 baumwolle → 1 satz kleidung (je 180 spielminuten, schätzung; die arbeitsschritte vom sortieren bis zum walken beschreibt [eine studie zur wollverarbeitung](https://core.ac.uk/download/232566044.pdf)). der fuhrmann kauft nur für das gewählte rezept ein.

| ware | preis je einheit | herkunft |
|---|---|---|
| wolle (5 kg) | 2,20 $ | schätzung: etwa 0,20 $ je pfund; eingeführte wolle kostete 1864 im ausland 15–20 cent je pfund (zolltarif-unterlagen). für 1865 in montana habe ich keinen preis gefunden |
| baumwolle (3 kg) | 5,30 $ | etwa 0,80 $ je pfund: der preis stieg im bürgerkrieg von rund 10 cent (1860) auf über 1,50 $ (1863/64) und blieb bis zum winter 1865 hoch ([mississippi historical society](https://mshistory.mdah.ms.gov), [wyohistory](https://www.wyohistory.org/node/2105)) |

wolle ist deshalb die erste wahl. schafe der bauern als wollquelle kommen mit phase 6. der händler führt wolle (12) und baumwolle (6).

**2. der saloon.** der spieler wollte einen ort, „wo sich leute nach der arbeit besaufen“. historisch gehörten saloons zu den ersten betrieben der lager; ein glas („bit“) kostete 12,5 cent, ein „two-bit“-getränk 25 cent ([mark twain project](https://marktwain.netlify.app/boomtown-saloons)); virginia city hatte auf dem höhepunkt rund hundert saloons. ein gesetz von 1866 verbot sonntags spiel- und tanzlokale, nicht den ausschank ([missoula current](https://missoulacurrent.com)).

so ist es gebaut (`sim/saloon.gd`, gebäude `saloon`, ein laden mit `pour: 15` gläsern je flasche):
- **abends** (im „feuer“-block, 19 bis 22 uhr; wer hingeht, bleibt bis 23 uhr) gehen die bewohner hin: werktags etwa 70 %, samstags 90 %; geselligkeit erhöht das (gesellig 1,4, fröhlich und großzügig 1,2), fromme (0,4), eigenbrötler (0,5) und sparsame (0,6) gehen seltener. wer nach abzug des polsters (fünf tageslöhne) kein glas mehr bezahlen kann, bleibt weg.
- **gläser:** werktags 1–5, sonntags 2–5, samstags 3–8 (schätzung). ein glas kostet ein bit, 0,13 $ (ab 1865 mit dem preisindex). der schnaps kommt aus den flaschen im regal des saloons; das geld geht an den wirt, sonst in deine kasse (`LEDGER_saloon`). der saloon verkauft keine flaschen zum mitnehmen, das bleibt beim general store.
- **kater:** ab 5 gläsern hat man am nächsten morgen einen kater und arbeitet 15 % langsamer (schätzung).
- **schlägereien:** nur wenn mindestens zwei sich betrunken haben. samstags kracht es mit 35 % je abend, sonst mit 3 %; jähzornige erhöhen es, gut ein sheriff (`law`, gibt es noch nicht) senkt es auf 30 %. beide verlieren 8 meinung und sind zwei tage lädiert (sitzen am lager).
- **schüsse, ganz selten:** nur wenn einer der beiden eine waffe hat (revolver oder gewehr gekauft). in 4 % der schlägereien fällt ein schuss; der getroffene liegt zehn tage, mit 20 % stirbt er und zieht nicht mehr mit. der schütze verliert 10 meinung. meldung im spiel.
- ein bewohner macht einen saloon auf, wenn mindestens 30 leute da sind (`min_eaters`) und der ausschank mehr als anderthalb tageslöhne plus pacht bringt (`Saloon.day_profit`).

**3. die waffenschmiede.** ein laden (auf wunsch des spielers „als shop, mit historischen preisen“) für revolver, gewehre und patronen; der general store führt sie nicht.

| ware | preis | wer kauft | herkunft |
|---|---|---|---|
| revolver | 14,50 $ | etwa die hälfte, einmal | belegt: der colt „1860 army“ kostete das heer 1865 14,50 $, zuvor bis 25 $ ([wikipedia](https://en.wikipedia.org/wiki/Colt_1860_Army), [college hill arsenal](https://collegehillarsenal.com)). im laden mit aufschlag (1,25), also etwa 18 $ |
| gewehr | 20,00 $ (seit 7.1a, vorher 25) | knapp ein drittel, einmal | belegt sind [rund 20 $](https://www.americanrifleman.org/articles/2014/3/28/henrys-classic-henry/) für das springfield modell 1861; vorher schätzung zwischen einem gebrauchten vorderlader (8 $) und einem repetierer (50 $) im [versandkatalog von 1872](https://www.washington.edu) |
| patronen (schachtel) | 0,50 $ | wer eine waffe hat, alle 30 tage | belegt: 50 cent je schachtel im katalog von 1872 |

wer kauft, steht fest je bewohner (`share`, aus der id berechnet) und hängt am geld: ein revolver wird nur gekauft, wenn danach noch das polster bleibt. munition kaufen nur leute mit waffe (`needs`). die waffenschmiede lohnt sich als betrieb ab 40 leuten (`min_eaters`; zusätzlich 3 $ je tag reparaturen, `service`, schätzung, damit sie in einem kleinen laden nicht vom handel allein leben muss). grafik ist ein platzhalter (die form der schmiede).

**4. fuhrmann nach fracht.** auftrag des spielers: bei kleinen dörfern soll er anders bezahlt werden, damit sich fahrten lohnen. neu: ein tageslohn (`base_days` 1,0) plus fracht je kilo (`freight` 0,012 $), festgelegt bei der abfahrt für alles, was er hin und her fährt (verkauft plus gekauft), bezahlt bei der rückkehr. die frachtrate folgt den heeressätzen von 1866: 1,38–1,79 $ je 100 pfund und 100 meilen ([kansas historical society](https://www.kansashistory.gov)), umgerechnet auf etwa 35 meilen nach bozeman (schätzung der strecke). eine fahrt lohnt sich ab 12 $ ladung (vorher 25 $) und weiterhin nur, wenn der wert mindestens das doppelte des fahrtlohns ausmacht. kleine dörfer zahlen damit für kleine ladungen weniger (20 bretter: etwa 3,40 $ statt 2,96 $ für jede fahrt, 5 bretter 1,96 $).

**5. testhilfe** „Dorf mit 45 Bewohnern“: ruft so viele echte bewohner, dass es 45 sind, jeder mit mindestens 30 $ erspartem, damit gleich gegründet werden kann (gründungsschwelle 41, siehe 9.9).

**ergebnisse des schnelllaufs (19.12., bot, freier zuzug, 300 tage, handwerke den bewohnern überlassen):** 46 bewohner nach 179 tagen, dann gründen sich saloon und waffenschmiede von selbst (der saloon ab 30 bewohnern, die waffenschmiede ab 40; je einer, nachdem anfangs mehrere gleichzeitig entstanden, bis `crowd` auf 60 und 120 gesetzt wurde). der saloon und die waffenschmiede stocken lange beim bau, weil dem bot-dorf der stein ausgeht (der saloon braucht 14, die waffenschmiede 20 stein), bis die besitzer pleite gehen (4 pleiten bis tag 239, wie schon bei den läden in 5.8; nur 20 % satt). das ist ein befund über die bot-wirtschaft, nicht über den saloon; die abendlichen besuche selbst sind in den tests belegt (`tests/test_saloon.gd`), im schnelllauf ist der saloon nie fertig geworden.

**saloon-simulation (19.12., `tools/saloon_lauf.gd`, 45 bewohner, saloon und waffenschmiede fertig, 28 wochen = 196 tage, echte regeln):** etwa 8 von 45 bewohnern (18 %) haben an einem tag einen kater, das kostet rund 3 % der arbeitsleistung des dorfes. der saloon nimmt im schnitt 12,2 $ am tag ein (gut 6 flaschen whiskey am tag, daher `PUB_BOTTLES` 0,14). in 28 wochen gab es 15 schlägereien, 7 davon samstags, die übrigen verteilt auf die werktage (sonntags 1); insgesamt 60 bewohner-tage lädiert. 22 von 45 trugen am ende einen revolver oder ein gewehr. schüsse: in diesem lauf keiner (erwartet etwa 0,6 in 15 schlägereien); sie sind also wirklich selten. ohne waffen im dorf läuft alles gleich, nur ohne schuss.

**offen / nicht gebaut:** schafe und wolle von den bauern (phase 6); sheriff und gesetz (`law`); spielhalle und tanz; die gestalt der drei gebäude (alle drei sind platzhalter aus laden und schmiede, saloon mit höherer vorderfront).

### 9.12 goldmine: seifengold zuerst (5.10)
beschlossen am 19.12. abends. auftrag des spielers: „die mine nur an einem festen ort gebaut werden kann und sie relativ groß und realistisch ist“ und „erst seifengold, dann stollen“. leitlinie bleibt: **der historische fokus steht vor dem balancing.** schätzungen sind als solche benannt; werte in `data/goods.json`, `data/jobs.json`, `data/buildings.json` und `sim/placer.gd`.

**historischer hintergrund (belegt).** in den goldfeldern von montana und idaho begann alles mit seifengold: kies im bachbett wird mit wasser durch eine schleuse (sluice box, mit querleisten) gewaschen, das schwere gold bleibt hängen ([virginia city, area history](https://prod-virginiacitymt.mt.gov)). in alder gulch reichten anfangs handwerkzeuge und schleusen ([westernmininghistory](https://westernmininghistory.com/towns/montana/virginia-city)); die reichsten stellen waren nach etwa fünf jahren erschöpft, danach arbeiteten vor allem chinesische bergleute die alten claims nach. insgesamt kamen aus alder gulch über 2,5 millionen unzen (1863 bis 1889). wasser ist die kraft des seifenbergmanns, seine kosten bestimmen den gewinn ([hittell, on gold mines and mining](https://www.gutenberg.org)). das rohgold („dust“) galt mit etwa 16 $ je unze im bezirk ([usgs](https://pubs.usgs.gov/ds/1004)), der handel rechnete 1866 mit 18 $ ([atlantic monthly](https://www.theatlantic.com)); die münzstätte zahlte 20,67 $ für reines gold. mit rocker und schleuse brachte ein mann 1862 in idaho rund 10 $ am tag, in british columbia mit handarbeit um 16 $ ([oregonnews](https://oregonnews.uoregon.edu)).

**so ist es gebaut:**
- **fester fundort** (`Terrain.gold_field()`, „Larkspur-Kies“): ein stück bachkies im norden der karte, radius 40 m, einziger fund im tal, 4 000 unzen (schätzung, eine kleine seifenlagerstätte). nur dort kann man die **goldwäsche** (`near: "gold"`, `PLACE_NEEDS_GOLD`) bauen. beim betreten des fundes erscheint ein hinweis; ein gelb-weißer pfahl und helle kiesflecken markieren ihn (platzhalter).
- **goldwäsche** (`goldwaesche`): ein großes werk, 24 × 12 m, 227 bauteile (147 bretter, 40 stämme, 24 steine, 16 nagelpakete): lange schleuse mit 44 querleisten auf stützen, wassergraben, zweite kurze rinne, schuppen, abraumhalde. die gestalt ist platzhalter. **fünf mann** arbeiten gemeinsam an einer schleuse (`crew`), jeder hat seinen platz (`station:<id>:<platz>`), alle schieben denselben fortschritt.
- **ertrag:** eine unze je 710 arbeitsminuten bei vollem ertrag; ein arbeitstag (390 minuten) bringt also rund 0,55 unzen je mann, etwa 9 $ bei 16,15 $ je unze, passend zu den belegten 8 bis 14 $ je mann und tag in den frühen claims (idaho 1862: 10 $). der ertragsfaktor (`Placer.factor`) ist **güte × jahreszeit × reichtum**: frühjahr 1,2 (schmelzwasser), sommer 0,8 (wasser wird knapp), herbst 1,0, **winter 0** (der boden ist gefroren, das werk ruht) – alles schätzungen nach den quellen; reichtum fällt linear von 1,0 auf 0,35, wenn der kies abgebaut wird. ist das gold weg, ruht das werk für immer.
- **goldstaub** (`goldstaub`, 1 unze = 31 g): 17,00 $ je unze, ein **fester preis** (`fixed`, folgt dem preisindex nicht, wie das echte geld in gold gemessen). der händler zahlt 95 % davon (`sell` 0,95) statt der üblichen 80 %; der markt ist tief (`depth` 400), hundert unzen drücken den preis kaum.
- das fenster des werks zeigt restgold, ertrag je mann und tag und den frost; der bestand im boden wird gespeichert (`gold_left`).

**ergebnis der simulation** (`tools/gold_lauf.gd`, fünf mann, fünf jahre, ausgang wird täglich geleert): 607 unzen in fünf jahren (frühjahr etwa 50, sommer 32, herbst 40 je jahr, winter 0), restgold 3 393, umsatz 7 946 $ (im schnitt 13,09 $ je unze, weil alles am ende auf einmal verkauft wurde und der preis fällt), lohn an die mannschaft 4 053 $, gewinn des spielers 3 893 $. rund 0,65 unzen je mann und werktag. eine mannschaft braucht für den fund etwa 30 jahre; mehrere werke nebeneinander (der fund fasst 4 bis 6) lassen ihn in etwa 6 bis 8 jahren auslaufen.

**lohn: historisch korrigiert (19.12., nachträglich, auf wunsch „es ist wichtig, dass es historisch akkurat ist“).** erste fassung: ein mann im gold brachte etwa 8,5 $ am tag, der tageslohn im spiel ist 1,48 $, also das sechsfache. die recherche zeigt: **der fehler lag beim lohn, nicht beim gold.** die 1,48 $ stammen aus der landesweiten reihe (nber über fred, siehe `data/economy.json`) und gelten für arbeiter im osten. im montana-goldfeld lag der lohn weit darüber:
- raymonds bericht an das finanzministerium (1870): „in montana 3 bis 7 $ je tag“, am gold creek (deer lodge county) 4 bis 6 $ ohne kost; chinesische arbeiter etwa die hälfte ([raymond 1870, auszug bei oldmissoula.com](https://oldmissoula.com/?p=15)).
- 1866 gründeten die bergleute in virginia city eine gewerkschaft: acht stunden, 4 $ am tag unter tage; die löhne gehörten zu den höchsten der us-industrie ([ebsco, historic virginia city](https://www.ebsco.com/research-starters/history/historic-virginia-city/)).
- in der ersten zeit in alder gulch (1863/64) bezahlten rund tausend claims bei löhnen von 10 bis 14 $ am tag einen guten gewinn ([accessgenealogy, montana towns 1862–1864](https://accessgenealogy.com/montana/montana-towns-and-pioneer-sketches-1862-1864.htm)); arme claims brachten nur 3 bis 4 $ ([ebsco](https://www.ebsco.com/research-starters/history/historic-virginia-city/)).
- zum vergleich der ertrag je mann: mindestens 8 $ am tag in den blue mountains 1864 ([lindgren 1901](https://www.oregon.gov/dogami/milo/archive/Pubs/Lindgren/Lindgren1901GoldBeltBlueMtns_Chp1_p560-573_OCR150dpi.pdf)).

umgesetzt: der **bergmannslohn** (`wage_factor.waschen` 2,7 in `data/economy.json`, `WorldState.wage_for`) beträgt 2,7 mal den tagelohn, also 4,00 $ im jahr 1865 (mitte der belegten spanne 3 bis 7 $, gleich dem gewerkschaftssatz von 1866) und folgt der lohnreihe mit. alle anderen aufträge bleiben beim tagelohn. das gespräch mit einem bewohner nennt den bergmannslohn. bei frost und leerem fund heuert niemand an (kein lohn für nichts), daueraufträge setzen im winter aus.
folge: ein reicher fund bringt etwa das 2,2-fache des lohns (9 $ gegen 4 $, passend zu den 10 bis 14 $ der besten claims, die im spiel nur der anfang des fundes erreicht), ein halb abgebauter etwa das 1,5-fache, ein fast leerer (3 $) trägt den lohn nicht mehr, wie in den ausgebeuteten claims. so ist es auch im spiel: der gewinn schmilzt, bis sich das werk nicht mehr lohnt.

grenzen der quellen: ob die löhne in greenbacks oder in staub gezahlt wurden, nennt die quelle nicht (im montana von 1865 war staub das übliche zahlungsmittel, daher der staubpreis von 17 $, siehe oben). dass der staub im spiel auf alle waren wirkt wie gold-dollar, ist eine vereinfachung. die regionale lohnhöhe für andere berufe in montana (landarbeiter im gallatin-tal) habe ich nicht belegen können, deshalb bleibt es für sie beim landesweiten tagelohn.

**offen / nicht gebaut:** stollen und pochwerk (erste mühle in idaho 1865 mit zwölf stampfern; kommt in der boomtown-stufe), schürfen und finden neuer fundorte, claims auf anteil, unfälle, wasserzins für den graben, chinesische arbeiter im späteren abbau, die gestalt der goldwäsche.

### 9.13 tutorial am spielanfang (5.11)
auftrag des spielers (19.12., 21:53): „wir brauchen ein tutorial am anfang des spiels“. auf rückfrage gewählt: **schritt für schritt im spiel**, **nur die ersten stunden**. das alte design (16.4) nannte „feuer → holz → hütte → brunnen → feld → erster gast, abschaltbar“; brunnen und feld sind nicht dabei, weil sie bretter und steine voraussetzen (säge, steinbruch) und über die ersten stunden hinausgehen.

so ist es gebaut (`sim/tutorial.gd`, `data/tutorial.json`, texte `TUT_*`):
- ein kasten oben rechts zeigt das aktuelle ziel („Tutorial · Schritt 3 von 14“) mit den **tasten, die du wirklich eingestellt hast** (`{build}`, `{use}` usw. werden aus der tastenbelegung gefüllt). beim erledigen erscheint kurz „Geschafft!“.
- 14 schritte: umsehen und gehen · joggen/sprinten · wagen öffnen · essen · baum fällen · stamm aufheben · lagerfeuer planen · feuer bauen · ansicht von oben · blockhütte planen · hütte bauen · schlafen · erster siedler (ansprechen) · abschluss (15 sekunden zu lesen).
- ein schritt ist erledigt, wenn alle zahlen seiner bedingung erreicht sind. die zahlen kommen aus dem spielzustand (gefällte bäume, stämme im inventar, baustellen und fertige gebäude, bewohner), aus der figur (gegangene meter, gedrehter winkel, gangart; sprünge von über 3 m zwischen zwei bildern zählen nicht, damit laden oder wagenfahrt nicht als gehen gilt) und aus ereignissen (wagen geöffnet, gegessen, geschlafen, gesprochen, ansicht von oben). erledigtes bleibt erledigt, und wer schon weiter ist, überspringt schritte von selbst.
- **abschaltbar:** einstellung „Tutorial einblenden“ (standard an). testhilfe „Tutorial von vorn“ startet neu und schaltet es wieder ein.
- **speichern:** der schritt und die zahlen stehen im spielstand. alte spielstände haben kein tutorial (sie sind ja schon gespielt).

**offen / nicht gebaut:** brunnen, feld, sägemühle, laden und handel als spätere tutorial-kapitel; pfeile oder leuchtende markierungen in der welt (der kasten sagt nur, was zu tun ist); sprache außer deutsch.

### 9.14 wild und jagd (6.4)
auftrag des spielers: phase 6, teil 4 zuerst („6.4 wild und jagd“). leitlinie wie immer: **historischer fokus vor balancing**; schätzungen sind benannt. werte in `data/wildlife.json`, `data/goods.json`, `sim/wildlife.gd`.

**historischer hintergrund (belegt).**
- das tal war wildreich: wapiti, hirsch und gabelbock hatten ihre dichte im winter „in den niederen hügeln und angrenzenden tälern“ ([utah, historische wildbestände](https://collections.lib.utah.edu/details?id=1142521)); die wapiti-herde der gallatin war für siedler des 19. jahrhunderts eine wichtige nahrungsquelle ([explore big sky](https://www.explorebigsky.com/what-happened-to-the-porcupine-elk-herd/1858)). hirsch- und wapitifelle dienten in montana sogar als zahlungsmittel ([pbs, montanas wildtiere](https://www.pbs.org/video/part-1-the-depletion-of-montanas-wildlife-xvrys4)).
- **bison gab es im gallatin-tal 1865 nicht mehr:** schon 1806 erzählte sacagawea clark, die shoshonen hätten sie dort ausgerottet ([schullery und whittlesey, bison im greater yellowstone](https://corpora.tika.apache.org/base/docs/govdocs1/366/366148.pdf)). deshalb steht kein bison im spiel; die tabelle in abschnitt 13 nannte ihn „selten“, das ist hier überholt.
- **ausbeute** (heutige messungen, übertragen; die tiere waren dieselben arten): ein wapiti hat im durchschnitt über alle altersklassen 328 lb ausgenommen, daraus 164 lb (74 kg) entbeintes fleisch, ein altes bullentier bis 437 lb ausgenommen ([universität wyoming b-594r](https://www.wyoextension.org/agpubs/pubs/B-594R.pdf)); ein maultierhirsch hat ausgenommen 114 lb (bock) und 93 lb (geiß), davon 48 % entbeint ([b-589r](https://www.wyoextension.org/agpubs/pubs/B-589R.pdf)); ein gabelbock hat ausgenommen 77 lb und liefert im schnitt 44 lb küchenfertige stücke ([b-565r](https://www.wyoextension.org/agpubs/pubs/B-565R.pdf)).
- **vermehrung:** bei wapiti machen jungtiere im herbst rund 19 bis 20 % der herde aus, daraus ein möglicher zuwachs von 16 bis 25 % im jahr ([nps, fauna of the national parks 8](https://www.nps.gov/parkhistory/online_books/fauna8/fauna3.htm)).
- **preise:** der leitfaden für auswanderer nennt im dezember 1863 in den camps um virginia city „frische steaks“ zu 15 bis 25 cent das pfund, mehl 25 $ je 100 lb, tagelohn 5 $ ([immigrants’ and settlers’ guide, 1863](https://collections.lib.utah.edu/details?id=308856)); 1865 kosteten kartoffeln 10 cent das pfund, mehl 24 $ je 100 lb ([brief von cornelius hedges, helena, 13.9.1865](https://mths.mt.gov/education/Textbook/Chapter6/Ch06-2_Hedges.pdf)).

**so ist es gebaut:**
- **drei arten** (`data/wildlife.json`): wapiti (sommer am hang, im winter im tal), maultierhirsch (waldrand, ganzjährig am hang), gabelbock (prärie im tal, am schnellsten). ausbeute in einheiten zu 10 kg: **wapiti 7 fleisch** (74 kg), **maultierhirsch 2** (22 kg), **gabelbock 2** (20 kg), jeweils **1 haut** (ein tier, eine haut; die erste tabelle nannte 2/1/1 haut und 10/4/3 fleisch, das waren schätzungen und ist durch die messungen oben ersetzt). frischfleisch hält zwei tage (im winter sechs), die haut acht.
- **bestand** (`Wildlife.stock`): eine zahl je art für das ganze gebiet, nicht je sichtbarem tier: wapiti 240 (grenze 400), maultierhirsch 120 (200), gabelbock 150 (250). sichtbar ist nur eine stichprobe in der nähe der figur (18, 6 und 10 tiere in herden von 6, 2 und 5), fehlende tiere kommen am nächsten tag aus dem bestand nach, weit weg vom spieler. **die bestandszahlen sind spielwerte ohne quelle**: für das gallatin-tal 1865 gibt es keine zählung, belegt ist nur „reichlich“ und die rate der wapiti.
- **vermehrung:** einmal im jahr, am ersten sommertag: `geburten = bestand × rate × (1 − bestand / grenze)`, der bruchteil wird ins nächste jahr mitgeführt. rate wapiti 20 % (mitte der belegten 16 bis 25 %), maultierhirsch und gabelbock 25 % (**schätzung**, keine quelle). unter zwei tieren gibt es keine jungen: ein einzelnes tier stirbt aus, ein leergeschossenes gebiet bleibt leer (design: „überjagung leert das gebiet“).
- **verhalten** (`Wildlife.update`): eine herde weidet, wird aufmerksam (entfernung kleiner als `alert` × lärmfaktor), flieht (kleiner als `flee` × lärmfaktor oder ein schuss im umkreis von 250 m) und beruhigt sich nach 20 sekunden. die scheuabstände (wapiti 90/45 m, maultierhirsch 60/30, gabelbock 120/70) und die fluchtgeschwindigkeiten (11, 10, 16 m/s) sind **schätzungen**. der lärmfaktor folgt der gangart: ducken 0,5, stehen 0,6, arbeiten 0,8, gehen 1,0, joggen 1,6, sprinten 2,4. wer anschleichen will, geht oder duckt sich; wer joggt, vertreibt die herde weit vorher.
- **schuss** (`state.fire`, taste F): braucht ein gewehr im inventar; eine packung patronen (1 kg, 0,50 $) reicht für 20 schuss; nachladen 2 s (**seit 7.1a historisch: 20 s, siehe 9.28**). der schuss ist ein strahl mit normal verteilter streuung von 0,08° (**schätzung**: trifft auf 280 m etwa jeden zweiten schuss, auf 100 m fast immer), reichweite 350 m; ein treffer tötet, einen angeschossenen fliehenden gibt es nicht. start: gewehr und 10 packungen auf dem wagen.
- **kadaver:** liegt, wo das tier fiel. aufbrechen und abziehen mit der arbeitstaste dauert je art (wapiti 90 min, maultierhirsch 40, gabelbock 35; **schätzung**), danach liegen fleisch und haut am boden, wie beim baumfällen. ein nicht aufgebrochener kadaver verdirbt nach einem tag (im winter nach drei).
- **wert:** frischfleisch 1,80 $ je 10 kg, haut 0,70 $ (beide folgen dem preisindex; der händler zahlt 80 %). ein wapiti bringt 7 × 1,44 $ + 0,56 $ ≈ 10,6 $, mehr als sieben tagelöhne zu 1,48 $; ein hirsch oder gabelbock etwa 3,4 $. man kann frischfleisch auch selbst essen (60 punkte je einheit, 12 NE).
- die anzeige ist platzhalter (kästen); die tiere laufen mit der herde, gucken in laufrichtung.

**grenze der quellen und des modells:**
- **alle preise im spiel sind landesweit.** die camps in montana zahlten für frisches fleisch das zwei- bis dreifache (15 bis 25 cent das pfund, im spiel 8 cent), ebenso für mehl. das ist nicht nur beim wild so, sondern beim ganzen preisbild (fracht von 15 bis 25 cent das pfund fehlt); es zu beheben, bräuchte einen regionalen aufschlag für alle importwaren. das habe ich nicht gebaut.
- die messwerte für die ausbeute sind von heutigen tieren (wyoming); die der damaligen tiere kenne ich nicht.
- hirsch und gabelbock: weder für den bestand noch für die rate habe ich zahlen für 1865 gefunden.

**ergebnis der simulation** (`tools/wild_lauf.gd`, 20 jahre, der jäger erlegt je jahr die angegebene zahl): ohne jagd wächst der bestand binnen 20 jahren zur grenze (wapiti 396 von 400, hirsch 200, gabelbock 249). **bis zu 12 wapiti je jahr** (dazu 6 hirsche und 6 gabelböcke) hält er sich auf hohem stand (wapiti nach 20 jahren 317, bei 1 080 kg fleisch im jahr); **bei 20 wapiti je jahr** (der höchste dauerertrag, `rate × grenze / 4`) pendelt er um 230 (1 800 kg fleisch im jahr); **bei 40 je jahr** sind nach rund 10 jahren die wapiti weg und nach 20 jahren auch hirsch und gabelbock (die 20 erlegten hirsche und böcke je jahr liegen über ihrem dauerertrag von 12 und 16). ein einzelner jäger (bis etwa 4 tiere im jahr, 360 kg) richtet nichts an, eine große kolonne leerschießt das tal – so wie in montana ab den 1870ern. die werte sind eine rechnung der regeln, kein ergebnis aus echten daten.

**offen / nicht gebaut:** raubtiere (wolf, bär, puma) und bison (kommen, falls überhaupt, mit der viehzucht 6.5; bison nur in der prärie östlich); jagdauftrag für bewohner (jäger bringen fleisch ins lager); gerberei (haut zu leder, später in der dorf-stufe); trocknen und räuchern (trockenfleisch); fährten und wind; wildschaden an feldern; die gestalt der tiere (platzhalter); eine große karte, auf der das wild wirklich im raum verteilt ist (6.1; jetzt lebt es im 300-m-fenster des tals).

### 9.6 bank (ab boomtown)
einlagen 4 % je jahr, kredite 10–18 % nach ruf, höchstens 50 % deines vermögens. 2 jahre ohne zahlung: pfändung.

so ist es gebaut (5.4):

- **bank:** neues gebäude aus stein, holz und nägeln (platzhalter für ziegel und glas, die es noch nicht gibt). sobald eine fertig steht, kannst du dort einlegen und leihen. die stufe „boomtown“ gibt es noch nicht (saloon, sheriff, arzt fehlen), deshalb prüft nur das gebäude.
- **einlagen:** 4 % im jahr (60 spieltage), täglich gutgeschrieben, jederzeit abhebbar.
- **kredit:** zinssatz bei der aufnahme 10 % (alle bewohner +100 meinung) bis 18 % (−100). höchstens so viel, dass die schulden die hälfte deines reinvermögens bleiben (geld + einlage + bauwert deiner häuser − schulden). die zinsen laufen täglich auf die schuld auf.
- **pfändung:** 100 tage ohne rückzahlung kommt eine mahnung, nach 120 tagen nimmt die bank deine einlage und dein geld bis zur schuld. der rest bleibt als schuld, neue kredite sind gesperrt, bis sie beglichen ist.

### 9.7 wann scheitert die stadt
kein bewohner mehr ausser dir, oder stadtkasse und dein geld sind leer und 4 tage in folge geht die hälfte der bewohner. du bekommst 2 tage vorher eine klare warnung.

---

### 9.8 preisstand und quellen
alle preise und die miete gelten für 1865 und werden je spieljahr mit dem amerikanischen verbraucherpreisindex umgerechnet: 1865 = 46, 1878 = 29, 1895–1901 = 25, 1905 = 27. der tagelohn hat eine eigene reihe: er fiel viel weniger als die preise (1865: 1,48 $, 1880: 1,32 $, 1896: 1,43 $, 1905: 1,76 $). beides steht in `data/economy.json`. das geld in der kasse und das ersparte bleiben, wie sie sind.

| wert | grundlage |
|---|---|
| preisindex | [federal reserve bank of minneapolis](https://www.minneapolisfed.org/about-us/monetary-policy/inflation-calculator/consumer-price-index-1800-) |
| tagelohn 1865–1880 | tagelohn eines arbeiters in den usa ([nber über fred, a08140](https://fred.stlouisfed.org/data/A08140USA052NNBR)) |
| tagelohn 1881–1905 | wert von 1880, fortgeschrieben mit dem index der wochenlöhne über alle branchen ([nber über fred, a0861a](https://fred.stlouisfed.org/data/A0861AUSA324NNBR)). eine näherung |
| brett 0,85 | bauholz in den goldlagern: 125 $ je 1000 brettfuß ([montana historical society](https://mths.mt.gov/education/Textbook/Chapter12/Ch12-1_Holter.pdf)) |
| mehl 2,20, gemüse 1,10 | gallatin-tal um 1867: mehl 10 cent, kartoffeln 5 cent je pfund ([quelle](https://sites.rootsweb.com/~mtygf/county/supplytrainsmith.htm)) |
| nagelpaket 0,50 | montana post, november 1866: 22–25 $ je 100 pfund ([quelle](https://www.loc.gov/resource/sn83025293/1866-11-03/ed-1/?sp=8&st=text)) |
| saatgut 3,00 | saatweizen 1866: 9 $ je bushel ([quelle](https://montanagenealogy.com/gallatin/first_flour_mill.htm)) |
| grundstück 10 $ | [gesetz vom 1. juli 1864](https://www.govinfo.gov/content/pkg/STATUTE-13/pdf/STATUTE-13-Pg343-2.pdf): mindestpreis für stadtgrundstücke auf staatsland |
| steuern: general property tax 1,5 % | die allgemeine vermögensteuer auf alle arten von besitz (haus, land, vieh, geld) war von den 1840ern bis 1930 ein kern der steuern der bundesstaaten und gemeinden ([eh.net](https://eh.net/encyclopedia/history-of-property-taxes-in-the-united-states/), [nber w31080](https://www.nber.org/papers/w31080)). die art ist belegt, **der satz von 1,5 % ist eine schätzung** |
| steuern: kopfsteuer 2 $ | straßen-kopfsteuer in montana, 2 $ für männer von 21 bis 50, zahlbar in arbeit (stadtbericht einer montana-stadt). die höhe für 1865 ist nicht belegt, also eine schätzung |
| steuern: lizenz 12 $ | montana-territorium hatte in den 1860ern ein gewerbelizenzgesetz (montana post). die höhe ist eine schätzung, **die genauen sätze von 1865 wurden nicht gefunden** |
| pacht 0,20 $ je tag | schätzung, keine quelle gefunden |
| möbel 7,00 | schätzung: mehr als 6 bretter und 1 nagelpaket einbringen |
| alle übrigen | schätzung im verhältnis dazu, so dass sich die betriebe lohnen |

folgen: die sägemühle ist mit dem historischen bretterpreis mit abstand das einträglichste. 125 $ waren ein preis aus der goldgräberzeit; im spiel sinkt er nur mit dem allgemeinen preisstand. weil die löhne weniger fallen als die preise, werden arbeiter mit den jahren im verhältnis teurer (1896 knapp 80 % mehr als 1865).

---

### 9.15 ausrüstung: leiste, inventar, gewehr (6.4b)

**ausrüstung in plätzen.** werkzeuge (axt, hammer, säge, schaufel, spitzhacke) und ein getragenes gewehr liegen in plätzen: eine schnellleiste mit 9 plätzen unten im bild und ein rucksack mit 18 plätzen im inventar (`sim/loadout.gd`). der gewählte platz der leiste ist, was die figur in der hand hält. waren liegen seit 6.4c ebenfalls in plätzen (9.16).

**werkzeug in der hand.** eine arbeit geht nur mit dem passenden werkzeug in der hand: fällen axt, sägen säge, steine spitzhacke, pflügen und pflegen schaufel, bauen hammer. liegt das werkzeug im rucksack oder ist ein anderes gewählt, sagt eine meldung, was man nehmen muss. aufbrechen, tragen, ernten und reden gehen mit leerer hand. der verschleiß bleibt je werkzeugart (`state.tools`), die leiste zeigt ihn als balken.

**bedienung.** zahlentasten 1–9 und mausrad wählen den platz (beim bauplatzieren dreht das mausrad weiter den plan). im inventar (`i`) zieht man gegenstände mit der maus auf einen anderen platz; ein belegter platz tauscht. neue gegenstände landen auf dem ersten freien platz der leiste. ein gewehr, das nicht mehr getragen wird, verschwindet aus seinem platz. die belegung steht im spielstand; alte stände bekommen die grundordnung (axt, hammer, säge, schaufel, spitzhacke auf 1–5, das gewehr auf dem nächsten freien platz).

**gewehr.** das modell (`world/rifle_model.gd`) ist ein perkussionsgewehr (drei laufbänder) nach dem vorbild der gewehrmusketen der 1860er (springfield modell 1861: holzschaft, stahlläufe mit bändern, hinten eine kimme mit zwei backen, vorn ein schmales korn; längen und gewicht passen: gut 1,4 m, 4 kg). holz und stahl haben erzeugte texturen (`world/gun_textures.gd`, keine dateien). linke maustaste schießt, rechte maustaste hält an und zielt: das blickfeld wird 1,8-fach enger, das gewehr rückt vor das auge, und kimme und korn stehen genau im bildmittelpunkt (die spitze des korns liegt auf der visierlinie durch die kerbe; `tests/test_rifle_model.gd` prüft das, und dass nichts die linie verdeckt). beim zielen: nur gehen, 55 % tempo, kein fadenkreuz, ein leichtes zittern (atem; bei erschöpfung 2,5-fach, in der hocke halb so viel). der schuss geht genau dort entlang, wohin das bild zeigt.

**treffsicherheit (spielwerte, keine messwerte).** ruhig über kimme und korn gezielt streut der schuss mit 0,08°; aus der hüfte mit dem 15-fachen (1,2°); in bewegung mehr (+50 % je m/s), erschöpft ×1,8, in der hocke ×0,7. in der simulation trifft man ein wapiti auf 100 m gezielt fast immer, aus der hüfte nur selten, auf 15 m auch aus der hüfte fast immer (`tests/test_wildlife.gd`). historisch: die leaf-visiere der gewehrmusketen waren auf 100, 300 und 500 yards (91, 274, 457 m) gestellt; das spiel hat nur ein festes visier auf rund 100 m und keine entfernungsstellung (nicht nachgebildet).

quellen: [springfield modell 1861 (wikipedia)](https://en.wikipedia.org/wiki/Springfield_Model_1861) für klappvisier, lauflänge, gewicht; [nps: waffen im shenandoah-tal](https://www.nps.gov/articles/000/civil-war-weapons-in-the-shenandoah-valley.htm) für laufbänder und visier.

nicht gebaut: messer zum aufbrechen (das gewehr bleibt beim aufbrechen in der hand), revolver in der hand, nachladen von hand mit animation und patronen im lauf, entfernungsstellung am visier, kugelfall.

### 9.16 waren in plätzen und kisten (6.4c)

**jede ware liegt in plätzen.** die 27 plätze der figur (9 leiste + 18 rucksack) halten die 5 werkzeuge (immer, fest eingerechnet) und die waren. ein platz ist ein *stapel*; wie viele stück darauf passen, steht je ware in `data/goods.json` (`stack`: zum beispiel brett 10, nagelpaket 20, verpflegung 20, stein 4, stamm 2, gewehr 2, goldstaub 100). ohne angabe gilt die tragegrenze (`max`). ein stamm bleibt eine last auf der schulter (`shoulder`), sie belegt einen platz.

**plätze und gewicht zusammen.** eine ware wandert nur an den körper, wenn beides stimmt: noch ein platz frei (oder im letzten stapel noch luft) und die 30 kg am körper nicht überschritten. beim lager wird die grenze des behälters in kilo genommen. das gewicht gilt weiter nach den bisherigen werten, die plätze kommen dazu. die rechnung ist reine rechnung auf den zahlen (`Storage.stacks`, `free_slots`); die anordnung (`Storage.layout`, `sim/slots.gd`) ist nur eine ansicht und wird bei jedem zugriff aus den zahlen abgeglichen. was neu ankommt, geht auf den ersten freien platz; was ganz weg ist, macht seinen platz frei.

**kiste.** neues gebäude `kiste` (1,4 × 1,0 m): 6 bretter und 1 nagelpaket, 30 minuten bauzeit, 18 plätze, 150 kg. sie ist ein eigener behälter (`site.chest`), nicht das lager (`site.storage`): träger, fuhrmann, händler und bewohner kennen sie nicht und holen nichts heraus oder hinein; sie zählt auch nicht zum dorfvorrat. waren in kisten verderben wie überall, die übersicht zeigt sie unter "Kisten".

**lagerplätze.** der planwagen hat 63 plätze, der vorratsschuppen 72 (neben dem gewicht von 1000 und 2000 kg). laden, saloon und waffenschmiede behalten die liste mit knöpfen ("nehmen", "einlagern", annahme für träger). die anordnung der plätze von kisten, wagen und schuppen steht im spielstand; alte stände ordnen sich beim laden neu.

**bedienung.** lagerfenster (e an kiste, wagen oder schuppen) zeigen oben das lager, darunter rucksack und leiste. einen stapel zieht man mit der maus auf einen platz in der anderen reihe (er landet dort, wenn der platz frei ist, sonst auf dem ersten freien); innerhalb einer reihe tauscht man. doppelklick schickt den stapel auf den ersten freien platz der anderen seite. werkzeuge bleiben bei der figur. mengen stehen unten rechts im platz, die waren sind farbige kästchen mit den ersten buchstaben des namens (platzhalter). die leiste zeigt mengen mit, eine ware kann man anwählen (leere hand).

**nicht gebaut:** kisten zum mitnehmen, schlösser, kisten im keller, abgleich der leiste beim wagen, waren direkt aus der leiste essen, händler und träger an kisten, werkzeuge in kisten, trennen von stapeln (halbe stapel ziehen).

### 9.17 viehzucht (6.5a)

**koppel.** neues gebäude `koppel` (64 × 64 m, zaun aus 16 pfosten und 24 zaunriegeln: 16 stämme, 24 bretter, 240 minuten bauzeit) mit 16 weideplätzen (ein rind belegt 1, ein schaf 0,2). es ist ein betrieb wie die mühle: du kannst darin selbst arbeiten, bewohner anheuern (auftrag "Vieh hüten") oder ein bewohner gründet sich selbst einen hof darauf. die herde steht in `site.herd`, die regeln in `sim/livestock.gd`, die werte in `data/livestock.json`.

**tiere.** rinder und schafe. kauf beim händler zu 20 $ (rind) und 4 $ (schaf) im jahr 1865 (folgt dem preisindex), verkauf zu 85 %. das fenster der koppel (`e`) zeigt weide, bestand, wolle, heu und die knöpfe zum kaufen und verkaufen; mehr tiere als platz gibt es nicht.

**jahreslauf.**
- *wolle:* wächst täglich nach bis zur jahresmenge (0,44 einheiten à 5 kg je schaf, das sind 2,2 kg je vlies); ab einer einheit kann man scheren (45 minuten).
- *nachwuchs* mitten im frühling (tag 8 der jahreszeit): rind 0,4 kälber, schaf 0,5 lämmer je tier. restbrüche werden mitgezählt.
- *herbst:* ist die weide überbesetzt, verhungert der überschuss anteilig.
- *winter:* die tiere fressen heu aus dem lager des betriebs (rind 30 einheiten à 20 kg über den winter = 600 kg, schaf 1,25). ohne heu gehen 3 % der herde verloren, mit heu 0,5 %. in einem harten winter (jeder zehnte, zufällig, spielwert) 50 % ohne und 3 % mit heu.
- *schlachten:* rind 150 minuten, 15 einheiten frischfleisch und 1 haut; schaf 40 minuten, 2 einheiten und 1 haut. bei dir bleiben mindestens 2 rinder und 4 schafe stehen (zucht).
- *heu machen:* 240 minuten, 12 einheiten, nur im sommer und herbst.

**bauern.** ab 45 essern in der stadt (nach dem dorf) kann ein bewohner ein koppel gründen. sein startkapital enthält die herde (8 rinder, 36 schafe, rund 304 $ im jahr 1865), sie steht auf der weide, sobald das haus fertig ist. er hält den bestand und verkauft nur den zuwachs (wolle, fleisch, haut); kein auftrag schlachtet unter den startbestand. das heu bleibt auf dem hof (weder er noch ein träger verkauft es), und er macht nicht mehr heu, als er für den winter und einen puffer von einem halben mal braucht. der gewinn je tag für die gründung ist der jahreserlös der startherde geteilt durch 60 tage.

**spielwerte und belege.** rinder kamen mit den ersten siedlern nach westmontana: johnny grant hielt seit den 1850ern rinder im deer-lodge-tal, der goldrausch ab 1862 ließ das geschäft aufblühen, die erste herde aus texas kam 1866 ([montana historical society, kapitel 8](https://mhs.mt.gov/education/Textbook/Chapter8/chapter8.pdf); [nps, grant-kohrs ranch](https://www.nps.gov/grko/historyculture/people.htm)). schafe: pater de smet brachte 1847 welche ins bitterroot-tal, die schafzucht wuchs ab 1869 mit einer herde von 1500 aus oregon im beaverhead-tal ([digital public library, montana sheep](https://dp.la/exhibitions/industries-settled-montana/ranching/sheep)). das spiel lässt schafe 1865 trotzdem zu, weil siedler einzelne mitbrachten. der harte winter 1886/87 beendete die offene weide: wyoming verlor im schnitt 75 % der rinder ([nps, mason-lovell ranch](https://www.nps.gov/bica/historyculture/mason-lovell-ranch-part-two-a-cruel-winter-to-the-end-of-an-era.htm)), nelson story aus bozeman über 66 %, am yellowstone bis 95 % ([universität montana](https://www.umt.edu/this-is-montana/columns/stories/the_legendary_winter_or_1886-1887.php)); danach legten die züchter heuvorräte an ([nps, der winter 1886](https://www.nps.gov/grko/historyculture/winter.htm)). die 50 % im spiel sind eine mittlere zahl für einen harten winter ohne heu. die milden winter (3 % verlust), heubedarf (etwa ½ bis ¾ tonne je rind, ein vierzigstel tonne je schaf), 5,1 lb wolle je vlies (volkszählung 1889) sind aus früheren recherchen übernommen; preise, geburtenraten, ausbeuten und weideplätze sind schätzungen. die weide ist stark verdichtet (in wirklichkeit braucht ein rind hektar).

**korrektur (24.12.).** in der ersten fassung ging ein bauer im dritten jahr pleite. gründe: frisches fleisch galt als alt und verdarb vor dem verkauf (fehler im verderb, betraf alle lager, die leer und wieder gefüllt wurden), und der bauer schlachtete ohne rücksicht auf markt und weide. jetzt zählt ware in einem geleerten lager als frisch, und der bauer schlachtet das nächste tier erst, wenn das letzte verkauft ist und höchstens 4 einheiten fleisch auf dem markt liegen; ist die weide im sommer zu voll, schlachtet er trotzdem. `tools/bauer_lauf.gd` (`jahre=25`): 146 $ umsatz im ersten jahr, der hof hält 18 jahre und schließt 1883, weil die preise stärker fallen als der lohn.

**lauf.** `tools/vieh_lauf.gd` (`jahre=20 heu=1 rinder=8 schafe=36`) spielt ein koppel über 20 jahre durch: bestand bleibt bei 8 und 36, verluste um ein tier im jahr, erlös etwa 110 $ im ersten jahr, fallend auf etwa 70 $, weil der markt ohne nachfrage der bewohner zuläuft. ohne heu (`heu=0`) verliert die herde in den milden wintern ein bis zwei tiere im jahr; der harte winter 1865/66 (der zufall wählt ihn im lauf) halbiert sie, nach zwei jahren ist sie wieder voll.

**nicht gebaut:** raubtiere (6.5b: wolf, puma, bär, mit zaun, hund und jagd), dürre (gebaut in 6.3b), seuchen (gebaut in 6.5d, siehe 9.27), milch und butter, pferde und schweine, zucht nach rassen, verkauf von zuchttieren an bewohner, zaun mit tor und eigene hirten- oder hundefiguren.

### 9.18 raubtiere (6.5b)

**arten.** wolf (rudel zu 4), puma, grizzlybär. bestand für das ganze gebiet (start 30, 6, 10), vermehrung einmal im jahr im sommer wie beim wild; ausgerottet bleibt ausgerottet. regeln in `sim/predators.gd`, werte in `data/predators.json`.

**nachts an der koppel.** beim tageswechsel wird je koppel mit tieren und je raubtier einmal gewürfelt, höchstens ein angriff je nacht. wölfe reißen 1 bis 3 schafe oder ein rind, puma und bär ein tier; im winter kommen die wölfe öfter, bären schlafen. danach streift das rudel zwei tage in 55 bis 75 m abstand um die koppel. was im schlaf geschah, steht in der meldung beim aufwachen.

**schutz (faktor auf die gefahr, multipliziert).** hütehund 0,4 (5 $, knopf im koppel-fenster), nachtpferch 0,3 (neues gebäude neben der koppel, 8 stämme und 16 bretter; die herde geht zwischen 20 und 6 uhr hinein), hirte 0,5 (auftrag "vieh hüten"; er bleibt auch bei der herde, wenn sonst nichts zu tun ist). bauern haben hund und passen selbst auf. erlegst du ein raubtier in der nähe, ist an der koppel 15 tage ruhe.

**für dich.** wölfe fliehen immer. puma (7 m) und bär (12 m) greifen an, wenn du sie aus der nähe überraschst, und ein angeschossener bär greift an; er braucht zwei treffer. ein angriff kostet 25 (puma) oder 45 (bär) gesundheit, danach lassen sie ab. gesundheit null heißt wie bisher: am nächsten morgen beim wagen aufwachen.

**fell und prämie.** abziehen gibt das fell (wolf 2,50 $, puma 3 $, bär 8 $; der bär auch 4 einheiten fleisch). die prämie wird beim abziehen gezahlt: 1883 bis 1886 wolf 1 $, puma und bär 8 $; dann nichts; ab 1899 wieder.

**belegt.** wölfe waren in den 1860ern im neuen territorium zahlreich; 1883 kam die prämie von 1 $ je wolfsfell, bis ende 1884 wurde für 5540 wölfe, 568 bären und 146 pumas gezahlt, 1887 wurde sie gestrichen, 1899 wieder eingeführt, 1905 gab es 10 $ je wolf ([montana history revealed](https://mthistoryrevealed.blogspot.com/2017/07/extra-montana-newspapers-stories-1864.html)). acht dollar für bär und puma: [outside bozeman](https://www.outsidebozeman.com/fall-2011/kitty-killers). wolfsfell 2,50 $ in fort benton 1873: [hungry horse news](https://hungryhorsenews.com/news/2017/may/17/when-wolves-were-250-10). hirten, hunde und nachtpferche schützen schafe, das empfiehlt montana heute noch gegen grizzlys ([montana department of livestock](https://liv.mt.gov/)).

**spielwerte (kein beleg).** bestände, angriffsraten, schutzfaktoren, schaden, hundepreis, puma- und bärenfell, prämien 1899 bis 1904 und die sätze für puma und bär ab 1899. die prämie zahlte eigentlich eine amtsstelle gegen vorlage des fells, das ist vereinfacht. gift (strychnin) haben die wolfsjäger viel benutzt; es ist bewusst nicht nachgebaut.

**lauf.** `tools/raubtier_lauf.gd` (100 jahre, 8 rinder und 36 schafe), verluste je jahr:

| schutz | rinder | schafe |
|---|---|---|
| keiner | 1,2 | 4,8 |
| hund | 0,5 | 1,9 |
| hirte | 0,5 | 2,7 |
| pferch | 0,3 | 1,6 |
| hund und hirte | 0,3 | 0,9 |
| alle drei | 0,1 | 0,3 |

ein bauer hält mit raubtieren im lauf 10 statt 18 jahre durch (`tools/bauer_lauf.gd`).

**nicht gebaut:** raubtiere, die wild jagen; angriffe am tag oder vor deinen augen; fährten und köder; jäger unter den bewohnern; kojoten; ein tor an koppel und pferch; tote hunde.

### 9.19 pferd und reiten (6.2)

**dein pferd** gehört zur startausrüstung und steht am anfang neben dem planwagen; ältere spielstände bekommen es beim laden. regeln in `sim/horse.gd`, werte in `data/horse.json`, reiten in `main.gd`, modell (platzhalter mit bewegten beinen) in `world/horse_body.gd`.

**reiten.** aufsitzen mit `e`, nicht mit einem stamm auf der schulter. tempo und ausdauer nach 5.7; umschalt halten ist trab, zweimal drücken und halten galopp, wie zu fuß. a und d lenken, im galopp werden die bögen weit; die maus sieht sich frei um. es beschleunigt mit 3 und bremst mit 6 m/s². durchs wasser geht es nur im schritt, an hängen steiler als 42° bleibt es stehen. absitzen geht erst unter 2,5 m/s. wild hört ein pferd so weit wie einen menschen in der gleichen gangart.

**ausdauer** hat einen eigenen balken über dem deinen. trab und galopp kosten mehr bei steigung (30 % steigung: das 1,9-fache), voller last (+0,25) und wenig vertrauen (faktor 1,3 bei 0, 1,0 bei 60, 0,8 bei 100). hungrig hat es nur die halbe ausdauer.

**vertrauen** beginnt bei 50. striegeln (linke maustaste, 10 minuten, einmal am tag) +4, füttern aus der hand (einmal am tag) +2, bis zur erschöpfung reiten −3, ein hungriger wintertag −3. ab 30 kommt es auf den pfiff (`h`, bis 150 m, um hindernisse herum). darunter hört es nicht und geht bei einem schuss im umkreis von 60 m durch.

**futter.** frühling bis herbst weidet es. im winter frisst es 1 heu (20 kg) am tag aus den satteltaschen oder von deiner koppel im umkreis von 80 m, auch wenn dort vieh davon lebt. es stirbt nicht.

**satteltaschen:** 40 kg, 9 plätze, `h` am pferd oder im sattel. waren verderben darin wie überall.

**belegt.** in der us-kavallerie war der schritt die übliche gangart, ein tagesmarsch 15 bis 20 meilen, und der galopp richtete pferde schnell zugrunde ([true west magazine](https://truewestmagazine.com/?p=95636)); deshalb ist der galopp kurz und der schritt die gangart für lange wege. die volle ration der armee war 14 pfund heu und 12 pfund korn am tag ([history nebraska](https://history.nebraska.gov/blog/armys-achilles-heel-civil-war-plains-campaigns-1864-65)). ein wintertag im spiel steht für rund sechs echte tage, 1 heu sind also etwa 3,3 kg am tag, rund die hälfte der heuration; den rest scharrt sich das pferd frei (annahme).

**spielwerte (kein beleg):** vertrauen, zuschläge, wendigkeit, entfernungen.

**nicht gebaut:** weitere pferde, pferdehandel und zucht, tod und verletzung des pferds, raubtiere am pferd, schießen vom sattel, springen, hufbeschlag, stall, reitende bewohner, die fähigkeit reiten.

### 9.20 das große tal (6.1a: erkunden)

**aufbau.** die erste karte (300 × 300 m) ist jetzt die mitte eines tals von 15 × 15 km. in der mitte hat sich keine höhe, kein baum und kein fels geändert (`tests/test_terrain.gd` vergleicht mit den alten werten), spielstände gehen weiter. norden ist -z.

**gelände** (`world/terrain.gd`) ist eine formel, keine datei: der bach hat sich in eine ebene eingeschnitten, darüber liegt offene, leicht wellige prärie mit einzelnen hainen; ab etwa 3 bis 4 km steigen im westen und osten bergketten auf (bis 1700 m über dem bach, hangwald, baumgrenze, schnee). im süden schließen berge das tal bis auf den bach, im norden ist es offen (weg nach bozeman). das wasser liegt überall gleich hoch, der bach hat also kein gefälle (vereinfachung).

**besondere orte** (entdecken gibt eine meldung und wird gespeichert, für karte und schnellreise in 6.6): canyon im südwesten (begehbare sohle, steile wände), verlassener stollen im nordwesten (platzhalter, zugenagelt), flusswiesen im süden, hangwald im osten, talausgang im norden.

**nachladen in kacheln.** landschaft: ein baum aus quadraten mit je 32 × 32 feldern, nah 64 m (2 m fein), fern bis 8 km groß (`world/land_tiles.gd`); alte quadrate verschwinden erst, wenn alle neuen darüber da sind. nahe umgebung: zellen von 64 m mit festem boden (1 m fein, mindestens 100 m weit), bäumen, steinen und gras (`world/land_near.gd`); ferner wald als einfache kegel bis 1900 m. gerechnet wird in nebenläufen (`world/jobs.gd`), eingebaut höchstens 1 ms je bild und art. fehlt einmal boden, wird er sofort gerechnet.

**mitwandernder nullpunkt.** entfernt sich die figur mehr als 1000 m vom nullpunkt der darstellung, rückt der knoten `World` um ein vielfaches von 512 m nach. `position` unter `World` bleibt die weltkoordinate, davon merken `sim/` und spielstände nichts. regel für neuen code: für orte `position` nehmen; treffer von strahlen sind global und müssen mit `to_local` umgerechnet werden.

**gemessen** (`tools/tal_lauf.gd`, zwei rechenkerne, ohne grafikkarte): galopp über zweimal 800 m kostet den hauptlauf im mittel 0,05 ms je bild, 99,9 % der bilder unter 1,3 ms, längstes 3,2 ms; boden fehlte nie; erstes laden gut 2 s. die übertragung an die grafikkarte ist nicht enthalten.

**arbeiten draußen:** siehe 9.21.

**nicht belegt:** das tal ist erfunden; höhen, wald und lage der orte sind spielwerte nach der art der gegend um bozeman.

### 9.21 draußen leben (6.1b)

**was du überall kannst:** bäume fällen, steine brechen, bauen, jagen, mit dem planwagen fahren. es gelten dieselben regeln, zeiten und mengen wie in der mitte.

**bäume und felsen** draußen stehen in keiner liste, sie kommen aus der geländeformel. jeder hat einen schlüssel "zelle_x:zelle_z:nummer"; der spielstand merkt sich nur gefällte (`WorldState.wild_felled`) und angebrochene (`wild_rock_taken`). gefällte wachsen in 60 tagen nach, auch der ferne wald zeigt die lücke. wer die formeln in `LandNear.trees_in` oder `stones_in` ändert, verschiebt diese schlüssel in alten spielständen.

**bewohner bleiben in der mitte** (290 × 290 m), weil ihre wegsuche dort endet. was draußen steht oder liegt, gehört nur dir (`WorldState.near_sites`): niemand baut mit, wohnt, arbeitet oder holt dort etwas, der inhalt zählt nicht zum vorrat des dorfs. grundstücke für bewohner gibt es nur in der mitte. beim ersten bauplatz draußen sagt das eine meldung.

**planwagen.** fährt überall, bergauf bis 27°. verlässt er die mitte, kommen träger, fuhrmann und händler nicht mehr an ihn; der händler wartet am alten lagerplatz. nach bozeman kannst du von überall fahren.

**wild.** der bestand gilt fürs ganze tal. sichtbar sind wie bisher höchstens 34 tiere, sie folgen dir: neue herden tauchen in 170 bis 420 m auf, passend zum gelände (gabelböcke im offenen land, hirsche an hang und wald, wapiti im winter unten). was weiter als 700 m weg ist, geht im bestand auf. nach einem schuss kommt an derselben stelle kein ersatz, erst am nächsten tag oder 400 m weiter. raubtiere streifen dort, wo du bist.

**nicht gebaut:** siedlungen von bewohnern außerhalb der mitte, wege und straßen, wege der träger zu fernen lagern, eigene tierarten je landschaft, fische.

### 9.22 boden und berge mit texturen

**sorten:** gras, dürres gras, waldboden, bachkies, geröll, fels, schnee. je sorte ein farbbild und ein reliefbild (1024 × 1024, nahtlos, `assets/ground/`). entscheidung vom 24.12.2026: alles fotos (cc0, ambientcg, gepackt mit `tools/boden_fotos.py`, quellen in `assets.md`), nur der waldboden bleibt gemalt (`tools/boden_texturen.py`).

**was wo liegt** sagt `LandPaint.cover` je eckpunkt: tönung des grases und gewichte für waldboden, fels, schnee, kies und steinigen hang. fels ab etwa 40° neigung und über der baumgrenze, davor ein streifen geröll, schnee ab etwa 930 m über dem bach, kies am ufer.

**der shader** (`world/ground_material.gd`, ein material für mitte und tal) zeichnet an jedem punkt nur die zwei stärksten sorten; das höhere liegt oben, steine schauen also aus dem gras. steile wände bekommen das bild von der seite. fels und schnee haben drei größen (8, 64, 256 m) und behalten ihr muster bis zum horizont, der rest wird ab 60 m langsam glatt. vom bild zählt nur die abweichung von seinem mittel, die farbe kommt aus `LandPaint`.

**regel:** jede kachelgröße muss 512 m glatt teilen, sonst springt das muster, wenn der nullpunkt nachrückt (`tests/test_ground.gd` prüft das).

**bilder tauschen:** gleiche namen, gleiche größe, relief mit normale in r und g, höhe in b. dann neu importieren und `assets.md` ändern.

**einstellung** "Texturen auf Boden und Bergen": aus = nur farben wie vorher.

**seit 6.3a:** schneedecke und nasser boden (9.23).

**nicht gebaut:** ausgetretene wege, texturen auf bäumen, felsblöcken, gebäuden, wagen und tieren.

### 9.23 wetter (6.3a)

**klima.** monatswerte von bozeman 1991 bis 2020 ([climate-zone.com](https://www.climate-zone.com/climate/us/bozeman/), nach noaa) in `data/weather.json`: höchst- und tiefstwert, anteil nasser und trüber tage. fünf spieltage sind ein monat, das jahr beginnt im märz. durchgehende messreihen aus dem tal für 1865 bis 1905 haben wir nicht gefunden; der winter 1886/87 ist als harter winter fest eingetragen ([outside bozeman](https://www.outsidebozeman.com/winter-2001-2002/little-bit-everything): schneestürme im wechsel mit chinook, schwere viehverluste). schwankungen, dauer der wechsel und alle wirkungen sind spielwerte.

**arten:** klar, bewölkt, regen, gewitter, schneefall, schneesturm, nebel, chinook (warmer westwind im winterhalbjahr). wechsel alle 3 bis 8 stunden, niederschlag nur aus wolken, bis 1 °c als schnee. gewitter mai bis september nachmittags. ein eigener zufall je spiel, gespeichert; schlaf, reise und zeitsprünge werden stunde für stunde nachgerechnet.

**gemessen über 41 jahre** (`tools/wetter_lauf.gd`): nasse tage je monat höchstens zehn punkte neben dem klima, je jahreszeit höchstens sechs; im üblichen winter meist 16 cm schnee, höchstens rund 1 m; im harten meist 48 cm; −30 bis 35 °c; etwa alle zwei jahre ein schneesturm.

| was | wirkung |
|---|---|
| wind und regen | fühlen sich kälter an (−8 grad im sturm, −5 im regen), daraus rechnet die wärme (5.1); unter einem dach zählt nur die lufttemperatur, am feuer wird man warm |
| schnee | ab 8 cm langsamer, ab 60 cm zu fuß −45 %, wagen −60 %; das pferd ab 20 cm, höchstens −40 % |
| schlamm | bis −20 %; gefrorener boden trägt |
| tauwetter | 0,15 cm je stunde und grad über 1 °c, macht den boden nass |
| bach | friert in kalten wochen zu (nur zu sehen, trinken geht weiter) |
| sicht | nebel und schneesturm nehmen sie |

**aufbau.** `sim/weather.gd` rechnet, `world/weather_view.gd` zeigt niederschlag und blitze, `world/sky.gd` malt himmel und wolken. schneedecke, nässe und eis sind globale shaderwerte (`snow_cover`, `ground_wet`, `creek_ice`), die boden, bäume, gras und bach lesen.

**wirkung auf das dorf:** siehe 9.24.

**nicht gebaut:** warme kleidung für dich; schnee auf dächern, wagen und felsblöcken; spuren im schnee; donner und wind als ton (es gibt noch keinen ton).

### 9.24 das wetter wirkt auf das dorf (6.3b)

gerechnet wird einmal am tag aus dem tagebuch des wetters (`Weather.yesterday`), in `sim/hardship.gd`.

**felder.** jedes gesäte feld hat eine feuchte (0 bis 1): regen füllt sie, sonne und wärme zehren. unter 0,25 zählt der tag als dürretag und kostet 10 % der ernte, höchstens 50 % (8.3). hagel kostet 30 %, er kommt mit jedem 25. gewitter. **bewässern:** felder bis 45 m vom bach lassen sich vom bach her wässern (60 minuten, schaufel); wer den auftrag "Feldarbeit" hat, macht es von selbst. beleg: das territorium montana hat die bewässerung am [12. januar 1865 per gesetz](https://www.law.cornell.edu/supremecourt/text/87/670) geregelt, zugunsten derer, die am wasser land haben. der graben selbst wird nicht gezeigt.

**heizen.** jedes bewohnte haus verbrennt stämme aus lagern, ausgängen und vom boden der mitte: 0,5 am mittleren wintertag (−4 °c), bis 1,6 bei strengem frost, ab 5 °c nichts; ein zelt braucht das 1,4-fache, wer heizkohle gekauft hat, drei tage lang die hälfte. über den winter sind das je hütte 7 bis 9 stämme. zum vergleich: [ein bericht der armee von 1884](https://historicaltidbits.blogspot.com/2016/10/cords-of-wood.html) nennt fünf klafter für das haus eines offiziers in dakota, offene kamine verbrauchten ein vielfaches. fehlt holz, ist das haus kalt: zufriedenheit mit dem wohnen −30, nach drei kalten tagen zwei tage krank. niemand stirbt. die übersicht nennt den tagesbedarf.

**schneesturm.** alle bleiben im haus, der lohn läuft weiter. auf offener weide sterben 5 % der schafe und 1,5 % der rinder; mit hirte oder besitzer zwei fünftel davon, im pferch ein fünftel.

**wege und arbeit.** bewohner gehen im schnee und schlamm so viel langsamer wie du (9.23). arbeit im freien: regen −15 %, unter −10 °c −20 %, tiefer schnee bis −20 %.

**fahrten nach bozeman:** im schneesturm oder über 50 cm schnee keine (auch kein händler), über 15 cm oder bei hochwasser drei tage statt zwei.

**bach.** er steigt durch regen und schmelzwasser, am stärksten im mai und juni, wenn die berge tauen; etwa jedes vierte jahr tritt er bis 12 m weit über die ufer. hochwasser nimmt liegende waren und die saat mit, die goldwäsche ruht (auch bei eis). gebäude nehmen noch keinen schaden, weil es noch keinen verfall gibt (7.4).

**läufe mit und ohne wetter.** `tools/schnelllauf.gd` (180 tage, 7 leute, `wetter=aus` zum vergleich): gleich viele leute, niemand friert, solange einer fällt, kasse im selben bereich. `tools/bauer_lauf.gd`: ein hof hält 7 bis 8 jahre statt 10.

**spielwerte:** alle prozente, schwellen und die häufigkeit von hagel und hochwasser. **nicht gebaut:** schäden an gebäuden, feuer bei dürre (6.5), heuschrecken, krankheiten außer der erkältung, figur im hochwasser, wetter im gespräch über zwei sätze hinaus.

### 9.25 karte und schnellreise (6.6)

**karte** (taste `m`, das spiel steht). gezeichnet wie um 1865: tusche auf papier, berge als bergschraffen, von hand laviert. vorbild ist die art der karte, die w. w. de lacy für das [erste parlament des territoriums montana](https://www.loc.gov/resource/g4251h.ct001859/) zeichnete (gedruckt 1865); auf den karten des landamts sind berge [mit schraffen dargestellt](https://www.archives.gov/publications/finding-aids/maps/mt.html). die zeichnung entsteht aus dem gelände des spiels: `tools/karte_hoehen.gd`, dann `tools/karte_malen.py`. **wer `world/terrain.gd` ändert, muss die karte neu malen**, ein test merkt es (`assets/map/proben.json`).

**erkunden.** am anfang ist nur die talmitte gezeichnet. was du auf 900 m gesehen hast, kommt dazu (`sim/survey.gd`, raster aus 60 × 60 feldern zu 250 m, im spielstand). alte spielstände kennen die talmitte und die entdeckten orte.

**auf der karte:** du (roter pfeil), pferd, siedlung, wagen (wenn er draußen steht), entdeckte orte, eigene häuser draußen, grundrisse aller gebäude. mausrad zoomt bis 12-fach, ziehen verschiebt.

**schnellreise** (`sim/journey.gd`) zu entdeckten orten, zur siedlung, zum wagen und zu eigenen fertigen häusern mit betten.
- *dauer:* wie in 4.1, 15 km zu pferd im trab mit pausen in 68 minuten echter zeit, zu fuß in 93; dazu ein fünftel umweg, schnee und schlamm nach 9.23.
- *pferd:* kommt mit, wenn du im sattel sitzt oder es höchstens 150 m entfernt ist und dir vertraut (ab 30). sonst gehst du zu fuß und es bleibt stehen.
- *unterwegs:* 6 bis 22 uhr wird gereist, nachts gelagert (das letzte stück unter zwei stunden geht man auch im dunkeln). hunger, durst, müdigkeit, kälte, das dorf und das wetter laufen weiter. gegessen wird aus händen und satteltaschen, getrunken am bach. nach der ankunft wird automatisch gespeichert.
- *geht nicht:* im schneesturm, mit einem raubtier in 80 m, mit einem stamm auf der schulter, vom wagen aus, mit gesundheit unter 30.
- *abbruch:* bricht unterwegs ein schneesturm los oder sinkt die gesundheit unter 30, stehst du dort, wo du gerade bist.

**nicht gebaut:** eigene notizen auf der karte, karten kaufen, reise mit dem planwagen, begegnungen unterwegs, namen für berge und bäche außer dem larkspur creek.

### 9.26 verfall, ausbessern und feuer (6.5c)

**historisch:** feuer war die größte gefahr der holzstädte. helena hatte ([angabe der stadt](https://www.helenamt.gov/)) schon 1865 eine erste feuerwehr mit eimerkette und leitern und brannte trotzdem bis 1874 immer wieder, begünstigt durch [dicht stehende holzhäuser und wind](https://historicmt.org/items/show/704). in den hütten der goldgräber stand ein löscheimer in reichweite. deshalb zählen hier abstand, wasser und wind; geräte (leiterwagen, spritze) kommen erst in den späteren stufen.

**verfall** (`sim/upkeep.gd`). zustand 0–100. je tag −0,07 für holz und −0,03 für stein (nach anteil), nach einem tag mit mindestens 6 stunden schneesturm oder mit hagel zusätzlich 0 bis −2. zelt, feuerstelle, karren, kiste, feld und grundstück altern nicht.
- unter 50: der betrieb arbeitet 20 % langsamer, wohnen −10.
- unter 20: keine betten, kein betrieb. der lagerinhalt bleibt erreichbar.
- 0: das gebäude stürzt ein; 30 % des materials und der ganze inhalt liegen am boden.

**ausbessern:** hammer in die hand, baustoff (der häufigste des gebäudes) in die hände, linke maustaste. ein stück bringt 200 geteilt durch die anzahl der teile, der volle zustand kostet also das halbe material. bewohner: auftrag "Gebäude ausbessern" für alles unter 85, auch als dauerauftrag. besitzer bessern ihren betrieb unter 50 selbst aus. die übersicht nennt, was fehlt.

**feuer** (`sim/blaze.gd`). die werte stehen als konstanten im kopf der datei.
- *ausbruch* je gebäude mit dach und tag: 0,02 %, schmiede, bäckerei, saloon 0,08 %; wenn geheizt wird ×2, bei trockenheit (4 tage ohne regen, tagesmittel über 18 °c) ×3; stein bis ×0,3. höher als in 7.4 geplant, sonst erlebt man in vierzig jahren kaum einen brand. das ist eine schätzung für das spiel, keine statistik.
- *bemerkt* wird ein brand am tag nach etwa 15 minuten, nachts nach etwa 28. du siehst flammen und rauch schon vorher.
- *löschen:* bei alarm lassen alle gesunden bewohner alles stehen, auch nachts. ein helfer hilft voll, wenn brunnen oder bach nah sind, ab etwa 70 m kaum noch. höchstens 20 haben platz. regen und schnee helfen.
- *du:* am brunnen oder bach `e` füllt den eimer, am brennenden haus `e` löscht. wer mitlöscht, steigt bei allen in der meinung (bis +20). schlafen geht nicht, solange es brennt; ein alarm weckt dich.
- *überspringen:* 15 % je stunde bei vollem brand auf gebäude mit dach bis 8 m abstand (wand zu wand), mit wind bis doppelt, bei regen ×0,3.
- *abgebrannt:* haus und inhalt sind weg, ein privater betrieb endet. wer dort wohnt, ist mit 30 % für zehn tage verletzt. niemand stirbt.

**gemessen** (`tools/feuer_lauf.gd`, je 20 brände in neun hütten): ein kleines lager mit vier leuten 25 m vom bach verliert die hütte ohne dich immer, mit einem eimer von dir alle zwölf minuten rettet ihr sie in 15 von 20 fällen; allein schaffst du es mit einem eimer alle sechs minuten. ein dorf mit 16 leuten und brunnen rettet sie in 17 (hütten 16 m auseinander) bis 20 von 20 fällen (dicht am brunnen) und behält 10 bis 18 punkte schaden. ohne wasser geht bei wind das ganze dichte viertel verloren (im mittel fünf, höchstens neun von neun häusern), bei 16 m abstand nur das eine.

**nicht gebaut:** personen aus dem feuer retten, präriefeuer und brandschneisen, feuerwehr mit leiterwagen und spritze, feuerglocke mit ton, ruine als sichtbarer rest, verkohltes holz, sichtbare eimer in den händen der helfer.

### 9.27 viehseuchen (6.5d)

**historisch.** die [volkszählung von 1880, band 3](https://www2.census.gov/library/publications/decennial/1880/vol-03-agriculture/1880v3-26.pdf) nennt für montana genau zwei krankheiten, die zählen: *rauschbrand* (blackleg) als einzige ernste rinderkrankheit, drei bis fünf jahre oder länger verbreitet und 1880 fast abgeklungen, und *räude* (scab) bei schafen, jedes jahr neu eingeschleppt mit herden, die ins territorium getrieben wurden. gebadet wurde nach der schur. deshalb gibt es im spiel genau diese zwei, kein texasfieber und keine maul- und klauenseuche.
- räudebad: tabak und schwefel, zweimal im abstand von [zehn bis zwanzig tagen](https://nzetc.victoria.ac.nz/tm/scholarly/tei-Stout29-t13-body-d9-d3.html), weil das erste bad die eier nicht tötet.
- rauschbrand: verluste von [10 bis 20 % der jungrinder](https://www.ksre.k-state.edu/historicpublications/pubs/STB010.pdf) vor der impfung, vor allem im frühling und herbst. [ab 1897](https://mocat.library.unt.edu/catalog/31-ch266) warb das landwirtschaftsministerium für die impfung; 1902 verteilte montana [30 295 dosen umsonst](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9328262/).
- 1883 gründeten sich die [wollzüchter montanas](https://mtsheep.org/about-us/), die räude war eines ihrer hauptthemen. das spiel setzt kontrolle und quarantäne auf dieses jahr; das genaue datum des gesetzes habe ich nicht gefunden.

**räude** (`herd.scab`, anteil der befallenen schafe):
- kommt mit gekauften schafen (0,8 % je tier), mit durchziehenden herden im frühling und sommer (3 % je jahr, ab 1869 12 %) und von einer koppel bis 150 m entfernt. ab 1883 nur ein drittel davon.
- breitet sich über ein halbes jahr in der herde aus. sichtbar ab 12 %: meldung, kahle stellen an den schafen, zeile im fenster der koppel.
- folgen bei vollem befall: 70 % weniger wolle, 40 % weniger lämmer, etwa jedes vierte schaf stirbt im jahr, im winter doppelt so schnell. verkauf zum halben preis, ab 1883 gar nicht.
- auftrag "Schafe baden": ein paket räudebad (1 $, aus bozeman, vom händler) reicht für 20 schafe. das zweite bad muss 2 bis 4 spieltage nach dem ersten kommen (ein spieltag sind sechs echte), sonst zählt es wieder als erstes. danach 10 tage schutz. vorbeugend baden geht auch.

**rauschbrand:** nur im frühling und herbst, 8 % je koppel und jahr, von 1875 bis 1880 30 %. es trifft 10 bis 25 % der jungen tiere, meist ein rind. die krankheit ist nicht heilbar.
- der kadaver muss weg: auftrag "Kadaver verbrennen", ein stamm. bleibt er liegen, stirbt mit 20 % je tag ein weiteres rind, und ab dem zweiten tag ist die weide drei jahre lang verseucht (doppeltes risiko).
- ab 1897 auftrag "Rinder impfen", kostenlos, hält ein jahr.

**bauern** erledigen das nebenbei und zahlen räudebad und holz aus ihrer kasse.

**gemessen** (`tools/seuchen_lauf.gd`, 20 läufe über 41 jahre, 8 rinder und 36 schafe): ohne pflege fällt die wolle von 23 auf 10 einheiten im jahr, und je zehn jahre sterben 38 bis 115 schafe. mit pflege kostet die räude 0,4 pakete im jahr und kein schaf. an rauschbrand sterben mit pflege je zehn jahre ein bis zwei rinder, ohne 2 bis 12 und am meisten von 1875 bis 1880. ein bauer hält damit 6 bis 7 jahre durch (vorher 7).

**spielwerte:** alle prozente je koppel, das tempo der ansteckung, der preis des räudebads. **nicht gebaut:** krankheiten der bewohner (kommen mit arzt und brunnen), pferdekrankheiten, giftpflanzen, tierarzt und inspektor als figuren, ein sichtbares badebecken, fleisch kranker tiere.

### 9.28 waffen in der hand (7.1a)

phase 7.1 ist geteilt: 7.1a waffen, wirkung und rückmeldung; 7.1b wunden bei menschen und der arzt.

**historisch.** ein soldat schaffte mit dem vorderlader höchstens [drei schuss in der minute](https://www.henryusa.com/firearm/the-original-henry-rifle). das henry-gewehr hatte 16 schuss und wurde 1864 in [fort benton, montana](https://www.rarewinchesters.com/articles/art_gun_voices.shtml) verkauft; es kostete [42 $, das springfield modell 1861 rund 20 $](https://www.americanrifleman.org/articles/2014/3/28/henrys-classic-henry/). der colt 1860 war auf [50 bis 75 yards](https://en.wikipedia.org/wiki/Colt_Army_Model_1860) wirksam. den colt mit metallpatronen gibt es ab 1873, anfangs für [17,50 $](https://americanhandgunner.com/?p=56929). deshalb lädt das startgewehr jetzt 20 statt 2 sekunden.

| waffe | im handel | preis | schuss | laden | zwischen zwei schüssen | volle wirkung / reichweite | schaden |
|---|---|---|---|---|---|---|---|
| gewehr (vorderlader) | 1865 | 20 $ | 1 | 20 s | – | 350 / 350 m | 60 |
| revolver (colt 1860) | 1865 | 14,50 $ | 6 | 10 s je kammer | 0,6 s | 60 / 150 m | 35 |
| repetiergewehr (henry) | 1865 | 42 $ | 16 | 1,5 s je patrone | 1,2 s | 150 / 280 m | 45 |
| patronenrevolver (colt 1873) | 1873 | 17 $ (geld von 1873) | 6 | 2,5 s je patrone | 0,6 s | 60 / 150 m | 40 |

werte in `data/weapons.json`, regeln in `sim/gun.gd` und `state.load_round`/`state.fire`. hinter der vollen wirkung fällt der schaden bis auf 40 %.
- **laden** mit `r` oder von selbst, wenn die waffe leer ist: stück für stück, im stehen oder gehen. rennen, zielen und arbeiten halten es an, ein schuss bricht es ab. ist mindestens ein schuss geladen, kann man immer schießen. unten rechts neben der leiste steht, was geladen und was noch in der tasche ist.
- **tiere** haben gesundheit: wapiti 55, hirsch 40, gabelbock und wolf 35, puma 45, bär 100. mit dem revolver braucht ein wapiti also zwei treffer. angeschossene tiere fliehen, bär und puma greifen an.
- **hindernisse:** kugeln bleiben an häusern, bäumen, felsen und im gelände stecken (vorher gingen sie durch alles hindurch).
- **rückmeldung:** kreuz in der bildmitte (weiß getroffen, rot tot), entfernung, pulverrauch, mündungsblitz, staub oder splitter am einschlag.
- **zielscheibe:** ein stamm, drei bretter. ring 1 bis 10, die löcher bleiben zu sehen, `e` klebt sie zu und zeigt vorher den schnitt.
- **menschen:** steht ein bewohner in der schusslinie, wird nicht geschossen. das ist eine vorläufige sperre, bis es wunden (7.1b) und gesetz (7.2) gibt.

**gemessen** (`tools/schiess_lauf.gd`, ruhig gezielt auf ein wapiti): gewehr 98 % auf 200 m, henry 99 % auf 100 m und 85 % auf 200 m, revolver 99 % auf 25 m, 95 % auf 50 m, 73 % auf 100 m. aus der hüfte trifft jede waffe auf 10 m fast immer, auf 50 m etwa jeden zweiten bis dritten schuss.

**spielwerte:** ladezeit je kammer und je patrone, schaden, streuung, reichweiten, gesundheit der tiere. **vereinfacht:** eine sorte patronen für alle waffen (in wirklichkeit papierpatronen mit zündhütchen, randfeuer- und zentralfeuerpatronen). **nicht gebaut:** töne, ladebewegung mit den händen, ladehemmung, schießen vom pferd, winchester 1866 und 1873, schrotflinte, holster. die waffenschmiede führt weiter nur revolver, gewehr und patronen; henry und colt 1873 kauft man in bozeman.

## 10. bewohner

### 10.1 person
name, alter, herkunft, sprache, beruf, wohnung, arbeitsplatz, 2 eigenschaften (aus 16, z. b. fleissig, gesellig, sparsam, jähzornig, fromm, neugierig), fähigkeiten, geld, besitz, beziehungen, meinung über dich, lebensgeschichte (2–3 sätze).

**herkunft:** ostküste, mittlerer westen, südstaaten, irland, deutsche länder, england, skandinavien, china, freie schwarze amerikaner, mexiko. herkunft bestimmt namen und hintergrund, **nie** fähigkeiten oder charakter.

### 10.2 bedürfnisse und zufriedenheit
`zufriedenheit = 0,25 nahrung + 0,20 wohnen + 0,15 sicherheit + 0,15 einkommen + 0,15 gesellschaft + 0,10 sinn` (jeweils 0–100)

| wert | verhalten |
|---|---|
| ≥ 75 | +10 % arbeit, wirbt familie an |
| 50–74 | normal |
| 30–49 | beschwert sich, −10 % arbeit |
| < 30, 8 tage lang | zieht weg |

### 10.3 zuzug
`ankünfte je tag = begrenzen((mittlere zufriedenheit − 40) / 60, 0 … 1,1) × min(1, freie plätze / 5)`

nach rechnung sind das ende 1882 bei zufriedenheit 68 rund 430 einwohner, bei 75 rund 475. die 500 erreichst du kurz darauf. bei 500 bewohnern endet der zuzug (leistungsziel).

### 10.4 tagesablauf
vorlage je beruf in stundenblöcken, z. b. schmied: 6 aufstehen, 7–12 arbeit, 12–13 essen, 13–18 arbeit, 19–21 saloon oder familie, 22 schlaf. sonntag (jeder 7. tag) kirche, besorgungen, frei.

**unterbrechungen nach vorrang:** lebensgefahr > feuer und überfall > krankheit > dringendes bedürfnis > plan.

### 10.5 beziehungen
wert −100 bis +100, höchstens 12 je person. entsteht durch nachbarschaft, gemeinsame arbeit, saloon, kirche. ab 60 freundschaft, ab 80 mit passenden bedingungen heirat; unter −50 streit, der eskalieren kann. kinder kommen bei paaren mit wohnung und zufriedenheit über 60.

### 10.6 meinung über dich
−100 bis +100, mit den letzten 10 erinnerungen (wirkung klingt über 1 jahreszeit ab).

| ereignis | wert |
|---|---|
| lohn pünktlich | +1 je woche |
| lohn nicht gezahlt | −15 |
| beim löschen oder kämpfen geholfen | +20 |
| bitte erfüllt / abgelehnt | +10 / −5 |
| steuern erhöht | −2 je prozentpunkt |
| beim stehlen gesehen | −30 |

### 10.7 gespräche und anliegen
themen: arbeit, befinden, stadt, gerüchte, handel, bitte. textbausteine reagieren auf eigenschaft, stimmung, meinung, wetter und letzte ereignisse. höchstens ein offenes anliegen je person, z. b. „mein dach ist undicht“ oder „ich suche meinen bruder“. mehrteilige geschichten liegen als datendateien vor.

---

## 11. stufen der stadt

| stufe | einwohner | zum erreichen nötig | neu |
|---|---|---|---|
| lager | 1–10 | – | überleben, erste hütten |
| siedlung | 11–40 | brunnen, 3 blockhütten | tagelöhner, händler |
| dorf | 41–120 | general store, sägemühle | betriebe in fremder hand, bürgermeisterwahl |
| boomtown | 121–300 | saloon, sheriff, arzt, 1 exportware | bank, mine, telegraf, verwalter, bau des bahnhofs |
| stadt | 301+ | rathaus, bank, bahnhof | bahnhandel |

sinkt die einwohnerzahl, bleiben freigeschaltete gebäude, aber zuzug und preise leiden.

---

## 12. recht und gefahr

### 12.1 recht
zwei werte für dich: **ansehen** (stadt) und **gesetz** (kopfgeld in $).

| tat (nur wenn gesehen) | kopfgeld | folge |
|---|---|---|
| diebstahl | 5–50 | busse oder 1 tag zelle |
| schlägerei | 5 | busse |
| körperverletzung | 30 | 2 tage zelle |
| totschlag ohne notwehr | 500 | gericht; verlust des amts, haft 8 tage |

bewohner begehen auch taten; der sheriff ermittelt, du kannst helfen, kopfgelder ausschreiben oder selbst jagen.

### 12.2 banditen
erst ab „siedlung“ und nicht im ersten jahr.
```
chance je tag = min(0,033 ; 0,003 + lockwert/150 000) × (1 − schutz/100)
lockwert = bargeld der stadt und bank + gelagerte wertwaren in $
schutz   = sheriff 25, hilfssheriffs je 10, wache je 5, palisade 15 (höchstens 80)
```
gruppe: 3 (siedlung) bis 12 (stadt). ziele: kasse, lager, vieh, postkutsche. vorwarnung durch gerüchte möglich.

### 12.3 kampf
(waffen gebaut in 7.1a, gültige werte: 9.28.) revolver 35 schaden (bis 30 m), gewehr 60 (bis 150 m). figur 100 gesundheit, bandit 80. deckung −70 %. nachladen dauert. banditen fliehen bei 50 % verlusten. schwer verletzte brauchen den arzt; bewohner können sterben.

### 12.4 duell
nur bei beidseitiger herausforderung: blick halten, signal nach zufälligen 1,5–4 s, ziehen und zielen. zu früh gezogen gilt als mord. du kannst ein duell ablehnen (ansehen −5 bis +5 je nach anlass).

### 12.5 weitere gefahren
| gefahr | auslöser | gegenmittel |
|---|---|---|
| seuche (menschen; für tiere siehe 9.27) | abort näher als 20 m am brunnen, überbelegung | brunnen, arzt, trennung |
| dürre (gebaut, 9.24) | entsteht aus dem wetter, feld für feld | vorräte, bewässerung |
| präriefeuer | dürre und gewitter | brandschneise, löschtrupp |
| schneesturm (gebaut, 9.23) | etwa alle zwei jahre | brennholz, heu, vorräte |
| hochwasser (gebaut, 9.24) | etwa jedes vierte jahr, meist mai und juni | nicht am ufer bauen |
| raubtiere | vieh ohne zaun, winter | zaun, hund, jagd |

---

## 13. natur

| tier | verhalten | ertrag |
|---|---|---|
| wapiti | herden, winter im tal | 7 fleisch, 1 haut (gebaut in 9.14) |
| maultierhirsch | waldrand | 2 fleisch, 1 haut (gebaut) |
| gabelbock | prärie, sehr schnell | 2 fleisch, 1 haut (gebaut) |
| bison | im tal 1865 ausgerottet; nur östlich in der prärie, selten | 20 fleisch, 3 haut (nicht gebaut) |
| wolf, bär, puma | meist scheu, gefährlich bei hunger | haut |
| huhn, rind, schaf, schwein | zucht | eier, fleisch, wolle |

jede wildart hat einen bestand je gebiet mit vermehrung je jahreszeit (wapiti 20 %). überjagung leert das gebiet. der bison geht unabhängig von dir zurück; [1883 gab es auf den plains weniger als 200](https://svcalt.mt.gov/education/textbook/Timeline/timelinetable.asp).

vieh: 1 rind braucht 4 weideflächen im sommer und 2 heu je wintertag. kälber je kuh und jahreszeit: 0,4.

---

## 14. nachbarn und diplomatie

jede partei hat: beziehung −100 bis +100, eigene ziele, eigene bestände, gedächtnis für dein verhalten.

### 14.1 apsáalooke (crow)
das gallatin-tal war [vor allem crow-gebiet](https://www.Wikipedia.org/wiki/Bozeman). der [vertrag von 1868 verkleinerte das land der crow](https://opi.mt.gov/Portals/182/Page%20Files/Indian%20Education/Social%20Studies/K-12%20Resources/Crow%20Timeline.pdf) stark.

- sie kommen nach ihrem eigenen kalender auf die flusswiesen (im spiel: frühsommer und herbst).
- handel in beide richtungen, führung durch das land, nachrichten, gegenseitige hilfe.
- reizpunkte durch **dein** handeln: wiesen einzäunen, wild überjagen, holz im lagergebiet schlagen, whiskeyhandel, wortbruch.
- absprachen: wiesen freihalten, jagdgrenzen, faire tauschkurse. du kannst sie anbieten, sie können ablehnen.
- folgen sind abgestuft: gespräch → handel ruht → sie meiden das tal → forderung nach ausgleich. **keine zufälligen überfälle.**
- ändert sich die rechtslage (1868, 1882), ändert das den vertrag, nicht automatisch die beziehung.

**sorgfaltsregeln:** vor phase 8 recherchiere ich mit quellen der crow selbst (u. a. little big horn college). keine erfundenen zeremonien, keine kunstsprache, keine realen personen mit erfundenen aussagen, figuren mit eigenen namen und interessen. wenn das spiel je veröffentlicht wird, sollte jemand aus der crow nation gegenlesen.

piegan (blackfeet), shoshone und salish [reisten ebenfalls durch das tal](https://m.bozemanmagazine.com/articles/2020/02/01/29840_gallatin_history_timeline) und treten als durchreisende auf.

### 14.2 andere
| partei | rolle |
|---|---|
| bozeman | nachbarstadt: markt, konkurrenz um siedler und bahn |
| virginia city | goldlager: hohe preise für essen, unsicherer weg |
| fort ellis (ab 1867) | kauft mehl, heu, holz; schutz |
| northern pacific (ab 1872) | verhandlung über trasse und bahnhof |
| territorialregierung | steuern, wahlen, post |

---

## 15. ereignisse

| jahr | ereignis | wirkung | grundlage |
|---|---|---|---|
| 1865 | ankunft | start | spiel |
| 1866–68 | red cloud's war am bozeman trail | zuzug und handel von osten stocken | [zeitleiste montana](https://svcalt.mt.gov/education/textbook/Timeline/timelinetable.asp) |
| 1867 | fort ellis entsteht | neuer grosskunde | [zeitleiste](https://Www.wikipedia.org/wiki/Timeline_of_pre-statehood_Montana_history) |
| 1868 | vertrag von fort laramie | neue rechtslage mit den crow | siehe 14.1 |
| 1869 | crow-agentur [fort parker](https://wikipedia.com/wiki/Fort_Parker) | händler und lieferaufträge | quelle |
| 1872 | vermessung der bahn | landpreise steigen | historisch |
| 1873 | börsenkrach, [bahnbau stoppt](https://Www.wikipedia.org/wiki/Northern_Pacific_Railway) | kredit teuer, preise fallen | historisch |
| bis 1880 | bahnhofsfrage | pop ≥ 300, grundstück, anleihe 2 000 $ | spiel |
| 1882 | [wegerecht durch das crow-reservat](https://mhs.mt.gov/education/Textbook/Chapter9/chapter9.pdf) | bautrupps, boom | historisch |
| 1883 | [bahn erreicht bozeman](https://www.gallatinmt.gov/node/2653) | mit bahnhof: aufstieg; ohne: langsamer niedergang möglich | historisch |

**nach der bahn (1883–1905)**

| jahr | ereignis | wirkung | grundlage |
|---|---|---|---|
| 1883–84 | hungerwinter bei den nationen im norden | nachrichten, bitten um hilfe, handel; respektvoll und ohne belohnungslogik | [zeitleiste](https://svcalt.mt.gov/education/textbook/Timeline/1880.asp) |
| 1886–87 | harter winter | grosse viehverluste, heu und holz knapp | [zeitleiste](https://svcalt.mt.gov/education/textbook/Timeline/1880.asp) |
| 1887 | zweite bahngesellschaft in montana, dawes-gesetz | preisdruck; landrecht der crow ändert sich | [zeitleiste](https://svcalt.mt.gov/education/textbook/Timeline/1880.asp) |
| 1889 | montana wird bundesstaat | neue wahlen und steuern, geheime wahl | [zeitleiste](https://svcalt.mt.gov/education/textbook/Timeline/1880.asp) |
| 1893 | börsenkrach | bank unter druck, arbeitslosigkeit | [zeitleiste](https://svcalt.mt.gov/education/textbook/Timeline/1890.asp) |
| 1904 | die crow geben den nordstreifen ihres reservats ab | neue verhandlungen, neue nachbarn | [zeitleiste](https://svcalt.mt.gov/education/textbook/Timeline/timelinetable.asp) |
| 1905 | forstbehörde entsteht | holzschlag braucht erlaubnis; spielende mit rückblick | [zeitleiste](https://svcalt.mt.gov/education/textbook/Timeline/timelinetable.asp) |

dass eine stadt leer ausgehen kann, hat ein vorbild: [gallatin city lag zu weit von der trasse](https://lewis-clark.org/legacies/montana-frontier/gallatin-city/).

**zufallsereignisse** (datendateien mit bedingung, gewicht, auswahl und folgen): goldfund, wanderprediger, zirkus, viehtrieb, fremde mit eigener geschichte, erbschaft, unfall in der mine, wahl (alle 2 jahre ab „dorf“: du kannst verlieren und weiterspielen, dann ohne amtsrechte).

---

## 16. oberfläche und bedienung

### 16.1 ego-ansicht
wenig anzeige: fadenkreuz, hinweis („e: holz aufheben“), ausdauerbalken (mensch, beim reiten auch pferd) sobald er nicht voll ist, übrige zustände nur wenn niedrig, uhr und wetter, aktuelles ziel. tagebuch mit aufgaben, personen, karte.

### 16.2 ansicht von oben
freie kamera (schieben, drehen, zoomen), pausierbar. bauen, abreissen, aufträge, bereiche zuweisen, übersichten (waren, bewohner, kassen), farbkarten (zufriedenheit, brand, wasser). die figur bleibt, wo sie ist.

### 16.3 standardtasten (alle frei belegbar)

| aktion | taste |
|---|---|
| laufen | w a s d |
| joggen (halten) / sprinten (zweimal drücken, halten) | umschalt |
| springen / ducken | leertaste / strg |
| benutzen, reden | e |
| werkzeug benutzen / mit dem gewehr schießen | linke maustaste |
| gegenstand der leiste wählen | 1–9 oder mausrad |
| mit dem gewehr zielen (kimme und korn) | rechte maustaste halten |
| inventar | i |
| tagebuch | j |
| baumenü | b |
| ansicht von oben | tab |
| getragenes ablegen | g |
| bauplan drehen / abbrechen | r oder mausrad / rechte maustaste |
| von oben: pause / drehen / zoomen | leertaste / rechte oder mittlere maustaste halten / mausrad |
| pferd rufen | h |
| karte | m |
| pause, menü | esc |
| schnellspeichern / laden | f5 / f9 |
| leistungsanzeige | f3 |

### 16.4 tutorial
kurze ziele im ersten jahr: feuer → holz → hütte → brunnen → feld → erster gast. abschaltbar.

### 16.5 speichern
automatisch bei jedem tageswechsel (3 rotierend) und 10 eigene plätze. jede datei hat eine versionsnummer; alte stände werden umgewandelt.

### 16.6 sound
schritte je untergrund, werkzeuge, tiere, wetter, stadtgeräusche nach einwohnerzahl, ruhige musik nach lage. regler getrennt. nur freie quellen (cc0), dokumentiert in `assets.md`.

### 16.7 einstellungen
grafik (auflösung 720p bis 4k, fenster oder vollbild, interne renderauflösung, grösse der anzeigen, schatten, sichtweite, fps-grenze 60, 75, 100, 120 oder unbegrenzt), ton, steuerung, tageslänge, schwierigkeit (entspannt, normal, hart), sprache (deutsch; texte von anfang an in übersetzungsdateien).

---

## 17. technik

### 17.1 rahmen
godot **4.8** (seit phase 1 festgelegt), gdscript, forward+. zielrechner: cachyos, ryzen 7 5800xt (8 kerne), rx 6750 xt, 32 gb ram.

**auflösungen: 720p bis 4k** (1280 × 720, 1920 × 1080, 2560 × 1440, 3840 × 2160), fenster oder vollbild.
- anzeigen und menüs wachsen mit der auflösung; die grösse ist zusätzlich von 75 bis 150 % einstellbar. schrift muss bei 720p lesbar bleiben.
- die 3d-darstellung kann intern kleiner rechnen (50–100 %) und wird mit fsr hochskaliert.
- ziel: 120 fps bis 1440p; bei 4k nur mit hochskalierung, und auch dann ist 120 unsicher. das ist noch nicht gemessen.

### 17.2 aufbau
```
data/        json: waren, rezepte, gebäude, berufe, ereignisse, dialoge
sim/         reine logik ohne grafik (zeit, arbeit, lager, markt, bewohner …)
world/       gelände, wetter, gebäude, figuren (darstellung)
player/      steuerung, inventar, interaktion
ui/          anzeigen, menüs, ansicht von oben
tests/       automatische tests
assets/      modelle, töne (+ assets.md)
```
- `sim/` kennt keine darstellung. sie meldet änderungen über signale.
- datendateien werden beim start geprüft; fehler nennen datei und feld.
- neue waren, gebäude, berufe, ereignisse gehen ohne codeänderung, solange sie vorhandene verhaltensarten nutzen.

**grosse karte (gebaut in 6.1a, siehe 9.20):** godot rechnet positionen standardmässig mit einfacher genauigkeit. laut [godot-doku](https://docs.godotengine.org/en/4.7/tutorials/physics/large_world_coordinates.html) ist das zu fuss bis 8 192 × 8 192 m um den nullpunkt unbedenklich. unsere karte ist grösser. deshalb wird der nullpunkt mit der figur mitverschoben. das ist von phase 1 an eingeplant; `sim/` speichert immer weltkoordinaten.

### 17.3 module und abhängigkeiten

| modul | braucht |
|---|---|
| daten | – |
| zeit, wetter | daten |
| inventar, lager | daten |
| aufträge (arbeit) | inventar, zeit |
| bauen | aufträge, lager, gelände |
| bewohner | zeit, aufträge, gebäude |
| transport | lager, bewohner |
| markt, geld | lager, bewohner |
| natur, gefahren | zeit, wetter, gelände |
| recht, kampf | bewohner |
| nachbarn, ereignisse | markt, zeit, bewohner |
| speichern | jedes modul liefert und liest seinen eigenen zustand |

### 17.4 leistung (ziel 120 fps = 8,3 ms je bild)

| stufe | abstand | höchstens | simulation |
|---|---|---|---|
| nah | bis 60 m | 60 figuren | volle animation, wegsuche |
| mittel | 60–200 m | 120 figuren | einfache bewegung, 10 mal je sekunde |
| fern | rest | unbegrenzt | keine figur, nur daten, gestaffelt berechnet |

- **fps-grenze wählbar:** 60, 75, 100, 120 oder unbegrenzt.
- budget simulation: höchstens 1,5 ms je bild im mittel, wenn möglich in einem eigenen thread.
- bewegungen werden zwischen den rechenschritten geglättet, damit 120 fps auch flüssig aussehen.
- reicht die leistung nicht, senken die grafikstufen zuerst schatten, sichtweite und die zahl der voll animierten figuren.
- **lasttest in phase 3:** 500 bewohner; ich messe die logik ohne grafik, du die fps auf deinem pc (ziel 120).
- gleiche modelle werden gebündelt gezeichnet.
- fertige gebäude werden aus ihren einzelteilen zu wenigen modellen zusammengefasst, sonst wären es zehntausende objekte.

### 17.5 tests
automatische tests je modul (ohne fenster, hier ausführbar). zusätzlich „schnelllauf“: 2 460 tage ohne grafik, um balancing-fehler zu finden.

so ist er gebaut (5.5): `tools/schnelllauf.gd` lässt einen „bürgermeister-bot“ die stadt spielen (aufruf im kopf der datei). der bot setzt gebäude sofort und bezahlt das material zu talpreisen (kein echter bau, kein eigenes arbeiten des spielers), verteilt daueraufträge, fährt nach bozeman, stellt kleine steuern ein und schreibt je jahreszeit-paar (60 tage) eine zeile in eine csv-datei. alles andere läuft mit den echten regeln. rechenzeit: etwa 0,2 s je spieltag bei 7 bewohnern, etwa 4 s bei 70. spielgefühl, grafik, ton und fps testest du mit einer kurzen anleitung je schritt.

---

## 18. abhängigkeiten der spielsysteme

| wenn … | dann … |
|---|---|
| nahrung knapp | preise steigen → zufriedenheit sinkt → wegzug → arbeitskräfte fehlen |
| wald gerodet | holz teurer, weniger wild, mehr hochwasser, ärger mit den crow |
| saloon ohne sheriff | mehr schlägereien |
| whiskeyhandel | geld, aber beziehungen und sicherheit leiden |
| hohe steuern | mehr stadtkasse, weniger zuzug |
| reiche stadt, wenig schutz | mehr überfälle |
| schule | bessere fähigkeiten nach einigen jahren |
| bahnhof | billige importe → manche handwerker geraten unter druck, export wächst |

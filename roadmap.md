# roadmap

stand: 12.12.2026 · **freigegeben am 12.12.2026.** aktuelle phase: 1. regeln und zahlen stehen in [design.md](design.md).

## so läuft jede phase
1. ich baue in kleinen schritten, teste automatisch, was ohne grafik testbar ist, committe und aktualisiere `fortschritt.md`.
2. du bekommst je schritt eine kurze testanleitung.
3. nach der phase ist stopp: du spielst, gibst rückmeldung, erst dann geht es weiter.

nach jeder phase startet das spiel und ist spielbar. platzhalter heissen auch so und gelten nicht als fertig.

**zeit:** du hast etwa 8 stunden pro woche. ein test dauert meist 15 bis 60 minuten. wie viele kalenderwochen eine phase braucht, kann ich noch nicht seriös sagen. nach phase 1 kennen wir unser tempo.

## phase 1 – laufen im tal
| schritt | inhalt | du testest |
|---|---|---|
| 1.1 | projektgerüst, godot-version festlegen, testwerkzeug, `assets.md`, anleitung für cachyos | projekt öffnen, f5 drücken |
| 1.2 | ego-steuerung: gehen, joggen, sprinten, springen, ducken, umsehen, ausdauerbalken | gefühl der steuerung, mausempfindlichkeit |
| 1.3 | testkarte 300 × 300 m mit gelände, bach, bäumen (platzhalter) | orientierung, grössenverhältnisse |
| 1.4 | uhr, tag und nacht | lichtstimmung, tageslänge |
| 1.5 | pausemenü, einstellungen mit auflösungen 720p bis 4k, fps-grenze (60, 75, 100, 120, unbegrenzt), tasten frei belegen, leistungsanzeige (f3) | tasten, auflösung und fps-grenze ändern, neustart, lesbarkeit |

**abnahme:** du läufst durch die testkarte, ein tag vergeht, stabil 120 fps.

## phase 2 – sammeln und bauen
| schritt | inhalt | du testest |
|---|---|---|
| 2.1 | datendateien für waren, rezepte, gebäude mit prüfung beim start | eine ware selbst ändern |
| 2.2 | interaktion, werkzeuge, bäume fällen, steine sammeln | fühlt sich arbeit gut an? |
| 2.3 | inventar, tragen, vorratsschuppen | gewicht und wege |
| 2.4 | blockhütte: abstecken, material anliefern, stamm für stamm setzen, begehbar | erste hütte selbst bauen: macht das setzen spass? |
| 2.5 | planwagen und ochsen, stämme transportieren | wagen fahren |
| 2.6 | speichern und laden | speichern, beenden, laden |
| 2.7 | ansicht von oben (ansehen und platzieren) | umschalten, pausieren |
| 2.8 | hunger, durst, müdigkeit, feuer, schlafen | erster kompletter tag |

**abnahme:** vom leeren platz zur ersten hütte, mit speichern.

## phase 3 – erste bewohner
| schritt | inhalt | du testest |
|---|---|---|
| 3.1 | simulationskern für bewohner, schnelllauf ohne grafik | – (ich) |
| 3.2 | **lasttest mit 500 bewohnern** | fps in der testszene auf deinem pc |
| 3.3 | wegsuche und drei detailstufen | bewegung nah und fern |
| 3.4 | person mit name, herkunft, wohnung, tagesablauf | jemandem einen tag folgen |
| 3.5 | aufträge: bewohner holen, bauen, fällen | tagelöhner anheuern, lohn zahlen |
| 3.6 | gespräche, meinung, zufriedenheit, zuzug und wegzug | mit leuten reden |

**abnahme:** 10–20 bewohner leben und arbeiten glaubwürdig; der lasttest ist bestanden oder wir ändern den ansatz.

## phase 4 – produktion, lager, transport
| schritt | inhalt | du testest |
|---|---|---|
| 4.1 | sägemühle und bretterkette | selbst sägen, dann arbeiter einsetzen |
| 4.2 | lager mit warenlisten, träger, karren | waren verfolgen |
| 4.3 | felder, mühle, bäckerei, jagdbeute trocknen | nahrung sichern |
| 4.4 | steinbruch, schmiede, schreinerei | lange ketten |
| 4.5 | betriebsaufträge und übersichten in der ansicht von oben | vorratsziele setzen |

**abnahme:** die siedlung versorgt sich ein jahr lang selbst.

## phase 5 – wirtschaft und handel
| schritt | inhalt | du testest |
|---|---|---|
| 5.1 | geld, haushalte, löhne, general store | preise beobachten |
| 5.2 | angebot und nachfrage, händler, fahrt nach bozeman | handel mit gewinn und verlust |
| 5.3 | besitz: bewohner eröffnen betriebe | grundstück verpachten |
| 5.4 | stadtkasse, steuern, bank | steuern verstellen |
| 5.5 | balancing-schnelllauf über 2 460 tage | – (ich, mit bericht) |

## phase 6 – grosse welt, wetter, jahreszeiten, tiere
| schritt | inhalt | du testest |
|---|---|---|
| 6.1 | tal 15 × 15 km mit canyon, wald, stollen; laden in kacheln, mitwandernder nullpunkt (6.1a erkunden gebaut 24.12.; 6.1b draußen bauen, fällen, jagen gebaut 24.12.) | erkunden, ruckler und zittern melden |
| 6.2 | pferd und reiten: schritt, trab, galopp, ausdauerbalken des pferds (gebaut 24.12.) | reitgefühl |
| 6.3 | jahreszeiten und wetter mit wirkung (6.3a wetter, kälte, schnee gebaut 24.12.; 6.3b wirkung auf dorf, felder, vieh gebaut 24.12.) | winter überstehen |
| 6.4 | wild, jagd, bestände | jagen |
| 6.5 | viehzucht (6.5a), raubtiere (6.5b), dürre (in 6.3b), verfall und feuer (6.5c), viehseuchen (6.5d), alle gebaut 24. und 25.12. | feuer löschen |
| 6.6 | karte und schnellreise (gebaut 24.12.) | zu bekannten orten reisen |

## phase 7 – gesetz, banditen, kampf
| schritt | inhalt | du testest |
|---|---|---|
| 7.1 | waffen, treffer, verletzung, arzt (7.1a waffen gebaut 26.12.; 7.1b wunden und arzt offen) | trefferrückmeldung |
| 7.2 | taten, zeugen, sheriff, zelle, ansehen | etwas anstellen |
| 7.3 | banditen und überfälle, schutz der stadt | überfall abwehren |
| 7.4 | kopfgelder und duelle | duell |

## phase 8 – eisenbahn, ereignisse, nachbarn
| schritt | inhalt | du testest |
|---|---|---|
| 8.1 | **recherche zu den crow und zur zeit**, entwurf zur abnahme | entwurf lesen |
| 8.2 | diplomatie, handel und absprachen | verhandeln |
| 8.3 | bozeman, virginia city, fort ellis als parteien | aufträge annehmen |
| 8.4 | ereignissystem, wahlen, goldfund, fremde | spielen |
| 8.5 | bahnverhandlung, bahnhof, ankunft 1883 | die bahn erleben |
| 8.6 | ereignisse 1883–1905, jahre überspringen | ein jahr überspringen, ergebnis prüfen |

## phase 9 – feinschliff
| schritt | inhalt | du testest |
|---|---|---|
| 9.1 | tutorial | wie ein neuer spieler starten |
| 9.2 | sound und musik (cc0) | hören |
| 9.3 | freie 3d-modelle statt platzhalter | aussehen |
| 9.4 | leistung mit 500 bewohnern | fps in deiner echten stadt |
| 9.5 | balancing, schwierigkeitsgrade, fehler | ganzer durchlauf |

## abweichungen von deinem auftrag
- **speichern** kommt schon in phase 2 statt später: jedes neue system muss es mitmachen.
- **lasttest** in phase 3 statt erst in phase 9.
- **tasten und einstellungen** in phase 1, damit du von anfang an bequem testen kannst.
- **ansicht von oben** ab phase 2, ausbau in phase 4.

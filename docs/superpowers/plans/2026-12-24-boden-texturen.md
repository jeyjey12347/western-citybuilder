# boden und berge mit texturen

**ziel:** boden und berge bekommen gemalte texturen mit relief, passend zum low-poly. später gegen cc0-fotos tauschbar.

**aufbau:** `tools/boden_texturen.py` malt je sorte zwei bilder (farbe, relief) nach `assets/ground/`. `world/ground_material.gd` lädt sie in zwei texture-arrays und liefert ein gemeinsames material für die mitte (`test_map`) und das tal (`land_tiles`). `LandPaint.cover` trennt tönung und gewichte; die gewichte liegen je eckpunkt in CUSTOM0.

**feste werte**
- sorten in dieser reihenfolge: grass, dry, forest, gravel, scree, rock, snow.
- farbe: rgb. relief: r, g = normale (x, z), b = höhe. 1024 × 1024, nahtlos.
- kachelgrößen teilen 512 m glatt (mitwandernder nullpunkt).
- CUSTOM0 = (wald, fels, schnee, kies), COLOR.a = steiniger hang.
- einstellung `ground_detail` (grafik, an): aus = wie bisher, zum vergleichen der fps.

**schritte (test zuerst)**
- [x] texturen: alle sorten da, gleich groß, nahtlos, in assets.md
- [x] `LandPaint.cover`: fels an wänden, schnee oben, kies am bach, keine naht am rand der mitte
- [x] material: arrays mit 7 lagen, kacheln teilen 512, mitte und tal teilen ein material, netze tragen CUSTOM0
- [x] einstellung: speichern, laden, wirkt auf das material
- [x] bilder vorher/nachher, tal_lauf, klicktest, frischer klon

**worauf achten:** ruck beim nullpunkt-sprung, sichtbare kacheln in der prärie, naht am rand der mitte, streifen an steilen wänden, flimmern in der ferne.

extends RefCounted
## waffen (design 9.28): wirkung nach entfernung und ringe der zielscheibe. werte in data/weapons.json.

## anteil des schadens, der an der weitesten reichweite noch ankommt
const FAR_SHARE := 0.4
const PACK := 20
const TARGET_RADIUS := 0.5
const RINGS := 10
const MAX_MARKS := 40


static func damage(weapon: Dictionary, distance: float) -> float:
	var reach := float(weapon.range)
	if distance > reach:
		return 0.0
	var full := float(weapon.effective)
	if distance <= full:
		return float(weapon.damage)
	return float(weapon.damage) * lerpf(1.0, FAR_SHARE, (distance - full) / (reach - full))


## 10 in der mitte, 1 am rand, 0 = vorbei.
static func ring(at: Vector2) -> int:
	var far := at.length() / TARGET_RADIUS
	return 0 if far > 1.0 else clampi(RINGS - int(far * RINGS), 1, RINGS)


## durchschnitt der löcher auf einer scheibe.
static func average(marks: Array) -> float:
	var sum := 0
	for at: Vector2 in marks:
		sum += ring(at)
	return float(sum) / marks.size() if not marks.is_empty() else 0.0

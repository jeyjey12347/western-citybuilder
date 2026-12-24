extends RefCounted
## was bewohner sagen. textbausteine nach eigenschaft, stimmung, meinung und wetter.


static func greeting(people: RefCounted, r: RefCounted) -> String:
	if r.opinion <= -20:
		return "Was willst du?"
	if r.opinion >= 20:
		return "Schön, dich zu sehen!"
	return people.trait_data(r.traits[r.id % 2]).get("line", "Guten Tag.")


static func mood(people: RefCounted, r: RefCounted, temperature: float) -> String:
	if r.cold_day >= people.state.day - 1:
		return "Bei uns im Haus ist es eiskalt. Wir brauchen Brennholz."
	if people.state.weather.kind == "schneesturm":
		return "Bei dem Sturm setzt keiner einen Fuß vor die Tür."
	if temperature < 0.0:
		return "Diese Kälte geht in die Knochen."
	var parts: Dictionary = people.satisfaction_parts(r)
	if parts.nahrung < 60.0:
		return "Mir knurrt der Magen. Wir brauchen Vorräte für den Winter."
	if parts.wohnen < 40.0:
		return "Ich schlafe unter freiem Himmel. Ein Zelt wäre schon was."
	if parts.einkommen < 60.0:
		return "Ein Tagelohn käme mir gerade recht."
	if parts.gesellschaft < 50.0:
		return "Es ist noch recht einsam hier."
	return "Mir geht es gut, danke der Nachfrage."


static func town(people: RefCounted) -> String:
	var built := {}
	for site: RefCounted in people.state.sites.values():
		if site.complete():
			built[site.building] = true
	if not built.has("lagerfeuer"):
		return "Uns fehlt ein Lagerfeuer für die Abende."
	if people.free_beds() == 0:
		return "Für neue Leute fehlt ein Bett."
	if not built.has("brunnen"):
		return "Ein Brunnen wäre ein Segen."
	if not built.has("vorratsschuppen"):
		return "Irgendwo müssen die Vorräte trocken liegen."
	return "Langsam wird das ein richtiger Ort."

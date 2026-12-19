extends "res://tests/test_case.gd"
## der saloon: abends trinken, kater, schlägereien, ganz selten schüsse (design 9.11).

const Catalog = preload("res://sim/catalog.gd")
const WorldState = preload("res://sim/world_state.gd")
const Population = preload("res://sim/population.gd")
const Business = preload("res://sim/business.gd")
const Economy = preload("res://sim/economy.gd")
const Saloon = preload("res://sim/saloon.gd")

const SATURDAY := 5
const MONDAY := 7


func _village(residents: int = 4) -> Dictionary:
	var state := WorldState.new(Catalog.load_default())
	state.height_at = func(_x: float, _z: float) -> float: return 0.0
	state.water_at = func(_x: float, _z: float) -> bool: return false
	state.trees = []
	state.rocks = []
	state.wagon_position = Vector2(-60, 0)
	state.wagon_storage.counts.clear()
	var people := Population.new(state, Population.load_data(), 7)
	people.total_minutes = 7.0 * 60.0
	var store := state.start_site("vorratsschuppen", 0, 0, 0.0)
	state.finish_site(store)
	var bar := state.start_site("saloon", 25, 0, 0.0)
	state.finish_site(bar)
	state.storage_of(bar).add("whiskey", 6)
	var list: Array = []
	for i in residents:
		var r: RefCounted = people.add_resident(Vector2(2 + i, 4))
		r.money = 40.0
		r.traits = ["gesellig"]
		list.append(r)
	return {"state": state, "people": people, "bar": bar, "list": list}


func _evenings(t: Dictionary, from_day: int, count: int) -> Dictionary:
	var sum := {"drinks": 0, "fights": 0, "shots": 0, "dead": 0}
	for i in count:
		var result: Dictionary = Saloon.evening(t.state, t.people, from_day + i * 7)
		sum.drinks += int(result.drinks)
		sum.fights += result.fights.size()
		for fight: Dictionary in result.fights:
			sum.shots += 1 if fight.shot else 0
			sum.dead += 1 if fight.dead else 0
	return sum


func test_the_saloon_is_a_pouring_shop_for_whiskey() -> void:
	var data: Dictionary = Catalog.load_default().buildings.saloon
	ok(data.get("shop", false) and data.get("business", false), "ein betrieb und ein laden")
	eq(data.sells, ["whiskey"], "es gibt nur whiskey")
	ok(int(data.pour) > 1, "gläser je flasche")


func test_a_glass_is_the_historic_bit() -> void:
	# ein bit, ein achtel dollar, für ein glas schnaps im lager (1865 = preisindex 1)
	var t := _village()
	near(Saloon.glass_price(t.state), 0.125 * t.state.price_index(), 0.01, "ein bit")


func test_nobody_buys_a_bottle_to_take_home_from_the_saloon() -> void:
	var t := _village()
	eq(t.state.buy_good("whiskey", 20.0), -1.0, "der saloon verkauft nur gläser")


func test_a_resident_drinks_in_the_evening_and_pays_by_the_glass() -> void:
	var t := _village(1)
	var r: RefCounted = t.list[0]
	var drinks := 0
	for i in 20:
		drinks += int(Saloon.evening(t.state, t.people, MONDAY + i * 7).drinks)
	ok(drinks > 5, "er trinkt öfter als er zuhause bleibt")
	ok(r.money < 40.0, "das kostet geld")
	var glass := Saloon.glass_price(t.state)
	near(r.money, 40.0 - drinks * glass, 0.05, "glaspreis mal gläser")


func test_the_takings_go_to_the_owner_or_to_you() -> void:
	var t := _village(1)
	Saloon.evening(t.state, t.people, SATURDAY)
	var before: float = t.state.money
	for i in 10:
		Saloon.evening(t.state, t.people, SATURDAY + (i + 1) * 7)
	ok(t.state.money > before, "ohne wirt in deine kasse")
	ok(t.state.ledger.today.get("saloon", 0.0) > 0.0, "als saloon verbucht")
	t.state.sites[t.bar].business = {"owner": t.list[0].id, "deal": "pacht", "cash": 5.0, "broke": 0, "sales": 0.0, "season_sales": 0.0}
	var cash: float = t.state.sites[t.bar].business.cash
	var mine: float = t.state.money
	for i in 10:
		Saloon.evening(t.state, t.people, SATURDAY + (i + 20) * 7)
	ok(t.state.sites[t.bar].business.cash > cash, "mit wirt in seine kasse")
	eq(t.state.money, mine, "und nicht in deine")


func test_whiskey_is_used_up_bottle_by_bottle() -> void:
	var t := _village(3)
	var bottles: int = t.state.storage_of(t.bar).count("whiskey")
	var drinks := 0
	for i in 20:
		drinks += int(Saloon.evening(t.state, t.people, SATURDAY + i * 7).drinks)
	var left: int = t.state.storage_of(t.bar).count("whiskey")
	ok(left < bottles, "flaschen sind weg")
	var glasses: int = int(t.state.catalog.buildings.saloon.pour)
	ok(bottles * glasses - drinks >= 0 and (bottles - left) * glasses >= drinks - glasses, "eine flasche reicht für %d gläser" % glasses)


func test_an_empty_saloon_serves_nobody() -> void:
	var t := _village(2)
	t.state.storage_of(t.bar).remove("whiskey", 6)
	var result: Dictionary = Saloon.evening(t.state, t.people, SATURDAY)
	eq(result.drinks, 0, "nichts zu trinken")
	eq(result.fights.size(), 0, "keine schlägerei ohne schnaps")


func test_without_a_saloon_nobody_drinks_there() -> void:
	var t := _village(2)
	t.state.sites.erase(t.bar)
	eq(Saloon.evening(t.state, t.people, SATURDAY).drinks, 0, "kein saloon")


func test_a_resident_without_spare_money_stays_away() -> void:
	var t := _village(2)
	for r: RefCounted in t.list:
		r.money = 1.0
	eq(_evenings(t, SATURDAY, 10).drinks, 0, "ein polster bleibt")


func test_the_pious_and_the_frugal_go_less_often() -> void:
	var gesellig := _village(1)
	var fromm := _village(1)
	fromm.list[0].traits = ["fromm"]
	var a := 0
	var b := 0
	for i in 40:
		a += int(Saloon.evening(gesellig.state, gesellig.people, MONDAY + i * 7).drinks)
		b += int(Saloon.evening(fromm.state, fromm.people, MONDAY + i * 7).drinks)
		gesellig.list[0].money = 40.0
		fromm.list[0].money = 40.0
		gesellig.state.storage_of(gesellig.bar).add("whiskey", 3)
		fromm.state.storage_of(fromm.bar).add("whiskey", 3)
	ok(b < a, "der fromme geht seltener (%d zu %d)" % [b, a])


func test_a_hard_night_gives_a_hangover_the_next_morning() -> void:
	var t := _village(1)
	var r: RefCounted = t.list[0]
	Saloon.drink(t.state, t.people, r, 6, SATURDAY)
	eq(r.hangover, SATURDAY + 1, "kater am morgen danach")
	var normal := _village(1)
	var speed: float = t.people._work_speed(r)
	r.clock = (SATURDAY + 1) * 1440.0 + 9.0 * 60.0
	var hung: float = t.people._work_speed(r)
	r.clock = (SATURDAY + 2) * 1440.0 + 9.0 * 60.0
	var fresh: float = t.people._work_speed(r)
	ok(hung < fresh, "mit kater langsamer")
	near(hung / fresh, 0.85, 0.001, "ein siebtel langsamer")
	normal.state = null
	ok(speed > 0.0, "sonst unverändert")


func test_a_few_glasses_are_no_hangover() -> void:
	var t := _village(1)
	var r: RefCounted = t.list[0]
	Saloon.drink(t.state, t.people, r, 3, SATURDAY)
	ok(r.hangover < SATURDAY, "drei gläser sind kein kater")


func test_fights_are_a_saturday_thing() -> void:
	var sat := _village(6)
	var mon := _village(6)
	for t: Dictionary in [sat, mon]:
		for r: RefCounted in t.list:
			r.traits = ["gesellig"]
	var on_saturday := 0
	var on_monday := 0
	for i in 60:
		for t: Dictionary in [sat, mon]:
			for r: RefCounted in t.list:
				r.money = 100.0
			t.state.storage_of(t.bar).add("whiskey", 6)
		on_saturday += _evenings(sat, SATURDAY + i * 7, 1).fights
		on_monday += _evenings(mon, MONDAY + i * 7, 1).fights
	ok(on_saturday > 3, "samstags gibt es ärger (%d)" % on_saturday)
	ok(on_saturday > 3 * on_monday, "unter der woche kaum (%d zu %d)" % [on_monday, on_saturday])


func test_a_brawl_costs_both_their_good_mood_and_some_days() -> void:
	var t := _village(2)
	var a: RefCounted = t.list[0]
	var b: RefCounted = t.list[1]
	var before: int = a.opinion
	var fight: Dictionary = Saloon.brawl(t.state, t.people, a, b, SATURDAY + 1, 0.5)
	ok(a.opinion < before and b.opinion < before, "beide sind schlechter drauf")
	eq(a.hurt_until, SATURDAY + 3, "zwei tage lädiert")
	eq(b.hurt_until, SATURDAY + 3, "beide")
	ok(not fight.shot, "ohne waffe fällt kein schuss")


func test_someone_who_is_hurt_stays_at_the_fire() -> void:
	var t := _village(1)
	var r: RefCounted = t.list[0]
	r.hurt_until = 12
	var noon := 11 * 1440.0 + 10.0 * 60.0
	eq(t.people.plan(r, noon), "feuer", "lädiert: er sitzt am lager")
	eq(t.people.plan(r, 12 * 1440.0 + 10.0 * 60.0), "arbeiten", "danach wieder an die arbeit")
	eq(t.people.plan(r, 11 * 1440.0 + 3.0 * 60.0), "schlafen", "nachts schläft er")


func test_shots_need_a_gun_and_are_very_rare() -> void:
	var unarmed := _village(6)
	var armed := _village(6)
	for r: RefCounted in armed.list:
		r.bought["revolver"] = 3
		r.traits = ["jaehzornig"]
	for r: RefCounted in unarmed.list:
		r.traits = ["jaehzornig"]
	var shots_unarmed := 0
	var fights_armed := 0
	var shots_armed := 0
	for i in 150:
		for t: Dictionary in [unarmed, armed]:
			for r: RefCounted in t.list:
				r.money = 100.0
			t.state.storage_of(t.bar).add("whiskey", 6)
		shots_unarmed += _evenings(unarmed, SATURDAY + i * 7, 1).shots
		var sum := _evenings(armed, SATURDAY + i * 7, 1)
		fights_armed += sum.fights
		shots_armed += sum.shots
		for r: RefCounted in armed.list:
			if not armed.people.residents.has(r.id):
				armed.list.erase(r)
				break
	eq(shots_unarmed, 0, "ohne waffe nie")
	ok(fights_armed > 20, "genug schlägereien zum messen (%d)" % fights_armed)
	ok(shots_armed < fights_armed * 0.15, "schüsse sind die ausnahme (%d von %d)" % [shots_armed, fights_armed])


func test_a_shot_hurts_for_ten_days_and_sometimes_kills() -> void:
	var t := _village(2)
	var shooter: RefCounted = t.list[0]
	var victim: RefCounted = t.list[1]
	shooter.bought["revolver"] = 2
	var wound: Dictionary = Saloon.shoot(t.state, t.people, shooter, victim, SATURDAY + 1, 0.9)
	ok(wound.shot and not wound.dead, "verletzt")
	eq(victim.hurt_until, SATURDAY + 11, "zehn tage")
	ok(t.people.residents.has(victim.id), "er lebt")
	var fatal: Dictionary = Saloon.shoot(t.state, t.people, shooter, victim, SATURDAY + 1, 0.05)
	ok(fatal.dead, "mit pech tot")
	ok(not t.people.residents.has(victim.id), "er ist aus dem dorf verschwunden")


func test_law_calms_the_saloon() -> void:
	var t := _village(6)
	var base: float = Saloon.brawl_chance(t.state, t.people, SATURDAY, [t.list[0], t.list[1]])
	t.state.catalog.buildings["sheriff_test"] = {"law": true, "size": [4.0, 4.0], "minutes": 10, "parts": []}
	var sheriff: int = t.state.start_site("sheriff_test", -20, 0, 0.0)
	t.state.finish_site(sheriff)
	var calm: float = Saloon.brawl_chance(t.state, t.people, SATURDAY, [t.list[0], t.list[1]])
	ok(calm < base * 0.5, "mit gesetz seltener")


func test_hot_heads_start_fights_more_often() -> void:
	var t := _village(2)
	var plain: float = Saloon.brawl_chance(t.state, t.people, SATURDAY, [t.list[0], t.list[1]])
	t.list[0].traits = ["jaehzornig"]
	ok(Saloon.brawl_chance(t.state, t.people, SATURDAY, [t.list[0], t.list[1]]) > plain, "jähzornig")


func test_the_new_fields_are_saved() -> void:
	var t := _village(1)
	var r: RefCounted = t.list[0]
	r.hangover = 9
	r.hurt_until = 14
	var copy := preload("res://sim/resident.gd").new()
	copy.from_dict(r.to_dict())
	eq(copy.hangover, 9, "kater")
	eq(copy.hurt_until, 14, "verletzt bis")


func test_a_resident_can_found_a_saloon_in_a_big_village() -> void:
	var t := _village(1)
	t.state.sites.erase(t.bar)
	for i in 44:
		t.people.add_resident(Vector2(i % 8, 10 + i / 8))
	var need: float = float(t.state.catalog.business.margin) * (t.state.wage() + Business.rent(t.state))
	ok(Business.day_profit(t.state, t.people, "saloon") >= need, "der saloon lohnt sich ab etwa 40 leuten")
	var small := _village(1)
	small.state.sites.erase(small.bar)
	ok(not Business._wanted(small.state, small.people, "saloon") or Business.day_profit(small.state, small.people, "saloon") < need, "in einem kleinen lager nicht")


func test_the_saloon_profit_comes_from_the_glasses() -> void:
	var t := _village(1)
	t.state.sites.erase(t.bar)
	for i in 39:
		t.people.add_resident(Vector2(i % 8, 10 + i / 8))
	near(Business.day_profit(t.state, t.people, "saloon"), Saloon.day_profit(t.state, t.people), 0.001, "ausschank statt verpflegung")
	ok(Saloon.day_profit(t.state, t.people) > 0.0, "gewinn je glas")


func test_nobody_opens_a_saloon_in_a_small_camp() -> void:
	var small := _village(1)
	small.state.sites.erase(small.bar)
	for i in 14:
		small.people.add_resident(Vector2(i % 8, 10 + i / 8))
	ok(not Business._wanted(small.state, small.people, "saloon"), "zu wenig leute für einen saloon")
	for i in 20:
		small.people.add_resident(Vector2(i % 8, 20 + i / 8))
	ok(Business._wanted(small.state, small.people, "saloon"), "ab dreißig")


func test_a_private_saloon_stocks_only_whiskey() -> void:
	var t := _village(1)
	for i in 44:
		t.people.add_resident(Vector2(i % 8, 10 + i / 8))
	t.state.sites[t.bar].business = {"owner": t.list[0].id, "deal": "pacht", "cash": 50.0, "broke": 0, "sales": 0.0, "season_sales": 0.0}
	t.state.storage_of(t.bar).remove("whiskey", 6)
	Business._order(t.state, t.people, t.state.sites[t.bar])
	ok(t.state.storage_of(t.bar).count("kleidung") == 0 and t.state.storage_of(t.bar).count("revolver") == 0, "keine kleidung, keine waffen im saloon")
	ok(t.state.storage_of(t.bar).count("whiskey") > 0, "whiskey wird bestellt")


func test_whoever_goes_to_the_saloon_stays_until_eleven() -> void:
	var t := _village(1)
	var r: RefCounted = t.list[0]
	t.people._bar_id = t.bar
	var day := MONDAY
	while not Saloon.visits(t.people, r, day):
		day += 7
	var late := day * 1440.0 + 22.5 * 60.0
	eq(t.people.plan(r, late), "feuer", "um halb elf noch im saloon")
	eq(t.people.plan(r, day * 1440.0 + 23.5 * 60.0), "schlafen", "ab elf schläft er")
	t.people._bar_id = -1
	eq(t.people.plan(r, late), "schlafen", "ohne saloon geht er um zehn schlafen")
	t.people._bar_id = t.bar
	var home := day
	while Saloon.visits(t.people, r, home):
		home += 1
	eq(t.people.plan(r, home * 1440.0 + 22.5 * 60.0), "schlafen", "wer nicht hingeht, schläft um zehn")

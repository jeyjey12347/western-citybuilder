extends RefCounted
## der saloon: abends trinken, kater, schlägereien und ganz selten schüsse (design 9.11).
## die zahlen sind schätzungen; ein glas war ein „bit“ (12,5 Cent), Samstag war der große Abend.

const Economy = preload("res://sim/economy.gd")

## wer hingeht, bleibt bis dahin (sonst ist um zehn schlafenszeit)
const CLOSING_HOUR := 23.0
const GLASS := 0.125
const BINGE := 5
const HANGOVER_SPEED := 0.85
## anteil der bewohner, die an einem werktag hingehen; samstags mehr
const VISIT := 0.7
const VISIT_SATURDAY := 0.9
const BRAWL_SATURDAY := 0.35
const BRAWL_WEEKDAY := 0.03
const LAW_CALM := 0.3
const HURT_BRAWL := 2
const HURT_SHOT := 10
const SHOT_SHARE := 0.04
const DEADLY := 0.2
const AVERAGE_GLASSES := 3.4
## wer sich ein glas nicht leisten kann (polster), bleibt zuhause: im schnitt geht nur jeder zweite je abend regelmäßig
const PAYING := 0.5


static func weekday(day: int) -> int:
	return day % 7


static func is_saturday(day: int) -> bool:
	return weekday(day) == 5


static func glass_price(state: RefCounted) -> float:
	return Economy.cents(GLASS * state.price_index())


## der saloon, der schnaps hat (ein fertiger, mit flaschen oder angebrochener flasche), sonst null.
static func site(state: RefCounted) -> RefCounted:
	for entry: RefCounted in state.sites.values():
		if not entry.complete() or not state.catalog.buildings[entry.building].has("pour") or entry.storage == null:
			continue
		if entry.storage.count("whiskey") > 0 or int(entry.business.get("glasses", 0)) > 0:
			return entry
	return null


## ob dort jemand für ruhe sorgt (ein fertiges gebäude mit `law`).
static func policed(state: RefCounted) -> bool:
	for entry: RefCounted in state.sites.values():
		if entry.complete() and state.catalog.buildings[entry.building].get("law", false):
			return true
	return false


static func armed(r: RefCounted) -> bool:
	return r.bought.has("revolver") or r.bought.has("gewehr")


static func _trait(people: RefCounted, r: RefCounted, key: String) -> float:
	var factor := 1.0
	for id: String in r.traits:
		factor *= float(people.trait_data(id).get(key, 1.0))
	return factor


## geht diese person an diesem abend hin? (hängt nur von tag und person ab, daher überall gleich)
static func visits(people: RefCounted, r: RefCounted, day: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 100003 + r.id * 7919
	var base := VISIT_SATURDAY if is_saturday(day) else VISIT
	return rng.randf() < minf(base * _trait(people, r, "pub"), 0.95)


static func _wish(rng: RandomNumberGenerator, day: int) -> int:
	if is_saturday(day):
		return rng.randi_range(3, 8)
	if weekday(day) == 6:
		return rng.randi_range(2, 5)
	return rng.randi_range(1, 5)


## ein abend: wer trinkt wie viel, wer sich prügelt. `day` ist der tag des abends.
static func evening(state: RefCounted, people: RefCounted, day: int) -> Dictionary:
	var result := {"drinks": 0, "fights": []}
	if site(state) == null:
		return result
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 104729 + 17
	var cushion: float = state.wage() * float(state.catalog.business.get("spend_cushion_days", 5))
	var price := glass_price(state)
	var ids: Array = people.residents.keys()
	ids.sort()
	var heavy: Array = []
	for id: int in ids:
		var r: RefCounted = people.residents[id]
		if r.test or r.away >= 0 or r.hurt_until > day or not visits(people, r, day):
			continue
		var wish := _wish(rng, day)
		var affordable := int((r.money - cushion) / maxf(price, 0.01))
		var served := drink(state, people, r, mini(wish, affordable), day)
		result.drinks += served
		if served >= BINGE:
			heavy.append(r)
	if heavy.size() >= 2:
		var first: RefCounted = heavy[rng.randi_range(0, heavy.size() - 1)]
		heavy.erase(first)
		var second: RefCounted = heavy[rng.randi_range(0, heavy.size() - 1)]
		if rng.randf() < brawl_chance(state, people, day, [first, second]):
			result.fights.append(brawl(state, people, first, second, day + 1, rng.randf()))
	return result


## schenkt `glasses` gläser aus, so weit schnaps da ist, und kassiert. gibt die getrunkenen gläser zurück.
static func drink(state: RefCounted, people: RefCounted, r: RefCounted, glasses: int, day: int) -> int:
	var bar := site(state)
	if bar == null or glasses <= 0:
		return 0
	var pour := int(state.catalog.buildings[bar.building].pour)
	var left := int(bar.business.get("glasses", 0))
	var served := 0
	for i in glasses:
		if left == 0:
			if bar.storage.remove("whiskey", 1) == 0:
				break
			left = pour
			state.note_use("whiskey", 1)
		left -= 1
		served += 1
	bar.business["glasses"] = left
	if served == 0:
		return 0
	var total := Economy.cents(served * glass_price(state))
	r.money = Economy.cents(r.money - total)
	if bar.business.has("owner"):
		bar.business.cash = Economy.cents(bar.business.cash + total)
	else:
		state.pay("saloon", total)
	if served >= BINGE:
		r.hangover = day + 1
	state.changed.emit("site", bar.id)
	return served


## wie wahrscheinlich es an diesem abend zwischen den beiden kracht.
static func brawl_chance(state: RefCounted, people: RefCounted, day: int, pair: Array) -> float:
	var chance := BRAWL_SATURDAY if is_saturday(day) else BRAWL_WEEKDAY
	for r: RefCounted in pair:
		chance *= _trait(people, r, "temper")
	if policed(state):
		chance *= LAW_CALM
	return minf(chance, 0.9)


## eine schlägerei: beide sind schlecht drauf und ein paar tage lädiert. `roll` (0 bis 1) entscheidet über einen schuss.
static func brawl(state: RefCounted, people: RefCounted, a: RefCounted, b: RefCounted, morning: int, roll: float) -> Dictionary:
	for r: RefCounted in [a, b]:
		r.opinion = maxi(r.opinion - 8, -100)
		r.hurt_until = maxi(r.hurt_until, morning + HURT_BRAWL)
	var fight := {"a": a.id, "b": b.id, "shot": false, "dead": false}
	if roll < SHOT_SHARE and (armed(a) or armed(b)):
		var shooter: RefCounted = a if armed(a) else b
		var victim: RefCounted = b if shooter == a else a
		var shot := shoot(state, people, shooter, victim, morning, roll / SHOT_SHARE)
		fight.shot = true
		fight.dead = shot.dead
		fight.shooter = shooter.id
		fight.victim = victim.id
		fight.names = [shooter.full_name(), victim.full_name()]
	else:
		fight.names = [a.full_name(), b.full_name()]
	return fight


## ein schuss: der getroffene liegt zehn tage, mit pech stirbt er (`roll` unter 0,2).
static func shoot(state: RefCounted, people: RefCounted, shooter: RefCounted, victim: RefCounted, morning: int, roll: float) -> Dictionary:
	shooter.opinion = maxi(shooter.opinion - 10, -100)
	victim.hurt_until = maxi(victim.hurt_until, morning + HURT_SHOT)
	var dead := roll < DEADLY
	if dead:
		people.remove_resident(victim.id)
	return {"shot": true, "dead": dead, "shooter": shooter.id, "victim": victim.id}


## was ein saloon an einem tag ungefähr abwirft, bevor jemand ihn aufmacht.
static func day_profit(state: RefCounted, people: RefCounted) -> float:
	var per_glass := glass_price(state) - Economy.buy_price(state, "whiskey") / float(state.catalog.buildings.saloon.pour)
	return people.eaters() * VISIT * AVERAGE_GLASSES * per_glass * PAYING

extends RefCounted
## deine bank (design 9.6): einlagen, ein kredit, pfändung.

const Economy = preload("res://sim/economy.gd")
const Town = preload("res://sim/town.gd")


static func _data(state: RefCounted, key: String) -> float:
	return float(state.catalog.bank[key])


## steht irgendwo ein fertiges bankhaus?
static func available(state: RefCounted) -> bool:
	for site: RefCounted in state.sites.values():
		if state.catalog.buildings[site.building].get("bank", false) and site.complete():
			return true
	return false


static func deposit(state: RefCounted, amount: float) -> String:
	if not available(state):
		return "BANK_NONE"
	amount = Economy.cents(amount)
	if amount <= 0.0 or amount > Economy.cents(state.money) + 0.001:
		return "BANK_NO_MONEY"
	state.pay("bank", -amount)
	state.bank.deposit += amount
	return ""


static func withdraw(state: RefCounted, amount: float) -> String:
	if not available(state):
		return "BANK_NONE"
	amount = Economy.cents(amount)
	if amount <= 0.0 or amount > Economy.cents(state.bank.deposit) + 0.001:
		return "BANK_NO_DEPOSIT"
	state.bank.deposit -= amount
	state.pay("bank", amount)
	return ""


## dein reinvermögen: geld, einlage und der wert deiner eigenen häuser, abzüglich schulden.
static func net_worth(state: RefCounted) -> float:
	var total: float = state.money + state.bank.deposit - state.bank.loan
	for site: RefCounted in state.sites.values():
		if site.complete() and not state.is_private(site.id):
			total += Town.value(state, site)
	return total


## wie viel du noch leihen darfst: schulden bis zur hälfte des vermögens.
static func limit(state: RefCounted) -> float:
	return maxf(0.0, _data(state, "loan_share") * net_worth(state) - state.bank.loan)


## zinssatz im jahr: je besser die mittlere meinung, desto niedriger.
static func loan_rate(state: RefCounted, people: RefCounted) -> float:
	var total := 0.0
	var count := 0
	for r: RefCounted in people.residents.values():
		if not r.test:
			total += r.opinion
			count += 1
	var average := total / count if count > 0 else 0.0
	var best := _data(state, "loan_rate_best")
	return best + (100.0 - clampf(average, -100.0, 100.0)) / 200.0 * (_data(state, "loan_rate_worst") - best)


static func borrow(state: RefCounted, people: RefCounted, amount: float) -> String:
	if not available(state):
		return "BANK_NONE"
	if state.bank.seized:
		return "BANK_SEIZED"
	amount = Economy.cents(amount)
	if amount <= 0.0 or amount > Economy.cents(limit(state)) + 0.001:
		return "BANK_LIMIT"
	var rate := loan_rate(state, people)
	if state.bank.loan <= 0.0:
		state.bank.paid_day = state.day
		state.bank.warned = false
		state.bank.rate = rate
	else:
		state.bank.rate = (state.bank.loan * state.bank.rate + amount * rate) / (state.bank.loan + amount)
	state.bank.loan += amount
	state.pay("bank", amount)
	return ""


## kann die bank gerade `need` leihen, und darf sie von selbst?
static func can_cover(state: RefCounted, need: float) -> bool:
	return state.bank.get("auto", false) and available(state) and not state.bank.seized and limit(state) + 0.0001 >= need


## die kasse ist leer: die bank leiht den bedarf, gleich für ein paar tage lohn, soweit die grenze reicht.
static func cover(state: RefCounted, people: RefCounted, need: float) -> bool:
	if not can_cover(state, need):
		return false
	var cushion: float = float(state.catalog.growth.wage_days) * state.wage() * people.eaters()
	var amount := Economy.cents(minf(maxf(need, cushion), limit(state)))
	return borrow(state, people, amount) == ""


static func repay(state: RefCounted, amount: float) -> String:
	if state.bank.loan <= 0.0:
		return "BANK_NO_LOAN"
	var pay := minf(minf(Economy.cents(amount), Economy.cents(state.bank.loan)), Economy.cents(state.money))
	if pay <= 0.0:
		return "BANK_NO_MONEY"
	state.pay("bank", -pay)
	state.bank.loan -= pay
	state.bank.paid_day = state.day
	state.bank.warned = false
	if state.bank.loan < 0.005:
		state.bank.loan = 0.0
		state.bank.seized = false
	return ""


## ein tag zinsen, mahnung und pfändung. gibt die ereignisse zurück.
static func daily(state: RefCounted, people: RefCounted, day: int) -> Array:
	var events: Array = []
	var year := float(state.catalog.days_per_year)
	if state.bank.get("auto", false) and state.bank.loan > 0.0:
		var spare: float = state.money - 2.0 * float(state.catalog.growth.wage_days) * state.wage() * people.eaters()
		if spare > 0.005:
			repay(state, spare)
	state.bank.deposit *= 1.0 + _data(state, "deposit_rate") / 100.0 / year
	if state.bank.loan <= 0.0:
		return events
	state.bank.loan *= 1.0 + state.bank.rate / 100.0 / year
	var unpaid: int = day - int(state.bank.paid_day)
	if unpaid >= int(_data(state, "foreclose_days")):
		var amount := minf(state.bank.loan, state.bank.deposit + state.money)
		var from_deposit := minf(amount, state.bank.deposit)
		state.bank.deposit -= from_deposit
		state.pay("bank", -(amount - from_deposit))
		state.bank.loan -= amount
		state.bank.seized = true
		state.bank.paid_day = day
		state.bank.warned = false
		events.append({"kind": "foreclosed", "amount": amount})
	elif unpaid >= int(_data(state, "warn_days")) and not state.bank.warned:
		state.bank.warned = true
		events.append({"kind": "warning", "amount": state.bank.loan})
	return events

class_name CoffeeOrders
extends RefCounted
## The Ice Point's orders (slice 425): who orders what, what a pour is worth.
## Pure and static: an order is worked out from the world seed, the day and the
## ticket number, so the host and every guest read the same one. All numbers are
## in data/coffee_truck.json.

## The most orders a saved book may name for one player. Far above any daily limit, so lowering
## the limits in the data never makes an old save unreadable.
const BOOK_COUNT_MAX: int = 1000


static func _num(key: String, fallback: float) -> float:
	return float(CoffeeTruck.row("orders").get(key, fallback))


static func cup_ml() -> int:
	return int(_num("cup_ml", 400.0))


static func tolerance_ml() -> int:
	return int(_num("tolerance_ml", 10.0))


## A pour this near every line (twice the tolerance) still earns the small tip.
static func close_ml() -> int:
	return tolerance_ml() * int(_num("close_factor", 2.0))


static func base_cr() -> int:
	return int(_num("base_cr", 5.0))


static func per_player_day() -> int:
	return int(_num("per_player_day", 6.0))


static func per_farm_day() -> int:
	return int(_num("per_farm_day", 12.0))


static func ticket_s() -> float:
	return _num("ticket_s", 90.0)


static func min_serve_s() -> float:
	return _num("min_serve_s", 3.0)


static func shift_max() -> int:
	return int(_num("shift_max", 3.0))


## How near the hatch a player must stand to ask for an order or a drink (m).
static func reach_m() -> float:
	return _num("reach_m", 5.0)


## How near the hatch E talks to Maple, and how near a stop post E reads the timetable (m).
static func talk_m() -> float:
	return _num("talk_m", 3.0)


static func post_m() -> float:
	return _num("post_m", 3.0)


static func iced_price() -> int:
	return int(float(CoffeeTruck.row("menu").get("iced_cr", 5.0)))


static func rise_ml_s() -> float:
	return _num("rise_ml_s", 40.0)


## The most one order can pay: base plus the full tip.
static func best_pay() -> int:
	return base_cr() + int(_num("tip_cr", 3.0))


static func customers() -> Array:
	var raw: Variant = CoffeeTruck.row("vendor").get("customers", [])
	return raw if raw is Array else []


## Who can turn up on `day`: a customer with "every_days" (the auditor) only on those days.
static func customers_on(day: int) -> Array:
	return customers().filter(func(who: Dictionary) -> bool:
		var every: int = int(who.get("every_days", 0))
		return every <= 0 or (day > 0 and day % every == 0))


static func _drinks() -> Array:
	var raw: Variant = CoffeeTruck.row("orders").get("drinks", [])
	return raw if raw is Array else []


static func _hash(world_seed: int, day: int, number: int, salt: String) -> int:
	return ("%d:%d:%d:%s" % [world_seed, day, number, salt]).sha256_text().left(7).hex_to_int()


## The order for ticket `number` on `day`: {number, customer, customer_id,
## drink, steps:[{what, to_ml}], line, thanks, shrug}. Steps are fill lines
## counted from the bottom of the cup; ice first, then coffee, then milk and
## syrup or neither.
static func order(world_seed: int, day: int, number: int) -> Dictionary:
	var people: Array = customers_on(day)
	var drinks: Array = _drinks()
	if people.is_empty() or drinks.is_empty():
		return {}
	var who: Dictionary = people[_hash(world_seed, day, number, "who") % people.size()]
	var drink: Dictionary = drinks[_hash(world_seed, day, number, "drink") % drinks.size()]
	var steps: Array = []
	for step: Dictionary in drink["steps"]:
		steps.append({"what": str(step["what"]), "to_ml": int(step["to_ml"])})
	return {
		"number": number,
		"customer": str(who["name"]),
		"customer_id": str(who["id"]),
		"drink": str(drink["name"]),
		"steps": steps,
		"line": _pick(who["lines"], _hash(world_seed, day, number, "line")),
		"thanks": _pick(who["thanks"], _hash(world_seed, day, number, "thanks")),
		"shrug": _pick(who["shrug"], _hash(world_seed, day, number, "shrug")),
	}


static func _pick(variants: Variant, roll: int) -> String:
	if variants is Array and not (variants as Array).is_empty():
		return str((variants as Array)[roll % (variants as Array).size()])
	return ""


## The levels as one short text, "100.0,300.5": the form a guest sends them in.
static func pour_text(levels: Array) -> String:
	var parts: PackedStringArray = []
	for level: Variant in levels:
		parts.append("%.2f" % float(level))
	return ",".join(parts)


## Levels from `pour_text`, or [] when the text is not plain numbers.
static func parse_pour(text: String) -> Array:
	var out: Array = []
	if text.length() > 60:
		return out
	for part: String in text.split(","):
		if not part.is_valid_float():
			return []
		out.append(part.to_float())
	return out


## Whether `poured` (the level after each step, in mL) is a pour this order can
## have: one number per step, finite, rising, inside the cup. The host checks
## this before it pays anything.
static func poured_ok(order: Dictionary, poured: Variant) -> bool:
	if not (poured is Array) or order.is_empty():
		return false
	var levels: Array = poured
	if levels.size() != (order["steps"] as Array).size():
		return false
	var last: float = 0.0
	for level: Variant in levels:
		if typeof(level) != TYPE_INT and typeof(level) != TYPE_FLOAT:
			return false
		var value: float = float(level)
		if not is_finite(value) or value < last or value > float(cup_ml()):
			return false
		last = value
	return true


## How far each pour was from its line, in mL (always 0 or more).
static func errors(order: Dictionary, poured: Array) -> Array:
	var out: Array = []
	var steps: Array = order["steps"]
	for i: int in steps.size():
		out.append(absf(float(poured[i]) - float(steps[i]["to_ml"])))
	return out


## {in_spec, close}: in spec when every pour is within the tolerance of its
## line; close when every pour is within twice that.
static func grade(order: Dictionary, poured: Array) -> Dictionary:
	if not poured_ok(order, poured):
		return {"in_spec": false, "close": false}
	var worst: float = 0.0
	for miss: float in errors(order, poured):
		worst = maxf(worst, miss)
	return {"in_spec": worst <= float(tolerance_ml()), "close": worst <= float(close_ml())}


## {pay, tip, in_spec}: the base always, plus the tip for a good pour. Never
## below the base. A bad `poured` earns the base and no tip (the host refuses
## those before it gets here).
static func pay(order: Dictionary, poured: Array) -> Dictionary:
	var graded: Dictionary = grade(order, poured)
	var tip: int = 0
	if graded["in_spec"]:
		tip = int(_num("tip_cr", 3.0))
	elif graded["close"]:
		tip = int(_num("close_tip_cr", 1.0))
	return {"pay": base_cr() + tip, "tip": tip, "in_spec": graded["in_spec"]}


## What Maple pours when the mini-game is off or skipped: every line missed by
## three tolerances, so it is base pay and never a tip.
static func seller_pour(order: Dictionary) -> Array:
	var out: Array = []
	var miss: float = float(tolerance_ml() * 3)
	var last: float = 0.0
	for step: Dictionary in order["steps"]:
		var level: float = maxf(last, float(step["to_ml"]) - miss)
		out.append(level)
		last = level
	return out


## Maple's line of the day: a hash of the seed and day, as the cast's daily rolls.
static func daily_line(world_seed: int, day: int) -> String:
	var lines: Variant = CoffeeTruck.row("vendor").get("daily", [])
	# Her old first name stays in the hash, so each day keeps the line it had.
	return _pick(lines, ("%d:%d:posy" % [world_seed, day]).sha256_text().left(7).hex_to_int())


## One of Maple's short lines ("buy", "poor", "limit", "shift_done", "in_spec",
## "off_spec", "closed", "far", "busy").
static func say(key: String) -> String:
	var table: Variant = CoffeeTruck.row("vendor").get("say", {})
	return str((table as Dictionary).get(key, "")) if table is Dictionary else ""


## "" when `book` (the saved coffee_book) is sane, else what is wrong with it.
static func book_problem(book: Variant) -> String:
	if not (book is Dictionary):
		return "'coffee_book' is not a dictionary."
	var data: Dictionary = book
	if data.is_empty():
		return ""
	for key: String in ["day", "next"]:
		if typeof(data.get(key)) != TYPE_INT or int(data[key]) < 0 or int(data[key]) > 1000000000:
			return "'coffee_book' has a bad '%s'." % key
	var served: Variant = data.get("served")
	if not (served is Dictionary) or (served as Dictionary).size() > 64:
		return "'coffee_book' has a bad 'served'."
	for who: Variant in (served as Dictionary).keys():
		var count: Variant = (served as Dictionary)[who]
		if typeof(who) != TYPE_STRING or typeof(count) != TYPE_INT or int(count) < 0 or int(count) > BOOK_COUNT_MAX:
			return "'coffee_book' has a bad count."
	return ""

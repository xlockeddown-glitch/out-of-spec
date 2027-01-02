class_name GemOrders
extends RefCounted

const KEY := "@orders"
const BUYER := "diner"
const FILLED := "Somebody already filled that order."
const CLOSED := "That order has ended. Check the board for today's orders."
const CUT := "Cut the stone before you bring it to the counter."
const NOT_YET: int = 1 << 40
const WEIGH := "Weigh the cut stone at the carat balance first."

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gem_orders.json"))


## Where the last walk of the notes stopped, so the next day asked for carries on from there
## and not from the farm's first. Each note depends on the ones before it.
static var _walk: Dictionary = {}
## How many notes have been put up, for the test that the work does not grow with the farm's age.
static var posted: int = 0


## The orders on this farm's board. Until somebody has shown the farm how to sift grit it has no river gems,
## so the notes that go up by then ask only for stones from its own ore pockets. A note that is up stays as
## it is: the day the farm learned it (ShownFirst) is saved, and the host and the guests have the same one.
static func board_for(farm: Node, day: int) -> Array[Dictionary]:
	var now: Dictionary = ShownFirst.entry(farm)
	if now.is_empty():
		return board(farm.world_seed, day)
	return board(farm.world_seed, day, now.from, now.known.get("grit_sieve", NOT_YET))


## Notes that go up from `dry_from` to `dry_to` ask for no river gem.
static func board(seed_value: int, day: int, dry_from: int = 0, dry_to: int = -1) -> Array[Dictionary]:
	var duration: int = int(data.duration)
	var offsets: Array = data.offsets
	var kinds: Array = data.orders.keys()
	var key: Array = [seed_value, data.hash(), dry_from, dry_to]
	if _walk.get("key") != key or day < int(_walk.day):
		var none: Array[Dictionary] = []
		none.resize(offsets.size())
		_walk = {"key": key, "day": -int(offsets.max()) - 1, "up": none}
	var up: Array[Dictionary] = _walk.up
	# Walk the notes in the order they went up, so each one can steer clear of the two beside it.
	# A note then stays the same all week, on the host, on a guest and after a reload.
	for start: int in range(int(_walk.day) + 1, day + 1):
		for slot: int in offsets.size():
			if posmod(start + int(offsets[slot]), duration) == 0:
				up[slot] = _posted(seed_value, slot, kinds[slot], start, up, start >= dry_from and start <= dry_to)
	_walk.day = day
	var orders: Array[Dictionary] = []
	for slot: int in up.size():
		var order: Dictionary = up[slot]
		orders.append(order.note.merged({
			"id": "%d/%d" % [slot, order.start], "kind": kinds[slot],
			"days": int(order.start) + duration - day, "bonus": float(data.bonus[kinds[slot]])
		}))
	return orders


## The note a slot puts up on `start`. It is the seed's own pick, unless that asks for the same
## person or gem as another note on the board; then it is the next one along that doesn't.
static func _posted(seed_value: int, slot: int, kind: String, start: int, up: Array[Dictionary], dry: bool = false) -> Dictionary:
	posted += 1
	var choices: Array = data.orders[kind]
	if dry:
		choices = data.before_sieves.get(kind, []) + choices.filter(func(order: Dictionary) -> bool:
			return Gems.data().gems[order.gem].places.has(Gems.POCKET_PLACE))
	var period: int = floori(float(start + int(data.offsets[slot])) / int(data.duration))
	# Late orders sit last in their list, so the early ones are its first part.
	var early: int = choices.filter(func(order: Dictionary) -> bool: return not order.get("late", false)).size()
	var stream := ZoneDepth.stream(seed_value, "gem_orders", slot, 0)
	# A seeded starting point keeps each person's note off the board for a full rotation.
	var pick := posmod(period + ZoneDepth.draw(stream, 0, early), early)
	var count := early
	# The first period that starts on or after from_day opens the whole list, on a late
	# order, so the note that was just up can't come back at the change.
	var first_late := ceili(float(int(data.from_day) + int(data.offsets[slot])) / int(data.duration))
	if period >= first_late:
		count = choices.size()
		pick = posmod(period - first_late + early + ZoneDepth.draw(stream, 1, maxi(count - early, 1)), count)
	var before: Dictionary = up[slot].get("note", {})
	for step: int in count:
		var note: Dictionary = choices[(pick + step) % count]
		if note.get("note") != before.get("note") and not _clashes(note, kind, slot, up):
			return {"note": note, "start": start}
	return {"note": choices[pick], "start": start}


static func _clashes(note: Dictionary, kind: String, slot: int, up: Array[Dictionary]) -> bool:
	var kinds: Array = data.orders.keys()
	for other: int in up.size():
		if other == slot or up[other].is_empty():
			continue
		var there: Dictionary = up[other].note
		# A measurement note never shows its gem, so only its person can repeat.
		if note.person == there.person or (kind != "measurement" and kinds[other] != "measurement" and note.gem == there.gem):
			return true
	return false


static func wanted(order: Dictionary) -> String:
	match order.kind:
		"name":
			return "Please bring %s, cut to at least %s carats." % [
				Gems.with_article(order.gem), SP811.number(float(order.min_tenths) / 10.0, 1)]
		"quality":
			return "Please bring %s with a cut grade of at least %d." % [Gems.with_article(order.gem), order.min_grade]
		_:
			return "Please bring a cut %s stone with a measured density %s %s." % [
				order.color, "above" if order.above else "below", CaratBalance.said(int(order.density))]


## A measurement order shows the shared rough picture, so the card never says which gem would do.
static func picture(order: Dictionary) -> Texture2D:
	if order.kind == "measurement":
		return Gems.picture_of({"gem": order.gem})
	return Gems.picture_of({"gem": order.gem, "named": order.gem, "cut_grade": order.get("min_grade", 0)})


static func problem(order: Dictionary, row: Dictionary) -> String:
	if not row.has("cut_grade"):
		return CUT
	if order.kind == "measurement":
		if Gems.rough(row.named) != order.rough:
			return "The order asks for a %s stone." % order.color
		if not Gems.weighed(row):
			return WEIGH
		var density: int = int(row.density)
		var limit: int = int(order.density)
		if (order.above and density <= limit) or (not order.above and density >= limit):
			return "The measured density is %s. The order asks for a density %s %s." % [
				CaratBalance.said(density), "above" if order.above else "below", CaratBalance.said(limit)]
		return ""
	if row.named != order.gem:
		return "The order asks for %s." % Gems.with_article(order.gem)
	if order.has("min_tenths") and Gems.tenths(row) < int(order.min_tenths):
		var least := SP811.number(float(order.min_tenths) / 10.0, 1)
		# A rounded weight could read heavier than the order asks for.
		if not Gems.weighed(row):
			return "This one is too light. The order asks for at least %s carats." % least
		return "This one weighs %s. The order asks for at least %s carats." % [Gems.carats(row), least]
	if order.has("min_grade") and int(row.cut_grade) < int(order.min_grade):
		return "This one has a cut grade of %d. The order asks for at least %d." % [row.cut_grade, order.min_grade]
	return ""


static func pay(order: Dictionary, row: Dictionary) -> int:
	return roundi(Gems.price(row) * float(order.bonus))


static func fill(farm: Node, who: String, buyer: String, id: String, seen: String) -> Dictionary:
	if buyer != BUYER:
		return Fishing._no_sale("Take gem orders to Dot's counter.")
	var day := GameClock.get_day_index()
	for order: Dictionary in board_for(farm, day):
		if order.id != id:
			continue
		if farm.gem_orders_filled.has(id):
			return Fishing._no_sale(FILLED)
		var rows := Gems.pouch(farm, who)
		var index := rows.find_custom(func(row: Dictionary) -> bool: return Gems.stamp(row) == seen)
		if index < 0:
			return Fishing._no_sale(Gems.STALE_TEXT)
		var row: Dictionary = rows[index]
		var wrong := Gems.clear_wrong_name(farm, row)
		if wrong != "":
			return Fishing._no_sale(wrong)
		var why := problem(order, row)
		if why != "":
			return Fishing._no_sale(why)
		var credits := pay(order, row)
		expire(farm, day, false)
		Gems._remove_stone(farm, who, rows, index)
		farm.gem_state.get_or_add(KEY, {})[id] = who
		farm.add_credits(credits)
		farm.add_skill_xp(who, "prospecting", int(data.prospecting_xp))
		farm.gem_pouch_changed.emit()
		return {"ok": true, "reason": "", "credits": credits, "sold": []}
	return Fishing._no_sale(CLOSED)


static func expire(farm: Node, day: int, tell: bool = true) -> void:
	var current := current_fills(farm.gem_orders_filled, day)
	if current.size() != farm.gem_orders_filled.size():
		farm.gem_orders_filled = current
		if tell:
			farm.gem_pouch_changed.emit()


## Only the shape is checked. An entry the present schedule has no place for is dropped by
## current_fills, so that changing the data never makes a farm unloadable.
static func state_problem(saved: Variant) -> String:
	if not saved is Dictionary or saved.size() > int(data.save_cap):
		return "has filled orders that are not a short dictionary."
	for id: Variant in saved:
		var who: Variant = saved[id]
		if not id is String or id.length() > CoopSession.MAX_TEXT or id.get_slice_count("/") != 2 \
				or not who is String or who.length() > CoopSession.MAX_TEXT or not who.begins_with("player_"):
			return "has a filled order with an invalid order or player id."
		var slot := int(id.get_slice("/", 0))
		var start := int(id.get_slice("/", 1))
		var number := int(who.trim_prefix("player_"))
		if id != "%d/%d" % [slot, start] or slot < 0 or number < 1 or who != "player_%d" % number:
			return "has a filled order with an invalid order or player id."
	return ""


## Whether the order `id` is on the board on `day`, as the data has the schedule now.
static func is_open(id: String, day: int) -> bool:
	var slot := int(id.get_slice("/", 0))
	if slot >= data.offsets.size():
		return false
	var start := int(id.get_slice("/", 1))
	var duration := int(data.duration)
	return posmod(start + int(data.offsets[slot]), duration) == 0 and start <= day and start > day - duration


static func current_fills(saved: Dictionary, day: int) -> Dictionary:
	var current := {}
	for id: String in saved:
		if is_open(id, day):
			current[id] = saved[id]
	return current

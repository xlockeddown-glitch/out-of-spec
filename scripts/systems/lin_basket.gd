class_name LinBasket
extends RefCounted
## Dr. Lin's big basket in Bram's bay (slice 1181): every few days a list of three or four
## different things for somebody, which every player can put things in for more than her normal price.
##
## The farm keeps the list (GameState.basket_state), because what it may ask for depends on what
## the farm could do on the day it was written:
##   first: the day of basket 0        n: which basket this is        filled: how many were filled
##   note, rows: this list             next: {note, rows}: the one after it, for planting ahead
## A row is {kind, what, need, by}: kind is crop, dish, fish (any) or gem; `by` is how many each player brought.
## Only the host changes it, and every press names what the player saw (see offer), so a late or
## second press never takes or pays for anything.

## Saved and synced inside gem_state, because SAVED_LATER may not grow.
const KEY := "@basket"
const ENDED := "That list is gone. Look at the new one on the basket."
const DONE := "Somebody already put the last of those in."
const CHANGED := "Something changed since you looked. Check the line and press again."
const KINDS: Array[String] = ["crop", "dish", "fish", "gem"]
## More rows, or a bigger number in one, than any list can have.
const MAX_ROWS: int = 6
const MAX_COUNT: int = 100000

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/lin_baskets.json"))


static func is_open(farm: Node) -> bool:
	return not farm.basket_state.is_empty()


static func sold_in_spec(farm: Node) -> int:
	var total: int = 0
	for id: Variant in farm.crops_sold_in_spec:
		total += int(farm.crops_sold_in_spec[id])
	return total


static func need_left(row: Dictionary) -> int:
	return maxi(0, int(row.need) - inside(row))


static func inside(row: Dictionary) -> int:
	var total: int = 0
	for who: Variant in row.by:
		total += int(row.by[who])
	return total


static func is_full(state: Dictionary) -> bool:
	return not state.is_empty() and (state.rows as Array).all(func(row: Dictionary) -> bool: return need_left(row) == 0)


## How full the basket is, 0 to 1: every line counts the same.
static func fullness(state: Dictionary) -> float:
	var total: float = 0.0
	for row: Dictionary in state.get("rows", []):
		total += float(inside(row)) / maxi(1, int(row.need))
	return total / maxi(1, (state.get("rows", []) as Array).size())


## Days until the next list, 1 on this one's last day.
static func days_left(state: Dictionary, day: int) -> int:
	return maxi(1, int(state.first) + (int(state.n) + 1) * int(data.period_days) - day)


# --- Writing the lists ---------------------------------------------------------

## Host, each morning: hangs up the first list, or the next one once its day has come.
static func dawn(farm: Node, day: int) -> void:
	var state: Dictionary = farm.basket_state
	var started: bool = not state.is_empty()
	if not started:
		if sold_in_spec(farm) < int(data.start_after):
			return
		state = {"first": day, "n": 0, "filled": 0}.merged(_list(farm, 0, []))
	else:
		var n: int = floori(float(day - int(state.first)) / int(data.period_days))
		if n == int(state.n):
			return
		if n < 0:  # the clock was set back
			state.first = day
			n = 0
		var fresh: Dictionary = state.next if n == int(state.n) + 1 else _list(farm, n, [])
		state.n = n
		state.note = fresh.note
		state.rows = fresh.rows
	state.next = _list(farm, int(state.n) + 1, state.rows)
	farm.basket_state = state
	farm.gem_pouch_changed.emit()
	if not started:
		farm.post_phone("LIN: " + str(data.intro))
	farm.post_phone("LIN: %s The list is %s. You have %s days." % [note_text(state), _listed(state.rows), SP811.integer(int(data.period_days))])


static func _list(farm: Node, n: int, before: Array) -> Dictionary:
	var stream: int = ZoneDepth.stream(farm.world_seed, "lin_basket", 0, n)
	var notes: int = (data.notes as Array).size()
	var start: int = ZoneDepth.draw(ZoneDepth.stream(farm.world_seed, "lin_basket_notes", 0, 0), 0, notes)
	var had: Array = before.map(func(row: Dictionary) -> String: return str(row.what))
	var rows: Array = []
	var crops: Array = farm.crop_ids()
	# The two crops of the last list rest for one.
	var fresh: Array = crops.filter(func(id: String) -> bool: return not id in had)
	var total: int = clampi(roundi(farm.tilled_cells.size() * float(data.field_share)), int(data.crops_least), int(data.crops_most))
	var first: int = ceili(total * (0.4 + 0.05 * ZoneDepth.draw(stream, 1, 5)))
	for need: int in [first, total - first]:
		if fresh.is_empty():
			break
		rows.append(_row("crop", fresh.pop_at(ZoneDepth.draw(stream, 2 + rows.size(), fresh.size())), need))
	var extras: Array = []
	var dishes: Array = dishes_known(farm).filter(func(id: String) -> bool: return not id in had)
	if not dishes.is_empty():
		extras.append(_row("dish", dishes[ZoneDepth.draw(stream, 5, dishes.size())], int(data.dishes)))
	if farm.fish_log.values().any(func(log: Variant) -> bool: return log is Dictionary and not log.is_empty()):
		extras.append(_row("fish", "", 1))
	if has_cut_gems(farm) and ZoneDepth.draw(stream, 6, 100) < int(data.gem_chance):
		var gems: Array = early_gems()
		if extras.size() > 1:
			extras.remove_at(ZoneDepth.draw(stream, 7, extras.size()))
		extras.append(_row("gem", gems[ZoneDepth.draw(stream, 8, gems.size())], 1))
	if extras.is_empty() and not fresh.is_empty():
		extras.append(_row("crop", fresh[ZoneDepth.draw(stream, 9, fresh.size())], int(data.crops_least) / 2))
	return {"note": posmod(start + n, notes), "rows": rows + extras}


static func _row(kind: String, what: String, need: int) -> Dictionary:
	return {"kind": kind, "what": what, "need": need, "by": {}}


## The dishes somebody on the farm can cook from crops alone.
static func dishes_known(farm: Node) -> Array:
	var cooks: Array = farm.recipes_known.keys()
	for who: String in farm.players_present():
		if not who in cooks:
			cooks.append(who)
	var crops: Array = farm.crop_ids()
	return Cooking.recipe_ids().filter(func(id: String) -> bool:
		return Cooking.slots(Cooking.recipe(id)).all(func(item: String) -> bool: return item in crops) \
			and cooks.any(func(who: String) -> bool: return Cooking.is_known(farm, who, id)))


## Whether anybody here has cut a stone: until then no list asks for one.
static func has_cut_gems(farm: Node) -> bool:
	if not farm.gem_orders_filled.is_empty():
		return true
	for who: Variant in farm.gem_state:
		if str(who).begins_with("player_") and Gems.pouch(farm, who).any(func(row: Dictionary) -> bool: return row.has("cut_grade")):
			return true
	return farm.gem_case.values().any(func(row: Variant) -> bool: return row is Dictionary and row.has("cut_grade"))


## The gems that turn up on the farm and at the river, as in Dot's gem orders.
static func early_gems() -> Array:
	var kinds: Dictionary = Gems.data().gems
	return kinds.keys().filter(func(id: String) -> bool:
		return GemOrders.data.early_places.any(func(place: String) -> bool: return kinds[id].places.has(place)))


# --- Words ------------------------------------------------------------------------

static func note_text(list: Dictionary) -> String:
	return str(data.notes[posmod(int(list.note), (data.notes as Array).size())])


static func row_name(row: Dictionary) -> String:
	match str(row.kind):
		"crop": return GameState.crop_name(row.what)
		"dish": return Cooking.dish_name(row.what)
		"gem": return "Cut " + str(Gems.data().gems[row.what].name).to_lower()
	return "Any fish"


static func _listed(rows: Array) -> String:
	var parts: PackedStringArray = []
	for row: Dictionary in rows:
		match str(row.kind):
			"fish": parts.append("a fish")
			"gem": parts.append("a cut " + str(Gems.data().gems[row.what].name).to_lower())
			_: parts.append("%s %s" % [SP811.integer(int(row.need)), row_name(row)])
	return joined(parts)


static func joined(parts: PackedStringArray) -> String:
	if parts.size() < 2:
		return "".join(parts)
	return ", ".join(parts.slice(0, -1)) + " and " + parts[-1]


## "12 Lensberry, 8 Biscuit Reed and a fish", for the list after this one.
static func next_text(state: Dictionary) -> String:
	return _listed(state.next.rows)


# --- Putting things in ----------------------------------------------------------------

## What `who` can put in line `slot` now: { count, pay, seen, why, name }. `seen` goes back with
## the press, and the host refuses it once the line, the count, the price or the thing has changed.
static func offer(farm: Node, who: String, slot: int) -> Dictionary:
	var row: Dictionary = farm.basket_state.rows[slot]
	var out: Dictionary = {"count": 0, "pay": 0, "seen": "", "why": "", "name": "", "items": [], "what": ""}
	var left: int = need_left(row)
	if left == 0:
		out.why = DONE
		return out
	match str(row.kind):
		"crop": _offer_crop(farm, who, row, left, out)
		"dish": _offer_dish(farm, who, row, left, out)
		"fish": _offer_fish(farm, who, out)
		"gem": _offer_gem(farm, who, row, out)
	if out.why == "":
		out.seen = "%d|%d|%d|%d" % [inside(row), out.count, out.pay, str(out.what).hash()]
	return out


## What one of them pays `who` at most, or 0 when that depends on which one it is.
static func each(farm: Node, who: String, row: Dictionary) -> int:
	match str(row.kind):
		"crop": return roundi(farm.lin_pays({"crop_id": row.what, "in_spec": true}, who) * float(data.bonus))
		"dish": return roundi(Cooking.dish_price(row.what, "diner", 0) * float(data.bonus))
	return 0


## The best-paid of them first. `items` are places in the harvest bin. They are not part of
## `seen`: a friend may pick more while this player looks, as long as the count and the pay hold.
static func _offer_crop(farm: Node, who: String, row: Dictionary, left: int, out: Dictionary) -> void:
	var found: Array = []
	for i: int in farm.harvest_bin.size():
		var entry: Dictionary = farm.harvest_bin[i]
		if not entry.has("gift_id") and str(entry.get("crop_id", "")) == str(row.what):
			found.append([farm.lin_pays(entry, who), i])
	if found.is_empty():
		out.why = "You have none in the harvest bin."
		return
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for pair: Array in found.slice(0, left):
		out.items.append(pair[1])
		out.pay += maxi(0, roundi(pair[0] * float(data.bonus)) - int(farm.harvest_bin[pair[1]].get("advance", 0)))
	out.count = out.items.size()


static func _offer_dish(farm: Node, who: String, row: Dictionary, left: int, out: Dictionary) -> void:
	out.count = mini(left, int(farm.dishes_held.get(who, {}).get(row.what, 0)))
	if out.count < 1:
		out.count = 0
		out.why = "You are not carrying any. Cook it in the dome kitchen."
		return
	out.pay = out.count * each(farm, who, row)


## The plainest fish they have, never a marked one: somebody's best catch is not for a basket.
static func _offer_fish(farm: Node, who: String, out: Dictionary) -> void:
	var fish: Array = Fishing.fish_items(farm, who).filter(func(one: Dictionary) -> bool:
		return not Fishing.is_old_one(farm, one.id) and not Fishing.species(one.species).has("page"))
	if fish.is_empty():
		out.why = "You have no fish with you."
		return
	out.items = [fish[-1].id]
	out.what = fish[-1].id
	out.name = fish[-1].name
	out.count = 1
	out.pay = roundi(int(fish[-1].value) * float(data.bonus))


static func _offer_gem(farm: Node, who: String, row: Dictionary, out: Dictionary) -> void:
	for stone: Dictionary in Gems.pouch(farm, who):
		if stone.has("cut_grade") and stone.get("named", "") == row.what:
			var pays: int = roundi(Gems.price(stone) * float(data.bonus))
			if out.count == 0 or pays < out.pay:
				out.items = [Gems.stamp(stone)]
				out.what = out.items[0]
				out.name = "%s, %s" % [Gems.label(stone), Gems.carats(stone)]
				out.count = 1
				out.pay = pays
	if out.count == 0:
		out.why = "You need one that is cut and has its name."


## Host: puts what `who` saw on line `slot` of list `n` into the basket and pays for it. "" or why not.
static func put(farm: Node, who: String, n: int, slot: int, seen: String) -> String:
	var state: Dictionary = farm.basket_state
	if state.is_empty() or n != int(state.n) or slot < 0 or slot >= state.rows.size():
		return ENDED
	var deal: Dictionary = offer(farm, who, slot)
	if deal.why != "":
		return deal.why
	if deal.seen != seen:
		return CHANGED
	var row: Dictionary = state.rows[slot]
	match str(row.kind):
		"crop":
			_take_crops(farm, who, deal.items)
		"dish":
			for i: int in deal.count:
				farm._take_dish(row.what, who)
			farm.cooking_changed.emit()
		"fish":
			Fishing.take_fish(farm, who, deal.items[0])
			farm._count_quest_action(who, "sell_fish")
			farm.fish_market_changed.emit()
		"gem":
			var stones: Array = Gems.pouch(farm, who)
			var index: int = stones.find_custom(func(stone: Dictionary) -> bool: return Gems.stamp(stone) == deal.items[0])
			var wrong: String = Gems.clear_wrong_name(farm, stones[index])
			if wrong != "":
				return wrong
			Gems._remove_stone(farm, who, stones, index)
	row.by[who] = int(row.by.get(who, 0)) + int(deal.count)
	farm.add_credits(deal.pay)
	if is_full(state):
		state.filled = int(state.filled) + 1
		farm.post_phone("LIN: " + str(data.thanks[posmod(int(state.n), (data.thanks as Array).size())]) % _thanked(farm, state))
	farm.gem_pouch_changed.emit()
	NpcMoods.event(farm, "sale", "", who, "lin")
	return ""


## As when Lin buys the bin: XP by the crops' normal price, and those in spec count as sold.
static func _take_crops(farm: Node, who: String, places: Array) -> void:
	var priced: int = 0
	var order: Array = places.duplicate()
	order.sort()
	order.reverse()
	for i: int in order:
		var entry: Dictionary = farm.harvest_bin[i]
		priced += farm.crop_sale_price(entry)
		if farm.lin_counts_in_spec(entry):
			farm.crops_sold_in_spec[entry.crop_id] = int(farm.crops_sold_in_spec.get(entry.crop_id, 0)) + 1
		farm.harvest_bin.remove_at(i)
	farm._award_xp("sell_crop", who, priced)
	farm.crops_changed.emit()


## ", Ryan and Sam" when more than one player brought something, or "".
static func _thanked(farm: Node, state: Dictionary) -> String:
	var names: PackedStringArray = []
	var seen: Array = []
	for row: Dictionary in state.rows:
		for who: String in row.by:
			if not who in seen:
				seen.append(who)
				names.append(CoopUI.player_name(who, farm))
	return ", " + joined(names) if names.size() > 1 else ""


# --- Saves ------------------------------------------------------------------------

## "" or what is wrong with a saved basket_state. A thing this build no longer has stays loadable
## (see settle).
static func state_problem(saved: Variant) -> String:
	if not saved is Dictionary:
		return "is not a dictionary."
	if saved.is_empty():
		return ""
	for key: String in ["first", "n", "filled"]:
		if not _whole(saved.get(key)):
			return "has no whole number for '%s'." % key
	for list: Variant in [saved, saved.get("next")]:
		if not list is Dictionary or not _whole(list.get("note")) or not list.get("rows") is Array \
				or list.rows.is_empty() or list.rows.size() > MAX_ROWS:
			return "has a bad list."
		for row: Variant in list.rows:
			if not row is Dictionary or not row.get("kind") in KINDS or not row.get("what") is String \
					or row.what.length() > CoopSession.MAX_TEXT or not _whole(row.get("need")) or row.need < 1 or not row.get("by") is Dictionary:
				return "has a bad line."
			for who: Variant in row.by:
				if not who is String or not who.begins_with("player_") or not _whole(row.by[who]):
					return "has a bad count."
	return ""


static func _whole(value: Variant) -> bool:
	return (value is int or value is float) and value == floorf(value) and value >= 0 and value <= MAX_COUNT


## After a load: JSON's floats are whole numbers again. A list with something this build does not
## have is dropped, and the next morning writes a new one.
static func settle(state: Dictionary) -> Dictionary:
	if state.is_empty():
		return {}
	var out: Dictionary = {"first": int(state.first), "n": int(state.n), "filled": int(state.filled), "note": int(state.note),
		"rows": _rows(state.rows), "next": {"note": int(state.next.note), "rows": _rows(state.next.rows)}}
	return {} if out.rows.is_empty() or out.next.rows.is_empty() else out


static func _rows(saved: Array) -> Array:
	var out: Array = []
	for row: Dictionary in saved:
		var what: String = row.what
		var known: bool = {"crop": GameState.crop_ids().has(what), "dish": not Cooking.recipe(what).is_empty(),
			"fish": true, "gem": Gems.data().gems.has(what)}[row.kind]
		if not known:
			return []
		var by: Dictionary = {}
		for who: String in row.by:
			by[who] = int(row.by[who])
		out.append({"kind": row.kind, "what": what, "need": int(row.need), "by": by})
	return out

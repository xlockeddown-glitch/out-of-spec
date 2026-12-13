class_name House
extends RefCounted
## Slice 331: static rules for the house on the cal lab (the dome's HOUSE wing).
## Pure and testable: decor data (data/decor.json) and a house state dictionary
## in, a reason string out. GameState owns the live state, the credits and the XP.
## Every number, name and look here is a [PLACEHOLDER].

## Decorating level 1 gives this many decor slots; more levels give more (slot_cap).
const BASE_SLOTS: int = 6
## One more slot per this many Decorating levels [PLACEHOLDER].
const LEVELS_PER_SLOT: int = 2
## [PLACEHOLDER] Credit price of each house tier over the base room (index = tier).
const TIER_PRICES: Array[int] = [0, 400, 750, 1200]
## The BuildingGate unlock each tier over the base room needs (index = tier).
const TIER_UNLOCKS: Array[String] = ["", BuildingGate.HOUSE_BIGGER, BuildingGate.HOUSE_LOFT, BuildingGate.HOUSE_STOREY]
## Tier names for the HOUSE panel (index = tier).
const TIER_NAMES: Array[String] = ["Base room", "Bigger footprint", "Loft", "Second storey"]
const MAX_PIECES: int = 128
const KINDS: Array[String] = ["furniture", "wall", "floor", "light", "plant", "trophy", "dish", "pet_bed", "keepsake"]
const SOURCES: Array[String] = ["loot", "quest", "craft", "shop", "ruin", "fish", "dish", "pet"]


## The decor record for `piece_id` (data/decor.json), or {}.
static func piece(piece_id: String) -> Dictionary:
	return DataManager.get_record(&"decor", StringName(piece_id), "pieces")


## Every decor piece record, in data order.
static func pieces() -> Array[Dictionary]:
	return DataManager.get_records(&"decor", "pieces")


## Every decor piece id, in data order.
static func piece_ids() -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in pieces():
		out.append(str(row.get("id", "")))
	return out


## A fresh house: the base room, nothing placed, no XP paid today.
static func default_state() -> Dictionary:
	return { "tier": 0, "pieces": [], "xp": {} }


## Rooms by floor for a house tier: { floor: { "name", "w", "h" } } [PLACEHOLDER sizes].
## Floor 0 is the ground room, 1 the loft, 2 the second storey.
static func rooms(tier: int) -> Dictionary:
	var out: Dictionary = { 0: { "name": "House", "w": 6, "h": 4 } }
	if tier >= 1:
		out[0] = { "name": "House", "w": 8, "h": 5 }
	if tier >= 2:
		out[1] = { "name": "Loft", "w": 6, "h": 3 }
	if tier >= 3:
		out[1] = { "name": "Loft", "w": 8, "h": 4 }
		out[2] = { "name": "Second storey", "w": 8, "h": 4 }
	return out


## How many decor slots a Decorating level allows in the whole house.
static func slot_cap(decorating_level: int) -> int:
	return BASE_SLOTS + maxi(0, decorating_level - 1) / LEVELS_PER_SLOT


## Slots the placed pieces of `state` already use.
static func slots_used(state: Dictionary) -> int:
	var used: int = 0
	for entry: Variant in state.get("pieces", []):
		if entry is Dictionary:
			used += int(piece(str((entry as Dictionary).get("piece", ""))).get("slots", 0))
	return used


## The grid footprint (width, height) of a piece turned `rot` quarter-turns.
static func footprint(piece_id: String, rot: int) -> Vector2i:
	var size: Array = piece(piece_id).get("size", [1, 1])
	var w: int = int(size[0]) if size.size() > 0 else 1
	var h: int = int(size[1]) if size.size() > 1 else 1
	return Vector2i(h, w) if rot % 2 == 1 else Vector2i(w, h)


## Why a piece cannot go at `cell` (turned `rot`) on `floor_idx` of `state`, or "".
## `state` may carry the checker's view: "stock" ({ piece id: count }), "level"
## (the placing player's Decorating level), "bypass" (piece ids with no stock
## check: a fish or a dish supplies them) and "ignore" (a placed index to skip,
## for a move). Without "stock"/"level" those two checks are skipped.
static func problem(piece_id: String, cell: Vector2i, rot: int, state: Dictionary, floor_idx: int = 0) -> String:
	var row: Dictionary = piece(piece_id)
	if row.is_empty():
		return "There is no such decor piece."
	if rot < 0 or rot > 3:
		return "That turn is not possible."
	var tier: int = int(state.get("tier", 0))
	var room: Dictionary = rooms(tier).get(floor_idx, {})
	if room.is_empty():
		return "That floor is not built yet."
	var size: Vector2i = footprint(piece_id, rot)
	if cell.x < 0 or cell.y < 0 or cell.x + size.x > int(room["w"]) or cell.y + size.y > int(room["h"]):
		return "That is out of the room."
	if str(row.get("surface", "floor")) == "wall" and cell.y != 0:
		return "Wall pieces hang on the back wall."
	var level: int = int(state.get("level", -1))
	if level >= 0 and level < int(row.get("min_decorating_level", 1)):
		return "Needs Decorating %d." % int(row.get("min_decorating_level", 1))
	var placed: Array = state.get("pieces", [])
	var ignore: int = int(state.get("ignore", -1))
	if str(row.get("kind", "")) == "pet_bed":
		for i: int in placed.size():
			if i != ignore and placed[i] is Dictionary and str(piece(str((placed[i] as Dictionary).get("piece", ""))).get("kind", "")) == "pet_bed":
				return "The house has one pet bed already."
	for i: int in placed.size():
		if i == ignore or not placed[i] is Dictionary:
			continue
		var other: Dictionary = placed[i]
		if int(other.get("floor", 0)) != floor_idx:
			continue
		var other_cell: Vector2i = other.get("cell", Vector2i.ZERO)
		var other_size: Vector2i = footprint(str(other.get("piece", "")), int(other.get("rot", 0)))
		if cell.x < other_cell.x + other_size.x and other_cell.x < cell.x + size.x \
				and cell.y < other_cell.y + other_size.y and other_cell.y < cell.y + size.y:
			return "Something is already there."
	if level >= 0:
		var used: int = 0
		for i: int in placed.size():
			if i != ignore and placed[i] is Dictionary:
				used += int(piece(str((placed[i] as Dictionary).get("piece", ""))).get("slots", 0))
		if used + int(row.get("slots", 1)) > slot_cap(level):
			return "The house is full: %d of %d decor slots used." % [used, slot_cap(level)]
	if state.has("stock") and not piece_id in (state.get("bypass", []) as Array):
		if int((state.get("stock", {}) as Dictionary).get(piece_id, 0)) <= 0:
			return "You have no %s in stock." % str(row.get("name", piece_id))
	return ""


## Why a saved house state is not one, or "". Mirrors problem() for placement.
static func saved_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'house_state' is not a dictionary."
	var state: Dictionary = raw
	var tier: int = int(state.get("tier", -1)) if (state.get("tier") is int or state.get("tier") is float) else -1
	if tier < 0 or tier >= TIER_PRICES.size():
		return "'house_state' has a bad tier."
	if not state.get("pieces") is Array or (state.get("pieces") as Array).size() > MAX_PIECES:
		return "'house_state' has a bad pieces list."
	var check: Dictionary = { "tier": tier, "pieces": [], "level": 99, "bypass": piece_ids() }
	for entry: Variant in state.get("pieces", []):
		if not entry is Dictionary:
			return "'house_state' has a bad piece."
		var e: Dictionary = entry
		if piece(str(e.get("piece", ""))).is_empty() or not e.get("cell") is Vector2i \
				or not e.get("rot") is int or not e.get("floor") is int or not e.get("by") is String \
				or not e.get("extra") is Dictionary:
			return "'house_state' has a bad piece."
		var why: String = problem(str(e["piece"]), e["cell"], int(e["rot"]), check, int(e["floor"]))
		if why != "":
			return "'house_state' %s" % why
		(check["pieces"] as Array).append(e)
	if not state.get("xp", {}) is Dictionary:
		return "'house_state' has a bad xp ledger."
	return ""


## A saved house state in live shape (whole floats back to ints, cells kept).
static func clean(raw: Variant) -> Dictionary:
	var out: Dictionary = default_state()
	if not raw is Dictionary:
		return out
	out["tier"] = clampi(int((raw as Dictionary).get("tier", 0)), 0, TIER_PRICES.size() - 1)
	var kept: Array = []
	for entry: Variant in (raw as Dictionary).get("pieces", []):
		if entry is Dictionary:
			var e: Dictionary = (entry as Dictionary).duplicate(true)
			e["rot"] = int(e.get("rot", 0))
			e["floor"] = int(e.get("floor", 0))
			if not e.get("cell") is Vector2i and e.get("cell") is Array and (e.get("cell") as Array).size() == 2:
				e["cell"] = Vector2i(int((e["cell"] as Array)[0]), int((e["cell"] as Array)[1]))
			kept.append(e)
	out["pieces"] = kept
	if (raw as Dictionary).get("xp") is Dictionary:
		out["xp"] = ((raw as Dictionary)["xp"] as Dictionary).duplicate(true)
	return out

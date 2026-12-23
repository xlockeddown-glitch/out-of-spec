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
## Rooms bought with credits alone, in any order, in the order the panel lists them. Each is a
## floor of its own with places of its own. Every name, size, price and count is a [PLACEHOLDER].
const BOUGHT_ROOMS: Dictionary = {
	"sun_room": { "floor": 10, "name": "Sun room", "price": 3000, "places": 10, "w": 7, "h": 5, "about": "Glass all along the back, and light" },
	"cellar": { "floor": 11, "name": "Cellar", "price": 4500, "places": 12, "w": 8, "h": 5, "about": "Cool stone, a heavy beam and lamps" },
	"long_room": { "floor": 12, "name": "Long room", "price": 7000, "places": 16, "w": 14, "h": 4, "about": "One long wall for trophies" },
}
## The phone's line for everybody when one is bought: who, which room, what it cost. [PLACEHOLDER]
const ROOM_BOUGHT: String = "HOUSE: %s bought the %s for %s CR."
## Tiers never use a floor number from here on.
const FIRST_BOUGHT_FLOOR: int = 10
## Added to the floor in address() for a rug, so that it isn't taken for what stands on it.
const UNDERFOOT: int = 100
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


## The room for sale that is floor `floor_idx`, or "".
static func bought_room(floor_idx: int) -> String:
	for id: String in BOUGHT_ROOMS:
		if int(BOUGHT_ROOMS[id]["floor"]) == floor_idx:
			return id
	return ""


## The bought rooms of `state`: { room id: { "by": who paid, "day": when } }.
static func bought(state: Dictionary) -> Dictionary:
	return state.get("rooms", {})


## Every floor `state` has, in the shape of rooms(): the tier's, then the bought ones.
static func floors(state: Dictionary) -> Dictionary:
	var out: Dictionary = rooms(int(state.get("tier", 0)))
	for id: String in BOUGHT_ROOMS:
		if bought(state).has(id):
			out[int(BOUGHT_ROOMS[id]["floor"])] = BOUGHT_ROOMS[id]
	return out


## Every floor there can be, by number: { floor: name }.
static func floor_names() -> Dictionary:
	var out: Dictionary = { 0: "House (ground)", 1: "Loft", 2: "Second storey" }
	for id: String in BOUGHT_ROOMS:
		out[int(BOUGHT_ROOMS[id]["floor"])] = BOUGHT_ROOMS[id]["name"]
	return out


## How many decor slots a Decorating level allows in the whole house, the bought rooms apart.
static func slot_cap(decorating_level: int) -> int:
	return BASE_SLOTS + maxi(0, decorating_level) / LEVELS_PER_SLOT


## The slots of floor `floor_idx` at a Decorating level: a bought room has its own, at any level.
static func slots_for(floor_idx: int, decorating_level: int) -> int:
	var id: String = bought_room(floor_idx)
	return slot_cap(decorating_level) if id == "" else int(BOUGHT_ROOMS[id]["places"])


## Slots the placed pieces of `state` already use where `floor_idx` counts: in that bought room,
## or on all the tier's floors together.
static func slots_used(state: Dictionary, floor_idx: int = 0) -> int:
	var used: int = 0
	var room: String = bought_room(floor_idx)
	for entry: Variant in state.get("pieces", []):
		if entry is Dictionary and bought_room(int((entry as Dictionary).get("floor", 0))) == room:
			used += int(piece(str((entry as Dictionary).get("piece", ""))).get("slots", 0))
	return used


## Rot stored for a newly placed piece. A wall mount stores 0 so it stays on the wall.
static func placement_rot(piece_id: String, rot: int) -> int:
	return 0 if piece(piece_id).get("surface") == "wall" else rot


## Rot stored when a placed piece is moved or turned.
## An unchanged wall rot is kept, so an old save keeps its cells.
## A new turn uses placement_rot, so a wall mount cannot swing into the room.
static func moved_rot(piece_id: String, rot: int, current: int) -> int:
	if piece(piece_id).get("surface") == "wall" and rot == current:
		return current
	return placement_rot(piece_id, rot)


## The grid footprint (width, height) of a piece turned `rot` quarter-turns.
## Odd turns swap width and height, including wall mounts, so old saves keep their cells.
static func footprint(piece_id: String, rot: int) -> Vector2i:
	var row: Dictionary = piece(piece_id)
	var size: Array = row.get("size", [1, 1])
	var w: int = int(size[0]) if size.size() > 0 else 1
	var h: int = int(size[1]) if size.size() > 1 else 1
	return Vector2i(h, w) if rot % 2 == 1 else Vector2i(w, h)


## Why a piece cannot go at `cell` (turned `rot`) on `floor_idx` of `state`, or "".
## `state` may carry the checker's view: "stock" ({ piece id: count }), "level"
## (the placing player's Decorating level) and "ignore" (the index being moved).
## An existing piece belongs to the shared house and already occupies its slots. It needs new
## ones only when it moves between a bought room and the rest.
static func problem(piece_id: String, cell: Vector2i, rot: int, state: Dictionary, floor_idx: int = 0) -> String:
	var row: Dictionary = piece(piece_id)
	if row.is_empty():
		return "There is no such decor piece."
	if rot < 0 or rot > 3:
		return "That turn is not possible."
	var room: Dictionary = floors(state).get(floor_idx, {})
	if room.is_empty():
		return "That floor is not built yet."
	var size: Vector2i = footprint(piece_id, rot)
	if cell.x < 0 or cell.y < 0 or cell.x + size.x > int(room["w"]) or cell.y + size.y > int(room["h"]):
		return "That is out of the room."
	if str(row.get("surface", "floor")) == "wall" and cell.y != 0:
		return "Wall pieces hang on the back wall."
	var level: int = int(state.get("level", -1))
	var placed: Array = state.get("pieces", [])
	var ignore: int = int(state.get("ignore", -1))
	var moving: bool = ignore >= 0
	if moving and (ignore >= placed.size() or not placed[ignore] is Dictionary or placed[ignore].get("piece") != piece_id):
		return "Nothing is placed there."
	if not moving and level >= 0 and level < int(row.get("min_decorating_level", 1)):
		return "Needs Decorating %d." % int(row.get("min_decorating_level", 1))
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
		if is_rug(str(other.get("piece", ""))) != is_rug(piece_id):
			continue
		if cell.x < other_cell.x + other_size.x and other_cell.x < cell.x + size.x \
				and cell.y < other_cell.y + other_size.y and other_cell.y < cell.y + size.y:
			return "Something is already there."
	if level >= 0 and (not moving or bought_room(int(placed[ignore].get("floor", 0))) != bought_room(floor_idx)):
		var needed: int = int(row.get("slots", 1))
		var available: int = maxi(0, slots_for(floor_idx, level) - slots_used(state, floor_idx))
		if needed > available:
			return "Needs %d decor slots. %d available." % [needed, available]
	if not moving and state.has("stock"):
		if int((state.get("stock", {}) as Dictionary).get(piece_id, 0)) <= 0:
			return "You have no %s in stock." % str(row.get("name", piece_id))
	return ""


## A rug or mat: anything but another one may stand on it.
static func is_rug(piece_id: String) -> bool:
	return piece(piece_id).get("kind") == "floor"


## Where a placed piece is, as (x, y, floor) for index_at(): a chair can stand on a rug's corner.
static func address(entry: Dictionary) -> Vector3i:
	var cell: Vector2i = entry.get("cell", Vector2i.ZERO)
	return Vector3i(cell.x, cell.y, int(entry.get("floor", 0)) + (UNDERFOOT if is_rug(str(entry.get("piece", ""))) else 0))


## The index in `placed` of the piece that covers (x, y, floor), or -1. What stands on a rug
## comes before the rug, unless the floor is the one address() gives a rug.
static func index_at(placed: Array, at: Vector3i) -> int:
	var under: int = -1
	for i: int in placed.size():
		var entry: Dictionary = placed[i]
		if int(entry.get("floor", 0)) != at.z % UNDERFOOT:
			continue
		var cell: Vector2i = entry.get("cell", Vector2i.ZERO)
		if not Rect2i(cell, footprint(str(entry.get("piece", "")), int(entry.get("rot", 0)))).has_point(Vector2i(at.x, at.y)):
			continue
		if is_rug(str(entry.get("piece", ""))):
			under = i
		elif at.z < UNDERFOOT:
			return i
	return under


## Why a saved house state is not one, or "". Mirrors problem() for placement.
## An unknown piece id or bought room is left out here; House.clean drops it and warns.
static func saved_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'house_state' is not a dictionary."
	var state: Dictionary = raw
	var raw_tier: Variant = state.get("tier")
	if not WalkAreaState.is_count(raw_tier) or raw_tier >= TIER_PRICES.size():
		return "'house_state' has a bad tier."
	var tier: int = int(raw_tier)
	if not state.get("pieces") is Array or (state.get("pieces") as Array).size() > MAX_PIECES:
		return "'house_state' has a bad pieces list."
	if not state.get("rooms", {}) is Dictionary:
		return "'house_state' has a bad rooms list."
	for id: Variant in bought(state):
		var deed: Variant = bought(state)[id]
		if id is String and not BOUGHT_ROOMS.has(id):
			continue
		if not id is String or not deed is Dictionary or not deed.get("by") is String or not deed.get("day") is int or deed["day"] < 1:
			return "'house_state' has a bad room."
	var check: Dictionary = { "tier": tier, "rooms": bought(state), "pieces": [], "level": 99 }
	for entry: Variant in state.get("pieces", []):
		if not entry is Dictionary:
			return "'house_state' has a bad piece."
		var e: Dictionary = entry
		if not e.get("piece") is String:
			return "'house_state' has a bad piece."
		if piece(str(e["piece"])).is_empty():
			continue
		if not e.get("cell") is Vector2i or not e.get("rot") is int or not e.get("floor") is int \
				or not e.get("by") is String or not e.get("extra") is Dictionary:
			return "'house_state' has a bad piece."
		if _is_strange_floor(int(e["floor"])):
			continue
		if not _display_payload_valid(str(piece(e["piece"])["kind"]), e["extra"]):
			return "'house_state' has bad display metadata."
		var why: String = problem(str(e["piece"]), e["cell"], int(e["rot"]), check, int(e["floor"]))
		if why != "":
			return "'house_state' %s" % why
		(check["pieces"] as Array).append(e)
	if not _ledger_valid(state.get("xp", {})):
		return "'house_state' has a bad xp ledger."
	return ""


## The number of a bought room that this game doesn't know.
static func _is_strange_floor(floor_idx: int) -> bool:
	return floor_idx >= FIRST_BOUGHT_FLOOR and bought_room(floor_idx) == ""


## The pieces of a saved house that stand in a room this game doesn't know. clean() leaves them
## out, and they go back into stock.
static func homeless(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Dictionary:
		for entry: Variant in (raw as Dictionary).get("pieces", []):
			if entry is Dictionary and _is_strange_floor(int(entry.get("floor", 0))) and not piece(str(entry.get("piece", ""))).is_empty():
				out.append(str(entry["piece"]))
	return out


static func training() -> Array:
	return DataManager.get_record(&"skills", &"decorating", "skills").get("training", [])


static func _ledger_valid(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	var sources: Dictionary = {}
	for row: Dictionary in training():
		sources[row["source"]] = true
	for player: Variant in raw:
		var ledger: Variant = raw[player]
		if not player is String or player.is_empty() or not ledger is Dictionary:
			return false
		if not ledger.get("day") is int or ledger["day"] < 1 or not ledger.get("paid") is Array:
			return false
		var seen: Dictionary = {}
		for source: Variant in ledger["paid"]:
			if not source is String or seen.has(source):
				return false
			if not sources.has(source) and source.begins_with("decor_"):
				continue
			if not sources.has(source):
				return false
			seen[source] = true
	return true


static func _display_payload_valid(kind: String, extra: Dictionary) -> bool:
	match kind:
		"trophy":
			# Older trophies may lack the catch id. They can be taken down without a refund.
			if extra.has("fish_id"):
				if extra.size() != 5 or _fish_uid(extra.get("fish_id")) <= 0:
					return false
			elif extra.size() != 4:
				return false
			return extra.get("species") is String and not Fishing.species(extra["species"]).is_empty() \
				and not extra["species"] in Fishing.RELEASED \
				and _positive_measurement(extra.get("length_cm")) and _positive_measurement(extra.get("weight_kg")) \
				and extra.get("stars") is int and extra["stars"] >= 1 and extra["stars"] <= Fishing.MAX_STARS
		"dish":
			return extra.size() == 1 and extra.get("dish") is String and not Cooking.recipe(extra["dish"]).is_empty()
		_:
			return extra.is_empty()


static func trophy_uid(extra: Dictionary) -> int:
	if not extra.has("fish_id") or not _display_payload_valid("trophy", extra):
		return 0
	return _fish_uid(extra.get("fish_id"))


static func _fish_uid(id: Variant) -> int:
	if not id is String or not id.begins_with("f"):
		return 0
	var number: String = id.substr(1)
	if not number.is_valid_int():
		return 0
	var uid: int = int(number)
	return uid if uid > 0 and id == "f%d" % uid else 0


static func _positive_measurement(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value > 0


## A checked saved house state in live shape, with its own copies of the records.
static func clean(raw: Variant) -> Dictionary:
	var out: Dictionary = default_state()
	if not raw is Dictionary:
		return out
	out["tier"] = clampi(int((raw as Dictionary).get("tier", 0)), 0, TIER_PRICES.size() - 1)
	var kept: Array = []
	for entry: Variant in (raw as Dictionary).get("pieces", []):
		if entry is Dictionary:
			var e: Dictionary = (entry as Dictionary).duplicate(true)
			var piece_id: String = str(e.get("piece", ""))
			if piece(piece_id).is_empty():
				push_warning("House: saved decor '%s' is unknown; skipped." % piece_id)
				continue
			e["floor"] = int(e.get("floor", 0))
			if _is_strange_floor(e["floor"]):
				push_warning("House: saved decor '%s' stands in an unknown room; back in stock." % piece_id)
				continue
			if not e.get("cell") is Vector2i and e.get("cell") is Array and (e.get("cell") as Array).size() == 2:
				e["cell"] = Vector2i(int((e["cell"] as Array)[0]), int((e["cell"] as Array)[1]))
			kept.append(e)
	out["pieces"] = kept
	for id: Variant in bought(raw):
		if not BOUGHT_ROOMS.has(id):
			push_warning("House: saved room '%s' is unknown; skipped." % id)
			continue
		(out.get_or_add("rooms", {}) as Dictionary)[id] = (bought(raw)[id] as Dictionary).duplicate()
	if (raw as Dictionary).get("xp") is Dictionary:
		out["xp"] = ((raw as Dictionary)["xp"] as Dictionary).duplicate(true)
		var sources: Array = training().map(func(row: Dictionary) -> String: return row["source"])
		for ledger: Dictionary in out["xp"].values():
			for source: String in ledger["paid"].duplicate():
				if source not in sources:
					push_warning("House: unknown Decorating source '%s' skipped." % source)
					ledger["paid"].erase(source)
	return out

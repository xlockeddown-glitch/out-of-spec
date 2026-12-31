class_name Smithing
extends RefCounted
## The rules of making hand tools at the forge. Numbers are in data/smithing.json.
## A tool's hard_tenths is the steel's real hardness. Nothing a player reads may show it.
## The hardness tester stores its own reading on the tool, and that is the number they see.

const PATH: String = "res://data/smithing.json"
const ID: String = "forge_thermometer"
const STANDARD_ID: String = "melting_points"
const TESTER_ID: String = "hardness_tester"
const BLOCK_ID: String = "hardness_block"
## Saved and synced inside gem_state, because SAVED_LATER may not grow.
const KEY: String = "@smith"
## Daily first-tests, kept beside reforged. Absent on a book saved before this.
const TESTED: String = "tested"
const NOT_OWNED: String = "Buy the melting point set from Bram first. The forge thermometer comes with it."
const NOT_HERE: String = "Use the forge in the dome."
const BAD_KIND: String = "The forge makes a pickaxe, a hoe, a watering can or a lantern."
const BAD_HARDEN: String = "Set the hardening heat to a temperature the thermometer can show."
const BAD_TEMPER: String = "Set the tempering heat to a temperature the thermometer can show."
const BAD_SHAPE: String = "Hammer the tool into shape first."
const FULL: String = "Your tool rack is full. Scrap a tool or give one away first."
const NO_TOOL: String = "You don't have that tool."
const NOT_A_FRIEND: String = "They need to be in the dome with you before you can hand them a tool."
const OWN_TOOL: String = "You already have that tool."
const THEIR_FULL: String = "Their tool rack is full, so you still have the tool."
const FINISHED: String = "Test its hardness to see how it came out."
const DONE: String = "Done."
const TEST_NOT_OWNED: String = "Buy the hardness test block from Bram first. The hardness tester comes with it."
const TEST_NOT_HERE: String = "Use the hardness tester in the dome."
const READS: String = "The tester reads "
const TOO_SOFT: String = "This one reads too soft."
const TOO_HARD: String = "This one reads too hard."
const IN_RANGE_LINE: String = "This one is in range."
const CARRIED: String = "carried"
const GEM_OUT_SCRAP: String = "Take the gem out before you scrap this tool."
const GEM_OUT_GIVE: String = "Take the gem out before you give this tool away."
const ALREADY_SET: String = "This tool already has a gem. Take it out first."
const NOT_SET: String = "This tool has no gem in it."
const NO_POUCH_ROOM: String = "The farm has no room for another gem pouch."
const NOT_CUT: String = "Cut the stone before you set it in a tool."
const CARRY_NOT_HERE: String = "You can only pick a tool to carry while you are in the dome."

static var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))


static func numbers() -> Dictionary:
	return _data


## The hardness straight out of the water, for the steel's real temperature. Steel quenched
## below the full hardening heat never gets fully hard, so it stops at cold_hrc until full_from_c.
static func quenched(celsius: float) -> float:
	var book: Dictionary = _data.harden
	var part: float = clampf((celsius - float(book.soft_c)) / (float(book.full_from_c) - float(book.soft_c)), 0.0, 1.0)
	return float(book.full_hrc) if part >= 1.0 else lerpf(float(book.soft_hrc), float(book.cold_hrc), part)


## Tempering takes the same amount off any steel, up to the floor.
static func tempered(hrc: float, celsius: float) -> float:
	var book: Dictionary = _data.temper
	var per_degree: float = (float(_data.harden.full_hrc) - float(book.mark_hrc)) / (float(book.mark_c) - float(book.start_c))
	return maxf(float(book.floor_hrc), hrc - maxf(0.0, celsius - float(book.start_c)) * per_degree)


static func shape_lost(celsius: float) -> int:
	var book: Dictionary = _data.harden
	return floori(maxf(0.0, celsius - float(book.full_to_c)) / float(book.c_per_shape_point))


static func worked(reply: String) -> bool:
	return reply.ends_with(FINISHED) or reply.begins_with(DONE) or reply.begins_with(READS)


static func rows(farm: Node, who: String) -> Array:
	return farm.smith_tools.get(who, [])


static func _book(farm: Node) -> Dictionary:
	var book: Dictionary = farm.gem_state.get_or_add(KEY, {})
	book.get_or_add("tools", {})
	book.get_or_add("reforged", {})
	book.get_or_add(CARRIED, {})
	book.get_or_add("next", 1)
	return book


static func _index(farm: Node, who: String, tool_id: int) -> int:
	return rows(farm, who).find_custom(func(row: Dictionary) -> bool: return row.id == tool_id)


static func _name(kind: String) -> String:
	return str(_data.kinds[kind].name)


static func _has_room(farm: Node, who: String) -> bool:
	return farm.smith_tools.has(who) or farm.smith_tools.size() < Cooking.MAX_PLAYERS_SAVED


static func _heat_problem(farm: Node, who: String, kind: String, harden_at: int, temper_at: int, shape: int) -> String:
	if not farm.is_in_service(ID):
		return NOT_OWNED
	var tagged: String = TagOut.refusal(farm, ID)
	if tagged != "":
		return tagged
	if farm.place_of(who) != ZonePresence.DOME:
		return NOT_HERE
	var level: int = int(_data.kinds[kind].level)
	if farm.skill_level("smithing", who) < level:
		return "You need Smithing %d to work on a %s." % [level, _name(kind)]
	if harden_at < 0 or harden_at > int(_data.harden_reading_max):
		return BAD_HARDEN
	if temper_at < 0 or temper_at > int(_data.temper_reading_max):
		return BAD_TEMPER
	if shape < 0 or shape > int(_data.shape_max):
		return BAD_SHAPE
	return ""


static func _short(farm: Node, inputs: Dictionary) -> String:
	for id: String in inputs:
		var need: int = int(inputs[id])
		if FabRules.stock(farm, id) < need:
			return "You need %d %s for this. The farm has %d." % [need, FabRules.material_name(id), FabRules.stock(farm, id)]
	return ""


static func _move(farm: Node, inputs: Dictionary, sign_of: int, share: float = 1.0) -> void:
	for id: String in inputs:
		farm.set(id, FabRules.stock(farm, id) + sign_of * floori(float(inputs[id]) * share))
	if inputs.has("crystal_ore"):
		farm.ore_changed.emit(farm.crystal_ore)
	if inputs.has("stone"):
		farm.stone_changed.emit()


## The reading is the true temperature plus the thermometer's error.
static func _heat(farm: Node, row: Dictionary, harden_at: int, temper_at: int, shape: int) -> void:
	var error: float = farm.get_sensor(ID).error
	var hot: float = float(harden_at) - error
	row["hard_tenths"] = roundi(tempered(quenched(hot), float(temper_at) - error) * 10.0)
	row["shape"] = maxi(0, shape - shape_lost(hot))


## XP follows the hammering the player did, so it says nothing about the real heat.
static func _xp(farm: Node, source: String, shape: int, who: String) -> void:
	farm._award_xp(source, who, 1.0 + float(_data.shape_xp_bonus) * float(shape) / float(_data.shape_max))


static func forge(farm: Node, who: String, kind: String, harden_at: int, temper_at: int, shape: int) -> String:
	if not _data.kinds.has(kind):
		return BAD_KIND
	var problem: String = _heat_problem(farm, who, kind, harden_at, temper_at, shape)
	if problem != "":
		return problem
	if rows(farm, who).size() >= int(_data.max_tools) or not _has_room(farm, who):
		return FULL
	var spec: Dictionary = _data.kinds[kind]
	problem = _short(farm, spec.inputs)
	if problem != "":
		return problem
	_move(farm, spec.inputs, -1)
	var book: Dictionary = _book(farm)
	var row: Dictionary = {"id": int(book.next), "kind": kind, "maker": who,
		"maker_name": CoopUI.player_name(who, farm).left(CoopSession.MAX_TEXT), "day": GameClock.get_day_index()}
	_heat(farm, row, harden_at, temper_at, shape)
	book.next = int(book.next) + 1
	book.tools.get_or_add(who, []).append(row)
	_xp(farm, spec.source, shape, who)
	farm.gem_pouch_changed.emit()
	return "Your new %s is finished. %s" % [_name(kind), FINISHED]


static func reforge(farm: Node, who: String, tool_id: int, harden_at: int, temper_at: int, shape: int) -> String:
	var at: int = _index(farm, who, tool_id)
	if at < 0:
		return NO_TOOL
	var row: Dictionary = rows(farm, who)[at]
	var problem: String = _heat_problem(farm, who, row.kind, harden_at, temper_at, shape)
	if problem == "":
		problem = _short(farm, _data.reforge_inputs)
	if problem != "":
		return problem
	_move(farm, _data.reforge_inputs, -1)
	_heat(farm, row, harden_at, temper_at, shape)
	row.erase("tested_tenths")
	row.erase("tested_day")
	var today: int = GameClock.get_day_index()
	var book: Dictionary = _book(farm)
	var done: Dictionary = book.reforged.get(who, {})
	var count: int = int(done.count) if done.get("day") == today else 0
	if count < int(_data.reforge_xp_per_day):
		book.reforged[who] = {"day": today, "count": count + 1}
		_xp(farm, _data.reforge_source, shape, who)
	farm.gem_pouch_changed.emit()
	return "Your %s has been through the forge again. %s" % [_name(row.kind), FINISHED]


static func give(farm: Node, who: String, tool_id: int, to_player: String) -> String:
	var at: int = _index(farm, who, tool_id)
	if at < 0:
		return NO_TOOL
	if farm.place_of(who) != ZonePresence.DOME:
		return NOT_HERE
	if rows(farm, who)[at].has("gem"):
		return GEM_OUT_GIVE
	if to_player == who:
		return OWN_TOOL
	if not to_player in farm.plate_friends(who):
		return NOT_A_FRIEND
	if rows(farm, to_player).size() >= int(_data.max_tools) or not _has_room(farm, to_player):
		return THEIR_FULL
	var book: Dictionary = _book(farm)
	var row: Dictionary = book.tools[who].pop_at(at)
	if book.tools[who].is_empty():
		book.tools.erase(who)
	book.tools.get_or_add(to_player, []).append(row)
	_drop_carried(book, who, tool_id)
	farm.gem_pouch_changed.emit()
	return "%s %s has your %s now." % [DONE, CoopUI.player_name(to_player, farm), _name(row.kind)]


static func scrap(farm: Node, who: String, tool_id: int) -> String:
	var at: int = _index(farm, who, tool_id)
	if at < 0:
		return NO_TOOL
	if farm.place_of(who) != ZonePresence.DOME:
		return NOT_HERE
	if rows(farm, who)[at].has("gem"):
		return GEM_OUT_SCRAP
	var book: Dictionary = _book(farm)
	var inputs: Dictionary = _data.kinds[rows(farm, who)[at].kind].inputs
	var share: float = float(_data.scrap_share)
	var back: PackedStringArray = []
	for id: String in inputs:
		var got: int = floori(float(inputs[id]) * share)
		if got > 0:
			var full: String = TradeRules.room_problem(farm, id, got)
			if full != "":
				return full
			back.append("%d %s" % [got, FabRules.material_name(id)])
	var row: Dictionary = book.tools[who].pop_at(at)
	if book.tools[who].is_empty():
		book.tools.erase(who)
	_drop_carried(book, who, tool_id)
	_move(farm, inputs, 1, share)
	farm.gem_pouch_changed.emit()
	return "%s You melted down the %s and got back %s." % [DONE, _name(row.kind), " and ".join(back)]


static func test_tool(farm: Node, who: String, tool_id: int) -> String:
	if not farm.is_in_service(TESTER_ID):
		return TEST_NOT_OWNED
	var tagged: String = TagOut.refusal(farm, TESTER_ID)
	if tagged != "":
		return tagged
	if farm.place_of(who) != ZonePresence.DOME:
		return TEST_NOT_HERE
	var at: int = _index(farm, who, tool_id)
	if at < 0:
		return NO_TOOL
	var book: Dictionary = _book(farm)
	var row: Dictionary = book.tools[who][at]
	var first: bool = not row.has("tested_tenths")
	var tenths: int = _reading(farm, row)
	var today: int = GameClock.get_day_index()
	row["tested_tenths"] = tenths
	row["tested_day"] = today
	if first:
		var tested: Dictionary = book.get_or_add(TESTED, {})
		var done: Dictionary = tested.get(who, {})
		var count: int = int(done.count) if done.get("day") == today else 0
		if count < int(_data.test_xp_per_day):
			tested[who] = {"day": today, "count": count + 1}
			farm._award_xp(str(_data.test_source), who)
	farm.gem_pouch_changed.emit()
	return _answer(str(row.kind), tenths)


## The tester's true error added to the real hardness, in tenths, clamped to the dial.
static func _reading(farm: Node, row: Dictionary) -> int:
	var error: float = farm.get_sensor(TESTER_ID).error
	return clampi(int(row.hard_tenths) + roundi(error * 10.0), int(_data.reading_min_tenths), int(_data.reading_max_tenths))


static func _band_tenths(kind: String) -> Vector2i:
	var band: Array = _data.kinds[kind].band_hrc
	return Vector2i(roundi(float(band[0]) * 10.0), roundi(float(band[1]) * 10.0))


static func _answer(kind: String, tenths: int) -> String:
	var band: Vector2i = _band_tenths(kind)
	var verdict: String = IN_RANGE_LINE
	if tenths < band.x:
		verdict = TOO_SOFT
	elif tenths > band.y:
		verdict = TOO_HARD
	return "%s%s HRC. A %s works best between %s and %s HRC. %s" % [READS, SP811.number(tenths / 10.0, 1),
			_name(kind), SP811.number(band.x / 10.0, 1), SP811.number(band.y / 10.0, 1), verdict]


## True when the steel's real hardness sits in the tool's band. Never show this, and never
## build a sentence a player reads from it. The tester's answer uses the reading.
static func in_range(row: Dictionary) -> bool:
	var band: Vector2i = _band_tenths(str(row.kind))
	var tenths: int = int(row.hard_tenths)
	return tenths >= band.x and tenths <= band.y


static func forget(farm: Node, who: String) -> void:
	var book: Dictionary = farm.gem_state.get(KEY, {})
	var had: bool = book.get("tools", {}).erase(who)
	var counted: bool = book.has(TESTED) and (book[TESTED] as Dictionary).erase(who)
	var carried: bool = book.get(CARRIED, {}).erase(who)
	if book.get("reforged", {}).erase(who) or had or counted or carried:
		farm.gem_pouch_changed.emit()


## The thermometer, the dome, or "". Setting and unsetting a gem use the forge's instrument and place.
static func _bench(farm: Node, who: String) -> String:
	if not farm.is_in_service(ID):
		return NOT_OWNED
	var tagged: String = TagOut.refusal(farm, ID)
	if tagged != "":
		return tagged
	if farm.place_of(who) != ZonePresence.DOME:
		return NOT_HERE
	return ""


## Host: moves one cut stone from this player's pouch into one of their tools. "" when it moved.
static func set_gem(farm: Node, who: String, tool_id: int, seen: String) -> String:
	var problem := _bench(farm, who)
	if problem != "":
		return problem
	var at := _index(farm, who, tool_id)
	if at < 0:
		return NO_TOOL
	var tool: Dictionary = rows(farm, who)[at]
	if tool.has("gem"):
		return ALREADY_SET
	var stones := Gems.pouch(farm, who)
	var index := stones.find_custom(func(row: Dictionary) -> bool: return Gems.stamp(row) == seen)
	if index < 0:
		return Gems.STALE_TEXT
	var stone: Dictionary = stones[index]
	if not stone.has("cut_tenths"):
		return NOT_CUT
	Gems._remove_stone(farm, who, stones, index)
	tool["gem"] = stone.duplicate(true)
	farm.gem_pouch_changed.emit()
	return ""


## Host: puts that stone back in the pouch, the same row it was. "" when it moved.
static func unset_gem(farm: Node, who: String, tool_id: int) -> String:
	var problem := _bench(farm, who)
	if problem != "":
		return problem
	var at := _index(farm, who, tool_id)
	if at < 0:
		return NO_TOOL
	var tool: Dictionary = rows(farm, who)[at]
	if not tool.get("gem") is Dictionary or (tool.gem as Dictionary).is_empty():
		return NOT_SET
	if Gems.pouch(farm, who).size() >= Gems.limit():
		return GemCase.FULL
	if not Gems.can_hold_pouch(farm, who):
		return NO_POUCH_ROOM
	var stone: Dictionary = (tool.gem as Dictionary).duplicate(true)
	tool.erase("gem")
	farm.gem_state.get_or_add(who, {}).get_or_add("stones", []).append(stone)
	farm.gem_pouch_changed.emit()
	return ""


## Host: this player carries one tool, or none when `tool_id` is 0. Only in the dome. "" when it is set.
static func carry_tool(farm: Node, who: String, tool_id: int) -> String:
	if farm.place_of(who) != ZonePresence.DOME:
		return CARRY_NOT_HERE
	if tool_id == 0:
		var had: Dictionary = farm.gem_state.get(KEY, {}).get(CARRIED, {})
		if had.erase(who):
			farm.gem_pouch_changed.emit()
		return ""
	if _index(farm, who, tool_id) < 0:
		return NO_TOOL
	_book(farm)[CARRIED][who] = tool_id
	farm.gem_pouch_changed.emit()
	return ""


static func _drop_carried(book: Dictionary, who: String, tool_id: int) -> void:
	var carried: Dictionary = book.get(CARRIED, {})
	if int(carried.get(who, -1)) == tool_id:
		carried.erase(who)


## The carried tool's one benefit, or {}. `share` is best times the cut (0.5 at grade 0, 1 at grade 100)
## times 1 when the steel is in range and the out-of-range factor when it is not.
## Do not send this to a page. Players see whether a tool is in range only from the hardness tester.
## Benefits do not stack: a second gem, or a gem in a tool nobody is carrying, adds nothing.
static func benefit(farm: Node, who: String) -> Dictionary:
	var carried: Variant = farm.gem_state.get(KEY, {}).get(CARRIED, {}).get(who, 0)
	if not carried is int or carried == 0:
		return {}
	var at := _index(farm, who, carried)
	if at < 0:
		return {}
	var row: Dictionary = rows(farm, who)[at]
	var stone: Variant = row.get("gem", {})
	if not stone is Dictionary or stone.is_empty():
		return {}
	var spec: Dictionary = _data.gem_benefits.gems.get(stone.gem, {})
	if spec.is_empty():
		return {}
	var along: float = lerpf(float(_data.gem_benefits.grade_at_zero), 1.0, float(stone.cut_grade) / 100.0)
	var fit: float = 1.0 if in_range(row) else float(_data.gem_benefits.out_of_range)
	return {"kind": str(spec.kind), "share": float(spec.best) * along * fit}


## Share of `kind` from `who`'s carried tool, or 0.0 when none applies.
static func share(farm: Node, who: String, kind: String) -> float:
	if farm == null or who == "" or kind == "":
		return 0.0
	var b: Dictionary = benefit(farm, who)
	if str(b.get("kind", "")) != kind:
		return 0.0
	return float(b.get("share", 0.0))


## The kind and the largest share this gem can give. Hardness is not part of it, so a screen can say "up to".
static func benefit_best(gem: String) -> Dictionary:
	var spec: Dictionary = _data.gem_benefits.gems.get(gem, {})
	if spec.is_empty():
		return {}
	return {"kind": str(spec.kind), "share": float(spec.best)}


## Why the saved smith's book cannot load, or "". A farm without one is fine.
## A book from before carried tools has no `carried` key, and a tool from before gems has no `gem`.
static func state_problem(saved: Variant) -> String:
	if not saved is Dictionary:
		return "has a smith's book that is not a dictionary."
	if saved.is_empty():
		return ""
	var counted: bool = saved.has(TESTED)
	var carried: bool = saved.has(CARRIED)
	if saved.size() != 3 + int(counted) + int(carried) or not saved.get("tools") is Dictionary \
			or not saved.get("reforged") is Dictionary or not Gems._whole(saved.get("next"), 1, 1000000000) \
			or (counted and not saved.get(TESTED) is Dictionary) or (carried and not saved.get(CARRIED) is Dictionary):
		return "has a smith's book that is not known."
	if saved.tools.size() > Cooking.MAX_PLAYERS_SAVED or saved.reforged.size() > Cooking.MAX_PLAYERS_SAVED \
			or (counted and saved[TESTED].size() > Cooking.MAX_PLAYERS_SAVED) \
			or (carried and saved[CARRIED].size() > Cooking.MAX_PLAYERS_SAVED):
		return "has a smith's book with too many players."
	var ids: Dictionary = {}
	var stamps: Dictionary = {}
	for who: Variant in saved.tools:
		var list: Variant = saved.tools[who]
		if not _text(who) or not list is Array or list.size() > int(_data.max_tools):
			return "has a tool rack that is not a short list."
		for row: Variant in list:
			if row is Dictionary and row.has("gem"):
				var gem_problem := _gem_problem(row.gem)
				if gem_problem != "":
					return gem_problem
				var mark := Gems.base_stamp(row.gem)
				if stamps.has(mark):
					return "holds the same stone in two tools."
				stamps[mark] = true
			if not _known_row(row, int(saved.next)) or ids.has(row.id):
				return "has a tool that is not known."
			ids[row.id] = true
	for who: Variant in saved.reforged:
		if not _known_count(who, saved.reforged[who]):
			return "has a reforge count that is not valid."
	if counted:
		for who: Variant in saved[TESTED]:
			if not _known_count(who, saved[TESTED][who]):
				return "has a test count that is not valid."
	if carried:
		for who: Variant in saved[CARRIED]:
			if not _on_rack(saved.tools, who, saved[CARRIED][who]):
				return "has a carried tool that is not on that rack."
	return ""


static func _gem_problem(stone: Variant) -> String:
	if not stone is Dictionary:
		return "has a tool with a stone that is not known."
	var problem := Gems.row_problem(stone)
	if problem != "":
		return problem
	if not stone.has("cut_tenths"):
		return "has a tool with a stone that is not cut."
	return ""


static func _on_rack(tools: Dictionary, who: Variant, tool_id: Variant) -> bool:
	if not _text(who) or not tool_id is int or tool_id < 1:
		return false
	var list: Variant = tools.get(who, [])
	if not list is Array:
		return false
	for row: Variant in list:
		if row is Dictionary and row.get("id") == tool_id:
			return true
	return false


static func _known_row(row: Variant, next_id: int) -> bool:
	if not row is Dictionary:
		return false
	var tested: bool = row.has("tested_tenths") or row.has("tested_day")
	var gemmed: bool = row.has("gem")
	if row.size() != 7 + (2 if tested else 0) + (1 if gemmed else 0):
		return false
	if gemmed and _gem_problem(row.gem) != "":
		return false
	if tested and (not row.has("tested_tenths") or not row.has("tested_day") \
			or not Gems._whole(row.get("tested_tenths"), int(_data.reading_min_tenths), int(_data.reading_max_tenths)) \
			or not Gems._whole(row.get("tested_day"), 0, 1000000000)):
		return false
	return Gems._whole(row.get("id"), 1, next_id - 1) and row.get("kind") is String and _data.kinds.has(row.kind) \
			and _text(row.get("maker")) and _text(row.get("maker_name")) \
			and Gems._whole(row.get("day"), 0, 1000000000) and Gems._whole(row.get("hard_tenths"), 200, 700) \
			and Gems._whole(row.get("shape"), 0, int(_data.shape_max))


static func _known_count(who: Variant, done: Variant) -> bool:
	return _text(who) and done is Dictionary and done.size() == 2 and Gems._whole(done.get("day"), 0, 1000000000) \
			and Gems._whole(done.get("count"), 0, 1000000)


static func _text(value: Variant) -> bool:
	return value is String and value != "" and value.length() <= CoopSession.MAX_TEXT

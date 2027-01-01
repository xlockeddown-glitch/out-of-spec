class_name GreenHatsQuest
extends SideRules
## "Noor and the Nine Green Hats" (slice 1211): Noor knitted nine hats from three balls of green wool.
## Two of the wools look alike under her lamp, and another two look alike in daylight. The player sorts
## the hats by the lamp, again by the window, and then into rows that match in both.
##
## `value` keeps which row every hat is in, as a number in base 3, so both players see the same rows.
## Every number a page sends is below zero: the small ones move a hat and are free, and CHECK carries
## the rows the sender saw.

const ID := "green_hats"
const PICKS: Array[String] = ["day", "lamp", "both"]
const LIGHTS: Array[String] = ["lamp", "day"]
## The floor in front of Noor's shelf, and in front of the roof window in the passage.
const CELLS: Dictionary[String, Vector2i] = {"lamp": Vector2i(3, 1), "day": Vector2i(5, 5)}
## Where Noor stands: by the heater, and from the second stage on by the window.
const NOOR: Dictionary[String, Vector2i] = {"lamp": Vector2i(5, 1), "day": Vector2i(6, 5)}
const MOVE := -1000.0
const CHECK := -100000.0
## `found`: the last try had two hats in one row that don't match.
const SLIP := 1
const ROWS := 3


func stages() -> Array[String]:
	return ["lamp", "day", "both", "sorted", "given"]


func picks(at_stage: String) -> Array[String]:
	return PICKS if at_stage in ["sorted", "given"] else ([] as Array[String])


func costs(value: float) -> bool:
	return value <= CHECK


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "green_hats")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


## The shelves are there from the day Noor asks, and they stay.
static func stands(farm: Node) -> bool:
	return farm.quest_state.has(ID)


static func spot(light: String) -> Vector3:
	return WalkArea.get_area(PolarCrawl.ID).cell_to_world(CELLS[light])


## The places to press, with the light that falls there. While Noor waits by the heater, she is one too.
static func spots(at_stage: String) -> Dictionary[Vector3, String]:
	var found: Dictionary[Vector3, String] = {spot("lamp"): "lamp", spot("day"): "day"}
	if at_stage in ["", "lamp"]:
		found[WalkArea.get_area(PolarCrawl.ID).cell_to_world(NOOR.lamp)] = "lamp"
	return found


## The nearest of those places in reach of `at`, as {at, light}, or nothing.
static func place_at(at: Vector3, at_stage: String, reach: float = WalkArea.REACH_M) -> Dictionary:
	var best := {}
	var all := spots(at_stage)
	for place: Vector3 in all:
		var far: float = Vector2(at.x - place.x, at.z - place.z).length()
		if far <= reach:
			reach = far
			best = {"at": place, "light": all[place]}
	return best


## The light this stage needs, or "" when both will do.
static func needs(at_stage: String) -> String:
	return {"": "lamp", "lamp": "lamp", "day": "day"}.get(at_stage, "")


static func has_rows(at_stage: String) -> bool:
	return at_stage in ["lamp", "day", "both"]


## How many rows the hats can go in.
static func rows_in(at_stage: String) -> int:
	return 3 if at_stage in ["both", "sorted", "given"] else 2


# --- The hats --------------------------------------------------------------------

static func count() -> int:
	return tune().hats.length()


static func row_of(value: float, hat: int) -> int:
	return int(value) / int(pow(ROWS, hat)) % ROWS


static func moved(value: float, hat: int, to: int) -> float:
	return value + (to - row_of(value, hat)) * pow(ROWS, hat)


## The look of a hat in one light: which green it is, and which flecks show in the wool.
static func look(hat: int, light: String) -> int:
	return int(tune().looks[light][tune().hats[hat]])


## Whether two hats match in the light, or the two lights, that this stage is about.
static func alike(a: int, b: int, at_stage: String) -> bool:
	for light: String in LIGHTS:
		if needs(at_stage) in ["", light] and look(a, light) != look(b, light):
			return false
	return true


## The hats in sets that match in the light the players picked: [[hat, ...], ...].
static func sets(pick: String) -> Array[Array]:
	var found: Array[Array] = []
	for hat: int in count():
		var home := found.filter(func(one: Array) -> bool: return alike(one[0], hat, pick))
		if home.is_empty():
			found.append([hat])
		else:
			home[0].append(hat)
	return found


## The first two hats that stand in one row without matching, or nothing when the rows are right. There
## are as many rows as kinds of hat, so rows without such a pair can't split a kind either.
static func wrong_pair(value: float, at_stage: String) -> Array[int]:
	for a: int in count():
		for b: int in range(a + 1, count()):
			if row_of(value, a) == row_of(value, b) and not alike(a, b, at_stage):
				return [a, b]
	return []


## The light in which two hats in one row don't match, for the stage that asks for both.
static func shows_in(pair: Array[int]) -> String:
	return "lamp" if look(pair[0], "lamp") != look(pair[1], "lamp") else "day"


static func check_arg(value: float) -> float:
	return CHECK - value


static func _checked(row: Dictionary, arg: float) -> float:
	var value := CHECK - arg
	if value != roundf(value) or value < 0 or value >= pow(ROWS, count()):
		return -1
	for hat: int in count():
		if row_of(value, hat) >= rows_in(row.stage):
			return -1
	return value


## The hat and the row in a number that moves one, or (-1, -1).
static func _move(row: Dictionary, arg: float) -> Vector2i:
	var sum := MOVE - arg
	if sum != roundf(sum) or sum < 0 or sum >= count() * ROWS or int(sum) % ROWS >= rows_in(row.stage):
		return Vector2i(-1, -1)
	return Vector2i(int(sum) / ROWS, int(sum) % ROWS)


# --- The rules -------------------------------------------------------------------

## The light the sender stands in, or "".
static func _standing(farm: Node, who: String, at_stage: String) -> String:
	var walkers: Node = farm._walkers()
	var entry: Dictionary = walkers.in_area.get(who, {})
	# Somebody who left, made camp or is on the way somewhere is not in the hut any more.
	if farm.place_of(who) != PolarDepth.ZONE or farm.is_camping(who) or farm._in_transit.has(who):
		return ""
	if entry.get("area") != PolarCrawl.ID or not walkers.is_pose(entry.get("pose")):
		return ""
	return place_at(walkers.spot(entry.pose), at_stage, WalkArea.REACH_M + 0.5).get("light", "")


func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm):
		return no
	var light := _standing(farm, who, at_stage)
	if light == "" or needs(at_stage) not in ["", light]:
		return no
	match at_stage:
		"": return "" if act == "step" and arg == "talk" else no
		"sorted": return "" if act == "choose" and arg in PICKS else no
	if act != "answer" or not has_rows(at_stage):
		return no
	var row: Dictionary = farm.side_state[ID]
	if _move(row, arg).x >= 0:
		return ""
	var seen := _checked(row, arg)
	if seen < 0:
		return no
	# A page sends its own moves before its check, so with company a difference is a friend's move.
	if seen != row.value and farm.players_present().size() > 1:
		return line("friend_moved")
	# The same try again gets the same words for free.
	return hint(row) if row.found & SLIP and seen == row.value else ""


func step(_farm: Node, row: Dictionary, _action: String) -> Dictionary:
	row.stage = "lamp"
	row.value = 0.0
	row.found = 0
	return {"row": row, "line": line("lamp")}


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var out := {"right": true, "stage": row.stage, "value": row.value, "found": row.found & ~SLIP, "line": ""}
	var hat := _move(row, value)
	if hat.x >= 0:
		out.value = moved(row.value, hat.x, hat.y)
		return out
	out.value = _checked(row, value)
	var pair := wrong_pair(out.value, row.stage)
	if not pair.is_empty():
		var seen := row.duplicate()
		seen.value = out.value
		return {"right": false, "line": "", "hint": hint(seen), "hint_bit": SLIP, "value": out.value, "found": out.found}
	out.stage = {"lamp": "day", "day": "both", "both": "sorted"}[row.stage]
	out.line = line("right_" + row.stage)
	return out


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "given"
	return {"row": row, "line": line("end_" + pick)}


static func hint(row: Dictionary) -> String:
	var pair := wrong_pair(row.value, row.stage)
	if pair.is_empty():
		return ""
	return line("mixed_" + (shows_in(pair) if row.stage == "both" else row.stage), {"a": SP811.integer(pair[0] + 1), "b": SP811.integer(pair[1] + 1)})


# --- The page --------------------------------------------------------------------

## `light`: where this player stands. `friends`: somebody else is playing, so each can stand in one light.
static func card(row: Dictionary, light: String, friends: bool = false) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step", "cost": has_rows(row.stage)}
	if needs(row.stage) not in ["", light]:
		page.cost = false
		page.lines = [line("moved")]
		return page
	match row.stage:
		"":
			page.lines = [line("intro"), line("why")]
			page.choices = {"talk": line("start")}
		"lamp", "day", "both":
			page.action = &"side_answer"
			page.lines = [line(row.stage), line("how")]
			if row.stage == "both":
				page.lines = [line("both"), line("friends" if friends else "walk_" + light)]
			if row.found & SLIP:
				page.lines[0] = hint(row)
			page.choices = {CHECK: line("check")}
		"sorted":
			page.action = &"side_choose"
			page.lines = [line("sorted"), line("ask_pick")]
			for pick: String in PICKS:
				page.choices[pick] = line("pick_" + pick)
		"given":
			page.lines = [line("end_" + row.pick), line("again_" + light)]
	return page

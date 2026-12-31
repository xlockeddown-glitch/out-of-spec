class_name PimMapQuest
extends SideRules

const ID := "pims_big_tunnel"
const STAGES: Array[String] = ["asked", "sighted", "found", "fixed", "named"]
const PICKS: Array[String] = ["warning", "rock", "magnet"]
const ENDINGS := {"warning": "warned", "rock": "explained", "magnet": "drawn"}
const ALL := 15
const HINT := 1 << 4
const MARK := 1000  # Keep late mark answers out of the bearing question.
const WHALE := 2

static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "big_tunnel")

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["fixed", "named"] else ([] as Array[String])

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) and QuestEngine.is_done(farm, GalleryQuests.ID) \
		and OlympusDepth.ZONE in farm.zones_unlocked

static func can_ask(farm: Node) -> bool:
	return offered(farm) and farm.side_state[ID].stage == ""

## Whether E at Pim asks about the map. An open breakfast log comes first unless this quest is pinned.
static func takes_talk(farm: Node) -> bool:
	return can_ask(farm) and (not BreakfastCase.has_log(farm) or QuestPin.pinned() == ID)

static func bearing() -> int:
	return int(tune().back[WHALE]) - 180

## Lay the chalk out on the true bearings, clockwise from north.
static func stop(i: int) -> Vector3:
	var data := tune()
	var at := Vector3(data.door_m[0], 0, data.door_m[1])
	for leg: int in i:
		var angle := deg_to_rad(bearing() if leg == WHALE else data.forward[leg])
		at += Vector3(sin(angle), 0, -cos(angle)) * float(data.leg_m)
	return at

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm):
		return no
	if stage == "":
		if act != "step" or arg != "talk" or farm.place_of(who) != ZonePresence.FARM or farm._walkers().is_in_area(who) \
				or GalleryQuests.pim_in_gallery(farm):
			return no
		return "" if ClaimCase.foot_of(farm, who).distance_to(SecondCase.spot("pim")) <= SecondCase.REACH_M else no
	var data := tune()
	if stage == "asked":
		if act != "read" or arg not in range(4):
			return no
		return "" if at_hub_stop(farm, who, OlympusDepth.ZONE, stop(arg), data.reach_m) else line("near")
	var near := false
	for i: int in 4:
		if at_hub_stop(farm, who, OlympusDepth.ZONE, stop(i), data.reach_m):
			near = true
			break
	if not near:
		return line("near")
	if stage == "fixed":
		return "" if act == "choose" and arg in PICKS else no
	if act != "answer" or stage not in ["sighted", "found"]:
		return no
	if stage == "sighted" and (arg < MARK or arg >= MARK + 4 or floorf(arg) != arg):
		return no
	if stage == "found" and arg >= MARK and arg < MARK + 4 and floorf(arg) == arg:
		return no
	var row: Dictionary = farm.side_state[ID]
	return why(stage, arg) if row.found & HINT and row.value == arg else ""

func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": line("lend")}

static func next_mark(row: Dictionary) -> String:
	for i: int in 4:
		if not row.found & (1 << i):
			return line("next").format({"mark": tune().marks[i]})
	return line("ballast")

func read(_farm: Node, row: Dictionary, _thing: int) -> Dictionary:
	if row.found == ALL:
		row.stage = "sighted"
	return {"row": row, "line": next_mark(row)}

static func degrees(n: int) -> String:
	return SP811.integer(n) + "°"

static func words(key: String) -> String:
	var f: Array = tune().forward
	var b: Array = tune().back
	return line(key).format({"half": degrees(180), "door": degrees(f[0]), "boot": degrees(b[0]),
		"out": degrees(f[1]), "back": degrees(f[1] + 180), "read": degrees(b[1]), "gap": degrees(b[1] - f[1]),
		"shown": degrees(f[2]), "lunch": degrees(b[2]), "error": degrees(f[2] - bearing()),
		"guess": degrees(tune().guess), "true": degrees(bearing())})

static func why(stage: String, value: float) -> String:
	if stage == "found":
		return words("why")
	return words("lunch" if value == MARK + 3 else "ends")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var mark: bool = row.stage == "sighted"
	var right: bool = value == MARK + WHALE if mark else absf(value - bearing()) <= tune().tolerance
	if not right:
		return {"right": false, "line": "", "hint": why(row.stage, value), "hint_bit": HINT}
	return {"right": true, "stage": "found" if mark else "fixed", "found": ALL, "line": words("iron" if mark else "fixed")}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "named"
	return {"row": row, "line": line(ENDINGS[pick])}

static func table(row: Dictionary) -> Array:
	var data := tune()
	var cells := [line("leg"), line("forward"), line("back")]
	for i: int in 3:
		cells.append(data.marks[i] + " to " + data.marks[i + 1])
		cells.append(degrees(data.forward[i]) if row.found & (1 << i) else "")
		cells.append(degrees(data.back[i]) if row.found & (2 << i) else "")
	return cells

## A page opened at the ship stays there even when a friend takes the last sight.
static func card(row: Dictionary, mark: int = -1) -> Dictionary:
	var page := {"lines": [], "choices": {}, "table": [], "hint": ""}
	var names: Array = tune().marks
	if mark < 0:
		if row.stage == "":
			page.lines = [line("intro"), line("marks")]
			page.action = &"side_step"
			page.choices["talk"] = line("borrow")
		else:
			page.lines = [line("lend")]
		return page
	page.table = table(row)
	match row.stage:
		"asked":
			if row.found & (1 << mark):
				page.lines = [next_mark(row)]
			else:
				var targets: Array = []
				for i: int in [mark - 1, mark + 1]:
					if i in range(4):
						targets.append(names[i])
				page.lines = [line("aim").format({"mark": names[mark], "targets": " and ".join(targets)})]
				page.action = &"side_read"
				page.choices[mark] = line("one" if mark in [0, 3] else "read").format({"mark": names[mark]})
		"sighted":
			page.lines = [line("ballast"), words("which")]
			page.action = &"side_answer"
			for i: int in 4:
				page.choices[float(MARK + i)] = names[i]
		"found":
			page.lines = [words("iron"), words("guess"), line("bearing")]
			page.unit = "°"
		"fixed":
			page.lines = [words("fixed")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"named":
			page.lines = [line(ENDINGS[row.pick])]
	if row.found & HINT:
		page.hint = why(row.stage, row.value)
	return page

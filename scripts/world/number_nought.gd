class_name NumberNought
extends RefCounted

const ID: String = "number_nought"
const LADDER := Vector2i(1, 8)
const HOIST := Vector2i(11, 8)
const CELLS: Dictionary[String, Vector2i] = {
	"mark": Vector2i(5, 2), "tip": Vector2i(9, 2), "shelf": Vector2i(12, 1),
	"label": Vector2i(1, 5), "chalk": Vector2i(6, 6), "drum": Vector2i(14, 8), "tank": Vector2i(13, 4)}

static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = PatchQuests.line("cellar")
	area.no_hatch = true
	area.spawn_cell = LADDER
	area.hatch_cell = LADDER
	area.rows = PackedStringArray([
		"#################", "####..####....###", "##.............##", "#..............##",
		"##...###........#", "#....###....x...#", "#.............#.#", "##.......##.vv..#",
		"#........##.vv..#", "###..........x.##", "#################"])
	area.look = {"wall": Color("#a05430"), "floor": Color("#cf9460"), "ambient": Color("#ffd7a1"),
		"bg": Color("#341f24"), "ambient_energy": 0.82}
	return area

const DOOR: String = "nought_hatch"
const ROPE: String = "nought_hoist"
const FRONT := PatchQuests.HATCH_AT + Vector2(1.3, 1.3)
const BACK := PatchQuests.HATCH_AT - Vector2(2, 2)

static func is_open(farm: Node) -> bool:
	return farm.side_state.get(PatchQuests.ID, SideCase.EMPTY).stage in ["open", "measured", "told", "settled"]

static func doors() -> Array[Dictionary]:
	return [
		{"id": DOOR, "open": is_open, "ends": [
			{"area": "", "spot": AiringCupboard.spot.bind(FRONT), "text": PatchQuests.line("enter")},
			{"area": ID, "cell": LADDER, "land": LADDER, "text": PatchQuests.line("out")}]},
		{"id": ROPE, "open": AiringCupboard.from_below, "ends": [
			{"area": "", "spot": AiringCupboard.spot.bind(BACK), "text": PatchQuests.line("rope")},
			{"area": ID, "cell": HOIST, "land": HOIST, "text": PatchQuests.line("up")}]},
	]

static func enter(farm: Node, who: String) -> Dictionary:
	var why: String = ""
	if FarmCommands.guest:
		why = "host"
	elif who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		why = "player"
	elif not PatchQuests.on_patch(farm, who):
		why = "foot"
	elif ClaimCase.foot_of(farm, who).distance_to(PatchQuests.HATCH_AT) > WalkArea.REACH_M:
		why = "far"
	elif not is_open(farm):
		why = "shut"
	if why != "":
		return {"ok": false, "line": PatchQuests.line(why)}
	farm._walkers().open_side_door(who, DOOR, Time.get_ticks_msec())
	return {"ok": true, "line": PatchQuests.line("enter")}

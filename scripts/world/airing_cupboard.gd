class_name AiringCupboard
extends RefCounted
## The still hollow behind the crack by the Groundfall camp (slice 606): its plan, its two ways out, and
## who may go in. Words are in data/airing_cupboard.json. Quest slice 607 sets the stage that opens it.

const ID: String = "airing_cupboard"
const QUEST: String = "the_hill_breathes"
const DOOR: String = "groundfall_crack"
const ROPE: String = "cupboard_rope"
const REACH: float = 2.6
const SPAWN := Vector2i(9, 9)
const EXIT := Vector2i(9, 10)
const HOLE := Vector2i(5, 5)
const CELLS: Dictionary[String, Vector2i] = {
	"crack": SPAWN, "sunbeam_bench": Vector2i(10, 6), "breathing_gap": Vector2i(9, 1),
	"pea_wall": Vector2i(4, 1), "sock": Vector2i(1, 6),
}

static var _lines: Dictionary = {}


static func line(key: String) -> String:
	if _lines.is_empty():
		_lines = JSON.parse_string(FileAccess.get_file_as_string("res://data/airing_cupboard.json"))
	return _lines[key]


## Open once the camp has voted and the quest has levered the crack, and from then on for good.
static func is_open(farm: Node) -> bool:
	return VoteCase.stage_of(farm) == "settled" and SideCase.filled(farm.side_state)[QUEST].stage in ["open", "found", "measured", "told"]


## Why `who` can't go in, as the key of a line, or "". The host decides.
static func _problem(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return "host"
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return "player"
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite() or farm.place_of(who) != ZonePresence.FARM or farm._walkers().is_in_area(who) or farm._walkers().is_riding(who):
		return "foot"
	if at.distance_to(CupboardCrack.MOUTH) > REACH:
		return "far"
	if not is_open(farm):
		return "wide" if VoteCase.stage_of(farm) == "settled" else "thin"
	return ""


static func enter(farm: Node, who: String) -> Dictionary:
	var why: String = _problem(farm, who)
	if why != "":
		return {"ok": false, "line": line(why)}
	farm._walkers().open_side_door(who, DOOR, Time.get_ticks_msec())
	return {"ok": true, "line": line("enter")}


static func spot(farm: Node, at: Vector2) -> Vector3:
	return Vector3(at.x, Terrain.height(at, farm.dug), at.y)


## The rope only goes well from below, so it is never a way in.
static func from_below(_farm: Node) -> bool:
	return false


static func doors() -> Array[Dictionary]:
	return [
		{"id": DOOR, "open": is_open, "ends": [
			{"area": "", "spot": spot.bind(CupboardCrack.FRONT), "text": line("enter")},
			{"area": ID, "cell": EXIT, "land": SPAWN, "text": line("out")}]},
		{"id": ROPE, "open": from_below, "ends": [
			{"area": "", "spot": spot.bind(CupboardCrack.BACK), "text": line("rope")},
			{"area": ID, "cell": HOLE, "land": HOLE + Vector2i.DOWN, "text": line("up")}]},
	]


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = line("title")
	area.no_hatch = true
	area.spawn_cell = SPAWN
	area.hatch_cell = EXIT
	area.rows = PackedStringArray([
		"#################", "###...##....##.##", "##..............#", "#..............##",
		"#.............###", "##.....#.......##", "#......#........#", "##..............#",
		"###............##", "##............###", "####..##...#..###", "#################"])
	area.look = {"wall": Color("#526378"), "floor": Color("#78999b"), "ambient": Color("#c2deff"),
		"bg": Color("#142739"), "ambient_energy": 0.83}
	return area

class_name CircusTank
extends RefCounted
## The old propellant tank where the Flying Tollivers live and practice (slice 1030): the room's
## floor plan, its one door, and who may come in. CircusFront draws it on the farm and
## CircusTankRoom draws the inside.

const ID: String = "circus_tank"
const DOOR: String = "circus_door"
const LAB_LEVEL: int = 10
const IN := Vector2i(2, 6)
const OUT := Vector2i(1, 6)
const CELLS: Dictionary[String, Vector2i] = {"zaza": Vector2i(6, 6), "pole": Vector2i(4, 6)}
## Slice 1032: the winch stands apart from the two above, which a question can be answered from.
const WINCH := Vector2i(3, 5)
## Slice 1033: where Gus stands at his drum.
const GUS := Vector2i(8, 6)
## Slice 1035: where the four benches are set down, and the plank over the barrel. These are only there to
## use while "Opening Night" needs them.
const MARKS: Array[String] = ["mark_1", "mark_2", "mark_3", "mark_4"]
const LATER: Dictionary[String, Vector2i] = {"mark_1": Vector2i(4, 7), "mark_2": Vector2i(6, 7), "mark_3": Vector2i(4, 8), "mark_4": Vector2i(6, 8), "plank": Vector2i(3, 7)}


static func line(key: String) -> String:
	return DataManager.get_value(&"side_quests", "the_tank/" + key)


## One round ring. The net and all behind it is out of bounds, so nobody stands under a landing.
static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = line("title")
	area.no_hatch = true
	area.spawn_cell = IN
	area.hatch_cell = OUT
	area.rows = PackedStringArray([
		"###########", "###########", "###########", "###########", "###########",
		"##.......##", "#........##", "##.......##", "###.....###", "###########", "###########"])
	area.look = {"wall": Color("#7f8ea3"), "floor": Color("#d9a562"), "ambient": Color("#ffdcae"),
		"bg": Color("#3a2230"), "ambient_energy": 0.78}
	return area


static func is_open(farm: Node) -> bool:
	return farm.lab_level() >= LAB_LEVEL or MindTheNetQuest.stage(farm) != ""


static func doors() -> Array[Dictionary]:
	return [{"id": DOOR, "open": is_open, "ends": [
		{"area": "", "spot": AiringCupboard.spot.bind(CircusFront.FRONT), "text": line("enter")},
		{"area": ID, "cell": OUT, "land": IN, "text": line("out")}]}]


static func enter(farm: Node, who: String) -> Dictionary:
	var why: String = ""
	if FarmCommands.guest:
		why = "host"
	elif who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		why = "player"
	elif who in farm._in_transit or farm.is_camping(who) or not ClaimCase.foot_of(farm, who).is_finite():
		why = "foot"
	elif ClaimCase.foot_of(farm, who).distance_to(CircusFront.FRONT) > WalkArea.REACH_M:
		why = "far"
	elif not is_open(farm):
		why = "shut"
	if why != "":
		return {"ok": false, "line": line("soon").format({"level": LAB_LEVEL}) if why == "shut" else line(why)}
	farm._walkers().open_side_door(who, DOOR, Time.get_ticks_msec())
	return {"ok": true, "line": line("enter")}

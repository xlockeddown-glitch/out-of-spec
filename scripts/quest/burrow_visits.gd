class_name BurrowVisits
extends RefCounted
## Dr. Lin's evenings. Only the day somebody first sat beside her goes in the book.
## Hours, intervals and places are [PLACEHOLDER].

const FROM_H := 18.0
const UNTIL_H := 21.0
const EVERY := 3
const PLACES: Dictionary[String, Vector2i] = {
	"porch": Vector2i(2, 2), "chair1": Vector2i(12, 7), "chair2": Vector2i(11, 7),
}


static func lin(farm: Node) -> String:
	var hour: float = GameClock.get_hour()
	if hour < FROM_H or hour >= UNTIL_H:
		return ""
	var day: int = GameClock.get_day_index()
	var signed: bool = farm.burrow_end_state.get("signed", 0) != 0
	# Finish this evening even if somebody just sat down on an extra visit.
	if day % EVERY != 0 and not (signed and farm.burrow_end_state.get("last", 0) in [0, day]):
		return ""
	if signed:
		return "chair2"
	var stage: int = BurrowCase.ORDER.find(farm.burrow_end_stage)
	if stage >= BurrowCase.ORDER.find("walkout"):
		return "chair1"
	return "porch" if stage >= BurrowCase.ORDER.find("probes") else ""


static func sit(farm: Node, who: String) -> Dictionary:
	var why: String = BurrowSoil._guard(farm, who, "chairs")
	if why != "":
		return BurrowSoil._reply(false, why)
	if farm.burrow_end_state["signed"] == 0:
		return BurrowSoil._reply(false, BurrowCase.line("visit/unsigned"))
	if lin(farm) != "chair2":
		return BurrowSoil._reply(false, BurrowCase.line("visit/away"))
	if farm.burrow_end_state["last"] != 0:
		return { "ok": false, "line": "", "replay": true }
	farm.burrow_end_state["last"] = mini(GameClock.get_day_index(), BurrowCase.MAX_DAY)
	farm.burrow_end_changed.emit()
	return BurrowSoil._reply(true, "")


static func lin_line(farm: Node) -> String:
	var place: String = lin(farm)
	if place == "":
		return ""
	# Count visits, so the three-day interval does not give the same line every time.
	var day: int = GameClock.get_day_index()
	var turn: int = day if place == "chair2" and farm.burrow_end_state["last"] in [0, day] else day / EVERY
	return BurrowCase.line("visit/%s_%d" % [place, posmod(turn - 1, 3)])


static func taddy(farm: Node) -> String:
	if lin(farm) != "":
		return BurrowCase.line("visit/came")
	var turn: int = (GameClock.get_day_index() - 1) % 3
	if turn == 0:
		return BurrowCase.line("visit/relax")
	if turn == 1:
		return BurrowCase.line("visit/bell")
	var inside: Dictionary = farm._walkers().area_poses(BurrowEnd.ID)
	for who: String in inside:
		if farm.robots.has(who):
			return BurrowCase.line("visit/bell")
	var people: int = inside.size()
	if people < 1 or people > CoopSession.MAX_PLAYERS:
		return BurrowCase.line("visit/relax")
	return BurrowCase.line("visit/legs") % [BurrowPaper._number(people), BurrowPaper._number(people * 2)]


## Measure to the same mark each time: Bay/Home/Door, the starter door. The young
## later make separate mouths, but the six starter positions stay fixed.
static func distance_m(place: String) -> float:
	var at: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(PLACES[place])
	var nearest: float = INF
	for x: float in BurrowEndRoom.BAY_X:
		for side: float in [-1.0, 1.0]:
			var mouth := Vector2(x, side * BurrowEndRoom.BAY_Z) + BurrowHomes.START
			nearest = minf(nearest, Vector2(at.x, at.z).distance_to(mouth))
	return nearest


## Match BurrowEndRoom._pose, including a leader already at her mouth during a walk.
## Fall back to the first occupied bay. Never uncover or move a spider for the camera.
static func door(farm: Node) -> Dictionary:
	var homes: Dictionary = farm.burrow_end_state["homes"]
	var first: Dictionary = { "bay": -1, "pal": "", "at": Vector2.ZERO }
	var day: int = GameClock.get_day_index()
	for i: int in BurrowSoil.KINDS.size():
		var kind: String = BurrowSoil.KINDS[i]
		if not homes.has(kind):
			continue
		var home: Dictionary = homes[kind]
		var gone: float = BurrowHomes.progress(home)
		if first["bay"] == -1:
			first["bay"] = i
			first["at"] = BurrowHomes.START if gone < 1.0 else BurrowHomes.MOUTHS[0]
		if (gone < 0.0 or gone >= 1.0) and SpiderHabits.part_now(kind) == SpiderHabits.Part.DAY:
			continue
		if gone < 0.0:
			return { "bay": i, "pal": kind, "at": BurrowHomes.START }
		var count: int = home["count"]
		for index: int in count:
			var mouth: int = count - index
			if gone >= 1.0 and BurrowBook.is_closed(kind, mouth, day):
				continue
			if BurrowHomes.walk_at(index, count, gone)["home"]:
				return { "bay": i, "pal": kind, "at": BurrowHomes.MOUTHS[mouth - 1] }
	first["bay"] = maxi(first["bay"], 0)
	return first


static func last_steps(farm: Node) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	var pal: String = door(farm)["pal"]
	var values: Dictionary = { "pal": Substrates.species_name(pal) if pal != "" else "" }
	for place: String in PLACES:
		values[place] = "%.1f" % distance_m(place)
	var skip: Array[String] = ["hidden" if pal != "" else "out", "inside" if pal != "" else "sight",
		"rule" if ZoneSign.is_up(farm) else "sign"]
	for source: Dictionary in DataManager.get_value(BurrowCase.TABLE, "last_talk", []):
		if source["id"] in skip:
			continue
		var step: Dictionary = source.duplicate(true)
		if step.has("line"):
			step["line"] = str(step["line"]).format(values)
		steps.append(step)
	return steps

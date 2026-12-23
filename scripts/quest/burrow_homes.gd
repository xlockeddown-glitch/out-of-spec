class_name BurrowHomes
extends RefCounted
## Slice 512: settling a group in a bay, and the night it walks out. The path is pure, in the bay's own
## meters (x, z), and the same for every ground kind.

const MAX_COUNT: int = 6
const WALK_H: float = 1.0
## The page recognizes the invitation by its cue, even when the wording changes.
const COMPANY_SOUND: String = "company"
## One path leaves the starter burrow and rounds the bed. The mouths lie just off it, clear of the
## starter burrow, both places a tag stands, and the glass.
const START := Vector2(-0.7, 0.0)
const PATH: Array[Vector2] = [Vector2(-1.05, 1.15), Vector2(0.0, 1.2), Vector2(1.1, 1.1),
	Vector2(1.05, 0.0), Vector2(1.1, -1.1), Vector2(0.0, -1.2)]
const MOUTHS: Array[Vector2] = [Vector2(-1.25, 1.4), Vector2(0.0, 1.45), Vector2(1.35, 1.35),
	Vector2(1.35, 0.0), Vector2(1.35, -1.35), Vector2(0.0, -1.45)]
## Along the path. Wide enough that even round its sharpest corner two stay 0.3 m apart.
const FOLLOW_M: float = 0.55


static func mouths(count: int) -> Array[Vector2]:
	if count < 1 or count > MAX_COUNT:
		return []
	return MOUTHS.slice(0, count)


## The longest route sets the pace. Each turn is farther from the last than the gap in the line.
static func line_length(count: int) -> float:
	if count < 1 or count > MAX_COUNT:
		return 0.0
	var length: float = START.distance_to(PATH[0])
	for i: int in range(1, count):
		length += PATH[i - 1].distance_to(PATH[i])
	return length + PATH[count - 1].distance_to(MOUTHS[count - 1])


## The leader goes farthest. Each follower uses the same distance along the silk, one gap behind.
static func walk_at(index: int, count: int, t: float) -> Dictionary:
	if count < 1 or count > MAX_COUNT or index < 0 or index >= count:
		return { "position": START, "heading": 0.0, "out": false, "home": false }
	var turn: int = count - 1 - index
	var gone: float = maxf(0.0, clampf(t, 0.0, 1.0) * line_length(count) - FOLLOW_M * index)
	var left: float = gone
	var at: Vector2 = START
	var leg: int = 0
	while leg <= turn and left > at.distance_to(PATH[leg]):
		left -= at.distance_to(PATH[leg])
		at = PATH[leg]
		leg += 1
	var end: Vector2 = PATH[leg] if leg <= turn else MOUTHS[turn]
	var home: bool = leg > turn and left >= at.distance_to(end) - 0.00001
	return { "position": end if home else at.move_toward(end, left), "heading": atan2(end.x - at.x, end.y - at.y),
		"out": gone > 0.0, "home": home }


## How far along a home's walk the clock is: -1.0 before it, 1.0 once it is over.
static func progress(home: Dictionary) -> float:
	if home["walk"] < 0.0:
		return -1.0
	if GameClock.elapsed_days >= home["walk"] + WALK_H / GameClock.HOURS_PER_DAY:
		return 1.0
	return maxf(0.0, (GameClock.elapsed_days - home["walk"]) * GameClock.HOURS_PER_DAY / WALK_H)


## Host command: one group per bed, moved at once from the rack into the saved home. Not a sale.
static func settle(farm: Node, who: String, kind: String, count: int) -> Dictionary:
	var why: String = BurrowSoil._guard(farm, who, BurrowSoil.STATIONS["bed"])
	if why == "" and BurrowCase.ORDER.find(farm.burrow_end_stage) < BurrowCase.ORDER.find("beds"):
		why = BurrowCase.line("home/before")
	if why == "" and TankRoom.habit_of(kind) == TankRoom.Habit.TREE:
		why = BurrowCase.line("home/tree")
	if why == "" and kind not in BurrowSoil.KINDS:
		why = BurrowCase.line("home/kind")
	if why == "" and farm.burrow_end_state["homes"].has(kind):
		why = BurrowCase.line("home/occupied")
	var rack: Dictionary = farm.pairing_state["slings"]
	if why == "" and not rack.has(kind):
		why = BurrowCase.line("home/none")
	if why == "" and (count < 1 or count > MAX_COUNT or count > int(rack[kind])):
		why = BurrowCase.line("home/count")
	if why != "":
		return { "ok": false, "line": why }
	var left: int = int(rack[kind]) - count
	if left == 0:
		rack.erase(kind)
	else:
		rack[kind] = left
	var first: bool = farm.burrow_end_state["homes"].is_empty()
	farm.burrow_end_state["homes"][kind] = { "count": count, "day": GameClock.get_day_index(), "walk": -1.0 }
	if first:
		BurrowCase.move_on(farm, "settled", GameClock.get_day_index())
	farm._award_lab_xp("burrow_home", who)
	farm.pairing_changed.emit()
	farm.burrow_end_changed.emit()
	return { "ok": true, "line": BurrowCase.line("home/done") % [count, Substrates.species_name(kind)] }


## Why a settled group can't walk out yet, or "": its first night comes first, and then a dusk.
static func waits_for(kind: String, home: Dictionary) -> String:
	if home["walk"] >= 0.0:
		return ""
	if GameClock.get_day_index() <= home["day"]:
		return BurrowCase.line("home/next_day")
	return BurrowCase.line("home/dusk") if SpiderHabits.part_now(kind) == SpiderHabits.Part.DAY else ""


## Host command: it waits for company, but `go_ahead` means nobody can hold it up.
static func walk(farm: Node, who: String, kind: String, go_ahead: bool) -> Dictionary:
	var why: String = BurrowSoil._guard(farm, who, BurrowSoil.STATIONS["bed"])
	var homes: Dictionary = farm.burrow_end_state["homes"]
	var home: Dictionary = homes.get(kind, {})
	if why == "" and home.is_empty():
		why = BurrowCase.line("home/missing")
	if why == "" and home["walk"] >= 0.0:
		why = BurrowCase.line("home/walked")
	if why == "":
		why = waits_for(kind, home)
	if why != "":
		return { "ok": false, "line": why }
	var missing: Array[String] = []
	var walkers: Node = farm._walkers()
	var bays: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(BurrowEnd.CELLS["bays"])
	var poses: Dictionary = walkers.area_poses(BurrowEnd.ID)
	for id: Variant in poses:
		var at: Vector3 = walkers.spot(poses[id])
		if str(id) != who and Vector2(at.x - bays.x, at.z - bays.z).length() > WalkArea.REACH_M:
			missing.append(CoopUI.player_name(str(id), farm))
	missing.sort()
	if not missing.is_empty() and not go_ahead:
		return { "ok": false, "line": BurrowCase.line("home/company") % ", ".join(missing), "sound": COMPANY_SOUND }
	home["walk"] = GameClock.elapsed_days
	if farm.burrow_end_stage == "settled":
		BurrowCase.move_on(farm, "walkout", GameClock.get_day_index())
	farm.burrow_end_changed.emit()
	return { "ok": true, "line": BurrowCase.line("home/walk_started") }


## Save validator, after BurrowSoil has passed the stage. Constants only, so no data edit changes it.
static func problem(state: Dictionary) -> String:
	const BAD: String = "'burrow_end_state' has a bad %s."
	var homes: Variant = state["homes"]
	if not homes is Dictionary:
		return BAD % "homes"
	var any_walked: bool = false
	for kind: Variant in homes:
		var row: Variant = homes[kind]
		if not kind is String or kind not in BurrowSoil.KINDS:
			return BAD % "home kind"
		if not row is Dictionary or row.size() != 3 or not row.has_all(["count", "day", "walk"]):
			return BAD % "home"
		if typeof(row["count"]) != TYPE_INT or row["count"] < 1 or row["count"] > MAX_COUNT:
			return BAD % "home count"
		if typeof(row["day"]) != TYPE_INT or row["day"] < 0:
			return BAD % "home day"
		if typeof(row["walk"]) != TYPE_FLOAT or not is_finite(row["walk"]) or (row["walk"] != -1.0 and row["walk"] < float(row["day"])):
			return BAD % "home walk"
		any_walked = any_walked or row["walk"] >= 0.0
	var stage: String = str(state["stage"])
	if BurrowCase.ORDER.find(stage) <= BurrowCase.ORDER.find("beds") and not homes.is_empty():
		return BAD % "home before its stage"
	if stage == "settled" and (homes.is_empty() or any_walked):
		return BAD % "settled homes"
	if stage in ["walkout", "counted"] and not any_walked:
		return BAD % "walkout homes"
	return ""

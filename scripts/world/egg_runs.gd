class_name EggRuns
extends RefCounted

const POINTS := [
	[Vector2(23, -29), Vector2(25, -31), Vector2(25, -25)],
	[Vector2(37, 17), Vector2(37, 13), Vector2(33, 21)],
	[Vector2(-35, 5), Vector2(-37, 7), Vector2(-41, -3)]]
const COUNT := 3

# Read the same two mornings as the trays. Nothing reserves a nest's cell.
static func place(farm: Node, nest: int, day: int) -> Vector2:
	return KeptSpots.today(farm, "egg_runs", nest, day, _pick)

static func _pick(farm: Node, nest: int, day: int) -> Vector2:
	var sites := MugTrays._sites(farm.world_seed, day) + SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	var ground := FarmBorders.open_ground(farm.world_seed)
	for at: Vector2 in POINTS[nest]:
		var cell := Terrain.cell_at(at)
		if cell in paths and OldShapes.open(farm, at) and not WellRig.on_pad(farm.well_state, cell) \
				and cell not in ground.dressing and ground.is_free(at, 0.96, {}) and not DrawnPaths.on_drawn_path(at, 0.9) \
				and not sites.any(func(p: Vector2) -> bool: return p.distance_to(at) < 3):
			return at
	return Vector2.INF

static func pose_id(turn: Dictionary) -> String:
	return str(turn.slot * 3 + POINTS[turn.slot].find(turn.at))

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	var nest := id.to_int() / 3
	KnockStones.queue_pose(walkers, who, phase, mode, {"at": POINTS[nest][id.to_int() % 3], "egg": nest})

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._egg_turns:
		var turn: Dictionary = walkers.farm._egg_turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, "egg", pose_id(turn), "turn", turn.answer.mode, player)

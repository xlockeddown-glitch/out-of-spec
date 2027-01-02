class_name PuffBoat
extends RefCounted

const COUNT := 3
const BASKET_M := 1.2
const CENTERS := [Vector2(-56.5, -9), Vector2(-70.5, 66), Terrain.WASH_AT]
const FORD := 2
static var _banks: Dictionary[int, Array] = {}
static var _shore := PackedFloat32Array()

# The basket stands just beyond casting range. The leaf starts well inside
# the sandy lip. Keep even the corners of the jetty and a spinning bow wet.
static func point(slot: int, at: Vector2, across: float, along: float) -> Vector2:
	var center: Vector2 = CENTERS[slot]
	var out := center.direction_to(at)
	var distance := lerpf(1.42, -0.85, along) if slot == FORD else lerpf(4.15, -0.35, along)
	return center + (Vector2.DOWN * 0.45 if slot == FORD else Vector2.ZERO) + out * distance + out.orthogonal() * across * 0.72

static func wet(slot: int, p: Vector2) -> bool:
	if slot != FORD:
		return WestRiver.shore_m(p) < -1.0 and WestRiver.depth_m(p) > 0.15 and not WestRiver.on_bridge(p, 1)
	if _shore.is_empty():
		_shore = CuteNearLook.shoreline()
	var way := (p - Terrain.WASH_AT) / Terrain.WASH_RADII
	var turn := floori(fposmod(way.angle(), TAU) / TAU * CuteNearLook.TURNS) % CuteNearLook.TURNS
	var edge := minf(_shore[turn], _shore[(turn + 1) % CuteNearLook.TURNS])
	return way.length() < edge and (p - Terrain.WASH_AT).length() + CuteNearLook.POND_REACH_M + 0.18 < CuteNearLook._way(turn).length() * edge \
		and Terrain.water_depth_m(p, true) > 0.14

static func _fits(slot: int, at: Vector2) -> bool:
	for i: int in range(-3, 26):
		for j: int in range(-6, 7):
			if not wet(slot, point(slot, at, j * 0.25, i * 0.05)):
				return false
	return true

# Only the fixed shore needs a sweep. The skip shelf and the entire bottle
# bend are outside these three bays.
static func banks(slot: int) -> Array:
	if slot in _banks:
		return _banks[slot]
	var choices: Array[Vector2] = []
	for i: int in 64:
		var out := Vector2.from_angle(TAU * i / 64)
		var at: Vector2 = CENTERS[slot] + out * 7
		if slot == FORD:
			at = Terrain.WASH_AT + out * (2.7 + 1.0 / (out / Terrain.WASH_RADII).length())
		else:
			for step: int in 4:
				at += out * (2.85 - WestRiver.shore_m(at))
			if WestRiver.shore_m(at) > 3.35 or WestRiver.on_bridge(at, 3) or at.distance_to(StationLayout.LAKE_SHORE_AT) < 4:
				continue
		if GameState.Castles.by_sand(at, 0.8) or Fishing.by_ford(at) or Fishing.by_river(at) or Terrain.water_depth_m(at, true) > 0:
			continue
		if _fits(slot, at):
			choices.append(at)
	choices.make_read_only()
	_banks[slot] = choices
	return choices

static func place(farm: Node, slot: int, day: int) -> Vector2:
	return KeptSpots.today(farm, "puff_boats", slot, day, _pick)

static func _pick(farm: Node, slot: int, day: int) -> Vector2:
	if not Terrain.river_cut or slot < 0 or slot >= COUNT:
		return Vector2.INF
	var choices := banks(slot)
	var paths := SurveyNails.paths(farm)
	var sites := MugTrays._sites(farm.world_seed, day) + SurveyNails.spots(farm, day) + LinsDisplay.spots(farm.world_seed, day)
	var ground := FarmBorders.open_ground(farm.world_seed)
	var start := ZoneDepth.stream(farm.world_seed, "basket", slot, day)
	for i: int in choices.size():
		var at: Vector2 = choices[(start + i) % choices.size()]
		var cell := Terrain.cell_at(at)
		if cell not in paths or cell in ground.dressing or not OldShapes.open(farm, at) or not ground.is_free(at, 0.8, {}):
			continue
		if not DrawnPaths.on_dealt_path(at, 0.8) and not sites.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4.0):
			return at
	return Vector2.INF

static func near(farm: Node, who: String, at: Vector2) -> bool:
	if not OldShapes.near(farm, who, at) or not GameState.Castles.near(farm, who, at):
		return false
	# Guests see the line pose. Only the host keeps the bite.
	var phase: String = farm._walkers().lines.get(who, {}).get("phase", "")
	if who in farm._fish_bites or phase.trim_prefix("hot_") in ["cast", "strike"]:
		return false
	var foot := ClaimCase.foot_of(farm, who)
	return foot.distance_to(at) <= BASKET_M or (not Fishing.by_river(foot) and not Fishing.by_ford(foot))

static func valid(book: Variant, players: Array) -> bool:
	if not KnockStones.valid(book, players, COUNT) or book.is_typed():
		return false
	if book.is_empty():
		return true
	if book.done.is_typed():
		return false
	for slots: Array in book.done.values():
		if slots.is_typed():
			return false
	return true

static func pose_id(turn: Dictionary) -> String:
	return "%d:%d:%d:%d:%d:%d:%d" % [turn.slot, roundi(turn.at.x * 100), roundi(turn.at.y * 100),
		turn.ticket, turn.boat.x, turn.boat.y, turn.gusts]

static func valid_pose(id: String) -> bool:
	if id.length() > 64:
		return false
	var parts := id.split(":")
	if parts.size() != 7:
		return false
	for part: String in parts:
		if str(part.to_int()) != part:
			return false
	var slot := parts[0].to_int()
	var at := Vector2(parts[1].to_int(), parts[2].to_int()) / 100
	return slot >= 0 and slot < COUNT and at.distance_to(CENTERS[slot]) < 20 and parts[3].to_int() > 0 \
		and parts[4].to_int() in range(-100, 101) and parts[5].to_int() in range(1001) and parts[6].to_int() in range(13)

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	var p := id.split(":")
	var find := {"puff": p[0].to_int(), "at": Vector2(p[1].to_int(), p[2].to_int()) / 100,
		"ticket": p[3].to_int(), "x": p[4].to_int(), "y": p[5].to_int(), "gusts": p[6].to_int(), "wave": phase == "cheer"}
	KnockStones.queue_pose(walkers, who, phase, mode, find)

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._puff_turns:
		var turn: Dictionary = walkers.farm._puff_turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, "puff", pose_id(turn), "sail", turn.answer.mode, player)

static func fleet(slot: int) -> Dictionary:
	var boats := {}
	for who: String in CoopWalkers.gathering:
		var find: Dictionary = CoopWalkers.gathering[who].find
		if find.get("puff") == slot:
			boats[who] = find
	return boats

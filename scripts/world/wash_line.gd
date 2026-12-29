class_name WashLine
extends RefCounted

const COUNT := 3
const WAIT := 180
const LATER := "That load is gone."
const NAMES := ["Enormous sock", "Quilted vest", "Patched tea towel", "Very Important Pajamas"]
const Mode := MinigameSettings.Mode
# Each plaza belongs to just one slot. A building can move one line, never another.
const PLAZAS := [["station_square", "east_post"], ["works_yard", "market_square"], ["science_plaza"]]
static var _places: Dictionary[int, Array] = {}

static func _routes() -> Array[Array]:
	var lanes: Array[Array] = []
	for id: String in NpcRounds.ids():
		var points := NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i].zone == "farm" and points[i-1].zone == "farm":
				lanes.append([points[i].at, points[i-1].at, 3.0])
	var stops: Array[Vector3] = []
	for id: String in RoverAutopilot.stop_ids():
		stops.append(RoverAutopilot.stop_position(id))
	for x: float in [14.9, 16.0, 17.0, 19.0, 21.0]:
		for z: float in [-3.0, -2.0, -1.0]:
			stops.append(Vector3(x, 0.05, z))
	for start: Vector3 in stops:
		for goal: Vector3 in stops:
			var here := start
			for hop: int in 12:
				var next := RoverAutopilot.waypoint(here, goal)
				if here.is_equal_approx(next):
					break
				lanes.append([Vector2(here.x, here.z), Vector2(next.x, next.z), Terrain.ROVER_HALF_WIDTH_M + 1.2])
				here = next
	return lanes

# Only the little rings around the plazas, once. The rack fits across one cell's diagonal.
static func _rings() -> void:
	var lanes := _routes()
	var traffic := BigScatter.lane_cells(1.2)
	traffic.merge(BigScatter.branch_cells(1.2))
	traffic.merge(CoffeeTruck.lane_cells())
	var posts: Array[Vector2] = []
	for id: StringName in RoadLamps.lamp_ids():
		posts.append_array(DrawnPosts.lamps(id))
	for entry: Dictionary in ExitSignposts.signs():
		posts.append(DrawnPosts.exit_sign(entry))
	for row: Array in EggRuns.POINTS + MugTrays.POINTS:
		posts.append_array(row)
	for slot: int in COUNT:
		var ring: Array[Vector2] = []
		_places[slot] = ring
		for plaza: Dictionary in StationLayout.plazas():
			if plaza.id not in PLAZAS[slot]:
				continue
			var center := StationLayout.point(plaza.at)
			var avoid := posts + DrawnPosts.plaza_lamps(plaza)
			avoid.append(DrawnPosts.plaza_sign(plaza))
			var cell := Terrain.cell_at(center)
			for i: int in 225:
				var c := cell + Vector2i(i % 15 - 7, i / 15 - 7)
				var at := Vector2(c * 2) + Vector2.ONE
				var gap := center.distance_to(at) - StationLayout.plaza_radius(plaza)
				if gap < 1.3 or gap > 7 or c in traffic or BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + 1.2:
					continue
				if BiomeData.is_road_cell(c) or BiomeMarkers.is_blocked_cell(c) or Terrain.water_depth_m(at, true) > 0 or DrawnPaths.on_drawn_path(at, 1.2):
					continue
				if avoid.any(func(p: Vector2) -> bool: return at.distance_to(p) < 3):
					continue
				if not lanes.any(func(l: Array) -> bool: return at.distance_to(Geometry2D.get_closest_point_to_segment(at, l[0], l[1])) < l[2]):
					ring.append(at)

static func place(farm: Node, slot: int, day: int) -> Vector2:
	if _places.is_empty():
		_rings()
	var ring: Array = _places[slot]
	var world: int = farm.world_seed
	var start := ZoneDepth.draw(ZoneDepth.stream(world, "basket", slot, day), 0, ring.size())
	var sites := MugTrays._sites(world, day) + SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	var ground := FarmBorders.open_ground(world)
	for i: int in ring.size():
		var at: Vector2 = ring[(start + i) % ring.size()]
		var cell := Terrain.cell_at(at)
		if cell not in paths or cell in ground.dressing or not OldShapes.open(farm, at):
			continue
		if not ground.is_free(at, 1.2, {}) or sites.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4):
			continue
		if not SurfaceScatter.cell_props(world, floori(at.x / SurfaceScatter.CELL_M), floori(at.y / SurfaceScatter.CELL_M)).is_empty():
			continue
		var level := true
		for x: int in range(-1, 2):
			for z: int in range(-1, 2):
				if absf(Terrain.height(at + Vector2(x, z), farm.dug) - Terrain.height(at, farm.dug)) > 0.1:
					level = false
		if level:
			return at
	return Vector2.INF

static func deal(world: int, day: int, slot: int) -> Dictionary:
	var seed_value := ZoneDepth.stream(world, "wash", slot, day)
	var roll := ZoneDepth.draw(seed_value, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		roll -= int(Fishing.rarity_weight(tier))
		if roll < 0:
			rarity = tier
			break
	var items: Array[int] = []
	var first := ZoneDepth.draw(seed_value, 1, 4)
	for i: int in 6 + ZoneDepth.draw(seed_value, 2, 3):
		items.append((first + i) % 4)
	return {"seed": seed_value, "items": items, "rarity": rarity}

# A gust delays the crossing. The marker and the host use the same millisecond window.
static func swing(row: Dictionary, index: int, level: int, mode: int) -> Dictionary:
	var gust := index % 3 == 1
	var mid := 2950 + ZoneDepth.draw(row.seed, 3 + index, 551) + (750 if gust else 0)
	var speed := MinigameSettings.speed_factor(mode)
	var width := (510 + mini(level, 50) * 3) * MinigameSettings.sweet_factor(mode)
	return {"gust": gust, "mid": roundi(mid / speed), "width": roundi(width / speed)}

static func caught(beat: Dictionary, ms: int) -> bool:
	return absi(ms - beat.mid) <= beat.width

# The walking pose can arrive before the guest knows the day or even the seed.
static func pose_id(turn: Dictionary) -> String:
	var a: Dictionary = turn.answer
	return "%d:%d:%d:%d:%s:%d" % [turn.at.x, turn.at.y, a.pinned, int(a.reverse), a.hat, a.get("kind", 0)]

static func valid_pose(id: String, phase: String) -> bool:
	var parts := id.split(":")
	if parts.size() != 6 or parts[5] not in ["0", "1", "2", "3"] or phase not in ["", "peg", "cheer"] or parts[3] not in ["0", "1"]:
		return false
	for i: int in 2:
		var n := parts[i].to_int()
		if str(n) != parts[i] or absi(n) >= Terrain.HALF_M or n % 2 == 0:
			return false
	var target := parts[4].trim_prefix("player_")
	return parts[2] == str(clampi(parts[2].to_int(), 0, 8)) and (parts[4] == "" or
		(target.to_int() > 0 and parts[4] == "player_" + str(target.to_int())))

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	var parts := id.split(":")
	var find := {"at": Vector2(parts[0].to_int(), parts[1].to_int()), "wash": parts[2].to_int(),
		"reverse": parts[3] == "1", "hat": parts[4], "kind": parts[5].to_int()}
	KnockStones.queue_pose(walkers, who, phase, mode, find)

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._wash_turns:
		var turn: Dictionary = walkers.farm._wash_turns[who]
		if turn.answer.mode != Mode.OFF:
			walkers.session.tell_pick(who, "wash", pose_id(turn), "peg", turn.answer.mode, player)

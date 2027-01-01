class_name PollenPuffs
extends RefCounted

const FarmSpots := preload("res://scripts/world/farm_spots.gd")
const COUNT := 4
const GOAL := 5
const WAIT := 180
const OVER := "That breeze has passed."
const AWAY := "You walked away from the pot. Its puffs will still be here if you come back today."
const CART := "A cart is in the way."
const CART_GRACE_MS := 1000
const NEAREST_M := 2.5  # of a puff from its pot
const FARTHEST_M := [4.5, 5.25, 6.0]  # from the start, and from skill level 10 and 25
const APART_M := 2.5  # of a puff from the one before
const AREA_M := 9.0  # farther from the pot than this, the player has walked away
const TRIES := 30
const Mode := MinigameSettings.Mode
# Three corners of the crop plot and the vents by the dome. Each has its own
# quadrant, so losing a place to a new building cannot move another pot.
const CORNERS := [Vector2(-13, -13), Vector2(13, -13), Vector2(-13, 13), Vector2(25, 13)]
static var _key: Array = []
static var _places: Dictionary[int, Vector2] = {}
static var _home_key: Array = []
static var _homes: Dictionary[int, Vector2] = {}
static var _traffic: Dictionary[Vector2i, bool] = {}

static func deal(world: int, day: int, slot: int, level: int) -> Dictionary:
	var roll := ZoneDepth.stream(world, "pollen", slot, day)
	var face := ZoneDepth.draw(roll, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		face -= int(Fishing.rarity_weight(tier))
		if face < 0:
			rarity = tier
			break
	# The ground a pot needs to either side, whatever its puffs do.
	var span := Vector2.RIGHT.rotated(ZoneDepth.draw(roll, 1, 4) * PI / 2).round() * 2.0
	var row := {"span": span, "rarity": rarity, "gold": rarity in ["rare", "legendary"],
		"shower": ZoneDepth.draw(roll, 2, 8) == 0}
	return with_puffs(row, drift(world, day, slot, level, span, func(_p: Vector2) -> bool: return true))

# Where each puff drifts to, from the pot. Every one has its own way and distance, and none comes
# twice in a row to the same place. `open` says whether someone can walk straight there.
static func drift(world: int, day: int, slot: int, level: int, span: Vector2, open: Callable) -> Array[Vector2]:
	var roll := ZoneDepth.stream(world, "pollen_drift", slot, day)
	var far: float = FARTHEST_M[int(level >= 10) + int(level >= 25)]
	var puffs: Array[Vector2] = []
	for i: int in GOAL:
		# The pot's own ground is open to both sides if nothing else is.
		var found := span if i > 0 and span.distance_to(puffs[-1]) >= 2.0 else -span
		for n: int in TRIES:
			var draw := (i * TRIES + n) * 2
			var p := Vector2.RIGHT.rotated(ZoneDepth.draw(roll, draw, 360) * PI / 180) \
				* lerpf(NEAREST_M, far, ZoneDepth.draw(roll, draw + 1, 101) * 0.01)
			if (i == 0 or p.distance_to(puffs[-1]) >= APART_M) and open.call(p):
				found = p
				break
		puffs.append(found)
	return puffs

# The host looks at the ground once, when a turn starts. What changes nearby later moves no puff.
static func drift_here(farm: Node, at: Vector2, day: int, slot: int, level: int, span: Vector2) -> Array[Vector2]:
	if _traffic.is_empty():
		_lanes()
	var paths := SurveyNails.paths(farm)
	return drift(farm.world_seed, day, slot, level, span, func(p: Vector2) -> bool:
		if Terrain.cell_at(at + p) in _traffic or not clear_of_cart_at(farm, at + p):
			return false
		var steps := ceili(p.length() / 0.5)
		for i: int in steps + 1:
			var spot := at + p * i / steps
			if Terrain.cell_at(spot) not in paths or not OldShapes.open(farm, spot) or Terrain.water_depth_m(spot, true) > 0 \
					or FarmBoulders.clear_of_rocks(spot, farm.world_seed) != spot:
				return false
		return true)

static func with_puffs(row: Dictionary, puffs: Array) -> Dictionary:
	row.puffs = puffs
	return row

# The host's answer holds plain numbers only, so each puff goes as its two measures.
static func told(row: Dictionary) -> Array:
	var out := []
	for p: Vector2 in row.puffs:
		out.append_array([p.x, p.y])
	return out

# The puffs in an answer, or nothing if they make no sense.
static func heard(words: Variant) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if words is Array and words.size() == GOAL * 2 and words.all(func(n: Variant) -> bool: return n is float and absf(n) < AREA_M):
		for i: int in GOAL:
			out.append(Vector2(words[i * 2], words[i * 2 + 1]))
	return out

# Even steps walk out to a puff. Odd steps bring the loaded paddle back to the pot.
static func goal(row: Dictionary, step: int) -> Vector2:
	return Vector2.ZERO if step % 2 else row.puffs[step / 2]

static func delay(row: Dictionary, step: int, mode: int) -> float:
	if mode == Mode.OFF:
		return 0.0
	if step % 2:
		return 1.65 if row.gold else 1.05
	return 3.0 / MinigameSettings.speed_factor(mode)

static func aligned(row: Dictionary, step: int, mode: int, offset: Vector2, yaw: float) -> bool:
	var reach := minf(0.94, 0.76 * MinigameSettings.sweet_factor(mode))
	if offset.distance_to(goal(row, step)) > reach:
		return false
	var facing := Vector2(-sin(yaw), -cos(yaw))
	return step % 2 == 1 or facing.dot(row.puffs[step / 2].normalized()) >= (0.65 if mode == Mode.SHARP else 0.4)

# Cell centers only. Keep out of every automatic trip, including departures
# from the different parking positions in the bay.
static func _lanes() -> void:
	for box: Vector4 in BiomeData.SCENE_SPOTS:
		SurfaceScatter._mark_box(_traffic, Vector2(box.x, box.y), Vector2(box.z, box.w) + Vector2.ONE)
	for post: Dictionary in ExitSignposts.signs():
		SurfaceScatter._mark_circle(_traffic, post.at, 2.5)
	SurfaceScatter._mark_biomes(_traffic)
	for id: String in NpcRounds.ids():
		var points := NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i].zone == "farm" and points[i - 1].zone == "farm":
				SurfaceScatter._mark_lane(_traffic, points[i].at, points[i - 1].at, 3.0)
	var stops: Array[Vector3] = []
	for id: String in RoverAutopilot.stop_ids():
		stops.append(RoverAutopilot.stop_position(id))
	for x: float in [14.9, 16.0, 17.0, 19.0, 21.0]:
		for z: float in [-3.0, -2.0, -1.0]:
			stops.append(Vector3(x, 0.05, z))
	for start: Vector3 in stops:
		for end: Vector3 in stops:
			var here := start
			for hop: int in 12:
				var next := RoverAutopilot.waypoint(here, end)
				SurfaceScatter._mark_lane(_traffic, GolfCart.flat(here), GolfCart.flat(next), Terrain.ROVER_HALF_WIDTH_M + 1.0)
				if next.is_equal_approx(here):
					break
				here = next

static func _open(farm: Node, at: Vector2, paths: Dictionary, ground: FarmBorders.Taken, sites: Array[Vector2]) -> bool:
	var cell := Terrain.cell_at(at)
	return cell in paths and cell not in _traffic and cell not in ground.dressing and not GolfCart.SITE.has_point(cell) \
		and maxf(absf(at.x), absf(at.y)) > 9 and FarmBoulders.clear_of_rocks(at, farm.world_seed) == at \
		and OldShapes.open(farm, at) and not BiomeData.on_road(at) and Terrain.water_depth_m(at, true) == 0 \
		and ground.is_free(at, 0.96, {}) and not DrawnPaths.on_drawn_path(at, 0.95) \
		and not sites.any(func(p: Vector2) -> bool: return p.distance_squared_to(at) < 9.0)

static func site(farm: Node, slot: int, day: int) -> Vector2:
	return KeptSpots.today(farm, "pollen_puffs", slot, day, _pick)

static func _pick(farm: Node, slot: int, day: int) -> Vector2:
	var key: Array = [farm.world_seed, day, farm.structures, farm.stone_pieces, farm.dug, farm.plantings.keys(), farm.well_state]
	if key != _key:
		_key = key.duplicate(true)
		_places.clear()
	if slot not in _places:
		var found := _search(farm, slot, day)
		# The shared games ask where the puffs sit on a bare farm, which replaces the cache.
		if key != _key:
			_key = key.duplicate(true)
			_places.clear()
		_places[slot] = found
	return _places[slot]

# Where a puff sits on a bare farm. The shared games already keep off this one.
static func _home(world: int, day: int, slot: int) -> Vector2:
	if _home_key != [world, day]:
		_home_key = [world, day]
		_homes.clear()
	if slot not in _homes:
		var bare: Node = GameState.get_script().new()
		bare.world_seed = world
		_homes[slot] = _search(bare, slot, day, false)
		bare.free()
	return _homes[slot]

# Every spot, spares included, that was dealt around the bare puffs.
static func _shared(world: int, day: int) -> Array[Vector2]:
	var out := FarmSpots.before(&"tortoise", world, day)
	out.append_array(TortoiseSpots.spots(world, day))
	return out

static func place(farm: Node, slot: int, day: int) -> Vector2:
	var at := site(farm, slot, day)
	if at.is_finite() and not farm.carts.is_empty() and not clear_of_carts(farm, at, deal(farm.world_seed, day, slot, 1)):
		return Vector2.INF
	return at

# Keep the ground search cached. A cart can cross either leg between two steps.
static func clear_of_carts(farm: Node, at: Vector2, row: Dictionary) -> bool:
	return _carts_clear(farm, at, row.span.abs() + Vector2.ONE * Walker.RADIUS_M)

# A puff can lie outside the pot's own ground.
static func clear_of_cart_at(farm: Node, point: Vector2) -> bool:
	return _carts_clear(farm, point, Vector2.ONE * Walker.RADIUS_M)

static func _carts_clear(farm: Node, at: Vector2, half: Vector2) -> bool:
	for cart: Transform3D in farm._cart_places():
		if GolfCart.depth(at, Vector2.RIGHT, half, GolfCart.flat(cart.origin), GolfCart.flat(cart.basis.x), GolfCart.flat(GolfCart.SIZE) * 0.5) > 0:
			return false
	return true

static func cart_timed_out(farm: Node, turn: Dictionary) -> bool:
	if clear_of_carts(farm, turn.at, turn.row) and clear_of_cart_at(farm, turn.at + goal(turn.row, turn.answer.step)):
		turn.erase("cart_since")
		return false
	var now := Time.get_ticks_msec()
	return now - int(turn.get_or_add("cart_since", now)) >= CART_GRACE_MS

static func _search(farm: Node, slot: int, day: int, moving := true) -> Vector2:
	if _traffic.is_empty():
		_lanes()
	var sites: Array[Vector2] = MugTrays._sites(farm.world_seed, day).duplicate()
	sites.append_array(SurveyNails.spots(farm, day))
	sites.append_array(LinsDisplay.spots(farm.world_seed, day))
	for group: Array in MugTrays.POINTS + EggRuns.POINTS:
		for point: Vector2 in group:
			sites.append(point)
	sites.append_array([SurveyNails.POST, SurveyNails.BOARD, LandMeasure.AIRLOCK, Vector2(21.2, 1.6), Vector2(-37, 18.6)])
	var paths := SurveyNails.paths(farm)
	var ground := FarmBorders.open_ground(farm.world_seed)
	var span: Vector2 = deal(farm.world_seed, day, slot, 1).span
	var home := _home(farm.world_seed, day, slot) if moving else Vector2.INF
	var shared: Array[Vector2] = []
	var corner: Vector2 = CORNERS[slot]
	# Check the two ends as well as the pot, even before the breeze can turn.
	for ring: int in 24:
		for x: int in range(-ring, ring + 1):
			for z: int in range(-ring, ring + 1):
				if maxi(absi(x), absi(z)) != ring:
					continue
				var at := corner + Vector2(x, z) * 2
				if (at * corner.sign()).x < 5 or (at * corner.sign()).y < 5:
					continue
				if _open(farm, at, paths, ground, sites) and _open(farm, at + span, paths, ground, sites) \
						and _open(farm, at - span, paths, ground, sites):
					if moving and at != home:
						if shared.is_empty():
							shared = _shared(farm.world_seed, day)
						if FarmSpots.near(shared, at, FarmSpots.APART_M):
							continue
					return at
	return Vector2.INF

# A pose needs no farm data. The last digit describes the load and the shower.
static func pose_id(turn: Dictionary) -> String:
	return KnockStones.pose_id(turn.at, int(turn.row.gold) + 2 * int(turn.row.shower))

static func valid_pose(id: String) -> bool:
	var code := id.to_int()
	return id == str(code) and code >= 0 and code < Forage.WIDTH * Forage.WIDTH * 10 and code % 10 <= 3

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	var code := id.to_int()
	if phase == "cheer" and code % 10 >= 2:
		walkers.pollen_shower = Time.get_ticks_msec()
	KnockStones.queue_pose(walkers, who, phase, mode, {"at": Forage._candidate(code / 10, 0, false), "pollen": code % 2 == 1})

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._pollen_turns:
		var turn: Dictionary = walkers.farm._pollen_turns[who]
		if turn.answer.mode != Mode.OFF:
			var phase := "carry" if turn.answer.step % 2 else "paddle"
			walkers.session.tell_pick(who, "pollen", pose_id(turn), phase, turn.answer.mode, player)

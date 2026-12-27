extends RefCounted
## Frost Flats dressing layout, clearance, scene ownership and terrain response.

## A road must show against the Frost ground by at least this, after the shader.
const MIN_ROAD_CONTRAST: float = 0.08
const SHADER_BASE := TerrainGround.GROUND_BASE

var _nodes: Array[Node] = []


func _cleanup() -> void:
	for node: Node in _nodes:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()
	_nodes.clear()


func _dressed() -> FrostDressing:
	var dressing := FrostDressing.new()
	var none: Dictionary[Vector2i, int] = {}
	dressing.build(none)
	_nodes.append(dressing)
	return dressing


func _nine_around(at: Vector2) -> Dictionary[Vector2i, int]:
	var centre: Vector2i = Terrain.cell_at(at)
	var dug: Dictionary[Vector2i, int] = {}
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			dug[centre + Vector2i(x, z)] = 1
	return dug


func test_every_listed_rock_passes_and_lies_in_the_flats() -> String:
	if FrostDressing.spots().size() != FrostDressing.ROCKS.size():
		var refused: Array[Vector4] = []
		for rock: Vector4 in FrostDressing.ROCKS:
			if not FrostDressing.clear(rock):
				refused.append(rock)
		return "%d of %d rocks passed the rules; refused: %s" % [FrostDressing.spots().size(), FrostDressing.ROCKS.size(), refused]
	for rock: Vector4 in FrostDressing.ROCKS:
		if not FrostDressing.clear(rock, 0):
			return "The authored rock %s does not pass clear()" % rock
	if FrostDressing.ROCKS.size() > 16 or FrostDressing.FEATURE_COUNT > 16:
		return "A kind holds more than the 16 layout slots"
	for rock: Vector4 in FrostDressing.spots():
		var at := Vector2(rock.x, rock.y)
		if BiomeData.biome_at(at) != &"frost_flats" or at.distance_to(BiomeData.centre(&"frost_flats")) > BiomeData.reach(&"frost_flats"):
			return "The rock at %s is not inside the Frost Flats" % at
	return ""


func test_no_rock_stands_where_it_must_not() -> String:
	var rocks: Array[Vector4] = FrostDressing.spots()
	var pad: Vector2 = BiomeData.marker(&"frost_flats")
	for i: int in rocks.size():
		var rock: Vector4 = rocks[i]
		var at := Vector2(rock.x, rock.y)
		var half: float = rock.z
		var first: Vector2i = Terrain.cell_at(at - Vector2.ONE * half)
		var last: Vector2i = Terrain.cell_at(at + Vector2.ONE * half)
		for x: int in range(first.x, last.x + 1):
			for z: int in range(first.y, last.y + 1):
				if BiomeData.is_road_cell(Vector2i(x, z)):
					return "The rock at %s is on a road cell" % at
				if BiomeMarkers.is_blocked_cell(Vector2i(x, z)):
					return "The rock at %s is on the pad or sign" % at
		if BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + half:
			return "The rock at %s is on the road" % at
		if absf(at.x) < BiomeData.PLOT_HALF_M and absf(at.y) < BiomeData.PLOT_HALF_M:
			return "The rock at %s is on the plot" % at
		if absf(at.x - pad.x) < BiomeData.PAD_HALF_M + half and absf(at.y - pad.y) < BiomeData.PAD_HALF_M + half:
			return "The rock at %s is on the pad" % at
		for box: Vector4 in BiomeData.spots():
			if absf(at.x - box.x) < box.z + half and absf(at.y - box.y) < box.w + half:
				return "The rock at %s is on the thing at %s" % [at, box]
		for lamp: Vector2 in RoadLamps.spots(&"frost_flats"):
			if at.distance_to(lamp) < half:
				return "The rock at %s is on a lamp" % at
		for plant: HillDressing.Placed in HillDressing.plants():
			if absf(at.x - plant.at.x) < plant.half_m() + half and absf(at.y - plant.at.z) < plant.half_m() + half:
				return "The rock at %s is on a plant" % at
		for j: int in range(i + 1, rocks.size()):
			if at.distance_to(Vector2(rocks[j].x, rocks[j].y)) < half + rocks[j].z:
				return "Rocks %d and %d overlap" % [i, j]
	return ""


func test_the_pads_approach_is_open() -> String:
	var pad: Vector2 = BiomeData.marker(&"frost_flats")
	for rock: Vector4 in FrostDressing.spots():
		if absf(rock.x - pad.x) < FrostDressing.APPROACH_HALF_M + rock.z and rock.y + rock.z > pad.y - BiomeData.PAD_HALF_M and rock.y - rock.z < pad.y + FrostDressing.APPROACH_LENGTH_M:
			return "The rock at (%s, %s) is in front of the pad" % [rock.x, rock.y]
	return ""


func test_the_rules_refuse_a_bad_rock() -> String:
	var pad: Vector2 = BiomeData.marker(&"frost_flats")
	# Each case clears every rule before the one it tests (the list is in clear()).
	var bad: Dictionary[Vector4, String] = {
		Vector4(0.0, -65.0, 0.8, 0.5): "the road, inside the flats",
		Vector4(1.8, -62.0, 0.8, 0.5): "beside the road",
		Vector4(pad.x, pad.y - 1.0, 0.6, 0.4): "the pad",
		Vector4(pad.x + 2.7, pad.y - 1.0, 0.6, 0.4): "the pad's sign",
		Vector4(5.95, pad.y, 2.05, 0.5): "the sign's cells under a wide rock's edge (its corners miss them)",
		Vector4(-3.0, -72.0, 0.6, 0.4): "the approach, off the road",
		Vector4(-3.0, pad.y - BiomeData.PAD_HALF_M - 0.5, 0.9, 0.5): "the approach, grazing the pad's far edge by its radius",
		Vector4(0.0, 0.0, 0.8, 0.5): "the plot",
		Vector4(60.0, 0.0, 0.8, 0.5): "not in the flats",
		Vector4(0.0, -300.0, 0.8, 0.5): "off the land",
	}
	for rock: Vector4 in bad:
		if FrostDressing.clear(rock):
			return "A rock was allowed on %s, at %s" % [bad[rock], rock]
	return ""


func test_a_rock_is_refused_on_a_lamp() -> String:
	var tried: int = 0
	for lamp: Vector2 in RoadLamps.spots(&"frost_flats"):
		# Only the lamps that every earlier rule lets through reach the lamp rule:
		# put the rock a little off the lamp and then on it, and the lamp decides.
		# (Slice 335: a lamp may have the road on one side, so each side is tried.)
		var gap: float = FrostDressing.LAMP_CLEAR_M + 0.6 + 0.01
		var off := Vector4(lamp.x, lamp.y, 0.6, 0.4)
		var found: bool = false
		for step: Vector2 in [Vector2(gap, 0.0), Vector2(-gap, 0.0), Vector2(0.0, gap), Vector2(0.0, -gap)]:
			off = Vector4(lamp.x + step.x, lamp.y + step.y, 0.6, 0.4)
			if FrostDressing.clear(off):
				found = true
				break
		var on := Vector4(lamp.x, lamp.y, 0.6, 0.4)
		if not found:
			continue
		tried += 1
		if FrostDressing.clear(on):
			return "A rock was allowed on the lamp at %s" % lamp
	if tried == 0:
		return "No Frost lamp could be tried"
	return ""


func test_a_rock_is_refused_on_a_hill_plant() -> String:
	var tried: int = 0
	for plant: HillDressing.Placed in HillDressing.plants():
		var at := Vector2(plant.at.x, plant.at.z)
		if BiomeData.biome_at(at) != &"frost_flats":
			continue
		tried += 1
		if FrostDressing.clear(Vector4(at.x, at.y, 0.3, 0.2)):
			return "A rock was allowed on the plant at %s" % at
	if tried == 0:
		return "No hill plant stands in the Frost Flats to try"
	return ""


func test_rocks_sit_on_the_ground_and_stand_the_set_height() -> String:
	var dressing: FrostDressing = _dressed()
	var none: Dictionary[Vector2i, int] = {}
	if dressing.rock_count() != FrostDressing.spots().size():
		_cleanup()
		return "The scene has %d rocks, not %d" % [dressing.rock_count(), FrostDressing.spots().size()]
	var problem: String = ""
	for i: int in dressing.rock_count():
		var rock: Vector4 = FrostDressing.spots()[i]
		var node := dressing.get_child(i) as MeshInstance3D
		var top: float = node.position.y + node.scale.y
		var low: float = FrostDressing.ground_y(rock, none)
		if absf(top - FrostDressing.top_y(rock, none)) > 0.001 or top < _highest(rock, none) + rock.w - 0.001:
			problem = "The rock at (%s, %s) tops out at %s, under the highest ground plus its height" % [rock.x, rock.y, top]
		if node.position.y - node.scale.y > low:
			problem = "The rock at (%s, %s) hangs in the air" % [rock.x, rock.y]
	_cleanup()
	return problem


func _highest(rock: Vector4, dug: Dictionary[Vector2i, int]) -> float:
	var high: float = -INF
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			high = maxf(high, Terrain.height(Vector2(rock.x, rock.y) + Vector2(x, z) * rock.z, dug))
	return high


func test_a_dug_neighbour_does_not_bury_a_rock() -> String:
	var dressing: FrostDressing = _dressed()
	var problem: String = ""
	for i: int in dressing.rock_count():
		var rock: Vector4 = FrostDressing.spots()[i]
		var centre: Vector2i = Terrain.cell_at(Vector2(rock.x, rock.y))
		for step: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var dug: Dictionary[Vector2i, int] = {centre + step: 1}
			dressing.settle(dug)
			var node := dressing.get_child(i) as Node3D
			if node.position.y + node.scale.y < _highest(rock, dug) + rock.w - 0.001:
				problem = "The rock %d is buried by a dug neighbour at %s" % [i, step]
			if node.position.y - node.scale.y > FrostDressing.ground_y(rock, dug):
				problem = "The rock %d hangs over a dug neighbour at %s" % [i, step]
	_cleanup()
	return problem


func test_a_live_rock_follows_the_digging_and_comes_back() -> String:
	var dressing := FrostDressing.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(dressing)
	var first: Vector4 = FrostDressing.spots()[0]
	var node := dressing.get_child(0) as Node3D
	var saved: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var before: float = node.position.y
	GameState.dug = _nine_around(Vector2(first.x, first.y))
	GameState.terrain_changed.emit()
	var dropped: float = node.position.y
	GameState.dug = saved
	GameState.terrain_changed.emit()
	var back: float = node.position.y
	dressing.get_parent().remove_child(dressing)
	dressing.free()
	if not dropped < before:
		return "The rock did not drop after the cells under it were dug (%s, %s)" % [before, dropped]
	if not is_equal_approx(back, before):
		return "The rock did not come back after the digging was undone (%s, %s)" % [before, back]
	return ""


func test_a_rock_hides_under_stone_and_shows_again() -> String:
	var dressing := FrostDressing.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(dressing)
	var first: Vector4 = FrostDressing.spots()[0]
	var saved: Dictionary[Vector2i, int] = GameState.stone_pieces.duplicate()
	var node := dressing.get_child(0) as Node3D
	var shown_at_first: bool = node.visible
	var piece: Dictionary[Vector2i, int] = {Terrain.cell_at(Vector2(first.x, first.y)): 0}
	GameState.stone_pieces = piece
	GameState.stone_changed.emit()
	var hidden: bool = not node.visible
	var others_shown: bool = dressing.is_shown(dressing.rock_count() - 1)
	GameState.stone_pieces = saved
	GameState.stone_changed.emit()
	var back: bool = node.visible
	dressing.get_parent().remove_child(dressing)
	dressing.free()
	if not shown_at_first:
		return "The rock was not showing to begin with"
	if not hidden:
		return "The rock still shows over a stone piece"
	if not others_shown:
		return "A rock far from the stone was hidden"
	if not back:
		return "The rock did not come back when the stone was taken up"
	return ""


func test_a_rock_is_dressing_only() -> String:
	var dressing: FrostDressing = _dressed()
	var problem: String = ""
	var landmarks: Node = dressing.get_node("Landmarks")
	var rocks: int = dressing.find_children("Rock_*", "MeshInstance3D", false, false).size()
	if rocks == 0:
		problem = "No rocks were seen"
	for node: Node in dressing.find_children("*", "", true, false):
		if landmarks == node or landmarks.is_ancestor_of(node):
			continue
		if node is CollisionObject3D:
			problem = "%s has collision" % node.name
		elif node is Light3D:
			problem = "%s has a light" % node.name
		elif node is Clickable:
			problem = "%s is clickable" % node.name
	_cleanup()
	return problem


## The road's sand and its rim (sRGB, written down) against pure Frost ground, level and on a hill.
func test_the_road_still_shows_against_the_frost_ground() -> String:
	var ground := TerrainGround.new()
	var tint: Color = TerrainGround.ground_colour(&"frost_flats")
	var worst: float = INF
	for height: float in [0.0, 1.0, 2.0, 3.0]:
		var plain: Color = ground._tint(height) * tint
		for swatch: Color in [Color("#F0CD8C"), Color("#C58F55")]:
			var road: Color = swatch.srgb_to_linear()
			var seen: float = absf((plain.r - road.r) * SHADER_BASE.r) + absf((plain.g - road.g) * SHADER_BASE.g) + absf((plain.b - road.b) * SHADER_BASE.b)
			worst = minf(worst, seen)
	ground.free()
	if worst < MIN_ROAD_CONTRAST:
		return "The Frost road differs from its ground by only %.3f after the shader" % worst
	return ""


func test_seeded_layout_is_repeatable_and_preserves_the_base_rocks() -> String:
	if FrostDressing.spots(0) != FrostDressing.ROCKS:
		return "Seed zero changed the authored rocks"
	var seen: Array[Dictionary] = []
	var rocks: Array[Array] = []
	for world_seed: int in [11, 222, 3333, 4444]:
		var feet: Dictionary[String, Rect2] = FrostDressing.feature_footprints(world_seed)
		var spots: Array[Vector4] = FrostDressing.spots(world_seed)
		if feet in seen or spots in rocks:
			return "Seed %d repeated another layout" % world_seed
		seen.append(feet)
		rocks.append(spots)
		FrostDressing.reset()
		if feet != FrostDressing.feature_footprints(world_seed) or spots != FrostDressing.spots(world_seed):
			return "Seed %d changed after clearing the cache" % world_seed
	return ""


func test_seed_sweep_keeps_all_kinds_clear() -> String:
	var appearances: Dictionary[String, int] = {}
	var pad: Vector2 = BiomeData.marker(&"frost_flats")
	var approach := Rect2(Vector2(pad.x - FrostDressing.APPROACH_HALF_M, pad.y - BiomeData.PAD_HALF_M),
		Vector2(FrostDressing.APPROACH_HALF_M * 2.0, FrostDressing.APPROACH_LENGTH_M + BiomeData.PAD_HALF_M))
	var entrances: Array[Vector2] = []
	for id: StringName in BiomeData.ids():
		for zone: StringName in BiomeData.zones(id):
			var at: Variant = BiomeData.entrance_at(id, zone)
			if at is Vector2:
				entrances.append(at)
	for way: Vector3 in BigScatter.surface_ways_in():
		entrances.append(Vector2(way.x, way.z))
	var fixed_feet: Array[Rect2] = []
	fixed_feet.append_array(FrostDressing.landmark_footprints().values())
	for box: Vector4 in BiomeData.SCENE_SPOTS:
		fixed_feet.append(LandmarkDressing.footprint(Vector2(box.x, box.y), Vector2(box.z, box.w)))
	for signpost: Dictionary in ExitSignposts.signs():
		fixed_feet.append(LandmarkDressing.footprint(signpost["at"], Vector2.ONE * ExitSignposts.BOARD_SIZE.x * 0.5))
	for world_seed: int in 60:
		var feet: Dictionary[String, Rect2] = FrostDressing.feature_footprints(world_seed)
		if feet.size() < 25 or feet.size() > 40:
			return "Seed %d placed %d features, expected 25–40" % [world_seed, feet.size()]
		var placed: Array[Rect2] = fixed_feet.duplicate()
		var kinds: Dictionary[String, bool] = {}
		var blockers: Dictionary = FrostDressing._blockers(world_seed)
		for label: String in feet:
			var foot: Rect2 = feet[label]
			var at: Vector2 = foot.get_center()
			var radius: float = foot.size.x * 0.5
			kinds[label.get_slice("_", 0)] = true
			if not FrostDressing._clear(Vector4(at.x, at.y, radius, 0.0), blockers, {}):
				return "Seed %d did not clear %s" % [world_seed, label]
			if approach.intersects(foot) or BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + radius:
				return "Seed %d placed %s on a road or approach" % [world_seed, label]
			var first: Vector2i = Terrain.cell_at(foot.position)
			var last: Vector2i = Terrain.cell_at(foot.end)
			for x: int in range(first.x, last.x + 1):
				for z: int in range(first.y, last.y + 1):
					var cell := Vector2i(x, z)
					if BiomeData.is_road_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
						return "Seed %d placed %s on a road, pad or sign cell" % [world_seed, label]
			for way: Vector2 in entrances:
				if way.distance_to(way.clamp(foot.position, foot.end)) < SurfaceScatter.ENTRANCE_CLEAR_M:
					return "Seed %d placed %s at a hatch or entrance" % [world_seed, label]
			for other: Rect2 in placed:
				if foot.intersects(other):
					return "Seed %d overlapped %s with another feature, sign or built spot" % [world_seed, label]
			placed.append(foot)
		for kind: String in kinds:
			appearances[kind] = appearances.get(kind, 0) + 1
	for kind: String in FrostDressing.KIND_NAMES:
		if appearances.get(kind, 0) < 54:
			return "%s appeared on fewer than 54 of 60 seeds" % kind
	return ""


## Slice 422's house: a ridge or a pool lay on its ground on 53 of these farms, some at the door.
## Only what lay there has moved, and every farm still has each pool to fish in.
func test_nothing_frozen_lies_on_the_quiet_houses_ground_and_the_rest_stays() -> String:
	var bank: Rect2 = SnowBank.footprint()
	var patch := SnowPlay.PATCH.grow(2)
	SnowBank._foot = Rect2(Vector2.ONE * 1000, Vector2.ONE)
	SnowBank._cells.clear()
	var why: String = _quiet_pass()
	var before: Dictionary[int, Dictionary] = {}
	for world: int in range(60) + [2043]:
		before[world] = FrostDressing.rolled_footprints(world)
	SnowBank._foot = bank
	SnowBank._cells.clear()
	FrostDressing.reset()
	SurfaceScatter.reset()
	for world: int in before:
		var layout: FrostDressing.Layout = FrostDressing._layout(world)
		if layout.feet.keys() != before[world].keys():
			return "Frost count changed on seed %d" % world
		for label: String in layout.feet:
			var was: Rect2 = before[world][label]
			var now: Rect2 = layout.feet[label]
			if now.intersects(bank) or now.intersects(patch) or FrostDressing.on_quiet_ground(now) \
					or (was != now and not was.intersects(bank) and not was.intersects(patch)):
				return "Unexpected change to %s on seed %d" % [label, world]
		for feature: Dictionary in layout.features:
			var at: Vector2 = layout.feet[feature.label].get_center()
			if feature.kind == FrostDressing.Kind.POOL and FrostDressing.pool_near(at, 0, world) != feature:
				return "Lost pool on seed %d" % world
	return why


func _quiet_pass() -> String:
	var moved: int = 0
	var patch := SnowPlay.PATCH.grow(2)
	var door := LandmarkDressing.footprint(QuietCase.DOOR_AT, Vector2.ONE * FrostDressing.DOOR_CLEAR_M)
	for world_seed: int in range(60) + [2043]:
		FrostDressing.reset()
		var feet: Dictionary[String, Rect2] = FrostDressing.feature_footprints(world_seed)
		for label: String in feet:
			if feet[label].intersects(patch) or feet[label].intersects(QuietHouseDoor.footprint()) or feet[label].intersects(door):
				return "Seed %d: %s lies at the Quiet House." % [world_seed, label]
		# As it was before the house's ground was kept clear.
		var before: Dictionary[String, Rect2] = {}
		if world_seed == 0:
			for i: int in FrostDressing.ROCKS.size():
				before["Rock_%d" % i] = FrostDressing._footprint(FrostDressing.ROCKS[i])
		var blockers: Dictionary = FrostDressing._blockers(world_seed)
		for kind: int in [FrostDressing.Kind.RIDGE, FrostDressing.Kind.HEAVE, FrostDressing.Kind.POOL, FrostDressing.Kind.BOULDERS, FrostDressing.Kind.VENT, FrostDressing.Kind.ROCK]:
			for i: int in FrostDressing.ROCKS.size() if kind == FrostDressing.Kind.ROCK else FrostDressing.FEATURE_COUNT:
				var label: String = "%s_%d" % [FrostDressing.KIND_NAMES[kind], i]
				var found: Dictionary = {} if before.has(label) else FrostDressing._first_clear(world_seed, kind * 16 + i, 0, blockers, before)
				if not found.is_empty():
					before[label] = FrostDressing._footprint(found["shape"])
		if before.keys() != feet.keys():
			return "Seed %d: something came or went." % world_seed
		for label: String in feet:
			if before[label].intersects(QuietHouseDoor.footprint()) or before[label].intersects(door):
				moved += 1
			elif before[label] != feet[label] and not patch.intersects(before[label]):
				return "Seed %d: %s moved, and it was in nobody's way." % [world_seed, label]
		var pools: int = 0
		for feature: Dictionary in FrostDressing._layout(world_seed).features:
			var shape: Vector4 = feature["shape"]
			if feet[feature["label"]] != FrostDressing._footprint(shape):
				return "Seed %d: %s is drawn off its footprint." % [world_seed, feature["label"]]
			if feature["kind"] == FrostDressing.Kind.POOL:
				pools += 1
				if FrostDressing.pool_near(Vector2(shape.x, shape.y), 0.0, world_seed) != feature:
					return "Seed %d: %s can't be fished in." % [world_seed, feature["label"]]
		if pools != FrostDressing.FEATURE_COUNT:
			return "Seed %d has %d pools." % [world_seed, pools]
	return "" if moved > 60 else "Only %d things ever lay there, so this test shows little." % moved


func test_scatter_reserves_the_requested_seeds_footprints() -> String:
	for world_seed: int in [0, 11, 222, 0, 11]:
		if world_seed == 0:
			FrostDressing.reset()
		var small: Dictionary[Vector2i, bool] = SurfaceScatter.keep_clear(world_seed)
		var big: Dictionary[Vector2i, bool] = BigScatter.keep_clear(world_seed, true)
		for foot: Rect2 in FrostDressing.rolled_footprints(world_seed).values():
			var first: Vector2i = Terrain.cell_at(foot.position)
			var last: Vector2i = Terrain.cell_at(foot.end)
			for x: int in range(first.x, last.x + 1):
				for z: int in range(first.y, last.y + 1):
					var cell := Vector2i(x, z)
					if not small.has(cell) or not big.has(cell) or not SurfaceScatter._is_blocked(world_seed, cell):
						return "Seed %d omitted frost cell %s from scatter clearance" % [world_seed, cell]
	return ""


func test_live_seed_change_preserves_other_children_and_covers_new_features() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var dressing := FrostDressing.new()
	tree.root.add_child(dressing)
	var wind: Node = dressing.get_node_or_null("Wind")
	var landmarks: Node = dressing.get_node_or_null("Landmarks")
	var extra := Node3D.new()
	dressing.add_child(extra)
	var old_nodes: Array[Node] = []
	old_nodes.append_array(dressing._rocks)
	old_nodes.append_array(dressing._feature_nodes)
	var saved_seed: int = GameState.world_seed
	var saved_rng: int = GameState.rng.state
	var saved_sensors: Dictionary = GameState.sensors_to_dict()
	var saved_pieces: Dictionary[Vector2i, int] = GameState.stone_pieces
	var new_rock: Vector4 = FrostDressing.spots(222)[0]
	var ridge: Rect2 = FrostDressing.feature_footprints(222)["IceRidge_0"]
	GameState.set_world_seed(222)
	GameState.stone_pieces = {
		Terrain.cell_at(Vector2(new_rock.x, new_rock.y)): 0,
		Terrain.cell_at(ridge.get_center()): 0,
	}
	GameState.stone_changed.emit()
	await tree.process_frame
	await tree.process_frame
	var first := dressing.get_node_or_null("Rock_0") as MeshInstance3D
	var new_ridge := dressing.get_node_or_null("IceRidge_0") as Node3D
	var matches: bool = first != null and new_ridge != null and first.position.x == new_rock.x \
		and first.position.z == new_rock.y and not first.visible and not new_ridge.visible
	var preserved: bool = wind != null and landmarks != null and dressing.get_node_or_null("Wind") == wind \
		and dressing.get_node_or_null("Landmarks") == landmarks and extra.get_parent() == dressing
	var old_gone: bool = true
	for node: Node in old_nodes:
		if is_instance_valid(node) and node.get_parent() == dressing:
			old_gone = false
	var layout: FrostDressing.Layout = FrostDressing._layout(222)
	var expected_children: int = layout.rocks.size() + layout.features.size() + 3
	var children: int = dressing.get_child_count()
	dressing.free()
	GameState.stone_pieces = saved_pieces
	GameState.set_world_seed(saved_seed)
	GameState.rng.state = saved_rng
	GameState.sensors_from_dict(saved_sensors)
	if not matches or not preserved:
		return "The seed rebuild lost children or missed the new rock or its stone cover"
	if not old_gone or children != expected_children:
		return "The seed rebuild left old nodes (children %d, expected %d)" % [children, expected_children]
	return ""


func test_host_and_guest_compute_the_same_footprints() -> String:
	var saved_seed: int = GameState.world_seed
	var saved_rng: int = GameState.rng.state
	var saved_sensors: Dictionary = GameState.sensors_to_dict()
	var problem: String = ""
	for world_seed: int in [5, 222]:
		_drop_input_caches()
		GameState.set_world_seed(0)
		var from_zero: Dictionary[String, Rect2] = FrostDressing.feature_footprints(world_seed).duplicate()
		_drop_input_caches()
		GameState.set_world_seed(world_seed)
		var from_own: Dictionary[String, Rect2] = FrostDressing.feature_footprints(world_seed).duplicate()
		if from_zero != from_own:
			problem = "Seed %d footprints depend on the global seed at first call" % world_seed
			break
	GameState.set_world_seed(saved_seed)
	GameState.rng.state = saved_rng
	GameState.sensors_from_dict(saved_sensors)
	_drop_input_caches()
	return problem


func _drop_input_caches() -> void:
	FrostDressing.reset()
	RoadLamps._spots.clear()
	ExitSignposts.reset()


func test_lamps_keep_off_the_seeded_hill_rocks() -> String:
	for world_seed: int in [0, 7, 11, 222]:
		for id: StringName in RoadLamps.lamp_ids():
			for lamp: Vector2 in RoadLamps.spots(id):
				for box: Vector4 in BiomeData.spots(world_seed):
					if absf(lamp.x - box.x) < box.z and absf(lamp.y - box.y) < box.w:
						return "A %s lamp at %s stands inside a seed %d rock or built spot" % [id, lamp, world_seed]
	return ""


func test_new_features_follow_the_digging() -> String:
	var dressing := _dressed()
	var checked: Dictionary[int, bool] = {}
	for i: int in dressing._feature_nodes.size():
		var feature: Dictionary = dressing._built.features[i]
		var kind: int = feature["kind"]
		if checked.has(kind):
			continue
		var shape: Vector4 = feature["shape"]
		var node: Node3D = dressing._feature_nodes[i]
		var before: float = _feature_height(node, kind)
		var dug: Dictionary[Vector2i, int] = {}
		var first: Vector2i = Terrain.cell_at(Vector2(shape.x, shape.y) - Vector2.ONE * (shape.z + 1.0))
		var last: Vector2i = Terrain.cell_at(Vector2(shape.x, shape.y) + Vector2.ONE * (shape.z + 1.0))
		for x: int in range(first.x, last.x + 1):
			for z: int in range(first.y, last.y + 1):
				dug[Vector2i(x, z)] = 1
		dressing.settle(dug)
		var after: float = _feature_height(node, kind)
		if not after < before:
			return "%s did not follow the digging (%s, %s)" % [feature["label"], before, after]
		checked[kind] = true
	for kind: int in [FrostDressing.Kind.HEAVE, FrostDressing.Kind.RIDGE, FrostDressing.Kind.POOL, FrostDressing.Kind.VENT, FrostDressing.Kind.BOULDERS]:
		if not checked.has(kind):
			return "Seed 0 has no %s to settle" % FrostDressing.KIND_NAMES[kind]
	return ""


func _feature_height(node: Node3D, kind: int) -> float:
	if kind == FrostDressing.Kind.HEAVE or kind == FrostDressing.Kind.POOL:
		return ((node.get_child(0) as MeshInstance3D).mesh as ArrayMesh).get_aabb().position.y
	if kind == FrostDressing.Kind.VENT:
		return node.position.y
	var total: float = 0.0
	for prop: Node3D in node.get_children():
		total += prop.position.y
	return total

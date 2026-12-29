extends RefCounted

const SEED: int = 424242
const SEEDS: Array[int] = [1, 7, 99, SEED, 123456]
const HILLS = preload("res://tests/test_hills.gd")
const FORD = preload("res://tests/test_ford.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

var _lists: Dictionary[int, Array] = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		SurfaceScatter.reset()


func _props(seed_value: int) -> Array[Dictionary]:
	if not _lists.has(seed_value):
		_lists[seed_value] = SurfaceScatter.props(seed_value)
	return _lists[seed_value]


func test_same_seed_and_separate_builds() -> String:
	var expected: Array[Dictionary] = _props(SEED)
	SurfaceScatter.reset()
	if SurfaceScatter.props(SEED) != expected:
		return "A cold repeat changed the layout"
	if SurfaceScatter.signature(expected) == SurfaceScatter.signature(_props(99)):
		return "Two seeds gave the same signature"
	var first := SurfaceScatter.new()
	var second := SurfaceScatter.new()
	first.build(SEED)
	second.build(SEED)
	var matches: bool = first._transforms == second._transforms and first._groups == second._groups
	var all_built: bool = first._transforms.size() == expected.size()
	first.free()
	second.free()
	return "" if matches and all_built else "Separate nodes did not build the same complete layout"


func test_cells_are_independent_of_order_and_digging() -> String:
	var expected: Array[Dictionary] = _props(SEED)
	var by_cell: Dictionary[Vector2i, Array] = {}
	for prop: Dictionary in expected:
		var at: Vector2 = prop["at"]
		var key := Vector2i((at / SurfaceScatter.CELL_M).floor())
		by_cell.get_or_add(key, []).append(prop)
	for z: int in range(29, -30, -7):
		for x: int in range(29, -30, -3):
			if SurfaceScatter.cell_props(SEED, x, z) != by_cell.get(Vector2i(x, z), []):
				return "Cell %s disagrees with the map" % Vector2i(x, z)
	var saved: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var old_levels: Dictionary[Vector2i, float] = Terrain.level_points
	var first_cell: Vector2i = expected[0]["cells"][0]
	var at: Vector2i = first_cell * Terrain.CELL_M
	var plain := SurfaceScatter.new()
	plain.build(SEED)
	GameState.dug[first_cell] = 1
	Terrain.level_points = {at: 10.0, at + Vector2i.ONE: 10.0}
	SurfaceScatter.reset()
	var after: Array[Dictionary] = SurfaceScatter.props(SEED)
	var edited := SurfaceScatter.new()
	edited.build(SEED)
	GameState.dug = saved
	Terrain.level_points = old_levels
	var same_heights: bool = plain._transforms == edited._transforms
	plain.free()
	edited.free()
	if after != expected:
		return "Digging or pad levels changed which props exist"
	return "" if same_heights else "Digging or pad levels moved a fixed prop"


func test_budget_and_farm() -> String:
	var frost_total: int = 0
	var landing_total: int = 0
	var basalt_total: int = 0
	var basalt_seeds: int = 0
	for seed_value: int in SEEDS:
		var counts: Dictionary[StringName, int] = {}
		for prop: Dictionary in _props(seed_value):
			var at: Vector2 = prop["at"]
			var biome: StringName = prop["biome"]
			counts[biome] = counts.get(biome, 0) + 1
			if biome == &"farm" or BiomeData.biome_at(at) == &"farm":
				return "Scatter at %s is in the farm" % at
			if maxf(absf(at.x), absf(at.y)) < BiomeData.PLOT_HALF_M:
				return "Scatter at %s is in the plot" % at
		for biome: StringName in counts:
			if counts[biome] > 600:
				return "Seed %d has %d props in %s" % [seed_value, counts[biome], biome]
		for biome: StringName in [&"lab_quarter", &"badlands"]:
			if counts.get(biome, 0) == 0:
				return "Seed %d left %s empty" % [seed_value, biome]
		# Slice 302: the Basalt Ridge road and its lamps take a share of the ridge's few small
		# props; slice 304 keeps one cell's prop on a seed that rolled none [PLACEHOLDER].
		basalt_total += int(counts.get(&"basalt_ridge", 0))
		if counts.get(&"basalt_ridge", 0) > 0:
			basalt_seeds += 1
		frost_total += int(counts.get(&"frost_flats", 0))
		# Hand-placed rows, taxi paint and the scrapyard can consume a sparse roll.
		landing_total += int(counts.get(&"landing_field", 0))
	if frost_total == 0:
		return "No seeds put a prop on the Frost Flats"
	if basalt_seeds < SEEDS.size() or basalt_total == 0:
		return "Only %d of %d seeds put a prop on the Basalt Ridge" % [basalt_seeds, SEEDS.size()]
	return "" if landing_total > 0 else "No seeds put a prop in the Landing Field"


## Slice 304: the seeds that rolled no Basalt Ridge prop (about 11 %) now get one, on a free cell.
func test_basalt_ridge_is_never_bare() -> String:
	var anchored: int = 0
	for world_seed: int in [3, 7, 15, 53, 55, 64, 67, 74, 84, 85, 87, 90, 0, 1, 2]:
		var found: int = 0
		for prop: Dictionary in _props(world_seed):
			if prop["biome"] == &"basalt_ridge":
				found += 1
		if found == 0:
			return "Seed %d left the Basalt Ridge bare." % world_seed
		if SurfaceScatter._basalt_anchor(world_seed) != SurfaceScatter.NO_ANCHOR:
			anchored += 1
	return "" if anchored >= 3 else "Only %d of the seeds known to roll none were anchored." % anchored


## Slice 304: big obstacles stay out of the grades below 3, the ground nearest the farm; intended.
func test_big_scatter_keeps_off_the_ground_near_the_farm() -> String:
	if BigScatter.CHANCE[0] != 0 or BigScatter.CHANCE[1] != 0 or BigScatter.CHANCE[2] != 0:
		return "Big scatter must not roll on grades 0 to 2."
	for world_seed: int in [11, 222]:
		for prop: Dictionary in BigScatter.props(world_seed):
			if SurfaceScatter.grade_for(prop["at"]) < 3:
				return "Seed %d: a big prop stands on grade %d ground at %s." % [world_seed, SurfaceScatter.grade_for(prop["at"]), prop["at"]]
	return ""


func test_keep_clear() -> String:
	var lane: Dictionary = SurfaceScatter.small_lanes(&"basalt_ridge")[0]
	var points: Array = lane["points"]
	var lamps: Array[Vector2] = []
	var entrances: Array[Vector2] = []
	for id: StringName in BiomeData.ids():
		lamps.append_array(RoadLamps.spots(id))
		for zone: StringName in BiomeData.zones(id):
			var entrance: Variant = BiomeData.entrance_at(id, zone)
			if entrance is Vector2:
				entrances.append(entrance)
	var ore: Array[Vector2i] = OrePocket.cells(SEED)
	for prop: Dictionary in _props(SEED):
		for cell: Vector2i in prop["cells"]:
			var at: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
			if BiomeData.road_gap(at) < BiomeData.ROAD_HALF_M + 1.0 or BiomeMarkers.is_blocked_cell(cell):
				return "Scatter blocks a road, pad or sign at %s" % at
			for i: int in range(points.size() - 1):
				if BiomeData.segment_gap(at, points[i], points[i + 1]) < float(lane["half_m"]) + 1.0:
					return "Scatter blocks the basalt lane at %s" % at
			if at.distance_to(Terrain.RELAY) < SurfaceScatter.RELAY_CLEAR_M:
				return "Scatter is too close to the relay at %s" % at
			if cell in ore or not ReferenceBlock.at(SEED, cell).is_empty():
				return "Scatter covers a find at %s" % at
			for entrance: Vector2 in entrances:
				if at.distance_to(entrance) < SurfaceScatter.ENTRANCE_CLEAR_M:
					return "Scatter is too close to an entrance at %s" % at
			for lamp: Vector2 in lamps:
				if at.distance_to(lamp) < 1.5:
					return "Scatter is too close to a lamp at %s" % at
	return ""


func test_no_visible_small_prop_sits_on_the_live_lanes() -> String:
	var lane: Dictionary[Vector2i, bool] = BigScatter.lane_cells()
	for seed_value: int in SEEDS:
		var scatter := SurfaceScatter.new()
		scatter.build(seed_value)
		for group: Vector3i in scatter._drawings:
			var multi: MultiMesh = scatter._drawings[group]
			var origin := Vector3(group.x * SurfaceScatter.CHUNK_M, 0, group.z * SurfaceScatter.CHUNK_M)
			for slot: int in multi.visible_instance_count:
				var at: Vector3 = multi.get_instance_transform(slot).origin + origin
				if lane.has(Terrain.cell_at(Vector2(at.x, at.z))):
					scatter.free()
					return "Seed %d has a visible small prop on a live lane at %s" % [seed_value, at]
		scatter.free()
	return ""


func _overlaps(cell: Vector2i, centre: Vector2, half: Vector2) -> bool:
	var corner := Vector2(cell * Terrain.CELL_M)
	var low: Vector2 = corner - half
	var high: Vector2 = corner + Vector2.ONE * Terrain.CELL_M + half
	return centre.x > low.x and centre.x < high.x and centre.y > low.y and centre.y < high.y


func test_keep_clear_of_every_fixed_feature() -> String:
	var boxes: Array[Vector4] = BiomeData.spots(SEED)
	boxes.append_array(LandingDressing.parts().values())
	for rock: Vector4 in FrostDressing.spots(SEED):
		boxes.append(Vector4(rock.x, rock.y, rock.z, rock.z))
	var plants: Array[HillDressing.Placed] = LandingDressing.plants(SEED)
	var lights: Array[Vector2] = LandingDressing.light_spots()
	var vents: Array[Vector2] = BasaltDressing.spots(SEED)
	for prop: Dictionary in _props(SEED):
		for cell: Vector2i in prop["cells"]:
			var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
			for id: StringName in BiomeData.ids():
				for lane: Dictionary in SurfaceScatter.small_lanes(id):
					var points: Array = lane["points"]
					for i: int in range(points.size() - 1):
						if BiomeData.segment_gap(middle, points[i], points[i + 1]) < float(lane["half_m"]) + 1.0:
							return "Scatter blocks a %s lane at %s" % [id, middle]
			if HillDressing.is_at_rock(cell, SEED):
				return "Scatter sits at a hill rock at %s" % middle
			for box: Vector4 in boxes:
				if _overlaps(cell, Vector2(box.x, box.y), Vector2(box.z, box.w)):
					return "Scatter covers a spot, part or rock at %s" % middle
			for plant: HillDressing.Placed in plants:
				if _overlaps(cell, Vector2(plant.at.x, plant.at.z), Vector2.ONE * plant.half_m()):
					return "Scatter covers a hill plant at %s" % middle
			for lamp: Vector2 in lights:
				if middle.distance_to(lamp) < LandingDressing.LIGHT_SIZE_M * 0.5:
					return "Scatter covers a landing light at %s" % middle
			for vent: Vector2 in vents:
				if middle.distance_to(vent) < BasaltDressing.VENT_HALF_M:
					return "Scatter covers a basalt vent at %s" % middle
			if SurfaceScatter._rough_ground(cell):
				return "Scatter is on steep ground or deep water at %s" % middle
	var full: Dictionary[Vector2i, bool] = SurfaceScatter.keep_clear(SEED)
	if full.size() < SurfaceScatter._fixed().size() or not full.has(Vector2i.ZERO):
		return "keep_clear(seed) is missing the fixed set"
	return ""


func test_grades_and_contrast() -> String:
	var expected: Dictionary[Vector2, int] = {
		Terrain.WASH_AT: 2, Vector2(88, 50): 4, Vector2(24, -18): 3, Vector2(65, -48): 5,
		Vector2(52, -38): 1, Vector2(12, -110): 4, Vector2(0, -95): 1, Vector2(18, 112): 4,
		Vector2(99, 65): 4, Vector2(110, 65): 3, Vector2(0, -102): 1, Vector2(38, -80): 3,
		Vector2(23, 0): 0, Vector2(121, 0): 0,
	}
	for at: Vector2 in expected:
		var grade: int = SurfaceScatter.grade_for(at)
		if grade != expected[at]:
			return "Grade at %s is %d, expected %d" % [at, grade, expected[at]]
	# Compare equal areas of wash and core across the budget seeds.
	var wash: int = 0
	var core: int = 0
	for seed_value: int in SEEDS:
		for prop: Dictionary in _props(seed_value):
			var at: Vector2 = prop["at"]
			wash += int(at.distance_to(Terrain.WASH_AT) <= 16.0)
			core += int(at.distance_to(Vector2(88, 50)) <= 16.0)
	return "" if wash < core else "The wash has %d props and an equal area of core has %d" % [wash, core]


func test_open_band_grades() -> String:
	var edge: int = SurfaceScatter._floor_div(Terrain.HALF_M, SurfaceScatter.CELL_M)
	var band_cells: int = 0
	var capped: int = 0
	for z: int in range(-edge, edge):
		for x: int in range(-edge, edge):
			var at: Vector2 = (Vector2(x, z) + Vector2.ONE * 0.5) * SurfaceScatter.CELL_M
			var biome: StringName = BiomeData.biome_at(at)
			var in_band: bool = SurfaceScatter.in_open_band(at, biome)
			var grade: int = SurfaceScatter.grade_for(at)
			if grade < 0 or grade != SurfaceScatter.grade_for(at):
				return "Grade at %s is negative or unstable" % at
			if maxf(absf(at.x), absf(at.y)) <= SurfaceScatter.OUTER_RING_M and in_band:
				return "Inner land cell %s is in an open band" % at
			if biome != BiomeData.FARM and biome != &"":
				var base: int = DensityData.grade_at(BiomeData.density(biome), at)
				if base == 0 and grade != 0:
					return "Grade at %s is %d where the base density grade is 0" % [at, grade]
				if in_band and base >= 2 and grade == 1:
					capped += 1
			if in_band:
				band_cells += 1
				if grade > 1:
					return "Open band cell %s has grade %d" % [at, grade]
	if band_cells <= 20:
		return "Expected more than 20 open band cells, found %d" % band_cells
	return "" if capped > 0 else "No open band cell is capped from a base grade of 2 or more"


func test_open_band_exemptions() -> String:
	if SurfaceScatter.in_open_band(Vector2(130, 0), BiomeData.biome_at(Vector2(130, 0))):
		return "An off-map point is in an open band"
	if SurfaceScatter.in_open_band(Vector2.ZERO, BiomeData.FARM):
		return "The farm is in an open band"
	var edge: int = int(Terrain.HALF_M)
	for z: int in range(-edge, edge):
		for x: int in range(-edge, edge):
			var at: Vector2 = Vector2(x + 0.5, z + 0.5)
			if maxf(absf(at.x), absf(at.y)) <= SurfaceScatter.OUTER_RING_M:
				continue
			var biome: StringName = BiomeData.biome_at(at)
			if biome == BiomeData.FARM or biome == &"":
				continue
			if not DensityData.in_pocket_or_clearing(BiomeData.density(biome), at):
				continue
			# Pockets and clearings are never open band, even beside another biome.
			if SurfaceScatter.in_open_band(at, biome):
				return "Pocket or clearing cell %s is in an open band" % at
	# With no pocket or clearing in the outer ring there is nothing to exempt.
	return ""


func test_big_props_stay_out_of_open_bands() -> String:
	for seed_value: int in SEEDS:
		for prop: Dictionary in BigScatter.props(seed_value):
			for cell: Vector2i in prop["cells"]:
				var at: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
				if SurfaceScatter.in_open_band(at, BiomeData.biome_at(at)):
					return "Seed %d has a big prop footprint cell in an open band at %s" % [seed_value, at]
	return ""


func test_small_kinds_only() -> String:
	var known: Dictionary[StringName, bool] = {}
	for biome: StringName in BiomeData.ids():
		for entry: Dictionary in DensityData.clutter(BiomeData.density(biome)):
			known[StringName(entry["kind"])] = true
	for kind: StringName in SurfaceScatter.SMALL:
		if not known.has(kind):
			return "Unknown clutter kind %s" % kind
	for seed_value: int in SEEDS:
		for prop: Dictionary in _props(seed_value):
			if not SurfaceScatter.is_small(prop["kind"]):
				return "A large prop was scattered: %s" % prop["kind"]
	return ""


func test_chunked_noncolliding_dressing() -> String:
	var scatter := SurfaceScatter.new()
	scatter.build(SEED)
	var problem: String = _chunk_problem(scatter)
	scatter.free()
	return problem


func _chunk_problem(scatter: SurfaceScatter) -> String:
	var drawings: Array[Node] = scatter.find_children("*", "MultiMeshInstance3D", false, false)
	for drawing: Node in drawings:
		if drawing.get_child_count() != 0:
			return "A small scatter drawing contains extra nodes"
	if drawings.size() != scatter._groups.size() or drawings.is_empty():
		return "Expected one drawing per occupied chunk and kind"
	for group: Vector3i in scatter._groups:
		var drawing: MultiMeshInstance3D = scatter.get_node("%s_%d_%d" % [SurfaceScatter.SMALL.keys()[group.y], group.x, group.z])
		if drawing.visibility_range_end != SurfaceScatter.VISIBLE_M or drawing.visibility_range_end_margin <= 0.0:
			return "A chunk has no fading visibility range"
		if drawing.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return "A chunk casts shadows"
		var bounds := Rect2(Vector2(drawing.position.x, drawing.position.z), Vector2.ONE * SurfaceScatter.CHUNK_M)
		for index: int in scatter._groups[group]:
			var origin: Vector3 = scatter._transforms[index].origin
			if not bounds.has_point(Vector2(origin.x, origin.z)):
				return "An instance at %s lies outside its chunk" % origin
	return ""


func test_dig_and_stone_hide_and_restore_fixed_props() -> String:
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug
	var saved_stone: Dictionary[Vector2i, int] = GameState.stone_pieces
	GameState.dug = {}
	GameState.stone_pieces = {}
	var saved_seed: Dictionary = _use_seed(SEED)
	var scatter := SurfaceScatter.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(scatter)
	var cell: Vector2i = _props(SEED)[0]["cells"][0]
	var indexed: PackedInt32Array = scatter.props_at(cell)
	var before: int = _visible(scatter)
	var before_transforms: Array[Transform3D] = _shown_transforms(scatter)
	GameState.dug[cell] = 1
	GameState.terrain_changed.emit()
	var dug: int = _visible(scatter)
	GameState.stone_pieces[cell] = 0
	GameState.stone_changed.emit()
	GameState.dug.clear()
	GameState.terrain_changed.emit()
	var stoned: int = _visible(scatter)
	GameState.stone_pieces.clear()
	GameState.stone_changed.emit()
	var structures := GameState.structures
	GameState.structures = {cell: {"kind": "path", "rot": 0}}
	GameState.structures_changed.emit()
	var paved := _visible(scatter)
	GameState.structures = structures
	GameState.structures_changed.emit()
	var restored: int = _visible(scatter)
	var restored_transforms: Array[Transform3D] = _shown_transforms(scatter)
	scatter.free()
	GameState.dug = saved_dug
	GameState.stone_pieces = saved_stone
	_restore_seed(saved_seed)
	GameState.terrain_changed.emit()
	GameState.stone_changed.emit()
	if paved != dug:
		return "A path left small props showing."
	if indexed.is_empty() or dug != before - indexed.size() or stoned != dug or restored != before:
		return "Visibility was %d, %d, %d, %d for %d indexed props" % [before, dug, stoned, restored, indexed.size()]
	if restored_transforms != before_transforms:
		return "Restored instances do not match the original transforms"
	return ""


func _shown_transforms(scatter: SurfaceScatter) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for drawing: MultiMeshInstance3D in scatter.find_children("*", "MultiMeshInstance3D", false, false):
		for i: int in drawing.multimesh.visible_instance_count:
			out.append(drawing.multimesh.get_instance_transform(i))
	return out


func _visible(scatter: SurfaceScatter) -> int:
	var count: int = 0
	for drawing: MultiMeshInstance3D in scatter.find_children("*", "MultiMeshInstance3D", false, false):
		count += drawing.multimesh.visible_instance_count
	return count


func test_pinned_land_hashes_and_protocol_after_build() -> String:
	var scatter := SurfaceScatter.new()
	scatter.build(SEED)
	var hills: RefCounted = HILLS.new()
	var ford: RefCounted = FORD.new()
	var results: Array[String] = [
		hills.test_the_same_land_on_every_pc(), hills.test_the_same_240_m_land_on_every_pc(),
		ford.test_the_land_is_the_same_outside_the_wash(),
	]
	scatter.free()
	for result: String in results:
		if not result.is_empty():
			return result
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "Expected co-op protocol %d" % ProtocolPin.EXPECTED


func _use_seed(seed_value: int) -> Dictionary:
	var saved: Dictionary = {
		"seed": GameState.world_seed, "rng": GameState.rng.state, "sensors": GameState.sensors_to_dict(),
	}
	GameState.set_world_seed(seed_value)
	return saved


func _restore_seed(saved: Dictionary) -> void:
	GameState.set_world_seed(saved["seed"])
	GameState.rng.state = saved["rng"]
	GameState.sensors_from_dict(saved["sensors"])


func test_live_seed_change_rebuilds() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved: Dictionary = _use_seed(7)
	var scatter := SurfaceScatter.new()
	tree.root.add_child(scatter)
	GameState.set_world_seed(SEED)
	await tree.process_frame
	await tree.process_frame
	var expected := SurfaceScatter.new()
	expected.build(SEED)
	var matches: bool = scatter._built_seed == SEED and scatter._transforms == expected._transforms
	expected.free()
	scatter.free()
	_restore_seed(saved)
	return "" if matches else "The live scatter did not rebuild for the new seed"

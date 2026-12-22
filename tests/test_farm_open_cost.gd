extends RefCounted
## Opening the farm asks for the same layouts many times over. These count the work, not the
## time: a layout is worked out once for a farm and shared, and a model's mesh is made once.

const SEED: int = 357


func _on_seed(check: Callable) -> String:
	var saved: int = GameState.world_seed
	var levels: Dictionary[Vector2i, float] = Terrain.level_points
	GameState.world_seed = SEED
	PathNetwork.reset()
	var problem: String = check.call()
	GameState.world_seed = saved
	Terrain.level_points = levels
	PathNetwork.reset()
	return problem


func test_layouts_are_worked_out_once() -> String:
	return _on_seed(func() -> String:
		var lists: Dictionary[String, Callable] = {
			"big props": func() -> Array: return BigScatter.props(SEED),
			"raw big props": func() -> Array: return BigScatter.props(SEED, true),
			"small props": func() -> Array: return SurfaceScatter.props(SEED),
			"road edges": func() -> Array: return RoadEdges.pieces(SEED),
			"plants": func() -> Array: return HillDressing.plants(SEED),
		}
		for part: String in lists:
			var first: Array = lists[part].call()
			if first.is_empty():
				return "No %s to compare" % part
			if not is_same(first[0], lists[part].call()[0]):
				return "The %s were worked out twice for one farm" % part
			# The list is the caller's own.
			first.clear()
			if lists[part].call().is_empty():
				return "A caller emptied the shared list of %s" % part
		return "")


## A caller that edited a shared prop would move it for everyone after it.
func test_shared_props_cannot_be_edited() -> String:
	return _on_seed(func() -> String:
		for prop: Dictionary in [BigScatter.props(SEED)[0], SurfaceScatter.props(SEED)[0], RoadEdges.pieces(SEED)[0]]:
			if not prop.is_read_only() or (prop.has("cells") and not (prop["cells"] as Array).is_read_only()):
				return "A shared prop can be edited: %s" % prop
		return "")


## Each reset that drops the masks drops what was worked out from them.
func test_resets_forget_the_layouts() -> String:
	return _on_seed(func() -> String:
		for reset: Callable in [SurfaceScatter.reset, EnvScatter.reset, HillDressing.reset, PathNetwork.reset]:
			var before: Array[Dictionary] = [BigScatter.props(SEED)[0], SurfaceScatter.props(SEED)[0], RoadEdges.pieces(SEED)[0]]
			reset.call()
			var after: Array[Dictionary] = [BigScatter.props(SEED)[0], SurfaceScatter.props(SEED)[0], RoadEdges.pieces(SEED)[0]]
			for i: int in before.size():
				if is_same(before[i], after[i]):
					return "Layout %d outlived a reset" % i
				if before[i] != after[i]:
					return "Layout %d changed over a reset" % i
		return "")


## A pad's level is the ground a plant stands on.
func test_new_pads_work_the_plants_out_again() -> String:
	return _on_seed(func() -> String:
		var levels: Dictionary[Vector2i, float] = {}
		Terrain.level_points = levels
		var before: Array[HillDressing.Placed] = HillDressing.plants(SEED)
		var at := Vector2i(Vector2(before[0].at.x, before[0].at.z).round())
		for x: int in range(-3, 4):
			for z: int in range(-3, 4):
				levels[at + Vector2i(x, z)] = 40.0
		for plant: HillDressing.Placed in HillDressing.plants(SEED):
			if plant.at.y > 30.0:
				return ""
		return "The plants kept the ground from before the pad")


## Another farm has its own layouts, and coming back to the first gives what it had.
func test_another_farm_gets_its_own_layouts() -> String:
	return _on_seed(func() -> String:
		var lists: Dictionary[String, Callable] = {
			"big props": func(farm: int) -> Array: return BigScatter.props(farm),
			"small props": func(farm: int) -> Array: return SurfaceScatter.props(farm),
			"road edges": func(farm: int) -> Array: return RoadEdges.pieces(farm),
		}
		for part: String in lists:
			var first: Array = lists[part].call(SEED)
			GameState.world_seed = SEED + 1
			var other: Array = lists[part].call(SEED + 1)
			GameState.world_seed = SEED
			if other == first:
				return "Two farms share their %s" % part
			if lists[part].call(SEED) != first:
				return "The %s changed after a visit to another farm" % part
		return "")


## The road edges keep clear of the active farm's rocks and of plants, which stand on its pads.
func test_road_edges_follow_the_farm_and_its_pads() -> String:
	return _on_seed(func() -> String:
		var levels: Dictionary[Vector2i, float] = {}
		Terrain.level_points = levels
		var first: Dictionary = RoadEdges.pieces(SEED)[0]
		levels[Vector2i(30, 30)] = 4.0
		var padded: Dictionary = RoadEdges.pieces(SEED)[0]
		if is_same(first, padded):
			return "A new pad left the old road edges in place"
		GameState.world_seed = SEED + 1
		return "The road edges ignored a change of farm" if is_same(padded, RoadEdges.pieces(SEED)[0]) else "")


## The far fill comes last and reads what the scatter and the road edges left.
func test_outer_fill_keeps_the_shared_masks() -> String:
	return _on_seed(func() -> String:
		var rock: Dictionary = BigScatter.props(SEED)[0]
		var fill := OuterFill.new()
		fill.layout(SEED)
		fill.free()
		return "" if is_same(rock, BigScatter.props(SEED)[0]) else "OuterFill threw the farm's layouts away")


## biome_at reads kept numbers; the rule over the table itself must agree everywhere.
func test_biome_lookup_matches_the_table() -> String:
	for z: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1, 5):
		for x: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1, 5):
			var at := Vector2(x, z)
			if BiomeData.biome_at(at) != BiomeData.at_in(BiomeData.rows(), at):
				return "biome_at and the table differ at %s" % at
	return ""


## Far from the baked strip the doorsteps are measured one by one, and most are passed over.
func test_far_doorsteps_are_still_measured() -> String:
	for z: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1, 4):
		for x: int in range(-Terrain.HALF_M, Terrain.HALF_M + 1, 4):
			var at := Vector2(x, z)
			var got: float = DrawnPaths.inset_at(at)
			for apron: Dictionary in DrawnPaths._step_list:
				var inset: float = minf(DrawnPaths.apron_inset(apron, at), -DrawnPaths.FIELD_REACH_M)
				if got <= -DrawnPaths.FIELD_REACH_M and inset > got + 0.0001:
					return "The doorstep of %s is missed at %s" % [apron.id, at]
	return ""


func test_chunks_share_one_mesh_for_each_plant_model() -> String:
	var hill := HillDressing.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hill)
	var meshes: Dictionary[Mesh, bool] = {}
	for multi: MultiMesh in hill._drawn:
		meshes[multi.mesh] = true
	var chunks: int = hill._drawn.size()
	hill.free()
	# A shrub, a loose shrub and a poppy.
	return "" if meshes.size() <= 3 and chunks > 3 else "%d plant chunks use %d meshes" % [chunks, meshes.size()]


## The river and the far fill's models are the same every time the farm opens.
func test_a_second_farm_reuses_the_river_and_the_models() -> String:
	var rivers: Array[Node3D] = [Node3D.new(), Node3D.new()]
	for river: Node3D in rivers:
		RiverLook.add_water(river, true)
	var problem: String = ""
	if rivers[0].get_child_count() == 0 or rivers[0].get_child_count() != rivers[1].get_child_count():
		problem = "The second river has other tiles"
	for i: int in rivers[0].get_child_count():
		if problem == "" and (rivers[0].get_child(i) as MeshInstance3D).mesh != (rivers[1].get_child(i) as MeshInstance3D).mesh:
			problem = "The river's tiles were built twice"
	for river: Node3D in rivers:
		river.free()
	var fills: Array[OuterFill] = [OuterFill.new(), OuterFill.new()]
	if problem == "" and fills[0]._model_info("env_frost_rock")["mesh"] != fills[1]._model_info("env_frost_rock")["mesh"]:
		problem = "A far fill model was built twice"
	for fill: OuterFill in fills:
		fill.free()
	return problem

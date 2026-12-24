extends RefCounted

const D := preload("res://scripts/world/deep_lockers.gd")
var yard := preload("res://tests/test_maybe_yard.gd").new()

func test_both_doors_and_the_key() -> String:
	var area: WalkArea = WalkArea.get_area(D.ID)
	if not area.no_hatch or area.problem() != "" or area.width() != 15 or area.height() != 11:
		return "Bad store: " + area.problem()
	for id: String in [D.LADDER, D.HOIST]:
		var door: Dictionary = SideRooms.door(id)
		if SideRooms.problem(door) != "" or not SideRooms.is_open_from(door, D.ID, GameState):
			return "No exit: " + id
	var old: Dictionary = GameState.side_state
	GameState.side_state = SideCase.clean()
	var why: String = await yard._held(func() -> String:
		var scene: WalkAreaScene = yard._scene(BShift.ID, BShift.DOWN)
		var issue: String = ""
		for stage: String in ["", "asked", "aged", "told", "gathered", "party", "rung"]:
			GameState.side_state[D.QUEST].stage = stage
			scene.refresh()
			var open: bool = stage in ["told", "gathered", "party", "rung"]
			var hint: String = scene.nearest_target().hint
			if SideRooms.is_open_from(SideRooms.door(D.LADDER), BShift.ID, GameState) != open or not hint.contains(D.line("down" if open else "locked")) or scene._side_door_clicks[D.HOIST].enabled:
				issue = "Door at %s: %s" % [stage, hint]
		scene.use_nearest()
		scene.free()
		return issue if WalkAreaScene.area_id == D.ID else "Ladder lost to Juniper.")
	GameState.side_state = old
	return why

func test_every_spot_has_a_way_there_and_back() -> String:
	return await yard._held(func() -> String:
		var held: Dictionary = GameState.side_state
		GameState.side_state = SideCase.clean()
		GameState.side_state[D.QUEST].stage = "told"
		var scene: WalkAreaScene = yard._scene(D.ID)
		await yard._physics()
		var area: WalkArea = scene.area
		var seen: Dictionary = yard._flood(scene, yard._flat(area.cell_to_world(area.spawn_cell)), yard.WALKER_M)
		var issue: String = ""
		var spots: Array = D.CELLS.values() + [D.UP, D.SHAFT]
		for cell: Vector2i in spots:
			for other: Vector2i in spots:
				if cell != other and area.cell_to_world(cell).distance_to(area.cell_to_world(other)) < WalkArea.REACH_M:
					issue = "Overlapping targets %s and %s." % [cell, other]
			if spots.count(cell) != 1 or not yard._gets_to(seen, area.cell_to_world(cell), WalkArea.REACH_M):
				issue = "Can't use %s." % cell
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				if area.char_at(cell) == WalkArea.FLOOR and not yard._gets_to(seen, area.cell_to_world(cell), 1.5):
					issue = "Cut off: %s" % cell
		var room := scene.find_child("DeepLockersRoom", true, false) as DeepLockersRoom
		var top: Vector3 = area.cell_to_world(D.CELLS["3"]) + Vector3.UP * 1.9
		var ray := PhysicsRayQueryParameters3D.create(top + scene.camera.global_basis.z * 12, top, 8)
		ray.collide_with_areas = true
		var parcel: Clickable = scene._interactions[D.ID + ":3"][1]
		if scene.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != parcel:
			issue = "Can't hover the tall locker."
		GameState.side_state[D.QUEST].found = 8
		GameState.side_changed.emit()
		if parcel.enabled or room._parcels[3].visible:
			issue = "The first parcel stayed."
		var ground: TriangleMesh = scene._root.get_node("CrawlGround").mesh.generate_triangle_mesh()
		for part: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
			for point: Vector3 in part.mesh.get_faces():
				var at: Vector3 = part.to_global(point)
				if at.y > 0.08:
					continue
				var hit: Dictionary = ground.intersect_ray(at + Vector3.UP, Vector3.DOWN)
				if area.char_at(area.world_to_cell(at)) != WalkArea.FLOOR or hit.is_empty() or absf(hit.position.y) > CrawlGround.RELIEF_M + 0.001:
					issue = "Foot off floor at %s." % at
		GameState.side_state = held
		scene.free()
		return issue)

func test_light_mesh_and_opening_time() -> String:
	return await yard._held(func() -> String:
		var scene: WalkAreaScene = yard._scene(D.ID)
		var faces: int = 0
		for part: MeshInstance3D in scene._root.find_children("*", "MeshInstance3D", true, false):
			faces += part.mesh.get_faces().size() / 3
		var lights: Array[Node] = scene._root.find_children("*", "Light3D", true, false)
		var shadows: int = lights.filter(func(light: Light3D) -> bool: return light.shadow_enabled).size()
		scene.free()
		var cave: int = 1 << 60
		var store: int = cave
		for i: int in 5:
			cave = mini(cave, yard._load_us(SingingCave.ID))
			store = mini(store, yard._load_us(D.ID))
		var result: String = "Deep Lockers: %d triangles, %d lights, %d shadows, %d us vs cave %d us" % [faces, lights.size(), shadows, store, cave]
		print(result)
		return "" if faces <= 60000 and lights.size() == 4 and shadows == 1 and store <= cave + 4000 else result)


## Three taps in every eight seconds, each with its puff of dust; with reduced
## effects the taps stay and the puff goes.
func test_the_pipe_taps_three_times() -> String:
	return await yard._held(func() -> String:
		var scene: WalkAreaScene = yard._scene(D.ID)
		var room := scene.find_child("DeepLockersRoom", true, false) as DeepLockersRoom
		room.set_process(false)
		var before: bool = GameSettings.reduced_effects()
		var issue: String = ""
		for reduced: bool in [false, true]:
			GameSettings.set_reduced_effects(reduced)
			for round_no: int in 2:
				room._beat = 7.5
				var taps: int = 0
				var puffs: int = 0
				for i: int in 80:
					room._tap.stop()
					room._process(0.1)
					taps += int(room._tap.playing)
					puffs += int(room._dust.visible)
				if taps != 3 or (puffs == 0) != reduced:
					issue = "Reduced effects %s: %d taps, %d steps with dust in eight seconds." % [reduced, taps, puffs]
		GameSettings.set_reduced_effects(before)
		scene.free()
		return issue)

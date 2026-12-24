extends RefCounted

const G := preload("res://scripts/world/winter_garden.gd")
const Q := preload("res://scripts/quest/watches_quest.gd")
var yard := preload("res://tests/test_maybe_yard.gd").new()

func held(body: Callable) -> String:
	var row: Dictionary = GameState.side_state[Q.ID]
	var clock: float = GameClock.elapsed_days
	GameState.side_state[Q.ID] = SideCase.EMPTY.duplicate()
	var why: String = await yard._held(body)
	GameState.side_state[Q.ID] = row
	GameClock.elapsed_days = clock
	return why

func test_doors_and_routes() -> String:
	return await held(func() -> String:
		var area: WalkArea = WalkArea.get_area(G.ID)
		if area.problem() != "" or not area.no_hatch:
			return "Garden plan failed. " + area.problem()
		for id: String in [G.DOOR, G.STEP]:
			var door: Dictionary = SideRooms.door(id)
			if SideRooms.problem(door) != "" or not SideRooms.is_open_from(door, G.ID, GameState):
				return "Bad way out. " + id
		for stage: String in ["", "asked", "counted", "timed", "clear", "proved", "spoken", "chosen"]:
			GameState.side_state[Q.ID].stage = stage
			if SideRooms.is_open(SideRooms.door(G.DOOR), GameState) != (stage not in ["", "asked", "counted"]) or SideRooms.is_open(SideRooms.door(G.STEP), GameState):
				return "Wrong entry at " + stage
		var scene: WalkAreaScene = yard._scene(G.ID, G.HOUSE)
		var ground: MeshInstance3D = scene._root.get_node("CrawlGround")
		ground.create_trimesh_collision()
		var body: StaticBody3D = ground.get_child(0)
		body.collision_layer = 32
		await yard._physics()
		var seen: Dictionary = yard._flood(scene, yard._flat(area.cell_to_world(G.HOUSE)), yard.WALKER_M)
		var why: String = ""
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				if area.char_at(cell) == "." and not yard._gets_to(seen, area.cell_to_world(cell), 0.5):
					why = "Cut off at %s." % cell
		var space := scene.get_world_3d().direct_space_state
		for foot: Vector3 in [Vector3(-2, 0, -8.5), Vector3(-8.6, 0, -6.62), Vector3(-7.4, 0, -6.62), Vector3(7, 0, 4.4), Vector3(8.35, 0, 3.4), Vector3(10.28, 0, 3.44)]:
			for i: int in 16:
				var edge: Vector3 = foot + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16) * (0.31 if foot.x > 0 else 0.13)
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(edge + Vector3.UP, edge + Vector3.DOWN, 32))
				if hit.is_empty() or absf(hit.position.y) > 0.04:
					why = "Prop over edge at %s." % edge
		scene.use_nearest()
		scene.free()
		if WalkAreaScene.area_id != QuietHouse.ID or WalkAreaScene.arrive_cell != G.GLASS:
			return "Wrong landing in lounge."
		scene = yard._scene(G.ID, G.FRONT)
		scene.use_nearest()
		scene.free()
		return why if SideRooms.take_arrival().get("spot") == QuietHouse.door_spot(GameState.dug) else "Missed the front step.")

func test_sun_and_budget() -> String:
	return await held(func() -> String:
		var scene: WalkAreaScene = yard._scene(G.ID)
		var room: WinterGardenRoom = scene.find_child("WinterGardenRoom", true, false)
		var faces: int = 0
		for part: MeshInstance3D in scene._root.find_children("*", "MeshInstance3D", true, false):
			faces += part.mesh.get_faces().size() / 3
		var lights: Array[Node] = room.find_children("*", "Light3D", true, false)
		var shadows: int = lights.filter(func(light: Light3D) -> bool: return light.shadow_enabled).size()
		var ok: bool = not room._sun.visible and not room._green.visible
		for days: int in [0, 1, 2, 3, 10, 100]:
			GameState.side_state[Q.ID].merge({"stage": "chosen", "wait_until": 1}, true)
			GameClock.elapsed_days = float(days)
			room._process(0)
			ok = ok and room._green.visible == (days >= 3)
		GameState.side_state[Q.ID].stage = "clear"
		GameState.side_changed.emit()
		for hour: float in [11.5, 12, 21]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(4, hour)
			room._process(0)
			ok = ok and room._sun.visible == (hour < 16) and (room._sun.position == scene.area.cell_to_world(G.CELLS.noon)) == (hour == 12)
		GameState.side_state[Q.ID].merge({"stage": "proved", "found": 255}, true)
		for hour: float in [10, 12, 15]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(4, hour)
			room._use("noon")
			ok = ok and scene._hint.text == Q.line("proof" if hour == 12 else "sun")
		GameState.side_state[Q.ID].merge({"stage": "chosen", "wait_until": 4}, true)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
		for choice: String in Q.OPTIONS:
			GameState.side_state[Q.ID].pick = choice
			room._use("noon")
			ok = ok and scene._hint.text == Q.line("right" if choice == "set" else "proof")
		for day: int in [11, 18, 711]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 14)
			room._use("radio")
			ok = ok and scene._hint.text == Q.line("ignored" if day == 18 else "post")
		# The radio and the crank fit the day and the hour at every later stage.
		for at: Array in [
			["timed", 4, 14.5, "radio", "timed"], ["clear", 4, 14.5, "radio", "clear"], ["spoken", 4, 14.5, "radio", "hums"],
			["chosen", 4, 14.5, "radio", "quiet"], ["chosen", 5, 14.5, "radio", "quiet"], ["chosen", 11, 13, "radio", "flight"],
			["chosen", 11, 15.5, "radio", "quiet"], ["clear", 4, 12, "crank", "clear"], ["proved", 4, 12, "crank", "swept"],
			["chosen", 5, 12, "crank", "swept"]]:
			GameState.side_state[Q.ID].merge({"stage": at[0], "wait_until": 4}, true)
			GameClock.elapsed_days = GameClock.elapsed_at_hour(at[1], at[2])
			room._use(at[3])
			if scene._hint.text != Q.line(at[4]):
				ok = false
				print("%s said: %s" % [at, scene._hint.text])
		scene.free()
		var cave: int = 1 << 60
		var garden: int = 1 << 60
		for turn: int in 5:
			cave = mini(cave, yard._load_us(SingingCave.ID))
			garden = mini(garden, yard._load_us(G.ID))
		var report: String = "Sun %s, %d triangles, %d lights, %d shadows, garden %d us, cave %d us." % [ok, faces, lights.size(), shadows, garden, cave]
		print(report)
		return "" if ok and faces <= 60000 and lights.size() <= 4 and shadows <= 1 and garden <= cave + 4000 else report)

func test_lounge_targets_and_mouse_at_clock_height() -> String:
	return await held(func() -> String:
		var scene: WalkAreaScene = yard._scene(QuietHouse.ID, G.GLASS)
		scene.use_nearest()
		var ok: bool = scene._hint.text == Q.line("frozen") and yard._swaps.is_empty()
		var keyed := func(target: String, key: String) -> bool:
			return scene._interactions[target][1].hint == "[%s] %s" % [Controls.prompt(&"interact"), Q.line(key)]
		ok = ok and keyed.call("watches:clock", "clock")
		GameState.side_state[Q.ID].stage = "timed"
		GameState.side_changed.emit()
		await yard._physics()
		for pair: Array in [[G.CLOCK, "watches:clock"], [G.GLASS, "door:" + G.DOOR], [QuietHouse.CELLS.post, "quiet_house:post"], [QuietHouse.CELLS.meter, "quiet_house:meter"]]:
			scene.walker.position = scene.area.cell_to_world(pair[0])
			ok = ok and scene.nearest_target().get("call") == scene._interactions[pair[1]][0]
		ok = ok and keyed.call("watches:clock", "board") and keyed.call("door:" + G.DOOR, "enter")
		scene.camera._process(0)
		var missed: Array[String] = []
		for sample: Array in [
			["watches:clock", Vector3(4.12, 2.22, -3.74)], ["watches:clock", Vector3(3.34, 0.79, -3.72)],
			["watches:clock", Vector3(4.9, 0.79, -3.72)], ["quiet_house:post", Vector3(2, 2.6, -3.88)],
			["quiet_house:post", Vector3(2, 1.12, -3.83)], ["quiet_house:meter", Vector3(8.3, 1.46, -0.49)],
			["quiet_house:meter", Vector3(8.3, 2.05, -1)], ["door:" + G.DOOR, Vector3(8, 2.35, -3.68)],
			["door:" + G.DOOR, Vector3(7.3, 1.16, -3.57)]]:
			var mouse: Vector2 = scene.camera.unproject_position(sample[1])
			var eye: Vector3 = scene.camera.project_ray_origin(mouse)
			var ray := PhysicsRayQueryParameters3D.create(eye, eye + scene.camera.project_ray_normal(mouse) * 100, 8)
			ray.collide_with_areas = true
			var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.get("collider") != scene._interactions[sample[0]][1]:
				missed.append(str(sample))
		scene.walker.position = scene.area.cell_to_world(G.GLASS)
		scene.use_nearest()
		scene.free()
		return "" if ok and missed.is_empty() and WalkAreaScene.area_id == G.ID and WalkAreaScene.arrive_cell == G.HOUSE + Vector2i.RIGHT else "Wrong lounge target, mouse hits or door. " + str(missed))

func test_camera_sees_every_floor_cell() -> String:
	return await held(func() -> String:
		var scene: WalkAreaScene = yard._scene(G.ID)
		scene.camera._process(0)
		var hidden: Array[String] = []
		for part: MeshInstance3D in scene._root.find_children("*", "MeshInstance3D", true, false):
			if not part.is_visible_in_tree():
				continue
			var mesh: TriangleMesh = part.mesh.generate_triangle_mesh()
			var local: Transform3D = part.global_transform.affine_inverse()
			var ray: Vector3 = (local.basis * scene.camera.global_basis.z).normalized()
			for y: int in scene.area.height():
				for x: int in scene.area.width():
					var cell := Vector2i(x, y)
					if scene.area.char_at(cell) != ".":
						continue
					for height: float in [0.9, 1.5]:
						var eye: Vector3 = scene.area.cell_to_world(cell) + Vector3.UP * height
						if not scene.camera.is_position_in_frustum(eye) or not mesh.intersect_ray(local * eye, ray).is_empty():
							hidden.append("%s at %s/%s" % [part.name, cell, height])
		scene.free()
		return "" if hidden.is_empty() else "Hidden by %s" % [hidden])

extends RefCounted

const Room: GDScript = preload("res://scripts/world/airing_cupboard.gd")
const Vote: GDScript = preload("res://tests/test_vote_case.gd")
var area: WalkArea = WalkArea.get_area(Room.ID)

func test_both_endings_change_the_running_farm() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var farm: Node = preload("res://scenes/main_farm.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var rock: CupboardCrack = farm.find_child("CupboardCrack", true, false)
	var why: String = ""
	if not rock._drawn.material_override is ShaderMaterial or not farm._world_camera.fade_occluders:
		why = "Rock hides the walker behind it"
	for ending: String in VoteCase.CHOICES:
		GameState.groundfall_state = {}
		GameState.side_state = SideCase.clean()
		GameState.groundfall_changed.emit()
		if rock.width >= 0.1 or Room.is_open(GameState):
			why = "Open before the vote"
		why += Vote.new()._settled(GameState, CoopWalkers, ending)
		if rock.width < 0.1 or rock.width > 0.25 or Room.is_open(GameState):
			why += " Open without a crowbar"
		GameState.side_state[Room.QUEST].stage = "open"
		GameState.side_changed.emit()
		if rock.width < 1 or not Room.is_open(GameState) or GameState.vote_choice != ending:
			why += " Wrong opening for " + ending
		why += _cost(rock, 6000, 0)
	farm.free()
	CoopWalkers.forget()
	return why + SaveGame.restore(held)

func _cost(node: Node, limit: int, lamps: int) -> String:
	var triangles: int = 0
	var draws: int = 0
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		triangles += mesh.mesh.get_faces().size() / 3
		draws += mesh.mesh.get_surface_count()
	var lights: int = node.find_children("*", "Light3D", true, false).size()
	print("%s: %d triangles, %d lights, %d surfaces" % [node.name, triangles, lights, draws])
	return "Over budget" if triangles > limit or lights > lamps or (lamps == 0 and draws > 3) else ""

func test_plan_and_doors() -> String:
	if not area.no_hatch or area.spawn_cell != SideRooms.end_in(SideRooms.door(Room.DOOR), Room.ID).land:
		return "Bad spawn"
	var why: String = area.problem()
	for entry: Dictionary in SideRooms.doors_of(area.id):
		why += SideRooms.problem(entry)
		if not SideRooms.is_open_from(entry, Room.ID, GameState) or (entry.id == Room.ROPE and SideRooms.is_open(entry, GameState)):
			why += "Wrong direction"
	for y: int in area.height():
		for x: int in area.width():
			for side: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				var c := Vector2i(x, y)
				var run: int = 0
				while not area.is_solid(c) and area.is_solid(c + side):
					run += 1
					c += Vector2i(side.y, -side.x)
				if run > 4:
					return "Long wall at %s" % c
	return why

func _visit(id: String) -> WalkAreaScene:
	WalkAreaScene.area_id = id
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	var scene: WalkAreaScene = load(WalkAreaScene.SCENE_PATH).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	return scene

func test_cost_and_every_walk_there_and_back() -> String:
	var held: String = WalkAreaScene.area_id
	var times: Dictionary = {}
	for id: String in [SingingCave.ID, Room.ID]:
		_visit(id).free()
		var start: int = Time.get_ticks_usec()
		for i: int in 4:
			_visit(id).free()
		times[id] = (Time.get_ticks_usec() - start) / 4
	print("Warm room loads in microseconds: ", times)
	var scene: WalkAreaScene = _visit(Room.ID)
	scene.walker.set_physics_process(false)
	await (Engine.get_main_loop() as SceneTree).physics_frame
	var why: String = _cost(scene._root, 60000, 2) + _walk(scene)
	if times[Room.ID] > times[SingingCave.ID]:
		why += " Cupboard builds slower than the singing cave."
	for part: MeshInstance3D in scene._root.find_children("*", "MeshInstance3D", true, false):
		var solid := part.get_node_or_null("Solid") as StaticBody3D
		if solid:
			var shape: CollisionShape3D = solid.get_child(0)
			var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
			var drawn: AABB = part.mesh.get_aabb()
			if drawn.position.distance_to(shape.position - half) > 0.15 or drawn.end.distance_to(shape.position + half) > 0.15:
				why += "Solid misses " + str(part.name)
	for i: int in 5:
		if not scene.find_child("Gap%d" % i, true, false):
			why += "Missing gap"
	var heights: Dictionary = {0.0: true}
	for shelf: MeshInstance3D in scene.find_children("Ledge*", "MeshInstance3D", true, false):
		heights[shelf.mesh.get_aabb().end.y] = true
		if not shelf.get_child(0) is StaticBody3D:
			why += "Missing ledge collision"
	scene.free()
	WalkAreaScene.area_id = held
	CoopWalkers.forget()
	return why if heights.size() >= 3 else "Flat floor " + why

func _walk(scene: WalkAreaScene) -> String:
	var body: PhobosWalker = scene.walker
	var todo: Array[Vector2i] = [Room.SPAWN]
	var reached: Dictionary = {Room.SPAWN: true}
	while todo:
		var cell: Vector2i = todo.pop_back()
		var a: Vector3 = area.cell_to_world(cell) + Vector3.UP * 0.02
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT]:
			var next: Vector2i = cell + step
			if reached.has(next) or area.is_solid(next):
				continue
			var b: Vector3 = area.cell_to_world(next) + Vector3.UP * 0.02
			if not body.test_move(Transform3D(Basis.IDENTITY, a), b - a) and not body.test_move(Transform3D(Basis.IDENTITY, b), a - b):
				reached[next] = true
				todo.append(next)
	for c: Vector2i in Room.CELLS.values() + [Room.EXIT, Room.HOLE, Vector2i(3, 1), Vector2i(15, 2), Vector2i(2, 9), Vector2i(13, 10)]:
		if not reached.has(c):
			return "Cannot walk to %s" % c
		var head: Vector3 = area.cell_to_world(c) + Vector3.UP * 1.45
		var eye: Vector3 = head + scene.camera.global_basis.z * 30
		for part: MeshInstance3D in scene._root.find_children("*", "MeshInstance3D", true, false):
			var material := part.material_override as StandardMaterial3D
			if material and material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var a: Vector3 = part.to_local(head)
			var b: Vector3 = part.to_local(eye)
			if part.mesh.get_aabb().intersects_segment(a, b) != null:
				var faces: PackedVector3Array = part.mesh.get_faces()
				for i: int in range(0, faces.size(), 3):
					if Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2]) != null:
						return "Camera blocked at %s by %s" % [c, part.name]
	for guest: bool in [false, true]:
		FarmCommands.guest = guest
		for key: String in Room.CELLS:
			body.position = area.cell_to_world(Room.CELLS[key])
			scene.use_nearest()
			if scene._hint.text != Room.line(key) or scene._hint.get_line_count() > 2:
				FarmCommands.guest = false
				return "Wrong line for " + key
	FarmCommands.guest = false
	return ""

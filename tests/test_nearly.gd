extends RefCounted
## Slice 1265: the village of Nearly, behind the canyon crawlspace.

const V := preload("res://scripts/world/nearly.gd")
const Pace := preload("res://tests/helpers/room_pace.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const ENDS: Dictionary[String, Array] = {
	SunshineQuest.ID: ["lit", "garden", 25.0], TrolleyQuest.ID: ["rolling", "flag", 70.0],
	TeacupsQuest.ID: ["quiet", "fish", 190.0], NightVisitorQuest.ID: ["met", "duster", 0.0]}


## What is solid, so a visitor stands beside it.
const SOLID: Array[String] = ["mabs", "tobin", "bettina", "osric", "barrow", "mirror"]


## Runs `body` with the four quests all untouched, and puts the books back.
func _clean(body: Callable) -> String:
	var held := SaveGame.snapshot()
	var yard := Yard.new()
	var why: String = await yard._held(func() -> String:
		GameState.side_state = SideCase.clean()
		for id: String in ENDS:
			GameState.quest_state.erase(id)
		return await body.call(yard))
	return why + SaveGame.restore(held)


func _finish() -> void:
	for id: String in ENDS:
		GameState.side_state[id].merge({"stage": ENDS[id][0], "pick": ENDS[id][1], "value": ENDS[id][2]}, true)
	GameState.side_changed.emit()


func test_the_village_and_its_door_are_sound() -> String:
	var village: WalkArea = WalkArea.get_area(V.ID)
	if village == null or village.problem() != "" or WalkArea.get_area(VallesCrawl.ID).problem() != "":
		return "The plan: %s" % (village.problem() if village else "missing")
	var gate: Dictionary = SideRooms.door(V.GATE)
	if gate.is_empty() or SideRooms.problem(gate) != "":
		return "The gate: " + SideRooms.problem(gate)
	if not SideRooms.is_open_from(gate, VallesCrawl.ID, GameState) or not SideRooms.is_open_from(gate, V.ID, GameState):
		return "The gate has to be open from both ends."
	var spots: Array = village.targets().filter(func(target: Array) -> bool: return target[0] == "nearly")
	return "" if spots.size() == V.CELLS.size() else "%d spots to use." % spots.size()


func test_every_spot_can_be_walked_to_and_clicked() -> String:
	return await _clean(_walk)


func _walk(yard: RefCounted) -> String:
	var why: String = ""
	var crawl: WalkAreaScene = yard._scene(VallesCrawl.ID, V.ARCH)
	await yard._physics()
	if crawl.nearest_target().call != crawl._interactions["door:" + V.GATE][0]:
		why = "At the arch the game offers: %s." % crawl.nearest_target().get("hint")
	if not yard._gets_to(yard._flood(crawl, yard._flat(crawl.area.cell_to_world(crawl.area.spawn_cell)), 0.3), crawl.area.cell_to_world(V.ARCH), 0.3):
		why = "Nobody can walk from the hatch to the arch."
	for row: Dictionary in crawl.area.nodes:
		for cell: Vector2i in [V.ARCH, V.ARCH_LAND]:
			if (cell - row.cell).length_squared() <= 2:
				why = "The arch or its landing crowds %s." % row.id
	crawl.free()
	if why != "":
		return why
	var town: WalkAreaScene = yard._scene(V.ID)
	await yard._physics()
	for done: bool in [false, true]:
		if done:
			_finish()
			await yard._physics()
		var seen: Dictionary = yard._flood(town, yard._flat(town.walker.position), 0.3)
		var spots: Dictionary = {V.INSIDE: "door:" + V.GATE}
		for spot: String in V.CELLS:
			spots[V.CELLS[spot]] = "nearly:" + spot
		var to_camera: Vector3 = town.camera.global_basis.z
		for cell: Vector2i in spots:
			var at: Vector3 = town.area.cell_to_world(cell)
			var use: Array = town._interactions[spots[cell]]
			town.walker.position = at + (Vector3(0, 0, 0.9) if spots[cell].trim_prefix("nearly:") in SOLID else Vector3.ZERO)
			if not yard._gets_to(seen, town.walker.position, 0.25) or town.nearest_target().get("call") != use[0]:
				why = "%s can't be reached; the game offers %s." % [spots[cell], town.nearest_target().get("hint")]
			if spots[cell].begins_with("door:"):
				continue
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6 + to_camera * 40, at + Vector3.UP * 0.6, 8)
			ray.collide_with_areas = true
			if town.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != use[1]:
				why = "The mouse misses %s." % spots[cell]
		for y: int in town.area.height():
			for x: int in town.area.width():
				if town.area.char_at(Vector2i(x, y)) == WalkArea.FLOOR and not yard._gets_to(seen, town.area.cell_to_world(Vector2i(x, y)), 0.95):
					why = "The floor at %s is cut off (quests done: %s)." % [Vector2i(x, y), done]
	town.free()
	return why


func test_no_building_hides_a_player() -> String:
	return await _clean(func(yard: RefCounted) -> String:
		var town: WalkAreaScene = yard._scene(V.ID)
		var area: WalkArea = town.area
		var form: TriangleMesh = (town._root.find_child("Solid", true, false) as MeshInstance3D).mesh.generate_triangle_mesh()
		var to_camera: Vector3 = town.camera.global_basis.z.normalized()
		town.free()
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				if V.CELLS.find_key(cell) in SOLID:
					continue
				for up: float in [0.9, 1.5]:
					if area.char_at(cell) == WalkArea.FLOOR and not form.intersect_ray(area.cell_to_world(cell) + Vector3.UP * up, to_camera).is_empty():
						return "Something hides a player at %s." % cell
		return "")


func test_the_village_costs_no_more_than_it_may() -> String:
	return await _clean(func(yard: RefCounted) -> String:
		var town: WalkAreaScene = yard._scene(V.ID)
		_finish()
		var faces: int = 0
		var largest: Array = []
		var people: int = 0
		for part: MeshInstance3D in town._root.find_children("*", "MeshInstance3D", true, false):
			var up: Node = part.get_parent()
			while up != town._root and not up is NpcFigure:
				up = up.get_parent()
			if up is NpcFigure:
				people += part.mesh.get_faces().size() / 3
			else:
				faces += part.mesh.get_faces().size() / 3
				largest.append([part.mesh.get_faces().size() / 3, str(part.name)])
		var lights: Array[Node] = town._root.find_children("*", "Light3D", true, false)
		var shadows: int = lights.filter(func(light: Light3D) -> bool: return light.shadow_enabled).size()
		town.free()
		largest.sort()
		if faces > 60000 or lights.size() > 4 or shadows > 1:
			return "%d triangles and %d for the people, %d lights, %d with shadows. The largest: %s." % [faces, people, lights.size(), shadows, largest.slice(-6)]
		return Pace.problem(V.ID, yard._load_us))


func test_the_village_is_the_same_on_every_visit() -> String:
	return await _clean(func(yard: RefCounted) -> String:
		var drawn: Array = []
		for visit: int in 2:
			Pace.forget()
			var town: WalkAreaScene = yard._scene(V.ID)
			drawn.append((town._root.find_child("Solid", true, false) as MeshInstance3D).mesh.surface_get_arrays(0))
			town.free()
		return "" if drawn[0] == drawn[1] else "The village was built differently the second time.")


## The sun from the mirror really lands on the pudding at first, and on the lunch table afterward.
func test_the_light_lands_where_the_page_says() -> String:
	var first: Vector3 = NearlyRoom.lands_at(0)
	var table: Vector3 = NearlyRoom.lands_at(SunshineQuest.far())
	var mirror: Vector3 = WalkArea.get_area(V.ID).cell_to_world(V.CELLS.mirror)
	var turned: float = rad_to_deg(Vector2(first.x - mirror.x, first.z - mirror.z).angle_to(Vector2(table.x - mirror.x, table.z - mirror.z)))
	if first.distance_to(table) < 2.0:
		return "The sun hardly moves: %s and %s." % [first, table]
	return "" if absf(turned) > 20.0 else "The light turns only %.0f degrees." % turned


## The trolley and Tuppence keep driving, stay on the square, and stop for somebody in their way.
func test_the_trolley_drives_and_waits_for_people() -> String:
	return await _clean(func(yard: RefCounted) -> String:
		_finish()
		var town: WalkAreaScene = yard._scene(V.ID)
		var room: Node = town._root.find_child("Nearly", true, false)
		for name_of: String in ["Trolley", "tuppence_*"]:
			var cart := room.find_child(name_of, true, false) as Node3D
			if cart == null:
				town.free()
				return "There is no %s." % name_of
			town.walker.position = town.area.cell_to_world(V.INSIDE_LAND)
			var been: Dictionary = {}
			for n: int in 400:
				room._process(0.1)
				been[town.area.world_to_cell(cart.global_position)] = true
			# Tuppence also goes in at her own door.
			var off: Array = been.keys().filter(func(cell: Vector2i) -> bool: return town.area.char_at(cell) != WalkArea.FLOOR and not (name_of != "Trolley" and cell.x == V.CELLS.hut.x and cell.y < V.CELLS.hut.y))
			if been.size() < 5 or not off.is_empty():
				town.free()
				return "%s has been at %d cells, and it can't be at %s." % [name_of, been.size(), off]
			town.walker.global_position = cart.global_position + Vector3(0.5, 0, 0)
			var was: Vector3 = cart.global_position
			for n: int in 20:
				room._process(0.1)
			if cart.global_position.distance_to(was) > 0.3:
				town.free()
				return "%s drives into people." % name_of
		town.free()
		return "")

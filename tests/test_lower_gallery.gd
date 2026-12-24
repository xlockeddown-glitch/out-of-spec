extends RefCounted

const Q := preload("res://scripts/quest/gallery_quests.gd")
const G := preload("res://scripts/world/lower_gallery.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")

func test_rings_from_cells() -> String:
	if Q.meters("A", "lamp") != 12 or Q.meters("A", "B") != 14 or Q.said("A", "lamp") != 6:
		return "Wrong tape or baseline."
	if [Q.said("A", "1"), Q.said("B", "1"), Q.said("C", "1")] != [5, 4, 9]:
		return "Wrong first three numbers."
	for nook: String in "123456789":
		for pair: String in ["AB", "AC", "BC"]:
			for other: String in "123456789":
				var fits: bool = true
				for post: String in pair:
					fits = fits and absf(Q.meters(post, other) - Q.said(post, nook) * 2) <= 1
				if fits != (nook == other):
					return "%s from %s against nook %s." % [pair, nook, other]
	return ""

func test_plan_and_doors() -> String:
	var cave: WalkArea = WalkArea.get_area(SingingCave.ID)
	var hall: WalkArea = WalkArea.get_area(G.ID)
	if cave.problem() != "" or hall.problem() != "" or not cave.has_exit() or hall.has_exit() or hall.targets().size() != 16:
		return "Bad areas."
	for y: int in 12:
		for x: int in 17:
			var wall: bool = x in [0, 16] or y in [0, 11] or (x == 4 and y == 4) or (x in [8, 9] and y == 6)
			if cave.char_at(Vector2i(x, y)) != ("#" if wall else "."):
				return "Echo rock moved."
	for id: String in [G.SLOPE, G.SLIDE]:
		var door: Dictionary = SideRooms.door(id)
		if SideRooms.problem(door) != "" or SideRooms.is_open(door, GameState) or not SideRooms.is_open_from(door, G.ID, GameState):
			return "Wrong gate at " + id
	return ""

func test_walk_click_and_measure() -> String:
	var yard := Yard.new()
	var held: Dictionary = GameState.side_state
	GameState.side_state = SideCase.clean()
	var why: String = await yard._held(_walk.bind(yard))
	GameState.side_state = held
	return why

func _walk(yard: RefCounted) -> String:
	var cave: WalkAreaScene = yard._scene(SingingCave.ID, G.PILLAR)
	var why: String = ""
	if not cave.nearest_target().hint.contains(Q.line("shut")):
		why = "Missing cloth."
	var had: Dictionary = GameState.quest_state
	GameState.quest_state = {}
	cave._interactions["gallery:radio"][0].call()
	GameState.quest_state = had
	if cave._hint.text != Q.line("idle"):
		why = "Before the quest the radio said: " + cave._hint.text
	GameState.side_state[Q.ID].stage = "agreed"
	GameState.side_changed.emit()
	await yard._physics()
	var door_at := cave.area.cell_to_world(G.PILLAR) + Vector3(-0.98, 1.2, 0)
	var door_ray := PhysicsRayQueryParameters3D.create(door_at + cave.camera.global_basis.z * 40, door_at, 8)
	door_ray.collide_with_areas = true
	if cave._interactions["gallery:cloth"][1].collision_layer or cave.get_world_3d().direct_space_state.intersect_ray(door_ray).get("collider") != cave._side_door_clicks[G.SLOPE]:
		why = "The cloth still catches clicks on the open pillar."
	# The mouse, on the thing itself: the ramp behind the radio, the radio, and the rest of the cave.
	var aims: Array = []
	var pillar: Vector3 = cave.area.cell_to_world(G.PILLAR)
	for x: float in [-0.95, -0.45, 0.05]:
		for z: float in [-0.4, 0.0, 0.4]:
			aims.append(["door:" + G.SLOPE, pillar + Vector3(x, 0.25, z)])
	var radio: Vector3 = cave.area.cell_to_world(G.RADIO)
	for off: Vector3 in [Vector3(0, 0.96, 0.29), Vector3(-0.4, 0.4, 0.45), Vector3(0.4, 0.4, 0.45), Vector3(0, 1.26, 0)]:
		aims.append(["gallery:radio", radio + off])
	for stone: int in SingingCave.STONES.size():
		aims.append(["echo_stone:%d" % stone, cave.area.cell_to_world(SingingCave.STONES[stone]) + Vector3.UP * 0.5])
	for aim: Array in aims:
		var ray := PhysicsRayQueryParameters3D.create(aim[1] + cave.camera.global_basis.z * 40, aim[1], 8)
		ray.collide_with_areas = true
		if cave.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != cave._interactions[aim[0]][1]:
			why = "The mouse on %s at %s picks something else." % aim
	var spots: Dictionary = {G.PILLAR: "door:" + G.SLOPE, G.RADIO: "gallery:radio", SingingCave.HATCH: "hatch"}
	for stone: int in SingingCave.STONES.size():
		spots[SingingCave.STONES[stone]] = "echo_stone:%d" % stone
	for nook: int in SingingCave.NOOKS.size():
		spots[SingingCave.front(nook)] = "echo_nook:%d" % nook
	for cell: Vector2i in spots:
		cave.walker.position = cave.area.cell_to_world(cell)
		if cave.nearest_target().call != cave._interactions[spots[cell]][0]:
			why = "Lost " + spots[cell]
	cave.free()
	var hall: WalkAreaScene = yard._scene(G.ID)
	await yard._physics()
	var seen: Dictionary = yard._flood(hall, yard._flat(hall.walker.position), 0.3)
	var keys: Dictionary = {G.UP: "door:" + G.SLOPE, G.OUT: "door:" + G.SLIDE}
	for key: String in G.CELLS:
		keys[G.CELLS[key]] = "gallery:" + key
	for cell: Vector2i in keys:
		hall.walker.position = hall.area.cell_to_world(cell)
		if not yard._gets_to(seen, hall.walker.position, 0.25) or hall.nearest_target().call != hall._interactions[keys[cell]][0]:
			why = "Unreachable " + keys[cell]
	var dir: Vector3 = hall.camera.global_basis.z
	for key: String in ["lamp", "map", "snacks", "A", "B", "C", "1", "2", "3", "4", "5", "6", "7", "8", "9", "tubes"]:
		var at: Vector3 = hall.area.cell_to_world(G.CELLS[key]) + Vector3.UP * 1.45
		var ray := PhysicsRayQueryParameters3D.create(at + dir * 40, at, 8)
		ray.collide_with_areas = true
		if hall.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != hall._interactions["gallery:" + key][1]:
			why = "Missed mouse target " + key
	var count: int = 0
	for part: MeshInstance3D in hall._root.find_children("*", "MeshInstance3D", true, false):
		count += part.mesh.get_faces().size() / 3
	var lights: Array = hall._root.find_children("*", "Light3D", true, false)
	if count > 60000 or lights.size() > 4 or lights.filter(func(l: Light3D) -> bool: return l.shadow_enabled).size() > 1:
		why = "Over art budget."
	var ground: TriangleMesh = hall._root.get_node("CrawlGround").mesh.generate_triangle_mesh()
	var props: Mesh = hall._root.get_node("LowerGalleryRoom/Scenery/Solid").mesh
	var art := props.generate_triangle_mesh()
	for key: String in "123456789":
		var turn: float = PI / 2 if key in "67" else 0.0
		for dot: int in int(key):
			var mark := Vector3((dot % 3 - 1) * 0.25, 1.25 - floori(dot / 3.0) * 0.25, -0.56)
			var at: Vector3 = hall.area.cell_to_world(G.CELLS[key]) + mark.rotated(Vector3.UP, turn)
			var eye: Vector3 = at + dir * 40
			var hit: Dictionary = art.intersect_ray(eye, -dir)
			if hit.is_empty() or hit.position.distance_to(at) > 0.02 or not ground.intersect_segment(eye, at).is_empty():
				why = "Hidden or missing dot %d at curtain %s." % [dot, key]
	for point: Vector3 in props.get_faces():
		if point.y <= 0 and hall.area.world_to_cell(point) in G.CELLS.values():
			var hit: Dictionary = ground.intersect_ray(point + Vector3.UP, Vector3.DOWN)
			if hit.is_empty() or hit.position.y < point.y - 0.001:
				why += " Floating foot at %s." % point if why.length() < 350 else ""
	var room: LowerGalleryRoom = hall.get_node("Area_lower_gallery/LowerGalleryRoom")
	var plan := room.slate.get_child(0) as LowerGalleryRoom.Plan
	if not plan.radii.is_empty():
		why = "Calibration drew rings."
	GameState.side_state[Q.ID].merge({"stage": "halved", "found": 15}, true)
	GameState.side_changed.emit()
	if plan.radii != {"A": 160.0, "B": 128.0}:
		why = "The two slate rings should span 10 and 8 meters from their posts."
	var saved: Array = [GameClock.elapsed_days, GameState.second_state, GameState.breakfast_stage]
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	GameState.breakfast_stage = ""
	for stage: String in ["bolted", "found"]:
		GameState.side_state[Q.ID].stage = stage
		GameState.side_changed.emit()
		if not plan.radii.is_empty():
			why = "First round rings leaked into " + stage
		if not is_instance_valid(room._pim) or (room._pim.speed_mps > 0) != (stage == "bolted"):
			why = "Missing dash or reveal."
	saved.append(GameState.side_state.duplicate(true))
	var nook: int = Q.daily_nook(GameState, 7)
	for choice: String in SomewhereCase.CHOICES:
		GameState.second_state = {SomewhereCase.KEY: {"choice": choice}}
		room.use("C")
		if hall._hint.text != Q.line("report") % ["C", Q.said("C", str(nook))]:
			why = "Wrong daily distance."
		room.use(str(nook % 9 + 1))
		if hall._hint.text != Q.line("empty"):
			why = "Wrong curtain."
		room.use(str(nook))
		if hall._hint.text != Q.line(choice) or not is_instance_valid(room._pim) or saved[3] != GameState.side_state:
			why = "Wrong daily reveal."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 16)
		room._process(0)
		if is_instance_valid(room._pim):
			why = "Pim stayed behind after returning to the ship."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
		room.use(str(nook))
		GameState.breakfast_stage = "offered"
		room._process(0)
		if is_instance_valid(room._pim):
			why = "Pim missed breakfast."
		GameState.breakfast_stage = ""
	GameClock.elapsed_days = saved[0]
	GameState.second_state = saved[1]
	GameState.breakfast_stage = saved[2]
	hall.free()
	var gallery_us: int = 1 << 60
	var cave_us: int = 1 << 60
	for turn: int in 5:
		cave_us = mini(cave_us, yard._load_us(SingingCave.ID))
		gallery_us = mini(gallery_us, yard._load_us(G.ID))
	print("Gallery %d triangles, %d us vs cave %d us" % [count, gallery_us, cave_us])
	return why if gallery_us <= cave_us + 4000 else "Slow opening."

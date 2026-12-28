extends RefCounted
## Slice 604: the Test Yard alone: its doors, the ways through its real solids, its form, its cost,
## what the camera sees, and the shed and farm round it.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const CasesScript: GDScript = preload("res://tests/test_maybe_case.gd")
const STEP_M: float = 0.25
const WALKER_M: float = 0.3
const FIT_M: float = 0.15
## Lower than this, a thing is in a walker's way.
const WAIST_M: float = 1.2

var _swaps: Array[String] = []


func _held(check: Callable) -> String:
	var held: Array = [ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from,
		WalkAreaScene.area_id, WalkAreaScene.arrive_cell, GameState.maybe_state, GameState.maybe_ending]
	_swaps.clear()
	_solve([])
	GameState.maybe_ending = ""
	var problem: String = await check.call()
	SideRooms.clear_arrival()
	CoopWalkers.forget()
	ZoneDepth.arrive_at = held[0]
	ZoneDepth.arrive_pending = held[1]
	ZoneDepth.arrive_from = held[2]
	WalkAreaScene.area_id = held[3]
	WalkAreaScene.arrive_cell = held[4]
	GameState.maybe_state = held[5]
	GameState.maybe_ending = held[6]
	return problem


## The cases the farm has solved, and the word that they changed.
func _solve(ids: Array) -> void:
	GameState.maybe_state = MaybeCase.clean()
	GameState.maybe_state.solved.assign(ids)
	GameState.maybe_changed.emit()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _scene(id: String, cell: Vector2i = Vector2i(-1, -1)) -> WalkAreaScene:
	WalkAreaScene.area_id = id
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	scene.change_scene = func(path: String) -> void: _swaps.append(path)
	_tree().root.add_child(scene)
	if cell.x >= 0:
		scene.walker.position = scene.area.cell_to_world(cell)
	return scene


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


## Every place, on a fine lattice, that a walker `wide` in radius gets to from `from`. A step goes
## either way, so whoever gets there also gets back.
func _flood(scene: WalkAreaScene, from: Vector2, wide: float, blocks: Array[Rect2] = []) -> Dictionary:
	var form := CylinderShape3D.new()
	form.radius = wide
	form.height = 1.0
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = form
	ask.collision_mask = 1
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var half := Vector2(scene.area.width(), scene.area.height()) * WalkArea.CELL_M * 0.5
	var start := Vector2i((from / STEP_M).round())
	var seen: Dictionary = {}
	var next: Array[Vector2i] = [start]
	while not next.is_empty():
		var here: Vector2i = next.pop_back()
		if seen.has(here):
			continue
		var at: Vector2 = Vector2(here) * STEP_M
		if absf(at.x) > half.x or absf(at.y) > half.y:
			continue
		if blocks.any(func(block: Rect2) -> bool: return block.grow(wide).has_point(at)):
			continue
		ask.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, 0.8, at.y))
		if not space.intersect_shape(ask, 1).is_empty():
			continue
		seen[here] = true
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			next.append(here + side)
	return seen


func _gets_to(seen: Dictionary, at: Vector3, within: float) -> bool:
	return seen.keys().any(func(here: Vector2i) -> bool: return (Vector2(here) * STEP_M).distance_to(_flat(at)) <= within)


func _physics() -> void:
	await _tree().physics_frame
	await _tree().physics_frame


func test_the_yard_and_its_doors_are_sound() -> String:
	var area: WalkArea = WalkArea.get_area(MaybeYard.ID)
	if area == null or area.problem() != "":
		return "The yard: %s" % ("missing" if area == null else area.problem())
	if not area.no_hatch or WalkArea.get_area(MaybeShed.ID).no_hatch:
		return "The yard has no hatch and the shed keeps its own."
	for id: String in [MaybeYard.SHED_DOOR, MaybeYard.GATE]:
		var row: Dictionary = SideRooms.door(id)
		if row.is_empty() or SideRooms.problem(row) != "":
			return "%s: %s" % [id, SideRooms.problem(row)]
	if SideRooms.end_in(SideRooms.door(MaybeYard.SHED_DOOR), MaybeShed.ID) != SideRooms.door(MaybeYard.SHED_DOOR)["ends"][0]:
		return "The shed is the outer end of the back door."
	if SideRooms.is_open_from(SideRooms.door(MaybeYard.GATE), "", GameState):
		return "The yard gate must stay shut from the farm."
	var targets: Array = area.targets().filter(func(target: Array) -> bool: return target[0] == "maybe_yard")
	return "" if targets.size() == MaybeYard.CELLS.size() else "%d spots to use." % targets.size()


func test_no_straight_wall_is_longer_than_five_cells() -> String:
	var area: WalkArea = WalkArea.get_area(MaybeYard.ID)
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var along: Vector2i = Vector2i(absi(side.y), absi(side.x))
		for y: int in area.height():
			for x: int in area.width():
				var run: int = 0
				var cell := Vector2i(x, y)
				while not area.is_solid(cell) and area.char_at(cell + side) == WalkArea.WALL:
					run += 1
					cell += along
				if run > 5:
					return "A wall of %d cells runs from %s." % [run, Vector2i(x, y)]
	return ""


func test_the_back_door_opens_in_a_shed_that_is_running() -> String:
	return await _held(func() -> String:
		_solve(["air_mail", "second_nose", "hiccuping_heater"])
		var scene: WalkAreaScene = _scene(MaybeShed.ID, MaybeYard.SHED_LAND)
		var click: Clickable = scene._side_door_clicks[MaybeYard.SHED_DOOR]
		var note := scene.find_child("ShutNote", true, false) as Node3D
		var leaf := scene.find_child("Leaf", true, false) as Node3D
		var shut: bool = not click.enabled and note.visible and is_zero_approx(leaf.rotation.y)
		scene._on_side_door(MaybeYard.SHED_DOOR)
		shut = shut and _swaps.is_empty()
		_solve(["air_mail", "second_nose", "hiccuping_heater", MaybeYard.OPENED_BY])
		var open: bool = click.enabled and not note.visible and not is_zero_approx(leaf.rotation.y)
		scene.walker.position = scene.area.cell_to_world(MaybeYard.SHED_CELL)
		scene.use_nearest()
		scene.free()
		if not shut:
			return "Before the cannon is solved the back door is drawn shut, and is shut."
		if not open or _swaps != [WalkAreaScene.SCENE_PATH] or WalkAreaScene.area_id != MaybeYard.ID or WalkAreaScene.arrive_cell != MaybeYard.DOOR_LAND:
			return "Solved: open %s, led to %s at %s." % [open, WalkAreaScene.area_id, WalkAreaScene.arrive_cell]
		return "")


## The paper is behind the writing all the way across, not only in the middle.
func test_the_shut_notes_writing_is_in_front_of_its_paper() -> String:
	return await _held(func() -> String:
		var scene: WalkAreaScene = _scene(MaybeShed.ID)
		var note := scene.find_child("ShutNote", true, false) as Node3D
		var words := note.find_children("*", "Label3D", true, false)[0] as Label3D
		var paper := note.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var form: TriangleMesh = paper.mesh.generate_triangle_mesh()
		var to_paper: Transform3D = paper.transform.affine_inverse() * words.transform
		var size: Vector2 = scene._hint.get_theme_font(&"font").get_multiline_string_size(words.text, HORIZONTAL_ALIGNMENT_CENTER, -1, words.font_size) * words.pixel_size
		scene.free()
		for across: int in range(-5, 6):
			for up: int in range(-2, 3):
				var at := Vector3(size.x * across * 0.1, size.y * up * 0.2, 0.0)
				var hit: Dictionary = form.intersect_ray(to_paper * (at + Vector3.BACK), to_paper.basis * Vector3.FORWARD)
				if hit.is_empty():
					return "The writing runs off the paper at %s." % at
				var front: float = (to_paper.affine_inverse() * (hit.position as Vector3)).z
				if front > -0.005:
					return "The paper is %.3f m in front of the writing at %s." % [front, at]
		return "")


func test_the_yards_own_doors_lead_out() -> String:
	return await _held(func() -> String:
		# Nobody is shut in, whatever the farm has solved.
		var scene: WalkAreaScene = _scene(MaybeYard.ID, MaybeYard.DOOR_CELL)
		scene.use_nearest()
		scene.free()
		if _swaps != [WalkAreaScene.SCENE_PATH] or WalkAreaScene.area_id != MaybeShed.ID or WalkAreaScene.arrive_cell != MaybeYard.SHED_LAND:
			return "Back to the shed led to %s at %s." % [WalkAreaScene.area_id, WalkAreaScene.arrive_cell]
		_swaps.clear()
		scene = _scene(MaybeYard.ID, MaybeYard.GATE_CELL)
		scene.use_nearest()
		scene.free()
		var got: Dictionary = SideRooms.take_arrival()
		return "" if _swaps == [SceneSwitcher.FARM_SCENE] and got.get("spot") == MaybeShed.gate_spot() else "The gate led to %s, %s." % [_swaps, got])


func test_every_spot_says_its_line() -> String:
	return await _held(func() -> String:
		var scene: WalkAreaScene = _scene(MaybeYard.ID)
		var problem: String = ""
		for spot: String in MaybeYard.CELLS:
			scene.walker.position = scene.area.cell_to_world(MaybeYard.CELLS[spot])
			scene.use_nearest()
			if scene._hint.text != MaybeYard.LINES[spot]:
				problem = "%s says '%s'." % [spot, scene._hint.text]
				break
		scene.free()
		return problem)


func test_a_walker_reaches_everything_in_the_yard() -> String:
	return await _held(func() -> String:
		var scene: WalkAreaScene = _scene(MaybeYard.ID)
		await _physics()
		var area: WalkArea = scene.area
		var from: Vector2 = _flat(area.cell_to_world(MaybeYard.DOOR_LAND))
		var slim: Dictionary = _flood(scene, from, WALKER_M)
		var broad: Dictionary = _flood(scene, from, 1.9)  # a way two cells wide, less a hair
		scene.free()
		var wants: Dictionary = MaybeYard.CELLS.duplicate()
		wants["the back door"] = MaybeYard.DOOR_CELL
		wants["the gate"] = MaybeYard.GATE_CELL
		for what: String in wants:
			if not _gets_to(slim, area.cell_to_world(wants[what]), 0.5):
				return "A walker can't get to %s." % what
		for what: String in ["cloud_oven", "dip_baths", "tea_tray", "the gate"]:
			if not _gets_to(broad, area.cell_to_world(wants[what]), WalkArea.REACH_M):
				return "The way to %s is less than two cells wide." % what
		# A floor cell nobody can get to from the door is a trap or a hole in the plan.
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				if area.char_at(cell) == WalkArea.FLOOR and not _gets_to(slim, area.cell_to_world(cell), 1.5):
					return "Cell %s is cut off." % cell
		return "")


func test_the_floor_has_three_heights() -> String:
	var root := Node3D.new()
	var area: WalkArea = WalkArea.get_area(MaybeYard.ID)
	CrawlGround.lay(root, area, StandardMaterial3D.new())
	var ground := (root.get_node("CrawlGround") as MeshInstance3D).mesh as ArrayMesh
	var corners: PackedVector3Array = ground.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	root.free()
	var heights: Dictionary = {}
	for corner: Vector3 in corners:
		var cell: Vector2i = area.world_to_cell(corner)
		# Inside its cell, so a wall beside it doesn't count.
		var off: Vector3 = (corner - area.cell_to_world(cell)).abs()
		if maxf(off.x, off.z) < 0.7 and (not area.is_solid(cell) or MaybeYard.TERRACE.has(cell)):
			heights[roundi(corner.y / 0.25)] = true
	return "" if heights.size() >= 3 else "The floor has %d heights: %s" % [heights.size(), heights.keys()]


## What of `node` stands in a walker's way, as drawn. Its solid is left out.
func _drawn(node: Node3D) -> AABB:
	var out := AABB()
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var form: Transform3D = Transform3D.IDENTITY
		var up: Node = part
		while up != node:
			form = (up as Node3D).transform * form
			up = up.get_parent()
		var box: AABB = form * part.mesh.get_aabb()
		if box.position.y < WAIST_M:
			out = box if out.size == Vector3.ZERO else out.merge(box)
	return out


func test_solids_match_what_is_drawn() -> String:
	var all: Array[Node3D] = [MaybeYardRoom.ledge(), MaybeYardProps.farm_gate()]
	for prop: Array in MaybeYardRoom.props():
		all.append(prop[0])
	var problem: String = ""
	var solids: int = 0
	for prop: Node3D in all:
		for body: Node in prop.find_children("Solid", "StaticBody3D", true, false) + ([prop.get_node("Solid")] if prop.has_node("Solid") else []):
			solids += 1
			var group := body.get_parent() as Node3D
			var form: Shape3D = (body.get_child(0) as CollisionShape3D).shape
			var wide := Vector2((form as BoxShape3D).size.x, (form as BoxShape3D).size.z) if form is BoxShape3D \
				else Vector2.ONE * (form as CylinderShape3D).radius * 2.0
			var drawn: AABB = _drawn(group)
			for miss: float in [drawn.position.x + wide.x * 0.5, drawn.end.x - wide.x * 0.5, drawn.position.z + wide.y * 0.5, drawn.end.z - wide.y * 0.5]:
				if absf(miss) > FIT_M:
					problem = "%s is drawn as %s, its solid is %s." % [group.name, drawn, wide]
	for prop: Node3D in all:
		prop.free()
	return problem if problem != "" or solids >= 11 else "Only %d solids." % solids


func test_the_shed_is_all_reached_with_every_machine_out() -> String:
	return await _held(func() -> String:
		_solve(CasesScript.ALL)
		var scene: WalkAreaScene = _scene(MaybeShed.ID)
		await _physics()
		var room := scene.find_child("MaybeRoom", true, false) as MaybeRoom
		var machines: Array[Node3D] = [room._chute, room._robot, room._heater, room._cannon, room._noon_door, room._duel_scale, room._choir]
		var feet: Array[Rect2] = []
		for machine: Node3D in machines:
			var foot := Rect2()
			for part: MeshInstance3D in machine.find_children("*", "MeshInstance3D", true, false):
				var box: AABB = part.global_transform * part.get_aabb()
				var flat := Rect2(_flat(box.position), _flat(box.size))
				foot = flat if foot.size == Vector2.ZERO else foot.merge(flat)
			feet.append(foot)
		var out: bool = machines.all(func(machine: Node3D) -> bool: return machine.visible)
		var area: WalkArea = scene.area
		var seen: Dictionary = _flood(scene, _flat(area.cell_to_world(area.spawn_cell)), WALKER_M, feet)
		var places: Array[Vector3] = []
		for machine: Node3D in machines:
			places.append(machine.global_position)
		scene.free()
		if not out:
			return "Every machine should stand out."
		if not _gets_to(seen, area.cell_to_world(MaybeYard.SHED_LAND), 0.5):
			return "The back door is not reached."
		for station: String in MaybeRoom.CELLS:
			if not _gets_to(seen, area.cell_to_world(MaybeRoom.CELLS[station]), WalkArea.REACH_M):
				return "%s is not reached." % station
		for at: int in places.size():
			if not _gets_to(seen, places[at], WalkArea.REACH_M):
				return "Machine %d is not reached." % at
		return "")


func test_the_older_cases_and_the_ending_run_with_the_yard_shut_and_open() -> String:
	var cases: RefCounted = CasesScript.new()
	for choice: Dictionary in MaybeCase.ending().choices:
		var problem: String = cases._with_farm(func(farm: Node, _commands: Node) -> String:
			for id: String in CasesScript.ALL:
				var why: String = cases._solve(farm, id)
				var open: bool = CasesScript.ALL.find(id) >= CasesScript.ALL.find(MaybeYard.OPENED_BY)
				if why != "" or MaybeYard.is_open(farm) != open:
					return "%s: '%s', yard open %s" % [id, why, MaybeYard.is_open(farm)]
			var signed: String = farm.maybe_sign_out(choice.id)
			return signed if signed != "" or farm.maybe_ending == choice.id else "The ending did not hold.")
		if problem != "":
			return problem
	return ""


func test_the_gate_lets_out_beside_a_parked_rover() -> String:
	var spot: Vector2 = _flat(MaybeShed.gate_spot())
	var pad := Vector2(MaybeShed.PARK_PAD_SIZE.x, MaybeShed.PARK_PAD_SIZE.z) * 0.5
	# The rover's own box, turned any way, wherever it still touches the pad: that is parked.
	var on_pad := PackedVector2Array([-pad, Vector2(pad.x, -pad.y), pad, Vector2(-pad.x, pad.y)])
	for turn: int in 24:
		for x: int in range(-16, 17):
			for z: int in range(-16, 17):
				var from_pad := Vector2(x, z) * 0.25
				var middle: Vector2 = MaybeShed.PARK_AT + from_pad
				var body := PackedVector2Array()
				for corner: Vector2 in [Vector2(-0.8, -1.2), Vector2(0.8, -1.2), Vector2(0.8, 1.2), Vector2(-0.8, 1.2)]:
					body.append(from_pad + corner.rotated(-TAU * turn / 24.0))
				if Geometry2D.intersect_polygons(on_pad, body).is_empty():
					continue
				var off: Vector2 = (spot - middle).rotated(TAU * turn / 24.0).abs() - Vector2(0.8, 1.2)
				if off.max(Vector2.ZERO).length() < WALKER_M:
					return "A rover at %s stands on the gate's spot." % middle
	var shed: Rect2 = MaybeShed.footprint()
	if not shed.has_point(spot) or not shed.encloses(Rect2(MaybeShed.GATE_AT - Vector2(1.2, 0.15), Vector2(2.4, 0.3))):
		return "The gate must stand inside the shed's own ground."
	if absf(spot.y - MaybeShed.GATE_AT.y) < 0.15 + WALKER_M:
		return "People come out inside the gate."
	return await _held(func() -> String:
		var parked := Transform3D(Basis.IDENTITY, Vector3(MaybeShed.PARK_AT.x, Terrain.height(MaybeShed.PARK_AT, {}, true) + 0.5, MaybeShed.PARK_AT.y))
		WalkAreaScene.begin(MaybeShed.ID, parked)
		SideRooms.set_arrival(MaybeYard.GATE)
		var farm: Node = FarmScene.instantiate()
		_tree().root.add_child(farm)
		await _physics()
		var me: String = GameState.local_player_id
		var at: Vector3 = CoopWalkers.spot(CoopWalkers.out[me]) if CoopWalkers.out.has(me) else Vector3.INF
		var rover: Vector3 = farm._rover.global_position
		var gate := farm.find_child("YardGate", true, false) as Node3D
		var gate_at: Vector3 = gate.global_position if gate != null else Vector3.INF
		var ask := PhysicsShapeQueryParameters3D.new()
		var form := CylinderShape3D.new()
		form.radius = WALKER_M
		form.height = 1.0
		ask.shape = form
		ask.transform = Transform3D(Basis.IDENTITY, MaybeShed.gate_spot() + Vector3.UP)
		ask.collide_with_areas = false
		var space: PhysicsDirectSpaceState3D = (farm._rover as Node3D).get_world_3d().direct_space_state
		var hits: Array = space.intersect_shape(ask).map(func(hit: Dictionary) -> String: return str(hit["collider"]))
		ask.transform.origin = Vector3(MaybeShed.GATE_AT.x, MaybeShed.gate_spot().y + 1.0, MaybeShed.GATE_AT.y)
		var gate_stops: bool = not space.intersect_shape(ask).is_empty()
		farm.free()
		if gate_at.distance_to(Vector3(MaybeShed.GATE_AT.x, Terrain.height(MaybeShed.GATE_AT, {}, true), MaybeShed.GATE_AT.y)) > 0.05:
			return "The gate stands at %s." % gate_at
		if not gate_stops:
			return "A walker goes straight through the gate."
		if _flat(at).distance_to(spot) > 0.1:
			return "The player stands at %s." % at
		if _flat(rover).distance_to(MaybeShed.PARK_AT) > 0.2:
			return "The rover moved to %s." % rover
		return "" if hits.is_empty() else "On the gate's spot: %s" % [hits])


func _load_us(id: String) -> int:
	CrawlGround._laid.clear()
	var from: int = Time.get_ticks_usec()
	var scene: WalkAreaScene = _scene(id)
	var took: int = Time.get_ticks_usec() - from
	scene.free()
	return took


func test_the_yard_costs_no_more_than_it_may() -> String:
	return await _held(func() -> String:
		var scene: WalkAreaScene = _scene(MaybeYard.ID)
		var faces: int = 0
		for part: MeshInstance3D in scene._root.find_children("*", "MeshInstance3D", true, false):
			faces += part.mesh.get_faces().size() / 3
		var lights: Array[Node] = scene.find_child("MaybeYardRoom", true, false).find_children("*", "Light3D", true, false)
		var shadows: int = lights.filter(func(light: Light3D) -> bool: return light.shadow_enabled).size()
		scene.free()
		if faces > 60000 or lights.size() > 4 or shadows > 1:
			return "%d triangles, %d lights, %d with shadows." % [faces, lights.size(), shadows]
		var yard: int = 1 << 60
		var cave: int = 1 << 60
		for turn: int in 5:
			cave = mini(cave, _load_us(SingingCave.ID))
			yard = mini(yard, _load_us(MaybeYard.ID))
		print("Test Yard: %d triangles, loads in %.1f ms (singing cave %.1f ms)" % [faces, yard / 1000.0, cave / 1000.0])
		return "" if yard <= cave else "The yard loads in %d us, the singing cave in %d us." % [yard, cave])


func test_every_string_fits() -> String:
	return await _held(func() -> String:
		var scene: WalkAreaScene = _scene(MaybeYard.ID)
		var font: Font = scene._hint.get_theme_font(&"font")
		var size: int = scene._hint.get_theme_font_size(&"font_size")
		var lines: Array = MaybeYard.LINES.values()
		for spot: String in MaybeYard.CELLS:
			lines.append(scene._interactions["maybe_yard:" + spot][1].hint)
		for click: Clickable in scene._side_door_clicks.values():
			lines.append(click.hint)
		var signs: Array = []  # [text, letter size, width of its board]
		for row: Array in [["BackDoor", 1.0], ["Gate", 1.7], ["plan_umbrella", 1.44], ["plan_ladder", 1.44], ["plan_silence", 1.44], ["Gears", 1.1]]:
			for label: Label3D in scene.find_child(row[0], true, false).find_children("*", "Label3D", true, false):
				signs.append([label.text, label.pixel_size, row[1]])
		scene.free()
		signs.append_array([[MaybeYard.SHUT_NOTE, 0.0026, 1.16], [MaybeYard.FARM_SIGN, 0.0026, 1.8]])
		for line: String in lines:
			for scale: float in [1.0, 1.25]:
				if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > 1600.0 / scale - 32.0:
					return "'%s' is too wide at text size %s." % [line, scale]
		for sign: Array in signs:
			if font.get_multiline_string_size(sign[0], HORIZONTAL_ALIGNMENT_CENTER, -1, 64).x * float(sign[1]) > float(sign[2]):
				return "'%s' runs off its board." % sign[0]
		for text: String in lines + signs.map(func(sign: Array) -> String: return sign[0]):
			for code: int in text.length():
				var letter: int = text.unicode_at(code)
				if letter >= 0x2190 and letter <= 0x21FF or text.contains("->") or text.contains("PLACEHOLDER"):
					return "'%s' has an arrow or a mark in it." % text
		return "")


func test_the_camera_sees_the_player_all_over_the_yard() -> String:
	return await _held(func() -> String:
		var scene: WalkAreaScene = _scene(MaybeYard.ID)
		var area: WalkArea = scene.area
		var to_camera: Vector3 = scene.camera.global_transform.basis.z
		var parts: Array = []  # [name, where, its triangles, always in the way of every cell?]
		for part: MeshInstance3D in scene._root.find_children("*", "MeshInstance3D", true, false):
			var holder: String = str(part.get_parent().name)
			# The roof's shade only casts a shadow; nobody sees the sheet itself.
			if holder == "Steam" or part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or not part.is_visible_in_tree():
				continue
			var form: TriangleMesh = part.mesh.generate_triangle_mesh()
			if form != null:
				parts.append(["%s/%s" % [holder, part.name], part.global_transform.affine_inverse(), form, holder == "Roof" or part.name == "CrawlGround"])
		scene.free()
		var spots: Array = MaybeYard.CELLS.values() + [MaybeYard.DOOR_CELL, MaybeYard.DOOR_LAND, MaybeYard.GATE_CELL, MaybeYard.GATE_LAND]
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				if area.char_at(cell) != WalkArea.FLOOR:
					continue
				for up: float in [0.9, 1.5]:
					var eye: Vector3 = area.cell_to_world(cell) + Vector3.UP * up
					for part: Array in parts:
						var there: Transform3D = part[1]
						if (part[3] or cell in spots) and not (part[2] as TriangleMesh).intersect_ray(there * eye, (there.basis * to_camera).normalized()).is_empty():
							return "%s hides a player at %s." % [part[0], cell]
		return "")

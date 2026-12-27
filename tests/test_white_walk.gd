extends RefCounted

const Cupboard: GDScript = preload("res://tests/test_airing_cupboard.gd")
const ROOMS: Array[String] = [WhiteWalk.ID, RelayHut.ID]
var tools: Cupboard = Cupboard.new()


func test_real_distances_and_doors() -> String:
	var area: WalkArea = WalkArea.get_area(WhiteWalk.ID)
	var total: float = 0
	for i: int in 3:
		var a: Vector3 = area.cell_to_world(WhiteWalk.ROUTE[i])
		var b: Vector3 = area.cell_to_world(WhiteWalk.ROUTE[i + 1])
		var bearing: float = OrePocket.bearing_deg(Vector2(a.x, a.z), Vector2(b.x, b.z))
		if a.distance_to(b) != 30 or not is_equal_approx(bearing, [180.0, 90.0, 0.0][i]):
			return "Leg %d measures %s meters at %s degrees" % [i + 1, a.distance_to(b), bearing]
		total += a.distance_to(b)
	if total != 90:
		return "Wrong length"
	for id: String in ROOMS:
		area = WalkArea.get_area(id)
		var walk: bool = id == WhiteWalk.ID
		if Vector2i(area.width(), area.height()) != (Vector2i(19, 19) if walk else Vector2i(7, 5)) or not area.no_hatch or area.problem() != "":
			return "Bad plan " + id
		if PlaceSounds.AREA_AIRS[id] != (&"snow" if walk else &"hum") or SideRooms.doors_of(id).size() != (2 if walk else 1):
			return "Wrong sound or door count"
		for entry: Dictionary in SideRooms.doors_of(id):
			var end: Dictionary = SideRooms.end_in(entry, id)
			if SideRooms.problem(entry) != "" or not SideRooms.is_open_from(entry, id, GameState) or area.char_at(end.cell) != ".":
				return "Bad door " + entry.id
	return ""


func _batch(id: String, visits: int) -> int:
	var start: int = Time.get_ticks_usec()
	for i: int in visits:
		tools._visit(id).free()
	return (Time.get_ticks_usec() - start) / visits


func test_cost_and_walks() -> String:
	var held: String = WalkAreaScene.area_id
	var arrival: Vector2i = WalkAreaScene.arrive_cell
	var saved: Dictionary = AiringCupboardProps._made.duplicate()
	var kit: Dictionary = RoundKit._made.duplicate()
	var ground: Dictionary = CrawlGround._laid.duplicate()
	AiringCupboardProps._made.clear()
	CrawlGround._laid.clear()
	RoundKit._made.clear()
	var order: Array[String] = [SingingCave.ID, WhiteWalk.ID, RelayHut.ID]
	var poses: Array[Dictionary] = [CoopWalkers.out, CoopWalkers.in_zone, CoopWalkers.in_area, CoopWalkers._area_at,
		CoopWalkers._side_passes, CoopWalkers._side_ready, CoopWalkers._side_left, CoopWalkers._side_refused]
	var current: Array[Dictionary] = poses.duplicate(true)
	var cold: Dictionary = {}
	var warm: Dictionary = {}
	for id: String in order:
		warm[id] = 0
		cold[id] = _batch(id, 1)
	# One visit each is down to luck on a busy PC, and the White Walk is only about 3% quicker than the cave:
	# the best of twelve, taken in turns, all under the same limit.
	for again: int in 11:
		order.reverse()
		for id: String in order:
			AiringCupboardProps._made.clear()
			CrawlGround._laid.clear()
			RoundKit._made.clear()
			cold[id] = mini(cold[id], _batch(id, 1))
	print("First visits in microseconds ", cold)
	for batch: int in 4:
		order.reverse()
		for id: String in order:
			warm[id] += _batch(id, 4) / 4.0
	print("Warm visits in microseconds ", warm)
	var why: String = ""
	var device: Controls.Device = Controls.last_device
	var pad: bool = Controls.pad_present_override
	Controls.pad_present_override = true
	# The best of twelve first visits still swings by about a tenth on a busy PC.
	for id: String in ROOMS:
		if warm[id] > warm[SingingCave.ID] or cold[id] > cold[SingingCave.ID] * 1.15:
			why += id + " slower than the singing cave. "
		for input: Controls.Device in [Controls.Device.KEY, Controls.Device.PAD]:
			Controls.last_device = input
			var scene: WalkAreaScene = tools._visit(id)
			scene.walker.set_physics_process(false)
			await (Engine.get_main_loop() as SceneTree).physics_frame
			why += tools._cost(scene, 60000, 3) + _walk(scene)
			scene.free()
	Controls.last_device = device
	Controls.pad_present_override = pad
	WalkAreaScene.area_id = held
	WalkAreaScene.arrive_cell = arrival
	AiringCupboardProps._made.assign(saved)
	CrawlGround._laid.assign(ground)
	RoundKit._made.assign(kit)
	for i: int in poses.size():
		poses[i].assign(current[i])
	return why


func _walk(scene: WalkAreaScene) -> String:
	var area: WalkArea = scene.area
	var body: PhobosWalker = scene.walker
	var todo: Array[Vector2i] = [area.spawn_cell]
	var reached: Dictionary = {area.spawn_cell: true}
	while todo:
		var cell: Vector2i = todo.pop_back()
		var a: Vector3 = area.cell_to_world(cell) + Vector3.UP * 0.03
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT]:
			var next: Vector2i = cell + step
			if reached.has(next) or area.is_solid(next):
				continue
			var b: Vector3 = area.cell_to_world(next) + Vector3.UP * 0.03
			if _clear(body, a, b):
				reached[next] = true
				todo.append(next)
	var spots: Array = area.targets()
	for entry: Dictionary in SideRooms.doors_of(area.id):
		var end: Dictionary = SideRooms.end_in(entry, area.id)
		if not reached.has(end.land):
			return "Blocked landing " + entry.id
		spots.append(["door", entry.id, end.cell])
	for row: Array in spots:
		body.position = area.cell_to_world(row[2])
		var key: String = row[0] + ":" + row[1]
		var click: Clickable = scene._interactions[key][1]
		if not reached.has(row[2]) or scene.nearest_target().get("hint") != click.hint or not click.hint.contains(Controls.prompt(&"interact")):
			return "Blocked or wrong prompt %s, reached %s, hint %s" % [key, reached.has(row[2]), scene.nearest_target().get("hint")]
		var head: Vector3 = body.position + Vector3.UP * 1.45
		var eye: Vector3 = head + scene.camera.global_basis.z * 30
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		if _under_mouse(space, click.global_position + scene.camera.global_basis.z * 30, click.global_position) != click:
			return "Wrong click area " + key
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(head, body.position + Vector3.DOWN, 1))
		if hit.is_empty() or absf(hit.position.y) > 0.05:
			return "Feet off ground " + key
		for part: MeshInstance3D in scene._root.find_children("*", "MeshInstance3D", true, false):
			var faces := TriangleMesh.new()
			faces.create_from_faces(part.mesh.get_faces())
			if faces.intersect_segment(part.to_local(head), part.to_local(eye)):
				return "Camera blocked by %s at %s" % [part.name, key]
		if row[0] != "door":
			click.clicked.emit()
			if scene._hint.text != WhiteWalk.line(row[1]):
				return "Wrong click " + key
			scene.use_nearest()
			if scene._hint.text != WhiteWalk.line(row[1]) or scene._hint.get_line_count() > 2:
				return "Wrong use " + key
	var missed: String = _clicks(scene)
	if missed:
		return missed
	if area.id == RelayHut.ID:
		for name: String in ["Bunk", "Notebook", "Stove", "Fan", "Dish", "Heater", "Lever", "RelayDoor", "GiftShelf", "RoundTable"]:
			var part := scene.find_child(name, true, false) as MeshInstance3D
			if not part or (name in ["Bunk", "Notebook", "Stove"] and part.mesh.get_aabb().get_center().x >= 0) or (name in ["Dish", "RelayDoor", "Lever"] and part.mesh.get_aabb().get_center().x <= 0):
				return "Wrong side " + name
		return ""
	for i: int in 4:
		var at: Vector3 = area.cell_to_world(WhiteWalk.ROUTE[i])
		var light := scene.find_child("Lantern%d" % i, true, false) as Node3D
		if not light or light.position.distance_to(at) > 3:
			return "Missing lantern"
		if i and not _clear(body, area.cell_to_world(WhiteWalk.ROUTE[i - 1]) + Vector3.UP * 0.03, at + Vector3.UP * 0.03):
			return "Blocked straight leg %d" % i
	var start_at: Vector3 = area.cell_to_world(WhiteWalk.ROUTE[0]) + Vector3.UP * 0.03
	var hut_at: Vector3 = area.cell_to_world(WhiteWalk.ROUTE[3]) + Vector3.UP * 0.03
	if _clear(body, start_at, hut_at):
		return "Walked straight from the post to the hut"
	for side: float in [-1.0, 1.0]:
		for z: int in range(-16, 14):
			var outer := Vector3(side * 14, 0.03, z)
			var inner := Vector3(side * 10, 0.03, z)
			if _clear(body, outer, inner):
				return "Shortcut through the bank at %s" % outer
			for slant: float in [-0.7, 0.0, 0.7]:
				body.position = outer
				body.velocity = Vector3.ZERO
				for step: int in 100:
					body.walk(Vector3(-side, 0, slant).normalized(), 1.0 / 60.0)
					# Past the turn the bank ends, and around it is the way through.
					if body.position.z >= WhiteWalk.TURN_Z:
						break
					if body.position.x * side < 11.5 or body.position.y > 1.0:
						return "Climbed the bank from %s to %s" % [outer, body.position]
	# Take the inside path from the first turn, then walk it backwards.
	var papers: Vector3 = area.cell_to_world(WhiteWalk.CELLS.snowman) + Vector3.UP * 0.03
	var turn: Vector3 = area.cell_to_world(WhiteWalk.ROUTE[1]) + Vector3.UP * 0.03
	var inside := Vector3(-10, turn.y, turn.z)
	var gap := Vector3(-10, turn.y, papers.z)
	if not _clear(body, turn, inside) or not _clear(body, inside, gap) or not _clear(body, gap, papers):
		return "Blocked path to the snowman or back"
	var rope := scene.find_child("ReturnRope", true, false) as MeshInstance3D
	if not rope or not is_equal_approx(rope.get_meta("length_m"), 86.0):
		return "Wrong rope"
	var start: Vector3 = area.cell_to_world(WhiteWalk.ROUTE[0])
	var end: float = INF
	for p: Vector3 in rope.mesh.get_faces():
		if p.x < start.x and p.z < end:
			end = p.z
	if absf(end - start.z - 4) > 0.1:
		return "Rope does not stop short of the post"
	return _snow(scene)


## What a mouse click there reaches: like the game, it looks at every layer and passes through what can't be picked.
func _under_mouse(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Object:
	var ray := PhysicsRayQueryParameters3D.create(from, to)
	ray.collide_with_areas = true
	var passed: Array[RID] = []
	while true:
		ray.exclude = passed
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty() or hit.collider.input_ray_pickable:
			return hit.get("collider")
		passed.append(hit.rid)
	return null


## Every spot of a drawn thing that the camera sees must take that thing's click.
func _clicks(scene: WalkAreaScene) -> String:
	var toward: Vector3 = scene.camera.global_basis.z
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var drawn: Dictionary[MeshInstance3D, TriangleMesh] = {}
	for part: MeshInstance3D in scene._root.find_children("*", "MeshInstance3D", true, false):
		drawn[part] = TriangleMesh.new()
		drawn[part].create_from_faces(part.mesh.get_faces())
	var things: int = 0
	for name: String in WhiteWalk.DRAWN:
		var thing := scene._root.find_child(name, true, false) as MeshInstance3D
		if not thing:
			continue
		things += 1
		var click: Clickable = scene._interactions[WhiteWalk.DRAWN[name]][1]
		var faces: PackedVector3Array = thing.mesh.get_faces()
		var seen: int = 0
		@warning_ignore("integer_division")
		for i: int in range(0, faces.size(), 3 * maxi(1, faces.size() / 600)):
			var at: Vector3 = thing.to_global((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0)
			if drawn.keys().any(func(part: MeshInstance3D) -> bool:
				return not drawn[part].intersect_segment(part.to_local(at + toward * 0.02), part.to_local(at + toward * 30)).is_empty()):
				continue
			seen += 1
			var got: Object = _under_mouse(space, at + toward * 30, at - toward)
			if got != click:
				return "A click on %s at %s reaches %s" % [name, at, got]
		if seen < 10:
			return "Too little of %s in sight: %d" % [name, seen]
	return "" if things == (6 if scene.area.id == WhiteWalk.ID else 4) else "Only %d things to click" % things


func _clear(body: PhobosWalker, a: Vector3, b: Vector3) -> bool:
	return not body.test_move(Transform3D(Basis.IDENTITY, a), b - a) and not body.test_move(Transform3D(Basis.IDENTITY, b), a - b)


func _snow(scene: WalkAreaScene) -> String:
	var snow := scene.find_child("CrawlGroundSastrugi", true, false) as MeshInstance3D
	if not snow:
		return "No drifts"
	var faces := TriangleMesh.new()
	faces.create_from_faces(snow.mesh.get_faces())
	for x: int in [-8, 0, 8]:
		var last: float = 0
		var slopes := Vector2.ZERO
		var high: int = 0
		for z: int in range(-40, 49):
			var point := Vector3(x, 4, z * 0.25)
			var hit: Dictionary = faces.intersect_ray(point, Vector3.DOWN)
			var solid: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 5, 1))
			if hit.is_empty() or solid.is_empty() or absf(hit.position.y - solid.position.y) > 0.04:
				return "Unsupported snow at %s" % point
			var y: float = hit.position.y
			if y > 0.25:
				high += 1
			if z > -40:
				slopes = slopes.max(Vector2(y - last, last - y))
			last = y
		if high < 8 or slopes.x < 0.025 or slopes.y < 0.05 or absf(slopes.x - slopes.y) < 0.005:
			return "Flat or symmetric ridge %d %s" % [x, slopes]
	return ""

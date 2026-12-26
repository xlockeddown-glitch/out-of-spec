extends RefCounted

const G := LowerGallery
const Finds := preload("res://tests/test_room_finds.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const POOL: String = "gallery_pool"
const CELL := Vector2i(13, 9)


func test_clear_floor_and_routes_even_around_the_pool() -> String:
	var hall: WalkArea = WalkArea.get_area(G.ID)
	if hall.fishing_spots != [{"id": POOL, "cell": CELL}] or Fishing.spot_for_area(G.ID) != POOL:
		return "Expected one Listening pool."
	var keep_clear: Array[Vector2i] = [G.UP, G.OUT, G.RADIO]
	keep_clear.append_array(G.CELLS.values())
	keep_clear.append_array(Meetings.ROOMS.gallery_goat.cells)
	for other: Vector2i in keep_clear:
		if CELL.distance_to(other) < 2.0:
			return "Too close to %s." % other
	for node: Dictionary in hall.nodes:
		if CELL.distance_to(node.cell) * WalkArea.CELL_M <= 2 * WalkArea.REACH_M:
			return "Overlaps " + node.id
	# Check all floor even if walkers go around the water and the pits.
	var dry := Finds.Occupied.new(hall)
	var seen: Dictionary = dry.reachable(hall.spawn_cell)
	if not seen.erase(CELL):
		return "Cannot reach the water."
	dry.closed.append(CELL)
	if dry.reachable(hall.spawn_cell) != seen:
		return "The pool cuts off a route."
	for y: int in hall.height():
		for x: int in hall.width():
			var cell := Vector2i(x, y)
			if CELL.distance_to(cell) < 2 and hall.char_at(cell) != WalkArea.FLOOR:
				return "The pool needs clear floor on every side."
			if cell != CELL and hall.char_at(cell) == WalkArea.FLOOR and not seen.has(cell):
				return "Unreachable floor at %s." % cell
	return ""


func test_gallery_cast_prompt_and_camera() -> String:
	var yard := Yard.new()
	return await yard._held(func() -> String:
		var hall: WalkAreaScene = yard._scene(G.ID, CELL)
		await yard._physics()
		var problem: String = _check_prompt(hall)
		hall.free()
		return problem)


func _check_prompt(hall: WalkAreaScene) -> String:
	var at: Vector3 = hall.area.cell_to_world(CELL)
	var ray := PhysicsRayQueryParameters3D.create(at + hall.camera.global_basis.z * 40, at, 8)
	ray.collide_with_areas = true
	var target: Array = hall._interactions["fish:" + POOL]
	if hall.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != target[1]:
		return "The camera cannot pick the water."
	for offset: float in [-0.01, 0.01]:
		hall.walker.position = at + Vector3.LEFT * (WalkArea.REACH_M + offset)
		if (hall.nearest_target().get("call") == target[0]) != (offset < 0):
			return "Wrong prompt at the edge of reach."
	# Stand closer to the water while the goat is still in reach.
	var view: WalkAreaScene.CaveMeeting = hall.cave_meeting
	view.meeting = {"id": "gallery_goat", "kind": "gallery_goat"}
	view.position = hall.area.cell_to_world(Meetings.ROOMS.gallery_goat.cells[0])
	view.set_process(true)
	hall.walker.position = at.lerp(view.position, 0.45)
	if view.target().is_empty() or hall.nearest_target() != view.target():
		return "Fishing took the goat's prompt."
	return ""

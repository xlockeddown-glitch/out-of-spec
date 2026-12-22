extends RefCounted
## The dome's props stand apart: no prop's click box lies inside another's, so each can be seen, clicked
## and picked with a gamepad. And the fish tank, which once stood inside the kitchen counter, has a place
## of its own with room to walk round.

const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
## A box this much inside another prop's is covered by it. Boxes may touch: the mug ring lies on the bench.
const COVERED: float = 0.5
## The room to walk round the fish tank, in metres, and what counts as standing on the floor.
const ROOM_M: float = 0.6
const LOW_M: float = 0.3


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `check` with the dome open and settled.
func _in_dome(check: Callable) -> String:
	var dome: Node = DOME.instantiate()
	_tree().root.add_child(dome)
	for i: int in 3:
		await _tree().process_frame
	var problem: String = await check.call(dome)
	_tree().root.remove_child(dome)
	dome.free()
	Clickable.hovered = null
	return problem


## Every box to click but the people's, seen now or not (a spider that isn't bought yet has its place):
## [clickable, box in the room].
func _boxes(dome: Node) -> Array[Array]:
	var out: Array[Array] = []
	for node: Node in dome.find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		var click := shape.get_parent() as Clickable
		if click != null and not click.is_in_group(NpcView.CLICK_GROUP) and shape.shape is BoxShape3D:
			var size: Vector3 = (shape.shape as BoxShape3D).size
			out.append([click, shape.global_transform * AABB(-size / 2.0, size)])
	return out


## "" or each of `boxes` that lies inside another prop's.
func _covered(boxes: Array[Array]) -> String:
	var out: Array[String] = []
	for one: Array in boxes:
		for other: Array in boxes:
			if one[0] == other[0]:
				continue
			var share: float = (one[1] as AABB).intersection(other[1]).get_volume() / (one[1] as AABB).get_volume()
			if share > COVERED:
				out.append("%s (%s) lies %d %% inside %s (%s)." % [(one[0] as Node).name, one[0].verb, roundi(share * 100.0),
					(other[0] as Node).name, other[0].verb])
	return "\n".join(out)


func test_no_prop_lies_inside_another() -> String:
	return await _in_dome(func(dome: Node) -> String:
		var boxes: Array[Array] = _boxes(dome)
		return _covered(boxes) if boxes.size() > 30 else "The dome should have its props to click, got %d." % boxes.size())


func test_the_fish_tank_has_room_all_round() -> String:
	return await _in_dome(func(dome: Node) -> String:
		var tank: AABB = AABB()
		var others: Dictionary = {}
		for row: Array in _boxes(dome):
			if (row[0] as Node).name == &"FishTankClick":
				tank = row[1]
			elif (row[1] as AABB).position.y < LOW_M:
				others["%s (%s)" % [row[0].name, row[0].verb]] = row[1]
		for node: Node in dome.find_children("*", "CSGBox3D", true, false):  # the stands and benches
			var box: AABB = (node as CSGBox3D).global_transform * (node as CSGBox3D).get_aabb()
			if box.position.y < LOW_M and box.end.y > LOW_M:
				others[str(dome.get_path_to(node))] = box
		if not tank.has_volume() or others.size() < 20:
			return "The dome should have a fish tank and its furniture, got %s and %d." % [tank, others.size()]
		for name: String in others:
			var box: AABB = others[name]
			var gap := Vector2(maxf(box.position.x - tank.end.x, tank.position.x - box.end.x), maxf(box.position.z - tank.end.z, tank.position.z - box.end.z))
			if gap.max(Vector2.ZERO).length() < ROOM_M:
				return "%s is %.2f m from the fish tank." % [name, gap.max(Vector2.ZERO).length()]
		return "")


func test_a_mouse_click_on_the_fish_tank_fishes() -> String:
	return await _in_dome(func(dome: Node) -> String:
		await _tree().physics_frame
		await _tree().physics_frame
		var click := dome.get_node("FishTank/FishTankClick") as Clickable
		var camera := dome.get_node("Camera3D") as Camera3D
		var middle: Vector3 = (click.get_child(0) as Node3D).global_position
		var on_screen: Vector2 = camera.unproject_position(middle)
		if not Rect2(Vector2.ZERO, camera.get_viewport().get_visible_rect().size).has_point(on_screen):
			return "The middle of the tank should be on the screen, it is at %s." % on_screen
		var ray := PhysicsRayQueryParameters3D.create(camera.project_ray_origin(on_screen),
			camera.project_ray_origin(on_screen) + camera.project_ray_normal(on_screen) * 50.0, 8)
		ray.collide_with_areas = true
		ray.collide_with_bodies = false
		var hit: Dictionary = (dome as Node3D).get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.get("collider") != click:
			return "A click on the tank should reach it, it reaches %s." % [hit.get("collider")]
		return "")


func test_the_gamepad_finds_its_way_to_the_fish_tank() -> String:
	return await _in_dome(func(dome: Node) -> String:
		var pointer := dome.get_node("DomePadPointer") as DomePadPointer
		var tank := dome.get_node("FishTank/FishTankClick") as Clickable
		var seen: Array[Clickable] = [dome.get_node("%AirlockClick")]
		for from: Clickable in seen:  # grows as it goes
			for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				pointer.set_selection(from)
				pointer.step(way)
				if not pointer.selected in seen:
					seen.append(pointer.selected)
		if not tank in seen:
			return "The D-pad should reach the fish tank from the airlock, it reaches %d props." % seen.size()
		pointer.set_selection(tank)
		pointer.step(Vector2.UP)
		return "" if pointer.selected != tank else "The D-pad should leave the tank again.")

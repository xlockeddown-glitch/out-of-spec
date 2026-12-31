extends RefCounted

const TownTest := preload("res://tests/test_hullabaloo_town.gd")
const Rooms := preload("res://tests/test_moon_rooms.gd")
const Zip := preload("res://scripts/world/zip_line.gd")
const ID: String = Zip.Tall.ID
const MOON: String = Shuttle.HULLABALOO

func _open(hub: HullabalooHub, pick: String = "paint") -> void:
	hub.walker.position = HullabalooTown.spot(Footnotes.LAUNCH)
	GameState.side_state[ID].merge({"stage": "chosen", "pick": pick}, true)
	GameState.side_changed.emit()

func test_host_takes_every_pose() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var net := Rooms.new()
		var host: Node = net._three(MOON)[0]
		for fps: int in [60, 20, 5]:
			_open(hub)
			var issue: String = _ride(hub, host, fps)
			if issue != "":
				return net._end_with(issue)
		return net._end_with(""))

func _ride(hub: HullabalooHub, host: Node, fps: int) -> String:
	host.on_moon.clear()
	hub.zip_line.start()
	var previous: Vector3 = hub.walker.position
	var poses: Array[Vector3] = [previous]
	var high: float = 0.0
	for i: int in 1000:
		if not hub.zip_line.riding:
			break
		hub.zip_line._physics_process(1.0 / fps)
		var p: Vector3 = hub.walker.model.global_position
		if previous.distance_to(p) > 0.5001 or p.y > 6.5 or p.y < 0:
			return "Unsafe step at %s." % p
		high = maxf(high, p.y)
		poses.append(p)
		previous = p
	# Two riders a second apart share the same wire and have separate budgets.
	for tick: int in poses.size() + fps:
		for who: String in [Rooms.GUEST, Rooms.THIRD]:
			var index: int = tick if who == Rooms.GUEST else tick - fps
			if index < 0 or index >= poses.size():
				continue
			var p: Vector3 = poses[index]
			var now: int = 10000 + roundi(tick * 1000.0 / fps)
			host._moon_walked(who, [p.x, p.y, p.z, 0.0, 0.0, CoopWalkers.moon_tag(MOON)], now)
			if host.session._noted_at.has(who) or host.on_moon.get(who, {}).get("at") != now or CoopWalkers.spot(host.on_moon[who].pose) != p:
				return "Host refused %s at %s at %d fps." % [who, p, fps]
	var seconds: float = (poses.size() - 1.0) / fps
	if fps >= 20 and (seconds < 5 or seconds > 6):
		return "Ride took %.2f s." % seconds
	if high < 1.0 or not previous.is_equal_approx(HullabalooTown.spot(Footnotes.LANDING)) or not _grounded(hub):
		return "Missed the landing."
	hub.zip_line.start()
	return "Rode backwards." if hub.zip_line.riding else ""

func _grounded(hub: HullabalooHub) -> bool:
	var p: Vector3 = hub.walker.position
	var flat := Vector2(p.x, p.z)
	return not hub.zip_line.riding and not hub._busy and hub.walker.is_physics_processing() and p.y == 0 \
			and flat.is_equal_approx(HullabalooTown.hold(flat))

func test_lock_and_interruptions() -> String:
	for reason: String in ["home", "panel", "pause", "focus", "exit"]:
		var problem: String = await TownTest.new()._on(_interrupt.bind(reason))
		if problem != "":
			return problem
	return ""

func _interrupt(hub: HullabalooHub, left: Array[String], reason: String) -> String:
	hub.walker.position = HullabalooTown.spot(Footnotes.LAUNCH)
	for stage: String in ["", "asked", "solved", "found"]:
		GameState.side_state[ID].stage = stage
		hub._use_field("Grip")
		if hub.zip_line.riding or not hub._hint.text.contains("OUT OF ORDER*"):
			return "Grip open too early."
	var click := hub.get_node("GripClick") as Clickable
	var shut: String = click.verb
	_open(hub)
	if shut != Zip.Tall.line("look") or click.verb != Zip.Tall.line("Grip"):
		return "The grip offers a ride while it is shut, or none when open."
	var home: Vector3 = hub.zip_line.drawn_at
	hub._use_field("Grip")
	for i: int in 181:
		hub.zip_line._physics_process(1.0 / 60)
		if i % 30 == 0:
			var loose: String = _handle_problem(hub)
			if loose != "":
				return loose
	if hub.walker.model._free_glove():
		return "A carried tool stayed in the glove that holds the bar."
	if hub.zip_line.drawn_at.is_equal_approx(home):
		return "The handle stayed behind."
	var at: float = hub.zip_line._time
	hub.zip_line.start()
	if not hub.zip_line.riding or hub.zip_line._time != at or hub._can_prompt(hub.get_node("GripClick")):
		return "Missing ride or accepted another press."
	match reason:
		"home":
			GameState.shuttle_trips.clear()
			GameState.shuttle_trips_changed.emit()
			if left.is_empty():
				return "Trip stayed open."
		"panel":
			SideCardUI.open_for(hub, ID, Zip.Tall.card)
			hub.zip_line._physics_process(0.01)
		"pause":
			hub.get_tree().paused = true
			hub.get_tree().paused = false
		"focus": hub.zip_line.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		"exit": hub.get_parent().remove_child(hub)
	if not hub.zip_line.drawn_at.is_equal_approx(home):
		return "The handle did not come back for the next rider on %s." % reason
	if hub.walker.model.both_hands_held:
		return "The gloves stayed busy after the ride on %s." % reason
	return "" if _grounded(hub) else "Left in the air or outside the map on " + reason

## From the camera the tower stands before the grip, so a mouse on the grip rests on the tower.
func test_a_mouse_on_the_tower_leaves_the_grip_alone() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var tower := hub.get_node("TowerClick") as Clickable
		var grip := hub.get_node("GripClick") as Clickable
		var bodies: Array[Node] = hub.get_node("Town/Footnotes").find_children("Tower*", "StaticBody3D", true, false)
		if bodies.is_empty() or bodies.any(func(body: StaticBody3D) -> bool: return body.input_ray_pickable):
			return "The tower's solid takes the mouse."
		for verb: String in ["look", "Grip"]:
			hub.walker.position = HullabalooTown.spot(Footnotes.TOWER + Vector2(-3.2, 2.6))
			await _frames(hub)
			if not tower.enabled or not tower.input_ray_pickable:
				return "The tower lost its card."
			tower.set_hover(true)
			if verb == "Grip":
				_open(hub)
			hub.walker.position = HullabalooTown.spot(Footnotes.LAUNCH)
			await _frames(hub)
			if tower.input_ray_pickable or hub._keyboard_pick() != grip or grip.verb != Zip.Tall.line(verb):
				return "The tower keeps the grip from a player (%s)." % verb
			tower.set_hover(true)
			if Clickable.hovered == tower:
				return "The tower's card can still be picked at the grip."
		return "")

func _frames(hub: HullabalooHub) -> void:
	for i: int in 3:
		await hub.get_tree().process_frame

func test_the_fallen_footnote_goes_when_it_is_found() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var lying: Dictionary = {}
		for stage: String in ["", "asked", "found", "chosen"]:
			GameState.side_state[ID].merge({"stage": stage, "pick": "footnote" if stage == "chosen" else ""}, true)
			GameState.side_changed.emit()
			var tip: Vector3 = HullabalooTown.spot_in(Zip.Tall.TIP, 0)
			lying[stage] = Array(hub.zip_line.mesh.get_faces()).filter(func(p: Vector3) -> bool: return p.distance_to(tip) < 1.0).size()
		return "" if lying[""] == lying.asked and lying.found < lying.asked and lying.chosen == lying.found else "Corners at the shadow's tip: %s." % lying)

func test_clearance_cost_and_camera() -> String:
	return await TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		await hub.get_tree().physics_frame
		await hub.get_tree().physics_frame
		var space: PhysicsDirectSpaceState3D = hub.get_world_3d().direct_space_state
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = Walker.capsule()
		var line: Zip = hub.zip_line
		for i: int in 321:
			var point: Vector3 = line.to_global(Zip.wire(i / 320.0))
			for offset: float in [0.0, 0.81 - point.y]:
				query.transform.origin = point + Vector3.UP * offset
				if not space.intersect_shape(query, 1).is_empty():
					return "Blocked at %s." % query.transform.origin
		for i: int in 2:
			var top: Vector3 = Zip.wire(i) + Vector3.RIGHT * Zip.ARM_M
			for side: int in [-1, 1]:
				for j: int in range(-10, 11):
					query.transform.origin = line.to_global(Vector3(top.x + side * 0.55, 0.81, top.z + j * 0.1))
					if not space.intersect_shape(query, 1).is_empty():
						return "Can't pass post %d." % i
			_open(hub, Zip.Tall.OPTIONS[i])
			var triangles: int = MoonKit.triangles(line.mesh)
			for label: Label3D in line._labels:
				triangles += label.text.length() * 2
			if line.mesh.get_surface_count() + line._labels.size() > 3 or triangles > 3000:
				return "Over budget at %d triangles." % triangles
			hub.walker.position = HullabalooTown.spot(Footnotes.LAUNCH if i == 0 else Footnotes.LANDING)
			hub.camera.global_position = hub.camera._desired_position()
			var screen: Vector2 = hub.camera.unproject_position(hub.walker.global_position)
			var center: Vector2 = hub.get_viewport().get_visible_rect().get_center()
			if not screen.is_equal_approx(center) or hub.camera.target != hub.walker:
				return "Camera lost the rider."
			var start: int = Time.get_ticks_usec()
			for frame: int in 30:
				await hub.get_tree().process_frame
			print("Zip end %d, %d triangles, center %s, %.2f ms per headless frame" % [i, triangles, screen, (Time.get_ticks_usec() - start) / 30000.0])
		return "")

## The bar goes with the gloves, and the straps keep hanging from the wire.
func _handle_problem(hub: HullabalooHub) -> String:
	var line := hub.zip_line
	var bar: Vector3 = line.wire(0) - Vector3.UP * (Zip.RISE_M + 0.45)
	var held: Vector3 = _middle(line, bar + Vector3.LEFT * 0.52, bar + Vector3.RIGHT * 0.52)
	var top: Vector3 = _middle(line, line.wire(0), line.wire(0))
	var hands: Array[Node3D] = hub.walker.model._hands
	var gloves: Vector3 = line.to_local((hands[0].global_position + hands[1].global_position) * 0.5)
	if held.distance_to(gloves) > 0.03:
		return "The bar is %.2f m from the gloves." % held.distance_to(gloves)
	var on_wire: Vector3 = Geometry3D.get_closest_point_to_segment(top, line.wire(0), line.wire(1))
	if top.distance_to(on_wire) > 0.03:
		return "The straps are %.2f m off the wire." % top.distance_to(on_wire)
	return ""

## Where the part of the handle that rests between `from` and `to` is drawn now.
func _middle(line: Node3D, from: Vector3, to: Vector3) -> Vector3:
	var box := AABB(Vector3.INF, Vector3.ZERO)
	for i: int in line._grip.size():
		var rest: Vector3 = line._grip[i]
		if rest.distance_to(Geometry3D.get_closest_point_to_segment(rest, from, to)) < 0.14:
			box = box.expand(line._posed[i]) if box.position.is_finite() else AABB(line._posed[i], Vector3.ZERO)
	return box.get_center()

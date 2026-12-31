extends "res://tests/coop_farm.gd"
## What the tests of the gem instruments share: the stand in the dome, and a screen driven by hand.


## The meshes under `node` that are drawn now, each as a box in the room. Names are left out.
func _meshes(node: Node) -> Array[Array]:
	var out: Array[Array] = []
	for part: Node in node.find_children("*", "GeometryInstance3D", true, false):
		var drawn := part as GeometryInstance3D
		if not drawn is Label3D and drawn.is_visible_in_tree():
			out.append([drawn, drawn.global_transform * drawn.get_aabb()])
	return out


## Why this stand is in the way of something, or can't be reached, or "".
func _stand_problem(dome: Node, stand: Node3D, size: Vector3) -> String:
	var own := Rect2(stand.position.x - size.x / 2.0, stand.position.z - size.z / 2.0, size.x, size.z)
	for other: Node in dome.find_children("*", "Clickable", true, false):
		if stand.is_ancestor_of(other):
			continue
		for shape: CollisionShape3D in other.find_children("*", "CollisionShape3D", true, false):
			if shape.shape is BoxShape3D:
				var at: Vector3 = shape.global_position
				var half: Vector3 = shape.shape.size / 2.0
				if own.intersects(Rect2(at.x - half.x, at.z - half.z, half.x * 2.0, half.z * 2.0)):
					return "It stands in %s." % dome.get_path_to(other)
	var boxes: Array[Array] = _meshes(stand)
	if boxes.is_empty():
		return "The stand has no mesh."
	for mine: Array in boxes:
		var box: AABB = mine[1]
		# The room's inner walls stand at 6.85 to each side.
		if box.position.x < -6.85 or box.end.x > 6.85 or box.position.y < -0.01:
			return "It goes through the wall or floor: %s" % [box]
		for other: Array in _meshes(dome):
			var theirs: AABB = other[1]
			# The floor, and the dome's own shell and glass, which wrap the whole room.
			if stand.is_ancestor_of(other[0]) or theirs.end.y <= 0.02 or theirs.size.x > 10.0:
				continue
			if box.intersects(theirs):
				return "It goes into %s." % dome.get_path_to(other[0])
	for click: Clickable in [stand.click, dome.get_node("RefractometerStand").click]:
		if not _walks_to(dome.get_node("DomeWalk"), click):
			return "No walker can get to %s." % dome.get_path_to(click)
	for id: String in NpcRounds.ids():
		var route: Array = NpcRounds.route_points(id)
		for i: int in route.size():
			var next: Dictionary = route[(i + 1) % route.size()]
			if route[i]["zone"] != NpcRounds.DOME or next["zone"] != NpcRounds.DOME:
				continue
			for step: int in 21:
				if own.grow(NpcDetours.BODY_M).has_point((route[i]["at"] as Vector2).lerp(next["at"], step / 20.0)):
					return "%s walks through it." % id
	return ""


func _walks_to(walk: Node, click: Clickable) -> bool:
	var start := Vector2(walk.position.x, walk.position.z)
	var at: Vector3 = walk.point(click)
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var seen: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	for cell: Vector2i in queue:
		var here: Vector2 = start + Vector2(cell) * 0.1
		var to := Vector2(at.x, at.z) - here
		if to.length() <= WalkArea.REACH_M and walk.nearest(here, Vector2.from_angle(snappedf(to.angle(), PI / 4.0))) == click:
			return true
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if not seen.has(next) and walk.clear_at(start + Vector2(next) * 0.1):
				queue.append(next)
			seen[next] = true
	return false


## Runs `body(root, who, device)` at both sizes with each device, on the real farm that owns `standard`, and puts it all back.
func _screens(tool: String, standard: String, body: Callable) -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var who: String = GameState.local_player_id
	var unit: DriftingSensor = GameState.get_sensor(tool)
	var kept: Array = [root.size, root.content_scale_size, GameState.gem_state.duplicate(true), GameState._gem_seen,
		GameState.owned_standards.duplicate(true), GameState.player_places.duplicate(true), unit.to_dict(),
		CoopWalkers.out.duplicate(true), RoverController.input_blocked, GameState.at_oirm.duplicate(true)]
	GameState.owned_standards[standard] = GameClock.get_day_index()
	GameState.player_places[who] = [ZonePresence.DOME, 0]
	var problem: String = ""
	for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		for device: String in ["keyboard", "controller"]:
			if problem == "":
				root.size = dim
				root.content_scale_size = GameSettings.units_for(dim)
				unit.error = 0.0
				unit.reference_offset = 0.0
				problem = await body.call(root, who, device)
				if problem != "":
					problem = "%s at %s: %s" % [device, dim, problem]
	root.size = kept[0]
	root.content_scale_size = kept[1]
	GameState.gem_state = kept[2]
	GameState._gem_seen = kept[3]
	GameState.owned_standards.assign(kept[4])
	GameState.player_places = kept[5]
	unit.apply_dict(kept[6])
	CoopWalkers.out.assign(kept[7])
	RoverController.input_blocked = kept[8]
	GameState.at_oirm = kept[9]
	return problem


func _wait(frames: int = 4) -> void:
	for frame: int in frames:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _send(view: Viewport, key: int, pad: int, device: String) -> void:
	for down: bool in [true, false]:
		var event: InputEvent = InputEventKey.new() if device == "keyboard" else InputEventJoypadButton.new()
		if event is InputEventKey:
			event.keycode = key
		else:
			event.button_index = pad
		event.pressed = down
		view.push_input(event)


## Moves the focus with the arrow keys or the direction pad, one press at a time.
func _reach(view: Viewport, to: Control, device: String) -> bool:
	for step: int in 24:
		var on: Control = view.gui_get_focus_owner()
		if on == to:
			return true
		var gap: Vector2 = to.get_global_rect().get_center() - on.get_global_rect().get_center()
		var across: Array = [KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT] if gap.x > 0.0 else [KEY_LEFT, JOY_BUTTON_DPAD_LEFT]
		var along: Array = [KEY_DOWN, JOY_BUTTON_DPAD_DOWN] if gap.y > 0.0 else [KEY_UP, JOY_BUTTON_DPAD_UP]
		var mine: Rect2 = on.get_global_rect()
		var there: Rect2 = to.get_global_rect()
		var beside: bool = there.position.x >= mine.end.x or there.end.x <= mine.position.x
		var first: Array = across if beside and absf(gap.x) > absf(gap.y) and not (on is CaratBeam or on is GemWheelView) else along
		for push: Array in [first, along if first == across else across]:
			_send(view, push[0], push[1], device)
			await _wait(1)
			if view.gui_get_focus_owner() != on:
				break
	return false


func _press(root: Window, to: Button, device: String) -> bool:
	if not await _reach(root, to, device):
		return false
	_send(root, KEY_ENTER, JOY_BUTTON_A, device)
	await _wait(2)
	return true


func _words(page: Node) -> String:
	var out: String = ""
	for part: Node in page.find_children("*", "Label", true, false) + page.find_children("*", "Button", true, false):
		if part.is_visible_in_tree():
			out += part.text.replace(char(0xa0), " ") + "\n"
	return out


func _layout_problem(root: Window, page: GemScreen) -> String:
	var need: Vector2 = page._panel.get_combined_minimum_size()
	if need.x > GemScreen.SHEET.x or need.y > GemScreen.SHEET.y:
		return "The sheet needs %s." % need
	var sheet := Rect2(page._panel.position, page._panel.size * page._panel.scale)
	var pixels: float = page._panel.scale.y * root.get_stretch_transform().get_scale().y
	if not root.get_visible_rect().encloses(sheet) or 20.0 * pixels < 12.0 or (root.size.y < 400 and GemScreen.KEY_H * pixels < 47.5):
		return "The sheet is outside the window or too small: %s, %.2f" % [sheet, pixels]
	for stop: Control in page._stops():
		if not sheet.grow(1.0).encloses(stop.get_global_transform() * Rect2(Vector2.ZERO, stop.size)):
			return "%s leaves the sheet." % stop.get_meta(&"station_key", "A control")
	return ""

extends RefCounted
## Kestrel's show tarantulas in the dome (ShowTanks): there once bought, three leg spans of room the
## way each lives, in nobody's way.

const GuestTanksTest: GDScript = preload("res://tests/test_guest_tanks.gd")
const LabPad: GDScript = preload("res://tests/test_lab_pad.gd")
const IDS: Array[String] = ["goliath_birdeater", "gooty_sapphire", "greenbottle_blue"]


## Runs `body` in the dome with `bought` hanging in it.
func _shown(body: Callable, bought: Array[String] = IDS, caught: Array[String] = []) -> String:
	var kept: Dictionary = GameState.show_tarantulas
	GameState.show_tarantulas = {}
	for id: String in bought:
		GameState.show_tarantulas[id] = { "by": GameState.local_player_id, "day": 62 }
	var problem: String = await GuestTanksTest.new()._dome(func(dome: Node) -> String: return await body.call(dome, dome.get_node("ShowTanks")), caught)
	GameState.show_tarantulas = kept
	return problem


func test_a_tank_hangs_there_only_once_she_is_bought() -> String:
	return await _shown(func(dome: Node, row: ShowTanks) -> String:
		for id: String in IDS:
			if row.tanks[id].visible or ShowTanks.inspect_of(row.tanks[id]).enabled:
				return "%s isn't bought." % id
		var money: int = GameState.credits
		GameState.credits = 100000
		for id: String in IDS:
			GameState.buy_pet(id, GameState.local_player_id)
			if not row.tanks[id].is_visible_in_tree() or not ShowTanks.inspect_of(row.tanks[id]) in dome.call("usable_clickables"):
				return "%s is bought, so she hangs there at once." % id
		GameState.credits = money
		return "", [] as Array[String])


func test_a_look_says_who_she_is() -> String:
	return await _shown(func(dome: Node, row: ShowTanks) -> String:
		var hint: Label = dome.get_node("%HintLabel")
		for id: String in IDS:
			await (Engine.get_main_loop() as SceneTree).process_frame  # two toasts in one frame would stack
			ShowTanks.inspect_of(row.tanks[id]).activate()
			for word: String in [SpecialPets.title(id), str(SpecialPets.row(id)["scientific"]), str(SpecialPets.row(id)["home"]), "Bought by you on day 62."]:
				if not hint.text.contains(word):
					return "%s: '%s' lacks '%s'." % [id, hint.text, word]
			if dome.closeup.tank_shown() != ShowTanks.inspect_of(row.tanks[id]):
				return "%s: a click brings the camera up to her." % id
		return "")


## Ryan's rule, on what is drawn: three leg spans along the floor for one of the ground, upward for one
## of the trees, and both ways for one that does either. And she touches no glass.
func test_each_has_three_leg_spans_of_room() -> String:
	return await _shown(func(_dome: Node, row: ShowTanks) -> String:
		for id: String in IDS:
			var tank: ShowTank = row.tanks[id].get_node("ShowTank")
			var room: AABB = _glass(tank)
			var span: float = _span(tank)
			var habit: String = SpecialPets.row(id)["habit"]
			var along: float = room.size.x / span
			var up: float = (room.end.y - tank.floor_y()) / span
			var spans: float = up if habit == "tree" else along if habit == "ground" else minf(along, up)
			if spans < 3.0 or spans > 3.2:
				return "%s (%s) has %.2f leg spans along and %.2f up." % [id, habit, along, up]
			if not room.encloses(_box_of(tank, tank.spider)):
				return "%s goes through the glass: %s in %s." % [id, _box_of(tank, tank.spider), room]
		return "")


## What is inside the panes, in the tank's own meters.
func _glass(tank: ShowTank) -> AABB:
	var out := AABB()
	for pane: Node in tank.find_children("Glass*", "MeshInstance3D", true, false):
		var box: AABB = _box_of(tank, pane)
		out = box if out.size == Vector3.ZERO else out.merge(box)
	return out


func _box_of(tank: ShowTank, what: Node) -> AABB:
	var out := AABB()
	for part: Node in [what] + what.find_children("*", "MeshInstance3D", true, false):
		if part is MeshInstance3D:
			var box: AABB = tank.global_transform.affine_inverse() * (part as MeshInstance3D).global_transform * (part as MeshInstance3D).get_aabb()
			out = box if out.size == Vector3.ZERO else out.merge(box)
	return out


## The longest line from one foot to another, measured on the drawn legs.
func _span(tank: ShowTank) -> float:
	var ends: Array[Vector3] = []
	for part: Node in tank.spider.find_children("*", "MeshInstance3D", true, false):
		for corner: Vector3 in (part as MeshInstance3D).mesh.get_faces():
			ends.append(tank.global_transform.affine_inverse() * (part as MeshInstance3D).global_transform * corner)
	var far: Array[Vector3] = []
	for i: int in 48:  # the outermost corner each way is enough
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 48.0)
		for turned: Basis in [Basis.IDENTITY, Basis(Vector3.RIGHT, PI / 2.0)]:
			var best: Vector3 = ends[0]
			for end: Vector3 in ends:
				if end.dot(turned * way) > best.dot(turned * way):
					best = end
			far.append(best)
	var longest: float = 0.0
	for a: Vector3 in far:
		for b: Vector3 in far:
			longest = maxf(longest, a.distance_to(b))
	return longest


func test_the_tree_one_is_on_her_trunk_and_the_others_on_the_floor() -> String:
	return await _shown(func(_dome: Node, row: ShowTanks) -> String:
		for id: String in IDS:
			var tank: ShowTank = row.tanks[id].get_node("ShowTank")
			var low: float = _box_of(tank, tank.spider).position.y - tank.floor_y()
			if id == "gooty_sapphire":
				var head: Vector3 = tank.spider.basis.z.normalized()
				if low < 0.05 or head.y < 0.99 or tank.spider.basis.y.normalized().z < 0.99:
					return "She sits up on the bark with her head up: %f m, %s." % [low, head]
			elif absf(low) > 0.01:
				return "%s stands on the floor of her tank, not %f m off it." % [id, low]
		return "")


func test_the_pad_reaches_them_with_the_dome_full() -> String:
	var all: Array[String] = []
	all.assign(GameState.CATCHABLE.map(func(id: StringName) -> String: return String(id)))
	return await _shown(func(dome: Node, row: ShowTanks) -> String:
		await (Engine.get_main_loop() as SceneTree).process_frame
		var reached: Array[Clickable] = LabPad.new()._reach(dome)
		for item: Clickable in dome.call("usable_clickables"):
			if not item in reached:
				return "The pad does not reach %s." % dome.get_path_to(item)
		for id: String in IDS:
			if not ShowTanks.inspect_of(row.tanks[id]) in reached:
				return "The pad does not reach %s." % id
		return "", IDS, all)


func test_none_hides_another_thing_to_click_or_leaves_the_picture() -> String:
	var all: Array[String] = []
	all.assign(GameState.CATCHABLE.map(func(id: StringName) -> String: return String(id)))
	return await _shown(func(dome: Node, row: ShowTanks) -> String:
		var camera: Camera3D = dome.get_node("Camera3D")
		for id: String in IDS:
			var holder: Node3D = row.tanks[id]
			if holder.global_position.y - ShowTanks.CARD_M < 2.4:
				return "%s hangs at head height." % id
			var spot: Rect2 = GuestTanksTest.new()._on_screen(camera, ShowTanks.inspect_of(holder))
			if not Rect2(0.0, 0.0, 1920.0, 1080.0).encloses(spot):
				return "%s is off the picture: %s." % [id, spot]
			for other: Clickable in dome.find_children("*", "Clickable", true, false):
				if holder.is_ancestor_of(other) or not other.is_visible_in_tree():
					continue
				var theirs: Rect2 = GuestTanksTest.new()._on_screen(camera, other)
				if spot.intersection(theirs).get_area() > 0.1 * minf(spot.get_area(), theirs.get_area()):
					return "%s covers %s." % [id, dome.get_path_to(other)]
		return "", IDS, all)

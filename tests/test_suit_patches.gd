extends RefCounted

const P := preload("res://scripts/world/suit_patches.gd")
const HOST: String = "player_1"
const State := preload("res://scripts/autoload/GameState.gd")


# Plain enumeration in tray order, including unused patches. No hole index.
func _possible(left: int, taken: int, start: int, budget: int, choices: Array[Array]) -> bool:
	if left == 0:
		return true
	if budget == 0:
		return false
	var need: int = 0
	for i: int in 36:
		need += (left >> i) & 1
	if need > 4 * budget:
		return false
	for i: int in range(start, 5):
		for mask: int in choices[i]:
			if mask & left and not (mask & taken) and _possible(left & ~mask, taken | mask, i + 1, budget - 1, choices):
				return true
	return false


func test_two_hundred_days() -> String:
	var elapsed: int = 0
	var prev: Array[int] = [0, 0]
	var choices: Array[Array] = [[], [], [], [], []]
	P.panel(1, 0, 0)
	for code: String in P.moves:
		choices[int(code[0])].append(P.moves[code])
	for day: int in 200:
		for slot: int in 2:
			var start: int = Time.get_ticks_usec()
			var panel := P.panel(750, day, slot)
			elapsed += Time.get_ticks_usec() - start
			if not is_same(panel, P.panel(750, day, slot)) or panel.holes == prev[slot]:
				return "Daily draw or cache changed."
			prev[slot] = panel.holes
			var count: int = 0
			for bit: int in 36:
				count += (panel.holes >> bit) & 1
			if count < 6 or count > 10 or (P.covered(panel.solution) & panel.holes) != panel.holes:
				return "Broken holes or solution."
			var fewest: int = 1
			while fewest <= 5 and not _possible(panel.holes, 0, 0, fewest, choices):
				fewest += 1
			if fewest != panel.fewest or fewest != slot + 2:
				return "Wrong minimum on day %d." % day
	print("Suit draw and search averaged %.3f ms." % (elapsed / 400000.0))
	return ""


func test_collars_and_grades() -> String:
	var seen: Array[String] = []
	for i: int in 12:
		var line := P.tag(123, i)
		if line in seen or line.length() > 90 or line != P.tag(123, i + 12):
			return "Broken collar order."
		seen.append(line)
	return "" if [P.grade(0), P.grade(1), P.grade(2), P.grade(3)] == ["neat", "sound", "patched", "patched"] else "Grade edges."


func _at_rail(check: Callable) -> String:
	var time: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var farm: State = State.new()
	farm.build_registry()
	farm.set_world_seed(750)
	var commands: Node = FarmCommands.get_script().new()
	var walk: Node = CoopWalkers.get_script().new()
	commands.state = farm
	commands.walkers = walk
	farm.walkers_node = walk
	farm.player_places[HOST] = [Shuttle.OUTER_MOONS, 0]
	farm.shuttle_trips[HOST] = {"moon": Shuttle.OUTER_MOONS, "ends_at": 10.0, "expedition": true}
	walk.on_moon[HOST] = {"moon": Shuttle.OUTER_MOONS, "pose": [P.AT.x, 0.0, P.AT.z, 0.0, 0.0]}
	var problem: String = check.call(farm, commands, walk.on_moon[HOST].pose)
	commands.free()
	walk.free()
	farm.free()
	GameClock.elapsed_days = time
	return problem


func test_host_requires_every_hole_and_legal_cloth() -> String:
	return _at_rail(func(farm: State, commands: Node, pose: Array) -> String:
		var good: String = P.panel(750, 1, 0).solution
		var before := farm.farm_to_dict()
		for args: Array in [[1, 0, good.left(4)], [1, 0, "00001000"], [1, 0, "9000"], [1, 0, "00000003"],
				[1, 0, "0055"], [1, 0, good.repeat(3)], [1, 0, "junk"], [1, 0, "000"], [1, 0, {}],
				[NAN, 0, good], [1, 0, NAN], [0, 0], [1, 2, good], [2, 0, good], [1, -1, good]]:
			if commands.execute(HOST, &"patch_suit", args) == "" or farm.farm_to_dict() != before:
				return "Host accepted or wrote on %s." % [args]
		for distance: float in [P.REACH + 0.01, NAN]:
			pose[0] = P.AT.x + distance
			if farm.patch_suit(1, 0, good) == "":
				return "Too far."
		pose[0] = P.AT.x
		farm.player_places[HOST][1] = 1
		if farm.patch_suit(1, 0, good) == "":
			return "Sewing in a cave."
		farm.player_places[HOST] = [Shuttle.BELT, 0]
		return "" if farm.patch_suit(1, 0, good) != "" and farm.suit_rows.is_empty() else "Wrong place.")


func test_only_two_paid_and_no_more_than_two_forage_stones() -> String:
	return _at_rail(func(farm: State, commands: Node, pose: Array) -> String:
		pose[0] += P.REACH
		for slot: int in 2:
			var problem: String = commands.execute(HOST, &"patch_suit", [1, slot, P.panel(750, 1, slot).solution])
			if problem != "":
				return problem
		var before := farm.farm_to_dict()
		if farm.patch_suit(1, 0, P.panel(750, 1, 0).solution) != P.ALREADY or farm.farm_to_dict() != before:
			return "Third suit paid."
		if farm.suits_mended != 2 or farm.suit_rows[HOST].neat != 2 or farm.skill_xp("suit_ops", HOST) != 2 * Forage.KINDS.stone.xp:
			return "Wrong pay."
		var line: String = Notebook._suits(farm, HOST)[0].text
		return "" if line == "2 neat, 2 of 12 tags" else line)


func test_receipts_save_through_backwards_days() -> String:
	return _at_rail(func(farm: State, _commands: Node, _pose: Array) -> String:
		var zero: Dictionary = farm.farm_to_dict()
		zero.suit_rows = {HOST: P.record({}, 0, 0, true)}
		zero.suits_mended = 1
		if farm.farm_dict_problem(zero) != "":
			return "Rejected day zero."
		var old: Dictionary = farm.farm_to_dict()
		old.erase("suit_rows")
		old.erase("suits_mended")
		for d: int in [1, 4, 7, 2, 3, 35, 8]:
			GameClock.elapsed_days = d - 1
			if farm.patch_suit(d, 0, P.panel(750, d, 0).solution) != "":
				return "Could not sew day %d." % d
			var book: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var error: String = farm.farm_dict_problem(book)
			if error != "":
				return error
		GameClock.elapsed_days = 6
		if farm.patch_suit(7, 0, P.panel(750, 7, 0).solution) == "":
			return "Rewinding paid twice."
		var book: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if farm.farm_from_dict(book) != "" or farm.suits_mended != 7:
			return "Reload lost a suit."
		for bad: Variant in [NAN, "1", false, -1, P.LIMIT + 1, [], {}, null]:
			for key: String in ["day", "count", "neat", "paid"]:
				var broken := book.duplicate(true)
				broken.suit_rows[HOST][key] = bad
				if farm.farm_dict_problem(broken) == "":
					return "Bad " + key
			var broken := book.duplicate(true)
			broken.suits_mended = bad
			if farm.farm_dict_problem(broken) == "":
				return "Bad total."
		return "" if farm.farm_from_dict(old) == "" and farm.suits_mended == 0 and farm.suit_rows.is_empty() else "Old book.")


func test_rail_line_camera_and_sewing() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var before: Dictionary = GameState.farm_to_dict()
	var held: Array = [GameClock.elapsed_days, GameState.player_places.duplicate(true), tree.root.content_scale_factor, tree.root.physics_object_picking]
	var bad: PackedStringArray = []
	for scene: String in [SceneSwitcher.BELT_SCENE, SceneSwitcher.OWN_MOON_SCENE]:
		var other: Node = load(scene).instantiate()
		tree.root.add_child(other)
		if other.has_node("SuitRail"):
			bad.append("Rail outside Frostline.")
		other.free()
	GameState.shuttle_trips[HOST] = {"moon": Shuttle.OUTER_MOONS, "ends_at": GameClock.elapsed_days + 20, "expedition": true}
	GameState.player_places[HOST] = [Shuttle.OUTER_MOONS, 0]
	var hub := MoonHub.new()
	tree.root.add_child(hub)
	hub.walker.position = P.AT + Vector3.RIGHT * (P.REACH + 0.01)
	if hub._can_patch():
		bad.append("Long reach.")
	hub.walker.position = P.AT + Vector3.RIGHT * (P.REACH - 0.01)
	hub.camera.follow_smoothing = 0
	hub.camera._process(1)
	hub._process(0)
	if not hub._can_patch() or not hub._verb_prompt.visible:
		bad.append("No prompt at rail.")
	var rect := Rect2(-2.2, -0.6, 13.7, 2.0)
	for at: Vector3 in BeltHub.BELT_SPOTS.values() + [BeltHub.DOCK_ARRIVE_AT, MoonHub.SHELTER_AT, Camp.position(Shuttle.OUTER_MOONS)]:
		if at.distance_to(P.AT) <= PhobosHub.REACH_M + P.REACH:
			bad.append("Prompt overlap.")
	for rock: Dictionary in BeltHub.deck_rocks(MoonPlans.craters(Shuttle.OUTER_MOONS, GameState.world_seed)):
		var local: Vector3 = hub.rail.to_local(rock.at)
		if rect.grow(rock.wide).has_point(Vector2(local.x, local.z)):
			bad.append("Rock under line.")
	for prop: Array in BeltHub.DRESS_PROPS:
		var local: Vector3 = hub.rail.to_local(Vector3(prop[1], 0, prop[2]))
		if rect.grow(2).has_point(Vector2(local.x, local.z)):
			bad.append("Dressing under line.")
	var tris: int = 0
	var surfaces: int = 0
	for mesh: MeshInstance3D in hub.rail.find_children("*", "MeshInstance3D", true, false):
		tris += MoonKit.triangles(mesh.mesh)
		surfaces += mesh.mesh.get_surface_count()
	print("Rail: %d triangles, %d surfaces." % [tris, surfaces])
	if hub.rail.find_children("*", "CollisionShape3D", true, false).size() != 4:
		bad.append("The rail needs two posts, rack and basket.")
	if tris > 5000 or tris < 1 or surfaces > 9:
		bad.append("Mesh budget.")
	for total: int in [0, 1, 4, 5, 11, 12, 23, 24, 39, 40]:
		GameState.suits_mended = total
		hub.rail.refresh()
		for i: int in 5:
			var suit: MeshInstance3D = hub.rail.line[i]
			if suit.visible != (total >= [1, 5, 12, 24, 40][i]) or not tree.root.get_visible_rect().has_point(hub.camera.unproject_position(suit.global_position)):
				bad.append("Line at %d." % total)
		if hub.rail.leaders.visible != (total == 40):
			bad.append("Sign at %d." % total)
	var loads: Dictionary = GameState.player_loadouts.duplicate(true)
	for j: int in 4:
		var id: String = "player_%d" % (j + 2)
		GameState.suit_rows[id] = {"count": j + 1}
		GameState.player_loadouts[id] = {"name": "[%d%s" % [j, "W".repeat(15)]}
	hub.rail.refresh()
	var names: PackedStringArray = hub.rail.leaders.text.split("\n")
	if names.size() != 4 or names[1] != "3" + "W".repeat(15) or not names[3].begins_with("1"):
		bad.append("Long names, cleaning or rank.")
	GameState.player_loadouts = loads
	GameState.suit_rows.clear()
	GameState.suits_mended = 0
	await tree.physics_frame
	await tree.physics_frame
	var pixel := hub.camera.unproject_position(hub.patch_click.global_position)
	var origin := hub.camera.project_ray_origin(pixel)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + hub.camera.project_ray_normal(pixel) * 80, 8)
	query.collide_with_areas = true
	if hub.get_world_3d().direct_space_state.intersect_ray(query).get("collider") != hub.patch_click:
		bad.append("Camera ray missed rail.")
	tree.root.content_scale_factor = GameSettings.TEXT_SIZES.max()
	hub.patch_click.activate()
	var ui := hub.sewing
	ui.set_anchors_preset(Control.PRESET_TOP_LEFT)
	ui.size = Vector2(1280, 720) / tree.root.content_scale_factor
	if not ui.visible or ui.caption() == "Sew it on" or ui.SIZE * ui._zoom() != ui.SIZE:
		bad.append("Small window or early button.")
	await tree.process_frame
	await tree.process_frame
	_inputs(hub, bad)
	_replies(hub, bad)
	hub.free()
	GameClock.elapsed_days = held[0]
	GameState.farm_from_dict(before)
	GameState.player_places = held[1]
	tree.root.content_scale_factor = held[2]
	tree.root.physics_object_picking = held[3]
	return "\n".join(bad)


func _inputs(hub: MoonHub, bad: PackedStringArray) -> void:
	var ui := hub.sewing
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	PlaytestNotes._closing = true
	ui._input(key)
	PlaytestNotes._closing = false
	if ui.turn != 0:
		bad.append("Typed into suit.")
	ui._held[KEY_R] = true
	ui._input(key)
	if ui.turn:
		bad.append("Held key.")
	key.pressed = false
	ui._input(key)
	key.pressed = true
	ui._input(key)
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 1
	ui._stick = Vector2.RIGHT
	ui._pushed = true
	ui._input(motion)
	if ui.turn != 1 or ui.cursor != Vector2i(1, 1):
		bad.append("Held stick moved or R missed.")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	ui._input(pad)
	if ui.proof != "0111" or P.covered(ui.proof + "1010") >= 0 or P.covered("0155") >= 0:
		bad.append("Pad lay, overlap or edge.")
	var mouse := InputEventMouseButton.new()
	mouse.pressed = true
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = (ui.size - ui.SIZE) / 2 + ui.BOARD + Vector2(80, 80)
	ui._input(mouse)
	if ui.proof != "":
		bad.append("Mouse did not take back.")
	ui._input(pad)
	ui.focus = 3
	ui._input(pad)
	if ui.proof != "" or ui.focus != 0:
		bad.append("Restart.")


func _replies(hub: MoonHub, bad: PackedStringArray) -> void:
	var ui := hub.sewing
	var good: String = P.panel(GameState.world_seed, ui.day, ui.slot).solution
	ui.proof = good
	for lost: String in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
		ui._answer(lost)
		if not ui.visible or ui.proof != good or ui.caption() != "Sew it on":
			bad.append("Lost work.")
	ui._answer("Too far.")
	if not ui.note.contains("wasn't saved") or ui.visible:
		bad.append("Refusal read as paid.")
	ui.open()
	CoopWalkers.moon_moved(Shuttle.OUTER_MOONS, P.AT, 0, 0)
	var before: int = GameState.suits_mended
	ui.proof = good
	if GameState.patch_suit(ui.day, ui.slot, good) != "":
		bad.append("First sew.")
	ui._answer(ZonePresence.NO_ANSWER)
	ui._send()
	if GameState.suits_mended != before + 1 or ui.note != "Already saved.":
		bad.append("Lost reply retry.")
	ui.open()
	GameClock.elapsed_days += 1
	ui._process(0)
	if ui.visible or GameState.patch_suit(ui.day, ui.slot, good) == "":
		bad.append("Stale panel after 06:00.")
	ui.open()
	ui.proof = good
	ui.sending = true
	GameClock.elapsed_days += 1
	ui._process(0)
	if ui.visible or ui.proof != good:
		bad.append("Pending work dropped.")
	ui._answer("")
	if not ui.note.contains("previous day"):
		bad.append("Pending pay needs its day.")

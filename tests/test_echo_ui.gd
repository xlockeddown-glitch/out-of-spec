extends RefCounted
## The singing cave and its screens (slice 462): the room in both looks, a stone's peaks, the
## curtains, tea and the walk home, by mouse, keyboard and pad, for a host and for a guest.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const EchoTest: GDScript = preload("res://tests/test_echo_case.gd")
const SEED: int = 462
const HOME: int = 0
const WINDOW := Vector2i(1280, 720)
## Text size 1.0, and 1.25: the same window drawn as a smaller layout.
const LOGICALS: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1536, 864)]
## Every state the screens have a face for: see _to().
const FACES: Array[String] = ["stone_new", "stone_heard", "stone_marked", "stone_far", "curtain", "curtain_marked", "curtain_missed", "laced",
		"tea", "table", "home", "home_done"]

var _tree: SceneTree
var _scene: WalkAreaScene
var _screen: EchoUI
var _problems: Array[String] = []
var _helper := StateHelper.new()
var _rules: RefCounted = EchoTest.new()
var _asked: Array = []
var _last: Array = []  ## what _open() opened last


func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var walkers: Array = [CoopWalkers.out.duplicate(true), CoopWalkers.riding.duplicate(true), CoopWalkers.in_area.duplicate(true), CoopWalkers._was_guest]
	var old_remote: Callable = FarmCommands.remote
	var old_guest: bool = FarmCommands.guest
	var old_block: bool = RoverController.input_blocked
	var old_waits: bool = GameClock.morning_waits
	CoopWalkers._was_guest = false
	_problems.clear()
	_asked.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameState.world_seed = SEED
		_clean()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
		GameClock.morning_waits = false
		CoopWalkers.leave_area(GameState.local_player_id)
		WalkAreaScene.begin(SingingCave.ID, Transform3D(Basis.IDENTITY, Vector3(70, 0, -20)))
		_scene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		_tree.root.add_child(_scene)
		await _frames(3)
		await body.call()
		_shut()
		_scene.free()
		return "\n".join(_problems))
	GameClock.morning_waits = old_waits
	CoopWalkers.out = walkers[0]
	CoopWalkers.riding = walkers[1]
	CoopWalkers.in_area = walkers[2]
	CoopWalkers._was_guest = walkers[3]
	FarmCommands.remote = old_remote
	FarmCommands.guest = old_guest
	RoverController.input_blocked = old_block
	return result


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree.process_frame


func _shut() -> void:
	for node: Node in _tree.get_nodes_in_group(EchoUI.GROUP):
		node.free()


## The quest asked for, nothing heard, and Nana behind curtain HOME.
static func _clean() -> void:
	GameState.second_secret = SecondCase.draw_secret(SEED)
	GameState.second_state = SecondCase.clean()
	GameState.quest_state[EchoCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	EchoTest._home(GameState, HOME)


static func _put_in() -> void:
	CoopWalkers.enter_area(GameState.local_player_id, SingingCave.ID)


## Plays by the rules, as the host, up to `face`, and says what to open: [mode, index].
func _to(face: String) -> Array:
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	_clean()
	var me: String = GameState.local_player_id
	var book: Dictionary = EchoCase.of(GameState.second_state)
	book.entered = true
	GameState.second_state[EchoCase.KEY] = book
	_put_in()
	var shut: int = SingingCave.round_stone(HOME)
	var opens: Array = ["stone", shut]
	if face != "stone_new":
		_rules._listen(GameState, CoopWalkers)
	if face == "stone_marked":
		_rules._mark(GameState, CoopWalkers, [0, 0, 0])
	elif face == "stone_far":
		_rules._mark(GameState, CoopWalkers, EchoTest._right(HOME))
	elif face == "curtain":
		opens = ["nook", 4]
	elif face == "curtain_missed":
		_rules._mark(GameState, CoopWalkers, [0, 0, 0])
		var wrong: int = EchoCase.lit_by(EchoCase.of(GameState.second_state), shut, 0)[0]
		_rules._look(GameState, CoopWalkers, wrong)
		opens = ["nook", wrong]
	elif not face.begins_with("stone"):
		_rules._mark(GameState, CoopWalkers, EchoTest._right(HOME))
		opens = ["nook", HOME]
		if face != "curtain_marked":
			_rules._look(GameState, CoopWalkers, HOME)
		if face == "laced":
			opens = ["nook", 4]
		if face in ["table", "home", "home_done"]:
			GameState.echo_tea(me)
		if face.begins_with("home"):
			opens = ["home", 0]
			EchoTest._walk(CoopWalkers, EchoCase.NANA_AT, me)
		if face == "home_done":
			GameState.echo_home(me)
	FarmCommands.guest = guest
	_out(face.begins_with("home"))
	return opens


## The scene says every frame that its player is inside. Out by the ship it has to be still.
func _out(out: bool) -> void:
	_scene.process_mode = Node.PROCESS_MODE_DISABLED if out else Node.PROCESS_MODE_INHERIT
	if out:
		EchoTest._walk(CoopWalkers, EchoCase.NANA_AT, GameState.local_player_id)


## Walks the scene's own player to where `opens` is, and opens it.
func _open(opens: Array) -> void:
	_shut()
	_last = opens
	match opens[0]:
		"stone":
			_scene.walker.position = _scene.area.cell_to_world(SingingCave.STONES[opens[1]])
			EchoUI.open_stone(_scene, opens[1])
		"nook":
			_scene.walker.position = _scene.area.cell_to_world(SingingCave.front(opens[1]))
			EchoUI.open_nook(_scene, opens[1])
		"home":
			EchoUI.open_home(_scene)
	_screen = _tree.get_first_node_in_group(EchoUI.GROUP) as EchoUI
	if _screen == null:
		_problems.append("Couldn't open %s: '%s', panel open %s" % [opens, EchoUI.reach_problem(_scene, opens[0], opens[1]), QuestsUI.other_panel_open(_tree)])
	else:
		_screen.process_mode = Node.PROCESS_MODE_ALWAYS  # it hangs on the scene, which _out() stops
	# The scene says where its player stands once a frame, and the host asks for that.
	await _frames(3)


func _button(key: String) -> Button:
	for node: Node in _screen.find_children("*", "Button", true, false):
		if str(node.get_meta(&"station_key", "")) == key and not node.is_queued_for_deletion():
			return node as Button
	return null


func _press(key: String) -> void:
	var button: Button = _button(key)
	if button == null or button.disabled:
		_problems.append("Missing or disabled: " + key)
		return
	button.pressed.emit()
	await _frames(3)


func _shows(text: String) -> bool:
	for node: Node in _screen.find_children("*", "Label", true, false):
		if not node.is_queued_for_deletion() and (node as Label).text.contains(PlayerText.glue(text)):
			return true
	return false


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	_tree.root.push_input(key)


func _pad(button: JoyButton) -> void:
	var pad := InputEventJoypadButton.new()
	pad.button_index = button
	pad.pressed = true
	_tree.root.push_input(pad)


func _stick(axis: JoyAxis, way: float) -> void:
	for value: float in [0.2, 0.45, 0.62, 0.8, 0.95, 1.0, 1.0, 0.9, 0.7, 0.55, 0.4, 0.2, 0.0]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = axis
		motion.axis_value = value * way
		_tree.root.push_input(motion)


func _focused() -> String:
	var seen: Control = _tree.root.gui_get_focus_owner()
	return str(seen.get_meta(&"station_key", "")) if seen != null else ""


func _focus_to(key: String, by_pad: bool) -> void:
	for i: int in 10:
		if _focused() == key:
			return
		if by_pad:
			_pad(JOY_BUTTON_DPAD_DOWN)
		else:
			_key(KEY_DOWN)
	_problems.append("Couldn't step to %s from %s" % [key, _focused()])


## Steps to `key` and accepts it.
func _go(key: String, by_pad: bool) -> void:
	_focus_to(key, by_pad)
	if by_pad:
		_pad(JOY_BUTTON_A)
	else:
		_key(KEY_ENTER)
	await _frames(3)


func _now() -> Dictionary:
	return EchoCase.of(GameState.second_state)


# --- The room ---------------------------------------------------------------------

func test_the_nooks_are_holes_in_the_rock() -> String:
	return await _run(_nook_rock)


## Behind each curtain is a hole with a back, two sides, a floor and rock over it, and the room itself stands no
## block on any other rock cell: that rock is the merged floor's (CrawlGround).
func _nook_rock() -> void:
	var room: Node = _scene.find_child("SingingCaveRoom", true, false)
	var faces := PackedVector3Array()
	for part: MeshInstance3D in room.find_children("*", "MeshInstance3D", false, false):
		faces.append_array(part.global_transform * part.mesh.get_faces())
		var box: AABB = part.global_transform * part.mesh.get_aabb()
		var cell: Vector2i = _scene.area.world_to_cell(box.get_center())
		if box.size.x > 1.95 and box.size.z > 1.95 and cell not in SingingCave.NOOKS:
			_problems.append("The room has a block of its own at %s, on top of the rock there." % cell)
	var rock := TriangleMesh.new()
	rock.create_from_faces(faces)
	for nook: int in SingingCave.NOOKS.size():
		var out := Vector3(SingingCave.faces(nook).x, 0.0, SingingCave.faces(nook).y)
		var mid: Vector3 = _scene.area.cell_to_world(SingingCave.NOOKS[nook]) + Vector3.UP * 1.2
		# From the middle of the hole: where it looks, and how far off the rock should be there.
		for look: Array in [["back", -out, 0.9], ["left", out.cross(Vector3.UP), 0.88], ["right", Vector3.UP.cross(out), 0.88], ["top", Vector3.UP, 1.2], ["floor", Vector3.DOWN, 1.16]]:
			var hit: Dictionary = rock.intersect_ray(mid + Vector3(0.013, 0.011, 0.017), look[1])
			if hit.is_empty() or absf(mid.distance_to(hit.position) - float(look[2])) > 0.1:
				_problems.append("Nook %d has no %s where it should be: %s" % [nook, look[0], hit.get("position", "nothing")])
		var ahead: Dictionary = rock.intersect_ray(mid, out)
		if not ahead.is_empty() and mid.distance_to(ahead.position) < 1.9:  # Farther off is the cave's other side.
			_problems.append("Nook %d is walled up in front, at %s." % [nook, ahead.position])


func test_the_cave_is_built_and_e_opens_everything() -> String:
	return await _run(_room)


func _room() -> void:
	if _scene.find_child("SingingCaveRoom", true, false) == null or not CoopWalkers.is_in_area(GameState.local_player_id, SingingCave.ID):
		_problems.append("The cave should be built, with the player inside it.")
		return
	if _scene.readout_text() != "":
		_problems.append("The cave has no clock and no air to read: " + _scene.readout_text())
	_scene.tick_hazards(WalkAreaState.AIR_LIMIT_S + 1.0)
	if _scene.state.air_used_s != 0.0:
		_problems.append("Standing in the cave should cost nothing.")
	for face: String in FACES:
		_to(face)
		GameState.second_changed.emit()
		await _frames()
	_to("curtain")
	for spot: Array in [["stone", 0], ["stone", 1], ["stone", 2], ["nook", 0], ["nook", 1], ["nook", 2], ["nook", 3], ["nook", 4], ["nook", 5]]:
		_shut()
		_scene.walker.position = _scene.area.cell_to_world(SingingCave.STONES[spot[1]] if spot[0] == "stone" else SingingCave.front(spot[1]))
		await _frames()
		_scene.use_nearest()
		await _frames()
		var screen: EchoUI = _tree.get_first_node_in_group(EchoUI.GROUP) as EchoUI
		if screen == null or [screen.mode, screen.index] != spot:
			_problems.append("E at %s should open it, got %s" % [spot, [screen.mode, screen.index] if screen != null else "nothing"])


func test_both_laces_have_room_at_every_crossing() -> String:
	var cloth: TriangleMesh = SingingCaveArt.curtain_mesh(0, false, SingingCaveRoom.CLOTHS[0]).generate_triangle_mesh()
	for row: int in 4:
		var at := Vector3(0.002, 0.56 + row * 0.42, 0)
		var back: Dictionary = cloth.intersect_ray(at, Vector3.BACK)
		var front: Dictionary = cloth.intersect_ray(at + Vector3.BACK, Vector3.FORWARD)
		# Two cords 40 mm thick, seen through the gap between the panels.
		if back.is_empty() or front.is_empty() or front.position.z - back.position.z < 0.070:
			return "The laces overlap at crossing %d." % row
		# From the middle, each cord's near face comes first. Anything joining the two would hide it.
		var middle := Vector3(at.x, at.y, (front.position.z + back.position.z) * 0.5)
		var half: float = (front.position.z - back.position.z) * 0.5
		for way: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
			var near: Dictionary = cloth.intersect_ray(middle, way)
			if near.is_empty() or middle.distance_to(near.position) > half - 0.010:
				return "Something joins the laces at crossing %d: %.1f of %.1f mm." % [row, middle.distance_to(near.get("position", at)) * 1000.0, half * 1000.0]
	return ""


func test_the_tea_shows_inside_all_four_rims() -> String:
	for full: bool in [true, false]:
		var table: ArrayMesh = SingingCaveArt.tea_table_mesh(full)
		var shape: TriangleMesh = table.generate_triangle_mesh()
		var arrays: Array = table.surface_get_arrays(0)
		for cup: int in 4:
			var above := Vector3(0.32, 0.80, 0).rotated(Vector3.UP, -0.35 + cup * 1.27 + PI)
			var rim: Dictionary = shape.intersect_ray(above + Vector3.RIGHT * 0.060, Vector3.DOWN)
			var inside: Dictionary = shape.intersect_ray(above + Vector3(0.012, 0, 0.006), Vector3.DOWN)
			if inside.is_empty() or rim.is_empty():
				return "Cup %d has no rim or bottom." % cup
			var vertex: int = arrays[Mesh.ARRAY_INDEX][inside.face_index * 3]
			var tint: Color = arrays[Mesh.ARRAY_COLOR][vertex]
			var depth: float = rim.position.y - inside.position.y
			if not tint.is_equal_approx(SingingCaveArt.TEA_HI if full else SingingCaveArt.CREAM_LOW) or depth < 0.005 or (depth < 0.04) != full:
				return "Cup %d (full %s) shows %s at depth %f." % [cup, full, tint, depth]
	return ""


func test_the_nooks_show_what_the_case_says() -> String:
	return await _run(_nooks_show)


## The room with these curtains looked behind, Nana found behind `found` (-1 for not yet), and gone home or not.
func _behind(looked: Array, found: int, met: bool) -> void:
	_clean()
	var book: Dictionary = EchoCase.of(GameState.second_state)
	book.merge({"entered": true, "looked": looked, "found": found, "met": met}, true)
	if found >= 0:  # nobody finds her before all three stones are heard and marked
		var pings: Array = [[100, 50], [200, 40]]
		book.merge({"heard": [pings, pings, pings], "marks": [0, 0, 0], "round": 0}, true)
	GameState.second_state[EchoCase.KEY] = book
	GameState.second_changed.emit()
	await _frames()


## Each nook has the right curtain, its own find, and nothing that belongs to another state.
func _check_nooks(when: String, looked: Array, found: int, met: bool) -> void:
	var room: SingingCaveRoom = _scene.find_child("SingingCaveRoom", true, false)
	for nook: int in SingingCave.NOOKS.size():
		var piece: Node = room.get_node("Nook%d" % nook)
		var home: bool = nook == found
		var opened: bool = home or nook in looked
		var cloth: Mesh = (piece.get_node("Curtain") as MeshInstance3D).mesh
		var shut_cloth: Mesh = SingingCaveArt.curtain_mesh(nook, false, SingingCaveRoom.CLOTHS[nook])
		var open_cloth: Mesh = SingingCaveArt.curtain_mesh(nook, true, SingingCaveRoom.CLOTHS[nook])
		if shut_cloth == open_cloth or cloth != (open_cloth if opened else shut_cloth):
			_problems.append("%s: curtain %d should be %s." % [when, nook, "open" if opened else "shut"])
		var wanted: Dictionary[String, bool] = {
			"Find%d" % nook: opened and not home,
			"TeaTable": home,
			"Note": met if home else opened and nook in [2, 3, 5],
		}
		for part: String in wanted:
			if piece.has_node(part) != wanted[part]:
				_problems.append("%s: nook %d should %s %s." % [when, nook, "show" if wanted[part] else "not show", part])
		if home and piece.has_node("TeaTable"):
			var table := piece.get_node("TeaTable") as MeshInstance3D
			if table.mesh != SingingCaveArt.tea_table_mesh(not met) or table.mesh == SingingCaveArt.tea_table_mesh(met):
				_problems.append("%s: the cups should be %s." % [when, "empty" if met else "full"])
		var steam: Array[Node] = piece.get_children().filter(func(child: Node) -> bool: return child is MaybeShed.Puffs)
		if steam.size() != (1 if home and not met else 0):
			_problems.append("%s: nook %d has %d clouds of steam." % [when, nook, steam.size()])
		elif not steam.is_empty():
			var puffs := steam[0] as MaybeShed.Puffs
			if puffs.get_child_count() == 0 or puffs.is_visible_in_tree() == GameSettings.reduced_effects():
				_problems.append("%s: wrong steam visibility." % when)
		var figures: int = piece.get_children().filter(func(child: Node) -> bool: return child is NpcFigure).size()
		if figures != (1 if home and not met else 0):
			_problems.append("%s: nook %d has %d figures in it." % [when, nook, figures])
	if (room.nana != null) != (found >= 0 and not met):
		_problems.append("%s: the room is wrong about Nana being here." % when)


func _nooks_show() -> void:
	for book: Array in [["nothing looked at", [], -1, false], ["one wrong curtain", [3], -1, false], ["every curtain", [0, 1, 2, 3, 4, 5], -1, false],
			["Nana found", [2], HOME, false], ["Nana gone home", [2], HOME, true], ["shut again", [], -1, false]]:
		await _behind(book[1], book[2], book[3])
		_check_nooks(book[0], book[1], book[2], book[3])
	# A save read back in has to redraw the room by itself.
	var before: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
	await _behind([2], HOME, false)
	var saved: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
	await _behind([2], HOME, true)
	var gone: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
	await _behind([], -1, false)
	_loads(saved, "with Nana found")
	await _frames()
	_check_nooks("save with Nana found", [2], HOME, false)
	_loads(gone, "with Nana gone home")
	await _frames()
	_check_nooks("save with Nana gone home", [2], HOME, true)
	_loads(before, "with nothing looked at")
	await _frames()
	_check_nooks("save with nothing looked at", [], -1, false)


func _loads(farm: Dictionary, what: String) -> void:
	var problem: String = GameState.farm_from_dict(farm)
	if problem != "":
		_problems.append("The save %s didn't load: %s" % [what, problem])


func test_the_cave_stays_under_its_triangle_budget() -> String:
	return await _run(_budget)


## Keep the heavier of the shut curtain and the whole open display at each nook.
func _budget() -> void:
	var room: SingingCaveRoom = _scene.find_child("SingingCaveRoom", true, false)
	var shut: Array[int] = []
	await _behind([], -1, false)
	for piece: Node3D in room._nooks:
		shut.append(_triangles(piece))
	await _behind(range(shut.size()), -1, false)
	var looked: Array[int] = []
	var most: int = _triangles(room)
	for nook: int in shut.size():
		var opened: int = _triangles(room._nooks[nook])
		if opened > shut[nook]:
			looked.append(nook)
		else:
			most += shut[nook] - opened
	await _behind(looked, -1, false)
	if _triangles(room) != most:
		_problems.append("The heaviest mix of curtains should have %d triangles." % most)
	var figure: int = 0
	for found: int in SingingCave.NOOKS.size():
		var others: Array[int] = looked.duplicate()
		others.erase(found)
		await _behind(others, found, false)
		figure = _triangles(room.nana)
		most = maxi(most, _triangles(room) - figure)
		await _behind(others, found, true)
		most = maxi(most, _triangles(room))
	print("Singing Cave: %d triangles at its fullest, without Nana Bea (%d)" % [most, figure])
	if most > 50000:
		_problems.append("The cave has %d triangles, over 50000." % most)


static func _triangles(under: Node) -> int:
	var count: int = 0
	for part: MeshInstance3D in under.find_children("*", "MeshInstance3D", true, false):
		count += part.mesh.get_faces().size() / 3
	for many: MultiMeshInstance3D in under.find_children("*", "MultiMeshInstance3D", true, false):
		count += many.multimesh.mesh.get_faces().size() / 3 * many.multimesh.instance_count
	return count


# --- By keyboard and pad ------------------------------------------------------------

func test_the_whole_cave_by_keyboard() -> String:
	return await _run(_whole.bind(false))


func test_the_whole_cave_by_pad() -> String:
	return await _run(_whole.bind(true))


func _whole(by_pad: bool) -> void:
	_to("stone_new")
	var right: Array = EchoTest._right(HOME)
	for stone: int in EchoCase.STONES:
		await _open(["stone", stone])
		if _focused() != "listen":
			_problems.append("The screen should open on Listen, not '%s'." % _focused())
		await _go("listen", by_pad)
		if (_now().heard[stone] as Array).is_empty() or _screen.find_child("Peaks", true, false) == null or _screen._play_ms < 0.0:
			_problems.append("Listening should show the pings and play them.")
			return
		_focus_to("pick", by_pad)
		if by_pad:
			_pad(JOY_BUTTON_DPAD_RIGHT)
		else:
			_key(KEY_RIGHT)
		if _screen._peak != 1 or not _shows(SP811.integer(int(_now().heard[stone][1][0]))):
			_problems.append("One step right should be ping 2, with its time shown.")
		if by_pad:
			_pad(JOY_BUTTON_DPAD_LEFT)
		else:
			_key(KEY_LEFT)
		await _go("far" if int(right[stone]) == EchoCase.TOO_FAR else "believe", by_pad)
		if int(_now().marks[stone]) != int(right[stone]):
			_problems.append("Stone %d should be marked %s, got %s." % [stone, right[stone], _now().marks[stone]])
		if _focused() == "":
			_problems.append("A mark should not lose the focus.")
	if not _shows(EchoUI.line("ui_all_marked")):
		_problems.append("The last mark should send them to a curtain.")
	await _open(["nook", HOME])
	if not _shows(EchoUI.line("ui_fits_two")):
		_problems.append("Two marks should agree on her curtain.")
	await _go("unlace", by_pad)
	if int(_now().found) != HOME:
		_problems.append("She should be behind it: " + _screen._message.text)
		return
	await _turn(by_pad)
	if EchoCase.step(_now()) != "home" or not _shows(EchoUI.line("table_note")):
		_problems.append("The last page of tea should send her home.")
	_out(true)
	await _open(["home", 0])
	await _turn(by_pad)
	if EchoCase.step(_now()) != "done" or not _shows(EchoUI.line("home_done")):
		_problems.append("The last page by the ship should end it: %s '%s'" % [EchoCase.step(_now()), _screen._message.text if is_instance_valid(_screen) else "shut"])


## Every page to the end, and the button after it.
func _turn(by_pad: bool) -> void:
	for page: int in 12:
		if not is_instance_valid(_screen) or _button("next") == null:
			return
		await _go("next", by_pad)
	_problems.append("The pages never end.")


func test_a_wrong_curtain_shows_the_find_and_the_hint() -> String:
	return await _run(func() -> void:
		var opens: Array = _to("curtain_missed")
		await _open(opens)
		if not _shows(EchoCase.find_line(opens[1])) or not _shows(EchoCase.miss_line(_now())) or _button("unlace") != null:
			_problems.append("An open curtain should show what was behind it, the hint, and nothing to pull."))


func test_walking_off_shuts_it_and_a_closed_one_gives_the_player_back() -> String:
	return await _run(func() -> void:
		await _open(_to("stone_heard"))
		if not RoverController.input_blocked:
			_problems.append("The player should not walk about behind the screen.")
		_scene.walker.position = _scene.area.cell_to_world(SingingCave.SPAWN)
		await _frames(3)
		if is_instance_valid(_screen):
			_problems.append("Walking off should shut the screen.")
		await _open(_to("stone_heard"))
		_key(KEY_ESCAPE)
		await _frames(3)
		if is_instance_valid(_screen) or RoverController.input_blocked:
			_problems.append("Escape should shut it and let the player walk.")
		_to("table")
		_scene.walker.position = _scene.area.cell_to_world(SingingCave.STONES[0])
		if EchoUI.open_stone(_scene, 0):
			_problems.append("Once she is found, a stone only hums."))


# --- A guest ----------------------------------------------------------------------

func test_guest_presses_go_to_the_host() -> String:
	return await _run(_guest)


func _guest() -> void:
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		_asked.append([action, arguments])
		return { "ok": true, "line": "The host said so." }
	var shut: int = SingingCave.round_stone(HOME)
	for step: Array in [["stone_new", "listen"], ["stone_heard", "believe"], ["stone_heard", "far"], ["curtain_marked", "unlace"]]:
		var opens: Array = _to(step[0])
		GameState.second_secret = {}
		var before: Dictionary = _now()
		await _open(opens)
		await _press(step[1])
		if _screen._message.text != "The host said so." or _now() != before:
			_problems.append("The guest should see the host's reply and decide nothing at %s." % step[0])
	for face: String in ["tea", "home"]:
		await _open(_to(face))
		for page: int in 12:
			if _asked.back()[0] == StringName("echo_" + face):
				break
			await _press("next")
	var want: Array = [[&"echo_listen", [shut]], [&"echo_mark", [shut, 0]], [&"echo_mark", [shut, EchoCase.TOO_FAR]], [&"echo_look", [HOME]], [&"echo_tea", []], [&"echo_home", []]]
	if _asked != want:
		_problems.append("The guest's presses should go to the host: %s" % str(_asked))
	# The other player listens while this screen is open.
	await _open(_to("stone_new"))
	_to("stone_heard")
	GameState.second_changed.emit()
	await _frames()
	if _screen.find_child("Peaks", true, false) == null or _focused() == "":
		_problems.append("The guest should see the pings the host heard.")


func test_close_is_reached_while_busy() -> String:
	return await _run(_waiting)


func _waiting() -> void:
	FarmCommands.guest = true
	var answer: Array[bool] = [false]
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		while not answer[0]:
			await _tree.process_frame
		return { "ok": true, "line": "" }
	await _open(_to("stone_heard"))
	await _press("believe")
	if not _screen._busy:
		_problems.append("The screen should wait for the host.")
	var peak: int = _screen._peak
	for code: Key in [KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_TAB]:
		_screen._stops[0].grab_focus()
		_key(code)
		if not _screen._close.has_focus() or _screen._close.disabled:
			_problems.append("%s should reach Close while waiting." % OS.get_keycode_string(code))
	if _screen._peak != peak:
		_problems.append("The dial should not turn while waiting.")
	answer[0] = true
	await _frames(4)
	if _screen._busy or _button("believe").disabled:
		_problems.append("The screen should be free once the host answers.")


func test_one_push_of_the_stick_is_one_ping() -> String:
	return await _run(_sticks)


func _sticks() -> void:
	await _open(_to("stone_heard"))
	_focus_to("pick", true)
	var last: int = (_now().heard[_screen.index] as Array).size() - 1
	_stick(JOY_AXIS_LEFT_X, 1.0)
	if _screen._peak != 1:
		_problems.append("One push right should be the next ping, got %d." % _screen._peak)
	for i: int in 2:
		_stick(JOY_AXIS_LEFT_X, -1.0)
	if _screen._peak != 0:
		_problems.append("The dial should stop at the first ping, got %d." % _screen._peak)
	for i: int in last + 3:
		_stick(JOY_AXIS_LEFT_X, 1.0)
	if _screen._peak != last:
		_problems.append("The dial should stop at the last ping, got %d of %d." % [_screen._peak, last])
	_button("pick_less").pressed.emit()
	if _screen._peak != last - 1:
		_problems.append("The mouse's button should step back one ping.")
	var at: int = _screen._stops.find(_tree.root.gui_get_focus_owner())
	_stick(JOY_AXIS_LEFT_Y, 1.0)
	if _screen._stops.find(_tree.root.gui_get_focus_owner()) != at + 1 or _screen._peak != last - 1:
		_problems.append("One push down should move on one button and leave the dial alone.")
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	if _screen._stops.find(_tree.root.gui_get_focus_owner()) != at:
		_problems.append("One push up should come back one button.")


# --- Everything can be read ---------------------------------------------------------

func test_texts_fit_and_everything_can_be_read() -> String:
	return await _run(_fits)


func _fits() -> void:
	for logical: Vector2i in LOGICALS:
		for face: String in FACES:
			var opens: Array = _to(face)
			await _open(opens)
			var pages: int = 1
			if face == "tea" or face == "home":
				pages = ceili((EchoCase.tea_pages(_now()) if face == "tea" else EchoCase.home_pages()).size() / float(EchoUI.LINES_A_PAGE))
			_shut()
			var viewport := SubViewport.new()
			viewport.size = WINDOW
			viewport.size_2d_override = logical
			viewport.size_2d_override_stretch = true
			viewport.disable_3d = true
			_tree.root.add_child(viewport)
			var screen: EchoUI = shown(opens, _scene)
			viewport.add_child(screen)
			for page: int in pages:
				if screen._page != page:
					screen._turn_page()
				screen._message.text = PlayerText.glue(EchoCase.line("miss_loud"))
				await _frames(4)
				var why: String = _clipped(screen, viewport) if is_instance_valid(screen) else "it did not stay open"
				if why != "":
					_problems.append("%s page %d (%s): %s" % [face, page, logical, why])
			viewport.free()


## For test_text_size: the screen at `face` inside `holder`, with what `outside` says of it.
func shown_in(holder: Node, face: String, outside: Callable) -> String:
	var said: String = await _run(func() -> void:
		await _open(_to(face))
		_shut()
		var screen: EchoUI = shown(_last, _scene)
		holder.add_child(screen)
		await _frames(3)
		var why: String = outside.call(screen) if is_instance_valid(screen) else "it did not stay open"
		if why != "":
			_problems.append(why)
		if is_instance_valid(screen):
			screen.free())
	return said


static func shown(opens: Array, from: Node) -> EchoUI:
	var screen := EchoUI.new()
	screen.mode = opens[0]
	screen.index = opens[1]
	screen._from = from
	return screen


## Why some text on `screen` is cut, off the panel or can't be scrolled to, or "".
func _clipped(screen: EchoUI, viewport: SubViewport) -> String:
	var panel: Rect2 = screen._panel.get_global_rect()
	if not Rect2(Vector2.ZERO, viewport.get_visible_rect().size).encloses(panel):
		return "the panel %s is off the screen" % panel
	var notes: Control = null
	for child: Node in screen._side.get_children():
		if child is VBoxContainer and not child.is_queued_for_deletion():
			notes = child
	for control: Control in screen.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button or control.name in [&"Peaks", &"Plan"]):
			continue
		var home: Rect2 = notes.get_global_rect() if screen._side.is_ancestor_of(control) else panel
		if not home.grow(1.0).encloses(control.get_global_rect()):
			return "'%s' sits outside its place" % (control.get(&"text") if &"text" in control else control.name)
		if control.get_combined_minimum_size().y > control.size.y + 0.5 or control.get_combined_minimum_size().x > control.size.x + 0.5:
			return "'%s' is cut" % (control.get(&"text") if &"text" in control else control.name)
	if notes.size.x > screen._side.size.x + 0.5:
		return "the notes are wider than their place"
	if notes.size.y > screen._side.size.y + 0.5:
		screen._go_to(screen._close)
		var bar: VScrollBar = screen._side.get_v_scroll_bar()
		if bar.value + bar.page < notes.size.y - 1.0:
			return "Close should scroll to the end of the notes: %s of %s" % [bar.value + bar.page, notes.size.y]
	return ""

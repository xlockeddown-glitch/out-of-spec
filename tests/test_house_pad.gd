extends RefCounted
## The house by pad: a piece is placed, turned, moved and hung with the pad or the keys alone, what
## the house says stands in the dome's bottom line, and a companion that is home lies in the pet bed.

const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const Stays: GDScript = preload("res://tests/test_pad_stays.gd")
const Fixtures: GDScript = preload("res://tests/test_house_decor.gd")
const PaperPages: GDScript = preload("res://tests/test_paper_pages.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
const TABLE: String = "decor_shop_table"
const CHAIR: String = "decor_shop_chair"
const PRINT: String = "decor_shop_print"
const FRIEND: String = "player_2"

var _stays: RefCounted = Stays.new()
var _fixtures: RefCounted = Fixtures.new()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for i: int in count:
		await _tree().process_frame


## Runs `body(dome, house, wing)` in the real dome on a late farm, with every floor and room, an
## empty house, and the pad as the device in use.
func _in_the_dome(body: Callable, text_size: float = 1.0) -> String:
	return await TextSize.new()._at(text_size, func() -> String:
		return await _stays._on_a_late_farm(func(holder: Node) -> String:
			# The farm's own file of settings is another one: the size is the window's here.
			_tree().root.content_scale_factor = text_size
			GameState.house_state = House.default_state()
			GameState.house_state["tier"] = 3
			for room: String in House.BOUGHT_ROOMS:
				GameState.buy_house_room(room)
			GameState.decor_found = { TABLE: 20, CHAIR: 20, PRINT: 20 }
			var players: Array[String] = CoopSession.players.duplicate()
			Controls.last_device = Controls.Device.PAD
			Controls.pad_present_override = true
			var dome: Node = DOME.instantiate()
			holder.add_child(dome)
			await _frames()
			var problem: String = await body.call(dome, dome.get_node("UI/HouseUI"), dome.get_node("HouseWing"))
			for action: StringName in HouseWing.WAYS.values():
				Input.action_release(action)
			holder.remove_child(dome)
			dome.free()
			Clickable.hovered = null
			CoopSession.players.assign(players)
			Controls.last_device = Controls.Device.KEY
			Controls.pad_present_override = false
			Controls.reset_shown()
			return problem))


func _press(index: JoyButton) -> void:
	_stays._pads._pad(index)
	await _frames()


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await _frames()


func _push(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Opens the panel at `tab` on `floor_idx` and presses A on the row with `key`.
func _pick(house: HouseUI, wing: HouseWing, tab: int, floor_idx: int, key: String) -> String:
	if not house.visible:
		wing.opened.emit()
	house._look_at(floor_idx)
	house._show_tab(tab)
	await _frames()
	var button: Control = _stays._keyed(house, key)
	if button == null:
		return "No button '%s'." % key
	button.grab_focus()
	await _press(JOY_BUTTON_A)
	return ""


func _placed() -> Array:
	return GameState.house_state["pieces"]


func _hint(dome: Node) -> Label:
	return dome.get_node("%HintLabel")


## "" when the bottom line says `part`, whole on the screen and clear of the dome's card.
func _reads(dome: Node, part: String) -> String:
	var line: Label = _hint(dome)
	var box: Rect2 = line.get_global_rect()
	if not line.is_visible_in_tree() or not part in line.text:
		return "The bottom line should say '%s', not '%s'." % [part, line.text]
	if not line.get_viewport_rect().encloses(box) or line.get_line_count() * line.get_line_height() > box.size.y + 1.0:
		return "'%s' is cut off: %s on %s." % [line.text, box, line.get_viewport_rect().size]
	if box.intersects((dome.get_node("UI/StatusPanel") as Control).get_global_rect()):
		return "'%s' lies under the card." % line.text
	return ""


# --- The pad -----------------------------------------------------------------------

## Nothing but pad presses: each floor and each bought room, at each text size.
func test_a_pad_alone_furnishes_every_floor() -> String:
	for text_size: float in GameSettings.TEXT_SIZES:
		var problem: String = await _in_the_dome(func(dome: Node, house: HouseUI, wing: HouseWing) -> String:
			for floor_idx: int in House.floors(GameState.house_state):
				var wrong: String = await _furnish(dome, house, wing, floor_idx)
				if wrong != "":
					return "floor %d: %s" % [floor_idx, wrong]
			return "", text_size)
		if problem != "":
			return "Text size %.2f, %s" % [text_size, problem]
	return ""


func _furnish(dome: Node, house: HouseUI, wing: HouseWing, floor_idx: int) -> String:
	var room: Dictionary = House.floors(GameState.house_state)[floor_idx]
	var cells := Vector2i(int(room["w"]), int(room["h"]))
	var before: int = _placed().size()
	var problem: String = await _pick(house, wing, HouseUI.TAB_PLACE, floor_idx, "place " + TABLE)
	if problem != "":
		return problem
	if not wing.placing() or house.visible or _placed().size() != before:
		return "The A that chose PLACE only starts the placing."
	var start: Vector2i = (cells - House.footprint(TABLE, 0)) / 2
	if wing._cell != start or not wing._ghost.visible or wing._ghost_material.albedo_color != HouseWing.GHOST_OK:
		return "The ghost starts in the middle, %s, not at %s." % [start, wing._cell]
	problem = _reads(dome, "D-pad: move  ·  A: place  ·  X: turn  ·  B: back to the list")
	if problem != "":
		return problem
	# The words stand under the room, not on its front row.
	var front: Vector3 = HouseWing._floor_at(floor_idx) + Vector3(0.0, 0.0, cells.y * HouseWing.CELL_M)
	if wing._camera.unproject_position(wing.to_global(front)).y > _hint(dome).get_global_rect().end.y - _hint(dome).get_line_height():
		return "The bottom line lies on the floor."
	await _press(JOY_BUTTON_DPAD_LEFT)
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_DPAD_UP)
	if wing._cell != start + Vector2i.LEFT:
		return "Left, down and up should end one cell to the left, not at %s." % wing._cell
	await _press(JOY_BUTTON_X)
	if wing._rot != 1:
		return "X should turn it."
	await _press(JOY_BUTTON_A)
	if _placed().size() != before + 1 or wing.placing():
		return "A should place one table: %s." % [_placed()]
	var table: Dictionary = _placed()[-1]
	if table["cell"] != start + Vector2i.LEFT or table["rot"] != 1 or table["floor"] != floor_idx:
		return "The table stands at %s." % table
	# Moved: from its own place. At the edge it stops with all of it in the room.
	var at: Vector3i = House.address(table)
	problem = await _pick(house, wing, HouseUI.TAB_PLACED, floor_idx, "piece %d,%d,%d move" % [at.x, at.y, at.z])
	if problem != "":
		return problem
	if wing._cell != table["cell"] or wing._rot != 1:
		return "MOVE should start at its own place, not at %s." % wing._cell
	for i: int in cells.x + 1:
		await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_A)
	var size: Vector2i = House.footprint(TABLE, 1)
	if _placed()[-1]["cell"] != Vector2i(cells.x - size.x, table["cell"].y):
		return "The table should move to the right wall: %s." % [_placed()[-1]]
	# A print runs along the wall, and doesn't turn.
	problem = await _pick(house, wing, HouseUI.TAB_PLACE, floor_idx, "place " + PRINT)
	if problem != "":
		return problem
	if "turn" in wing.words():
		return "A wall piece can't be turned: '%s'." % wing.words()
	await _press(JOY_BUTTON_DPAD_DOWN)
	for i: int in cells.x:
		await _press(JOY_BUTTON_DPAD_LEFT)
	await _press(JOY_BUTTON_A)
	if _placed()[-1]["piece"] != PRINT or _placed()[-1]["cell"] != Vector2i.ZERO:
		return "The print should hang on the left end of the wall: %s." % [_placed()[-1]]
	# Refused, and it says why until the ghost moves.
	problem = await _pick(house, wing, HouseUI.TAB_PLACE, floor_idx, "place " + CHAIR)
	if problem != "":
		return problem
	for i: int in cells.x:
		await _press(JOY_BUTTON_DPAD_LEFT)
	for i: int in cells.y:
		await _press(JOY_BUTTON_DPAD_UP)
	before = _placed().size()
	await _press(JOY_BUTTON_A)
	if _placed().size() != before or not wing.placing() or wing._ghost_material.albedo_color != HouseWing.GHOST_BAD:
		return "On the print's cell the chair is refused."
	problem = _reads(dome, "Something is already there.")
	if problem != "":
		return problem
	await _frames(20)
	if _hint(dome).text != "Something is already there.":
		return "The refusal stays: '%s'." % _hint(dome).text
	if not wing._tag.visible or wing._tag.text != "Framed Print" and wing._tag.text != str(House.piece(PRINT)["name"]):
		return "The piece in the way is named, not '%s'." % wing._tag.text
	await _press(JOY_BUTTON_DPAD_DOWN)
	if _hint(dome).text != wing.words() or "already" in wing.words():
		return "The refusal goes when the ghost moves: '%s'." % _hint(dome).text
	# B: back on the row it left, in the dome.
	await _press(JOY_BUTTON_B)
	var focus: Control = house.get_viewport().gui_get_focus_owner()
	if wing.placing() or not house.visible or house.tab != HouseUI.TAB_PLACE or focus == null \
			or str(focus.get_meta(PadPlace.KEY, "")) != "place " + CHAIR or not focus.has_focus(true):
		return "B should bring the list back, on the chair's row (%s)." % [focus]
	if wing._floor != floor_idx or not house.get_viewport().get_camera_3d() == wing._camera:
		return "The list comes back beside the same floor."
	await _press(JOY_BUTTON_B)
	return "" if not house.visible and not wing._viewing and dome.is_inside_tree() else "The next B closes the list, and no more."


func test_a_trophy_is_hung_and_a_dish_stood_by_pad() -> String:
	return await _in_the_dome(func(_dome: Node, house: HouseUI, wing: HouseWing) -> String:
		var fish: String = _fixtures._catch(GameState, "tilapia", GameState.local_player_id)
		GameState.decor_found["decor_trophy_mount"] = 1
		GameState.decor_found["decor_dish_stand"] = 1
		for row: Array in [[HouseUI.TAB_FISH, "mount " + fish, "decor_trophy_mount"], [HouseUI.TAB_DISHES, "display reed_stew", "decor_dish_stand"]]:
			var problem: String = await _pick(house, wing, row[0], 0, row[1])
			if problem != "":
				return problem
			var from: Vector2i = wing._cell
			await _press(JOY_BUTTON_DPAD_RIGHT)
			await _press(JOY_BUTTON_A)
			if _placed().is_empty() or _placed()[-1]["piece"] != row[2] or _placed()[-1]["cell"] != from + Vector2i.RIGHT or (_placed()[-1]["extra"] as Dictionary).is_empty():
				return "%s should stand one cell to the right of %s: %s." % [row[2], from, _placed()]
		return "")


## A press is one cell. Held, it goes on until it is let go. The stick does the same.
func test_a_held_way_goes_on() -> String:
	return await _in_the_dome(func(_dome: Node, house: HouseUI, wing: HouseWing) -> String:
		await _pick(house, wing, HouseUI.TAB_PLACE, House.BOUGHT_ROOMS["long_room"]["floor"], "place " + CHAIR)
		for i: int in 14:
			await _press(JOY_BUTTON_DPAD_LEFT)
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_DPAD_RIGHT
		button.pressed = true
		for way: String in ["D-pad", "stick"]:
			var from: int = wing._cell.x
			if way == "D-pad":
				Input.parse_input_event(button)
				Input.flush_buffered_events()
			else:
				_push(JOY_AXIS_LEFT_X, 0.7)
				_push(JOY_AXIS_LEFT_X, 0.9)
				_push(JOY_AXIS_LEFT_Y, 0.8)
				_push(JOY_AXIS_LEFT_Y, 0.95)
			if wing._cell != Vector2i(from + 1, wing._cell.y):
				return "%s: one push is one cell, from %d to %s." % [way, from, wing._cell]
			wing._hold(HouseWing.HOLD_S * 0.9)
			if wing._cell.x != from + 1:
				return "%s: it waits before it goes on." % way
			wing._hold(HouseWing.HOLD_S * 0.1 + 0.001)
			wing._hold(HouseWing.AGAIN_S)
			if wing._cell.x != from + 3:
				return "%s: held it should have gone three cells, not %d." % [way, wing._cell.x - from]
			if way == "D-pad":
				button = button.duplicate()
				button.pressed = false
				Input.parse_input_event(button)
			else:
				_push(JOY_AXIS_LEFT_Y, 0.0)
				_push(JOY_AXIS_LEFT_X, 0.3)  # a worn stick rests a little off the middle
			Input.flush_buffered_events()
			wing._hold(HouseWing.HOLD_S * 2.0)
			await _frames()
			if wing._cell.x != from + 3:
				return "%s: let go, it stops." % way
		_push(JOY_AXIS_LEFT_X, 0.0)
		return "")


func test_the_arrows_do_the_same_and_the_mouse_takes_it_back() -> String:
	return await _in_the_dome(func(dome: Node, house: HouseUI, wing: HouseWing) -> String:
		Controls.last_device = Controls.Device.KEY
		wing.opened.emit()
		house._look_at(0)
		house._show_tab(HouseUI.TAB_PLACE)
		await _frames()
		(_stays._keyed(house, "place " + CHAIR) as Control).grab_focus()
		await _key(KEY_ENTER)
		var from: Vector2i = wing._cell
		if not wing.placing() or not wing._by_buttons or not _placed().is_empty():
			return "Picked with the keys, the keys steer it."
		var problem: String = _reads(dome, "Arrows: move  ·  Space: place  ·  Z: turn  ·  Esc: back to the list")
		if problem != "":
			return problem
		await _key(KEY_RIGHT)
		if wing._cell != from + Vector2i.RIGHT:
			return "The right arrow should step it: %s to %s." % [from, wing._cell]
		# The mouse moves, and has it. Then its click places as ever.
		var spot: Vector2 = wing._camera.unproject_position(wing.to_global(Vector3(1.5, 0.0, 2.5) * HouseWing.CELL_M))
		var move := InputEventMouseMotion.new()
		move.position = spot
		move.global_position = spot
		Input.parse_input_event(move)
		Input.flush_buffered_events()
		await _frames()
		if wing._by_buttons or "Click" not in wing.words():
			return "Moving the mouse should give it the ghost back: '%s'." % wing.words()
		await _key(KEY_UP)
		if not wing._by_buttons:
			return "An arrow takes it again."
		# A click while the ghost stands elsewhere only fetches it.
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = spot
		house.get_viewport().push_input(click, true)
		if not _placed().is_empty() or wing._by_buttons or wing._cell != Vector2i(1, 2):
			return "The first click brings the ghost to the mouse: %s, %s." % [wing._cell, _placed()]
		house.get_viewport().push_input(click, true)
		if _placed().size() != 1 or _placed()[0]["cell"] != Vector2i(1, 2) or wing.placing():
			return "The next one places it there: %s." % [_placed()]
		# With the mouse Esc goes back to the dome, as before.
		wing.start_placement(CHAIR, 0)
		await _key(KEY_ESCAPE)
		return "" if not wing.placing() and not house.visible and dome.is_inside_tree() else "Esc with the mouse goes to the dome.")


## `build_rotate` turns it, on whatever key or button the player has it.
func test_a_changed_key_turns_it_too() -> String:
	var kept: Array[InputEvent] = InputMap.action_get_events(&"build_rotate")
	var problem: String = await _in_the_dome(func(_dome: Node, _house: HouseUI, wing: HouseWing) -> String:
		wing.start_placement(TABLE, 0)
		await _key(KEY_R)
		if wing._rot != 0:
			return "R is no longer the key that turns."
		await _key(KEY_Z)
		if wing._rot != 1:
			return "Z should turn it."
		var changed := InputEventKey.new()
		changed.physical_keycode = KEY_T
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = JOY_BUTTON_Y
		InputMap.action_erase_events(&"build_rotate")
		InputMap.action_add_event(&"build_rotate", changed)
		InputMap.action_add_event(&"build_rotate", button)
		await _key(KEY_T)
		await _press(JOY_BUTTON_Y)
		await _press(JOY_BUTTON_X)
		if wing._rot != 3 or not "Y: turn" in wing.words():
			return "The player's own key and button turn it: turn %d, '%s'." % [wing._rot, wing.words()]
		# One that already moves, places or cancels here leaves X to turn.
		button.button_index = JOY_BUTTON_DPAD_UP
		InputMap.action_erase_events(&"build_rotate")
		InputMap.action_add_event(&"build_rotate", button)
		await _press(JOY_BUTTON_DPAD_UP)
		await _press(JOY_BUTTON_X)
		return "" if wing._rot == 0 and "X: turn" in wing.words() else "The D-pad still moves: turn %d, '%s'." % [wing._rot, wing.words()])
	InputMap.action_erase_events(&"build_rotate")
	for event: InputEvent in kept:
		InputMap.action_add_event(&"build_rotate", event)
	return problem


## A guest's host takes a moment: a second A places no second chair, and the refusal comes late.
func test_a_guest_waits_for_the_answer() -> String:
	return await _in_the_dome(func(dome: Node, house: HouseUI, wing: HouseWing) -> String:
		var asked: Array[int] = [0]
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
			asked[0] += 1
			await _frames(8)
			FarmCommands.guest = false
			var answer: Variant = FarmCommands.execute(GameState.local_player_id, action, arguments)
			FarmCommands.guest = true
			return answer
		await _pick(house, wing, HouseUI.TAB_PLACE, 0, "place " + CHAIR)
		await _press(JOY_BUTTON_A)
		await _press(JOY_BUTTON_A)
		if wing._refusal != "":
			return "The second press is not even asked: '%s'." % wing._refusal
		await _frames(12)
		if asked[0] != 1 or _placed().size() != 1 or wing.placing():
			return "Two presses, one chair: asked %d times, %s." % [asked[0], _placed()]
		await _pick(house, wing, HouseUI.TAB_PLACE, 0, "place " + CHAIR)
		await _press(JOY_BUTTON_A)
		await _frames(12)
		var problem: String = _reads(dome, "Something is already there.")
		FarmCommands.guest = false
		return problem if problem != "" or _placed().size() == 1 else "The second chair is refused.")


## A panel over the room has the buttons, and the dome's pick stays where it was.
func test_nothing_else_hears_the_pad_meanwhile() -> String:
	return await _in_the_dome(func(dome: Node, house: HouseUI, wing: HouseWing) -> String:
		var door: Clickable = null
		for item: Clickable in wing.get_node(^"HouseDoor").find_children("*", "Clickable", true, false):
			door = item
		var pointer: DomePadPointer = dome.get_node(^"DomePadPointer")
		dome.walk.position = Vector3(5.45, 0, -1.0)
		dome.walk.facing = Vector2.RIGHT
		await _frames()
		if dome.walk.target != door:
			return "Facing the house must pick the door."
		await _press(JOY_BUTTON_A)
		if not house.visible:
			return "Precondition: A on the door opens the panel."
		await _pick(house, wing, HouseUI.TAB_PLACE, 0, "place " + CHAIR)
		await _press(JOY_BUTTON_DPAD_LEFT)
		for value: float in [-0.65, -0.9, 0.0]:
			_push(JOY_AXIS_LEFT_X, value)
		await _frames()
		if pointer.selected != null or not pointer._stick_held.is_empty() or (dome.get("_verb_prompt") as VerbPrompt).visible:
			return "The dome's pick should rest while a piece is placed."
		var skills: SkillsUI = dome.get_node("UI").find_children("*", "SkillsUI", false, false)[0]
		var at: Vector2i = wing._cell
		skills.open()
		await _press(JOY_BUTTON_DPAD_LEFT)
		await _press(JOY_BUTTON_B)
		if wing._cell != at or not wing.placing() or skills.visible:
			return "With SKILLS open the buttons are its own: %s to %s, placing %s." % [at, wing._cell, wing.placing()]
		await _press(JOY_BUTTON_A)
		if _placed().size() != 1 or dome.walk.target != door or dome.walk.position != Vector3(5.45, 0, -1.0) or not pointer._stick_held.is_empty():
			return "Placed, the pad is on the door again: %s, %s at %s." % [_placed().size(), dome.walk.target, dome.walk.position]
		return "")


# --- What it says ------------------------------------------------------------------

func test_a_message_and_the_words_stand_together() -> String:
	return await _in_the_dome(func(dome: Node, house: HouseUI, wing: HouseWing) -> String:
		await _pick(house, wing, HouseUI.TAB_PLACE, 0, "place " + CHAIR)
		dome.call(&"_toast", "A line from the phone.")
		await _frames()
		var problem: String = _reads(dome, "A line from the phone.\n" + wing.words())
		wing.cancel_placement()
		await _frames()
		return problem if problem != "" or wing.words() == "" else "Nothing to say when nothing is placed.", 1.25)


func test_a_row_counts_what_stands_in_the_house() -> String:
	return await _in_the_dome(func(_dome: Node, _house: HouseUI, _wing: HouseWing) -> String:
		var chair: Dictionary = House.piece(CHAIR)
		for row: Array in [[0, 0, "You have none."], [2, 0, "You have 2."], [0, 3, "You have none in stock, 3 in the house."], [1, 3, "You have 1 in stock, 3 in the house."]]:
			GameState.decor_found = { CHAIR: row[0] }
			GameState.house_state["pieces"] = range(row[1]).map(func(i: int) -> Dictionary: return _fixtures._entry(CHAIR, Vector2i(i, 1)))
			if not HouseUI._piece_text(chair).ends_with(row[2]):
				return "%d in stock and %d standing: '%s'." % [row[0], row[1], HouseUI._piece_text(chair)]
		return "")


# --- The pet bed -------------------------------------------------------------------

func _own(player: String, species: String) -> void:
	GameState.player_pets[player] = { "owned": { species: "taming" }, "active": species, "help": false, "days": {} }


func _bed(wing: HouseWing, id: String, rot: int = 0) -> PetsAtHome:
	GameState.house_state["pieces"] = [_fixtures._entry(id, Vector2i(2, 1), rot)]
	GameState.house_changed.emit()
	return wing.find_children("*", "PetsAtHome", true, false)[0]


func test_a_pet_at_home_lies_in_the_bed() -> String:
	return await _in_the_dome(func(_dome: Node, _house: HouseUI, wing: HouseWing) -> String:
		var me: String = GameState.local_player_id
		GameState.player_pets = {}
		_own(me, "hen")
		_own(FRIEND, "tortoise")
		GameState.player_places = { me: [ZonePresence.DOME, 0], FRIEND: [ZonePresence.DOME, 0] }
		CoopSession.players.assign([me, FRIEND])
		for row: Array in [["decor_pet_bed", ["hen"]], ["decor_pet_bed_deluxe", ["hen", "tortoise"]]]:
			var bed: PetsAtHome = _bed(wing, row[0])
			if bed._shown != Array(row[1], TYPE_STRING, "", null) or bed.get_child_count() != row[1].size():
				return "%s should hold %s, not %s." % [row[0], row[1], bed._shown]
		var bed: PetsAtHome = wing.find_children("*", "PetsAtHome", true, false)[0]
		CoopWalkers._show_pet(me, "hen", "play", 0, false)
		bed.look()
		var playing := bed._shown.duplicate()
		CoopWalkers._show_pet(me, "hen", "", 0, false)
		bed.look()
		if playing != ["tortoise"] or bed._shown != ["hen", "tortoise"]:
			return "A hen playing in the dome should return to bed only after play."
		for step: Array in [
				["the host is on the farm", { me: [ZonePresence.FARM, 0], FRIEND: [ZonePresence.DOME, 0] }, ["tortoise"]],
				["both are on the farm", { me: [ZonePresence.FARM, 0], FRIEND: [ZonePresence.FARM, 0] }, []],
				["the friend is in a zone where no pet goes", { me: [ZonePresence.FARM, 0], FRIEND: ["olympus", 0] }, ["tortoise"]]]:
			GameState.player_places = step[1]
			bed.look()
			if bed._shown != Array(step[2], TYPE_STRING, "", null):
				return "When %s the bed holds %s, not %s." % [step[0], step[2], bed._shown]
		# In a cave that lets it in, it is along.
		GameState.player_places = { me: [ZonePresence.FARM, 0], FRIEND: [ZonePresence.FARM, 0] }
		for area: Array in [[MineCrawl.ID, []], [IceCrawl.ID, ["hen"]]]:
			CoopWalkers.in_area = { me: { "area": area[0], "pose": [0.0, 0.0, 0.0, 0.0, 0.0] } }
			bed.look()
			if bed._shown != Array(area[1], TYPE_STRING, "", null):
				return "With the host in %s the bed holds %s." % [area[0], bed._shown]
		CoopWalkers.in_area = {}
		# Swapped, and by itself: it looks every half second.
		GameState.player_places = { me: [ZonePresence.DOME, 0], FRIEND: [ZonePresence.FARM, 0] }
		_own(me, "two_rats")
		bed._process(PetsAtHome.LOOK_S)
		return "" if bed._shown == Array(["two_rats"], TYPE_STRING, "", null) else "The bed follows a swap: %s." % [bed._shown])


## Every companion on every spot: inside the bed, on its cushion, turned with it, and no larger
## than on the farm. Nothing in it can be clicked.
func test_every_companion_fits_its_bed() -> String:
	return await _in_the_dome(func(_dome: Node, _house: HouseUI, wing: HouseWing) -> String:
		var me: String = GameState.local_player_id
		GameState.player_pets = {}
		CoopSession.players.assign([me, FRIEND])
		GameState.player_places = { me: [ZonePresence.DOME, 0], FRIEND: [ZonePresence.DOME, 0] }
		for pet: Dictionary in DataManager.get_records(Pets.TABLE, "species"):
			for id: String in DecorLookFurniture.PET_SPOTS:
				for rot: int in 2:
					_own(me, pet["id"])
					_own(FRIEND, pet["id"])
					var bed: PetsAtHome = _bed(wing, id, rot)
					var spots: Array = DecorLookFurniture.PET_SPOTS[id]
					if bed.get_child_count() != spots.size() or not bed.find_children("*", "CollisionObject3D", true, false).is_empty():
						return "%s: %d in %s." % [pet["id"], bed.get_child_count(), id]
					for i: int in spots.size():
						var lying: Node3D = bed.get_child(i)
						lying.scale = Vector3.ONE
						var box: AABB = PetsAtHome._box_of(bed, lying)
						var half: Vector2 = Vector2(House.footprint(id, 0)) * HouseWing.CELL_M * 0.5
						if box.position.x < -half.x or box.end.x > half.x or box.position.z < -half.y - 0.02 or box.end.z > half.y + 0.02:
							return "%s sticks out of %s: %s." % [pet["id"], id, box]
						if box.position.y < 0.0 or box.position.y > float(spots[i][0].y) or box.end.y < float(spots[i][0].y) + 0.05 or box.end.y > 0.75:
							return "%s lies at the wrong height in %s: %s." % [pet["id"], id, box]
		return "")


func test_it_breathes_unless_effects_are_reduced() -> String:
	return await _in_the_dome(func(_dome: Node, _house: HouseUI, wing: HouseWing) -> String:
		_own(GameState.local_player_id, "goat")
		GameSettings.set_reduced_effects(true)
		var bed: PetsAtHome = _bed(wing, "decor_pet_bed")
		bed._process(PetsAtHome.BREATH_S * 0.25)
		if (bed.get_child(0) as Node3D).scale != Vector3.ONE:
			return "With reduced effects it lies still."
		GameSettings.set_reduced_effects(false)
		var held: bool = GameClock.paused
		var pace: float = GameClock.seconds_per_day
		GameClock.seconds_per_day = GameClock.DEFAULT_SECONDS_PER_DAY
		GameClock.paused = true
		bed._clock_s = 0.0
		bed._process(PetsAtHome.BREATH_S * 0.25)
		var frozen: float = (bed.get_child(0) as Node3D).scale.y
		GameClock.paused = false
		bed._process(PetsAtHome.BREATH_S * 0.25)
		var up: float = (bed.get_child(0) as Node3D).scale.y
		GameClock.paused = held
		GameClock.seconds_per_day = pace
		if frozen != 1.0:
			return "With the clock paused it lies still."
		return "" if is_equal_approx(up, 1.0 + PetsAtHome.BREATH) else "A breath lifts its back: %.3f." % up)


## Where you are and what the pad is on must not look alike: the open section is filled dark, the ring is an
## outline around a light key.
func test_the_open_section_does_not_look_like_the_ring() -> String:
	return await _in_the_dome(func(_dome: Node, house: HouseUI, _wing: HouseWing) -> String:
		house.open()
		await _frames()
		if PaperTheme.ring().draw_center:
			return "The focus ring must be an outline only."
		for tab: int in house._tab_buttons.size():
			var key: Button = house._tab_buttons[tab]
			var open: Color = (key.get_theme_stylebox(&"disabled") as StyleBoxFlat).bg_color
			var ink: Color = key.get_theme_color(&"font_disabled_color")
			for other: Button in house._tab_buttons:
				var light: Color = (other.get_theme_stylebox(&"normal") as StyleBoxFlat).bg_color
				if PaperPages._contrast(open, light) < 3.0:
					return "%s open looks like %s closed." % [key.text, other.text]
			if PaperPages._contrast(ink, open) < 4.5:
				return "%s is hard to read when it is open." % key.text
		return "")

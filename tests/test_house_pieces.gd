extends RefCounted
## The 55 older decor pieces have looks of their own (DecorLookFurniture, DecorLookFinds), the
## three old floors are seen at a slant, a piece's name shows only when it is pointed at or
## picked in the list, and things may stand on a rug.

const Rooms = preload("res://tests/test_house_rooms.gd")
const Fixtures = Rooms.Fixtures
const GameStateScript = Fixtures.GameStateScript
const ME: String = Fixtures.ME
const CHAIR: String = "decor_shop_chair"
const RUG: String = "decor_shop_rug"
const MAT: String = "decor_braided_floor_mat"
## The colors that mean a reading (README, Palette), and how far off a piece's own must stay.
const READINGS: Array[Color] = [Color("#38E1C6"), Color("#F5A623"), Color("#FF5A5F")]
const FAR_ENOUGH: float = 0.2
const FISH: Dictionary = { "species": "tilapia", "length_cm": 31.0, "weight_kg": 0.6, "stars": 3 }

var _rooms := Rooms.new()
var _fixtures := Fixtures.new()


func _old() -> Array[String]:
	return House.piece_ids().filter(func(id: String) -> bool: return not DecorLook.HEIGHTS.has(id) and not DecorLookBricks.HEIGHTS.has(id))


func _extra(id: String) -> Dictionary:
	return { "trophy": FISH, "dish": { "dish": "reed_stew" } }.get(House.piece(id)["kind"], {})


## All shapes of an older piece as [transform, color], the lit ones too.
func _parts(id: String, extra: Dictionary) -> Array:
	var root := Node3D.new()
	var shapes := DecorLook.Shapes.new()
	if DecorLookFurniture.HEIGHTS.has(id):
		DecorLookFurniture.build(id, root, shapes, extra)
	else:
		DecorLookFinds.build(id, root, shapes, extra)
	root.free()
	return shapes._boxes + shapes._rods + shapes._balls + shapes.lit()._boxes + shapes.lit()._rods + shapes.lit()._balls


# --- The looks ---------------------------------------------------------------------

func test_every_piece_has_a_look_of_its_own_in_quiet_colors() -> String:
	var seen: Dictionary = {}
	if _old().size() < 55 or DecorLookFurniture.HEIGHTS.size() + DecorLookFinds.HEIGHTS.size() != _old().size():
		return "%d older pieces, %d looks." % [_old().size(), DecorLookFurniture.HEIGHTS.size() + DecorLookFinds.HEIGHTS.size()]
	for id: String in _old():
		var parts: Array = _parts(id, _extra(id))
		if parts.size() < 5:
			return "%s is made of %d shapes." % [id, parts.size()]
		if seen.has(parts.hash()):
			return "%s looks like %s." % [id, seen[parts.hash()]]
		seen[parts.hash()] = id
		for part: Array in parts:
			var color: Color = part[1]
			for reading: Color in READINGS:
				var off := Vector3(color.r - reading.r, color.g - reading.g, color.b - reading.b)
				if off.length() < FAR_ENOUGH:
					return "%s has #%s, too near the reading color #%s." % [id, color.to_html(false), reading.to_html(false)]
	return ""


## Placed by the wing at each turn: over its own cells, on the floor or flat on the wall.
func test_every_piece_stays_on_its_cells_at_each_turn() -> String:
	return await _rooms._in_the_house(func(_house: HouseUI, wing: HouseWing) -> String:
		GameState.player_pets = {}  # The bed alone, with nobody in it.
		for id: String in _old():
			var row: Dictionary = House.piece(id)
			for rot: int in 4:
				var size: Vector2i = House.footprint(id, rot)
				wing._add_piece({ "piece": id, "cell": Vector2i.ZERO, "rot": rot, "floor": 0, "by": ME, "extra": _extra(id) })
				var node: Node3D = wing._pieces_root.get_child(-1)
				var box: AABB = _rooms._around(node)
				var middle: Vector3 = box.get_center()
				var tall: float = DecorLook.height(id) * node.get_child(0).scale.y
				node.free()
				var cells: Vector2 = Vector2(size) * HouseWing.CELL_M
				if box.position.x < -0.02 or box.position.z < -0.02 or box.end.x > cells.x + 0.02 or box.end.z > cells.y + 0.02:
					return "%s, turn %d, sticks out of its cells %s: %s." % [id, rot, cells, box]
				if absf(box.size.y - tall) > 0.06:
					return "%s is %.2f high, its ghost %.2f." % [id, box.size.y, tall]
				if row["surface"] == "wall" and (box.end.z > 0.3 or absf(middle.y - HouseWing.WALL_Y) > 0.08):
					return "%s, turn %d, should hang flat on the wall: %s." % [id, rot, box]
				if row["surface"] == "floor" and absf(box.position.y) > 0.02:
					return "%s should stand on the floor: %s." % [id, box]
		return "")


func test_no_older_piece_has_a_light_of_its_own() -> String:
	for id: String in _old():
		var look: Node3D = DecorLook.build(id, _extra(id))
		var lights: int = look.find_children("*", "Light3D", true, false).size()
		look.free()
		if lights > 0:
			return "%s has %d lights: what glows does it in its material." % [id, lights]
	return ""


func test_mounts_and_stands_show_what_they_hold() -> String:
	for id: String in ["decor_trophy_mount", "decor_trophy_plaque"]:
		var bare: int = _parts(id, {}).size()
		for species: StringName in Fishing.species_ids():
			var held: Dictionary = FISH.merged({ "species": String(species) }, true)
			if _parts(id, held).size() <= bare:
				return "%s shows no %s." % [id, species]
		var look: Node3D = DecorLook.build(id, FISH)
		var tag: Label3D = look.get_node(^"Length")
		var text: String = tag.text
		look.free()
		if text != "31.0 cm":
			return "%s says '%s'." % [id, text]
	# A long fish is drawn longer than a short one.
	var ends: Array[float] = []
	for length: float in [30.0, 90.0]:
		var end: float = 0.0
		for part: Array in _parts("decor_trophy_mount", FISH.merged({ "length_cm": length, "stars": 0 }, true)).filter(func(one: Array) -> bool: return (one[0] as Transform3D).origin.z > 0.08):
			end = maxf(end, absf((part[0] as Transform3D).origin.x))
		ends.append(end)
	if ends[1] < ends[0] * 2.0:
		return "90 cm should be three times as long as 30 cm: %s." % [ends]
	for id: String in ["decor_dish_stand", "decor_dish_cabinet"]:
		var bare: int = _parts(id, {}).size()
		for dish: String in Cooking.recipe_ids():
			if _parts(id, { "dish": dish }).size() <= bare:
				return "%s shows no %s." % [id, dish]
	return ""


func test_the_brass_clock_shows_the_farms_time() -> String:
	var clock: Node3D = DecorLook.build("decor_quest_clock")
	var hands: Node = clock.get_node_or_null(^"Hands")
	var right: bool = hands is DecorLook.Hands
	clock.free()
	return "" if right else "The brass clock should have the grandfather clock's hands."


# --- The old floors ----------------------------------------------------------------

func test_every_cell_of_an_old_floor_can_be_pointed_at() -> String:
	for text_size: float in GameSettings.TEXT_SIZES:
		for tier: int in House.TIER_PRICES.size():
			var problem: String = await _every_cell(text_size, tier)
			if problem != "":
				return "Text size %.2f, tier %d, %s" % [text_size, tier, problem]
	return ""


func _every_cell(text_size: float, tier: int) -> String:
	return await _rooms._in_the_house(func(house: HouseUI, wing: HouseWing) -> String:
		GameState.house_state["tier"] = tier
		GameState.house_changed.emit()
		await _rooms._stays._frames()
		var view: Vector2 = house.get_viewport_rect().size
		var beside: float = HouseUI.PANEL_WIDTH + HouseUI.PANEL_MARGIN
		for covered: float in [beside, 0.0]:
			for floor_idx: int in House.rooms(tier):
				wing.view_floor(floor_idx, covered)
				var room: Dictionary = House.rooms(tier)[floor_idx]
				for x: int in int(room["w"]):
					for y: int in int(room["h"]):
						for off: Vector2 in [Vector2(0.06, 0.06), Vector2(0.5, 0.5), Vector2(0.94, 0.94)]:
							var at: Vector3 = HouseWing._floor_at(floor_idx) + Vector3(x + off.x, 0.0, y + off.y) * HouseWing.CELL_M
							var screen: Vector2 = wing._camera.unproject_position(wing.to_global(at))
							if not Rect2(covered, 0, view.x - covered, view.y).has_point(screen) or wing.cell_at_screen(screen) != Vector2i(x, y):
								return "floor %d: cell %d,%d is out of reach at %s." % [floor_idx, x, y, screen]
					var on_wall: Vector2 = wing._camera.unproject_position(wing.to_global(HouseWing._floor_at(floor_idx) + Vector3((x + 0.5) * HouseWing.CELL_M, HouseWing.WALL_Y, 0.0)))
					if on_wall.y < 0.0 or wing._pointed_cell(on_wall, true) != Vector2i(x, 0) or wing._pointed_cell(on_wall, false).y >= 0:
						return "floor %d: a wall piece over cell %d can't be pointed at." % [floor_idx, x]
				for root: Node in [wing._rooms_root, wing._pieces_root]:
					for child: Node3D in root.get_children():
						if child.visible and int(child.get_meta(&"floor")) != floor_idx:
							return "floor %d: %s of another floor shows." % [floor_idx, child.name]
		return "", text_size)


func _click(wing: HouseWing, screen: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button
	click.pressed = true
	click.position = screen
	wing.get_viewport().push_input(click, true)
	await _rooms._stays._frames()


func _screen(wing: HouseWing, cell: Vector2i, floor_idx: int, up: float = 0.0) -> Vector2:
	return wing._camera.unproject_position(wing.to_global(HouseWing._floor_at(floor_idx) + Vector3((cell.x + 0.5) * HouseWing.CELL_M, up, (cell.y + 0.5) * HouseWing.CELL_M)))


## Placed, turned and moved with the mouse on each old floor, at each text size.
func test_placing_turning_and_moving_at_the_slant() -> String:
	for text_size: float in GameSettings.TEXT_SIZES:
		var problem: String = await _rooms._in_the_house(func(house: HouseUI, wing: HouseWing) -> String:
			GameState.house_state = House.default_state()
			GameState.house_state["tier"] = 3
			GameState.decor_found["decor_shop_table"] = 3
			GameState.decor_found["decor_shop_print"] = 3
			GameState.house_changed.emit()
			house.hide()
			for floor_idx: int in 3:
				var placed: Array = GameState.house_state["pieces"]
				wing.start_placement("decor_shop_table", floor_idx)
				var turn := InputEventKey.new()
				turn.keycode = KEY_Z  # build_rotate
				turn.pressed = true
				wing.get_viewport().push_input(turn, true)
				wing._update_ghost(_screen(wing, Vector2i(7, 2), floor_idx))
				if wing._ghost_material.albedo_color != HouseWing.GHOST_OK or not wing._ghost_look.visible \
						or not is_equal_approx(wing._ghost_look.rotation.y, -PI * 0.5) or not wing._ghost_look.position.is_equal_approx(wing._ghost.position * Vector3(1, 0, 1) + Vector3(0, HouseWing._floor_at(floor_idx).y, 0)):
					return "Floor %d: the ghost should be the turned table, in place." % floor_idx
				await _click(wing, _screen(wing, Vector2i(7, 2), floor_idx))
				if placed.is_empty() or placed[-1]["cell"] != Vector2i(7, 2) or placed[-1]["rot"] != 1 or placed[-1]["floor"] != floor_idx or wing.placing():
					return "Floor %d: a click should place the turned table: %s." % [floor_idx, placed]
				wing.start_placement("decor_shop_print", floor_idx)
				await _click(wing, wing._camera.unproject_position(wing.to_global(HouseWing._floor_at(floor_idx) + Vector3(2.5 * HouseWing.CELL_M, HouseWing.WALL_Y, 0))))
				if placed[-1]["piece"] != "decor_shop_print" or placed[-1]["cell"] != Vector2i(2, 0):
					return "Floor %d: a click on the wall should hang the print: %s." % [floor_idx, placed]
				wing.start_move("decor_shop_table", Vector3i(7, 2, floor_idx), floor_idx, 0)
				await _click(wing, _screen(wing, Vector2i(3, 1), floor_idx))
				if placed[-2]["cell"] != Vector2i(3, 1) or placed[-2]["rot"] != 0:
					return "Floor %d: the table should move: %s." % [floor_idx, placed]
			return "", text_size)
		if problem != "":
			return "Text size %.2f, %s" % [text_size, problem]
	return ""


# --- Names -------------------------------------------------------------------------

func test_a_name_shows_only_for_the_piece_pointed_at() -> String:
	return await _rooms._in_the_house(func(house: HouseUI, wing: HouseWing) -> String:
		var tall: String = "decor_shop_wardrobe"
		GameState.house_state = House.default_state()
		GameState.house_state["tier"] = 3
		GameState.house_state["pieces"] = [_fixtures._entry(tall, Vector2i(2, 1)), _fixtures._entry(CHAIR, Vector2i(6, 3)),
			_fixtures._entry(CHAIR, Vector2i(1, 1), 0, 1), _fixtures._entry("decor_trophy_mount", Vector2i(5, 0))]
		GameState.house_state["pieces"][3]["extra"] = FISH
		GameState.house_changed.emit()
		house.open()
		house._look_at(0)
		if wing._tag.visible:
			return "No name before anything is pointed at."
		var move := InputEventMouseMotion.new()
		# The top of the wardrobe is over the cells behind it, and it is still the wardrobe.
		for row: Array in [[_screen(wing, Vector2i(2, 1), 0, 1.8), "Wardrobe"], [_screen(wing, Vector2i(6, 3), 0, 0.4), "Chair"],
				[_screen(wing, Vector2i(0, 4), 0), ""], [_screen(wing, Vector2i(5, 0), 0, HouseWing.WALL_Y), "Fish trophy: tilapia, 31.0 cm, 0.6 kg, 3 stars"]]:
			move.position = row[0]
			wing.get_viewport().push_input(move, true)
			await _rooms._stays._frames(3)
			if wing._tag.visible != (row[1] != "") or wing._tag.visible and wing._tag.text != row[1]:
				return "Pointing at '%s' shows '%s' (%s)." % [row[1], wing._tag.text, wing._tag.visible]
			if wing._tag.visible:
				var half: float = wing._tag.font.get_string_size(wing._tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, HouseWing.TAG_PX).x * 0.5
				var at: Vector2 = wing._camera.unproject_position(wing._tag.global_position)
				if at.x - half < HouseUI.PANEL_WIDTH or at.x + half > house.get_viewport_rect().size.x or at.y < 0.0:
					return "'%s' runs out of the picture at %s." % [row[1], at]
		# Then the list, as a pad goes through it: the focus counts until the pointer moves again.
		house._show_tab(HouseUI.TAB_PLACED)
		await _rooms._stays._frames()
		for row: Array in [["piece 2,1,0 move", "Wardrobe"], ["piece 6,3,0 remove", "Chair"], ["piece 1,1,1 move", ""]]:
			(_rooms._stays._keyed(house, row[0]) as Button).grab_focus()
			await _rooms._stays._frames(3)
			if wing._tag.visible != (row[1] != "") or wing._tag.visible and wing._tag.text != row[1]:
				return "With '%s' picked the name is '%s' (%s)." % [row[0], wing._tag.text, wing._tag.visible]
		(_rooms._stays._keyed(house, "piece 2,1,0 move") as Button).grab_focus()
		await _rooms._stays._frames(3)
		house.hide()
		await _rooms._stays._frames(3)
		for label: Node in wing.find_children("*", "Label3D", true, false):
			if label.name != &"Title" and (label as Label3D).is_visible_in_tree():
				return "From the dome '%s' still shows." % (label as Label3D).text
		return "")


# --- On a rug ----------------------------------------------------------------------

func test_a_chair_stands_on_a_rug_and_each_can_be_taken() -> String:
	var problems: Array[String] = []
	for rug_first: bool in [true, false]:
		var gs: GameStateScript = _rooms._farm()
		_fixtures._level(gs, "decorating", 60)
		gs.decor_found = { CHAIR: 2, RUG: 1, MAT: 1, "decor_shop_curtain": 1 }
		for id: String in ([RUG, CHAIR] if rug_first else [CHAIR, RUG]):
			_fixtures._expect(problems, gs.place_decor(id, Vector3i.ZERO, 0, ME), "")
		_fixtures._expect(problems, gs.place_decor("decor_shop_curtain", Vector3i(1, 0, 0), 0, ME), "")
		_fixtures._expect(problems, gs.place_decor(CHAIR, Vector3i.ZERO, 0, ME), "Something is already there.")
		_fixtures._expect(problems, gs.place_decor(MAT, Vector3i(1, 1, 0), 0, ME), "Something is already there.")
		_fixtures._expect(problems, House.slots_used(gs.house_state), 3)
		# Saved and loaded.
		var other: GameStateScript = _fixtures._state()
		_fixtures._expect(problems, other.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict()))), "")
		_fixtures._expect(problems, other.house_state, gs.house_state)
		# The rug's own place is the rug, its cells are what stands on them.
		var under := Vector3i(0, 0, House.UNDERFOOT)
		_fixtures._expect(problems, other.move_decor(under, Vector3i(3, 2, 0), 0, ME), "")
		_fixtures._expect(problems, _where(other, RUG), Vector2i(3, 2))
		_fixtures._expect(problems, _where(other, CHAIR), Vector2i.ZERO)
		_fixtures._expect(problems, other.move_decor(Vector3i.ZERO, Vector3i(4, 3, 0), 0, ME), "")
		_fixtures._expect(problems, _where(other, CHAIR), Vector2i(4, 3))
		_fixtures._expect(problems, other.remove_decor(under, ME), "Nothing is placed there.")
		_fixtures._expect(problems, other.remove_decor(Vector3i(4, 3, 0), ME), "")
		_fixtures._expect(problems, other.decor_stock(CHAIR), 2)
		_fixtures._expect(problems, other.remove_decor(Vector3i(4, 3, 0), ME), "")
		_fixtures._expect(problems, other.decor_stock(RUG), 1)
		_fixtures._expect(problems, gs.remove_decor(under, ME), "")
		_fixtures._expect(problems, _where(gs, CHAIR), Vector2i.ZERO)
		_fixtures._done(other)
		_fixtures._done(gs)
	return "\n".join(problems)


func _where(gs: GameStateScript, id: String) -> Variant:
	for entry: Dictionary in gs.house_state["pieces"]:
		if entry["piece"] == id:
			return entry["cell"]
	return null


## In the panel's list both rows are there, and each REMOVE takes its own. A right-click while
## placing takes what is pointed at.
func test_the_list_and_a_right_click_tell_the_rug_from_the_chair() -> String:
	return await _rooms._in_the_house(func(house: HouseUI, wing: HouseWing) -> String:
		for way: String in ["list", "right-click"]:
			GameState.house_state = House.default_state()
			GameState.house_state["pieces"] = [_fixtures._entry(CHAIR, Vector2i(2, 2)), _fixtures._entry(RUG, Vector2i(2, 2))]
			GameState.decor_found = { "decor_shop_stool": 1 }
			GameState.house_changed.emit()
			if way == "list":
				house.open()
				house._show_tab(HouseUI.TAB_PLACED)
				await _rooms._stays._frames()
				_rooms._press(house, "piece 2,2,%d remove" % House.UNDERFOOT)
				await _rooms._stays._frames()
				if GameState.decor_found.get(RUG, 0) != 1 or GameState.decor_found.has(CHAIR):
					return "REMOVE on the rug's row should take the rug: %s." % GameState.decor_found
				continue
			house.hide()
			wing.start_placement("decor_shop_stool", 0)
			await _click(wing, _screen(wing, Vector2i(2, 2), 0, 0.45), MOUSE_BUTTON_RIGHT)
			if GameState.decor_found.get(CHAIR, 0) != 1 or GameState.decor_found.has(RUG):
				return "A right-click on the chair should take the chair: %s." % GameState.decor_found
			await _click(wing, _screen(wing, Vector2i(2, 2), 0), MOUSE_BUTTON_RIGHT)
			if GameState.decor_found.get(RUG, 0) != 1:
				return "Then the rug: %s." % GameState.decor_found
			wing.cancel_placement()
		return "")


func test_guest_remove_move_and_right_click_send_the_piece_shown() -> String:
	return await _rooms._in_the_house(func(house: HouseUI, wing: HouseWing) -> String:
		GameState.house_state = House.default_state()
		GameState.house_state["pieces"] = [_fixtures._entry(CHAIR, Vector2i(2, 2)), _fixtures._entry(RUG, Vector2i(2, 2))]
		GameState.house_changed.emit()
		var sent: Array = []
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, args: Array) -> String:
			sent.append([action, args.duplicate()])
			return ""
		house._show_tab(HouseUI.TAB_PLACED)
		_rooms._press(house, "piece 2,2,%d remove" % House.UNDERFOOT)
		_rooms._press(house, "piece 2,2,0 move")
		if not wing.placing():
			return "MOVE did not pick up the chair."
		wing._update_ghost(_screen(wing, Vector2i(3, 1), 0))
		var confirm := InputEventAction.new()
		confirm.action = &"ui_accept"
		confirm.pressed = true
		wing.get_viewport().push_input(confirm, true)
		wing.start_placement("decor_shop_stool", 0)
		await _click(wing, _screen(wing, Vector2i(2, 2), 0, 0.45), MOUSE_BUTTON_RIGHT)
		wing.cancel_placement()
		if sent != [
			[&"remove_decor", [Vector3i(2, 2, House.UNDERFOOT), RUG]],
			[&"move_decor", [Vector3i(2, 2, 0), Vector3i(3, 1, 0), 0, CHAIR]],
			[&"remove_decor", [Vector3i(2, 2, 0), CHAIR]],
		]:
			return "House controls sent the wrong pieces: %s" % [sent]
		return "")


# --- A full house --------------------------------------------------------------------

## Only what changed is built anew, and the house still shows what the farm holds.
func test_a_change_builds_only_the_piece_it_is_about() -> String:
	return await _rooms._in_the_house(func(_house: HouseUI, wing: HouseWing) -> String:
		GameState.house_state = House.default_state()
		GameState.house_state["pieces"] = [_fixtures._entry(CHAIR, Vector2i(0, 1)), _fixtures._entry(CHAIR, Vector2i(1, 1)), _fixtures._entry(RUG, Vector2i(2, 1))]
		GameState.house_changed.emit()
		var room: Node = wing._rooms_root.get_child(0)
		var before: Array[Node] = wing._pieces_root.get_children()
		if before.size() != 3:
			return "Three pieces should stand there: %d." % before.size()
		if GameState.move_decor(Vector3i(1, 1, 0), Vector3i(5, 3, 0), 2) != "" or GameState.remove_decor(Vector3i(2, 1, 0)) != "":
			return "Setup: the move and the removal."
		var after: Array[Node] = wing._pieces_root.get_children()
		if after.size() != 2 or after[0] != before[0] or after[1] == before[1] or wing._rooms_root.get_child(0) != room:
			return "The first chair and the room should be the same nodes: %s, then %s." % [before, after]
		if after[1].get_meta(&"at") != Vector3i(5, 3, 0) or not is_equal_approx((after[1].get_child(0) as Node3D).rotation.y, -PI):
			return "The moved chair should stand turned in its new place."
		GameState.house_state["tier"] = 1
		GameState.house_changed.emit()
		return "" if wing._rooms_root.get_child(0) != room and wing._pieces_root.get_child(0) == before[0] else "A new tier builds the room anew and no piece.")

extends RefCounted
## The rooms of the house that credits alone buy (House.BOUGHT_ROOMS): buying, their own places,
## moving in and out, Decorating XP, saves, a guest, the ROOMS page, the slanted view and the
## dear pieces. Every size, price and count is read from House and data/decor.json.

const Fixtures = preload("res://tests/test_house_decor.gd")
const PadStays = preload("res://tests/test_pad_stays.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const GameStateScript = Fixtures.GameStateScript
const ME: String = Fixtures.ME
const OTHER: String = Fixtures.OTHER
const CHAIR: String = "decor_shop_chair"

var _fixtures := Fixtures.new()
var _stays: RefCounted = PadStays.new()


func _rooms() -> Array:
	return House.BOUGHT_ROOMS.keys()


func _floor(room: String) -> int:
	return int(House.BOUGHT_ROOMS[room]["floor"])


func _price(room: String) -> int:
	return int(House.BOUGHT_ROOMS[room]["price"])


## A new farm at Decorating 1 with `rooms` bought and `chairs` in stock.
func _farm(rooms: Array = [], chairs: int = 0) -> GameStateScript:
	var gs: GameStateScript = _fixtures._state()
	for room: String in rooms:
		gs.credits = _price(room)
		gs.buy_house_room(room, ME)
	gs.credits = 0
	if chairs > 0:
		gs.decor_found[CHAIR] = chairs
	return gs


## Puts `count` chairs on a floor, from its back left corner, row by row.
func _chairs(gs: GameStateScript, floor_idx: int, count: int) -> String:
	var wide: int = int(House.floors(gs.house_state)[floor_idx]["w"])
	for i: int in count:
		var why: String = gs.place_decor(CHAIR, Vector3i(i % wide, i / wide, floor_idx), 0, ME)
		if why != "":
			return "Chair %d on floor %d: %s" % [i + 1, floor_idx, why]
	return ""


# --- Buying ------------------------------------------------------------------------

func test_any_order_no_level_and_who_bought_it() -> String:
	var problems: Array[String] = []
	var backward: Array = _rooms()
	backward.reverse()
	for order: Array in [_rooms(), backward]:
		var gs: GameStateScript = _farm()
		for room: String in order:
			gs.credits = _price(room) - 1
			var before: Dictionary = gs.house_state.duplicate(true)
			_fixtures._expect(problems, gs.buy_house_room(room, ME), "Needs %s CR; the wallet holds %s." % [SP811.integer(_price(room)), SP811.integer(_price(room) - 1)])
			_fixtures._expect(problems, gs.house_state, before)
			_fixtures._expect(problems, House.floors(gs.house_state).has(_floor(room)), false)
			gs.credits = _price(room) + 5
			_fixtures._expect(problems, gs.buy_house_room(room, OTHER), "")
			_fixtures._expect(problems, gs.credits, 5)
			_fixtures._expect(problems, House.bought(gs.house_state)[room], { "by": OTHER, "day": 1 })
			gs.credits = 100000
			_fixtures._expect(problems, gs.buy_house_room(room, ME), "The house has that already.")
			_fixtures._expect(problems, gs.credits, 100000)
		_fixtures._expect(problems, gs.buy_house_room("attic", ME), "That room is not for sale.")
		_fixtures._expect(problems, gs.credits, 100000)
		_fixtures._expect(problems, gs.house_state["tier"], 0)
		_fixtures._expect(problems, House.floors(gs.house_state).size(), 1 + _rooms().size())
		_fixtures._done(gs)
	return "\n".join(problems)


func test_no_tier_uses_a_bought_rooms_number() -> String:
	var numbers: Array = House.rooms(House.TIER_PRICES.size() - 1).keys()
	for room: String in _rooms():
		if _floor(room) < House.FIRST_BOUGHT_FLOOR or _floor(room) in numbers or House.bought_room(_floor(room)) != room:
			return "%s has floor %d, which is taken or too low." % [room, _floor(room)]
		numbers.append(_floor(room))
		if int(House.BOUGHT_ROOMS[room]["places"]) > int(House.BOUGHT_ROOMS[room]["w"]) * int(House.BOUGHT_ROOMS[room]["h"]):
			return "%s has more slots than cells." % room
	return ""


# --- Places ------------------------------------------------------------------------

## At Decorating 1 the old house takes 6 and each room its own number, whichever is filled first.
func test_each_room_brings_its_own_places() -> String:
	var problems: Array[String] = []
	for old_first: bool in [true, false]:
		var gs: GameStateScript = _farm(_rooms(), 99)
		if old_first:
			_fixtures._expect(problems, _chairs(gs, 0, 6), "")
		for room: String in _rooms():
			var places: int = int(House.BOUGHT_ROOMS[room]["places"])
			_fixtures._expect(problems, _chairs(gs, _floor(room), places), "")
			_fixtures._expect(problems, House.slots_used(gs.house_state, _floor(room)), places)
			gs.player_skill_xp = {}  # The chairs pay a little: still Decorating 1.
			var far := Vector3i(int(House.BOUGHT_ROOMS[room]["w"]) - 1, int(House.BOUGHT_ROOMS[room]["h"]) - 1, _floor(room))
			_fixtures._expect(problems, gs.place_decor(CHAIR, far, 0, ME), "Needs 1 decor slots. 0 available.")
		if not old_first:
			_fixtures._expect(problems, _chairs(gs, 0, 6), "")
		_fixtures._expect(problems, House.slots_used(gs.house_state), 6)
		_fixtures._expect(problems, gs.place_decor(CHAIR, Vector3i(5, 3, 0), 0, ME), "Needs 1 decor slots. 0 available.")
		_fixtures._done(gs)
	return "\n".join(problems)


func test_a_room_not_bought_takes_nothing() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm([_rooms()[0]], 5)
	_fixtures._expect(problems, gs.place_decor(CHAIR, Vector3i(0, 0, _floor(_rooms()[1])), 0, ME), "That floor is not built yet.")
	_fixtures._expect(problems, _chairs(gs, _floor(_rooms()[0]), 1), "")
	_fixtures._expect(problems, gs.move_decor(Vector3i(0, 0, _floor(_rooms()[0])), Vector3i(0, 0, _floor(_rooms()[2])), 0, ME), "That floor is not built yet.")
	_fixtures._expect(problems, gs.decor_stock(CHAIR), 4)
	_fixtures._done(gs)
	return "\n".join(problems)


## A bought room is no way round the level's limit in the old house, nor the other way.
func test_moving_between_a_bought_room_and_the_house_counts_the_places() -> String:
	var problems: Array[String] = []
	var room: String = _rooms()[0]
	var at: int = _floor(room)
	var gs: GameStateScript = _farm([room], 99)
	_fixtures._expect(problems, _chairs(gs, 0, 6), "")
	_fixtures._expect(problems, _chairs(gs, at, int(House.BOUGHT_ROOMS[room]["places"])), "")
	var full: Dictionary = gs.house_state.duplicate(true)
	_fixtures._expect(problems, gs.move_decor(Vector3i(0, 0, at), Vector3i(5, 3, 0), 0, ME), "Needs 1 decor slots. 0 available.")
	_fixtures._expect(problems, gs.move_decor(Vector3i(0, 0, 0), Vector3i(6, 4, at), 0, ME), "Needs 1 decor slots. 0 available.")
	_fixtures._expect(problems, gs.house_state, full)
	_fixtures._expect(problems, gs.move_decor(Vector3i(0, 0, at), Vector3i(6, 4, at), 0, ME), "")
	_fixtures._expect(problems, gs.move_decor(Vector3i(0, 0, 0), Vector3i(5, 3, 0), 0, ME), "")
	_fixtures._expect(problems, gs.remove_decor(Vector3i(6, 4, at), ME), "")
	_fixtures._expect(problems, gs.move_decor(Vector3i(5, 3, 0), Vector3i(6, 4, at), 0, ME), "")
	_fixtures._expect(problems, House.slots_used(gs.house_state), 5)
	_fixtures._done(gs)
	return "\n".join(problems)


func test_one_pet_bed_in_the_whole_house_still() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm(_rooms())
	_fixtures._level(gs, "decorating", 5)
	gs.decor_found["decor_pet_bed"] = 2
	_fixtures._expect(problems, gs.place_decor("decor_pet_bed", Vector3i(0, 0, _floor(_rooms()[1])), 0, ME), "")
	_fixtures._expect(problems, gs.pet_bed_placed(), true)
	_fixtures._expect(problems, gs.place_decor("decor_pet_bed", Vector3i.ZERO, 0, ME), "The house has one pet bed already.")
	_fixtures._done(gs)
	return "\n".join(problems)


# --- Decorating XP -----------------------------------------------------------------

## The two awards about the whole house are about its old floors, with or without bought rooms.
func test_bought_rooms_make_no_award_harder_or_easier() -> String:
	var problems: Array[String] = []
	for rooms: Array in [[], _rooms()]:
		var gs: GameStateScript = _farm(rooms, 99)
		_fixtures._level(gs, "decorating", 90)
		gs.house_state["tier"] = 3
		if not rooms.is_empty():
			# Full rooms, and one piece on as many floors as the old house has.
			for room: String in rooms:
				_fixtures._expect(problems, _chairs(gs, _floor(room), int(House.BOUGHT_ROOMS[room]["places"])), "")
		var paid: Array = gs.house_state["xp"].get(ME, {}).get("paid", [])
		_fixtures._expect(problems, "decor_all_floors" in paid or "decor_fill_room" in paid, false)
		for floor_idx: int in 3:
			_fixtures._expect(problems, "decor_all_floors" in gs.house_state["xp"].get(ME, {}).get("paid", []), false)
			_fixtures._expect(problems, _chairs(gs, floor_idx, 1), "")
		_fixtures._expect(problems, "decor_all_floors" in gs.house_state["xp"][ME]["paid"], true)
		_fixtures._done(gs)
	# The old house filled to its limit pays, whatever stands in the bought rooms.
	var full: GameStateScript = _farm(_rooms(), 99)
	_fixtures._level(full, "decorating", 66)
	full.house_state["tier"] = 1
	var limit: int = House.slot_cap(66)
	_fixtures._expect(problems, _chairs(full, 0, limit - 1), "")
	_fixtures._expect(problems, _chairs(full, _floor(_rooms()[0]), 1), "")
	_fixtures._expect(problems, "decor_fill_room" in full.house_state["xp"][ME]["paid"], false)
	_fixtures._level(full, "decorating", 66)
	_fixtures._expect(problems, full.place_decor(CHAIR, Vector3i(7, 4, 0), 0, ME), "")
	_fixtures._expect(problems, "decor_fill_room" in full.house_state["xp"][ME]["paid"], true)
	# With the old house full, a friend's piece in a bought room is no full house for them.
	_fixtures._level(full, "decorating", 66, OTHER)
	_fixtures._expect(problems, full.place_decor(CHAIR, Vector3i(3, 3, _floor(_rooms()[0])), 0, OTHER), "")
	_fixtures._expect(problems, "decor_fill_room" in full.house_state["xp"][OTHER]["paid"], false)
	_fixtures._done(full)
	return "\n".join(problems)


# --- Saves -------------------------------------------------------------------------

func test_a_save_keeps_the_rooms_and_what_stands_in_them() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm(_rooms(), 99)
	for floor_idx: int in House.floors(gs.house_state):
		_fixtures._expect(problems, _chairs(gs, floor_idx, 6), "")
	var other: GameStateScript = _fixtures._state()
	_fixtures._expect(problems, other.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict()))), "")
	_fixtures._expect(problems, other.house_state, gs.house_state)
	_fixtures._expect(problems, other.decor_found, gs.decor_found)
	_fixtures._expect(problems, other.remove_decor(Vector3i(0, 0, _floor(_rooms()[1])), ME), "")
	_fixtures._done(other)
	_fixtures._done(gs)
	return "\n".join(problems)


## A house from before the rooms has no such key, and gets none.
func test_an_old_save_opens_and_stays_as_it_was() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm([], 1)
	_fixtures._expect(problems, _chairs(gs, 0, 1), "")
	_fixtures._expect(problems, gs.house_state.has("rooms"), false)
	var before: Dictionary = gs.house_state.duplicate(true)
	_fixtures._expect(problems, gs.farm_from_dict(gs.farm_to_dict()), "")
	_fixtures._expect(problems, gs.house_state, before)
	_fixtures._done(gs)
	return "\n".join(problems)


## A room from a later game goes, and its pieces go back into stock. The rest stays.
func test_a_room_this_game_does_not_know_is_cleaned() -> String:
	var problems: Array[String] = []
	var room: String = _rooms()[0]
	var gs: GameStateScript = _farm([room], 2)
	_fixtures._expect(problems, _chairs(gs, _floor(room), 1), "")
	var saved: Dictionary = gs.farm_to_dict()
	saved["house_state"]["rooms"]["observatory"] = { "level": 3 }
	saved["house_state"]["pieces"].append(_fixtures._entry(CHAIR, Vector2i(30, 30), 0, 99))
	saved["house_state"]["pieces"].append(_fixtures._entry("decor_from_a_later_game", Vector2i.ZERO, 0, 99))
	var printing: bool = Engine.print_error_messages
	Engine.print_error_messages = false
	_fixtures._expect(problems, gs.farm_from_dict(saved), "")
	Engine.print_error_messages = printing
	_fixtures._expect(problems, House.bought(gs.house_state).keys(), [room])
	_fixtures._expect(problems, gs.house_state["pieces"].size(), 1)
	_fixtures._expect(problems, gs.decor_found, { CHAIR: 2 })
	_fixtures._done(gs)
	return "\n".join(problems)


func test_bad_rooms_in_a_save_are_refused() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var room: String = _rooms()[0]
	var chair: Dictionary = _fixtures._entry(CHAIR, Vector2i.ZERO, 0, _floor(room))
	var deed: Dictionary = { "by": ME, "day": 1 }
	for fields: Dictionary in [{ "rooms": [room] }, { "rooms": { room: true } }, { "rooms": { room: { "by": 3, "day": 1 } } },
			{ "rooms": { room: { "by": ME, "day": 0 } } }, { "rooms": { 10: deed } }, { "pieces": [chair] },
			{ "rooms": { room: deed }, "pieces": [chair, chair] }]:
		var saved: Dictionary = gs.farm_to_dict()
		(saved["house_state"] as Dictionary).merge(fields, true)
		if gs.farm_from_dict(saved) == "" or gs.house_state != House.default_state():
			problems.append("Accepted a bad house: %s" % [fields])
	_fixtures._done(gs)
	return "\n".join(problems)


# --- Co-op -------------------------------------------------------------------------

func test_a_guest_buys_from_the_dome_and_sees_the_same_house() -> String:
	var problems: Array[String] = []
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var host: GameStateScript = _farm([], 1)
	var guest: GameStateScript = _fixtures._state()
	guest.local_player_id = OTHER
	host.credits = 20000
	var host_commands: Node = CommandsScript.new()
	host_commands.state = host
	var guest_commands: Node = CommandsScript.new()
	guest_commands.state = guest
	guest_commands.guest = true
	guest_commands.remote = func(action: StringName, arguments: Array) -> Variant: return host_commands.execute(OTHER, action, arguments)
	var room: String = _rooms()[2]
	host.player_places[OTHER] = [ZonePresence.FARM, 0]
	_fixtures._expect(problems, await guest_commands.request(&"buy_house_room", [room]), "Use the house in the dome.")
	_fixtures._expect(problems, host.credits, 20000)
	host.player_places[OTHER] = [ZonePresence.DOME, 0]
	_fixtures._expect(problems, await guest_commands.request(&"buy_house_room", [room]), "")
	_fixtures._expect(problems, await guest_commands.request(&"place_decor", [CHAIR, Vector3i(13, 3, _floor(room)), 0]), "")
	_fixtures._expect(problems, host.credits, 20000 - _price(room))
	_fixtures._expect(problems, House.bought(host.house_state), { room: { "by": OTHER, "day": 1 } })
	var sent: PackedByteArray = FarmSync.capture(host)
	FarmCommands.guest = true
	_fixtures._expect(problems, FarmSync.update(sent, guest), "")
	_fixtures._expect(problems, guest.house_state, host.house_state)
	_fixtures._expect(problems, guest.credits, host.credits)
	_fixtures._expect(problems, guest.buy_house_room(_rooms()[0], OTHER).begins_with("Only the host"), true)
	_fixtures._expect(problems, guest.house_state, host.house_state)
	FarmCommands.guest = was_guest
	guest_commands.free()
	host_commands.free()
	_fixtures._done(guest)
	_fixtures._done(host)
	return "\n".join(problems)


# --- The panel and the view --------------------------------------------------------

## Runs `body(house, wing)` with the panel open beside a wing of its own, on a 1920 by 1080 screen
## at that text size, which leaves fewer units to lay things out in.
func _in_the_house(body: Callable, text_size: float = 1.0) -> String:
	return await _stays._on_a_late_farm(func(holder: Node) -> String:
		GameState.player_places = { GameState.local_player_id: [ZonePresence.DOME, 0] }
		var viewport := SubViewport.new()
		viewport.size = Vector2i(Vector2(1920, 1080) / text_size)
		viewport.own_world_3d = true
		holder.add_child(viewport)
		var wing := HouseWing.new()
		viewport.add_child(wing)
		var house := HouseUI.new()
		viewport.add_child(house)
		house.wing = wing
		house.open()
		await _stays._frames()
		var problem: String = await body.call(house, wing)
		viewport.free()
		return problem)


func _press(house: HouseUI, key: String) -> Button:
	var button: Button = _stays._keyed(house, key)
	if button != null and not button.disabled:
		button.pressed.emit()
	return button


## Waits out the time in which a second press doesn't count.
func _wait(house: HouseUI) -> void:
	house._armed_at -= HouseUI.SECOND_PRESS_MS


func test_a_double_click_buys_nothing_dear() -> String:
	return await _in_the_house(func(house: HouseUI, _wing: HouseWing) -> String:
		var credits: int = GameState.credits
		for row: Array in [[HouseUI.TAB_ROOMS, "room " + _rooms()[2]], [HouseUI.TAB_BUY, "buy " + str(_dear()[0]["id"])]]:
			house._show_tab(row[0])
			_wait(house)
			for i: int in 5:
				_press(house, row[1])
			await _stays._frames()
			if GameState.credits != credits or house._armed != row[1]:
				return "Five quick presses on '%s' only ask: %d CR spent." % [row[1], credits - GameState.credits]
			_wait(house)
			_press(house, row[1])
			await _stays._frames()
			if GameState.credits == credits:
				return "After the wait the next press on '%s' buys." % row[1]
			credits = GameState.credits
		return "")


func test_rooms_are_pressed_twice_and_then_shown() -> String:
	return await _in_the_house(func(house: HouseUI, wing: HouseWing) -> String:
		house._show_tab(HouseUI.TAB_ROOMS)
		var credits: int = GameState.credits
		var room: String = _rooms()[0]
		var button: Button = _press(house, "room " + room)
		if GameState.credits != credits or not SP811.integer(_price(room)) in button.text or not SP811.integer(_price(room)) in house._note.text:
			return "The first press only asks, with the price: '%s', '%s'." % [button.text, house._note.text]
		_wait(house)
		_press(house, "room " + _rooms()[1])
		_wait(house)
		_press(house, "room " + room)
		if GameState.credits != credits:
			return "Another button takes the first press back."
		house._show_tab(HouseUI.TAB_BUY)
		if house._note.text != "":
			return "The question goes with the section: '%s'." % house._note.text
		house._show_tab(HouseUI.TAB_ROOMS)
		_press(house, "room " + room)
		_wait(house)
		button = _press(house, "room " + room)
		await _stays._frames()
		if GameState.credits != credits - _price(room) or House.bought(GameState.house_state).keys() != [room]:
			return "The second press buys that room, once."
		if house._floor() != _floor(room) or wing._floor != _floor(room) or not "0 of 10" in house._slots.text:
			return "The new room should show beside the panel: floor %d, '%s'." % [house._floor(), house._slots.text]
		if button.text != "LOOK" or not "You bought it on day" in (button.get_parent().get_node(^"Words/More") as Label).text:
			return "Its row says who bought it and when."
		GameState.credits = _price(_rooms()[1]) - 1
		GameState.credits_changed.emit(GameState.credits)
		await _stays._frames()
		return "" if (_stays._keyed(house, "room " + _rooms()[1]) as Button).disabled else "Too poor: the button is grey.")


func test_a_dear_piece_is_pressed_twice_too() -> String:
	return await _in_the_house(func(house: HouseUI, _wing: HouseWing) -> String:
		for piece: Dictionary in House.pieces().filter(func(row: Dictionary) -> bool: return row["source"] == "shop"):
			var id: String = piece["id"]
			var before: int = GameState.decor_stock(id)
			_press(house, "buy " + id)
			await _stays._frames()
			var after_one: int = GameState.decor_stock(id) - before
			if after_one != (0 if int(piece["price"]) >= HouseUI.DEAR_CR else 1):
				return "One press on %s at %d CR bought %d." % [id, piece["price"], after_one]
			if after_one == 0:
				_wait(house)
				_press(house, "buy " + id)
				await _stays._frames()
				if GameState.decor_stock(id) != before + 1:
					return "Two presses should buy one %s." % id
		var dear: String = str(_dear()[0]["id"])
		var held: int = GameState.decor_stock(dear)
		_press(house, "buy " + dear)
		_press(house, "buy " + CHAIR)
		await _stays._frames()
		_wait(house)
		_press(house, "buy " + dear)
		await _stays._frames()
		return "" if GameState.decor_stock(dear) == held else "A chair in between takes the first press back.")


## The floor stays picked over a placement, and a floor this farm lacks can't be picked.
func test_the_floor_list_knows_the_bought_rooms() -> String:
	return await _in_the_house(func(house: HouseUI, wing: HouseWing) -> String:
		var pick: OptionButton = house._floor_pick
		var room: String = _rooms()[2]
		var index: int = pick.get_item_index(_floor(room))
		if index < 0 or not pick.is_item_disabled(index):
			return "The %s is in the list, grey until it is bought." % room
		GameState.buy_house_room(room)
		await _stays._frames()
		if pick.is_item_disabled(index):
			return "Bought, it can be picked."
		pick.select(index)
		pick.item_selected.emit(index)
		house._place(CHAIR)
		if wing._floor != _floor(room) or not wing.placing() or house.visible:
			return "PLACE should go to the picked room."
		wing.cancel_placement()
		house.open()
		if house._floor() != _floor(room) or wing._floor != _floor(room):
			return "The panel opens on the floor it was on."
		GameState.house_state = House.default_state()
		GameState.house_changed.emit()
		await _stays._frames()
		return "" if house._floor() == 0 else "On another farm it goes back to the ground floor.")


## The ROOMS list at each text size: for sale, pressed once, and bought.
func test_the_rooms_list_fits_each_text_size() -> String:
	for text_size: float in GameSettings.TEXT_SIZES:
		var problem: String = await _in_the_house(func(house: HouseUI, _wing: HouseWing) -> String:
			GameState.credits = 100000
			house._show_tab(HouseUI.TAB_ROOMS)
			for step: String in ["for sale", "pressed once", "bought"]:
				if step == "pressed once":
					_press(house, "room " + _rooms()[2])
				elif step == "bought":
					for room: String in _rooms():
						GameState.buy_house_room(room)
				await _stays._frames(4)
				var screen: Rect2 = house.get_viewport_rect()
				var panel: Rect2 = (house.get_child(0).get_child(0) as Control).get_global_rect()
				if not screen.encloses(panel):
					return "%s: the panel stands at %s on %s." % [step, panel, screen.size]
				for row: Control in house._rows.get_children():
					for part: Control in row.get_children():
						if part.get_global_rect().end.x > panel.end.x or part.size.x < part.get_minimum_size().x:
							return "%s: '%s' is cut off." % [step, part.get("text")]
				var list: Rect2 = house._scroll.get_global_rect()
				for room: String in _rooms():
					var button: Control = _stays._keyed(house, "room " + room)
					if not list.encloses(button.get_global_rect()):
						return "%s: the button of %s is out of the list without scrolling." % [step, room]
			return "", text_size)
		if problem != "":
			return "Text size %.2f, %s" % [text_size, problem]
	return ""


func test_every_cell_of_a_bought_room_can_be_pointed_at() -> String:
	for text_size: float in GameSettings.TEXT_SIZES:
		var problem: String = await _every_cell(text_size)
		if problem != "":
			return "Text size %.2f, %s" % [text_size, problem]
	return ""


## Every cell is in the picture beside the panel and under the pointer, and nothing else shows.
func _every_cell(text_size: float) -> String:
	return await _in_the_house(func(house: HouseUI, wing: HouseWing) -> String:
		var view: Vector2 = house.get_viewport_rect().size
		var beside := Rect2(HouseUI.PANEL_WIDTH + HouseUI.PANEL_MARGIN, 0, view.x - HouseUI.PANEL_WIDTH - HouseUI.PANEL_MARGIN, view.y)
		GameState.credits = 100000
		for room: String in _rooms():
			GameState.buy_house_room(room)
		await _stays._frames()
		for room: String in _rooms():
			var at: int = _floor(room)
			house._look_at(at)
			var camera: Camera3D = wing._camera
			var size: Dictionary = House.BOUGHT_ROOMS[room]
			for x: int in int(size["w"]):
				for y: int in int(size["h"]):
					var middle: Vector3 = HouseWing._floor_at(at) + Vector3(x + 0.5, 0.0, y + 0.5) * HouseWing.CELL_M
					var screen: Vector2 = camera.unproject_position(wing.to_global(middle))
					if not beside.has_point(screen) or wing.cell_at_screen(screen) != Vector2i(x, y):
						return "%s: cell %d,%d is out of reach at %s." % [room, x, y, screen]
			# The top of the back wall is in the picture, and a wall piece may be pointed at up there.
			for up: float in [0.3, HouseWing.WALL_Y, HouseWing.STOREY_M]:
				var on_wall: Vector2 = camera.unproject_position(wing.to_global(HouseWing._floor_at(at) + Vector3(1.5 * HouseWing.CELL_M, up, 0.0)))
				if on_wall.y < 0.0 or wing._pointed_cell(on_wall, true) != Vector2i(1, 0):
					return "%s: the wall %.1f up gives cell %s at %s." % [room, up, wing._pointed_cell(on_wall, true), on_wall]
				if wing._pointed_cell(on_wall, false).y >= 0:
					return "%s: the wall is no floor." % room
			for root: Node in [wing._rooms_root, wing._pieces_root]:
				for child: Node3D in root.get_children():
					if child.visible != (int(child.get_meta(&"floor")) == at):
						return "With %s in view, %s of floor %d is %s." % [room, child.name, child.get_meta(&"floor"), "seen" if child.visible else "hidden"]
		house._look_at(0)
		for child: Node3D in wing._rooms_root.get_children():
			if child.visible != (int(child.get_meta(&"floor")) == 0):
				return "Back on the ground floor only that one shows."
		return "", text_size)


# --- The dear pieces ---------------------------------------------------------------

func _dear() -> Array[Dictionary]:
	return House.pieces().filter(func(row: Dictionary) -> bool: return DecorLook.has(str(row["id"])))


## The box around every shape in a look.
func _around(node: Node3D, at: Transform3D = Transform3D.IDENTITY) -> AABB:
	var out := AABB()
	var here: Transform3D = at * node.transform
	if node is MultiMeshInstance3D:  # Its shapes' own box: headless, the engine keeps none.
		out = here * (node as MultiMeshInstance3D).custom_aabb
	elif node is MeshInstance3D:
		out = here * (node as MeshInstance3D).mesh.get_aabb()
	for child: Node in node.get_children():
		if child is Node3D:
			var inner: AABB = _around(child, here)
			if inner.has_surface():
				out = out.merge(inner) if out.has_surface() else inner
	return out


func test_dear_pieces_need_no_level_and_stay_on_their_cells() -> String:
	if _dear().size() != DecorLook.HEIGHTS.size() or _dear().size() < 8:
		return "Each drawn piece is one in data/decor.json: %d of %d." % [_dear().size(), DecorLook.HEIGHTS.size()]
	for row: Dictionary in House.pieces():
		if int(row["price"]) >= HouseUI.DEAR_CR and not DecorLook.has(str(row["id"])):
			return "%s is dear and only a box." % row["id"]
	for row: Dictionary in _dear():
		if int(row["min_decorating_level"]) != 1 or row["source"] != "shop" or int(row["price"]) < HouseUI.DEAR_CR:
			return "%s should be for sale at Decorating 1." % row["id"]
		var look: Node3D = DecorLook.build(str(row["id"]))
		var box: AABB = _around(look)
		look.free()
		var cells: Vector2 = Vector2(House.footprint(str(row["id"]), 0)) * HouseWing.CELL_M
		if not box.has_surface() or box.size.x > cells.x + 0.01 or absf(box.get_center().x) > 0.12:
			return "%s is %s wide on %s." % [row["id"], box.size.x, cells.x]
		if row["surface"] == "floor" and (box.position.z < -cells.y * 0.5 - 0.01 or box.end.z > cells.y * 0.5 + 0.01 or box.position.y < -0.05):
			return "%s sticks out of its cells: %s." % [row["id"], box]
		if absf(box.size.y - DecorLook.height(str(row["id"]))) > 0.15:
			return "%s is %.2f high, its ghost %.2f." % [row["id"], box.size.y, DecorLook.height(str(row["id"]))]
	return ""


func test_the_clock_shows_the_farms_time() -> String:
	var clock: Node3D = DecorLook.build("decor_dear_clock")
	var hands: DecorLook.Hands = clock.get_node(^"Hands")
	var problem: String = ""
	# The hour, then how far each hand is round the dial from the 12, in degrees.
	for row: Array in [[3.0, 90.0, 0.0], [21.0, 270.0, 0.0], [6.5, 195.0, 180.0]]:
		hands.show_hour(row[0])
		for hand: Array in [[hands.hour_hand, row[1]], [hands.minute_hand, row[2]]]:
			var tip: Vector3 = (hand[0] as Node3D).basis * Vector3.UP
			var round_by: float = fposmod(rad_to_deg(atan2(tip.x, tip.y)) + 0.01, 360.0)
			if absf(round_by - float(hand[1])) > 0.1:
				problem = "At %.1f h a hand is %.1f degrees round, not %.1f." % [row[0], round_by, hand[1]]
	clock.free()
	return problem


## Shapes in one of a look's groups.
func _count(parent: Node, group: NodePath) -> int:
	var node: MultiMeshInstance3D = parent.get_node_or_null(group)
	return 0 if node == null else node.multimesh.instance_count


func test_the_certificates_and_the_model_follow_the_farm() -> String:
	return await _stays._on_a_late_farm(func(holder: Node) -> String:
		var wall: Node3D = DecorLook.build("decor_dear_certificates")
		holder.add_child(wall)
		var frames: DecorLook.Certificates = wall.get_node(^"Certificates")
		var bare: int = _count(frames, ^"Boxes")
		GameState.audit_log.append({ "day": 3, "passed": true, "warning": false })
		GameState.audit_completed.emit(GameState.audit_log.back())
		if CertificateWall.earned_from(GameState).size() < 1 or _count(frames, ^"Boxes") <= bare:
			return "A certificate earned while the wall is up should fill a frame."
		var look: Node3D = DecorLook.build("decor_dear_model")
		holder.add_child(look)
		var farm: DecorLook.SmallFarm = look.get_node(^"SmallFarm")
		var boxes: Callable = func() -> int: return _count(farm._shown, ^"Boxes")
		var before: int = boxes.call()
		GameState.structures[Vector2i(4, 4)] = { "kind": "shed", "rot": 0, "day_built": 1, "wear": 0, "upgraded": false, "repaired_day": -1 }
		GameState.structures[Vector2i(40, -40)] = { "kind": "fence", "rot": 0, "day_built": 1, "wear": 0, "upgraded": false, "repaired_day": -1 }
		GameState.structures_changed.emit()
		if boxes.call() != before + 2:
			return "Two things built should be two more on the table: %d, then %d." % [before, boxes.call()]
		var on_table: AABB = _around(farm._shown)
		if maxf(absf(on_table.position.x), on_table.end.x) > 0.62 or maxf(absf(on_table.position.z), on_table.end.z) > 0.62:
			return "Something hangs over the edge of the table: %s." % on_table
		return "")

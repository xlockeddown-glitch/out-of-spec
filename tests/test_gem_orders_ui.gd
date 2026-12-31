extends "res://tests/gem_screen_rig.gd"

const BuyerPage := preload("res://scripts/ui/buyer_page.gd")
const ToolRoll := preload("res://scripts/ui/tool_roll_ui.gd")
const OrdersTest := preload("res://tests/test_gem_orders.gd")


func test_orders_at_both_sizes_with_each_device() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var who := GameState.local_player_id
	var kept := [root.size, root.content_scale_size, GameState.gem_state, GameState.gem_orders_filled,
		CoopWalkers.out.duplicate(true), GameState.credits, GameState.player_skill_xp.duplicate(true),
		GameState.farm_skill_xp.duplicate(true), Input.emulate_mouse_from_touch]
	var problem := ""
	Input.emulate_mouse_from_touch = true
	for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = dim
		root.content_scale_size = GameSettings.units_for(dim)
		for device: String in ["mouse", "keyboard", "controller", "touch"]:
			if problem != "":
				break
			problem = await _sale(root, who, device)
			if problem != "":
				problem = "%s at %s: %s" % [device, dim, problem]
	root.size = kept[0]
	root.content_scale_size = kept[1]
	GameState.gem_state = kept[2]
	GameState.gem_orders_filled = kept[3]
	CoopWalkers.out.assign(kept[4])
	GameState.credits = kept[5]
	GameState.player_skill_xp = kept[6]
	GameState.farm_skill_xp = kept[7]
	Input.emulate_mouse_from_touch = kept[8]
	return problem


func _sale(root: Window, who: String, device: String) -> String:
	var order: Dictionary = GemOrders.board(GameState.world_seed, GameClock.get_day_index())[0]
	var stone := OrdersTest.stone(order.gem)
	var in_pouch: Array = [stone, OrdersTest.stone("opal"), stone.duplicate(), stone.duplicate()]
	GameState.gem_state = {who: {"stones": in_pouch}}
	GameState.gem_orders_filled = {}
	var at := Fishing.counter(GameState)
	CoopWalkers.out[who] = [at.x, 0.0, at.y, 0.0, 0.0]
	var page := BuyerPage.new()
	page.buyer = "diner"
	root.add_child(page)
	await _wait()
	var problem := await _use_board(root, page, device, order, stone)
	page.free()
	if RoverController.input_blocked and problem == "":
		return "Closing the counter left the rover blocked."
	return problem


func _use_board(root: Window, page: CanvasLayer, device: String, order: Dictionary, stone: Dictionary) -> String:
	if device == "keyboard":
		for down: bool in [true, false]:
			var back := InputEventKey.new()
			back.keycode = KEY_TAB
			back.shift_pressed = true
			back.pressed = down
			root.push_input(back)
		if root.gui_get_focus_owner() != page._orders_tab:
			return "Shift+Tab did not go back one button."
	if not await _activate(root, page._orders_tab, device) or page._rows.get_child_count() != 3:
		return "The orders button did not open all three orders."
	var why := _bounds(root, page)
	if why != "":
		return why
	var first: Button = page._rows.get_child(0)
	if not first.text.contains("1.6 times the usual price") or not first.text.contains(GemOrders.wanted(order)):
		return "The board missed the request or the pay."
	if not await _activate(root, first, device) or page._order_id != order.id:
		return "The first order did not open."
	var offer: Button = _button(page, "Give ")
	if offer == null or not offer.text.contains(Gems.carats(stone)) \
			or not offer.text.contains(SP811.integer(GemOrders.pay(order, stone))):
		return "The offer missed the stone's weight or pay."
	why = _bounds(root, page)
	if why != "":
		return why
	if not await _activate(root, offer, device) or page._armed.is_empty() or not GameState.gem_orders_filled.is_empty():
		return "The first press did not ask for confirmation."
	if not await _activate(root, offer, device) or not GameState.gem_orders_filled.has(order.id):
		return "The second press did not fill the order: %s" % page._message.text
	if not await _activate(root, _button(page, "Back to orders"), device) \
			or not page._rows.get_child(0).text.contains("filled this order"):
		return "The board did not show who filled the order."
	return _bounds(root, page)


func test_measurement_offer_shows_the_reading_without_the_name() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var kept := [GameState.gem_state, GameState.gem_orders_filled]
	var order: Dictionary = GemOrders.board(GameState.world_seed, GameClock.get_day_index())[2]
	var stone := OrdersTest.stone(order.gem)
	GameState.gem_state = {GameState.local_player_id: {"stones": [stone]}}
	GameState.gem_orders_filled = {}
	var page := BuyerPage.new()
	page.buyer = "diner"
	root.add_child(page)
	page._show_orders(order.id)
	var offer := _button(page, "Give ")
	var shown := offer != null and CaratBalance.said(stone.density) in offer.text \
		and not Gems.label(stone) in offer.text and not Gems.label(stone) in page._order_note.text
	page.free()
	GameState.gem_state = kept[0]
	GameState.gem_orders_filled = kept[1]
	return "" if shown else "The order's offer missed the reading or printed the gem name."


func test_header_and_views_fit_at_both_sizes() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var kept := [root.size, root.content_scale_size, GameState.gem_state, GameState.gem_orders_filled]
	var order: Dictionary = GemOrders.board(GameState.world_seed, GameClock.get_day_index())[0]
	var stones: Array = []
	for tenths: int in [18, 19, 20, 21, 22]:
		stones.append(OrdersTest.stone(order.gem).merged({"cut_tenths": tenths}, true))
	GameState.gem_state = {GameState.local_player_id: {"stones": stones}}
	GameState.gem_orders_filled = {}
	var problem := ""
	for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = dim
		root.content_scale_size = GameSettings.units_for(dim)
		var page := BuyerPage.new()
		page.buyer = "diner"
		root.add_child(page)
		var header := 0.0
		for view: String in ["Fish", "Dishes", "Gems", "Orders", "Fish"]:
			_button(page, view).pressed.emit()
			await _wait()
			# The pager and the filled fish plates were small before there were orders. The Sell
			# buttons were not, so the taller header must not push them under the limit.
			var why := _bounds(root, page, view == "Orders")
			if view == "Gems":
				var sell := _button(page, "Sell ")
				if sell == null:
					why = "There was no Sell button."
				elif why == "" and (root.get_stretch_transform() * sell.get_global_transform_with_canvas()).get_scale().y * sell.size.y < 48.0:
					why = "The Sell buttons are too small."
			for tab: Node in page._tabs.get_children():
				if why == "" and tab is Button:
					if header == 0.0:
						header = tab.size.y
					elif not is_equal_approx(tab.size.y, header):
						why = "The %s button is %.1f high, not %.1f." % [tab.text, tab.size.y, header]
			var close: Button = page._close
			var tall: float = (root.get_stretch_transform() * close.get_global_transform_with_canvas()).get_scale().y * close.size.y
			if why == "" and tall < 48.0:
				why = "The header buttons are %.1f pixels high." % tall
			if why != "" and problem == "":
				problem = "%s at %s: %s" % [view, dim, why]
		page.free()
	root.size = kept[0]
	root.content_scale_size = kept[1]
	GameState.gem_state = kept[2]
	GameState.gem_orders_filled = kept[3]
	return problem


func test_paging_the_hint_and_a_new_day() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var kept := [root.size, root.content_scale_size, GameState.gem_state, GameState.gem_orders_filled,
		GameClock.elapsed_days, GameState.credits]
	root.size = Vector2i(844, 390)
	root.content_scale_size = GameSettings.units_for(root.size)
	var order: Dictionary = GemOrders.board(GameState.world_seed, GameClock.get_day_index())[0]
	var page := BuyerPage.new()
	page.buyer = "diner"
	root.add_child(page)
	var problem := await _page_hint_day(root, page, order)
	page.free()
	root.size = kept[0]
	root.content_scale_size = kept[1]
	GameState.gem_state = kept[2]
	GameState.gem_orders_filled = kept[3]
	GameClock.elapsed_days = kept[4]
	GameState.credits = kept[5]
	return problem


## No answer comes to a guest's first request. The page can't say what happened, and trying
## again must send the same offer and fill the order once.
func test_a_lost_answer_then_another_try() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var kept := [GameState.gem_state, GameState.gem_orders_filled, GameState.credits, FarmCommands.guest, FarmCommands.remote]
	var who: String = GameState.local_player_id
	var order: Dictionary = GemOrders.board(GameState.world_seed, GameClock.get_day_index())[0]
	GameState.gem_state = {who: {"stones": [OrdersTest.stone(order.gem)]}}
	GameState.gem_orders_filled = {}
	var sent: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		sent.append([action, arguments])
		if sent.size() == 1:
			return null
		return GemOrders.fill(GameState, who, arguments[0], arguments[1], arguments[2])
	var page := BuyerPage.new()
	page.buyer = "diner"
	root.add_child(page)
	page._show_orders(order.id)
	var problem := await _lost_then_filled(page, who, order, sent)
	page.free()
	FarmCommands.guest = kept[3]
	FarmCommands.remote = kept[4]
	GameState.gem_state = kept[0]
	GameState.gem_orders_filled = kept[1]
	GameState.credits = kept[2]
	return problem


func _lost_then_filled(page: CanvasLayer, who: String, order: Dictionary, sent: Array) -> String:
	var credits: int = GameState.credits
	var pays := GemOrders.pay(order, Gems.pouch(GameState, who)[0])
	for turn: int in 2:
		for press: int in 2:
			page._gem_pause_until = 0
			var offer := _button(page, "Give ")
			if offer == null:
				return "The stone could not be offered on try %d." % (turn + 1)
			offer.pressed.emit()
			await _wait()
		if sent.size() != turn + 1 or sent[turn][0] != &"fill_gem_order" or sent[turn][1] != sent[0][1]:
			return "Try %d sent the wrong request: %s" % [turn + 1, sent]
		if turn == 0:
			if page._message.text != "Check the board and your pouch for the result." or page._busy or not page._armed.is_empty():
				return "A lost answer left the page saying '%s'." % page._message.text
			if GameState.credits != credits or Gems.pouch(GameState, who).size() != 1:
				return "A lost answer changed the farm."
	if GameState.credits != credits + pays or not Gems.pouch(GameState, who).is_empty() or GameState.gem_orders_filled != {order.id: who}:
		return "The second try did not fill the order once."
	return "" if page._message.text.begins_with("You filled the order") else "The second try said '%s'." % page._message.text


func _page_hint_day(root: Window, page: CanvasLayer, order: Dictionary) -> String:
	var who: String = GameState.local_player_id
	GameState.gem_orders_filled = {}
	# The hint: the cut stone says more than the uncut one before it.
	var uncut := OrdersTest.stone(order.gem)
	uncut.erase("cut_tenths")
	uncut.erase("cut_grade")
	var light := OrdersTest.stone(order.gem).merged({"cut_tenths": 11}, true)
	GameState.gem_state = {who: {"stones": [OrdersTest.stone("opal")]}}
	page._show_orders(order.id)
	if page._rows.get_child_count() != 2:
		return "A player with no such stone got a hint."
	GameState.gem_state = {who: {"stones": [uncut, light]}}
	page._refresh()
	await _wait()
	if not _words(page).contains("You have no stones that meet this order.\nThis one weighs 1.1 carats."):
		return "The hint missed the closest stone: %s" % _words(page)
	var why := _bounds(root, page)
	if why != "":
		return why
	var misnamed := {"gem": "emerald", "named": "tidestone", "place": "river", "day": 1, "clarity": 610, "carat_tenths": 25}
	var green := {"kind": "name", "gem": "tidestone", "rough": "", "min_tenths": 15}
	GameState.gem_state = {who: {"stones": [misnamed]}}
	if page._closest_problem(who, green) != GemOrders.CUT:
		return "The hint gave away a wrong name."
	# Paging.
	var rows: Array = []
	for tenths: int in [18, 19, 20, 21, 22]:
		rows.append(OrdersTest.stone(order.gem).merged({"cut_tenths": tenths}, true))
	GameState.gem_state = {who: {"stones": rows}}
	page._refresh()
	for step: Array in [["", "1.8"], ["More stones", "2.0"], ["More stones", "2.2"],
			["Previous stones", "2.0"], ["Previous stones", "1.8"]]:
		if step[0] != "":
			var turn := _button(page, step[0])
			if turn == null:
				return "There was no %s button." % step[0]
			turn.pressed.emit()
		await _wait()
		if not _button(page, "Give ").text.contains("(%s" % step[1]):
			return "The wrong stones were shown after '%s': %s" % [step[0], _button(page, "Give ").text]
		why = _bounds(root, page)
		if why != "":
			return why
	# A new day while the first press waits for the second.
	var credits: int = GameState.credits
	_button(page, "Give ").pressed.emit()
	if page._armed.is_empty():
		return "The first press did not arm the handover."
	GameClock.elapsed_days += 1.0
	await _wait()
	if not page._armed.is_empty() or "Press the same button again." in page._message.text:
		return "The new day left the handover armed."
	var offer := _button(page, "Give ")
	if offer != null:
		offer.pressed.emit()
		await _wait()
	if GameState.credits != credits or not GameState.gem_orders_filled.is_empty() or Gems.pouch(GameState, who).size() != 5:
		return "One press after a new day sold a stone."
	return ""


## Counts what reaches the farm behind the roll.
class Behind extends Node:
	var heard := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey or event is InputEventJoypadButton:
			heard += 1


func test_tool_roll_board_takes_its_own_input() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var kept := [root.size, root.content_scale_size, Input.emulate_mouse_from_touch]
	root.size = Vector2i(844, 390)
	root.content_scale_size = GameSettings.units_for(root.size)
	Input.emulate_mouse_from_touch = true
	var problem := ""
	for device: String in ["keyboard", "controller", "touch"]:
		var behind := Behind.new()
		root.add_child(behind)
		var roll := ToolRoll.new()
		root.add_child(roll)
		roll.open()
		roll._select(ToolRoll.TAB_FINDS)
		await _wait()
		problem = await _from_the_roll(root, roll, behind, device)
		roll.close()
		roll.free()
		behind.free()
		if problem != "":
			problem = "%s: %s" % [device, problem]
			break
	root.size = kept[0]
	root.content_scale_size = kept[1]
	Input.emulate_mouse_from_touch = kept[2]
	return problem


func _from_the_roll(root: Window, roll: Node, behind: Behind, device: String) -> String:
	var launch: Button = _button(roll, "Gem Orders")
	if not await _activate(root, launch, device):
		return "The Gem Orders button can't be reached."
	var page: Node = roll.get_child(-1)
	if not page is BuyerPage:
		return "The Gem Orders button did not open the board."
	# A key no control takes: it must stop at the roll, with the board over it.
	behind.heard = 0
	_send(root, KEY_F9, JOY_BUTTON_RIGHT_STICK, "controller" if device == "controller" else "keyboard")
	await _wait()
	if behind.heard != 0:
		return "A press went through to the farm."
	var card: Button = page._rows.get_child(1)
	if not await _activate(root, card, device) or page._order_id == "":
		return "The board did not take the press that opens an order."
	if device == "touch":
		if not await _activate(root, page._close, device):
			return "The board could not be closed."
	else:
		_send(root, KEY_ESCAPE, JOY_BUTTON_B, device)
	await _wait()
	if is_instance_valid(page) or not roll.visible:
		return "Closing the board did not leave just the tool roll."
	return ""


func test_tool_roll_board_is_read_only() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var size_before := root.size
	var scale_before := root.content_scale_size
	root.size = Vector2i(844, 390)
	root.content_scale_size = GameSettings.units_for(root.size)
	var problem := await _read_only_at_small_size(root)
	root.size = size_before
	root.content_scale_size = scale_before
	return problem


func _read_only_at_small_size(root: Window) -> String:
	var roll := ToolRoll.new()
	root.add_child(roll)
	roll.open()
	roll._select(ToolRoll.TAB_FINDS)
	await _wait()
	var launch: Button = _button(roll, "Gem Orders")
	if launch == null or not launch.visible or launch.size.y * root.get_stretch_transform().get_scale().y < 48.0:
		roll.close()
		roll.free()
		return "The gem orders button is missing or too small on Finds."
	if not await _press(root, launch, "keyboard"):
		roll.close()
		roll.free()
		return "The arrow keys do not reach the Gem Orders button."
	await _wait()
	var page: Node = roll.get_child(-1)
	var problem := ""
	if not page is BuyerPage or not page._read_only or page._rows.get_child_count() != 3:
		problem = "The tool roll did not open the read-only board."
	else:
		var held := GameState.gem_state
		var order: Dictionary = GemOrders.board(GameState.world_seed, GameClock.get_day_index())[0]
		GameState.gem_state = {GameState.local_player_id: {"stones": [OrdersTest.stone(order.gem)]}}
		page._show_orders(order.id)
		if _button(page, "Give ") != null:
			problem = "The tool roll let the player hand over a stone."
		GameState.gem_state = held
		page.free()
	roll.close()
	roll.free()
	return problem


func _button(page: Node, text: String) -> Button:
	for button: Button in page.find_children("*", "Button", true, false):
		if button.text.begins_with(text):
			return button
	return null


func _activate(root: Window, button: Button, device: String) -> bool:
	if button == null:
		return false
	if device in ["keyboard", "controller"]:
		return await _press(root, button, device)
	var rect := button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)
	var center := rect.get_center()
	for down: bool in [true, false]:
		var press: InputEvent = InputEventScreenTouch.new() if device == "touch" else InputEventMouseButton.new()
		press.position = center
		press.pressed = down
		if press is InputEventScreenTouch:
			press.position = root.get_stretch_transform() * center
			Input.parse_input_event(press)
			Input.flush_buffered_events()
		else:
			press.button_index = MOUSE_BUTTON_LEFT
			root.push_input(press, true)
	await _wait()
	return true


func _bounds(root: Window, page: CanvasLayer, targets_too: bool = true) -> String:
	var viewport := Rect2(Vector2.ZERO, root.size).grow(1.0)
	var targets: Array[Rect2] = []
	for button: Button in page.find_children("*", "Button", true, false):
		if not button.is_visible_in_tree():
			continue
		var transform := root.get_stretch_transform() * button.get_global_transform_with_canvas()
		var rect := transform * Rect2(Vector2.ZERO, button.size)
		if not viewport.encloses(rect) or (targets_too and rect.size.y < 48.0):
			return "The target for '%s' is too small or clipped: %s" % [button.text, rect]
		for target: Rect2 in targets:
			if target.grow(-1.0).intersects(rect):
				return "Two controls overlap."
		targets.append(rect)
	return ""

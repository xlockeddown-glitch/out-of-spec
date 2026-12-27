extends RefCounted

const Panels: GDScript = preload("res://tests/test_panel_pad.gd")

signal reply(answer: Variant)


func _at_stall(body: Callable) -> String:
	return await Panels.new()._on_a_farm(func(holder: Node) -> String:
		var who: String = GameState.local_player_id
		GameState.player_places[who] = [ZonePresence.FARM, 0]
		GameState.park_rover(GameState.rover_for(who), Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("bram_bay")))
		CoopWalkers.out.clear()
		GameState.tier1_unlocked = true
		GameState.lab_gates_kept = GameState.all_lab_gate_ids()
		GameState.wheel_meters = GameState.wheel_service_due_m()
		var stall := BramStallUI.new()
		holder.add_child(stall)
		if not stall.open():
			return "The parked driver could not open Bram's stall."
		return await body.call(stall))


func _press(ui: OfferSheet, id: String) -> bool:
	for key: Button in ui.rows.find_children("*", "Button", true, false):
		if key.get_meta(PadPlace.KEY) == id and not key.disabled:
			key.grab_focus()
			key.pressed.emit()
			return true
	return false


func test_first_focus_and_purchases() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		if not ui.message.has_focus():
			return "First focus must be harmless."
		if not _press(ui, "treads") or not GameState.has_wide_treads or GameState.crystal_ore != 50 - GameState.treads_ore_cost():
			return "Trade should fit the treads and take only the ore."
		if not _press(ui, "studs") or GameState.has_ice_studs or not _press(ui, "studs") or not GameState.has_ice_studs:
			return "The second press should fit the studs."
		if GameState.credits != 5000 - IceSlick.STUD_COST_CREDITS:
			return "Wrong price for studs."
		var credits: int = GameState.credits
		if not _press(ui, "nuts") or GameState.wheels_due() or GameState.credits != credits:
			return "The wheel nuts are free."
		if not _press(ui, "can") or GameState.fuel_can_in_hand() != RoverFuel.CAN_L or GameState.credits != credits - RoverFuel.CAN_PRICE_CR:
			return "One paid can should be in hand."
		return "")


func test_standard_needs_two_matching_presses() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		ui.tools.pressed.emit()
		if not ui.message.has_focus():
			return "Standards opened on a purchase."
		var id: String = GameState.bram_catalog()[0]
		for change: String in ["focus", "page", "price", "close"]:
			if not _press(ui, id) or ui.armed != id or not ui.message.text.contains(GameState.standard_price_text(id)):
				return "First press must ask at today's price before " + change
			match change:
				"focus":
					ui.dismiss.grab_focus()
				"page":
					ui.back.pressed.emit()
					ui.tools.pressed.emit()
				"price":
					GameState.give_one_use(GameState.ONE_USE_DISCOUNT, GameState.local_player_id)
					ui.refresh()
				"close":
					ui.close()
					ui.open()
					ui.tools.pressed.emit()
			if ui.armed != "" or GameState.credits != 5000:
				return "Still armed or charged after " + change
		var price: int = GameState.standard_price_credits(id)
		if not _press(ui, id) or not _press(ui, id) or not GameState.owned_standards.has(id):
			return "Two presses should buy the standard."
		if GameState.credits != 5000 - price or GameState.crystal_ore != 50 - GameState.get_sensor(id).price_ore:
			return "The standard must cost the price shown."
		return "")


func test_walker_free_can_and_leaving() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		ui.close()
		var who: String = GameState.local_player_id
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		CoopWalkers.out[who] = [bay.x, 0.0, bay.z, 0.0, 0.0]
		GameState.credits = 0
		GameState.rover_fuel[GameState.rover_for(who)] = 0.0
		GameState.rover_cans[GameState.rover_for(who)] = 0.0
		if not ui.open() or not _press(ui, "can") or GameState.fuel_can_in_hand() != RoverFuel.KIND_CAN_L or GameState.credits != 0:
			return "A broke walker needs the free can."
		GameState.farm_loaded.emit()
		if ui.visible or ui.hint != "" or not ui.open():
			return "Loading must close and clear the sale."
		CoopWalkers.out[who] = [bay.x + 50.0, 0.0, bay.z, 0.0, 0.0]
		ui._process(0.3)
		return "Walked away with the stall open." if ui.visible else "")


func test_lost_reply_and_late_refusal() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		var remote: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return await reply
		var ok: bool = _press(ui, "can") and ui.busy and not _press(ui, "treads")
		ui.dismiss.grab_focus()
		reply.emit("No room.")
		ok = ok and ui.message.text == "No room." and _press(ui, "can")
		reply.emit(null)
		ok = ok and ui.message.text == FarmCommands.MAYBE_DONE_TEXT and not _press(ui, "can")
		ok = ok and _press(ui, "treads")
		ui.dismiss.pressed.emit()
		reply.emit("Too far.")
		FarmCommands.remote = remote
		FarmCommands.guest = false
		return "" if ok and not ui.visible and ui.hint != "Too far." else "Lost or late answers changed the sale.")


func test_host_checks_the_asking_walker_before_selling() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		var who: String = "player_2"
		var id: String = GameState.bram_catalog()[0]
		CoopWalkers.out[who] = [60.0, 0.0, 60.0, 0.0, 0.0]
		var remote: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			return FarmCommands.execute(who, action, args)
		ui.tools.pressed.emit()
		var refused: bool = _press(ui, id) and _press(ui, id) and not GameState.owned_standards.has(id) and GameState.credits == 5000
		var bay: Vector3 = BramBay.pose().origin
		CoopWalkers.out[who] = [bay.x, 0.0, bay.z, 0.0, 0.0]
		var parked: bool = FarmCommands.execute(who, &"buy_wide_treads", []) == GameState.BRAM_PARK
		var bought: bool = _press(ui, id) and _press(ui, id) and GameState.owned_standards.has(id)
		FarmCommands.remote = remote
		FarmCommands.guest = false
		if not refused:
			return "The host sold a standard to a distant guest."
		if not parked or GameState.has_wide_treads:
			return "The guest used the host's parked rover."
		return "" if bought and GameState.credits < 5000 else "The guest could not buy on foot.")


func test_stall_fits_and_refresh_keeps_place() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		ui.tools.pressed.emit()
		return await check_layout(ui))


func check_layout(ui: OfferSheet) -> String:
	var root: Window = ui.get_tree().root
	var before: float = root.content_scale_factor
	var old_size: Vector2i = root.content_scale_size
	var old_window: Vector2i = root.size
	root.content_scale_size = Vector2i(1280, 720)
	root.size = Vector2i(1280, 720)
	var error: String = ""
	for scale: float in [1.0, 1.15, 1.25]:
		root.content_scale_factor = scale
		var extent: Vector2 = Vector2(1280, 720) / scale
		ui._fit()
		for frame: int in 4:
			await ui.get_tree().process_frame
		if ui.sheet.size.y > extent.y or ui.sheet.size.x > extent.x * FieldPhoneHUD.left_anchor(extent) or ui.scroll.size.y < 100:
			error = "Outside the page at %s: %s" % [scale, ui.sheet.size]
		var key: Button = ui.rows.find_children("*", "Button", true, false)[0]
		key.grab_focus()
		ui.scroll.scroll_vertical = 45
		var offset: int = ui.scroll.scroll_vertical
		var id: String = key.get_meta(PadPlace.KEY)
		GameState.credits += 1
		GameClock.elapsed_days += 1.0
		ui.refresh()
		await ui.get_tree().process_frame
		if root.gui_get_focus_owner().get_meta(PadPlace.KEY, "") != id or ui.scroll.scroll_vertical != offset:
			error = "Refresh moved focus or scroll at %s." % scale
	root.content_scale_factor = before
	root.size = old_window
	root.content_scale_size = old_size
	return error

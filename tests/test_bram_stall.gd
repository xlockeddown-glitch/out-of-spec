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


func _ids(ui: OfferSheet) -> Array:
	return ui.rows.find_children("*", "Button", true, false).map(func(key: Button) -> String: return str(key.get_meta(PadPlace.KEY)))


func test_the_harvest_sells_from_the_first_row() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		GameState.harvest_bin.clear()
		ui.refresh()
		if "sell" in _ids(ui):
			return "An empty bin has nothing to sell."
		GameState.harvest_bin.append({"crop_id": "dust_turnip", "in_spec": true})
		ui.refresh()
		var pays: int = GameState.harvest_bin_value(GameState.local_player_id)
		var had: int = GameState.credits
		if _ids(ui).is_empty() or _ids(ui)[0] != "sell":
			return "The sale is not the first row: %s" % [_ids(ui)]
		if not _press(ui, "sell"):
			return "The sale can't be pressed."
		await Engine.get_main_loop().process_frame
		if not GameState.harvest_bin.is_empty() or GameState.credits != had + pays or "sell" in _ids(ui):
			return "One press should sell for %d: %d credits more, %s" % [pays, GameState.credits - had, _ids(ui)]
		return "")


func test_on_foot_the_rovers_own_goods_come_last() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		GameState.park_rover(GameState.rover_for(GameState.local_player_id), Transform3D(Basis.IDENTITY, Vector3(60.0, 0.0, 60.0)))
		ui.refresh()
		var ids: Array = _ids(ui)
		if ids.slice(-2) != ["treads", "studs"] or ids.find("can") != 0:
			return "On foot the list is %s." % [ids]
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


func test_fuel_can_row_shows_why_bram_refuses() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		var who := GameState.local_player_id
		GameState.credits = 0
		GameState.rover_cans[GameState.rover_for(who)] = 0.0
		GameState.rover_fuel[GameState.rover_for(who)] = RoverFuel.TANK_L
		ui.refresh()
		var why := GameState.buy_can_problem(who)
		for key: Button in ui.rows.find_children("*", "Button", true, false):
			if key.get_meta(PadPlace.KEY) != "can":
				continue
			var label := key.get_parent().get_child(1) as Label
			if why == "" or not key.disabled or key.text != "BUY" or not label.text.contains(why):
				return "The full tank should rule out a free can and say why: " + label.text
			key.pressed.emit()
			if GameState.fuel_can_in_hand(who) != 0.0 or GameState.credits != 0 or ui.busy:
				return "The disabled can row started a sale."
			return ""
		return "The refused can disappeared.")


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


## Presses `id` while the reply is held back, then lets the wait run out.
func _lose(ui: OfferSheet, id: String) -> bool:
	var pressed: bool = _press(ui, id) and ui.busy
	reply.emit(null)
	return pressed and ui._uncertain.has(id)


func _as_guest(body: Callable) -> Variant:
	var remote: Callable = FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return await reply
	var out: Variant = await body.call()
	reply.emit("")
	FarmCommands.cancel_wait()
	FarmCommands.remote = remote
	FarmCommands.guest = false
	return out


func test_a_late_answer_opens_the_row_again() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		return await _as_guest(func() -> String:
			for late: String in ["", "No room."]:
				if not _lose(ui, "can") or _press(ui, "can"):
					return "A lost reply must lock the row."
				CoopSession.late_answer.emit(&"buy_fuel_can", [RoverFuel.CAN_PRICE_CR], late)
				if ui._uncertain.has("can") or ui.hint != (late if late != "" else "Here's your can, Doc. Cap's on tight."):
					return "A late answer %s must open the row and show it, saw '%s'." % [late, ui.hint]
				if not _press(ui, "can"):
					return "The row stayed locked after the real answer."
				reply.emit("No room.")
			if not _lose(ui, "can"):
				return "Locked again."
			CoopSession.late_answer.emit(&"buy_fuel_can", [1], "")
			CoopSession.late_answer.emit(&"buy_wide_treads", [], "")
			if not ui._uncertain.has("can"):
				return "Another press's answer must not open the row."
			GameState.credits -= 1
			ui.refresh()
			return "" if not ui._uncertain.has("can") and _press(ui, "can") else "The farm showing the outcome must open the row.")
	)


func test_hint_does_not_outlive_the_visit() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		if not _press(ui, "nuts") or ui.hint == "":
			return "A sale must leave a line."
		ui.close()
		if not ui.open() or ui.hint != "" or ui.message.text != "What needs fixing, Doc?":
			return "The old sale's line replaced the greeting: '%s'." % ui.message.text
		return "")


func test_leaving_while_an_answer_is_pending() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		return await _as_guest(func() -> String:
			var keys: Array[InputEvent] = []
			var esc := InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			esc.physical_keycode = KEY_ESCAPE
			esc.pressed = true
			keys.append(esc)
			var back := InputEventJoypadButton.new()
			back.button_index = JOY_BUTTON_B
			back.pressed = true
			keys.append(back)
			for key: InputEvent in keys:
				if not _press(ui, "can") or not ui.busy:
					return "No pending press."
				ui._input(key)
				if ui.visible or RoverController.input_blocked:
					return "Esc or B must leave the stall with the answer pending."
				reply.emit("No room.")
				if ui.hint != "" or ui.busy:
					return "The answer came to a closed stall and left a line."
				if not ui.open():
					return "Could not reopen."
			return "")
	)


func test_a_stick_held_at_opening_does_not_move_focus() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		ui.close()
		var list: Callable = Pads.list
		Pads.list = func() -> Array[int]: return [0] as Array[int]
		var motion := InputEventJoypadMotion.new()
		motion.device = 0
		motion.axis = JOY_AXIS_LEFT_Y
		motion.axis_value = 1.0
		Input.parse_input_event(motion.duplicate())
		Input.flush_buffered_events()
		var opened: bool = ui.open()
		var first: Control = ui.get_viewport().gui_get_focus_owner()
		ui._input(motion)
		var kept: bool = ui.get_viewport().gui_get_focus_owner() == first
		motion.axis_value = 0.0
		Input.parse_input_event(motion.duplicate())
		Input.flush_buffered_events()
		ui._input(motion)
		motion.axis_value = 1.0
		ui._input(motion)
		var moved: bool = ui.get_viewport().gui_get_focus_owner() != first
		Pads.list = list
		return "" if opened and kept and moved else "A held stick must not act until it is let go: kept %s, moved %s." % [kept, moved])


func test_a_note_over_the_sheet_takes_the_keys() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		var key := InputEventAction.new()
		key.action = &"ui_cancel"
		key.pressed = true
		var focus: Control = ui.get_viewport().gui_get_focus_owner()
		PlaytestNotes._box.show()
		ui._input(key)
		var stayed: bool = ui.visible
		PlaytestNotes._box.hide()
		ui._input(key)
		return "" if stayed and not ui.visible and focus != null else "Esc for the note must not close the sheet under it.")


func test_borrower_can_buy_a_standard_but_cannot_service_absent_wheels() -> String:
	return await _at_stall(func(_ui: BramStallUI) -> String:
		var who := "player_2"
		var own := GameState.ensure_player_rover(who)
		var loan := GameState.rover_for()
		var id: String = GameState.bram_catalog()[0]
		var held := CoopWalkers.borrowed
		CoopWalkers.borrowed = {who: loan}
		GameState.park_rover(own, BramBay.pose())
		GameState.park_rover(loan, Transform3D.IDENTITY)
		var refused: String = FarmCommands.execute(who, &"buy_standard", [id])
		GameState.park_rover(own, Transform3D.IDENTITY)
		GameState.park_rover(loan, BramBay.pose())
		var wheels: String = FarmCommands.execute(who, &"service_wheels", [])
		var bought: String = FarmCommands.execute(who, &"buy_standard", [id])
		CoopWalkers.borrowed = held
		if refused == "" or wheels != GameState.BRAM_PARK or not GameState.wheels_due():
			return "Bram must check the driver for sales and the owner's tractor for service."
		return "" if bought == "" and GameState.owned_standards.has(id) else "Bram refused the borrower. " + bought)


func test_service_wheels_needs_the_askers_own_rover_in_the_bay() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		var who: String = "player_2"
		var bay: Vector3 = BramBay.pose().origin
		CoopWalkers.out[who] = [bay.x, 0.0, bay.z, 0.0, 0.0]
		var due: bool = GameState.wheels_due()
		var said: Variant = FarmCommands.execute(who, &"service_wheels", [])
		CoopWalkers.out.erase(who)
		var far: Variant = FarmCommands.execute(who, &"service_wheels", [])
		return "" if due and said == GameState.BRAM_PARK and far != "" and GameState.wheels_due() else "A friend's rover in the bay serviced someone else's wheels: '%s', '%s'." % [said, far])

func test_driving_comes_back_when_the_stall_closes_under_the_torque_game() -> String:
	var held_out: Dictionary = CoopWalkers.out.duplicate(true)
	var result: String = await preload("res://tests/test_photo_mode.gd").new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var who: String = GameState.local_player_id
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		GameState.player_places[who] = [ZonePresence.FARM, 0]
		CoopWalkers.out.clear()
		GameState.tier1_unlocked = true
		GameState.lab_gates_kept = GameState.all_lab_gate_ids()
		GameState.wheel_meters = GameState.wheel_service_due_m() + 10.0
		GameState.park_rover(GameState.rover_for(who), Transform3D(Basis.IDENTITY, bay))
		farm._rover.global_position = bay
		farm._bram_bay.rover_inside = true
		MinigameSettings.mark_practiced(MinigameScore.TORQUE_TO_SPEC)
		GameState.update_quests([who] as Array[String], true)
		if not QuestEngine.has_minigame_step(GameState, MinigameScore.TORQUE_TO_SPEC, "", who):
			return "The Torque to Spec step did not open."
		RoverController.input_blocked = false
		if not farm._stall.open() or not RoverController.input_blocked:
			return "The stall must open and take the controls."
		var done: Array = []
		var service: Callable = func() -> void: done.append(await farm._service_at_stall())
		service.call()
		for frame: int in 30:
			if farm._torque_game != null and farm._torque_game.is_playing():
				break
			await farm.get_tree().process_frame
		if farm._torque_game == null or not farm._torque_game.is_playing():
			return "The torque game did not start."
		GameState.park_rover(GameState.rover_for(who), Transform3D(Basis.IDENTITY, bay + Vector3(40.0, 0.0, 0.0)))
		farm._rover.global_position = bay + Vector3(40.0, 0.0, 0.0)
		farm._stall._process(0.3)
		if farm._stall.visible:
			return "The stall must close when the rover leaves."
		farm._torque_game.finished.emit(80)
		for frame: int in 5:
			await farm.get_tree().process_frame
		if done.is_empty() or RoverController.input_blocked:
			return "Driving stayed locked after the stall closed under the game: %s." % [done]
		return "")
	CoopWalkers.out = held_out
	return result


## A rover this far to the side of the bay's middle, and whether the bay's box also holds it.
func _wheels_with_rover_at(side: Vector3, in_box: bool) -> String:
	var held_out: Dictionary = CoopWalkers.out.duplicate(true)
	var result: String = await preload("res://tests/test_photo_mode.gd").new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var who: String = GameState.local_player_id
		var at: Vector3 = RoverAutopilot.stop_position("bram_bay") + side
		GameState.player_places[who] = [ZonePresence.FARM, 0]
		CoopWalkers.out.clear()
		GameState.tier1_unlocked = true
		GameState.lab_gates_kept = GameState.all_lab_gate_ids()
		GameState.wheel_meters = GameState.wheel_service_due_m() + 10.0
		GameState.park_rover(GameState.rover_for(who), Transform3D(Basis.IDENTITY, at))
		farm._rover.global_position = at
		farm._bram_bay.rover_inside = in_box
		MinigameSettings.mark_practiced(MinigameScore.TORQUE_TO_SPEC)
		GameState.update_quests([who] as Array[String], true)
		RoverController.input_blocked = false
		var done: Array = []
		var service: Callable = func() -> void: done.append(await farm._service_at_stall())
		service.call()
		for frame: int in 30:
			if farm._torque_game != null and farm._torque_game.is_playing():
				break
			await farm.get_tree().process_frame
		var played: bool = farm._torque_game != null and farm._torque_game.is_playing()
		if played:
			farm._torque_game.finished.emit(80)
			for frame: int in 5:
				await farm.get_tree().process_frame
		return "%s|%s|%s" % [played, done, GameState.wheels_due()])
	CoopWalkers.out = held_out
	return result


func test_a_rover_to_the_side_plays_the_torque_game_and_keeps_its_score() -> String:
	var said: String = await _wheels_with_rover_at(Vector3(3.3, 0.0, 0.0), false)
	if not said.begins_with("true|[\"\"]|false"):
		return "A rover inside the bay's circle but outside its box must play the game and be serviced, got %s." % said
	return ""


func test_a_rover_in_the_corner_is_told_to_park() -> String:
	var held_out: Dictionary = CoopWalkers.out.duplicate(true)
	var result: String = await preload("res://tests/test_photo_mode.gd").new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var who: String = GameState.local_player_id
		var at: Vector3 = RoverAutopilot.stop_position("bram_bay") + Vector3(3.9, 0.0, 3.9)
		GameState.player_places[who] = [ZonePresence.FARM, 0]
		CoopWalkers.out.clear()
		GameState.tier1_unlocked = true
		GameState.wheel_meters = GameState.wheel_service_due_m() + 10.0
		GameState.park_rover(GameState.rover_for(who), Transform3D(Basis.IDENTITY, at))
		farm._rover.global_position = at
		farm._bram_bay.rover_inside = true
		farm._hud._log_lines.clear()
		farm._try_wheel_service()
		for frame: int in 3:
			await farm.get_tree().process_frame
		if farm._torque_game != null and farm._torque_game.is_playing():
			return "The game must not start from the corner."
		for line: Variant in farm._hud._log_lines:
			if GameState.BRAM_PARK in str(line):
				return ""
		return "The corner must say '%s', got %s." % [GameState.BRAM_PARK, farm._hud._log_lines])
	CoopWalkers.out = held_out
	return result


func test_stall_fits_and_refresh_keeps_place() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		ui.tools.pressed.emit()
		return await check_layout(ui))


func test_a_button_scrolled_out_of_sight_is_not_pressed() -> String:
	return await _at_stall(func(ui: BramStallUI) -> String:
		for frame: int in 4:
			await ui.get_tree().process_frame
		var trade: Button = null
		for key: Button in ui.rows.find_children("*", "Button", true, false):
			if key.get_meta(PadPlace.KEY) == "treads":
				trade = key
		trade.grab_focus()
		# A tall gap above the list pushes the focused button below the window.
		var gap := Control.new()
		gap.custom_minimum_size.y = 3000.0
		ui.rows.add_child(gap)
		ui.rows.move_child(gap, 0)
		for frame: int in 2:
			await ui.get_tree().process_frame
		ui.scroll.scroll_vertical = 0
		var accept := InputEventAction.new()
		accept.action = &"ui_accept"
		accept.pressed = true
		var hidden: bool = not ui.scroll.get_global_rect().has_point(trade.get_global_rect().get_center())
		ui._input(accept)
		if not hidden or GameState.has_wide_treads:
			return "One press must not buy an unseen Trade (hidden %s)." % hidden
		for frame: int in 2:
			await ui.get_tree().process_frame
		ui._input(accept)
		return "" if GameState.has_wide_treads else "Once in view, the press must buy.")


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


func test_walking_to_bram_keeps_a_round_helper_without_a_tractor() -> String:
	var setup := preload("res://tests/test_minigame_helper.gd").new()
	var env: Dictionary = setup._env(["player_1", "player_2"] as Array[String])
	var farm: Node = env.gs
	var commands: Node = env.commands
	var walkers: Node = env.walkers
	farm.walkers_node = walkers
	farm.rovers_node = env.rovers
	var who := "player_1"
	var friend := "player_2"
	var bay := BramBay.pose().origin
	for player: String in [who, friend]:
		farm.player_places[player] = [ZonePresence.FARM, 0]
		farm.park_rover(farm.ensure_player_rover(player), Transform3D.IDENTITY)
	walkers.stand(who, bay)
	walkers.stand(friend, bay + Vector3.RIGHT)
	var start: Dictionary = commands.execute(who, &"start_minigame", [CoopWatch.BRAM_BAY, friend])
	var kept: String = commands._take_round_helper(who, CoopWatch.BRAM_BAY)
	var service: String = commands.execute(who, &"service_wheels", [])
	walkers.stand(who, bay + Vector3.RIGHT * 20.0)
	var far: Dictionary = commands.execute(who, &"start_minigame", [CoopWatch.BRAM_BAY, friend])
	setup._free_env(env)
	if not start.get("ok", false) or start.get("helper") != friend or kept != friend:
		return "Bram lost the helper for a round on foot: %s." % [start]
	if service != GameState.BRAM_PARK:
		return "Service without the tractor must ask for it, got '%s'." % service
	if not far.get("refused", false) or far.get("reason", "") == "":
		return "A walker 20 m away started a round at Bram's bay."
	return ""


func test_last_scooter_step_into_the_wash_counts_once() -> String:
	await (Engine.get_main_loop() as SceneTree).physics_frame
	var tractor := preload("res://tests/test_earn_tractor.gd").new()
	return tractor._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var who: String = GameState.local_player_id
		var walker: Walker = farm._walkers._own
		var dry := Vector2(63, 12)
		var wet := Vector2(63, 10)
		for i: int in 16:
			var middle := dry.lerp(wet, 0.5)
			if FirstWheels.wading(middle):
				wet = middle
			else:
				dry = middle
		walker.collision_mask = 0
		walker.global_position = Vector3(dry.x, Terrain.height(dry, GameState.dug), dry.y)
		walker.rotation.y = 0.0
		walker.paddle_walk = func() -> Vector3: return Vector3.FORWARD
		CoopWalkers.stand(who, walker.global_position)
		GameState.stone_pieces[Terrain.cell_at(dry)] = StonePieces.PAD
		GameState._give_ride(who, FirstWheels.ELECTRIC)
		GameState.ride_used.erase(who)
		GameState._ride_m_left.erase(who)
		GameState._walk_m_left.erase(who)
		CoopWalkers.toggle_ride(who, FirstWheels.ELECTRIC)
		if not CoopWalkers.rolling.has(who):
			return "Could not get on the scooter beside the wash."
		CoopWalkers.roads[who].pace = 8.0
		var blocked: bool = RoverController.input_blocked
		RoverController.input_blocked = false
		walker._physics_process(1.0 / 60.0)
		RoverController.input_blocked = blocked
		var there := Vector2(walker.global_position.x, walker.global_position.z)
		var step := dry.distance_to(there)
		if not FirstWheels.wading(there) or step <= 0.0 or CoopWalkers.rolling.has(who) or walker.model.speed_mps != 0.0:
			return "The scooter did not stop at the water's edge."
		if not is_equal_approx(GameState.ride_used.get(who, 0.0), step) or not is_equal_approx(GameState._ride_m_left.get(who, 0.0), step):
			return "The last %.4f m did not count once for both charge and riding." % step
		return "" if GameState._walk_m_left.get(who, 0.0) == 0.0 else "The last ride counted again on foot.")


## A guest steps off before sending the stop. The host sees no riding speed for this stretch.
func test_guest_stop_in_the_wash_drains_charge_without_ride_xp() -> String:
	var setup := preload("res://tests/test_minigame_helper.gd").new()
	var env: Dictionary = setup._env(["player_1", "player_2"] as Array[String])
	var farm: Node = env.gs
	var walkers: Node = env.walkers
	var who := "player_2"
	var dry := Vector2(63, 12)
	var wet := Vector2(63, 10)
	var start := Vector3(dry.x, Terrain.height(dry, farm.dug), dry.y)
	farm._give_ride(who, FirstWheels.ELECTRIC)
	walkers.stand(who, start, 0)
	walkers._on_walked(who, [start.x, start.y, start.z, 0.0, 8.0, "@electric"], 100)
	walkers._on_walked(who, [wet.x, Terrain.height(wet, farm.dug), wet.y, 0.0, 0.0], 350)
	var used: float = farm.ride_used.get(who, 0.0)
	var ridden: float = farm._ride_m_left.get(who, 0.0)
	var walked: float = farm._walk_m_left.get(who, 0.0)
	setup._free_env(env)
	if not FirstWheels.wading(wet) or not is_equal_approx(used, dry.distance_to(wet)):
		return "The guest's last stretch into the wash did not drain the battery."
	return "" if ridden == 0.0 and walked == 0.0 else "The guest's stopped pose earned riding or walking distance."

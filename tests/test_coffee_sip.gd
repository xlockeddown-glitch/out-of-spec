extends "res://tests/coop_farm.gd"
## A cup lives on the walker, never in the farm book.

const HOST: String = GameState.HOST_PLAYER_ID
const Orders: GDScript = preload("res://tests/test_coffee_orders.gd")
var _tree := Engine.get_main_loop() as SceneTree


func _frames() -> void:
	await _tree.physics_frame
	await _tree.physics_frame
	await _tree.process_frame
	await _tree.process_frame


func _shown(model: WalkerModel) -> bool:
	return is_instance_valid(model._cup) and model._cup.is_visible_in_tree()


func _at_hatch(body: Callable) -> String:
	var saved: Dictionary = SaveGame.snapshot()
	var reduced: bool = GameSettings.reduced_effects()
	var paused: bool = GameClock.paused
	GameClock.paused = true
	GameSettings.set_reduced_effects(false)
	GameState.credits = 10 * CoffeeOrders.iced_price()
	await _frames()
	Orders.new()._open(GameState, CoopWalkers)
	var walkers := FarmWalkers.new()
	walkers.rover = RoverController.new()
	walkers.camera = IsoCamera.new()
	walkers.rover.satellite_relay = SatelliteRelay.new()
	walkers.rover.add_child(walkers.rover.satellite_relay)
	walkers.rover.process_mode = Node.PROCESS_MODE_DISABLED
	walkers.add_child(walkers.rover)
	walkers.add_child(walkers.camera)
	_tree.root.add_child(walkers)
	await _frames()
	var ui := CoffeeTruckUI.new()
	_tree.root.add_child(ui)
	var result: Variant = await body.call(walkers._own.model, ui)
	if is_instance_valid(ui):
		ui.free()
	walkers.free()
	MealBuffs.clear()
	GameSettings.set_reduced_effects(reduced)
	GameClock.paused = paused
	var back: String = SaveGame.restore(saved)
	if back != "":
		return back
	return result if result is String else "The drink test stopped early."


func test_three_purchases_one_cup_three_sips_and_walking() -> String:
	return await _at_hatch(func(model: WalkerModel, ui: CoffeeTruckUI) -> String:
		for purchase: int in 3:
			await ui._buy()
		if GameState.credits != 7 * CoffeeOrders.iced_price():
			return "Each of the three coffees should be paid for."
		# The screen can outlast the entire gesture.
		model._process(12.0)
		await _frames()
		if _shown(model) or MealBuffs.remaining(HOST, MealBuffs.MOVE_SPEED) <= 0.0:
			return "Before Bye only the boost should show."
		model.hide()
		ui.close()
		await _frames()
		if CoopWalkers._cups.get(HOST, 0) != -1:
			return "The hidden buyer missed the start."
		model.show()
		await _frames()
		if not _shown(model) or model._cup.get_parent() != model._hands[1] or RoverController.input_blocked:
			return "Closing the screen should leave a cup in a free walker's glove."
		if model._cup.scene_file_path != CuteLook.model_path(CoffeeTruckView.CUP_MODEL):
			return "It should be the truck's own cup."
		var start: int = CoopWalkers._cups[HOST]
		var peaks: int = 0
		var up: bool = false
		var walked: bool = false
		model.speed_mps = Walker.SPEED_MPS
		for step: int in 100:
			model._motion.advance(model, 0.05)
			model._show_coffee(start + step * 50)
			walked = walked or absf(model._legs[0].rotation.x) > 0.3
			var sipping: bool = model._head.rotation.x > 0.12 and model._arms[1].rotation.x > 0.8
			peaks += int(sipping and not up)
			up = sipping
		if peaks != 3 or not walked or not _shown(model):
			return "Expected three lifts while walking, got %d." % peaks
		model._show_coffee(start + 5100)
		await _frames()
		return "" if not _shown(model) and CoopWalkers._cups.is_empty() else "Another cup was queued."
	)


func test_refusal_and_a_can_already_in_hand() -> String:
	return await _at_hatch(func(model: WalkerModel, ui: CoffeeTruckUI) -> String:
		GameState.credits = 0
		await ui._buy()
		if not CoopWalkers._cups.is_empty():
			return "No money, no coffee."
		GameState.credits = CoffeeOrders.iced_price()
		GameState.fuel_in_hand[HOST] = 2.0
		GameState.fuel_changed.emit()
		await ui._buy()
		ui.close()
		await _frames()
		return "" if not _shown(model) and model._fuel_can.visible and CoopWalkers._cups.is_empty() else "A cup shared the can hand."
	)


func test_busy_hands_a_seat_and_leaving_drop_the_cup() -> String:
	for reason: String in ["can", "meter", "seat", "place", "removed", "loaded", "lost"]:
		var problem: String = await _at_hatch(func(model: WalkerModel, ui: CoffeeTruckUI) -> String:
			await ui._buy()
			ui.close()
			await _frames()
			if not _shown(model):
				return "Missing cup before " + reason
			match reason:
				"can":
					GameState.fuel_in_hand[HOST] = 3.0
					GameState.fuel_changed.emit()
					if _shown(model):
						return "The cup stayed in the fuel can hand."
				"meter": model._motion.read()
				"seat": model.set_seated(true)
				"place": GameState.player_places[HOST] = [ZonePresence.DOME, 0]
				"removed": CoopWalkers.out.erase(HOST)
				"loaded": GameState.farm_loaded.emit()
				"lost": CoopSession.session_closed.emit()
			await _frames()
			if (is_instance_valid(model) and _shown(model)) or not CoopWalkers._cups.is_empty():
				return "Still drinking after " + reason
			return ""
		)
		if problem != "":
			return problem
	return ""


func test_still_cup_and_a_late_answer() -> String:
	return await _at_hatch(func(model: WalkerModel, ui: CoffeeTruckUI) -> String:
		GameSettings.set_reduced_effects(true)
		await ui._buy()
		ui.close()
		await _frames()
		if not _shown(model):
			return "Reduced effects lost the cup."
		var arm: Basis = model._arms[1].basis
		var start: int = CoopWalkers._cups[HOST]
		for ms: int in [850, 1700, 4900]:
			model._show_coffee(start + ms)
			if not _shown(model) or not model._arms[1].basis.is_equal_approx(arm) or model._head.rotation != Vector3.ZERO:
				return "The still pose changed."
		model._show_coffee(start + 5000)
		if _shown(model):
			return "Still holding the cup."
		var next := CoffeeTruckUI.new()
		_tree.root.add_child(next)
		var remote: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> String:
			GameState.farm_loaded.emit()
			await _tree.process_frame
			# Back at the hatch on the new farm before the old answer comes.
			Orders.new()._open(GameState, CoopWalkers)
			return ""
		await next._buy()
		FarmCommands.remote = remote
		FarmCommands.guest = false
		next.free()
		return "" if CoopWalkers._cups.is_empty() else "The old farm left a drink waiting."
	)


func test_only_a_paid_guest_can_start_their_own_sips() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var host: Node = farm.walkers_node
		var peer: Node = guest.commands.walkers
		var buyers: Array[String] = [HOST, who]
		Orders.new()._open(farm, host, buyers)
		farm.credits = 4 * CoffeeOrders.iced_price()
		_host_end.tell_walkers(host.out)
		if not _both(func() -> bool: return peer.out.has(HOST) and peer.out.has(who)):
			return "No walkers."
		var link: int = _host_end._links.keys()[0]
		_host_end._links[link].tokens = SessionScript.BURST
		for packet: Array in [[SessionScript.SIP_READY], [SessionScript.SIP_READY, HOST], [SessionScript.SIP_READY, {}]]:
			_host_end._host_read(link, var_to_bytes(packet), Time.get_ticks_msec(), true)
		for value: Variant in [null, {}, 1, "unknown"]:
			guest._guest_read(var_to_bytes([SessionScript.SIP_TOLD, value]))
		if not host._cups.is_empty() or not peer._cups.is_empty():
			return "A guest started a sip without paying."
		if farm.coffee_buy(HOST) != "" or _ask(guest, &"coffee_buy") != "":
			return "The two sales failed."
		_host_end._host_read(link, var_to_bytes([SessionScript.SIP_READY, HOST]), Time.get_ticks_msec(), true)
		if host._cups[HOST] != -1 or host._cups[who] != -1:
			return "A guest chose the drinker."
		peer.coffee_paid(who)
		peer.coffee_ready(who)
		if not _both(func() -> bool: return host._cups[who] >= 0):
			return "The host missed the guest's sip."
		var first: int = host._cups[who]
		_host_end._host_read(link, var_to_bytes([SessionScript.SIP_READY]), Time.get_ticks_msec(), true)
		if host._cups[who] != first or host._cups[HOST] != -1:
			return "One sale was used twice."
		host.coffee_ready(HOST)
		if not _both(func() -> bool: return peer._cups.has(HOST)):
			return "The guest missed the host's sip."
		var late: Node = _join()
		if late == null or not late.commands.walkers._cups.is_empty():
			return "The late arrival saw an old cup."
		peer._on_told({})
		if not peer._cups.is_empty():
			return "A missing walker kept drinking."
		peer._on_told(host.out)
		if _ask(guest, &"coffee_buy") != "":
			return "No second sale."
		peer.coffee_paid(who)
		if not peer.has_coffee(who):
			return "No pending cup to clear on disconnect."
		guest.hang_up()
		if not peer._cups.is_empty():
			return "The disconnected guest kept a cup."
		guest.leave()
		if not _both(func() -> bool: return not host._cups.has(who)):
			return "A guest left a drink behind."
		return ""
	)


func test_chin_clearance_in_each_outfit() -> String:
	return await _at_hatch(func(model: WalkerModel, ui: CoffeeTruckUI) -> String:
		var shoulder: Vector3 = model._arms[1].position
		await ui._buy()
		ui.close()
		await _frames()
		var start: int = CoopWalkers._cups[HOST]
		model.set_coat_color("teal")
		for head: Dictionary in Loadout.PARTS[Loadout.HEAD]:
			for top: Dictionary in Loadout.PARTS[Loadout.UPPER]:
				model.set_loadout({ Loadout.HEAD: head.id, Loadout.UPPER: top.id })
				var hood: bool = head.id == &"canyon_respirator_hood"
				var chin: float = -0.45 if hood else -0.32
				# The bent end of the straw, in the cup's own voxel coordinates.
				for ms: int in range(0, 851, 50):
					model._show_coffee(start + ms)
					var tip: Vector3 = model._head.to_local(model._cup.to_global(Vector3(2.44, 8.37, -0.08)))
					if tip.y > 0.0 and tip.z > chin:
						return "The straw crossed the chin of %s." % head.id
					if ms == 850 and (tip.z < chin - 0.04 or tip.y < 0.02 or tip.y > 0.10):
						return "The straw missed %s at %s." % [head.id, tip]
		model._show_coffee(start + 5000)
		return "" if model._arms[1].position.is_equal_approx(shoulder) else "The shoulder stayed low."
	)


func test_a_friends_walker_holds_the_cup_until_missing() -> String:
	return await _at_hatch(func(model: WalkerModel, ui: CoffeeTruckUI) -> String:
		ui.close()
		var walkers := model.get_parent().get_parent() as FarmWalkers
		var friend: String = "player_2"
		var roster: Array[String] = CoopSession.players.duplicate()
		CoopSession.players.assign([HOST, friend])
		FarmCommands.guest = true
		var poses: Dictionary = CoopWalkers.out.duplicate(true)
		poses[friend] = poses[HOST].duplicate()
		CoopSession.walkers_told.emit(poses)
		CoopSession.sip_told.emit(friend)
		await _frames()
		var seen: bool = walkers._friends.has(friend) and _shown(walkers._friends[friend]) and not _shown(model)
		poses.erase(friend)
		CoopSession.walkers_told.emit(poses)
		await _frames()
		var gone: bool = not CoopWalkers.has_coffee(friend) and not walkers._friends.has(friend)
		FarmCommands.guest = false
		CoopSession.players.assign(roster)
		return "" if seen and gone else "Wrong friend or a cup without a walker."
	)

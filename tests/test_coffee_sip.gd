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


## The bent end of the straw, as the head sees it.
func _straw(model: WalkerModel) -> Vector3:
	return model._head.to_local(model._cup.to_global(HeroMotion.CUP_STRAW))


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
			model._hero.settle()
			walked = walked or absf(model._hero.feet[0].global_position.z - model._hero.feet[1].global_position.z) > 0.3
			var sipping: bool = model._head.rotation.x - model._head_pose.x > 0.12 and _straw(model).distance_to(model._motion.mouth(model)) < 0.06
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
			if not _shown(model) or not model._arms[1].basis.is_equal_approx(arm) or model._head.rotation != model._head_pose:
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
		# The new farm closes the counter, so nothing is left to wait for here.
		next._buy()
		await _frames()
		FarmCommands.remote = remote
		FarmCommands.guest = false
		if is_instance_valid(next):
			next.free()
			return "The old counter stayed open on the new farm."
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
		var bad: Array[Array] = [[SessionScript.SIP_READY, HOST], [SessionScript.SIP_READY, who], [SessionScript.SIP_READY, {}],
			[SessionScript.SIP_READY, null], [float(SessionScript.SIP_READY)], [str(SessionScript.SIP_READY)]]
		for packet: Array in bad:
			_host_end._links[link].tokens = SessionScript.BURST
			_host_end._host_read(link, var_to_bytes(packet), Time.get_ticks_msec(), true)
			if host._cups != ({ HOST: -1, who: -1 } as Dictionary[String, int]):
				return "A paid guest started a sip with %s." % [packet]
		_host_end._links[link].drive_tokens = SessionScript.DRIVE_BURST
		_host_end._host_read(link, var_to_bytes([SessionScript.SIP_READY]), Time.get_ticks_msec(), false)
		if host._cups[HOST] != -1 or host._cups[who] != -1:
			return "An unreliable packet started a sip."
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


## How far forward the face, or what is worn over it, comes in front of the mouth.
func _face(model: WalkerModel, mouth: Vector3) -> float:
	var front: float = INF
	for mesh: MeshInstance3D in model._head.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree() and mesh.mesh != null:
			for corner: Vector3 in mesh.mesh.get_faces():
				var at: Vector3 = model._head.to_local(mesh.global_transform * corner)
				if absf(at.x) < 0.05 and absf(at.y - mouth.y) < 0.04:
					front = minf(front, at.z)
	return front


func test_chin_clearance_in_each_outfit() -> String:
	return await _at_hatch(func(model: WalkerModel, ui: CoffeeTruckUI) -> String:
		var shoulder: Vector3 = model._arms[1].position
		await ui._buy()
		ui.close()
		await _frames()
		var start: int = CoopWalkers._cups[HOST]
		for id: String in HeroBody.ids():
			model.set_body(id)
			model.set_coat_color("teal")
			for head: Dictionary in Loadout.PARTS[Loadout.HEAD]:
				for top: Dictionary in Loadout.PARTS[Loadout.UPPER]:
					model.set_loadout({ Loadout.HEAD: head.id, Loadout.UPPER: top.id })
					var mouth: Vector3 = model._motion.mouth(model)
					if absf(_face(model, mouth) - mouth.z) > 0.04:
						return "The mouth of %s is not where %s with %s has it." % [mouth, id, head.id]
					for ms: int in range(0, 851, 50):
						model._show_coffee(start + ms)
						var tip: Vector3 = _straw(model)
						if tip.y > 0.0 and tip.z > mouth.z + 0.04:
							return "The straw crossed the chin of %s with %s." % [id, head.id]
						if ms == 850 and tip.distance_to(mouth) > 0.04:
							return "The straw missed %s with %s at %s." % [id, head.id, tip]
		shoulder = model._arms[1].position
		model._show_coffee(start + 5000)
		model._process(0.5)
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


func test_the_connection_says_who_sips() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var other: Node = _join()
		if other == null:
			return "No second guest."
		var host: Node = farm.walkers_node
		var ids: Array[String] = [guest.commands.state.local_player_id, other.commands.state.local_player_id]
		var buyers: Array[String] = [HOST, ids[0], ids[1]]
		Orders.new()._open(farm, host, buyers)
		for who: String in buyers:
			host.coffee_paid(who)
		if host._cups.size() != 3:
			return "All three should be waiting to drink: %s" % host._cups
		for turn: int in 2:
			var sent: bool = false
			for link: int in _host_end._links:
				if _host_end._links[link].player == ids[turn]:
					_host_end._links[link].tokens = SessionScript.BURST
					sent = _host_end._host_read(link, var_to_bytes([SessionScript.SIP_READY]), Time.get_ticks_msec(), true)
			if not sent or host._cups[ids[turn]] < 0:
				return "A right packet should start its own sender's sip."
			if host._cups[HOST] != -1 or (turn == 0 and host._cups[ids[1]] != -1):
				return "A packet started someone else's sip."
		return ""
	)


func test_only_a_right_word_from_the_host_shows_a_sip() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var peer: Node = guest.commands.walkers
		Orders.new()._open(farm, farm.walkers_node)
		_host_end.tell_walkers(farm.walkers_node.out)
		if not _both(func() -> bool: return peer.out.has(HOST)):
			return "No walkers."
		if not peer._can_drink(HOST):
			return "The host should be free to drink here."
		for junk: Array in [[], [HOST, 1], [HOST, HOST], [[HOST]], [{ HOST: 1 }], [null], [1], [StringName(HOST)], [HOST + " "]]:
			guest._guest_read(var_to_bytes([SessionScript.SIP_TOLD] + junk))
			if not peer._cups.is_empty():
				return "Junk showed a sip: %s" % [junk]
		guest._guest_read(var_to_bytes([SessionScript.SIP_TOLD, HOST]))
		return "" if peer._cups.get(HOST, -1) >= 0 else "The right word should show the sip."
	)


## A friend stands beside the player at the truck, with the player's own model and the friend's.
func _with_friend(body: Callable) -> String:
	return await _at_hatch(func(model: WalkerModel, ui: CoffeeTruckUI) -> String:
		ui.close()
		var friend: String = "player_2"
		var roster: Array[String] = CoopSession.players.duplicate()
		CoopSession.players.assign([HOST, friend])
		var pose: Array = CoopWalkers.out[HOST]
		CoopWalkers.stand(friend, Vector3(float(pose[0]), 0.0, float(pose[1])))
		CoopWalkers._heard_at[friend] = Time.get_ticks_msec()
		var view := WalkerModel.new(friend)
		model.get_parent().add_child(view)
		await _frames()
		var result: Variant = await body.call(friend, view, model)
		if is_instance_valid(view):
			view.free()
		FarmCommands.guest = false
		CoopWalkers.out.erase(friend)
		CoopSession.players.assign(roster)
		return result if result is String else "The friend test stopped early."
	)


func test_another_rover_or_a_zone_unlock_keeps_the_cup() -> String:
	return await _with_friend(func(friend: String, _view: WalkerModel, _model: WalkerModel) -> String:
		CoopWalkers.coffee_paid(HOST)
		CoopWalkers.coffee_paid(friend)
		var visit: int = CoopWalkers.coffee_visit
		# Everything a zone unlock tells.
		GameState.zones_unlocked.clear()
		PlaytestUnlock._open_zones(GameState)
		if GameState.zones_unlocked.is_empty() or GameState.rover_place_scope != "":
			return "The zones should be open."
		if not CoopWalkers.has_coffee(HOST) or not CoopWalkers.has_coffee(friend) or not CoopWalkers.is_out(HOST):
			return "A zone unlock took a cup."
		# The host stays on foot while the tractor job is open. The friend is seated.
		GameState.tractor_job = GameState.TRACTOR_JOB_RUN
		GameState.rover_place_changed.emit()
		if not CoopWalkers.is_out(HOST) or not CoopWalkers.has_coffee(HOST) or CoopWalkers.coffee_visit != visit:
			return "Another player's rover took the host's cup."
		if CoopWalkers.has_coffee(friend):
			return "Who was seated kept a cup."
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameState.rover_place_changed.emit()
		if CoopWalkers.has_coffee(HOST) or CoopWalkers.coffee_visit == visit:
			return "The host was seated and kept the cup."
		return ""
	)


func test_a_guest_keeps_a_friends_cup_until_the_host_says_where_they_are() -> String:
	return await _with_friend(func(friend: String, _view: WalkerModel, _model: WalkerModel) -> String:
		FarmCommands.guest = true
		var poses: Dictionary = CoopWalkers.out.duplicate(true)
		CoopSession.walkers_told.emit(poses)
		CoopSession.sip_told.emit(friend)
		var start: int = CoopWalkers.sips_started(friend)
		if start < 0:
			return "The friend should be drinking."
		GameState.rover_place_changed.emit()
		CoopWalkers.tick(Time.get_ticks_msec())
		if CoopWalkers.sips_started(friend) != start:
			return "The cup went before the host's word."
		CoopSession.walkers_told.emit(poses)
		if CoopWalkers.sips_started(friend) != start:
			return "The friend still stands there and lost the cup."
		GameState.rover_place_changed.emit()
		poses.erase(friend)
		CoopSession.walkers_told.emit(poses)
		return "" if not CoopWalkers.has_coffee(friend) else "The friend drove off with a cup."
	)


func test_a_view_never_ends_a_friends_sale() -> String:
	return await _with_friend(func(friend: String, view: WalkerModel, _model: WalkerModel) -> String:
		CoopWalkers.coffee_paid(friend)
		view._motion.read()
		view._process(0.05)
		if CoopWalkers.sips_started(friend) != -1 or not CoopWalkers.has_coffee(friend):
			return "The meter in a friend's hand ended the sale."
		CoopWalkers.coffee_ready(friend)
		var start: int = CoopWalkers.sips_started(friend)
		view._process(0.05)
		if start < 0 or CoopWalkers.sips_started(friend) != start or _shown(view):
			return "A friend's meter should only hide the cup."
		view._motion._reading_s = 0.0
		view._process(0.05)
		if _shown(view):
			return "The cup came back halfway."
		CoopWalkers.coffee_paid(friend)
		CoopWalkers._cups[friend] = start + 1
		view._process(0.05)
		if not _shown(view):
			return "The next coffee should show."
		view.free()
		if CoopWalkers.sips_started(friend) != start + 1:
			return "A freed view ended the sale."
		CoopWalkers.coffee_paid(friend)
		var next := WalkerModel.new(friend)
		_tree.root.add_child(next)
		next.free()
		return "" if CoopWalkers.has_coffee(friend) else "A freed view took a cup nobody had started."
	)


func test_a_cup_nobody_starts_is_given_up() -> String:
	return await _with_friend(func(friend: String, view: WalkerModel, _model: WalkerModel) -> String:
		CoopWalkers.coffee_paid(friend)
		var paid: int = CoopWalkers._paid_at[friend]
		CoopWalkers._heard_at[friend] = paid
		CoopWalkers.cup_age(friend, paid + CoopWalkers.CUP_WAIT_MS - 1)
		view._process(view._hero.number("gesture_every_s") + 0.5)
		if not CoopWalkers.has_coffee(friend) or view._motion._still_s > 0.0:
			return "The cup should wait, and the small habit with it."
		CoopWalkers.cup_age(friend, paid + CoopWalkers.CUP_WAIT_MS)
		if CoopWalkers.has_coffee(friend) or CoopWalkers._paid_at.has(friend):
			return "The cup waited for ever."
		# Long enough in small steps for the habit to begin and take a hand.
		for step: int in int((view._hero.number("gesture_every_s") + 0.6) / 0.05):
			view._process(0.05)
		return "" if view._motion._reaching[1] > 0.1 else "The small habit never came back."
	)


func test_the_sip_lies_over_the_walk_without_a_snap() -> String:
	return await _with_friend(func(friend: String, view: WalkerModel, _model: WalkerModel) -> String:
		view.speed_mps = Walker.SPEED_MPS
		for step: int in 60:
			view._motion.advance(view, 0.05)
		var lean: Vector3 = view._head.rotation
		var arm: Vector3 = view._arms[1].rotation
		if absf(lean.x) < 0.01:
			return "A walker's head should lean."
		CoopWalkers.coffee_paid(friend)
		CoopWalkers.coffee_ready(friend)
		var start: int = CoopWalkers.sips_started(friend)
		view._show_coffee(start)
		if not view._head.rotation.is_equal_approx(lean) or not view._arms[1].rotation.is_equal_approx(arm):
			return "The sip snapped in."
		# The walk is held still here, so every change is the sip's.
		var head: Vector3 = lean
		var hand: Vector3 = arm
		var most: float = 0.0
		for ms: int in range(10, CoopWalkers.CUP_MS, 10):
			view._show_coffee(start + ms)
			if view._head.rotation.distance_to(head) > 0.02 or view._arms[1].rotation.distance_to(hand) > 0.12:
				return "The pose jumped at %d ms." % ms
			head = view._head.rotation
			hand = view._arms[1].rotation
			most = maxf(most, head.x - lean.x)
		if most < 0.14 or most > 0.16:
			return "The sip should add its tilt to the lean, not %.3f." % most
		if head.distance_to(lean) > 0.02 or hand.distance_to(arm) > 0.02:
			return "The sip snapped out."
		# Interrupted at the chin, the arm eases back as well.
		view._show_coffee(start + 850)
		hand = view._arms[1].rotation
		view._stop_sipping()
		if _shown(view) or not view._arms[1].rotation.is_equal_approx(hand):
			return "Putting the cup away should not throw the arm."
		view._process(0.05)
		if view._sip_hold <= 0.0 or view._sip_hold >= 1.0:
			return "The arm should be on its way back."
		view._process(0.5)
		return "" if view._sip_hold == 0.0 and view._head.rotation == view._head_pose else "The arm never came back."
	)

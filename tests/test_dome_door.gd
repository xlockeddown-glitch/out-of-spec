extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID


func test_dome_door_distances_on_foot_and_tractor_host_and_guest() -> String:
	return _play(_door_distances)


func _door_distances(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var door: Vector2 = farm.dome_door_spot()
	var walkers: Node = farm.walkers_node
	for id: String in [ME, who]:
		farm.ensure_player_rover(id)
		var rid: String = farm.rover_for(id)
		# Tractor distances: 3 m & 5 m allowed; 20 m & 100 m refused.
		for d: float in [3.0, 5.0, 20.0, 100.0]:
			var at := Vector3(door.x - d, 0.0, door.y)
			farm.park_rover(rid, Transform3D(Basis.IDENTITY, at))
			farm.player_places[id] = [ZonePresence.FARM, 0]
			var chk: Dictionary = farm.dome_door_check(id)
			var expect_ok: bool = d <= farm.DOME_TRACTOR_REACH_M
			if bool(chk.ok) != expect_ok:
				return "%s tractor at %.0f m check ok=%s expected %s" % [id, d, chk.ok, expect_ok]
			var ack: String = farm.use_airlock(ZonePresence.DOME, id) if id == ME else str(_ask(guest, &"use_airlock", [ZonePresence.DOME]))
			if (ack == "") != expect_ok:
				return "%s tractor at %.0f m airlock='%s' expected ok=%s" % [id, d, ack, expect_ok]
			if not expect_ok and not ack.begins_with("Dome door:"):
				return "%s tractor far refusal missing direction: '%s'" % [id, ack]
			farm._in_transit.erase(id)

		# On foot distances: 3 m allowed; 5 m, 20 m, 100 m refused (host).
		# Guest gets AREA_SLACK_M for lag, so 5 m on foot is within 4 + 1.5 m, 20 m & 100 m refused.
		for d: float in [3.0, 5.0, 20.0, 100.0]:
			_walk(id, Vector2(door.x - d, door.y))
			farm.player_places[id] = [ZonePresence.FARM, 0]
			var expect_local_ok: bool = d <= farm.DOME_DOOR_REACH_M
			var chk: Dictionary = farm.dome_door_check(id)
			if bool(chk.ok) != expect_local_ok:
				return "%s foot at %.0f m check ok=%s expected %s" % [id, d, chk.ok, expect_local_ok]
			var expect_host_ok: bool = d <= farm.DOME_DOOR_REACH_M + (CoopWalkers.AREA_SLACK_M if id != ME else 0.0)
			var ack: String = farm.use_airlock(ZonePresence.DOME, id) if id == ME else str(_ask(guest, &"use_airlock", [ZonePresence.DOME]))
			if (ack == "") != expect_host_ok:
				return "%s foot at %.0f m airlock='%s' expected ok=%s" % [id, d, ack, expect_host_ok]
			if not expect_host_ok and not ack.begins_with("Dome door:"):
				return "%s foot far refusal missing direction: '%s'" % [id, ack]
			farm._in_transit.erase(id)
		walkers.out.erase(id)
	return ""


func test_on_foot_dome_save_load_sleep_and_friend_coop() -> String:
	return _play(_on_foot_lifecycle)


func _on_foot_lifecycle(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var door: Vector2 = farm.dome_door_spot()
	var parked_at := Transform3D(Basis.IDENTITY, Vector3(door.x - 15.0, 0.0, door.y))
	farm.ensure_player_rover(ME)
	farm.ensure_player_rover(who)
	farm.park_rover(farm.rover_for(ME), parked_at)
	farm.rover_lights = false
	farm.rover_battery[farm.rover_for(ME)] = 0.42

	# Walk to door on foot and enter dome.
	_walk(ME, door)
	var ack: String = farm.use_airlock(ZonePresence.DOME, ME)
	if ack != "" or not bool(farm.dome_on_foot.get(ME, false)):
		return "Host on-foot airlock failed: '%s'" % ack
	farm.report_place(ZonePresence.DOME, 0, ME)
	if farm.parked_rover_transform(farm.rover_for(ME)).origin.distance_to(parked_at.origin) > 0.01:
		return "Tractor moved when entering dome on foot."
	if farm.rover_lights or absf(farm.rover_charge(farm.rover_for(ME)) - 0.42) > 0.01:
		return "Tractor lights or battery changed."

	# Save and load while inside dome on foot.
	var saved: Dictionary = farm.farm_to_dict()
	var reloaded: GameStateScript = GameStateScript.new()
	reloaded.build_registry()
	var load_err: String = reloaded.farm_from_dict(saved)
	if load_err != "" or not bool(reloaded.dome_on_foot.get(ME, false)):
		reloaded.free()
		return "Save/load inside dome lost dome_on_foot: %s" % load_err
	reloaded.free()

	# Inside they are not on foot on the farm: nobody draws them there.
	if farm.walkers_node.is_out(ME):
		return "The host is still on foot on the farm while in the dome."

	# A guest does the same and hears nothing for a while: in the dome that matters to nobody.
	_walk(who, door)
	var bench: Array = [CoopWatch.BENCH, ""]
	var board: String = str(_ask(guest, &"accept_job", [0, "nope"]))
	var bench_said: String = str(_ask(guest, &"start_minigame", bench))
	if board != FarmCommands.JOB_BOARD_WALK or not bench_said.contains("On foot."):
		return "On foot on the farm the bench and the board should be refused: '%s', '%s'" % [bench_said, board]
	var copy: Node = guest.commands.walkers
	if not _told(farm, func() -> bool: return copy.out.has(who)):
		return "The guest was not told where they stand before going in: %s" % [copy.out]
	var g_ack: String = str(_ask(guest, &"use_airlock", [ZonePresence.DOME]))
	if g_ack != "":
		return "Guest on-foot airlock failed: '%s'" % g_ack
	_ask(guest, &"report_place", [ZonePresence.DOME, 0])
	if farm.walkers_node.is_out(who):
		return "The guest is still on foot on the farm while in the dome."
	if not _told(farm, func() -> bool: return copy.out.is_empty()):
		return "The guest still sees somebody on foot at the door: %s" % [copy.out]
	farm.walkers_node._heard_at[who] = Time.get_ticks_msec() - CoopWalkers.SILENT_MS - 1000
	farm.walkers_node.tick(Time.get_ticks_msec())
	for ask: Array in [[&"start_minigame", bench], [&"accept_job", [0, "nope"]], [&"buy_decor", ["no_such_piece"]]]:
		var answer: String = str(_ask(guest, ask[0], ask[1]))
		if answer.contains("On foot"):
			return "In the dome %s says: %s" % [ask[0], answer]

	# Out again, both stand at the door, on foot, and can walk back to the tractor.
	for id: String in [ME, who]:
		var out_ack: String = farm.use_airlock(ZonePresence.FARM, ME) if id == ME else str(_ask(guest, &"use_airlock", [ZonePresence.FARM]))
		if out_ack != "":
			return "%s could not leave the dome: '%s'" % [id, out_ack]
		if id == ME:
			farm.report_place(ZonePresence.FARM, 0, ME)
		else:
			_ask(guest, &"report_place", [ZonePresence.FARM, 0])
		var wrong: String = _not_at_door(farm, id)
		if wrong != "":
			return wrong
	if not _told(farm, func() -> bool: return copy.out.has(who) and copy.out.has(ME)):
		return "The guest was not told where they both stand: %s" % [copy.out]
	return ""


## The host says where walkers stand from its own tick, so keep that going while we wait.
func _told(farm: GameStateScript, done: Callable) -> bool:
	return _both(func() -> bool:
		farm.walkers_node.tick(Time.get_ticks_msec())
		return done.call())


func _not_at_door(farm: GameStateScript, id: String) -> String:
	if farm.dome_on_foot.has(id):
		return "%s: dome_on_foot was not cleared on returning to the farm." % id
	if not farm.walkers_node.is_out_on_farm(id):
		return "%s does not stand on foot after coming out." % id
	var at: Vector3 = farm.walkers_node.spot(farm.walkers_node.pose_of(id))
	var off: float = Vector2(at.x, at.z).distance_to(farm.dome_door_spot())
	return "" if off < 0.5 else "%s came out %.1f m from the door." % [id, off]


func test_lost_airlock_reply_cancels_only_the_attempted_crossing() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		_walk(who, farm.dome_door_spot() + Vector2.LEFT)
		var before: Array = farm.walkers_node.pose_of(who).duplicate()
		# A timeout reports the source scene again, even though the host accepted the request.
		if _ask(guest, &"use_airlock", [ZonePresence.DOME]) != "" or _ask(guest, &"report_place", [ZonePresence.FARM, 0]) != "":
			return "The guest could not cancel entry."
		if farm.dome_on_foot.has(who) or not farm.in_transit_of(who).is_empty() or farm.walkers_node.pose_of(who) != before:
			return "A lost entry reply moved the walker or left a return pending."
		if _ask(guest, &"use_airlock", [ZonePresence.DOME]) != "" or _ask(guest, &"report_place", [ZonePresence.DOME, 0]) != "":
			return "The guest could not walk in."
		if _ask(guest, &"use_airlock", [ZonePresence.FARM]) != "" or _ask(guest, &"report_place", [ZonePresence.DOME, 0]) != "":
			return "The guest could not cancel the exit."
		if not farm.dome_on_foot.get(who, false) or not farm.in_transit_of(who).is_empty() or farm.walkers_node.is_out(who):
			return "A lost exit reply cost the guest their walk back."
		return "")


func test_guest_rejoins_on_foot_after_walking_into_the_dome() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_host_end.player_left.connect(farm.forget_place)
		var who: String = guest.commands.state.local_player_id
		_walk(who, farm.dome_door_spot())
		if _ask(guest, &"use_airlock", [ZonePresence.DOME]) != "" or _ask(guest, &"report_place", [ZonePresence.DOME, 0]) != "":
			return "The guest could not walk in."
		var back := _session()
		back.profile._key = guest.profile.card().key
		guest.leave()
		if not _both(func() -> bool: return who not in _host_end.players) or farm.player_places.has(who) or farm.walkers_node.is_out(who):
			return "The guest did not leave the farm."
		farm.forget_place(who)  # dropped again before their first report
		if not farm.dome_on_foot.get(who, false):
			return "A second drop cost the guest their walk back."
		var sync := _watch(back)
		back.join(LOCAL, _host_end.port())
		if not _both(func() -> bool: return sync.has_farm()) or back.commands.state.local_player_id != who:
			return "The same guest could not rejoin."
		if _ask(back, &"report_place", [ZonePresence.FARM, 0]) != "":
			return "The returning guest could not report the farm."
		var wrong := _not_at_door(farm, who)
		if wrong != "":
			return wrong
		if not _told(farm, func() -> bool: return back.commands.walkers.out.has(who)):
			return "The returning guest never saw the walker."
		return "")


## The host's word decides where a guest who walked in stands on coming back.
func test_a_guest_comes_out_at_the_door_after_a_load_or_with_the_rover_gone() -> String:
	return _play(_back_from_the_dome)


func _back_from_the_dome(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var copy: Node = guest.commands.walkers
	for case: String in ["load", "rover came back", "rover gone"]:
		farm.ensure_player_rover(who)
		_walk(who, farm.dome_door_spot())
		var ack: String = str(_ask(guest, &"use_airlock", [ZonePresence.DOME]))
		_ask(guest, &"report_place", [ZonePresence.DOME, 0])
		if ack != "" or not farm.dome_on_foot.get(who, false):
			return "%s: the guest did not walk in: '%s'." % [case, ack]
		match case:
			"load":
				# What a load leaves: the table from the save, and no walkers at all.
				var loaded: GameStateScript = GameStateScript.new()
				loaded.build_registry()
				var why: String = loaded.farm_from_dict(farm.farm_to_dict())
				farm.dome_on_foot = loaded.dome_on_foot.duplicate(true)
				loaded.free()
				farm.walkers_node.out.clear()
				farm.player_places.erase(who)
				if why != "":
					return why
			"rover came back":
				_lend(farm, farm.rover_for(who))
				_lend(farm, "")
			"rover gone":
				_lend(farm, farm.rover_for(who))
		_ask(guest, &"report_place", [ZonePresence.FARM, 0])
		if case != "rover gone":
			var wrong: String = _not_at_door(farm, who)
			if wrong != "":
				return "%s: %s" % [case, wrong]
			if not _told(farm, func() -> bool: return copy.out.has(who)):
				return "%s: the guest was not told where they stand." % case
			continue
		# With the rover away there is no walker, and the dome takes them as they are.
		if farm.walkers_node.is_out(who) or farm.dome_on_foot.has(who):
			return "Rover gone: a walker stands on the farm with no rover to get back in."
		ack = str(_ask(guest, &"use_airlock", [ZonePresence.DOME]))
		_lend(farm, "")
		if ack != "":
			return "Rover gone: no way back into the dome: '%s'." % ack
	return ""


func _lend(farm: GameStateScript, rover_id: String) -> void:
	farm.rover_zone = ZoneDepth.ZONE if rover_id != "" else ""
	farm.rover_lent = rover_id != ""
	if rover_id != "":
		farm.rover_lent_from = rover_id


func test_a_lent_tractor_and_a_borrowed_one_at_the_door() -> String:
	return _play(_lent_and_borrowed)


func _lent_and_borrowed(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var walkers: Node = farm.walkers_node
	var door: Vector2 = farm.dome_door_spot()
	var near := Transform3D(Basis.IDENTITY, Vector3(door.x, 0.0, door.y))
	var far := Transform3D(Basis.IDENTITY, Vector3(door.x - 60.0, 0.0, door.y))
	for id: String in [ME, who]:
		farm.ensure_player_rover(id)
	walkers.out.clear()
	_lend(farm, farm.rover_for(who))
	var lent: Dictionary = farm.dome_door_check(who)
	var ack: String = str(_ask(guest, &"use_airlock", [ZonePresence.DOME]))
	_lend(farm, "")
	farm._in_transit.erase(who)
	if not lent.ok or lent.on_foot or ack != "":
		return "With the tractor lent to a zone the dome is shut: %s, '%s'." % [lent, ack]
	var held := SaveGame.snapshot()
	var local := GameState.local_player_id
	GameState.local_player_id = who
	var rovers: Node = preload("res://scripts/autoload/CoopRovers.gd").new()
	rovers.start(_host_end, farm)
	farm.rovers_node = rovers
	walkers.rovers = rovers
	# The rebuilt farm uses the autoload. Feed it the same answers as the guest's walkers.
	guest.commands.answered.connect(CoopWalkers._on_loan_answer)
	var problem := _borrowed_door(farm, guest, who, near, far)
	guest.commands.answered.disconnect(CoopWalkers._on_loan_answer)
	rovers.free()
	GameState.local_player_id = local
	var back := SaveGame.restore(held)
	return problem if problem != "" else back


func _borrowed_door(farm: GameStateScript, guest: Node, who: String, near: Transform3D, far: Transform3D) -> String:
	var walkers: Node = farm.walkers_node
	var copy: Node = guest.commands.walkers
	farm.tractor_job = GameState.TRACTOR_JOB_DONE
	farm.park_rover(farm.ROVER, Transform3D(Basis.IDENTITY, farm.TUNNEL_PAD))
	if farm.walk_tubes(ME) != "":
		return "The owner could not start the walk."
	walkers.stand(who, farm.TUNNEL_PAD + Vector3.LEFT)
	if _ask(guest, &"borrow_tractor", [farm.ROVER]) != "":
		return "The guest could not borrow the parked tractor."
	for at_door: bool in [false, true]:
		farm.park_rover(farm.rover_for(ME), near if at_door else far)
		farm.park_rover(farm.rover_for(who), far if at_door else near)
		var ack := str(_ask(guest, &"use_airlock", [ZonePresence.DOME]))
		if (ack == "") != at_door:
			return "Borrowed tractor at the door=%s: '%s'." % [at_door, ack]
	for place: String in [ZonePresence.DOME, ZonePresence.FARM]:
		if place == ZonePresence.FARM and _ask(guest, &"use_airlock", [place]) != "":
			return "The borrower could not leave the dome."
		if _ask(guest, &"report_place", [place, 0]) != "" or walkers.borrowed.get(who) != farm.ROVER or copy.borrowed != walkers.borrowed:
			return "The dome visit lost the loan."
	# Build the returning guest's farm with the two tractors still apart.
	GameState.park_rover(GameState.ensure_player_rover(ME), near)
	GameState.park_rover(GameState.ensure_player_rover(who), far)
	FarmCommands.guest = true
	var live: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(live)
	var problem := ""
	if live._rover.rover_id != farm.ROVER or not GameState.can_drive_rover(who, live._rover.rover_id):
		problem = "The door returned the guest to the empty tractor."
	elif live._walkers._driven_by(who) != live._rover:
		problem = "The driver's tag stayed at the empty tractor."
	live.free()
	FarmCommands.guest = false
	if problem != "":
		return problem
	if _ask(guest, &"use_airlock", [ZonePresence.DOME]) != "" or _ask(guest, &"report_place", [ZonePresence.DOME, 0]) != "":
		return "The borrower could not go back to the console."
	if _ask(guest, &"fast_travel", [ZoneDepth.ZONE]) != "" or _ask(guest, &"report_place", [ZoneDepth.ZONE, 0]) != "" or not walkers.is_in_zone(who):
		return "The console did not take the borrower to the tubes."
	var exit_at := farm.TUNNEL_EXIT
	walkers._put_in_zone(who, ZoneDepth.ZONE, 0, [exit_at.x, 0.0, exit_at.z, 0.0, 0.0])
	if _ask(guest, &"leave_zone") != "" or not walkers.is_out_on_farm(who):
		return "The borrower could not walk home from the tubes."
	copy.at_mouth(who)
	if walkers.borrowed.has(who) or copy.borrowed.has(who):
		return "Walking home from the console trip must return the tractor on both screens."
	return ""


func test_grey_phone_button_says_the_distance_and_points_the_arrow() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: Control = (load("res://ui/field_phone_hud.tscn") as PackedScene).instantiate()
	tree.root.add_child(hud)
	var held_choice: String = GameState._map_choice
	QuestGuide.stop_leading()
	var pressed: Array = [0]
	hud.enter_dome_pressed.connect(func() -> void: pressed[0] += 1)
	hud.set_dome_usable(false, "Dome door: 34 m northwest.")
	var button: Button = hud._dome_button
	var problem: String = ""
	if not button.disabled or button.text != "Dome door: 34 m northwest.":
		problem = "Far button is not grey with the line: '%s'" % button.text
	if problem == "":
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		button.gui_input.emit(click)
		if QuestGuide.map_target() != QuestGuide.DOME_DOOR:
			problem = "Pressing the grey button did not point the arrow at the door."
		elif pressed[0] != 1:
			problem = "Pressing the grey button did not reach the farm scene."
	if problem == "":
		hud.set_dome_usable(true)
		if button.disabled or not button.text.begins_with("ENTER DOME  ["):
			problem = "Close to the door the button should read ENTER DOME and its key, not '%s'." % button.text
	QuestGuide.lead_to(held_choice)
	hud.queue_free()
	return problem


func test_a_late_full_copy_keeps_a_guests_on_foot_flag_and_refuses_junk() -> String:
	return _play(_late_copy)


func _late_copy(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	farm.dome_on_foot[who] = true
	var saved: Dictionary = farm.farm_to_dict()
	var copy: GameStateScript = GameStateScript.new()
	copy.build_registry()
	var err: String = copy.farm_from_dict(saved)
	var kept: bool = bool(copy.dome_on_foot.get(who, false))
	copy.free()
	if err != "" or not kept:
		return "A late copy lost the guest's flag: '%s'." % err
	var bad: Dictionary = saved.duplicate(true)
	bad["dome_on_foot"] = {who: "yes"}
	if farm.farm_dict_problem(bad) == "":
		return "A non-bool flag was accepted."
	bad["dome_on_foot"] = "nope"
	if farm.farm_dict_problem(bad) == "":
		return "A non-table was accepted."
	var old: Dictionary = saved.duplicate(true)
	old.erase("dome_on_foot")
	if farm.farm_dict_problem(old) != "":
		return "An old save without the table was refused."
	farm._forget_a_guest([ME])
	return "A retired guest kept a dome return." if farm.dome_on_foot.has(who) else ""

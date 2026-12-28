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

	# Guest enters dome on foot; silence in CoopWalkers.tick must NOT pull guest into rover.
	_walk(who, door)
	var g_ack: String = str(_ask(guest, &"use_airlock", [ZonePresence.DOME]))
	if g_ack != "":
		return "Guest on-foot airlock failed: '%s'" % g_ack
	_ask(guest, &"report_place", [ZonePresence.DOME, 0])
	farm.walkers_node._heard_at[who] = Time.get_ticks_msec() - CoopWalkers.SILENT_MS - 1000
	farm.walkers_node.tick(Time.get_ticks_msec())
	if not farm.walkers_node.is_out_on_farm(who):
		return "Silent guest in dome was pulled back into rover."

	# Exit dome back to farm on foot clears dome_on_foot; player can walk back to tractor and get in.
	var out_ack: String = farm.use_airlock(ZonePresence.FARM, ME)
	if out_ack != "":
		return "Host exit from dome failed: '%s'" % out_ack
	farm.report_place(ZonePresence.FARM, 0, ME)
	if farm.dome_on_foot.has(ME):
		return "dome_on_foot was not cleared on returning to farm."
	if not farm.walkers_node.is_out_on_farm(ME):
		return "Host should stand on foot at the door after coming out."

	# Sleep in dome & day turn.
	farm._on_day_started(GameClock.get_day_index() + 1)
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
		if button.disabled or button.text != "ENTER DOME":
			problem = "Close to the door the button should read ENTER DOME."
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
	return ""

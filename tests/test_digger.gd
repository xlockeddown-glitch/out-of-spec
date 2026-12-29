extends RefCounted

const HOST := "player_1"
const PAL := "player_2"
const BUILD := &"build_digger"
const TUNE := &"calibrate_digger"
const Saves := preload("res://tests/test_save_state.gd")
const Stall := preload("res://tests/test_bram_stall.gd")
const Tractor := preload("res://tests/test_earn_tractor.gd")

signal reply(answer: String)


func _parts(gs: Node, who: String) -> void:
	gs.action_counts[who] = {"dig": {"count": 40, "xp": 200}, "prospect_dig_pocket": {"count": 3, "xp": 186}, "mine_fissure": {"count": 15, "xp": 0}}
	gs.quest_state["short_measure"] = {"accepted": 1, "done": 1, "steps_done": [], "players": [HOST], "base": {}, "shown": {}}


func test_guest_build_and_best_round() -> String:
	return await Stall.new()._at_stall(func(_ui: BramStallUI) -> String:
		var bay: Vector3 = BramBay.pose().origin
		CoopWalkers.stand(PAL, bay)
		_parts(GameState, PAL)
		GameState.action_counts[PAL].dig.count = 39
		if FarmCommands.execute(PAL, BUILD, []) == "" or FarmCommands.execute(PAL, TUNE, [95]) == "":
			return "Three parts built or tuned a bucket."
		GameState.action_counts[PAL].dig.count = 40
		var counts := GameState.action_counts.duplicate(true)
		CoopWalkers.out[PAL][0] += 60
		if FarmCommands.execute(PAL, BUILD, []) == "":
			return "Built outside the bay."
		CoopWalkers.stand(PAL, bay)
		if FarmCommands.execute(PAL, BUILD, [HOST]) == "" or FarmCommands.execute(PAL, BUILD, []) != "" or FarmCommands.execute(PAL, BUILD, []) == "":
			return "Expected one personal build."
		if GameState.diggers != {PAL: 0} or not GameState.rides.is_empty() or counts != GameState.action_counts or GameState.credits != 5000:
			return "Ownership, grade, parts or price."
		for score: Variant in [-1, 101, 99.0, "100"]:
			if FarmCommands.execute(PAL, TUNE, [score]) == "":
				return "Accepted a bad score."
		for score: int in [80, 60]:
			if FarmCommands.execute(PAL, TUNE, [score, HOST]) != "" or GameState.diggers[PAL] != 2:
				return "Lost the best round."
		return "")


func test_workbench_and_off() -> String:
	var stall := Stall.new()
	return await stall._at_stall(func(ui: BramStallUI) -> String:
		_parts(GameState, HOST)
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		if WhatNow._digger(GameState, HOST).get("id") != "digger/build":
			return "Missing workbench idea."
		if not stall._press(ui, "bench") or not stall._press(ui, "digger") or GameState.diggers.get(HOST) != 0:
			return "Missing build card."
		if not WhatNow._digger(GameState, HOST).is_empty():
			return "Offered a finished build."
		var mode := MinigameSettings.mode()
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		var rover := RoverController.new()
		var at := _plain(GameState)
		var args := [Vector3i(at.x, 0, at.y), 0]
		var problem := ""
		for grade: int in [0, 2, 3]:
			GameState.diggers[HOST] = grade
			ui.turn()
			var width := 2 if grade == 0 else 3
			var label: String = BuiltWheels.GRADES[maxi(1, grade)]
			var before := MechRules.condition(GameState, "rover", GameState.ROVER)
			var wear := MechRules.DIG_WEAR * (0.5 if grade == 3 else 1.0)
			if stall._press(ui, "pins") or label not in ui._shown[5].text or rover.dig_row(at, 0).size() != width:
				problem = "Wrong card or outline for " + label
			elif FarmCommands.execute(HOST, &"dig", args) != "" or GameState.dug.size() != width or GameState.diggers[HOST] != grade:
				problem = "Off changed the row or saved grade for " + label
			elif not is_equal_approx(before - MechRules.condition(GameState, "rover", GameState.ROVER), wear):
				problem = "Wrong wear for " + label
			elif FarmCommands.execute(HOST, &"fill", args) != "" or not GameState.dug.is_empty():
				problem = "Wrong fill for " + label
			if problem != "":
				break
		rover.free()
		MinigameSettings.set_mode(mode)
		return problem)


func test_every_row() -> String:
	for heading: int in 4:
		var right: Vector2i = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP][heading]
		var full := [Vector2i.ONE, Vector2i.ONE + right, Vector2i.ONE - right]
		for grade: int in 4:
			if BuiltWheels.row(Vector2i.ONE, heading, grade) != full.slice(0, mini(grade + 1, 3)):
				return "Wrong row for heading %d grade %d." % [heading, grade]
	return ""


func _plain(gs: Node) -> Vector2i:
	for x: int in range(-30, 30):
		var at := Vector2i(x, 20)
		var clear := true
		for side: Vector2i in [at, at + Vector2i.RIGHT, at + Vector2i.LEFT]:
			if gs.dig_problem(side) != "" or not ReferenceBlock.at(gs.world_seed, side).is_empty():
				clear = false
		if clear:
			return at
	return Vector2i.MAX


func test_host_reach_row_rewards_and_wear() -> String:
	var net := Tractor.new()
	var all := net._host_walkers(GameState.TRACTOR_JOB_DONE)
	var gs: Node = all[1]
	var cmd: Node = all[0].commands
	var at := _plain(gs)
	var cell := Vector3i(at.x, 0, at.y)
	var stand := Vector3(at.x * 2 + 1, 0, at.y * 2 + 3)
	gs.park_rover(gs.rover_for(PAL), Transform3D(Basis.IDENTITY, stand))
	for action: StringName in [&"dig", &"fill"]:
		if cmd.execute(PAL, action, [cell]) != BuiltWheels.NO_DIGGER or cmd.execute(PAL, action, [cell, 0, false]) != BuiltWheels.NO_DIGGER:
			return net._end_with("A bare tractor got past the host.")
	gs.diggers[PAL] = 3
	for action: StringName in [&"dig", &"fill"]:
		if cmd.execute(PAL, action, [cell, 0]) != FarmCommands.BAD_REQUEST_REFUSAL:
			return net._end_with("A guest used the host's mode for " + str(action))
		all[2].borrowed[PAL] = GameState.ROVER
		if cmd.execute(PAL, action, [cell, 0, false]) != BuiltWheels.NO_DIGGER:
			return net._end_with("Used a borrowed tractor for " + str(action))
		all[2].borrowed.erase(PAL)
	for args: Array in [[cell], [cell, -1, false], [cell, 4, false], [cell, 1.0, false], [cell, 0, [at]]]:
		if cmd.execute(PAL, &"dig", args) == "":
			return net._end_with("Accepted a forged row.")
	gs.stone_pieces[at] = StonePieces.WALL
	if cmd.execute(PAL, &"dig", [cell, 0, false]) != gs.STONE_IN_THE_WAY or not gs.dug.is_empty():
		return net._end_with("A refused middle changed the ground.")
	gs.stone_pieces.clear()
	for grade: int in [3, 2]:
		gs.diggers[PAL] = grade
		var before := MechRules.condition(gs, "rover", gs.rover_for(PAL))
		var wear := MechRules.DIG_WEAR * (0.5 if grade == 3 else 1.0)
		if cmd.execute(PAL, &"dig", [cell, 0, false]) != "" or gs.dug.size() != 3 or gs.skill_xp("earthworks", PAL) != 15:
			return net._end_with("Three fresh cuts should pay once each.")
		if not is_equal_approx(before - MechRules.condition(gs, "rover", gs.rover_for(PAL)), wear):
			return net._end_with("Wear should be once per press.")
		if cmd.execute(PAL, &"fill", [cell, 0, false]) != "" or not gs.dug.is_empty():
			return net._end_with("Fill missed a side.")
	all[2].stand(PAL, stand)
	return net._end_with("" if cmd.execute(PAL, &"dig", [cell]) == "" and gs.dug.size() == 1 else "Shovel was widened.")


func test_skip_sides() -> String:
	var gs: Node = Saves.new()._make_state()
	gs.diggers[HOST] = 2
	var at := _plain(gs)
	var right := at + Vector2i.RIGHT
	var cell := Vector3i(at.x, 0, at.y)
	var ok: bool = true
	for table: Dictionary in [gs.plantings, gs.tilled_cells, gs.structures, gs.stone_pieces, gs.dug]:
		var deep := is_same(table, gs.dug)
		if deep:
			table[right] = Terrain.MAX_DIG_STEPS
		elif is_same(table, gs.stone_pieces):
			table[right] = StonePieces.WALL
		elif is_same(table, gs.structures):
			table[right] = {"kind": "fence", "rot": 0}
		else:
			table[cell + Vector3i.RIGHT] = true
		var saved := table.duplicate(true)
		ok = ok and gs.digger_pass(cell, 0, true, HOST, false) == "" and gs.dug.get(right, 0) == (Terrain.MAX_DIG_STEPS if deep else 0)
		if not deep:
			gs.dug[right] = 1
			ok = ok and gs.digger_pass(cell, 0, false, HOST, false) == "" and gs.dug == {right: 1} and table == saved
		table.clear()
		gs.dug.clear()
	gs.free()
	return "" if ok else "A side was lost or dug through."


func test_saved_grade_and_late_model() -> String:
	var gs: Node = Saves.new()._make_state()
	gs.guest_ids["friend".sha256_text()] = PAL
	gs.next_player_number = 3
	_parts(gs, HOST)
	var old: Dictionary = gs.farm_to_dict()
	old.erase("diggers")
	gs.diggers[PAL] = 2
	var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var problems: PackedStringArray = []
	var why_old: String = gs.farm_from_dict(old)
	if why_old != "" or not gs.diggers.is_empty():
		problems.append("old farm '%s' %s" % [why_old, gs.diggers])
	var have := BuiltWheels.progress(gs, HOST, BuiltWheels.DIGGER)
	if have != {"bucket": 40, "teeth": 3, "arm": 15, "hoses": 1}:
		problems.append("old parts %s" % have)
	var line := "BRAM: Digging's a shovel job now, Doc. Unless you want to build something."
	if gs.phone_log.count(line) != 1:
		problems.append("Missing Bram's message on load.")
	var reloaded: String = gs.farm_from_dict(gs.farm_to_dict())
	if reloaded != "":
		problems.append("Reload before driving: " + reloaded)
	gs.add_rover_usage(1.0, HOST, GameState.ROVER)
	if gs.phone_log.count(line) != 1:
		problems.append("Bram's one message: %s" % [gs.phone_log])
	var why_saved: String = gs.farm_from_dict(saved)
	if why_saved != "" or gs.diggers != {PAL: 2}:
		problems.append("saved farm '%s' %s" % [why_saved, gs.diggers])
	for bad: Variant in [[], {PAL: -1}, {PAL: 4}, {PAL: 1.0}, {PAL: true}, {"player_3": 1}, {1: 0}]:
		if gs.farm_dict_problem(saved.merged({"diggers": bad}, true)) == "":
			problems.append("accepted %s" % [bad])
	var bytes := FarmSync.capture(gs)
	var told: Array = []
	gs.diggers_changed.connect(func() -> void: told.append(1))
	gs._forget_a_guest([HOST] as Array[String])
	if not gs.diggers.is_empty() or told != [1]:
		problems.append("a forgotten guest kept %s, told %s" % [gs.diggers, told])
	gs.free()
	if not problems.is_empty():
		return "; ".join(problems)
	return Tractor.new()._with_live(func() -> String:
		FarmCommands.guest = true
		var why := FarmSync.join(bytes)
		FarmCommands.guest = false
		if why != "" or GameState.diggers != {PAL: 2}:
			return "Join lost the grade."
		var rover := RoverController.new()
		rover.rover_id = GameState.rover_for(PAL)
		var root := Node3D.new()
		root.name = "VisualRoot"
		rover.add_child(root)
		(Engine.get_main_loop() as SceneTree).root.add_child(rover)
		var fitted := root.has_node("Digger/Arms/Bucket")
		CoopWalkers.mining_pose(PAL, "digger", "", "dig")
		CoopWalkers.scoops[PAL].start -= 260
		rover._step_digger(0)
		fitted = fitted and rover._digger.arm.rotation.x < 0.0
		rover.free()
		return "" if fitted else "Late join missed the bucket.")


func test_digger_poses_for_a_late_joiner() -> String:
	var net := Tractor.new()
	var all := net._host_walkers(GameState.TRACTOR_JOB_DONE)
	var host: Node = all[0]
	var walkers: Node = all[2]
	if not net._guest(host).is_guest():
		return net._end_with("The first guest could not join.")
	var guest: Node = net._session()
	var told: Array = []
	guest.pick_told.connect(func(who: String, room: String, id: String, phase: String, mode: int) -> void:
		told.append([who, room, id, phase, mode]))
	walkers.mining_pose(PAL, "digger", "", "dig")
	walkers.scoops[PAL].start -= 500
	walkers.mining_pose(HOST, "digger", "", "fill")
	guest.join(net.LOCAL, host.port())
	net._until(func() -> bool: return not told.is_empty())
	if told != [[HOST, "digger", "", "fill", 0]]:
		return net._end_with("Expected just the fresh swing, got %s." % [told])
	for fields: Array in [["rock", "dig", 0], ["", "hold", 0], ["", "fill", 1]]:
		var message := [CoopSession.PICK_TOLD, HOST, "digger"] + fields
		if guest._guest_read(var_to_bytes(message)):
			return net._end_with("Accepted a bad digger pose: %s" % [message])
	return net._end_with("")


func test_outline_and_bite() -> String:
	return Tractor.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		CoopWalkers.out.clear()
		var r: RoverController = farm._rover
		var outline: DigOutline = farm.get_node("WorldView/WorldViewport/World/DigOutline")
		var refused: Array[String] = []
		r.dig_rejected.connect(refused.append)
		r.fill_rejected.connect(refused.append)
		r.queue_command(RoverController.Command.DIG)
		r.queue_command(RoverController.Command.FILL)
		if r.can_aim_dig() or refused != [BuiltWheels.NO_DIGGER, BuiltWheels.NO_DIGGER] or not r._commands.is_empty():
			return "Bare tractor showed a target or missed a refusal."
		GameState.diggers[HOST] = 2
		GameState.diggers_changed.emit()
		var at := _plain(GameState)
		r.global_transform = Transform3D(Basis.IDENTITY, Vector3(at.x * 2 + 1, 0, at.y * 2 + 3))
		GameState.tilled_cells[Vector3i(at.x + 1, 0, at.y)] = true
		outline._process(0)
		if outline.lit != {at: DigOutline.State.DIGGABLE, at + Vector2i.LEFT: DigOutline.State.DIGGABLE, at + Vector2i.RIGHT: DigOutline.State.BLOCKED}:
			return "Wrong outline."
		r.queue_command(RoverController.Command.DIG)
		r._uplink_clock += 1
		r._deliver_uplink()
		r.queue_command(RoverController.Command.FILL)
		r._step_digger(0.2)
		if not r._commands.is_empty() or GameState.dug.has(at):
			return "Second press or early bite."
		r._step_digger(0.1)
		if GameState.dug != {at: 1, at + Vector2i.LEFT: 1}:
			return "Bite missed the teal cells."
		r._step_digger(0.6)
		var fills: Array[String] = []
		r.fill_rejected.connect(fills.append)
		r.queue_command(RoverController.Command.FILL)
		var queued := r._commands.size()
		r.global_position.x += r.dig_drift_m + 1.0
		r._cancel_drifted_digs()
		if r.ground_press() != null or fills != [RoverController.MOVED_REFUSAL] or GameState.dug.get(at) != 1:
			return "Drifting away did not cancel the queued fill: press %s, refusals %s, dug %s, swing %s, queued %s, sends %s, mine %s, away %s, drift %s." % [r.ground_press(), fills, GameState.dug, r._swing, queued, r._can_send_command(), r.is_local_rover(), CoopWalkers.away_from_own_rover(), r.dig_drift_m]
		return "")


func test_late_refusal_and_reload_mid_swing() -> String:
	return Tractor.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		CoopWalkers.out.clear()
		var r: RoverController = farm._rover
		GameState.diggers[HOST] = 2
		GameState.diggers_changed.emit()
		var rest := r._digger.arm.rotation.x
		var refused: Array[String] = []
		r.dig_rejected.connect(refused.append)
		var remote := FarmCommands.remote
		FarmCommands.remote = func(_action: StringName, _args: Array) -> String: return await reply
		FarmCommands.guest = true
		r.queue_command(RoverController.Command.DIG)
		r._uplink_clock += 1
		r._deliver_uplink()
		r._step_digger(0.3)
		r._step_digger(0.6)
		r.queue_command(RoverController.Command.FILL)
		r._uplink_clock += 1
		r._deliver_uplink()
		r._step_digger(0.2)
		var second := r._swing
		var lowered := r._digger.arm.rotation.x
		reply.emit("Too far.")
		FarmCommands.guest = false
		FarmCommands.remote = remote
		if refused != ["Too far."] or second == null or r._swing != second or lowered == rest or r._digger.arm.rotation.x != lowered:
			return "A late dig refusal was lost or stopped the next swing."
		GameState.farm_loaded.emit()
		if r._swing != null or not is_equal_approx(r._digger.arm.rotation.x, rest) or not is_zero_approx(r._digger.dip):
			return "Loading left the bucket down."
		return "")


func test_three_quests_with_only_the_shovel() -> String:
	var daily := preload("res://tests/test_quests_d2.gd").new()
	var ids: Array[String] = ["daily_roz_holes", "masa_below_the_shelf", "missing_blocks"]
	return daily._run(func(_unused: Node) -> String:
		var gs := daily._late_farm()
		daily._finish_quest(gs, "masa_torque_tires_tier1")
		gs.tier1_unlocked = true
		var cmd := preload("res://scripts/autoload/FarmCommands.gd").new()
		var walk := preload("res://scripts/autoload/CoopWalkers.gd").new()
		daily._nodes.append(cmd)
		daily._nodes.append(walk)
		cmd.state = gs
		cmd.walkers = walk
		walk.farm = gs
		for at: Vector2i in preload("res://tests/test_gauge_set.gd").new()._block_cells(gs.world_seed):
			if gs.dig_problem(at) != "":
				continue
			walk.stand(HOST, Vector3(at.x * 2 + 1, 0, at.y * 2 + 3))
			if cmd.execute(HOST, &"dig", [Vector3i(at.x, 0, at.y)]) != "":
				return "Shovel refused."
			if gs.found_blocks.size() == 2:
				daily._morning(gs, 1)
				gs.mine_fissure(&"FissureA", HOST)
			if gs.found_blocks.size() == 5:
				break
		walk.out.clear()
		cmd.execute(HOST, &"check_with_block", [gs.STEERING_ID])
		preload("res://tests/test_quests_p3.gd").new()._build(cmd, HOST, 70)
		for id: String in ids:
			if not QuestEngine.is_done(gs, id, HOST):
				return "Shovel did not finish " + id
		return "", daily._only(ids))

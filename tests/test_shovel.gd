extends RefCounted

const HOST := "player_1"
const PAL := "player_2"
const Tractor := preload("res://tests/test_earn_tractor.gd")
const Keys := preload("res://tests/test_key_bindings.gd")
const Target := preload("res://tests/test_dig_target.gd")


func test_aim() -> String:
	var at := Vector2.ONE
	for facing: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.ONE]:
		var yaw := atan2(-facing.x, -facing.y)
		if FarmShovel.aim(at, yaw) != facing:
			return "Missed %s" % facing
		for corner: Vector2 in [Vector2(0.01, 0.01), Vector2(1.99, 1.99), Vector2(-2, -2)]:
			if FarmShovel.aim(corner, yaw) == Terrain.cell_at(corner):
				return "Dug under a boot."
	return "" if GameState.dig_problem(FarmShovel.aim(Vector2(1, -119), 0)) != "" else "Dug off the map."


func test_inputs_and_contact() -> String:
	var keys := Keys.new()
	return await keys._safely(func() -> String:
		var calls: Array[StringName] = []
		var note := func(action: StringName, _args: Array, _answer: Variant) -> void:
			if action in [&"dig", &"fill"]:
				calls.append(action)
		FarmCommands.answered.connect(note)
		var issue := Tractor.new()._on_the_farm(GameState.TRACTOR_JOB_WALK, _presses.bind(keys, calls))
		FarmCommands.answered.disconnect(note)
		return issue)


func _presses(farm: Node, keys: Keys, calls: Array[StringName]) -> String:
	var bar: FarmToolbar = farm._toolbar
	var tool: FarmShovel = farm._shovel
	var outline: DigOutline = farm.get_node("WorldView/WorldViewport/World/DigOutline")
	var cell := Target.new()._diggable_cell()
	var at := Vector2(cell * Terrain.CELL_M) + Vector2(1, 3)
	CoopWalkers.out[HOST] = [at.x, Terrain.height(at, GameState.dug), at.y, 0.0, 0.0]
	farm._show_tools({})
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = bar.get_global_transform() * bar.slot_rect(bar._slots.find(FarmTools.Tool.SHOVEL)).get_center()
	farm._input(click)
	tool._process(0)
	outline._process(0)
	farm._show_tools({})
	if bar.tools.picked() != FarmTools.Tool.SHOVEL or outline._cell != cell or outline.lit.get(cell) != DigOutline.State.DIGGABLE or not ("G" in bar._line and "H" in bar._line):
		return "Click, outline or hints failed."
	for pair: Array in [[keys._press(KEY_G), keys._press(KEY_H)], [keys._pad(JOY_BUTTON_X), keys._pad(JOY_BUTTON_Y)], [keys._press(KEY_INSERT), keys._press(KEY_H)]]:
		if pair[0] is InputEventKey and pair[0].keycode == KEY_INSERT:
			keys._give(&"rover_dig", pair[0])
		bar.tools.pick(FarmTools.Tool.PROBE)
		calls.clear()
		farm._unhandled_input(pair[0])
		CoopWalkers.out[HOST][3] = PI
		tool._process(0.31)
		outline._process(0)
		if not calls.is_empty() or GameState.dug.has(cell) or outline._cell != cell:
			return "Moved the target or sent before the bite."
		tool._process(0.02)
		farm._unhandled_input(pair[1])
		tool._process(0.61)
		outline._process(0)
		if calls != [&"dig"] or GameState.dug.get(cell, 0) != 1:
			return "One swing should lower the lit cell once."
		CoopWalkers.out[HOST][3] = 0.0
		farm._unhandled_input(pair[1])
		tool._process(0.5)
		if calls != [&"dig"]:
			return "Filled before tipping."
		tool._process(0.02)
		if calls != [&"dig", &"fill"] or GameState.dug.has(cell):
			return "Missed the tip."
		tool._process(0.5)
	# A friend fills the hole between strokes so the same spot stays legal.
	calls.clear()
	farm._unhandled_input(keys._press(KEY_INSERT))
	Input.action_press(&"rover_dig")
	tool._process(0.33)
	GameState.fill(Vector3i(cell.x, 0, cell.y), PAL)
	tool._process(0.60)
	Input.action_release(&"rover_dig")
	tool._process(0.31)
	if calls != [&"dig"]:
		return "Holding skipped the second windup."
	tool._process(0.03)
	if calls != [&"dig", &"dig"] or GameState.dug.get(cell, 0) != 1:
		return "Holding did not repeat."
	tool._process(0.6)
	GameState.fill(Vector3i(cell.x, 0, cell.y), PAL)
	var guide := ControlsGuideUI.new()
	farm.add_child(guide)
	for cancel: String in ["step", "panel", "seat"]:
		farm._unhandled_input(keys._press(KEY_INSERT))
		if tool.pose.get("phase") != "dig":
			return "Did not start before " + cancel
		match cancel:
			"step": CoopWalkers.out[HOST][0] += 0.25
			"panel": guide.open()
			"seat":
				GameState.tractor_job = GameState.TRACTOR_JOB_DONE
				farm._rover.global_position = CoopWalkers.spot(CoopWalkers.out[HOST]) + Vector3.RIGHT * 2
				farm._unhandled_input(keys._press(KEY_F))
				if CoopWalkers.on_foot():
					return "Could not board."
		tool._process(0.4)
		guide.close()
		if GameState.dug.has(cell) or calls.size() != 2:
			return "Did not cancel on " + cancel
	return ""


func test_guest_reach_and_pose() -> String:
	var net := Tractor.new()
	var host: Node = net._host_walkers(GameState.TRACTOR_JOB_DONE)[0]
	var guest: Node = net._guest(host)
	var commands: Node = host.commands
	var w: Node = commands.walkers
	var cell := Vector3i(20, 0, 20)
	w.stand(PAL, Vector3(41, 0, 46))
	if commands.execute(PAL, &"dig", [cell]) == "" or commands.execute(PAL, &"fill", [cell]) != "Too far for the shovel.":
		return net._end_with("Accepted tractor reach on foot.")
	w.stand(PAL, Vector3(41, 0, 43))
	for args: Array in [[], [cell, HOST], [Vector2i(20, 20)], [Vector3i(20, 1, 20)]]:
		if commands.execute(PAL, &"dig", args) == "":
			return net._end_with("Bad arguments accepted.")
	for row: Array in [[w.in_zone, {"zone": "mine"}], [w.in_area, {"area": "mine"}], [w.rolling, "board"], [w.driving, true], [w.riding, GameState.ROVER], [w.farm.player_places, [ZonePresence.DOME, 0]], [w.farm.fuel_in_hand, 1.0]]:
		row[0][PAL] = row[1]
		if commands.execute(PAL, &"dig", [cell]) == "":
			return net._end_with("Dug from %s." % [row[1]])
		row[0].erase(PAL)
	var link: int = host._links.keys()[0]
	for fields: Array in [[HOST, "20,20", "dig"], [PAL, "-61,20", "dig"], [PAL, "20x,20", "fill"], [PAL, "20,20", "hit"]]:
		var bad := [CoopSession.PICK_TOLD, fields[0], "shovel", fields[1], fields[2], 0]
		if host._host_read(link, var_to_bytes(bad), Time.get_ticks_msec(), true):
			return net._end_with("Bad shovel pose accepted.")
	guest.tell_pick(PAL, "shovel", "20,20", "dig", 0)
	if not net._until(func() -> bool: return w.shovels.has(PAL)):
		return net._end_with("No guest pose.")
	var result: Array = net._request(guest, &"dig", [cell])
	net._until(func() -> bool: return not result.is_empty())
	w.stand(HOST, Vector3(39, 0, 41))
	var ok: bool = result == [""] and commands.execute(HOST, &"dig", [cell]) == "Dig around it first."
	w.tick(Time.get_ticks_msec() + 1000)
	return net._end_with("" if ok and w.shovels.get(PAL, {}).get("phase") == "hold" else "Double dig or stuck swing.")


func test_old_farm_and_rewards() -> String:
	var net := Tractor.new()
	var host: Node = net._host_walkers(GameState.TRACTOR_JOB_DONE)[0]
	var state: Node = host.commands.state
	var legacy := preload("res://tests/test_save_state.gd").new()._make_state()
	var old: Dictionary = legacy.farm_to_dict().duplicate(true)
	legacy.free()
	old.erase("carts")
	if old.has("shovel") or state.farm_from_dict(old) != "":
		return net._end_with("Old farm did not load.")
	for x: int in range(-30, 30):
		for z: int in range(-30, 30):
			var at := Vector2i(x, z)
			if ReferenceBlock.at(state.world_seed, at).is_empty() or state.dig_problem(at) != "":
				continue
			var cell := Vector3i(x, 0, z)
			var tractor := net._state()
			tractor.set_world_seed(state.world_seed)
			for farm: Node in [state, tractor]:
				farm.new_pockets.append(at)
				farm.ensure_player_rover(HOST)
			host.commands.walkers.stand(HOST, Vector3(x * 2 + 1, 0, z * 2 + 3))
			var wear: Dictionary = state.rover_condition.duplicate()
			var ore: int = state.crystal_ore
			if host.commands.execute(HOST, &"dig", [cell]) != "" or tractor.dig(cell, HOST) != "":
				return net._end_with("Could not dig after loading.")
			var xp: int = tractor.skill_xp("earthworks", HOST)
			if xp <= 0 or state.skill_xp("earthworks", HOST) != xp or state.action_count("dig", HOST) != tractor.action_count("dig", HOST):
				return net._end_with("Dig counter or XP differs.")
			if host.commands.execute(HOST, &"fill", [cell]) != "" or host.commands.execute(HOST, &"dig", [cell]) != "":
				return net._end_with("Could not fill and dig again.")
			var once: bool = state.found_blocks.has(at) and state.crystal_ore == ore + OrePocket.ORE and state.skill_xp("earthworks", HOST) == xp
			return net._end_with("" if once and state.rover_condition == wear and tractor.rover_condition != wear else "Wear or repeated reward.")
	return net._end_with("No test block.")


func test_friend_and_blocked_ground() -> String:
	return Tractor.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var tool: FarmShovel = farm._shovel
		var pad := Terrain.cell_at(BiomeData.marker(BiomeMarkers.spoke_ids()[0]))
		GameState.till(Vector3i.ZERO, HOST)
		GameState.plant_crop(Vector3i.ZERO, "", 0, HOST)
		var reasons: Array[String] = []
		tool.refused.connect(func(why: String) -> void: reasons.append(why))
		for cell: Vector2i in [Vector2i.ZERO, pad, Structures.Lots.cells().keys()[0], Vector2i(0, -61)]:
			CoopWalkers.stand(HOST, Vector3(cell.x * 2 + 1, 0, cell.y * 2 + 3))
			farm._unhandled_input(Keys.new()._press(KEY_G))
			if reasons.pop_back() != GameState.dig_problem(cell) or tool.pose.get("phase") == "dig":
				return "Missing immediate refusal at %s." % cell
		CoopWalkers.stand(PAL, Vector3(41, 0, 43))
		CoopSession.pick_told.emit(PAL, "shovel", "20,20", "dig", 0)
		farm._walkers._show_friend(PAL, CoopWalkers.out[PAL], 0.1)
		var model: WalkerModel = farm._walkers._friends[PAL]
		CoopWalkers.shovels[PAL].age = 0.59
		model._process(0.1)
		if model._digging.get("cell") != Vector2i(20, 20) or not model._shovel.visible:
			return "Friend missed the pose."
		for side: int in 2:
			var grip := model._shovel.to_global(Vector3.DOWN * WalkerMotion.SHAFT_HAND * side)
			if model._hands[side].global_position.distance_to(grip) > 0.01:
				return "Glove left the shovel."
		var reduced := GameSettings.reduced_effects()
		GameSettings.set_reduced_effects(true)
		model._process(0.1)
		GameSettings.set_reduced_effects(reduced)
		if model._clod.visible or model._crumbs.visible or not model._upper.rotation.is_zero_approx():
			return "Reduced motion still tossed soil or leaned."
		CoopSession.pick_told.emit(PAL, "shovel", "20,20", "", 0)
		farm._walkers._show_friend(PAL, CoopWalkers.out[PAL], 0.1)
		return "Shovel stayed out." if model._shovel.visible else "")

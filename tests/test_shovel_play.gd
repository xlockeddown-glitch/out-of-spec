extends RefCounted
## The shovel as a player meets it: the real farm scene, real frames, and every key and
## click sent through the window's own input. Nothing calls the tool's functions.

const Easy := preload("res://tests/test_easy_to_read.gd")
const Keys := preload("res://tests/test_key_bindings.gd")
const Target := preload("res://tests/test_dig_target.gd")
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const Tractor := preload("res://tests/test_earn_tractor.gd")
const HOST := "player_1"

var farm: Node
var calls: Array[StringName] = []
var cell: Vector2i


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	await _tree().process_frame
	_key(code, false)
	await _tree().process_frame


func _click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = _tree().root.get_final_transform() * at
		event.global_position = event.position
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _tree().process_frame


## Real frames until `ready` holds, at most `seconds`.
func _until(ready: Callable, seconds: float = 3.0) -> bool:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000)
	while not ready.call():
		if Time.get_ticks_msec() > end:
			return false
		await _tree().process_frame
	return true


func _wait(seconds: float) -> void:
	await _until(func() -> bool: return false, seconds)


func _pick_shovel() -> bool:
	var bar: FarmToolbar = farm._toolbar
	await _click(bar.get_global_transform() * bar.slot_rect(bar._slots.find(FarmTools.Tool.SHOVEL)).get_center())
	return bar.tools.picked() == FarmTools.Tool.SHOVEL


## Puts the walker itself down, facing up the map, as if it had walked there.
func _stand(at: Vector2) -> void:
	var own: Node3D = farm._walkers._own
	own.global_position = Vector3(at.x, Terrain.height(at, GameState.dug) + 0.05, at.y)
	own.rotation.y = 0.0
	CoopWalkers.out[HOST] = [at.x, own.global_position.y, at.y, 0.0, 0.0]
	await _tree().physics_frame
	await _tree().physics_frame
	await _tree().process_frame


## The open farm with the player out of the parked tractor, shovel in hand, before `cell`.
func _play(body: Callable) -> String:
	return await Keys.new()._safely(func() -> String:
		return await Easy.new()._apart(func() -> String:
			var note := func(action: StringName, _args: Array, _answer: Variant) -> void:
				if action in [&"dig", &"fill"]:
					calls.append(action)
			calls.clear()
			CoopWalkers.shovels.clear()
			Controls.last_device = Controls.Device.KEY
			Controls.pad_present_override = false
			GameState.ensure_player_rover(HOST)
			farm = FarmScene.instantiate()
			_tree().root.add_child(farm)
			_tree().root.gui_release_focus()
			await _wait(0.2)
			FarmCommands.answered.connect(note)
			var out: Variant = await _ready_then(body)
			FarmCommands.answered.disconnect(note)
			for code: Key in [KEY_G, KEY_H, KEY_W, KEY_S]:
				_key(code, false)
			farm.free()
			CoopWalkers.shovels.clear()
			return out if out is String else "The play stopped early."))


func _ready_then(body: Callable) -> String:
	if CoopWalkers.riding.has(HOST) or not CoopWalkers.out.has(HOST):
		if FarmTools.Tool.SHOVEL in farm._toolbar._slots:
			return "The shovel is offered in the tractor."
		await _tap(KEY_F)
	if not await _until(func() -> bool: return CoopWalkers.on_foot() and is_instance_valid(farm._walkers._own)):
		return "F did not get out of the tractor."
	cell = Target.new()._diggable_cell()
	await _stand(Vector2(cell * 2) + Vector2(1, 3))
	if not await _pick_shovel():
		return "A click on the slot did not pick the shovel."
	return await body.call()


func _depth(at: Vector2i) -> int:
	return int(GameState.dug.get(at, 0))


func test_keys_dig_and_fill_at_the_bite() -> String:
	return await _play(func() -> String:
		var tool: FarmShovel = farm._shovel
		var outline: DigOutline = farm.get_node("WorldView/WorldViewport/World/DigOutline")
		var wear: Dictionary = GameState.rover_condition.duplicate()
		if outline._cell != cell or not outline.visible:
			return "The outline is on %s, not %s." % [outline._cell, cell]
		await _tap(KEY_G)
		if tool.pose.get("phase") != "dig" or _depth(cell) != 0:
			return "G should start a swing and change nothing yet."
		var began: float = tool.pose.age
		if not await _until(func() -> bool: return _depth(cell) == 1):
			return "G did not dig."
		if tool.pose.age < FarmShovel.BITE or began > 0.2:
			return "The ground changed at %.2f." % tool.pose.age
		if not tool._sound.playing:
			return "The bite is silent."
		await _until(func() -> bool: return tool.pose.get("phase") == "hold")
		await _wait(0.1)
		await _tap(KEY_H)
		if not await _until(func() -> bool: return _depth(cell) == 0) or tool.pose.age < FarmShovel.TIP:
			return "H did not fill at the tip."
		if calls != [&"dig", &"fill"]:
			return "One press each, but the host heard %s." % [calls]
		return "" if GameState.rover_condition == wear else "Digging by hand wore the tractor.")


## The key is mashed, then held; then the player walks off, picks another tool and boards.
func test_mashing_holding_and_breaking_off() -> String:
	return await _play(func() -> String:
		var tool: FarmShovel = farm._shovel
		for i: int in 8:
			await _tap(KEY_G)
		await _until(func() -> bool: return tool.pose.get("phase") == "hold")
		await _wait(0.4)
		if calls != [&"dig"]:
			return "Mashing G sent %s." % [calls]
		_key(KEY_H, true)
		await _until(func() -> bool: return calls.size() == 2)
		_key(KEY_H, false)
		await _until(func() -> bool: return tool.pose.get("phase") == "hold")
		calls.clear()
		_key(KEY_G, true)
		await _until(func() -> bool: return calls.size() == 1)
		GameState.fill(Vector3i(cell.x, 0, cell.y), HOST)
		var again: bool = await _until(func() -> bool: return calls.size() == 2)
		_key(KEY_G, false)
		if not again:
			return "Holding G dug once only."
		await _until(func() -> bool: return tool.pose.get("phase") == "hold")
		GameState.fill(Vector3i(cell.x, 0, cell.y), HOST)
		calls.clear()
		for way: String in ["walk", "tool", "menu", "fade", "cart", "passenger", "seat"]:
			await _stand(Vector2(cell * 2) + Vector2(1, 3))
			if farm._toolbar.tools.picked() != FarmTools.Tool.SHOVEL and not await _pick_shovel():
				return "Could not take the shovel up again before " + way
			if way == "seat":
				farm._rover.global_position = farm._walkers._own.global_position + Vector3.RIGHT * 2.0
				await _tree().physics_frame
			await _tap(KEY_G)
			if tool.pose.get("phase") != "dig":
				return "No swing before " + way
			match way:
				"walk":
					_key(KEY_S, true)
					await _wait(0.15)
					_key(KEY_S, false)
				"tool": await _tap(KEY_1)
				"menu": await _tap(KEY_ESCAPE)
				"seat": await _tap(KEY_F)
				"fade": SceneSwitcher._busy = true
				"cart":
					GameState.carts[HOST] = {"at": Transform3D(Basis.IDENTITY, farm._walkers._own.global_position + Vector3.RIGHT * 2.0), "used": 0.0}
					var why: String = await FarmCommands.request(&"drive_cart", ["cart_" + HOST, true])
					if why != "":
						return "No cart: " + why
				"passenger":
					GameState.ensure_player_rover("player_2")
					CoopSession.players.append("player_2")  # an absent owner puts the passenger out
					var by: Vector3 = farm._walkers._own.global_position + Vector3.RIGHT * 2.0
					CoopRovers._poses["rover_player_2"] = [[by.x, by.y, by.z, 0.0, 0.0, false], Time.get_ticks_msec()]
					var no: String = await FarmCommands.request(&"ride_rover", ["rover_player_2"])
					if no != "":
						return "No seat: " + no
			await _wait(0.7)
			SceneSwitcher._busy = false
			if not calls.is_empty() or _depth(cell) != 0:
				return "The swing went on after " + way
			if CoopWalkers.shovels.has(HOST) and way in ["cart", "passenger", "seat"]:
				return "Still shows the shovel after " + way
			if way == "cart":
				CoopWalkers.driving.erase(HOST)
				GameState.carts.erase(HOST)
			if way == "passenger":
				CoopWalkers.riding.erase(HOST)
				CoopSession.players.erase("player_2")
				CoopRovers._poses.erase("rover_player_2")
			if way in ["cart", "passenger"]:
				CoopWalkers.stand(HOST, Vector3(cell.x * 2 + 1, 0, cell.y * 2 + 3))
				if not await _until(func() -> bool: return CoopWalkers.on_foot() and is_instance_valid(farm._walkers._own)):
					return "Not back on foot after " + way
			if way == "menu":
				if not _tree().paused and farm._toolbar.free_to_use():
					return "Escape opened nothing."
				await _tap(KEY_ESCAPE)
				await _until(func() -> bool: return farm._toolbar.free_to_use())
		return "" if not CoopWalkers.on_foot() else "F did not board.")


## A key still down when a panel closes must not swing until it is let go and pressed again.
func test_a_key_held_through_a_panel_does_nothing() -> String:
	return await _play(func() -> String:
		var tool: FarmShovel = farm._shovel
		for row: Array in [[KEY_G, "dig", 1], [KEY_H, "fill", 0]]:
			var before: int = _depth(cell)
			calls.clear()
			_key(row[0], true)
			if not await _until(func() -> bool: return tool.pose.get("phase") == row[1], 0.25):
				return "No swing to %s." % row[1]
			await _tap(KEY_ESCAPE)
			if farm._toolbar.free_to_use():
				return "Escape opened nothing."
			await _wait(0.1)
			await _tap(KEY_ESCAPE)
			if not await _until(func() -> bool: return farm._toolbar.free_to_use()):
				return "The panel did not close."
			await _wait(FarmShovel.DURATION + 0.3)
			if not calls.is_empty() or _depth(cell) != before or tool.pose.get("phase") != "hold":
				return "Held through a panel, the key to %s went on." % row[1]
			_key(row[0], false)
			await _tree().process_frame
			await _tap(row[0])
			if not await _until(func() -> bool: return _depth(cell) == row[2]) or calls != [StringName(row[1])]:
				return "A new press to %s did not work after the panel." % row[1]
			await _until(func() -> bool: return tool.pose.get("phase") == "hold")
		return "")


## The tractor is parked, so its quiet for a repeated hint must not swallow the shovel's.
func test_each_refused_press_says_why() -> String:
	return await _play(func() -> String:
		var hud: FieldPhoneHUD = farm._hud
		cell = Terrain.cell_at(BiomeData.marker(BiomeMarkers.spoke_ids()[0]))
		var why: String = GameState.dig_problem(cell)
		if why == "":
			return "A signpost should stop the shovel."
		await _stand(Vector2(cell * 2) + Vector2(1, 3))
		for i: int in 2:
			hud._log_lines.clear()
			await _tap(KEY_G)
			await _wait(0.1)
			if not PlayerText.glue(PlayerText.clean(why)) in "\n".join(hud._log_lines):
				return "Press %d said %s, not why: %s" % [i + 1, hud._log_lines, why]
		return "" if calls.is_empty() else "A refused press reached the host.")


## The slot must not look blocked on a board: a click steps off, and then G digs.
func test_the_slot_steps_off_a_board() -> String:
	return await _play(func() -> String:
		var bar: FarmToolbar = farm._toolbar
		GameState._give_ride(HOST, "board")
		await _wait(0.1)
		bar.tools.pick(FarmTools.Tool.BOARD)
		CoopWalkers.toggle_ride(HOST, "board")
		await _wait(0.2)
		if not CoopWalkers.rolling.has(HOST):
			return "Not on the board."
		if bar._off.has(FarmTools.Tool.SHOVEL):
			return "On a board the shovel looks blocked: %s" % bar._off[FarmTools.Tool.SHOVEL]
		if not await _pick_shovel() or CoopWalkers.rolling.has(HOST):
			return "The click did not swap the board for the shovel."
		await _tap(KEY_G)
		return "" if await _until(func() -> bool: return calls.size() == 1) else "No dig after the board.")


## A slow host: the swing is over before the answer comes. A held key goes on after it.
func test_holding_waits_for_a_slow_answer() -> String:
	return await _play(func() -> String:
		var tool: FarmShovel = farm._shovel
		_key(KEY_G, true)
		if not await _until(func() -> bool: return calls.size() == 1):
			return "No first dig."
		tool._waiting = true
		GameState.fill(Vector3i(cell.x, 0, cell.y), HOST)
		await _wait(0.9)
		if calls.size() != 1 or tool.pose.get("phase") != "hold":
			return "It dug on before the host answered."
		tool._waiting = false
		var on: bool = await _until(func() -> bool: return calls.size() == 2)
		_key(KEY_G, false)
		return "" if on else "The held key was forgotten.")


## X and Y on a pad, sent through the window like the keys.
func test_a_pad_digs_and_fills() -> String:
	return await _play(func() -> String:
		var tool: FarmShovel = farm._shovel
		for row: Array in [[JOY_BUTTON_X, 1], [JOY_BUTTON_Y, 0]]:
			for down: bool in [true, false]:
				var event := InputEventJoypadButton.new()
				event.button_index = row[0]
				event.pressed = down
				event.pressure = 1.0 if down else 0.0
				Input.parse_input_event(event)
				Input.flush_buffered_events()
				await _tree().process_frame
			if not await _until(func() -> bool: return _depth(cell) == row[1]):
				return "Pad button %d did nothing." % row[0]
			await _until(func() -> bool: return tool.pose.get("phase") == "hold")
			await _wait(0.1)
		return "" if calls == [&"dig", &"fill"] else "The pad sent %s." % [calls])


## Someone who joins while the host holds the shovel sees it, over the real network.
func test_a_late_joiner_sees_the_shovel() -> String:
	var net := Tractor.new()
	var made: Array = net._host_walkers(GameState.TRACTOR_JOB_DONE)
	var host: Node = made[0]
	made[2].stand(HOST, Vector3(41, 0, 43))
	made[2].mining_pose(HOST, "shovel", "20,20", "dig")
	var told: Array = []
	var guest: Node = net._session()
	guest.pick_told.connect(func(who: String, room: String, _id: String, phase: String, _mode: int) -> void: told.append([who, room, phase]))
	guest.join(net.LOCAL, host.port())
	net._until(func() -> bool: return not told.is_empty())
	return net._end_with("" if told == [[HOST, "shovel", "hold"]] else "The late joiner was told %s." % [told])


## A guest's host that answers late, with the key held all along. Only "" lets it dig on.
func test_a_failed_answer_ends_the_holding() -> String:
	return await _play(func() -> String:
		var was: Array = [FarmCommands.guest, FarmCommands.remote]
		var issue := ""
		for row: Array in [["Too far for the shovel.", 1], [null, 1], ["", 2]]:
			var asked: Array = []
			FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
				if action == &"dig":
					asked.append(action)
					await _wait(FarmShovel.DURATION)
				return row[0]
			await _until(func() -> bool: return farm._shovel.pose.get("phase") == "hold")
			FarmCommands.guest = true
			_key(KEY_G, true)
			await _until(func() -> bool: return asked.size() == 1)
			await _until(func() -> bool: return asked.size() > 1, 2.2)
			_key(KEY_G, false)
			await _until(func() -> bool: return not farm._shovel._waiting)
			FarmCommands.guest = was[0]
			FarmCommands.cancel_wait()
			if asked.size() != row[1]:
				issue = "After the answer %s the host was asked %d times." % [row[0], asked.size()]
				break
		FarmCommands.guest = was[0]
		FarmCommands.remote = was[1]
		return issue)


## The farm goes away in the middle of a swing, as at the end of a scene change.
func test_leaving_the_farm_drops_the_swing() -> String:
	return await _play(func() -> String:
		await _tap(KEY_G)
		if CoopWalkers.shovels.get(HOST, {}).get("phase") != "dig":
			return "No swing to drop."
		_tree().root.remove_child(farm)
		await _wait(0.6)
		return "" if calls.is_empty() and _depth(cell) == 0 and not CoopWalkers.shovels.has(HOST) else "The swing outlived the farm.")


## The friends' screens get the shovel again even if the first word of it was dropped.
func test_the_held_shovel_is_told_again() -> String:
	return await _play(func() -> String:
		await _until(func() -> bool: return CoopWalkers.shovels.has(HOST))
		CoopWalkers.shovels.erase(HOST)
		return "" if await _until(func() -> bool: return CoopWalkers.shovels.has(HOST), FarmShovel.TELL_AGAIN_S + 1.0) else "Never told again.")


## Dig on a toolbar number and fill on another pad button.
func test_rebound_number_and_pad_button() -> String:
	return await _play(func() -> String:
		var keys := Keys.new()
		var press := keys._press(KEY_5)
		var button := keys._pad(JOY_BUTTON_B)
		if keys._give(&"rover_dig", press) not in ["set", "swap"] or keys._give(&"rover_fill", button, KeyBindings.Kind.PAD) not in ["set", "swap"]:
			return "Could not rebind."
		await _tap(KEY_5)
		if not await _until(func() -> bool: return _depth(cell) == 1) or farm._toolbar.tools.picked() != FarmTools.Tool.SHOVEL:
			return "5 did not dig."
		await _until(func() -> bool: return farm._shovel.pose.get("phase") == "hold")
		for down: bool in [true, false]:
			var event := keys._pad(JOY_BUTTON_B, down)
			event.pressure = 1.0 if down else 0.0
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			await _tree().process_frame
		return "" if await _until(func() -> bool: return _depth(cell) == 0) else "The pad's B did not fill.")

extends "res://tests/coop_farm.gd"

const ME: String = GameState.HOST_PLAYER_ID
const RIVER: String = Fishing.WEST_RIVER
const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")


func test_host_refuses_the_wheel_and_passenger_seat() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var bank: Vector2 = WestRiver.bridge_at()
		for player: String in [ME, who]:
			farm.fishing_poles[player] = {"kind": "spare"}
			farm.rover_transforms[farm.rover_for(player)] = Transform3D(Basis.IDENTITY, Vector3(bank.x, 0, bank.y))
			if farm.fish_bite(RIVER, player).ok:
				return "The host let a driver cast."
		var walkers: Node = farm.walkers_node
		walkers.riding[who] = farm.rover_for(ME)
		if farm.fish_bite(RIVER, who).ok or _ask(guest, &"fish_bite", [RIVER]).get("ok", true):
			return "A passenger cast from the other player's rover."
		walkers.riding.erase(who)
		_walk(who, bank)
		if not farm.fish_bite(RIVER, who).ok:
			return "No cast on foot at the same spot."
		walkers._go_in(who)
		return "A line stayed out in the cab." if farm._fish_bites.has(who) else ""
	)


func test_screen_closes_on_getting_in_walking_away_or_leaving() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		GameState.new_farm()
		GameState.fishing_poles[ME] = {"kind": "spare"}
		var at: Vector2 = WestRiver.bridge_at()
		for move: String in ["drive", "walk", "leave"]:
			GameState._fish_last_bite.clear()
			CoopWalkers.stand(ME, Vector3(at.x, 0, at.y))
			var ui: FishingUI = FishingUI.open_fishing((Engine.get_main_loop() as SceneTree).root, RIVER)
			if not ui._playing:
				ui.free()
				return "No line before " + move
			if not ui._track.has_focus():
				ui.close()
				return "The first press should stop the marker."
			match move:
				"drive": CoopWalkers._go_in(ME)
				"walk": CoopWalkers.stand(ME, Vector3.ZERO)
				"leave": GameState._set_place(ME, ZonePresence.DOME, 0)
			ui._process(0.01)
			if not ui.is_queued_for_deletion() or GameState._fish_bites.has(ME):
				ui.free()
				return "Screen or line left behind after " + move
			await (Engine.get_main_loop() as SceneTree).process_frame
		return "")


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return super._ask(end, action, args)


func test_guest_takes_one_even_if_the_answer_is_lost() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var rack: StringName = &"take_spare_pole"
		var credits: int = farm.credits
		if _ask(guest, rack) == "":
			return "The rack served a driver."
		_walk(who, WestRiver.bridge_at())
		var bite: Variant = _ask(guest, &"fish_bite", [RIVER])
		if bite.ok or bite.reason != "You need a fishing pole. There are spares in the rack by the river." or farm._fish_bites.has(who):
			return "The host must point a walker without a pole to the rack."
		if _ask(guest, rack) == "":
			return "The rack served someone too far away."
		_walk(who, Fishing.RACK)
		_walk(ME, Fishing.RACK)
		# Time out the wait before polling the host. The request still reaches it.
		var answer: Array = _request(guest, rack, [])
		guest._answer(guest._last_number, null)
		if answer.is_empty() or not guest.commands._no_answer.get(rack, false):
			return "The guest mistook a lost answer for a refusal."
		if not _both(func() -> bool: return farm.fishing_poles.has(who)):
			return "The host lost the request."
		_host_sync.send_farm()
		if not _both(func() -> bool: return copy.fishing_poles == farm.fishing_poles and guest._pressed == 0):
			return "The Tool Roll did not catch up."
		if _ask(guest, rack) == "" or farm.fishing_poles.has(ME) or farm.take_spare_pole(ME) != "":
			return "Taking a spare twice or sharing the rack went wrong."
		if farm.credits != credits or farm.fishing_poles != {ME: {"kind": "spare"}, who: {"kind": "spare"}}:
			return "The rack should give one free pole apiece."
		var saved: Dictionary = farm.farm_to_dict()
		if farm.farm_from_dict(saved) != "" or farm.fishing_poles != saved.fishing_poles:
			return "The poles did not survive a save."
		farm._forget_a_guest([ME])
		return "" if farm.fishing_poles.keys() == [ME] else "Forgotten guest kept a pole.")


func test_old_saves_keep_a_pole_for_each_angler() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(783)
	var old: Dictionary = farm.farm_to_dict()
	old.erase("fishing_poles")
	old.guest_ids = {"a": "player_2", "b": "player_3", "c": "player_4"}
	old.next_player_number = 5
	old.player_skill_xp = {ME: {"fishing": 1}}
	old.fish_paid = {"player_2": {"deep_seen": true}}
	old.fish_log = {"player_3": {"tilapia": {"count": 1, "best_cm": 20, "best_kg": 1, "best_stars": 1}}}
	var why: String = farm.farm_from_dict(old)
	if why == "" and (farm.fishing_poles.size() != 3 or not farm.fishing_poles.has_all([ME, "player_2", "player_3"])):
		why = "An old angler lost a pole or a newcomer got one."
	var bad: Dictionary = farm.farm_to_dict()
	for broken: Variant in [[], {ME: "spare"}, {ME: {"kind": "twig"}}, {ME: {"kind": "spare", "extra": true}}, {"stranger": {"kind": "spare"}}]:
		bad.fishing_poles = broken
		if farm.farm_from_dict(bad) == "":
			why = "A broken pole record loaded."
	farm.new_farm()
	if not farm.fishing_poles.is_empty():
		why = "A fresh farm kept the poles."
	farm.free()
	return why


func test_rack_and_pole_models_fit() -> String:
	for name: String in ["rack", "pole"]:
		var model := RiverLook.fishing_gear(name)
		var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
		var body := meshes.front() as MeshInstance3D
		var painted: bool = body.material_override == StoryClay.matte() and (body.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR) != 0
		var bounds: AABB = body.get_aabb()
		var height: float = 2.24 if name == "rack" else 2.1
		var indices: int = body.mesh.get_faces().size()
		model.free()
		if not painted or meshes.size() != 1 or not is_zero_approx(bounds.position.y) or not is_equal_approx(bounds.size.y, height) or indices > (6000 if name == "rack" else 1800) * 3:
			return "Wrong model shape or triangle count for " + name
	if not RiverPumpSite.use_at(Fishing.RACK).is_empty() or WestRiver.on_bridge(Fishing.RACK, 2.0):
		return "The rack covers the pump or road."
	for x: int in range(-3, 4):
		for z: int in range(-7, 8):
			var at: Vector2 = Fishing.RACK + Vector2(x, z) * 0.1
			if WestRiver.shore_m(at) <= 0.0 or RiverPumpSite.covers(at):
				return "A rack foot is off the bank at %s." % at
	return ""


func test_cast_pose_leaves_with_the_player() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var walkers: Node = farm.walkers_node
		var friend: Node = guest.commands.walkers
		farm.fishing_poles[who] = {"kind": "spare"}
		_walk(who, Fishing.RACK)
		var got: Variant = _ask(guest, &"fish_bite", [RIVER])
		if not got.ok or not walkers.lines.has(who) or not friend.lines.has(who):
			return "The guest and host did not both see the cast."
		var water: Vector3 = walkers.lines[who].water
		if WestRiver.shore_m(Vector2(water.x, water.z)) >= 0 or water != friend.lines[who].water:
			return "The float missed the river."
		walkers._on_player_left(who)
		if walkers.lines.has(who) or farm._fish_bites.has(who):
			return "A departed player left the fishing pose behind."
		return "")


func test_cast_dip_pull_lift_and_still_pose() -> String:
	var still: bool = GameSettings.reduced_effects()
	var model := WalkerModel.new(ME)
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	var why: String = ""
	for reduced: bool in [false, true]:
		GameSettings.set_reduced_effects(reduced)
		var arms: Array[Transform3D] = []
		var floats: Array[Vector3] = []
		for beat: Array in [["cast", 0.18], ["cast", 0.6], ["cast", 0.85], ["reel", 0.15], ["catch", 0.48]]:
			model._motion.fish(model, Vector3(-3, 0, 0), beat[0], beat[1])
			if not model._pole.visible or not model._float.visible or model.global_basis.z.x < 0.99:
				why = "The walker must face the float with the pole in hand."
			arms.append(model._arms[1].transform)
			floats.append(model._float.global_position)
		if reduced:
			if arms.count(arms[0]) != arms.size() or floats.count(floats[0]) != floats.size():
				why = "The still pose moved."
		elif arms[0] == arms[1] or arms[1] == arms[3] or arms[3] == arms[4] or floats[2].y >= floats[1].y:
			why = "Missing backswing, dip, pull or lift."
	model.free()
	GameSettings.set_reduced_effects(still)
	return why


func _no_lines(farm: GameStateScript, guest: Node) -> String:
	if not farm.walkers_node.lines.is_empty() or not guest.commands.walkers.lines.is_empty() or not farm._fish_bites.is_empty():
		return "A line or a bite was left (host %s, guest %s)." % [farm.walkers_node.lines.keys(), guest.commands.walkers.lines.keys()]
	return ""


func _cast_as_guest(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	farm.fishing_poles[who] = {"kind": "spare"}
	_walk(who, Fishing.RACK)
	return who


func test_closing_takes_the_line_off_every_screen() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _cast_as_guest(farm, guest)
		if not _ask(guest, &"fish_bite", [RIVER]).get("ok", false) or not guest.commands.walkers.lines.has(who):
			return "No cast to close."
		if _ask(guest, &"fish_cancel") != "":
			return "The host should answer a cancel with nothing to say."
		if not _both(func() -> bool: return guest.commands.walkers.lines.is_empty()) or _no_lines(farm, guest) != "":
			return "After the guest closed: " + _no_lines(farm, guest)
		# The host's own line.
		farm.fishing_poles[ME] = {"kind": "spare"}
		_walk(ME, Fishing.RACK)
		if not farm.fish_bite(RIVER, ME).ok or not farm.walkers_node.lines.has(ME):
			return "The host could not cast."
		farm.fish_cancel(ME)
		if not _both(func() -> bool: return guest.commands.walkers.lines.is_empty()) or _no_lines(farm, guest) != "":
			return "After the host closed: " + _no_lines(farm, guest)
		return "")


func test_guest_closes_opens_and_closes_before_any_reply() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _cast_as_guest(farm, guest)
		var first: Array = _request(guest, &"fish_cancel")
		if guest.commands.local_refusal(&"fish_cancel") != "":
			return "A second close was refused while the first waited."
		var bite: Array = _request(guest, &"fish_bite", [RIVER])
		var last: Array = _request(guest, &"fish_cancel")
		if not _both(func() -> bool: return not first.is_empty() and not bite.is_empty() and not last.is_empty()):
			return "Not every press was answered."
		if _both(func() -> bool: return farm._fish_bites.has(who) or farm.walkers_node.lines.has(who)):
			return "The last close never reached the host: the float stayed out."
		return _no_lines(farm, guest))


func test_guest_whose_cancel_answer_is_lost_can_cancel_again() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _cast_as_guest(farm, guest)
		if not _ask(guest, &"fish_bite", [RIVER]).get("ok", false):
			return "No cast."
		var gone: Array = _request(guest, &"fish_cancel")
		guest._answer(guest._last_number, null)
		if gone.is_empty() or guest.commands.local_refusal(&"fish_cancel") != "":
			return "A lost cancel answer must not block the next cancel."
		if not _both(func() -> bool: return not farm._fish_bites.has(who)):
			return "The host never got the cancel."
		if _ask(guest, &"fish_cancel") != "":
			return "Cancelling again failed."
		return "" if _both(func() -> bool: return _no_lines(farm, guest) == "") else _no_lines(farm, guest))


func test_a_late_reply_for_a_cancelled_cast_cannot_stand_in_for_the_next_cast() -> String:
	if not FarmCommands.asks_again(&"fish_bite") or FarmCommands.asks_again(&"fish_reel"):
		return "Only the cast should always be sent again."
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _cast_as_guest(farm, guest)
		var first: Array = _request(guest, &"fish_bite", [RIVER])
		guest._answer(guest._last_number, null)
		if first.is_empty():
			return "The first cast should have timed out."
		if not _both(func() -> bool: return farm._fish_bites.has(who)):
			return "The host never got the first cast."
		farm.fish_cancel(who)
		farm._fish_last_bite.clear()
		var number: int = guest._last_number
		var second: Variant = _ask(guest, &"fish_bite", [RIVER])
		if guest._last_number != number + 1:
			return "The second cast reused the first one's wait."
		if not second is Dictionary or not second.get("ok", false) or not farm._fish_bites.has(who):
			return "The second cast got no bite: %s" % [second]
		_ask(guest, &"fish_cancel")
		return "")


func test_the_hosts_tick_drops_a_bite_only_after_its_own_limit() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _cast_as_guest(farm, guest)
		_walk(who, WestRiver.bridge_at())
		for kind: String in ["easy", "double", "junk", "steady", "special"]:
			var limit: int = FishingBar.MAX_MSEC if kind == "special" else (20550 if kind == "steady" else 8550)
			for age: int in [limit - 600, limit - 250, limit + 600]:
				farm._fish_last_bite.clear()
				if not farm.fish_bite(RIVER, who).ok:
					return "No bite for " + kind
				var held: Dictionary = farm._fish_bites[who]
				held.style = "steady" if kind == "special" else kind
				held.special = kind == "special"
				held.t = Time.get_ticks_msec() - age
				farm.walkers_node._heard_at[who] = _now
				farm.walkers_node.tick(_now)
				if farm._fish_bites.has(who) != (age < limit):
					return "%s bite at %d ms of %d: kept %s" % [kind, age, limit, farm._fish_bites.has(who)]
				farm.fish_cancel(who)
		return "")


func test_guest_who_walks_off_before_the_bite_reply_leaves_no_line() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _cast_as_guest(farm, guest)
		if not farm.fish_bite(RIVER, who).ok or not farm.walkers_node.lines.has(who):
			return "The host did not take the cast."
		_walk(who, Fishing.RACK + Vector2(60.0, 0.0))
		_now += 1000000
		farm.walkers_node.tick(_now)
		if farm._fish_bites.has(who) or farm.walkers_node.lines.has(who):
			return "The host kept a bite or float for someone who walked away."
		if not _both(func() -> bool: return guest.commands.walkers.lines.is_empty()):
			return "The guests still see the float."
		return "")


func test_bad_pose_messages_are_dropped() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var friend: Node = guest.commands.walkers
		if not ME in guest.players:
			return "The guest does not know the host."
		var near: Vector3 = Vector3(Fishing.RACK.x, 0.0, Fishing.RACK.y)
		var told: Callable = func(phase: String, at: Vector3, who: String = ME) -> bool:
			return guest._guest_read(var_to_bytes([CoopSession.LINE_TOLD, who, phase, at.x, at.y, at.z]))
		if told.call("swim", near) or told.call("cast", Vector3(NAN, 0.0, 0.0)) or told.call("cast", Vector3(INF, 0.0, 0.0)) or told.call("cast", Vector3(1.0e7, 0.0, 0.0)):
			return "A bad pose was accepted."
		if not friend.lines.is_empty():
			return "A bad pose left a line."
		if not told.call("cast", near) or not friend.lines.has(ME):
			return "A good pose was refused."
		if not told.call("", near) or friend.lines.has(ME):
			return "An end of line did not clear."
		# Not from a stranger.
		told.call("cast", near, "player_99")
		if friend.lines.has("player_99"):
			return "A pose for a player who is not here."
		# A guest may not tell the host where lines are.
		var link: int = _host_end._links.keys()[0]
		_host_end._links[link].tokens = float(SessionScript.BURST)
		var bytes: PackedByteArray = var_to_bytes([CoopSession.LINE_TOLD, ME, "cast", near.x, near.y, near.z])
		if _host_end._host_read(link, bytes, Time.get_ticks_msec(), true) or farm.walkers_node.lines.has(ME):
			return "The host took a pose from a guest."
		return "")


func test_a_player_who_joins_mid_cast_sees_the_float() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _cast_as_guest(farm, guest)
		if not _ask(guest, &"fish_bite", [RIVER]).get("ok", false):
			return "No cast."
		var late: Node = _join()
		if late == null:
			return "The second guest never joined."
		var seen: Node = _walkers.back()
		if not _both(func() -> bool: return seen.lines.has(who)):
			return "A late guest did not see the cast."
		if seen.lines[who].water != farm.walkers_node.lines[who].water:
			return "The float is somewhere else on the late guest's screen."
		return "")


func _with_waiting_cast(body: Callable) -> String:
	## A guest whose cast is not answered yet, until `release` is set. The panel opens at the river.
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		GameState.new_farm()
		GameState.fishing_poles[ME] = {"kind": "spare"}
		var at: Vector2 = WestRiver.bridge_at()
		CoopWalkers.stand(ME, Vector3(at.x, 0, at.y))
		var held_remote: Callable = FarmCommands.remote
		var gate: Dictionary = {"open": false}
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			while not gate.open:
				await (Engine.get_main_loop() as SceneTree).process_frame
			return {"ok": true, "level": 1, "difficulty": 0.5, "style": "steady", "special": false, "hot": false, "steady": 0, "smooth": 0} if action == &"fish_bite" else {"ok": false}
		FarmCommands.guest = true
		var ui: FishingUI = FishingUI.open_fishing((Engine.get_main_loop() as SceneTree).root, RIVER)
		await (Engine.get_main_loop() as SceneTree).process_frame
		var why: String = await body.call(ui, gate)
		gate.open = true
		if is_instance_valid(ui):
			ui.free()
		FarmCommands.guest = false
		FarmCommands.remote = held_remote
		for i: int in 3:
			await (Engine.get_main_loop() as SceneTree).process_frame
		return why)


func _pad_a() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func test_pad_double_press_while_waiting_does_not_close() -> String:
	return await _with_waiting_cast(func(ui: FishingUI, gate: Dictionary) -> String:
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		if ui._playing or ui.get_viewport().gui_get_focus_owner() == ui._close:
			return "While waiting, nothing should sit on CLOSE."
		_pad_a()
		_pad_a()
		await tree.process_frame
		if ui.is_queued_for_deletion():
			return "A double tap of pad A closed the panel while the host had not answered."
		gate.open = true
		for i: int in 4:
			await tree.process_frame
		if not ui._playing or ui.get_viewport().gui_get_focus_owner() != ui._track:
			return "The bar should be running with the focus on it."
		return "")


func test_pad_a_stops_the_marker_but_presses_a_focused_button() -> String:
	return await _with_waiting_cast(func(ui: FishingUI, gate: Dictionary) -> String:
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		gate.open = true
		for i: int in 4:
			await tree.process_frame
		if not ui._playing:
			return "No bar to stop."
		ui._skip_input = false
		_pad_a()
		if not ui._pressed:
			return "Pad A on the track must stop the marker."
		ui._pressed = false
		# Keyboard or one-button play: the interact key stops it even with a button focused.
		ui._close.grab_focus()
		var key := InputEventAction.new()
		key.action = &"interact"
		key.pressed = true
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		var key_stopped: bool = ui._pressed
		Input.action_release(&"interact")
		if not key_stopped:
			return "The interact key must stop the marker, whatever has the focus."
		ui._pressed = false
		ui._close.grab_focus()  # stopping the marker put the focus on the bar
		_pad_a()
		if ui._pressed or not ui.is_queued_for_deletion():
			return "Pad A on a focused CLOSE must press it, not the marker."
		return "")


func test_the_fishing_panel_fits_largest_text_with_the_phone_open() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		var root: Window = tree.root
		var before: float = root.content_scale_factor
		GameState.new_farm()
		GameState.fishing_poles[ME] = {"kind": "spare"}
		var at: Vector2 = WestRiver.bridge_at()
		CoopWalkers.stand(ME, Vector3(at.x, 0, at.y))
		# The headless window ignores root.size: scale the content up until 1024 by 576 is all there is.
		root.content_scale_factor = 1.25
		var wide: float = root.get_visible_rect().size.x
		root.content_scale_factor = 1.25 * wide / 1024.0
		var hud: FieldPhoneHUD = HudScene.instantiate()
		root.add_child(hud)
		var ui: FishingUI = FishingUI.open_fishing(root, RIVER)
		for i: int in 6:
			await tree.process_frame
		var why: String = ""
		var view: Rect2 = root.get_visible_rect()
		if absf(view.size.x - 1024.0) > 2.0:
			why = "The test screen is %s, not 1024 by 576." % view.size
		var panel: Control = ui.get_child(0).get_child(0)
		for node: Control in [ui._close, ui._info, panel]:
			if why == "" and node.is_visible_in_tree() and not view.grow(1.0).encloses(node.get_global_rect()):
				why = "%s at %s is outside %s." % [node.name, node.get_global_rect(), view.size]
		ui.free()
		hud.free()
		root.content_scale_factor = before
		return why)

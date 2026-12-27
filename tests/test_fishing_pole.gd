extends "res://tests/coop_farm.gd"

const ME: String = GameState.HOST_PLAYER_ID
const RIVER: String = Fishing.WEST_RIVER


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


func test_spare_keeps_the_same_odds_and_clock() -> String:
	var rng := RandomNumberGenerator.new()
	var before: Array[String] = []
	var held: Dictionary = GameState.fishing_poles
	for poles: Dictionary in [{}, {ME: {"kind": "spare"}}]:
		GameState.fishing_poles = poles
		rng.seed = 783
		for i: int in 40:
			before.append(Fishing.pick_species(RIVER, 10, rng))
	GameState.fishing_poles = held
	if before.slice(0, 40) != before.slice(40) or not is_equal_approx(FishingBar.zone_width(1, 0.5), 0.24):
		return "The spare changed fishing odds."
	return "" if FishingBar.ROUNDS == 3 and FishingBar.ROUND_TIME == 6.0 else "The clock changed."

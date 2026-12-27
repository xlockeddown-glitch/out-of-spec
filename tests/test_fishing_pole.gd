extends "res://tests/coop_farm.gd"

const ME: String = GameState.HOST_PLAYER_ID
const RIVER: String = Fishing.WEST_RIVER


func test_host_refuses_the_wheel_and_passenger_seat() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var bank: Vector2 = WestRiver.bridge_at()
		for player: String in [ME, who]:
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
		var at: Vector2 = WestRiver.bridge_at()
		for move: String in ["drive", "walk", "leave"]:
			GameState._fish_last_bite.clear()
			CoopWalkers.stand(ME, Vector3(at.x, 0, at.y))
			var ui: FishingUI = FishingUI.open_fishing((Engine.get_main_loop() as SceneTree).root, RIVER)
			if not ui._playing:
				ui.free()
				return "No line before " + move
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

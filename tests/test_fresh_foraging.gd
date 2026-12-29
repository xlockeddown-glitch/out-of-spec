extends "res://tests/coop_farm.gd"

signal late_reply

const ME: String = GameState.HOST_PLAYER_ID
const Ground: GDScript = preload("res://tests/test_forage.gd")
const LEVELS: Array[int] = [5, 20, 40]


func test_calendar_and_mastery() -> String:
	var days: int = 0
	var met: int = 0
	var lucky: int = 0
	var buried: int = 0
	var value: int = 0
	var games: Array[int] = [0, 0, 0]
	var bonus: Array[int] = [0, 0, 0]
	var ids: Array[String] = []
	for kind: String in Forage.KINDS:
		for i: int in Forage.KINDS[kind].spots:
			ids.append("%s_%d" % [kind, i])
	for world_seed: int in [0, 1, 7, 384, 793, 424242]:
		var held: int = lucky
		var pearls: int = 0
		for day: int in range(1, 301):
			days += 1
			for id: String in ["dew_0", "dew_1", "dew_2"]:
				var evening: bool = ForageBar.lucky(world_seed, day, id, true)
				if evening != ForageBar.lucky(world_seed, day + 1, id):
					return "A pearl changed at dawn on day %d." % day
				pearls += int(evening)
			var before: int = lucky
			for id: String in ids:
				var kind: String = id.get_slice("_", 0)
				var odd: bool = ForageBar.lucky(world_seed, day, id)
				if odd:
					if kind in ["list", "print"] or ForageBar.choose(world_seed, day, id, 99) != "lucky":
						return "A lucky draw changed with the player."
					lucky += 1
					value += TradeRules.value_of(Forage.good(kind))
				elif ForageBar.choose(world_seed, day, id, 1) == "brush":
					buried += 1
				for i: int in LEVELS.size():
					if ForageBar.choose(world_seed, day, id, LEVELS[i]) != "pick":
						games[i] += 1
						bonus[i] += ceili(Forage.KINDS[kind].xp * 0.1)
			met += int(lucky > before)
			if lucky - before > 2:
				return "Too many lucky finds."
		if pearls != 15:
			return "Seed %d has %d lucky pearls in 300 days." % [world_seed, pearls]
		if lucky - held < 90 or lucky - held > 210:
			return "Seed %d has %d lucky finds in 300 days." % [world_seed, lucky - held]
	var scale: float = 1.0 / days
	print("Forage per day: ", met * scale, " lucky days, ", lucky * scale, " items, ", value * scale,
		" CR, brush share ", buried * scale / 17, " games ", Vector3(games[0], games[1], games[2]) * scale,
		" XP ", Vector3(bonus[0], bonus[1], bonus[2]) * scale)
	if lucky * scale < 0.4 or lucky * scale > 0.6 or absf(buried * scale / 17 - 0.25) > 0.035:
		return "The farm draw drifted."
	for id: String in ["stone_0", "salt_0", "ore_0", "star_0"]:
		var style: String = {"stone_0": "brush", "salt_0": "lift", "ore_0": "dig", "star_0": "glow"}[id]
		var need: int = {"brush": 1, "lift": 8, "dig": 18, "glow": 30}[style]
		var day: int = 1
		while day < 100 and ForageBar.choose(384, day, id, need) != style:
			day += 1
		if day == 100 or ForageBar.choose(384, day, id, need - 1) != "pick" or ForageBar.choose(384, day, id, need + 9) != style \
				or ForageBar.choose(384, day, id, need + 10) != "pick" or ForageBar.choose(384, day, id, need + 10, true) != style:
			return "Wrong levels for " + style
	var seen: Dictionary = {}
	var bag: Dictionary = {}
	for i: int in ForageBar.SURPRISES.size():
		seen[MiningBar.surprise(bag, ForageBar.SURPRISES)] = true
	return "" if seen.size() >= 8 else "A surprise repeated."


func _open(farm: GameStateScript, id: String, mode: int = 0) -> Dictionary:
	var find: Dictionary = ZoneDepth.find_in(Forage.current(farm.world_seed), id)
	Ground.new()._stand(farm, find.at)
	return farm.forage_start(id, GameClock.get_day_index(), mode, true, ME)


func _finish_find(farm: GameStateScript, score: int, offset: int = 0) -> Dictionary:
	var play: Dictionary = farm._foraging[ME]
	play.started -= ForageBar.length_ms(play.style, play.mode) + offset
	return farm.forage_finish(play.ticket, score, ME)


func _stone(odd: bool) -> String:
	for day: int in range(1, 500):
		if ForageBar.choose(384, day, "stone_0", 1) == ("lucky" if odd else "brush"):
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
			return "stone_0"
	return ""


func test_payments_and_capacity() -> String:
	return Ground.new()._with_farm(_pay)


func _pay(farm: GameStateScript, _today: Array[Dictionary]) -> String:
	for odd: bool in [false, true]:
		var id: String = _stone(odd)
		var day: int = GameClock.get_day_index()
		farm.stone = StonePieces.MAX_STONE
		if _open(farm, id).ok:
			return "Started without room."
		farm.stone = 0
		var start: Dictionary = _open(farm, id)
		if not start.ok or start.size() != 3:
			return "Bad opening %s" % [start]
		farm.stone = StonePieces.MAX_STONE
		if _finish_find(farm, 850).get("reason") != "The stone store is full. The find is still here." \
				or not farm.forage_taken.is_empty() or farm._foraging.has(ME):
			return "Finished without room."
		farm.stone = StonePieces.MAX_STONE - 1
		if not _open(farm, id).ok or _finish_find(farm, 850).get("count") != 1 or farm.stone != StonePieces.MAX_STONE or id not in farm.forage_taken_today():
			return "The last space should hold one."
		farm.forage_taken = {}
		farm.stone = 0
		var base: int = farm.skill_xp("scavenging", ME)
		if farm.take_forage(id, day, ME) != "" or farm.stone != 1 or farm.skill_xp("scavenging", ME) != base + 4:
			return "Wrong one-press reward."
		farm.forage_taken = {}
		for quality: int in [0, 699, 700, 849, 850, 1000]:
			base = farm.skill_xp("scavenging", ME)
			farm.stone = 0
			if _open(farm, id).get("style") != start.style or not _finish_find(farm, quality).ok:
				return "Draw changed or finish refused."
			if farm.stone != 1 + int(odd and quality >= 700) or farm.skill_xp("scavenging", ME) != base + 4 + int(quality >= 850):
				return "Wrong payment at %d." % quality
			farm.forage_taken = {}
	return ""


func test_one_press_action_cannot_skip_an_odd_find() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		farm.local_player_id = ME
		farm.walkers_node.farm = farm
		var previous: Node = FarmCommands.state
		var walkers: Node = FarmCommands.walkers
		var guest: bool = FarmCommands.guest
		FarmCommands.state = farm
		FarmCommands.walkers = farm.walkers_node
		FarmCommands.guest = false
		var why: String = _skip(farm)
		FarmCommands.state = previous
		FarmCommands.walkers = walkers
		FarmCommands.guest = guest
		return why)


func _skip(farm: GameStateScript) -> String:
	for odd: bool in [true, false]:
		var id: String = _stone(odd)
		var day: int = GameClock.get_day_index()
		Ground.new()._stand(farm, ZoneDepth.find_in(Forage.current(farm.world_seed), id).at)
		var why: String = FarmCommands.execute(ME, &"take_forage", [id, day])
		if why != ("Take a closer look first." if odd else "") or farm.stone != int(not odd) or (id in farm.forage_taken_today()) == odd:
			return "Odd %s: '%s' and %d stone." % [odd, why, farm.stone]
	return ""


func test_reach_at_the_start_and_the_finish() -> String:
	return Ground.new()._with_farm(_reach)


func _reach(farm: GameStateScript, _today: Array[Dictionary]) -> String:
	var id: String = _stone(false)
	var at: Vector2 = ZoneDepth.find_in(Forage.current(farm.world_seed), id).at
	Ground.new()._stand(farm, at + Vector2.RIGHT * (Forage.REACH_M + 0.1))
	if farm.forage_start(id, GameClock.get_day_index(), 0, false, ME).get("reason") != "Walk a little closer." or farm._foraging.has(ME):
		return "Started from too far away."
	if not _open(farm, id).ok:
		return "Could not start beside it."
	Ground.new()._stand(farm, at + Vector2.RIGHT * (Forage.REACH_M + 0.1))
	if _finish_find(farm, 900).get("reason") != "Walk a little closer." or farm.stone != 0 or not farm.forage_taken.is_empty():
		return "Finished from too far away."
	return "" if _open(farm, id).ok and _finish_find(farm, 900).ok else "Walking off lost the find."


func test_reservations_and_forgeries() -> String:
	return Ground.new()._with_farm(_race)


func _race(farm: GameStateScript, _today: Array[Dictionary]) -> String:
	var id: String = _stone(true)
	var day: int = GameClock.get_day_index()
	if farm.forage_start("bogus", day, 0, false, ME).ok or farm.forage_finish(1, 850, ME).ok:
		return "Unknown find or missing round."
	if FarmCommands.problem(&"forage_start", [id, day, "lucky", true]) == "" or FarmCommands.problem(&"forage_finish", [0, []]) == "":
		return "Wrong types accepted."
	var first: Dictionary = _open(farm, id)
	var other: String = "player_2"
	farm.walkers_node.stand(other, farm.walkers_node.spot(farm.walkers_node.out[ME]))
	if farm.forage_start(id, day, 0, false, other).get("reason") != "Your friend is on it." \
			or farm.take_forage(id, day, ME) == "" or farm.take_forage(id, day, other) == "":
		return "Reservation bypassed."
	if not _open(farm, id).ok or farm.forage_finish(first.ticket, 900, ME).ok or _finish_find(farm, 900, -500).ok:
		return "Old ticket or early finish accepted."
	# The odd find may rest before each step, so late starts after those rests.
	var late: int = 2600 + ForageBar.pause_ms("lucky", MinigameSettings.Mode.STANDARD)
	for score: int in [-1, 1001, 900]:
		if not _open(farm, id).ok or _finish_find(farm, score, late if score == 900 else 0).ok:
			return "Late or forged finish."
	_open(farm, id)
	farm._foraging[ME].style = "unknown"
	if _finish_find(farm, 900).ok or _open(farm, id, 9).ok:
		return "Bad style or mode."
	_open(farm, id, 3)
	if _finish_find(farm, 850).ok:
		return "Off claimed a great score."
	var off: Dictionary = _open(farm, id, 3)
	if not _finish_find(farm, 750).ok or farm.forage_finish(off.ticket, 750, ME).ok or farm.stone != 2:
		return "Off paid incorrectly."
	return ""


func test_disappearing_finds_and_trail() -> String:
	return Ground.new()._with_farm(_changes)


func _changes(farm: GameStateScript, today: Array[Dictionary]) -> String:
	farm.give_skill_xp("scavenging", farm.xp_for_level(20), ME)
	for id: String in Forage.TRAIL.slice(0, 3):
		if _open(farm, id).ok or farm.take_forage(id, 3, ME) != "":
			return "The prints need one press."
	if not _open(farm, "heap_0").ok or not _finish_find(farm, 0).ok:
		return "No heap after the prints."
	for change: String in ["cover", "day", "dawn", "dry"]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0 if change == "dry" else 22.0)
		var id: String = {"cover": "ore_0", "day": "ore_0", "dawn": "salt_0", "dry": "dew_0"}[change]
		if not _open(farm, id).ok:
			return "Could not start " + change
		match change:
			"cover": farm.structures[Terrain.cell_at(ZoneDepth.find_in({"finds": today}, id).at)] = {"kind": "shed", "rot": 0}
			"day": GameClock.elapsed_days += 1
			"dawn": GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 4.5)
			"dry": GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 8.0)
		if _finish_find(farm, 900).ok or id in farm.forage_taken_today():
			return "Ignored " + change
		farm.structures.clear()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 5.0)
	if not _open(farm, "dew_0").ok or not _finish_find(farm, 0).ok or "early_dew_0" not in farm.forage_taken.ids:
		return "Lost the early pearl."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 7.0)
	return "" if not _open(farm, "dew_0").ok else "Paid twice for a pearl."


func test_a_guests_round_includes_the_trip_for_the_ticket_and_score() -> String:
	return _guest_round(MinigameSettings.Mode.STANDARD, 900)


func test_off_still_needs_a_round_trip_for_the_ticket_and_score() -> String:
	var mode := MinigameSettings.Mode.OFF
	var limit := 3000 + CoopSession.answer_timeout_ms
	if ForageBar.deadline("brush", mode, true) != limit or ForageBar.in_time("brush", limit + 1, mode, true):
		return "Off should allow one round trip."
	if ForageBar.deadline("brush", mode) != 3000 or ForageBar.in_time("brush", 3001, mode):
		return "The host needs no extra time."
	return _guest_round(mode, MiningBar.OFF_SCORE)


func _guest_round(mode: int, score: int) -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		var who := "player_2"
		var id := _stone(false)
		var find := ZoneDepth.find_in(Forage.current(farm.world_seed), id)
		farm.walkers_node.stand(who, Vector3(find.at.x, 0, find.at.y))
		var start := farm.forage_start(id, GameClock.get_day_index(), mode, true, who)
		if not start.ok:
			return str(start)
		farm._foraging[who].started -= ForageBar.length_ms(start.style, mode) + 3500
		farm.prune_forage()
		if not farm.forage_finish(start.ticket, score, who).ok or farm.forage_finish(start.ticket, score, who).ok:
			return "A delayed guest score should pay once."
		return "")


func test_a_gather_press_can_overtake_the_scooter_dismount() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var day := GameClock.get_day_index()
		_walk(who, KnockStones.place(farm, 0, day))
		farm.walkers_node.rolling[who] = FirstWheels.SCOOTER
		var reply: Variant = _ask(guest, &"knock_start", [0, day, MinigameSettings.Mode.OFF])
		farm.prune_shapes()
		if not reply is Dictionary or not reply.get("ok", false) or who in farm.walkers_node.rolling or who not in farm._knocking:
			return "The first press should step off and start the turn: %s" % [reply]
		farm.knock_cancel(reply.ticket, who)
		_walk(who, MugTrays.place(farm, 0, day))
		farm.walkers_node.rolling[who] = FirstWheels.SCOOTER
		reply = _ask(guest, &"mug_start", [0, day, MinigameSettings.Mode.OFF])
		farm.prune_shapes()
		if not reply is Dictionary or not reply.get("ok", false) or who in farm.walkers_node.rolling or who not in farm._mug_turns:
			return "The mug call should step off and keep its turn: %s" % [reply]
		return "")


func test_live_guest_holds_until_leaving() -> String:
	return _play(_together)


func _together(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day: int = GameClock.get_day_index()
	for find: Dictionary in Forage.current(farm.world_seed).finds:
		if ForageBar.choose(farm.world_seed, day, find.id, 1) != "brush":
			continue
		_walk(ME, find.at)
		_walk(who, find.at)
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(SessionScript.BURST)
		var sent: Array = _request(guest, &"forage_start", [find.id, day, 0, false])
		if not _both(func() -> bool: return not sent.is_empty()) or not sent[0].get("ok", false):
			return "Guest could not start %s." % [sent]
		if not _both(func() -> bool: return guest.commands.walkers.gathering.get(who, {}).get("phase") == "brush"):
			return "Missing brush on the guest."
		if farm.take_forage(find.id, day, ME) != "Your friend is on it.":
			return "Host stole a find."
		guest.leave()
		if not _both(func() -> bool: return not farm._foraging.has(who) and not farm.walkers_node.gathering.has(who)):
			return "Leaving kept the find busy."
		return farm.take_forage(find.id, day, ME)
	return "No buried find."


# Sample the marks a few frames apart, just as on the panel.
func _simulate(style: String, mode: int, delay: int) -> float:
	if mode == MinigameSettings.Mode.OFF:
		return MiningBar.OFF_SCORE / 10.0
	var bar := ForageBar.new(style, mode)
	var held: bool = false
	for frame: int in 370:
		var was: bool = held
		if frame % delay == 0:
			if style == "dig" and not bar.pressing:
				bar.select(3 - bar.index)
			if bar.task() == "glow":
				held = bar.marker >= bar.target
			else:
				held = bar.marker <= bar.target and bar.scores.size() == bar.index
		bar.step(1.0 / 60, held, held and not was, was and not held)
		if bar.finished:
			if frame < 119 or frame > 361 or not MiningBar.beats_in_time(ForageBar.BEATS[style], roundi((frame + 1) * 1000.0 / 60), mode):
				return -10000
			return bar.result() / 10.0
	return -10000


# Hold for the same time inside the ordinary band, but outside the odd one.
func test_odd_band_is_narrower() -> String:
	for mode: int in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.SHARP]:
		var bars: Array[ForageBar] = [ForageBar.new("brush", mode), ForageBar.new("lucky", mode)]
		var off: float = (bars[0].width + bars[0].width * 0.8) / 2
		for bar: ForageBar in bars:
			bar.marker = bar.target - off
		if bars[1].width > bars[0].width * 0.85 or bars[0].accuracy() <= 0 or bars[1].accuracy() != 0:
			return "Mode %d: odd %f beside %f." % [mode, bars[1].width, bars[0].width]
	return ""


func test_simulated_player() -> String:
	for mode: int in MinigameSettings.Mode.values():
		var means: Dictionary = {}
		for style: String in ForageBar.BEATS:
			var total: float = 0
			for delay: int in range(2, 6):
				total += _simulate(style, mode, delay)
			means[style] = total / 4
		print("Foraging mode ", mode, " ", means)
		for style: String in means:
			if means[style] < 60 or absf(means[style] - means.brush) > 10:
				return "Quality drift in %s." % style
	return ""


func test_small_panel_replies_controls_and_cleanup() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(_pages)


func _pages() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var size: Vector2i = root.size
	var scale: float = root.content_scale_factor
	var away: bool = GameSettings.put_away()
	var before: Callable = FarmCommands.remote
	var outside: Dictionary = CoopWalkers.out.duplicate(true)
	var riding: Dictionary = CoopWalkers.riding.duplicate()
	var reduced: bool = GameSettings.reduced_effects()
	var mode: int = MinigameSettings.mode()
	root.size = Vector2i(1024, 576)
	root.content_scale_factor = 1.25
	if away:
		GameSettings.toggle_phone()
	var phone: FieldPhoneHUD = preload("res://ui/field_phone_hud.tscn").instantiate()
	root.add_child(phone)
	MinigameSettings.set_mode(0)
	FarmCommands.guest = true
	var view := ForageView.new()
	view.caption = Label.new()
	root.add_child(view.caption)
	var why: String = await _exercise(root, phone, view)
	view.caption.free()
	view.free()
	phone.free()
	CoopWalkers.out.assign(outside)
	CoopWalkers.riding.assign(riding)
	FarmCommands.remote = before
	GameSettings.set_reduced_effects(reduced)
	MinigameSettings.set_mode(mode)
	if away:
		GameSettings.toggle_phone()
	root.size = size
	root.content_scale_factor = scale
	return why


func _exercise(root: Window, phone: FieldPhoneHUD, view: ForageView) -> String:
	var who: String = GameState.local_player_id
	var find: Dictionary = {"id": "stone_0", "kind": "stone", "at": Vector2.ZERO}
	var blocked: bool = RoverController.input_blocked
	var calls: Array[StringName] = []
	var host: Dictionary = {"style": "", "pay": false}
	FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
		calls.append(action)
		if action == &"forage_cancel":
			return ""
		if String(action) == host.delay:
			await late_reply
		if action == &"forage_start" and host.style != "":
			return {"ok": true, "style": host.style, "ticket": 42}
		return {"ok": true, "count": 2} if host.pay else null
	for way: String in ["lost", "mouse", "pad", "key", "brush", "dig", "lift", "walk", "ride", "load", "result", "forage_start", "forage_finish"]:
		CoopWalkers.riding.erase(who)
		CoopWalkers.stand(who, Vector3.UP * 9)
		host.style = {"lost": "", "mouse": "brush", "key": "glow", "pad": "dig"}.get(way, "lucky")
		host.delay = way
		host.pay = way == "result"
		calls.clear()
		var page: ForageUI = view._panel()
		if view.caption.visible:
			return "The farm caption covered the track."
		page.set_process(false)
		page._find = find
		page._ask(false)
		if way != "lost":
			await root.get_tree().process_frame
			await root.get_tree().process_frame
			var panel: Rect2 = page._panel.get_global_rect()
			if not page._track.has_focus() or phone.put_away or panel.intersects(phone.get_global_rect()) or not page.get_global_rect().encloses(panel):
				return "Bad first focus or panel %s beside phone %s." % [panel, phone.get_global_rect()]
			match way:
				"mouse", "pad", "key":
					var event: InputEvent
					if way == "mouse":
						var click := InputEventMouseButton.new()
						click.position = page._track.get_global_rect().get_center()
						click.button_index = MOUSE_BUTTON_LEFT
						event = click
					elif way == "pad":
						var pad := InputEventJoypadButton.new()
						pad.button_index = JOY_BUTTON_A
						event = pad
					else:
						page._process(0.69)
						event = preload("res://tests/test_claim_world.gd").new()._press(KEY_E)
					event.set("pressed", true)
					page._input(event)
					page._process(0.45 if way == "mouse" else 0.26)
					event.set("pressed", false)
					page._input(event)
					if page._bar.scores.is_empty() or page._bar.scores[0] < 0.85:
						return "Missed input by " + way
					page._process(5)
					if not calls.has(&"forage_finish"):
						return "Never asked to finish."
				"walk":
					CoopWalkers.stand(who, Vector3.RIGHT * 3.51)
					page._process(0)
				"ride":
					CoopWalkers.riding[who] = GameState.ROVER
					page._process(0)
				"load": GameState.farm_loaded.emit()
				"forage_start", "forage_finish":
					if way == "forage_finish":
						_play_on(page, 8)
					if not page._waiting:
						return "No pending answer."
					if way == "forage_start":
						page._input(preload("res://tests/test_claim_world.gd").new()._press(KEY_ESCAPE))
					else:
						GameState.farm_loaded.emit()
					late_reply.emit()
					if page.paid or page._bar != null:
						return "A late answer opened the game again."
				_:
					# Into the middle of each step, with the rests before it.
					_play_on(page, 0.75 if way == "brush" else (1.9 if way == "dig" else 3.55))
					if way in ["brush", "dig", "lift"] and page._bar.task() != way:
						return "%s shows %s." % [way, page._bar.task()]
					if way == "result":
						GameSettings.set_reduced_effects(true)
						_play_on(page, 8)
						if not page.paid or page._finish_time != 0:
							return "Lost the still picture."
					var back := InputEventJoypadButton.new()
					back.button_index = JOY_BUTTON_B
					back.pressed = true
					page._input(back)
		if not view.caption.visible or not page._closed or page._held or RoverController.input_blocked != blocked or FarmCommands._waiting:
			return "Panel stayed open after " + way
		if calls.has(&"forage_cancel") == host.pay:
			return "Wrong reservation after " + way
	return ""


## Frames of an untouched round, until it ends or `seconds` are up.
func _play_on(page: ForageUI, seconds: float) -> void:
	for frame: int in roundi(seconds / 0.05):
		if page._closed or page._waiting or page._finish_time >= 0:
			return
		page._process(0.05)


func _click(root: Window, at: Vector2, pressed: bool) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = pressed
	root.push_input(event, true)


func test_mouse_closes_and_plays_through_the_viewport() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(_mouse)


func _mouse() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var before: Callable = FarmCommands.remote
	var outside: Dictionary = CoopWalkers.out.duplicate(true)
	var calls: Array[StringName] = []
	var setting: int = MinigameSettings.mode()
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
		calls.append(action)
		if action in [&"forage_cancel", &"mine_cancel"]:
			return ""
		return {"ok": true, "style": "brush", "ticket": 42}
	CoopWalkers.stand(GameState.local_player_id, Vector3.ZERO)
	var why: String = ""
	for round: Array in [["forage", false], ["mine", false], ["forage", true], ["mine", true]]:
		var game: String = round[0]
		calls.clear()
		var page: GatherPanel = ForageUI.new() if game == "forage" else MiningUI.new()
		root.add_child(page)
		page.set_process(false)
		if page is ForageUI:
			page._find = {"id": "stone_0", "kind": "stone", "at": Vector2.ZERO}
			page._ask(false)
		else:
			page._pending = true
			page._begin("steady", MinigameSettings.Mode.STANDARD)
		for frame: int in 2:
			await root.get_tree().process_frame
		_click(root, page._track.get_global_rect().get_center(), true)
		if not page._held:
			why = "The %s track missed a press." % game
		_click(root, page._track.get_global_rect().get_center(), false)
		if page._held or page._closed or page._bar == null:
			why = "The %s track missed a release." % game
		var button: Button = page.find_children("*", "Button", true, false)[0]
		var at: Vector2 = button.get_global_rect().get_center()
		if round[1]:
			# A held key must not turn CLOSE's release into the track's.
			page._track.grab_focus()
			root.push_input(preload("res://tests/test_claim_world.gd").new()._press(KEY_E))
			if not page._held:
				why = "The key did nothing in " + game
		_click(root, at, true)
		_click(root, at, false)
		if not page._closed or not calls.has(StringName(game + "_cancel")):
			why = "CLOSE did nothing with the mouse in %s, key held: %s" % round
			page.close()
	MinigameSettings.set_mode(setting)
	CoopWalkers.out.assign(outside)
	FarmCommands.remote = before
	return why


func test_tap_or_hold_on_a_mastered_find() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(_mastered)


func _mastered() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var before: Callable = FarmCommands.remote
	var outside: Dictionary = CoopWalkers.out.duplicate(true)
	var calls: Array = []
	var setting: int = MinigameSettings.mode()
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		calls.append([action, args])
		return {"ok": true, "style": "brush", "ticket": 42} if action == &"forage_start" else ""
	CoopWalkers.stand(GameState.local_player_id, Vector3.ZERO)
	var why: String = ""
	for way: String in ["key", "mouse", "hold"]:
		calls.clear()
		var page := ForageUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start({"id": "stone_0", "kind": "stone", "at": Vector2.ZERO}, 7, true)
		page._process(0.37)
		if page._panel.visible or not calls.is_empty():
			why = "Asked before the choice."
		if way == "hold":
			page._process(0.02)
			if calls != [[&"forage_start", ["stone_0", 7, MinigameSettings.mode(), true]]] or page._bar == null or not page._panel.visible:
				why = "Holding gave %s." % [calls]
			page.close()
		else:
			if way == "mouse":
				_click(root, Vector2(9, 9), false)
			else:
				var key: InputEventKey = preload("res://tests/test_claim_world.gd").new()._press(KEY_E)
				key.pressed = false
				root.push_input(key)
			if calls != [[&"take_forage", ["stone_0", 7]]] or not page.paid or not page._closed:
				why = "A tap by %s gave %s." % [way, calls]
				page.close()
	MinigameSettings.set_mode(setting)
	CoopWalkers.out.assign(outside)
	FarmCommands.remote = before
	return why


func test_last_space_is_explained() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var before: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
			return {"ok": true, "count": 1}
		var why: String = ""
		for quality: int in [600, 800]:
			var page := ForageUI.new()
			root.add_child(page)
			page.set_process(false)
			page._find = {"id": "stone_0", "kind": "stone", "at": Vector2.ZERO}
			page._odd = true
			page._finish(quality)
			if page.words.ends_with("No room for a second one.") != (quality == 800):
				why = "Quality %d said: %s" % [quality, page.words]
			page.close()
		FarmCommands.remote = before
		return why)


func test_bend_brush_and_still_prize() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var actor := WalkerModel.new("player_2")
	root.add_child(actor)
	var reduced: bool = GameSettings.reduced_effects()
	var held: Dictionary = CoopWalkers.gathering.duplicate()
	var why: String = ""
	for phase: String in ["pick", "brush", "cheer"]:
		GameSettings.set_reduced_effects(phase == "cheer")
		CoopWalkers.pick_shown.emit("player_2", "forage", "stone_0", phase, 0)
		CoopWalkers.gathering.player_2.start -= 190
		actor._process(0.1)
		if phase == "brush":
			if actor._find_piece != null or actor._arm_pose.x < 0.5:
				why = "No brush."
		elif actor._find_piece == null:
			why = "No find in hand."
		elif phase == "cheer":
			var still: Transform3D = actor._find_piece.transform
			CoopWalkers.gathering.player_2.start -= 500
			actor._process(0.5)
			if actor._arm_pose.x < 2 or actor._find_piece.transform != still or actor._find_piece.rotation.y != 0:
				why = "The still prize moved."
	CoopWalkers.pick_shown.emit("player_2", "forage", "stone_0", "", 0)
	actor._process(0)
	if actor._find_piece != null or not actor._gather.is_empty():
		why = "A pose stuck."
	actor.free()
	GameSettings.set_reduced_effects(reduced)
	CoopWalkers.gathering.assign(held)
	return why

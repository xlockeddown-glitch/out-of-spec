extends "res://tests/coop_farm.gd"

signal finish_answer(reply: Dictionary)

const ME := GameState.HOST_PLAYER_ID
# Batch 70, day seven. Normal and early finds with homes, sand, nails and all three scatters.
const BEFORE := {
	0: [2437995047, 585148373, 3625348635, 4068888228, 2664830932, 1297946144, 3314218716],
	24: [3866278999, 4177226013, 628602816, 2998677484, 3454148145, 4290674025, 459768890],
	384: [1545707950, 3713945496, 4001656411, 1943418084, 2617409232, 3599780709, 3400434744]}

static func _layout(world: int, day: int) -> Array:
	return [Forage.layout(world, day), Forage.layout(world, day, true), OldShapes.sites(world, day),
		SurveyNails.spots(GameState, day), BigScatter.props(world), SurfaceScatter.props(world), MapFillNear.layout(world)]

func test_world_ground() -> String:
	GameState.new_farm()
	var missing := 0
	for world: int in range(39) + [384]:
		GameState.world_seed = world
		for day: int in 20:
			var before := _layout(world, day)
			if day == 7 and BEFORE.has(world) and BEFORE[world] != before.map(func(v: Variant) -> int: return hash(v)):
				return "The old ground moved on seed %d." % world
			var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
			var sites := KnockStones.spots(world, day)
			if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls] or before != _layout(world, day):
				return "A knock moved a cache."
			if day == 7:
				SurfaceScatter.reset()
				BigScatter.reset()
				FarmBorders.forget_layout()
				SurveyNails._spots_key = []
				SurveyNails._bands_key = []
				OldShapes._key = []
				KnockStones._key = []
				Forage._sites.clear()
				if sites != KnockStones.spots(world, day) or before != _layout(world, day):
					return "Cold ground changed."
			for at: Vector2 in sites:
				if BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0 or not Forage._free(at, FarmBorders.open_ground(world), before[0].finds + before[1].finds, before[0].homes):
					return "A stone covers an older find or road."
				for other: Vector2 in sites + before[2]:
					if other != at and at.distance_to(other) < (15 if other in sites else 3):
						return "Stones too close."
			for slot: int in 4:
				var at := KnockStones.place(GameState, slot, day)
				if not at.is_finite():
					missing += 1
				elif Terrain.cell_at(at) not in SurveyNails.paths(GameState) or before[3].any(func(p: Vector2) -> bool: return p.distance_to(at) <= 2.5):
					return "Out of reach or on a nail."
		print("Knock ground ", world, " missing ", missing)
	return "" if missing < 32 else "Too few stones."

func test_deal() -> String:
	var counts := [0, 0, 0, 0]
	for day: int in 2500:
		for slot: int in 4:
			var item := KnockStones.find_index(41, day, slot)
			counts[int(item >= 4) + int(item >= 7) + int(item == 9)] += 1
			if day > 30:
				continue
			for level: int in [1, 9, 10, 24, 25, 50]:
				for mode: int in 4:
					var rows := KnockBar.seams(41, day, slot, level, mode)
					if rows != KnockBar.seams(41, day, slot, level, mode) or item != KnockStones.find_index(41, day, slot):
						return "Reopening changed the stone."
					if rows.size() != (0 if mode == 3 else 2 + int(level >= 25)):
						return "Wrong seam count."
					for i: int in rows.size():
						var row := rows[i]
						var wide := mode == 2 or (mode == 0 and level >= 10 and (level < 25 or i > 0))
						if row.count(row[0]) != 2 or row.length() != 4 + int(wide) or (level < 25 and "3" in row):
							return "Bad seam %s." % row
	for i: int in 4:
		if abs(counts[i] - [6000, 2500, 1200, 300][i]) > 180:
			return "Rarity counts %s." % [counts]
	return ""

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var walkers: Node = farm.walkers_node
	walkers.farm = farm
	var at := KnockStones.place(farm, 0, 3)
	walkers.stand(ME, Vector3(at.x, 0, at.y))
	walkers.riding[ME] = "rover_1"
	if farm.knock_start(0, 3, 0).ok:
		return "Knocked from a rover."
	walkers.riding.clear()
	if farm.knock_start(4, 3, 0).ok or farm.knock_start(0, 2, 0).ok or farm.knock_start(0, 3, 4).ok:
		return "Bad start."
	var a := farm.knock_start(0, 3, 0)
	if not a.ok:
		return str(a)
	var earliest: int = farm._knocking[ME].from
	if a != farm.knock_start(0, 3, 3) or earliest != farm._knocking[ME].from or farm.knock_start(1, 3, 0).ok:
		return "Two tickets."
	if farm.knock_finish(a.ticket, KnockBar.picks(a.seams)).get("wait_ms", 0) <= 0 or not walkers.hands_busy(ME):
		return "Early finish."
	farm.knock_cancel(a.ticket)
	var b := farm.knock_start(0, 3, 0)
	farm.knock_cancel(a.ticket)
	if a.ticket == b.ticket or a.seams != b.seams or a.item != b.item or farm._knocking[ME].from <= Time.get_ticks_msec():
		return "Cancel skipped the wait."
	farm._knocking[ME].from = 0
	if farm.knock_finish(a.ticket, 0).ok or farm.knock_finish(b.ticket, 0).ok or ME not in farm._knocking:
		return "Wrong guess lost the go."
	farm._knocking[ME].until = 0
	farm.prune_shapes()
	if walkers.hands_busy(ME):
		return "Expired hands."
	var turn := farm.knock_start(0, 3, 3)
	var good: String = farm._knocking[ME].good
	var stock := TradeRules.stock(farm, good)
	var answer := farm.knock_finish(turn.ticket, 0)
	var xp := farm.skill_xp("earthworks", ME)
	if not answer.ok or answer != farm.knock_finish(turn.ticket, 0) or xp <= 0 or farm.skill_xp("earthworks", ME) != xp or TradeRules.stock(farm, good) != stock + 1:
		return "Repeat finish paid twice or lost its answer."
	if farm.knock_start(0, 3, 0).ok:
		return "Opened twice."
	# A sparse day may have fewer than twelve choices. Exercise both spares on a full day.
	var day := 1
	while day < 60 and KnockStones.spots(384, day).size() < 9:
		day += 1
	at = KnockStones.place(farm, 0, day)
	var cell := Terrain.cell_at(at)
	farm.dug[cell + Vector2i.RIGHT] = 1
	if KnockStones.place(farm, 0, day) != at:
		return "Neighbor unseated the stone."
	farm.dug[cell] = 1
	var spare := KnockStones.place(farm, 0, day)
	if spare == at or not spare.is_finite():
		return "No spare."
	var next := Terrain.cell_at(spare)
	farm.plantings[Vector3i(next.x, 0, next.y)] = {}
	var last := KnockStones.place(farm, 0, day)
	if not last.is_finite() or last == spare:
		return "Covered a crop."
	farm.structures[Terrain.cell_at(last)] = {"kind": "shed", "rot": 0}
	return "Too many spares." if KnockStones.place(farm, 0, day).is_finite() else ""

class Lossy extends "res://scripts/autoload/CoopSession.gd":
	var drop := -1
	func _send(to: int, message: Array) -> bool:
		if message[0] == drop:
			drop = -1
			return true
		return super(to, message)

func _new_session() -> Node:
	return Lossy.new()

func test_first_opening_with_full_stores_leaves_the_item() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var at := KnockStones.place(farm, 0, 7)
		for id: String in [ME, who]:
			_walk(id, at)
		farm.stone = StonePieces.MAX_STONE
		farm.crystal_ore = WalkAreaState.COUNT_MAX
		var first := farm.knock_start(0, 7, MinigameSettings.Mode.OFF)
		if not first.ok or not farm.knock_finish(first.ticket, 0).full:
			return "Expected full stores."
		var second := farm.knock_start(0, 7, MinigameSettings.Mode.OFF, who)
		if not second.ok:
			return "A friend could not open the stone."
		var good: String = farm._knocking[who].good
		farm.stone -= 1
		farm.crystal_ore -= 1
		var stock := TradeRules.stock(farm, good)
		var answer := farm.knock_finish(second.ticket, 0, who)
		if not answer.ok or answer.shared or answer.full or TradeRules.stock(farm, good) != stock + 1:
			return "The second opener did not store the unclaimed find."
		return "")


func test_old_book_counts_open_stones_as_stored() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		farm.knock_stones = {"day": 7, "done": {ME: [0]}}
		_walk(who, KnockStones.place(farm, 0, 7))
		var turn := farm.knock_start(0, 7, MinigameSettings.Mode.OFF, who)
		if not turn.ok or turn.full:
			return "Expected a second opener with room in the stores."
		var good: String = farm._knocking[who].good
		var stock := TradeRules.stock(farm, good)
		var answer := farm.knock_finish(turn.ticket, 0, who)
		if not answer.ok or not answer.shared or TradeRules.stock(farm, good) != stock:
			return "An opening from an old book paid twice."
		return "")


func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := KnockStones.place(farm, 0, 7)
	_walk(who, at + Vector2.RIGHT * 12)
	if _ask(guest, &"knock_start", [0, 7, 0]).ok:
		return "Guest knocked from far away."
	for id: String in [ME, who]:
		_walk(id, at)
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"knock_start", [0, 7, 0]).ok or who not in farm._knocking:
		return "Start answer did not drop."
	var held: Dictionary = farm._knocking[who]
	var turn: Dictionary = _ask(guest, &"knock_start", [0, 7, 0])
	if not turn.ok or turn.ticket != held.ticket:
		return "Start did not resume."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen: Array = []
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, _piece: String, phase: String, _mode: int) -> void:
		if room == "knock":
			seen.append([id, phase]))
	watcher.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm() and seen.has([who, "tap"])):
		return "Late join missed tapping."
	var args := [turn.ticket, KnockBar.picks(turn.seams)]
	var stock := TradeRules.stock(farm, held.good)
	held.from = 0
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"knock_finish", args).ok or who not in farm._knocking:
		return "Lost request opened the stone."
	var host := farm.knock_start(0, 7, 3)
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"knock_finish", args).ok or who in farm._knocking:
		return "Lost answer did not pay."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("earthworks", who)
	if not _ask(guest, &"knock_finish", args).ok or xp == 0 or xp != farm.skill_xp("earthworks", who):
		return "Replay paid twice."
	if not host.ok or not farm.knock_finish(host.ticket, 0).shared or farm.skill_xp("earthworks", ME) != xp or TradeRules.stock(farm, held.good) != stock + 1:
		return "Wrong shared stores or XP."
	if not _both(func() -> bool: return seen.has([ME, "cheer"]) and seen.has([who, "cheer"])):
		return "Missing results %s." % [seen]
	var second := KnockStones.place(farm, 1, 7)
	_walk(ME, second)
	var again := farm.knock_start(1, 7, 3)
	if not again.ok or not farm.knock_finish(again.ticket, 0).ok:
		return "Second stone stayed shut."
	if not _both(func() -> bool: return seen.count([ME, "cheer"]) == 2):
		return "A quick second result never reached the watcher."
	var lift: Dictionary = watcher.commands.walkers.gathering.get(ME, {})
	if lift.get("ms", 0) < 3050 or lift.find.at != at or lift.get("next", {}).get("find", {}).get("at") != second:
		return "The watcher lost the first prize or the next one."
	_walk(who, second)
	if not farm.knock_start(1, 7, 0, who).ok or farm.knock_finish(turn.ticket, 0, who).ok:
		return "Next stone blocked or old ticket works."
	GameClock.elapsed_days += 1
	farm.prune_shapes()
	return "Yesterday's turn stayed." if who in farm._knocking else ""

func test_forgetting_the_only_opener_keeps_the_farm_payment() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(func(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
		farm.walkers_node.farm = farm
		farm.guest_ids["key"] = "player_2"
		# Before the farm kept its own list, the opener was the only receipt.
		farm.knock_stones = {"day": 3, "done": {"player_2": [0]}}
		farm._forget_a_guest([ME])
		var saved: Dictionary = farm.farm_to_dict()
		if farm.farm_from_dict(saved) != "":
			return "The farm receipt did not reload."
		var at := KnockStones.place(farm, 0, 3)
		farm.walkers_node.stand(ME, ForageView._ground(at))
		var turn := farm.knock_start(0, 3, 3)
		if not turn.ok:
			return "Another player should still be able to open the stone."
		var stock: int = farm.stone + farm.crystal_ore
		var answer := farm.knock_finish(turn.ticket, 0)
		if not answer.ok or not answer.shared or farm.stone + farm.crystal_ore != stock:
			return "The farm took a second prize for the forgotten player's stone."
		return "" if farm.skill_xp("earthworks", ME) > 0 else "The second opener should still learn.")


func test_save() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 1]}}
	GameState.knock_stones = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.knock_stones != book:
		return "Lost openings."
	data.knock_stones = {"day": day, "done": {ME: [0, 1]}, "stored": 1}
	if GameState.farm_from_dict(data) != "" or GameState.farm_to_dict().knock_stones != data.knock_stones:
		return "Lost which stone reached the stores."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys()):
		return "Too many players."
	for bad: Variant in [null, [], 0, {"day": -1, "done": {}}, {"day": 0.0, "done": {}}, {"day": 1, "done": [], "extra": 0},
			{"day": 0, "done": {}, "extra": 1}, {"day": day, "done": {}, "stored": 16}, {"day": day, "done": []}, {"day": day, "done": {"nobody": [1]}},
			{"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [-1]}},
			{"day": day, "done": {ME: [4]}}, {"day": day, "done": {ME: [1, 1]}}]:
		data.knock_stones = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.knock_stones = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.knock_stones.done.is_empty():
		return "Tomorrow counted today."
	data.erase("knock_stones")
	if GameState.farm_from_dict(data) != "" or not GameState.knock_stones.is_empty():
		return "Old save."
	GameState.knock_stones = book
	GameState.new_farm()
	return "" if GameState.knock_stones.is_empty() else "Stones carried across farms."

func test_panel() -> String:
	var root := GameState.get_tree().root
	var old_size := root.content_scale_size
	var old := [MinigameSettings.mode(), GameSettings.reduced_effects(), GameSettings.text_size(), GameSettings.sound_volume()]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.set_world_seed(384)
	FarmBorders.open_ground(GameState.world_seed)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	var at := KnockStones.place(GameState, 0, 7)
	CoopWalkers.stand(ME, ForageView._ground(at))
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	var host := {"item": 7, "lost": true, "sent": []}
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		if action == &"knock_start":
			return {"ok": true, "ticket": 77, "seams": KnockBar.seams(384, 7, 0, 25, args[2]), "mode": args[2], "item": host.item, "full": true}
		host.sent.append(args)
		if host.sent.size() == 2:
			return await finish_answer
		if host.get("early", false):
			host.early = false
			return {"ok": false, "reason": "Give the wedge a moment.", "wait_ms": 500}
		return null if host.lost else {"ok": true, "shared": false, "full": false}
	var problem := ""
	for mode: int in [1, 2, 3, 0]:
		MinigameSettings.set_mode(mode)
		GameSettings.set_reduced_effects(mode == 0)
		host.early = mode == 2
		host.item = 7 if mode == 1 else 9
		var page := KnockUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, 7)
		for frame: int in 3:
			await root.get_tree().process_frame
		problem = _buttons(page, mode, host)
		page.close()
		if not problem.is_empty():
			break
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	CoopWalkers.out.assign(out)
	root.content_scale_size = old_size
	MinigameSettings.set_mode(old[0])
	GameSettings.set_reduced_effects(old[1])
	GameSettings.set_text_size(old[2])
	GameSettings.set_sound_volume(old[3])
	return problem

func _buttons(page: KnockUI, mode: int, host: Dictionary) -> String:
	var root := page.get_tree().root
	if page._hint.text != KnockUI.FULL or not page.get_rect().encloses(page._panel.get_global_rect()):
		return "Full stores or panel fit %s in %s." % [page._panel.get_global_rect(), page.get_rect()]
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = down
		root.push_input(key)
	if not page._heard.is_empty() or page._end >= 0:
		return "Opening press counted."
	page._process(0.1)
	for row: String in page._rows:
		if not page._keys[0].has_focus():
			return "Pebble lost focus."
		for down: bool in [true, false]:
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_A
			pad.pressed = down
			root.push_input(pad)
			if down and not root.is_input_handled():
				return "The farm heard the pebble press."
		if 0 not in page._heard:
			return "Pad missed pebble."
		var hit := row.find(row[0], 1)
		var wrong := hit % (row.length() - 1) + 1
		for down: bool in [true, false]:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.position = page._keys[wrong].get_global_rect().get_center()
			mouse.global_position = mouse.position
			mouse.pressed = down
			root.push_input(mouse, true)
		var step := page._step
		page._wedge.pressed.emit()
		if page._step != step or page._hint.text != KnockUI.SOLID:
			return "Wrong wedge counted or mouse missed."
		page._keys[hit].pressed.emit()
		page._wedge.pressed.emit()
	if mode == 3:
		page._wedge.pressed.emit()
	if host.lost:
		if not page._lost or page._picks != KnockBar.picks(page._rows):
			return "Lost work."
		host.lost = false
		GameState.knock_stones = {"day": 7, "done": {ME: [0]}}
		page._process(0.1)
		GameState.knock_stones = {}
		GameClock.elapsed_days += 1
		page._process(0.1)
		finish_answer.emit({"ok": true, "shared": true, "full": false})
		GameClock.elapsed_days -= 1
		if page._closed or "The stores already have this one." not in page._hint.text or "full" in page._hint.text:
			return "Morning lost the host's shared prize."
		if host.sent.size() != 2 or host.sent[-2] != host.sent[-1]:
			return "Retried another ticket."
	if mode == 2 and (not page._waiting or page._wedge.visible):
		return "A quick wedge asked for another try."
	page._process(0.6)
	if page._end < 0 or page._sound.playing or page._wedge.visible != (mode in [2, 3]):
		return "Missing prize, sound or motion setting."
	if mode == 2:
		page._wedge.pressed.emit()
		if page._end < 3:
			return "Skip failed."
	return ""

func test_access_and_full_stores() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(func(farm: GameStateScript, finds: Array[Dictionary]) -> String:
		var walkers: Node = farm.walkers_node
		walkers.farm = farm
		var at := KnockStones.place(farm, 0, 3)
		walkers.stand(ME, ForageView._ground(at))
		var held := farm.knock_start(0, 3, 1)
		if not held.ok or farm.take_forage(finds[0].id, 3, ME) == "" or farm.fish_bite("farm_tank", ME).ok:
			return "Hands not held."
		walkers.stand(ME, ForageView._ground(at + Vector2.RIGHT * 12))
		farm.prune_shapes()
		if ME in farm._knocking:
			return "Walking away kept a ticket."
		walkers.stand(ME, ForageView._ground(at))
		held = farm.knock_start(0, 3, 1)
		if not held.ok:
			return "Could not come back."
		farm.dug[Terrain.cell_at(at)] = 1
		farm.terrain_changed.emit()
		if ME in farm._knocking:
			return "Building or digging left a turn."
		farm.dug.clear()
		farm.stone = StonePieces.MAX_STONE
		farm.crystal_ore = WalkAreaState.COUNT_MAX
		held = farm.knock_start(0, 3, 3)
		if not held.full or not farm.knock_finish(held.ticket, 0).full or farm.skill_xp("earthworks", ME) == 0:
			return "Full stores took the view."
		if farm.stone != StonePieces.MAX_STONE or farm.crystal_ore != WalkAreaState.COUNT_MAX:
			return "Stores overflowed."
		var id := KnockStones.pose_id(at, 7)
		KnockStones.pose(walkers, ME, id, "cheer", 0)
		KnockStones.pose(walkers, ME, id, "tap", 0)
		KnockStones.pose(walkers, ME, KnockStones.pose_id(at, 1), "cheer", 0)
		var pose: Dictionary = walkers.gathering[ME]
		if pose.find.knock != 7 or pose.ms < 3050 or pose.next.find.knock != 1:
			return "One result covered the other."
		farm.guest_ids["key"] = "player_2"
		farm.knock_stones.done["player_2"] = [1]
		farm._knock_answers["player_2"] = {"ticket": 999}
		farm._knocking["player_2"] = {"ticket": 888}
		var signals: Array = []
		farm.knock_stones_changed.connect(func() -> void: signals.append(true))
		farm._forget_a_guest([ME])
		if signals.size() != 1 or "player_2" in farm.knock_stones.done or "player_2" in farm._knock_answers or "player_2" in farm._knocking:
			return "Forgotten friend kept a stone."
		return "")


func _page() -> KnockUI:
	var page := KnockUI.new()
	GameState.get_tree().root.add_child(page)
	page.set_process(false)
	page.start(0, 7)
	return page

func test_close_after_lost_start() -> String:
	GameState.new_farm()
	GameState.set_world_seed(384)
	FarmBorders.open_ground(GameState.world_seed)
	var remote := FarmCommands.remote
	var problem := _play(_lost_start)
	FarmCommands.remote = remote
	return problem

func _lost_start(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := KnockStones.place(farm, 0, 7)
	_walk(who, at)
	_walk(ME, at)
	# Route the real page through the guest connection. Only the answer drops.
	FarmCommands.guest = true
	FarmCommands.remote = guest.commands.remote
	guest.answer_timeout_ms = 150
	_host_end.drop = SessionScript.ANSWER
	var page := _page()
	var lost := _both(func() -> bool: return page._lost)
	var held: bool = farm.walkers_node.hands_busy(who)
	var cancel := page._cancel_args.duplicate()
	FarmCommands.guest = true
	page.close()
	if not lost or not held or page._ticket or cancel.size() != 1:
		return "The unanswered start needs a way to cancel."
	if not _both(func() -> bool: return who not in farm._knocking) or farm.walkers_node.hands_busy(who):
		return "Close left the guest holding a stone."
	guest.answer_timeout_ms = 3000
	var newer: Dictionary = _ask(guest, &"knock_start", [0, 7, 0, -42])
	var host := farm.knock_start(0, 7, 0, ME, -43)
	if not newer.ok or not host.ok:
		return "Could not start another turn."
	for args: Array in [cancel, [-43], [host.ticket], [0]]:
		if _ask(guest, &"knock_cancel", args) != "" or farm._knocking.get(who, {}).get("ticket") != newer.ticket \
				or farm._knocking.get(ME, {}).get("ticket") != host.ticket:
			return "A late or foreign cancel ended another turn."
	return ""

func test_close_before_the_start_answer() -> String:
	GameState.new_farm()
	GameState.set_world_seed(384)
	FarmBorders.open_ground(GameState.world_seed)
	var remote := FarmCommands.remote
	var problem := _play(_early_close)
	FarmCommands.remote = remote
	return problem

func _early_close(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	_walk(who, KnockStones.place(farm, 0, 7))
	FarmCommands.guest = true
	FarmCommands.remote = guest.commands.remote
	var page := _page()
	# Only the host runs here, so its answer is sent but not yet read.
	FarmCommands.guest = false
	var deadline := Time.get_ticks_msec() + 3000
	while (who not in farm._knocking or not guest._peer.get_available_packet_count()) and Time.get_ticks_msec() < deadline:
		_host_end.poll()
		guest._peer.poll()
		OS.delay_msec(1)
	var held: bool = farm.walkers_node.hands_busy(who)
	var waiting: bool = guest._peer.get_available_packet_count() > 0 and page._waiting and not page._lost and not page._ticket
	FarmCommands.guest = true
	page.close()
	FarmCommands.guest = false
	if not held or not waiting:
		return "The start was not still waiting."
	# The late answer and the cancel cross on the way.
	if not _both(func() -> bool: return who not in farm._knocking) or farm.walkers_node.hands_busy(who):
		return "Closing early left the guest holding a stone."
	var again: Dictionary = _ask(guest, &"knock_start", [0, 7, 0, -42])
	if page._ticket or not page._rows.is_empty():
		return "The late answer woke a closed page."
	return "" if again.ok and farm._knocking[who].ticket == again.ticket else "A new start failed after closing early."

func test_little_stone() -> String:
	return await _on_site(_little_states)

func _little_states() -> String:
	var root := GameState.get_tree().root
	var reduced := GameSettings.reduced_effects()
	var problem := ""
	for still: bool in [false, true]:
		GameSettings.set_reduced_effects(still)
		CoopWalkers.stand(ME, ForageView._ground(KnockStones.place(GameState, 0, 7)))
		var page := _page()
		page._item = 9
		page._open({})
		for frame: int in 3:
			await root.get_tree().process_frame
		problem = _little_room(page, still)
		page.close()
		if problem:
			break
	GameSettings.set_reduced_effects(reduced)
	return problem

func _little_room(page: KnockUI, still: bool) -> String:
	var art := page._picture
	var state := func() -> Dictionary: return KnockBar.Picture.little(art.moment)
	var pose := func() -> Array: return [art.tiny.position, art.tiny.scale, art.hammer.rotation, art.moment]
	if not art.tiny.visible or not art.hammer.visible or art.tiny.get_index() > art.front.get_index():
		return "The little stone is missing or covers a big half."
	if not Rect2(Vector2.ZERO, art.size).has_point(art.tiny.position) or not art.tiny.get_rect().is_finite():
		return "The little stone lost its place."
	if still:
		var before: Array = pose.call()
		page._process(1.4)
		if state.call().split != 1 or page._wedge.visible or pose.call() != before:
			return "Reduced effects should show it open and still."
		return ""
	var start := art.tiny.position.x
	var rest := art.hammer.rotation
	if state.call().split or state.call().taps:
		return "The little stone began open."
	page._process(1.25)
	page._process(0.1)
	if state.call().roll != 1 or state.call().taps != 1 or state.call().split or art.tiny.position.x <= start or art.hammer.rotation <= rest:
		return "It should be whole, in the middle and under the hammer."
	# The open stone keeps clear of both big halves.
	var clear := art.size.x * 0.294 - 86 * art._fit()
	if absf(art.tiny.position.x - art.size.x * 0.5) + 36 * art._fit() > clear:
		return "The little stone rolled into a big half."
	page._process(0.52)
	if state.call().taps != 2 or state.call().split:
		return "It should hold through the second tap."
	page._process(0.8)
	if state.call().split != 1 or not is_equal_approx(art.hammer.rotation, rest) or not page._wedge.visible:
		return "It should be open before Skip goes."
	page._process(0.4)
	return "" if not page._wedge.visible and state.call().split == 1 else "Skip outlived the little stone."

func test_leave_mid_turn() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		_walk(who, KnockStones.place(farm, 0, 7))
		if not _ask(guest, &"knock_start", [0, 7, 0]).ok or not farm.walkers_node.hands_busy(who):
			return "Guest never held the stone."
		guest.leave()
		if not _both(func() -> bool: return who not in _host_end.players):
			return "The host never saw the guest go."
		if farm.walkers_node.hands_busy(who) or who in farm.walkers_node.gathering:
			return "Leaving kept the turn or tapping pose."
		return "")

func _on_site(check: Callable) -> String:
	var out := CoopWalkers.out.duplicate(true)
	var settings := [MinigameSettings.mode(), GameSettings.sound_volume(), GameClock.paused, GameClock.elapsed_days]
	GameState.new_farm()
	GameState.set_world_seed(384)
	FarmBorders.open_ground(GameState.world_seed)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	CoopWalkers.stand(ME, ForageView._ground(KnockStones.place(GameState, 0, 7)))
	GameSettings.set_sound_volume(0)
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	var problem: String = await check.call()
	CoopWalkers.out.assign(out)
	MinigameSettings.set_mode(settings[0])
	GameSettings.set_sound_volume(settings[1])
	GameClock.paused = settings[2]
	GameClock.elapsed_days = settings[3]
	return problem

func test_dead_ticket_offers_only_close() -> String:
	return await _on_site(func() -> String:
		var page := _page()
		page._process(0.1)
		if not page._ticket or page._rows.is_empty():
			page.close()
			return "No live ticket to expire."
		GameState.knock_cancel(page._ticket, ME)
		for row: String in page._rows:
			page._tap(0)
			page._tap(row.find(row[0], 1))
			page._wedge.pressed.emit()
		var ended := page._hint.text == "That turn is over." and not page._wedge.visible and page._back.has_focus()
		page._back.pressed.emit()
		return "" if ended and page._closed else "The dead ticket can still be sent.")

func test_day_changes_with_page_open() -> String:
	return await _on_site(func() -> String:
		var blocked := RoverController.input_blocked
		var page := _page()
		page._process(0.1)
		if page._closed or not CoopWalkers.hands_busy(ME):
			page.close()
			return "The turn was not live before morning."
		GameClock.elapsed_days += 1
		page._process(0.1)
		var free := page._closed and not CoopWalkers.hands_busy(ME) and RoverController.input_blocked == blocked
		page.close()
		return "" if free else "Morning left the page open or hands busy.")

func test_ring_row_fits() -> String:
	return await _on_site(_ring_sizes)

func _ring_sizes() -> String:
	var root := GameState.get_tree().root
	var saved_size := root.content_scale_size
	var factor := root.content_scale_factor
	var problem := ""
	for window: Vector2i in [Vector2i(960, 540), Vector2i(640, 360)]:
		for scale: float in [1.0, 1.25, 1.5]:
			root.content_scale_size = window
			root.content_scale_factor = scale
			await root.get_tree().process_frame
			CoopWalkers.stand(ME, ForageView._ground(KnockStones.place(GameState, 0, 7)))
			var page := _page()
			page._process(0.1)
			if not page._ticket:
				problem = "No turn for the ring layout at %s, %s. %s" % [window, scale, page._hint.text]
				page.close()
				break
			for row: String in ["3301", "00123"]:
				page._rows.assign([row])
				page._next()
				for i: int in row.length():
					page._tap(i)
				for frame: int in 4:
					await root.get_tree().process_frame
				problem = _ring_room(page, row)
				if not problem.is_empty():
					problem += " at %s and %s." % [window, scale]
					break
			page.close()
			if not problem.is_empty():
				break
		if not problem.is_empty():
			break
	root.content_scale_size = saved_size
	root.content_scale_factor = factor
	return problem

func _ring_room(page: KnockUI, row: String) -> String:
	var art := page._picture.get_global_rect()
	if not page.get_rect().encloses(page._panel.get_global_rect()) or art.size.y < 50:
		return "The panel spills out or squeezes out the drawing"
	for i: int in row.length():
		var note := page._notes[i]
		var key := page._keys[i].get_global_rect()
		var ring := page._ring_rect(i)
		ring.position += key.position
		var label := note.get_global_rect()
		if not note.is_visible_in_tree() or note.text != KnockBar.RINGS[int(row[i])] or not label.has_area():
			return "Missing ring name"
		if not key.encloses(label) or not key.encloses(ring) or ring.end.x >= label.position.x:
			return "A ring or name runs into the next one"
		if maxf(ring.end.y, label.end.y) + 6 > art.position.y:
			return "The ring row touches the drawing"
	return ""

func test_column_between_ring_and_camera() -> String:
	var size := Vector3(BigScatter.RECIPES[&"basalt_block"][0]) * 0.5
	var mesh := BigScatter.stone_mesh(&"basalt_block", size, 0)
	var column := Vector2(2, 2)
	var pose := Transform3D(Basis.IDENTITY, ForageView._ground(column))
	var seen := false
	for side: Vector2 in [Vector2(3, 1), Vector2(1, 3), Vector2(3, 3)]:
		var at := column - side
		var top := ForageView._ground(at).y
		for surface: int in mesh.get_surface_count():
			for v: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var point := pose * v
				var footprint := Vector2(point.x, point.z)
				if footprint.distance_to(at) <= 1.1:
					return "The column itself reached the ring."
				if (footprint - Vector2.ONE * (point.y - top)).distance_to(at) < 0.8:
					seen = true
					if KnockStones.Clearance._rock_gap(at, column, size) >= 1.1:
						return "A column hid the ring."
		if KnockStones.Clearance._rock_gap(column + side, column, size) < 1.1:
			return "A column behind the ring moved it."
	return "" if seen else "No column vertex crossed the ring."

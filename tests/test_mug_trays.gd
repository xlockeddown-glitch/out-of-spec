extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
# Before the trays, one hash per seed of all twenty daily layouts and the three scatters.
const BEFORE := [4087616737, 1056366124, 1485503056, 3069760713, 2669597903, 3955021546, 188604129, 2265039248, 2658219854, 996020411, 3520866310, 3234771557, 1593316849, 2542208882, 1880229481, 645584114, 421281585, 759730939, 1522144896, 1413423759, 1208974562, 1211150588, 2679569950, 1703620631, 3787222074, 1922801030, 3826806634, 2772557346, 1565574637, 2615244670, 685810057, 2546075635, 3390944492, 3922666798, 1553277536, 2651363123, 2202352462, 2185898942, 301359406, 425880976]

func test_routes() -> String:
	var lanes: Array = []
	var spots: Array[Vector3] = []
	for id: String in RoverAutopilot.stop_ids():
		spots.append(RoverAutopilot.stop_position(id))
	for x: float in [14.9, 16.0, 17.0, 19.0, 21.0]:
		for z: float in [-3.0, -2.0, -1.0]:
			spots.append(Vector3(x, 0.05, z))
	for start: Vector3 in spots:
		for goal: Vector3 in spots:
			var here := start
			for hop: int in 12:
				var next := RoverAutopilot.waypoint(here, goal)
				var lane := [Vector2(here.x, here.z), Vector2(next.x, next.z)]
				if lane not in lanes and here != next: lanes.append(lane)
				if next.is_equal_approx(here): break
				here = next
	var walks: Array = []
	for id: String in NpcRounds.ids():
		var points := NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i].zone == "farm" and points[i-1].zone == "farm":
				walks.append([points[i].at, points[i-1].at])
	for row: Array in MugTrays.POINTS:
		for p: Vector2 in row:
			if DrawnPaths.on_drawn_path(p, 0.7) or BiomeData.on_road(p) or Terrain.water_depth_m(p, true) > 0 or p.distance_to(LandMeasure.AIRLOCK) <= 4:
				return "Bad ground at %s." % p
			for lane: Array in walks + lanes:
				if Geometry2D.get_closest_point_to_segment(p, lane[0], lane[1]).distance_to(p) < (1.4 if lane in walks else Terrain.ROVER_HALF_WIDTH_M + 0.7):
					return "Traffic at %s." % p
	return ""

func _layout(world: int, day: int) -> Array:
	return [Forage.layout(world, day), Forage.layout(world, day, true), OldShapes.sites(world, day),
		SurveyNails.spots(GameState, day), KnockStones.spots(world, day)]

func _scatter(world: int) -> Array:
	return [BigScatter.props(world), SurfaceScatter.props(world), MapFillNear.layout(world)]

func test_ground() -> String:
	GameState.new_farm()
	var counts := [Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO]
	var first: Array = []
	var problems: Array[String] = []
	for cold: bool in [false, true]:
		for world: int in range(39) + [384]:
			GameState.world_seed = world
			PathNetwork.reset()
			BigScatter.reset()
			MapFillNear.reset()
			FarmBorders.forget_layout()
			SurveyNails._spots_key = []
			SurveyNails._bands_key = []
			OldShapes._key = []
			KnockStones._key = []
			MugTrays._day = []
			Forage._sites.clear()
			var marks: Array = []
			if not cold:
				_layout(world, 0)
			var scatter := [] if cold else _scatter(world)
			for day: int in 20:
				var before := [] if cold else _layout(world, day)
				var positions: Array[Vector2] = []
				for slot: int in 4:
					var at := MugTrays.place(GameState, slot, day)
					positions.append(at)
					if at.is_finite() and Terrain.cell_at(at) not in SurveyNails.paths(GameState):
						return "Cannot reach %s." % at
					if not cold:
						counts[slot][0 if at == MugTrays.POINTS[slot][0] else (1 if at.is_finite() else 2)] += 1
				var after := _layout(world, day)
				if cold:
					if positions != first[mini(world, 39) * 20 + day]:
						return "Order moved a tray."
				elif before != after:
					return "A tray moved a find."
				else:
					first.append(positions)
				marks.append(hash(after))
			if not cold and scatter != _scatter(world):
				return "A tray moved scatter."
			marks.append(hash(_scatter(world)))
			if hash(marks) != BEFORE[mini(world, 39)]:
				problems.append("Old layout changed on %d, cold %s. Got %d." % [world, cold, hash(marks)])
				print(problems.back())
			print("Mugs through seed ", world, " cold ", cold, " main/spare/away ", counts)
	return "\n".join(problems)

func test_levels() -> String:
	for level: int in [1, 9, 10, 24, 25, 30]:
		for mode: int in MinigameSettings.Mode.values():
			var free := mode == MinigameSettings.Mode.RELAXED or (mode == MinigameSettings.Mode.STANDARD and level < 10)
			if MugCall.free_clue(level, mode) != free:
				return "Unexpected free clue at level %d." % level
	return ""

func test_cases() -> String:
	GameState.new_farm()
	var rows := DataManager.get_records(&"mug_cases")
	if rows.size() < 24:
		return "Missing cases."
	var lines := {}
	var callers := {}
	for row: Dictionary in rows:
		if not MugCall.valid(row):
			return "Ambiguous or incomplete case " + row.id
		var copy := row.duplicate(true)
		copy.mugs[1] = copy.mugs[0]
		if copy.has("sizes"):
			copy.sizes[1] = copy.sizes[0]
		if MugCall.valid(copy):
			return "Two identical mugs."
		copy = row.duplicate(true)
		var other := int(copy.calls[0].right) % copy.mugs.size()
		while copy.mugs[other] == copy.mugs[int(copy.calls[0].right) - 1]:
			other = (other + 1) % copy.mugs.size()
		copy.calls[0].right = other + 1
		if MugCall.valid(copy):
			return "Right mug did not fit."
		if row.has("sizes"):
			copy = row.duplicate(true)
			copy.calls[0].erase("size")
			if MugCall.valid(copy):
				return "A size case without size lines."
			copy = row.duplicate(true)
			copy.sizes.fill("normal")
			if MugCall.valid(copy):
				return "A size case where every mug is the same size."
		for person: Dictionary in row.calls:
			var name: String = person.caller
			if name not in NpcFigure.NAMES or GameState.npc_mood(name).is_empty():
				return "Unknown caller " + name
			if name in ["rill", "roz"]:
				CoopWalkers.stand(ME, ForageView._ground(ClaimCase.ROZ_AT if name == "roz" else DownstreamCase.RILL_AT))
			if GameState.npc_reach_problem(name, ME) != "":
				return "Cannot call on a new farm " + name
			callers[name] = true
			for line: String in person.answers.values() + person.get("size", {}).values() + [person.opening, person.high, person.wrong, person.thanks]:
				if line in lines or line.is_empty() or line.length() > 80 or (name == "lin" and "'" in line):
					return "Check line " + line
				lines[line] = true
			var at := int(person.right) - 1
			var right: Array = row.mugs[at]
			var possible: Array = range(row.mugs.size())
			for j: int in MugCall.ASK.size():
				var matches := possible.filter(func(m: int) -> bool: return row.mugs[m][j] == right[j])
				if j == 0 and matches.size() != 2:
					return "High opening should fit two."
				if row.rarity == "uncommon" and row.mugs.filter(func(m: Array) -> bool: return m[j] == right[j]).size() == 1:
					return "One clue gave it away."
				possible = matches
			if row.has("sizes"):
				# The four shape questions are not enough: only the size question settles it.
				if possible.size() < 2:
					return "Size did not matter in " + row.id
				var sizes_fit := false
				for held: int in row.mugs.size():
					var by := possible.filter(func(m: int) -> bool: return MugCall.compare(row, m, held) == MugCall.relation(row, person, held))
					sizes_fit = sizes_fit or by == [at]
					if not by.has(at):
						return "Size answer lost the right mug."
				if not sizes_fit:
					return "No mug in hand settles the size in " + row.id
				possible = possible.filter(func(m: int) -> bool: return row.sizes[m] == row.sizes[at])
			if possible != [at]:
				return "More or less than one answer."
	CoopWalkers.out.erase(ME)
	if callers.keys().size() != 5 or "ondine" not in callers:
		return "Missing caller."
	# Chet cannot ring on a new farm: he is not in NpcMoods.IDS (GameState.npc_reach_problem answers "Nobody to talk to.")
	# and ChetCase.AFTER keeps him off the line until two quests are done.
	if GameState.npc_reach_problem("chet", ME) == "":
		return "Chet can ring now: give him cases."
	for name: String in callers:
		var count := 0
		for row: Dictionary in rows:
			count += row.calls.filter(func(c: Dictionary) -> bool: return c.caller == name).size()
		if count < 4 or count > 6:
			return "%s rings %d times." % [name, count]
	var yesterday: Array = []
	var totals := [0, 0, 0, 0]
	for day: int in 2500:
		var today: Array = []
		for slot: int in 4:
			var row := MugCall.deal(384, day, slot)
			if row in today or row != MugCall.deal(384, day, slot):
				return "A repeated or changing case."
			today.append(row)
			totals[MugCall.TIERS.find(row.rarity)] += 1
		for row: Dictionary in today:
			if row in yesterday and rows.any(func(r: Dictionary) -> bool: return r.rarity == row.rarity and r not in yesterday and r not in today):
				return "Yesterday repeated too soon."
		yesterday = today
	for i: int in 4:
		if absf(totals[i] - 100 * Fishing.rarity_weight(MugCall.TIERS[i])) > 200:
			return "Wrong weights %s." % [totals]
	return ""

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var walkers: Node = farm.walkers_node
	walkers.farm = farm
	var at := MugTrays.place(farm, 0, 3)
	walkers.stand(ME, ForageView._ground(at + Vector2.RIGHT * 10))
	if farm.mug_start(0, 3, 0).ok:
		return "Too far."
	walkers.stand(ME, ForageView._ground(at))
	walkers.riding[ME] = "rover_1"
	if farm.mug_start(0, 3, 0).ok:
		return "In a rover."
	walkers.riding.clear()
	if farm.mug_start(4, 3, 0).ok or farm.mug_start(0, 2, 0).ok or farm.mug_start(0, 3, -1).ok:
		return "Bad start."
	var a := farm.mug_start(0, 3, 0, ME, -17)
	if not a.ok or a != farm.mug_start(0, 3, 3, ME, -18) or farm.mug_start(1, 3, 0).ok or not walkers.hands_busy(ME):
		return "Bad repeat."
	# Asking again near the end of the wait gives a fresh three minutes, as the stones do.
	farm._mug_turns[ME].until = Time.get_ticks_msec() + 500
	farm.mug_start(0, 3, 0, ME, -18)
	if farm._mug_turns[ME].until < Time.get_ticks_msec() + MugCall.WAIT * 1000 - 5000:
		return "Repeated start kept the old deadline."
	farm.mug_cancel(-17)
	var picks := MugCall.picks(MugCall.deal(384, 3, 0), 0)
	if ME not in farm._mug_turns or farm.mug_finish(a.ticket, picks).ok or farm.fish_bite("farm_tank").ok:
		return "Late cancel, early finish or hands free."
	farm.mug_cancel(-18)
	var b := farm.mug_start(0, 3, 0)
	farm.mug_cancel(a.ticket)
	if b.ticket == a.ticket or farm._mug_turns[ME].from <= Time.get_ticks_msec():
		return "No fresh turn."
	farm._mug_turns[ME].from = 0
	if farm.mug_finish(a.ticket, picks).ok or farm.mug_finish(b.ticket, 0).ok or ME not in farm._mug_turns:
		return "Wrong picks lost the turn."
	farm._mug_turns[ME].until = 0
	farm.prune_shapes()
	if walkers.hands_busy(ME):
		return "Timed out holding a mug."
	# Keep a real stone ticket within reach while testing the common hands check.
	var rock := KnockStones.place(farm, 0, 3)
	walkers.stand(ME, ForageView._ground(rock))
	var stone := farm.knock_start(0, 3, 0)
	farm._knocking[ME].at = at
	walkers.stand(ME, ForageView._ground(at))
	if farm.mug_start(0, 3, 0).ok:
		return "Mug during a stone."
	farm.knock_cancel(stone.ticket)
	var off := farm.mug_start(0, 3, 3)
	var answer := farm.mug_finish(off.ticket, 0)
	var xp := farm.skill_xp("relationships", ME)
	if not answer.ok or answer != farm.mug_finish(off.ticket, 0) or xp == 0 or xp != farm.skill_xp("relationships", ME):
		return "Repeated finish changed XP or answer."
	if farm.mug_start(0, 3, 0).ok:
		return "Same tray twice."
	var next := MugTrays.place(farm, 1, 3)
	walkers.stand(ME, ForageView._ground(next))
	if not farm.mug_start(1, 3, 0).ok:
		return "Second tray blocked."
	GameClock.elapsed_days += 1
	farm.prune_shapes()
	if walkers.hands_busy(ME):
		return "Yesterday's call stayed."
	var cell := Terrain.cell_at(at)
	farm.dug[cell + Vector2i.RIGHT] = 1
	if MugTrays.place(farm, 0, 3) != at:
		return "Neighbor moved a tray."
	farm.dug[cell] = 1
	var spare := MugTrays.place(farm, 0, 3)
	if spare != MugTrays.POINTS[0][1]:
		return "No spare."
	cell = Terrain.cell_at(spare)
	farm.plantings[Vector3i(cell.x, 0, cell.y)] = {}
	var last := MugTrays.place(farm, 0, 3)
	if last != MugTrays.POINTS[0][2]:
		return "No second spare."
	farm.structures[Terrain.cell_at(last)] = {"kind": "shed", "rot": 0}
	return "Covered a build." if MugTrays.place(farm, 0, 3).is_finite() else ""

class Lossy extends "res://scripts/autoload/CoopSession.gd":
	var drop := -1
	func _send(to: int, message: Array) -> bool:
		if message[0] == drop:
			drop = -1
			return true
		return super(to, message)

func _new_session() -> Node:
	return Lossy.new()

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := MugTrays.place(farm, 0, 7)
	_walk(who, at + Vector2.RIGHT * 12)
	if _ask(guest, &"mug_start", [0, 7, 0, -14]).ok:
		return "Guest called from far away."
	for id: String in [ME, who]:
		_walk(id, at)
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"mug_start", [0, 7, 0, -14]).ok or who not in farm._mug_turns:
		return "Start answer did not drop."
	var held: Dictionary = farm._mug_turns[who]
	var turn: Dictionary = _ask(guest, &"mug_start", [0, 7, 0, -14])
	if not turn.ok or turn.ticket != held.ticket:
		return "Start did not resume."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen: Array = []
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, _piece: String, phase: String, _mode: int) -> void:
		if room == "mug":
			seen.append([id, phase]))
	watcher.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm() and seen.has([who, "pick"])):
		return "Late join missed the call."
	var args := [turn.ticket, held.picks]
	held.from = 0
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"mug_finish", args).ok or who not in farm._mug_turns:
		return "Lost request opened the tray."
	var host := farm.mug_start(0, 7, 3)
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"mug_finish", args).ok or who in farm._mug_turns:
		return "Lost answer did not pay."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("relationships", who)
	if not _ask(guest, &"mug_finish", args).ok or xp == 0 or xp != farm.skill_xp("relationships", who):
		return "Replay paid twice."
	if not host.ok or not farm.mug_finish(host.ticket, 0).ok or farm.skill_xp("relationships", ME) != xp:
		return "Wrong returns or XP."
	if not _both(func() -> bool: return seen.has([ME, "cheer"]) and seen.has([who, "cheer"])):
		return "Missing results %s." % [seen]
	var second := MugTrays.place(farm, 1, 7)
	_walk(who, second)
	if not farm.mug_start(1, 7, 0, who).ok or farm.mug_finish(turn.ticket, held.picks, who).ok:
		return "Another ticket reused the old answer."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or farm.walkers_node.hands_busy(who):
		return "Guest left with a mug."
	return ""

func test_pair_replay() -> String:
	return _play(_pair)

func _pair(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day := 7
	while day < 500 and MugCall.deal(384, day, 0).rarity != "rare":
		day += 1
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
	_days[guest] = GameClock.elapsed_days
	_walk(who, MugTrays.place(farm, 0, day))
	var turn: Dictionary = _ask(guest, &"mug_start", [0, day, 0, -16])
	if not turn.ok:
		return "Guest could not take the second call."
	var held: Dictionary = farm._mug_turns[who]
	held.from = 0
	var first := int(held.picks / 10.0)
	for i: int in 2:
		if _ask(guest, &"mug_finish", [turn.ticket, first]).ok or who not in farm._mug_turns or farm.skill_xp("relationships", who):
			return "Guest returned half a pair."
	return "" if _ask(guest, &"mug_finish", [turn.ticket, held.picks]).ok else "Pair refused."

func test_save() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 1]}}
	GameState.mug_trays = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.mug_trays != book:
		return "Lost returns."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys()):
		return "Too many players."
	for bad: Variant in [null, [], 0, {"day": -1, "done": {}}, {"day": 0.0, "done": {}}, {"day": 1, "done": [], "extra": 0},
			{"day": 0, "done": {}, "extra": 1}, {"day": day, "done": []}, {"day": day, "done": {"nobody": [1]}},
			{"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [-1]}},
			{"day": day, "done": {ME: [4]}}, {"day": day, "done": {ME: [1, 1]}}]:
		data.mug_trays = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.mug_trays = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.mug_trays.done.is_empty():
		return "Tomorrow counted today."
	data.erase("mug_trays")
	if GameState.farm_from_dict(data) != "" or not GameState.mug_trays.is_empty():
		return "Old save."
	GameState.mug_trays = book
	GameState.guest_ids["key"] = "player_2"
	GameState.mug_trays.done["player_2"] = [1]
	var signals: Array = []
	GameState.mug_trays_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in GameState.mug_trays.done:
		return "Forgotten friend kept a mug."
	GameState.new_farm()
	return "" if GameState.mug_trays.is_empty() else "Mugs carried across farms."

func test_panel() -> String:
	var root := GameState.get_tree().root
	var old_size := root.content_scale_size
	var factor := root.content_scale_factor
	var old := [MinigameSettings.mode(), GameSettings.reduced_effects(), GameSettings.text_size(), GameSettings.sound_volume()]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.set_world_seed(384)
	FarmBorders.open_ground(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	await root.get_tree().process_frame
	var problem := ""
	for mode: int in [1, 2, 3, 0]:
		MinigameSettings.set_mode(mode)
		GameSettings.set_reduced_effects(mode == 0)
		var day := 0
		while day < 500 and MugCall.deal(384, day, 0).rarity != ["legendary", "common", "uncommon", "rare"][mode]:
			day += 1
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		CoopWalkers.stand(ME, ForageView._ground(MugTrays.place(GameState, 0, day)))
		var page := MugUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, day)
		for frame: int in 4:
			await root.get_tree().process_frame
		problem = await _buttons(page, mode)
		page.close()
		if problem != "":
			break
	CoopWalkers.out.assign(out)
	root.content_scale_size = old_size
	root.content_scale_factor = factor
	MinigameSettings.set_mode(old[0])
	GameSettings.set_reduced_effects(old[1])
	GameSettings.set_text_size(old[2])
	GameSettings.set_sound_volume(old[3])
	return problem

func _press(key: Button, kind: String) -> void:
	for down: bool in [true, false]:
		var event: InputEvent
		if kind == "mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.position = key.get_global_rect().get_center()
			mouse.global_position = mouse.position
			mouse.pressed = down
			event = mouse
		elif kind == "pad":
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_A
			pad.pressed = down
			event = pad
		else:
			var enter := InputEventKey.new()
			enter.keycode = KEY_ENTER
			enter.pressed = down
			event = enter
		key.get_viewport().push_input(event, true)

func _buttons(page: MugUI, mode: int) -> String:
	if not page._ticket or not page.get_rect().encloses(page._panel.get_global_rect()):
		return "No call or oversize %s in %s. %s" % [page._panel.get_global_rect(), page.size, page._hint.text]
	if page._picture.cups.size() != page._row.mugs.size():
		return "Missing mug."
	var before := page._hint.text
	_press(page._give, "key")
	if page._hint.text != before or page._thanks:
		return "Held opening press acted."
	page._process(0.1)
	if mode == 3:
		_press(page._give, "key")
		return "" if page._thanks and page._picks == 0 else "Off needed a puzzle."
	if page._heard.size() != int(mode != 2):
		return "Wrong first clue."
	GameState._mug_turns[ME].from = 0
	for i: int in page._row.calls.size():
		if not page._questions[0].has_focus():
			return "No safe question."
		_press(page._questions[0], "pad")
		if 0 not in page._heard or page._hint.text != page._answer(0):
			return "Pad missed the question."
		var right := int(page._caller.right) - 1
		var wrong := (right + 1) % page._keys.size()
		if i:
			var gone := int(page._row.calls[0].right) - 1
			if page._picture.cups[gone].visible or page._keys[gone].focus_mode != Control.FOCUS_NONE:
				return "First mug was still available."
			if wrong == gone:
				wrong = (wrong + 1) % page._keys.size()
		_press(page._keys[wrong], "mouse")
		_press(page._give, "mouse")
		if page._chosen != wrong or page._hint.text != page._caller.wrong or page._heard.size() != 2:
			return "Mouse missed the mug or wrong answer lost a clue."
		_press(page._keys[right], "mouse")
		_press(page._turn, "mouse")
		if right not in page._picture.flipped or (mode == 0 and not page._picture.spilled):
			return "Missed the base or the little mug."
		_press(page._give, "mouse")
		if not page._thanks or page._hint.text != page._caller.thanks or page._sound.playing:
			return "No quiet thanks. " + page._hint.text
		if page._pending:
			if GameState.mug_finish(page._ticket, right + 1, ME).ok or ME not in GameState._mug_turns:
				return "Partial answer paid."
			_press(page._give, "key")
			for frame: int in 4:
				await page.get_tree().process_frame
	return "" if not page._pending and page._back.has_focus() else "Call stayed open."

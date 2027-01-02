extends "res://tests/coop_farm.gd"

const SandGame := preload("res://scripts/ui/sand_game.gd")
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


## The camera looks toward -x and -z, so a boulder hides what stands that way from it.
func test_no_boulder_hides_the_usual_stands() -> String:
	const HIDES_M := 6.0
	const STAND_M := 0.7
	var away := Vector2(-1, -1).normalized()
	for row: Array in MugTrays.POINTS:
		for rock: Vector4 in FarmBoulders.ROCKS.values():
			var gap: Vector2 = row[0] - Vector2(rock.x, rock.y)
			var along: float = gap.dot(away)
			if along > 0.0 and along < HIDES_M and absf(gap.cross(away)) < rock.z + STAND_M:
				return "The boulder at %s hides the mug stand at %s." % [Vector2(rock.x, rock.y), row[0]]
	return ""

func _layout(world: int, day: int) -> Array:
	return [Forage.layout(world, day), Forage.layout(world, day, true), OldShapes.sites(world, day),
		SurveyNails.spots(GameState, day), KnockStones.spots(world, day)]

func _scatter(world: int) -> Array:
	return [BigScatter.props(world), SurfaceScatter.props(world), MapFillNear.dealt_layout(world)]

func test_ground() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_ground_before_circus)


func _ground_before_circus() -> String:
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var counts := [Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO]
	var first: Array = []
	# The gate sweeps three farms. After moving a tray or changing any daily layout, run with MUG_FULL_SWEEP=1.
	var worlds: Array = range(39) + [384] if OS.get_environment("MUG_FULL_SWEEP") == "1" else [0, 1, 384]
	var problems: Array[String] = []
	for cold: bool in [false, true]:
		for world: int in worlds:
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
					if positions != first[worlds.find(world) * 20 + day]:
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

# Measure the very meshes the farm and the picture draw: every size answer has to agree with
# them for every mug in hand, and no mug may touch its neighbour or pass the picture's edge.
func _drawn(rows: Array) -> String:
	var holder := Node3D.new()
	var result := ""
	for row: Dictionary in rows:
		var n: int = row.mugs.size()
		var boxes: Array[AABB] = []
		var tall: Array[float] = []
		for i: int in n:
			var cup := MugTraysView.make(holder, row, i)
			boxes.append(cup.mesh.get_aabb())
			tall.append(cup.mesh.get_aabb().size.y * cup.scale.y)
			holder.remove_child(cup)
			cup.free()
		var at := MugCall.spots(row)
		for i: int in n:
			if absf(tall[i] - MugCall.drawn(row, i)) > 0.02:
				result = "%s mug %d is drawn %.3f high, not %.3f." % [row.id, i, tall[i], MugCall.drawn(row, i)]
			var grow := MugCall.scale_of(row, i)
			var left := -boxes[i].position.x * grow
			var right := (boxes[i].position.x + boxes[i].size.x) * grow
			if absf(MugCall.reach(row, i).x - left) > 0.01 or absf(MugCall.reach(row, i).y - right) > 0.01:
				result = "%s mug %d reaches %.3f and %.3f, not %s." % [row.id, i, left, right, MugCall.reach(row, i)]
			if at[i] - left < -MugCall.CELL * n - MugCall.EDGE_SLACK or at[i] + right > MugCall.CELL * n + MugCall.EDGE_SLACK:
				result = "%s mug %d passes the edge of the picture." % [row.id, i]
			if i + 1 < n:
				var next_left := -boxes[i + 1].position.x * MugCall.scale_of(row, i + 1)
				if at[i] + right >= at[i + 1] - next_left:
					result = "%s mugs %d and %d overlap." % [row.id, i, i + 1]
			if row.has("sizes"):
				for held: int in n:
					var gap := tall[i] - tall[held]
					var seen := "same" if absf(gap) < MugCall.NEAR else ("less" if gap < 0 else "more")
					if MugCall.compare(row, i, held) != seen:
						result = "%s: mug %d against mug %d is %s but looks %s." % [row.id, i, held, MugCall.compare(row, i, held), seen]
					if held != i and absf(gap) > 0.015 and absf(gap) < MugCall.NEAR + 0.01:
						result = "%s: mugs %d and %d are neither clearly alike nor clearly apart." % [row.id, i, held]
		if result != "":
			break
	holder.free()
	return result

func test_cases() -> String:
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var rows := DataManager.get_records(&"mug_cases")
	if rows.size() < 24:
		return "Missing cases."
	var lines := {}
	var callers := {}
	var drawn_problem := _drawn(rows)
	if drawn_problem != "":
		return drawn_problem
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
		var other: int = int(copy.calls[0].right) % copy.mugs.size()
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
				possible = possible.filter(func(m: int) -> bool: return MugCall.compare(row, m, at) == "same")
			if possible != [at]:
				return "More or less than one answer."
	CoopWalkers.out.erase(ME)
	if callers.keys().size() != 4:
		return "Missing caller."
	# Chet and Ondine cannot ring on a new farm: Chet is not in NpcMoods.IDS (GameState.npc_reach_problem
	# answers "Nobody to talk to.") and Ondine waits on SecondCase.open (second_case.gd talk_problem "not_asked").
	for name: String in ["chet", "ondine"]:
		if GameState.npc_reach_problem(name, ME) == "":
			return "%s can ring on day 1 now: give them cases." % name
	for name: String in callers:
		var count := 0
		for row: Dictionary in rows:
			count += row.calls.filter(func(c: Dictionary) -> bool: return c.caller == name).size()
		if count < 4 or count > 8:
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

func test_a_finished_bite_leaves_the_hands_free() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_after_a_bite)

func _after_a_bite(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var walkers: Node = farm.walkers_node
	walkers.farm = farm
	walkers.stand(ME, ForageView._ground(MugTrays.place(farm, 0, 3)))
	# What a bite leaves behind once the line is in.
	farm._angling[ME] = {"spot": "farm_tank", "streak": 0}
	farm._fish_bites[ME] = {}
	if farm.mug_start(0, 3, 0).ok:
		return "A live bite must still hold the hands."
	farm.fish_cancel(ME)
	return "" if farm.mug_start(0, 3, 0).ok else "A past bite still holds the hands."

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
	# The deadline is a wall clock. Compare it to the ask, not to a later tick: a stall
	# under load used to look like the old deadline had been kept.
	var short_until: int = Time.get_ticks_msec() + 500
	farm._mug_turns[ME].until = short_until
	var asked: int = Time.get_ticks_msec()
	farm.mug_start(0, 3, 0, ME, -18)
	if int(farm._mug_turns[ME].until) < asked + MugCall.WAIT * 1000 - 5000:
		return "Repeated start kept the old deadline."
	farm.mug_cancel(-17)
	var picks := MugCall.picks(MugCall.deal(384, 3, 0), 0)
	if ME not in farm._mug_turns or farm.mug_finish(a.ticket, picks).ok or farm.fish_bite("farm_tank").ok:
		return "Late cancel, early finish or hands free."
	farm.mug_cancel(-18)
	var started: int = Time.get_ticks_msec()
	var b := farm.mug_start(0, 3, 0)
	farm.mug_cancel(a.ticket)
	if b.ticket == a.ticket or int(farm._mug_turns[ME].from) <= started:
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
	GameState.gem_state.erase(ShownFirst.KEY)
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
	GameState.gem_state.erase(ShownFirst.KEY)
	return "" if GameState.mug_trays.is_empty() else "Mugs carried across farms."

# A button may act on release. The press must never reach the farm behind it.
func test_minigame_buttons_keep_the_press() -> String:
	var root := GameState.get_tree().root
	for script: GDScript in [MugUI, TamingUI, FishingUI, SnowPage, CrockeryUI, SandGame]:
		var page: Node = script.new()
		if page is FishingUI:
			page._log_mode = true
		if page is MugUI:
			page._rest = false
		root.add_child(page)
		if page is GatherPanel or page is TamingUI:
			(page.find_children("*", "Button", true, false)[0] as Button).grab_focus()
		elif page is SandGame:
			page.open()
		var problem := ""
		if not root.gui_get_focus_owner() is Button or not page.is_ancestor_of(root.gui_get_focus_owner()):
			problem = "No button in focus."
		else:
			for code: Key in [KEY_E, KEY_SPACE]:
				var press := InputEventKey.new()
				press.keycode = code
				press.physical_keycode = code
				press.pressed = true
				root.push_input(press)
				if not root.is_input_handled():
					problem = "The farm heard %s." % press.as_text()
					break
		page.free()
		if problem != "":
			return "%s: %s" % [script.resource_path, problem]
	return ""

func test_panel() -> String:
	var root := GameState.get_tree().root
	var old_size := root.content_scale_size
	var factor := root.content_scale_factor
	var old := [MinigameSettings.mode(), GameSettings.reduced_effects(), GameSettings.text_size(), GameSettings.sound_volume()]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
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
		if page._row.calls.size() != 2 or page._title.text != NpcFigure.NAMES[page._caller.caller]:
			return "A skipped pair still had a call number."
		return "" if page._thanks and page._picks == 0 else "Off needed a puzzle."
	if page._heard.size() != int(mode != 2):
		return "Wrong first clue."
	GameState._mug_turns[ME].from = Time.get_ticks_msec() + 4000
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
		if i + 1 == page._row.calls.size():
			if not page._waiting or page._give.visible:
				return "A quick right answer asked for another try."
			GameState._mug_turns[ME].from = 0
			page._process(4.1)
		if not page._thanks or not page._hint.text.begins_with(page._caller.thanks) or page._sound.playing:
			return "No quiet thanks. " + page._hint.text
		if page._pending:
			if GameState.mug_finish(page._ticket, right + 1, ME).ok or ME not in GameState._mug_turns:
				return "Partial answer paid."
			_press(page._give, "key")
			for frame: int in 4:
				await page.get_tree().process_frame
	return "" if not page._pending and page._back.has_focus() else "Call stayed open."

# The page against a stand-in host that can hold or lose its replies.
func test_page_replies() -> String:
	var root := GameState.get_tree().root
	var old_size := root.content_scale_size
	var factor := root.content_scale_factor
	var old := [MinigameSettings.mode(), GameSettings.reduced_effects(), GameSettings.text_size(), GameSettings.sound_volume()]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	FarmBorders.open_ground(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	CoopWalkers.stand(ME, ForageView._ground(MugTrays.place(GameState, 0, 7)))
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	var host := {"id": "control", "mode": 1, "hold_start": false, "hold_finish": false, "lost": false, "sent": []}
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args])
		if action == &"mug_start":
			while host.hold_start:
				await root.get_tree().process_frame
			return {"ok": true, "ticket": 77, "mode": host.mode, "level": 1, "id": host.id}
		if action == &"mug_finish":
			while host.hold_finish:
				await root.get_tree().process_frame
			return null if host.lost else {"ok": true}
		return {"ok": true}
	await root.get_tree().process_frame
	var problem := await _replies(root, host)
	host.hold_start = false
	host.hold_finish = false
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	CoopWalkers.out.assign(out)
	root.content_scale_size = old_size
	root.content_scale_factor = factor
	MinigameSettings.set_mode(old[0])
	GameSettings.set_reduced_effects(old[1])
	GameSettings.set_text_size(old[2])
	GameSettings.set_sound_volume(old[3])
	return problem

func _open(root: Window, host: Dictionary, mode: int) -> MugUI:
	host.mode = mode
	MinigameSettings.set_mode(mode)
	GameSettings.set_reduced_effects(mode == 0)
	var page := MugUI.new()
	root.add_child(page)
	page.set_process(false)
	page.start(0, 7)
	for frame: int in 4:
		await root.get_tree().process_frame
	page._process(0.1)
	return page

func _sent(host: Dictionary, action: StringName) -> Array:
	return host.sent.filter(func(s: Array) -> bool: return s[0] == action)

func _key(root: Window, event: InputEvent) -> void:
	event.pressed = true
	root.push_input(event, true)
	var up: InputEvent = event.duplicate()
	up.pressed = false
	root.push_input(up, true)

func _replies(root: Window, host: Dictionary) -> String:
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	# Esc and Close while the opening reply is still out.
	for how: String in ["esc", "close"]:
		host.sent.clear()
		host.hold_start = true
		var page := await _open(root, host, 1)
		if not page._pending or not page._waiting:
			return "Opening reply was not pending."
		if how == "esc":
			_key(root, cancel)
		else:
			_press(page._back, "mouse")
		if not page._closed or _sent(host, &"mug_cancel").size() != 1:
			return "%s did not close and cancel the opening." % how
		host.hold_start = false
		await root.get_tree().process_frame
	# Esc and Close while the hand-back reply is still out.
	for how: String in ["esc", "close"]:
		host.sent.clear()
		host.hold_finish = true
		var page := await _open(root, host, 1)
		var right := int(page._caller.right) - 1
		_press(page._keys[right], "mouse")
		_press(page._give, "mouse")
		if not page._waiting or _sent(host, &"mug_finish").size() != 1:
			return "Hand-back was not sent."
		if how == "esc":
			_key(root, cancel)
		else:
			_press(page._back, "mouse")
		var cancels := _sent(host, &"mug_cancel")
		if not page._closed or cancels.size() != 1 or cancels[0][1] != [77]:
			return "%s did not close and cancel the hand-back: %s" % [how, cancels]
		host.hold_finish = false
		await root.get_tree().process_frame
	# A lost hand-back reply: the page asks again with the same pick and ticket.
	host.sent.clear()
	host.lost = true
	var page := await _open(root, host, 1)
	var right := int(page._caller.right) - 1
	_press(page._keys[right], "mouse")
	_press(page._give, "mouse")
	for frame: int in 3:
		await root.get_tree().process_frame
	if not page._lost or page._give.text != "Ask again" or not page._give.visible or not page._give.has_focus():
		return "Lost reply gave no way to ask again: %s" % page._hint.text
	if page._thanks or page._picks != right + 1:
		return "Lost reply dropped the pick."
	host.lost = false
	_press(page._give, "mouse")
	for frame: int in 3:
		await root.get_tree().process_frame
	var finishes := _sent(host, &"mug_finish")
	if finishes.size() != 2 or finishes[0][1] != finishes[1][1] or finishes[1][1] != [77, right + 1]:
		return "Retry changed the answer: %s" % [finishes]
	if not page._thanks or not page._hint.text.begins_with(page._caller.thanks) or page._lost:
		return "Retry was not thanked."
	page.close()
	# Mug choice by keys and by pad.
	var choose := await _open(root, host, 1)
	choose._keys[0].grab_focus()
	var moves := [[KEY_RIGHT, 1], [KEY_RIGHT, 2], [KEY_LEFT, 1], ["pad", 2, JOY_BUTTON_DPAD_RIGHT], ["pad", 1, JOY_BUTTON_DPAD_LEFT]]
	for move: Array in moves:
		var event: InputEvent
		if move[0] is String:
			event = InputEventJoypadButton.new()
			event.button_index = move[2]
		else:
			event = InputEventKey.new()
			event.keycode = move[0]
		_key(root, event)
		if choose._chosen != move[1] or not choose._keys[move[1]].has_focus():
			return "Mug choice by %s landed on %d, not %d." % [move[0], choose._chosen, move[1]]
	choose.close()
	# The size question: five buttons that fit, and an answer that depends on the mug in hand.
	for combo: Array in [["control", 1], ["control", 0], ["hat", 1], ["kettle", 1], ["shelf", 1], ["shelf", 0]]:
		var id: String = combo[0]
		var mode: int = combo[1]
		host.id = id
		var size_page := await _open(root, host, mode)
		var row: Dictionary = size_page._row
		if not row.has("sizes") or size_page._questions.size() != MugCall.ASK.size() + 1:
			return "No size question."
		if not size_page.get_rect().encloses(size_page._panel.get_global_rect()):
			return "Panel %s passes the page %s with %s." % [size_page._panel.get_global_rect(), size_page.size, id]
		for q: Button in size_page._questions:
			if not size_page._panel.get_global_rect().encloses(q.get_global_rect()) or q.size.x < 40:
				return "Question %s does not fit at large text." % q.text
		var sizes_shown: Array = size_page._picture.cups.map(func(c: Node3D) -> float: return (c.get_child(0) as Node3D).scale.x)
		if sizes_shown.count(sizes_shown[0]) == sizes_shown.size():
			return "Mugs look the same size."
		var seen := {}
		for held: int in size_page._keys.size():
			_press(size_page._keys[held], "mouse")
			_press(size_page._questions[MugCall.ASK.size()], "mouse")
			var rel := MugCall.relation(row, size_page._caller, held)
			if size_page._size_held != held or size_page._size_rel != rel or size_page._hint.text != size_page._caller["size"][rel] or not is_instance_valid(size_page._size_icon):
				return "Size answer wrong for mug %d: %s" % [held, size_page._hint.text]
			seen[rel] = true
		if seen.size() < 2:
			return "The size answer never changed."
		size_page.close()
	return ""

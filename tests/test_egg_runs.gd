extends "res://tests/coop_farm.gd"

signal finish_answer(reply: Dictionary)

const FirstMug := preload("res://tests/helpers/first_mug.gd")
const ME := GameState.HOST_PLAYER_ID
# Before the nests, including trays, one hash per seed of all twenty daily layouts and the three scatters.
# One hash per world seed (the last is 384), each on that seed's own hill rocks (slice 1104).
const BEFORE := [3560977745, 1063114555, 2166642269, 2540021945, 1686343239, 3308054501, 3704203091, 3276841622, 2525399905, 4214873866, 3785643250, 1078204810, 3082525845, 4176704902, 2857370889, 4260765540, 3505524096, 730169010, 560954263, 2383490006, 316811606, 680165394, 2987415123, 1651692839, 3775044262, 3284435034, 3524678984, 4279314438, 1533707938, 2305942050, 1932843495, 2975497153, 3151951745, 4192735088, 4066414065, 1937902864, 2282968401, 1616187850, 746617938, 1454659550]

func _routes() -> Dictionary:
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
	return {"lanes": lanes, "walks": walks}

func _traffic(p: Vector2, routes: Dictionary, radius: float) -> bool:
	for leg: Array in routes.walks:
		if Geometry2D.get_closest_point_to_segment(p, leg[0], leg[1]).distance_to(p) < 3.0:
			return true
	for lane: Array in routes.lanes:
		if Geometry2D.get_closest_point_to_segment(p, lane[0], lane[1]).distance_to(p) < Terrain.ROVER_HALF_WIDTH_M + radius:
			return true
	return false

func test_routes() -> String:
	var routes := _routes()
	for row: Array in EggRuns.POINTS:
		for p: Vector2 in row:
			if DrawnPaths.on_drawn_path(p, 0.9) or BiomeData.on_road(p) or Terrain.water_depth_m(p, true) > 0 or p.distance_to(LandMeasure.AIRLOCK) <= 4:
				return "Bad ground at %s." % p
			for taken: Array in MugTrays.POINTS + [[HonestyTin.AT, Fishing.BENCH]]:
				for q: Vector2 in taken:
					if q.distance_to(p) < 3:
						return "Too close to another stop at %s." % p
			if _traffic(p, routes, 0.9):
				return "Traffic at %s." % p
	return ""

func _layout(world: int, day: int) -> Array:
	return [Forage.layout(world, day), Forage.layout(world, day, true)] + _stops(world, day)

# The older stops of a day, without the forage finds. The mug stand by the lab's door moved with the door (slice 1239)
# and the next one out from behind a boulder (slice 1262), so their first places are counted: nothing else may have moved.
func _stops(world: int, day: int) -> Array:
	return [OldShapes.sites(world, day), SurveyNails.spots(GameState, day), KnockStones.spots(world, day),
		range(4).map(func(i: int) -> Vector2: return FirstMug.place(world, day, i) if i < 2 else MugTrays.place(GameState, i, day))]

func _scatter(world: int) -> Array:
	return [BigScatter.props(world), SurfaceScatter.props(world), MapFillNear.dealt_layout(world)]

func test_00_ground() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_ground_before_circus)


func _ground_before_circus() -> String:
	# The route sweep takes fixed scene colliders from its first farm. Use seed zero as the original sweep did.
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var counts := [Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO]
	var first := {}
	# Every seed takes 13 minutes, so the gate sweeps one with the main points, one with a spare and the far seed.
	# After moving a nest or changing any daily layout, run with EGG_FULL_SWEEP=1.
	var worlds: Array = range(39) + [384] if OS.get_environment("EGG_FULL_SWEEP") == "1" else [0, 1, 384]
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
				var positions: Array[Vector2] = [Vector2.INF, Vector2.INF, Vector2.INF]
				for slot: int in ([2, 1, 0] if cold else [0, 1, 2]):
					var at := EggRuns.place(GameState, slot, day)
					positions[slot] = at
					if at.is_finite() and Terrain.cell_at(at) not in SurveyNails.paths(GameState):
						return "Cannot reach %s." % at
					if not cold:
						counts[slot][0 if at == EggRuns.POINTS[slot][0] else (1 if at.is_finite() else 2)] += 1
				var after := _layout(world, day)
				if cold:
					if positions != first[[world, day]]:
						return "Order moved a nest."
				elif before != after:
					return "A nest moved a find."
				else:
					first[[world, day]] = positions
				marks.append(hash(after))
			if not cold and scatter != _scatter(world):
				return "A nest moved scatter."
			marks.append(hash(_scatter(world)))
			if hash(marks) != BEFORE[mini(world, 39)]:
				problems.append("Old layout changed on %d, cold %s. Got %d." % [world, cold, hash(marks)])
				print(problems.back())
			print("Nests through seed ", world, " cold ", cold, " main/spare/away ", counts)
	var used: Vector3i = counts[0] + counts[1] + counts[2]
	if used.x == 0 or used.y == 0:
		problems.append("These worlds must use both main and spare points. Got %s." % used)
	return "\n".join(problems)

func _answer(row: Dictionary) -> int:
	var picks := 0
	for lane: Dictionary in row.lanes:
		picks = picks * 10 + lane.low
	return picks

func test_a_finished_bite_leaves_the_hands_free() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_after_a_bite)

func _after_a_bite(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var walkers: Node = farm.walkers_node
	walkers.farm = farm
	walkers.stand(ME, ForageView._ground(EggRuns.place(farm, 0, 3)))
	# What a bite leaves behind once the line is in.
	farm._angling[ME] = {"spot": "farm_tank", "streak": 0}
	farm._fish_bites[ME] = {}
	if farm.egg_start(0, 3, 0).ok:
		return "A live bite must still hold the hands."
	farm.fish_cancel(ME)
	return "" if farm.egg_start(0, 3, 0).ok else "A past bite still holds the hands."

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var walkers: Node = farm.walkers_node
	walkers.farm = farm
	var at := EggRuns.place(farm, 0, 3)
	walkers.stand(ME, ForageView._ground(at + Vector2.RIGHT * 10))
	if farm.egg_start(0, 3, 0).ok:
		return "Too far."
	walkers.stand(ME, ForageView._ground(at))
	walkers.riding[ME] = "rover_1"
	if farm.egg_start(0, 3, 0).ok:
		return "In a rover."
	walkers.riding.clear()
	if farm.egg_start(3, 3, 0).ok or farm.egg_start(0, 2, 0).ok or farm.egg_start(0, 3, -1).ok:
		return "Bad start."
	var a := farm.egg_start(0, 3, 0, ME, -17)
	if not a.ok or a != farm.egg_start(0, 3, 3, ME, -18) or farm.egg_start(1, 3, 0).ok or not walkers.hands_busy(ME):
		return "Bad repeat."
	# Asking again near the end of the wait gives a fresh three minutes, as the stones do.
	farm._egg_turns[ME].until = Time.get_ticks_msec() + 500
	farm.egg_start(0, 3, 0, ME, -18)
	if farm._egg_turns[ME].until < Time.get_ticks_msec() + EggRoll.WAIT * 1000 - 5000:
		return "Repeated start kept the old deadline."
	farm.egg_cancel(-17)
	var picks := _answer(EggRoll.deal(384, 3, 0))
	var early := farm.egg_finish(a.ticket, picks)
	if ME not in farm._egg_turns or early.ok or early.get("wait_ms", 0) <= 0 or farm.fish_bite("farm_tank").ok \
			or farm.mine_start("", "", 0).ok or farm.pole_start("") != "Finish what you're doing first.":
		return "Late cancel, early finish or hands free."
	farm.egg_cancel(-18)
	var b := farm.egg_start(0, 3, 0)
	farm.egg_cancel(a.ticket)
	if b.ticket == a.ticket or farm._egg_turns[ME].from <= Time.get_ticks_msec():
		return "No fresh turn."
	farm._egg_turns[ME].from = 0
	if farm.egg_finish(a.ticket, picks).ok or farm.egg_finish(b.ticket, 0).ok or ME not in farm._egg_turns:
		return "Wrong picks lost the turn."
	farm._egg_turns[ME].until = 0
	farm.prune_shapes()
	if walkers.hands_busy(ME):
		return "Timed out holding the wheel."
	# Keep each live ticket within reach to exercise the shared reservation.
	for game: GDScript in [KnockStones, MugTrays]:
		var other: Vector2 = game.place(farm, 0, 3)
		walkers.stand(ME, ForageView._ground(other))
		var stone := game == KnockStones
		var ticket := farm.knock_start(0, 3, 0) if stone else farm.mug_start(0, 3, 0)
		if not ticket.ok:
			return "Couldn't start the other turn."
		var turns := farm._knocking if stone else farm._mug_turns
		turns[ME].at = at
		walkers.stand(ME, ForageView._ground(at))
		if farm.egg_start(0, 3, 0).ok:
			return "Started with full hands."
		farm.cancel_turn(ME)
		if not farm.egg_start(0, 3, 0).ok:
			return "Couldn't start at the nest."
		farm._egg_turns[ME].at = other
		walkers.stand(ME, ForageView._ground(other))
		if (farm.knock_start(0, 3, 0) if stone else farm.mug_start(0, 3, 0)).ok:
			return "Left the wheel for another turn."
		farm.cancel_turn(ME)
	walkers.stand(ME, ForageView._ground(at))
	var off := farm.egg_start(0, 3, 3)
	var answer := farm.egg_finish(off.ticket, 0)
	var xp := farm.skill_xp("husbandry", ME)
	if not answer.ok or answer != farm.egg_finish(off.ticket, 0) or xp == 0 or xp != farm.skill_xp("husbandry", ME):
		return "Repeated finish changed XP or answer."
	if farm.egg_start(0, 3, 0).ok:
		return "Same nest twice."
	var next := EggRuns.place(farm, 1, 3)
	walkers.stand(ME, ForageView._ground(next))
	if not farm.egg_start(1, 3, 0).ok:
		return "Second nest blocked."
	GameClock.elapsed_days += 1
	farm.prune_shapes()
	if walkers.hands_busy(ME):
		return "Yesterday's turn stayed."
	var cell := Terrain.cell_at(at)
	farm.dug[cell + Vector2i.RIGHT] = 1
	if EggRuns.place(farm, 0, 3) != at:
		return "Neighbor moved a nest."
	farm.dug[cell] = 1
	var spare := EggRuns.place(farm, 0, 3)
	if spare != EggRuns.POINTS[0][1]:
		return "No spare."
	cell = Terrain.cell_at(spare)
	farm.plantings[Vector3i(cell.x, 0, cell.y)] = {}
	var last := EggRuns.place(farm, 0, 3)
	if last != EggRuns.POINTS[0][2]:
		return "No second spare."
	farm.structures[Terrain.cell_at(last)] = {"kind": "shed", "rot": 0}
	return "Covered a build." if EggRuns.place(farm, 0, 3).is_finite() else ""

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
	var at := EggRuns.place(farm, 0, 7)
	_walk(who, at + Vector2.RIGHT * 12)
	if _ask(guest, &"egg_start", [0, 7, 0, -14]).ok:
		return "Guest rolled from far away."
	for id: String in [ME, who]:
		_walk(id, at)
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"egg_start", [0, 7, 0, -14]).ok or who not in farm._egg_turns:
		return "Start answer did not drop."
	for bad: Array in [[0, 6, 0, -14], [0, 8, 0, -14], [-1, 7, 0, -14], [EggRuns.COUNT, 7, 0, -14], [0, 7, 9, -14]]:
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(SessionScript.BURST)
		if _ask(guest, &"egg_start", bad).ok:
			return "Host started %s." % [bad]
	var held: Dictionary = farm._egg_turns[who]
	var turn: Dictionary = _ask(guest, &"egg_start", [0, 7, 0, -14])
	if not turn.ok or turn.ticket != held.ticket:
		return "Start did not resume."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen: Array = []
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, _piece: String, phase: String, _mode: int) -> void:
		if room == "egg":
			seen.append([id, phase]))
	watcher.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm() and seen.has([who, "turn"])):
		return "Late join missed the turn."
	var args := [turn.ticket, _answer(EggRoll.deal(384, 7, 0))]
	held.from = 0
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	var wrong := 0
	for lane: Dictionary in EggRoll.deal(384, 7, 0).lanes:
		wrong = wrong * 10 + lane.start
	if _ask(guest, &"egg_finish", [turn.ticket, wrong]).ok or who not in farm._egg_turns or farm.skill_xp("husbandry", who):
		return "Host accepted a guest miss."
	for picks: int in [0, 9, -args[1], args[1] * 10, args[1] + 1000, 99999]:
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(SessionScript.BURST)
		if _ask(guest, &"egg_finish", [turn.ticket, picks]).ok or farm.skill_xp("husbandry", who):
			return "Host accepted a brake at %d." % picks
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"egg_finish", args).ok or who not in farm._egg_turns:
		return "Lost request opened the nest."
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	var host := farm.egg_start(0, 7, 3)
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"egg_finish", args).ok or who in farm._egg_turns:
		return "Lost answer did not pay."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("husbandry", who)
	var paid: Dictionary = _ask(guest, &"egg_finish", args)
	if not paid.ok or xp == 0 or xp != farm.skill_xp("husbandry", who):
		return "Replay paid twice."
	if paid.get("got", {}).get("xp", {}).get("husbandry") != xp:
		return "The friend was not told what the egg paid: %s." % [paid]
	if not host.ok or not farm.egg_finish(host.ticket, 0).ok or farm.skill_xp("husbandry", ME) != xp:
		return "Wrong returns or XP."
	if not _both(func() -> bool: return seen.has([ME, "cheer"]) and seen.has([who, "cheer"])):
		return "Missing results %s." % [seen]
	var second := EggRuns.place(farm, 1, 7)
	_walk(who, second)
	if not farm.egg_start(1, 7, 0, who).ok or farm.egg_finish(turn.ticket, _answer(EggRoll.deal(384, 7, 0)), who).ok:
		return "Another ticket reused the old answer."
	var told: Array = []
	var hear := func(_who: String, _room: String, id: String, _phase: String, _mode: int) -> void:
		told.append(id)
	guest.pick_told.connect(hear)
	for bad: String in ["-1", str(EggRuns.COUNT * 3), "99999", "egg", "1egg", "", "01", "1.5"]:
		if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "egg", bad, "turn", 0])) or not told.is_empty():
			return "Guest took the egg pose '%s'." % bad
	for phase: String in ["turn", ""]:
		if not guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "egg", str(EggRuns.COUNT * 3 - 1), phase, 0])):
			return "Guest refused the last nest's pose."
	guest.pick_told.disconnect(hear)
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or farm.walkers_node.hands_busy(who):
		return "Guest left with an egg."
	var again := _session()
	again.profile._key = guest.profile._key
	var back := _watch(again)
	again.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return back.has_farm()) or again.commands.state.local_player_id != who:
		return "Could not rejoin."
	CoopSession.players.assign(_host_end.players)
	var copy: GameStateScript = again.commands.state
	if copy.egg_runs != farm.egg_runs or copy.skill_xp("husbandry", who) != xp:
		return "Came back to other nests or XP."
	_walk(who, at)
	if _ask(again, &"egg_start", [0, 7, 0, -20]).ok:
		return "Leaving and coming back opened the nest again."
	_walk(who, second)
	if not _ask(again, &"egg_start", [1, 7, 3, -21]).ok:
		return "The next nest stayed shut after coming back."
	return ""

func test_save() -> String:
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 1]}}
	GameState.egg_runs = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.egg_runs != book:
		return "Lost returns."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), EggRuns.COUNT):
		return "Too many players."
	for bad: Variant in [null, [], 0, {"day": SurveyNails.LIMIT + 1, "done": {}}, {"day": 1, "done": {ME: [0, 1, 2, 3]}}, {"day": -1, "done": {}}, {"day": 0.0, "done": {}}, {"day": 1, "done": [], "extra": 0},
			{"day": 0, "done": {}, "extra": 1}, {"day": day, "done": []}, {"day": day, "done": {"nobody": [1]}},
			{"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [-1]}},
			{"day": day, "done": {ME: [3]}}, {"day": day, "done": {ME: [1, 1]}}]:
		data.egg_runs = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.egg_runs = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.egg_runs.done.is_empty():
		return "Tomorrow counted today."
	data.erase("egg_runs")
	if GameState.farm_from_dict(data) != "" or not GameState.egg_runs.is_empty():
		return "Old save."
	GameState.egg_runs = book
	GameState.guest_ids["key"] = "player_2"
	GameState.egg_runs.done["player_2"] = [1]
	var signals: Array = []
	GameState.egg_runs_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in GameState.egg_runs.done:
		return "Forgotten friend kept an egg."
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	return "" if GameState.egg_runs.is_empty() else "Eggs carried across farms."

func test_rules() -> String:
	var tiers := {}
	for world: int in 40:
		for day: int in 20:
			var seen := []
			for nest: int in 3:
				var row := EggRoll.deal(world, day, nest)
				if row.lanes in seen or row != EggRoll.deal(world, day, nest):
					return "Repeated or unstable deal."
				seen.append(row.lanes)
				tiers[row.rarity] = true
				if row.lanes.size() != (2 if row.rarity in ["uncommon", "rare"] else 1):
					return "Wrong lane count."
				for lane: Dictionary in row.lanes:
					var wins := 0
					for brake: int in range(1, 6):
						var end := EggRoll.land(lane, brake)
						if end == "cup":
							wins += 1
							if brake == lane.start:
								return "Already solved."
						elif EggRoll.HINT[end] != ("Nearly there. A little looser." if brake > lane.high else "Too far. A little firmer."):
							return "Wrong direction."
						for fps: int in [10, 30, 60, 144]:
							var last := ceili(1.5 * fps) / float(fps)
							if not is_equal_approx(EggRoll.travel(lane, brake, last / 1.5), EggRoll.END[end]):
								return "Rolling past the stop."
					if wins != (2 if row.rarity in ["common", "uncommon"] else 1):
						return "Wrong number of winning clicks."
	if not EggRoll.marked(9, 0, true) or EggRoll.marked(10, 0, true) or EggRoll.marked(9, 0, false) \
			or not EggRoll.marked(25, 1, false) or EggRoll.marked(1, 2, true):
		return "Wrong marks."
	for i: int in 6:
		if EggRoll.sound(i).get_length() <= 0:
			return "Missing sound."
	return "" if tiers.size() == 4 else "Missing rarity."

func test_seat() -> String:
	for kind: String in ["hen", "rabbit", "goat"]:
		var paws := EggRunsView.Paws.new(kind, 0.1)
		var other := EggRunsView.Paws.new(kind, 0.1)
		paws.sit_hen()
		var ok := paws.body.position.y == 0 if kind != "hen" else is_equal_approx(paws.body.position.y, -0.77)
		for frame: int in 30:
			paws.advance(0.1, 0)
			other.advance(0.1, 0)
			ok = ok and paws.head.transform == other.head.transform and paws.body.transform == other.body.transform
		paws.free()
		other.free()
		if not ok:
			return "Seat changed idle for " + kind
	return ""

func test_captions() -> String:
	var said := {}
	for day: int in range(5, 9):
		for slot: int in EggRuns.COUNT:
			said[EggUI.caption(day, slot)] = true
	return "" if said.size() == EggUI.CAPTIONS.size() else "Only %d lines in four days." % said.size()

# You are done here, but your friend is not. Her head must come up and the wheel must turn.
func test_friend_at_finished_nest() -> String:
	var out := CoopWalkers.out.duplicate(true)
	var reduced := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	FarmBorders.open_ground(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	GameState.egg_runs = {"day": 7, "done": {ME: [0]}}
	var view := EggRunsView.new()
	GameState.get_tree().root.add_child(view)
	var at := EggRuns.place(GameState, 0, 7)
	var stand: EggRunsView.Nest = view._shown[0]
	var tucked := stand.hen.head.position
	var problem := ""
	view._process(0.1)
	if stand.hen.head.position != tucked or stand.wheels[0].rotation.z != stand.rest_angle:
		problem = "She stirred for nobody."
	var old: Vector2 = EggRuns.POINTS[0][1 if at == EggRuns.POINTS[0][0] else 0]
	CoopWalkers.stand("p2", ForageView._ground(old))
	CoopWalkers.mining_pose("p2", "egg", EggRuns.pose_id({"slot": 0, "at": old}), "turn", 0)
	view._process(0.1)
	if stand.hen.head.position != tucked or stand.wheels[0].rotation.z != stand.rest_angle:
		problem = "A turn at the old nest moved the new stand."
	CoopWalkers.stand("p2", ForageView._ground(at + Vector2.RIGHT))
	CoopWalkers.mining_pose("p2", "egg", EggRuns.pose_id({"slot": 0, "at": at}), "turn", 0)
	view._process(0.1)
	if problem == "" and (stand.hen.head.position == tucked or stand.wheels[0].rotation.z == stand.rest_angle):
		problem = "Nobody saw the friend turn the wheel."
	CoopWalkers.mining_pose("p2", "egg", EggRuns.pose_id({"slot": 0, "at": at}), "")
	view._process(0.1)
	if problem == "" and stand.hen.head.position != tucked:
		problem = "She never settled again."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(8, 12)
	view._process(0.1)
	if problem == "" and view.day != 8:
		problem = "Yesterday's nests are still out."
	view.free()
	CoopWalkers.gathering.erase("p2")
	CoopWalkers.out.assign(out)
	GameSettings.set_reduced_effects(reduced)
	return problem

# The four arrows, as a keyboard or a pad's cross sends them, in a full-sized window.
func test_arrows() -> String:
	var root := GameState.get_tree().root
	var old_size := root.content_scale_size
	var mode := MinigameSettings.mode()
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	FarmBorders.open_ground(384)
	GameClock.paused = true
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	root.content_scale_size = Vector2i(1600, 900)
	var problem := ""
	for rarity: String in ["common", "uncommon"]:
		var day := 1
		while EggRoll.deal(384, day, 0).rarity != rarity or not EggRuns.place(GameState, 0, day).is_finite():
			day += 1
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		CoopWalkers.stand(ME, ForageView._ground(EggRuns.place(GameState, 0, day)))
		var page := EggUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, day)
		for frame: int in 4:
			await root.get_tree().process_frame
		var left := page._dial.get_child(0) as Button
		var right := page._dial.get_child(2) as Button
		var route: Array[Array] = [[&"ui_up", left], [&"ui_right", right], [&"ui_right", right], [&"ui_down", page._real],
			[&"ui_left", page._test], [&"ui_down", page._back], [&"ui_up", page._test], [&"ui_right", page._real], [&"ui_up", right], [&"ui_left", left]]
		if rarity == "uncommon":
			route.append_array([[&"ui_up", page._tabs.get_child(0)], [&"ui_right", page._tabs.get_child(1)], [&"ui_down", right]])
		if not page._test.has_focus():
			problem = "The wooden egg was not first."
		for step: Array in route:
			if problem == "":
				var press := InputEventAction.new()
				press.action = step[0]
				press.pressed = true
				root.push_input(press)
				if not step[1].has_focus():
					var found := root.gui_get_focus_owner() as Button
					problem = "%s nest: %s went to '%s', not '%s'." % [rarity, step[0], found.text if found else "nothing", step[1].text]
		# E, Space or A on a button must stop here.
		page._process(0.1)
		page._test.grab_focus()
		for device: String in ["interact", "key", "pad"]:
			var press: InputEvent = InputEventJoypadButton.new() if device == "pad" else InputEventKey.new()
			if press is InputEventKey:
				press.keycode = KEY_E if device == "interact" else KEY_SPACE
				press.physical_keycode = press.keycode
			press.pressed = true
			root.push_input(press)
			if problem == "" and not root.is_input_handled():
				problem = "The farm heard the %s press too." % device
		page.close()
	CoopWalkers.out.assign(out)
	root.content_scale_size = old_size
	MinigameSettings.set_mode(mode)
	return problem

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
		var day := 1
		while day < 500 and EggRoll.deal(384, day, 0).rarity != ["legendary", "rare", "uncommon", "common"][mode]:
			day += 1
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		CoopWalkers.stand(ME, ForageView._ground(EggRuns.place(GameState, 0, day)))
		var page := EggUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, day)
		for frame: int in 4:
			await root.get_tree().process_frame
		problem = await _buttons(page, mode)
		page.close()
		if problem != "":
			break
	if problem == "":
		problem = await _replies(root)
		if problem == "":
			problem = await _retries(root)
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

func _buttons(page: EggUI, mode: int) -> String:
	var input := preload("res://tests/test_mug_trays.gd").new()
	if not page._ticket or not page.get_rect().encloses(page._panel.get_global_rect()):
		return "No turn or oversize %s in %s. %s" % [page._panel.get_global_rect(), page.size, page._hint.text]
	input._press(page._test, "key")
	if page._rolling or not page._pending:
		return "Opening press acted."
	page._process(0.1)
	if mode == MinigameSettings.Mode.OFF:
		return _late_finish(page)
	if not page._test.has_focus() or page._nest.crossed != (mode == 1):
		return "Unsafe first focus or wrong rails."
	for key: Button in [page._test, page._real, page._back, page._dial.get_child(0), page._tabs.get_child(0)]:
		var face := key.get_theme_stylebox(&"normal") as StyleBoxFlat
		var off := key.get_theme_stylebox(&"disabled") as StyleBoxFlat
		if face.bg_color == PaperPanel.BUTTON or face.border_color != PaperPanel.STAMP:
			return "Missing sticker on " + key.text
		if off.bg_color != PaperPanel.off_fill() or off.border_color != NotebookPaper.RULE:
			return "Missing disabled paper style on " + key.text
	GameState._egg_turns[ME].from = 0
	if mode == 1:
		input._press(page._tabs.get_child(1), "mouse")
	for i: int in ([1, 0] if mode == 1 else range(page._brakes.size())):
		if page._lane != i or not page._real.disabled or not page._nest.covers[i].visible:
			return "Real egg available before a test."
		var lane: Dictionary = page._row.lanes[i]
		var miss := EggRoll.land(lane, lane.start)
		page._test.grab_focus()
		input._press(page._test, "pad")
		page._process(0.7)
		var old := page._nest.wood.position
		input._press(page._dial.get_child(0 if lane.start > 1 else 2), "mouse")
		page._process(0.81)
		if page._brakes[i] != lane.start or page._hint.text != EggRoll.HINT[miss] or not page._real.disabled:
			return "Turned mid-roll or opened after a miss."
		if not page._nest.wood.position.is_equal_approx(page._nest.stop(i, EggRoll.END[miss])):
			return "The wooden egg stopped in the wrong place."
		if (old == page._nest.wood.position) != GameSettings.reduced_effects():
			return "Wrong movement."
		var step := 1 if lane.start < lane.low else -1
		var key := page._dial.get_child(2 if step > 0 else 0) as Button
		for j: int in absi(lane.low - lane.start):
			input._press(key, "mouse")
		for attempt: int in 2:
			page._test.grab_focus()
			input._press(page._test, "key")
			page._process(1.51)
			if page._real.disabled or page._nest.covers[i].visible:
				return "Good roll failed to open."
			if not attempt:
				input._press(page._dial.get_child(0 if step > 0 else 2), "mouse")
				if not page._real.disabled or not page._nest.covers[i].visible:
					return "Brake changed without closing."
				input._press(key, "mouse")
		input._press(page._real, "mouse")
		var head := page._nest.hen.head.rotation
		page._process(0.92)
		if (head == page._nest.hen.head.rotation) != GameSettings.reduced_effects():
			return "The hen lost the real egg."
		page._process(0.98)
		if not page._nest.tiny and not page._nest.eggs[i].position.is_equal_approx(page._nest.stop(i, EggRoll.END.cup)):
			return "Missed the cup."
		if page._nest.tiny:
			if page._rolling != "check":
				return "No second opinion."
			page._process(1.51)
		await page.get_tree().process_frame
	if page._pending or page._picks != _answer(page._row) or page._sound.playing:
		return "Missed a lane, wrong order or made noise. " + page._hint.text
	return ""

# The guest releases just before the deadline. The done list arrives before the answer.
func _late_finish(page: EggUI) -> String:
	var sent: Array = []
	var before := GameState.skill_xp("husbandry", ME)
	var xp := int(DataManager.get_record(&"skills", "egg_" + page._row.rarity, "xp_sources").xp)
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		if action != &"egg_finish":
			return ""
		sent.append(args.duplicate())
		return await finish_answer
	page._age = EggRoll.WAIT - 0.1
	preload("res://tests/test_mug_trays.gd").new()._press(page._real, "key")
	page._process(0.2)
	var problem := ""
	if page._closed or not page._waiting or sent != [[page._ticket, 0]]:
		problem = "The page gave up on the last press."
	FarmCommands.guest = false
	var reply := GameState.egg_finish(page._ticket, 0)
	FarmCommands.guest = true
	page._process(0.1)
	if problem == "" and (page._pending or page._hint.text != EggUI.caption(page._day, page._slot) + "\n" + Winnings.COUNTED):
		problem = "The page missed the nest in the done list."
	reply.got = {"xp": {"husbandry": xp}}  # as the host sends it
	finish_answer.emit(reply)
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	var paid := "%s\nYou earned %d Husbandry XP." % [EggUI.caption(page._day, page._slot), xp]
	if problem == "" and (page._closed or page._waiting or page._hint.text != paid
			or not reply.ok or GameState.skill_xp("husbandry", ME) != before + xp):
		problem = "A late answer changed the result or the award."
	return problem

func _replies(root: Window) -> String:
	var input := preload("res://tests/test_mug_trays.gd").new()
	var host := {"hold": true, "lost": true, "sent": []}
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args])
		if action == &"egg_start":
			while host.hold:
				await root.get_tree().process_frame
			return null if host.lost else {"ok": true, "ticket": 77, "mode": 3, "level": 1}
		return null if action == &"egg_finish" else ""
	var day := GameClock.get_day_index()
	for how: String in ["esc", "close", "load", "lost"]:
		host.hold = how != "lost"
		FarmBorders.open_ground(GameState.world_seed)
		CoopWalkers.stand(ME, ForageView._ground(EggRuns.place(GameState, 0, day)))
		var page := EggUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, day)
		for frame: int in 4:
			await root.get_tree().process_frame
		page._process(0.1)
		if host.hold:
			var cancel := [&"egg_cancel", [page._page_id]]
			if how == "esc":
				var event := InputEventAction.new()
				event.action = &"ui_cancel"
				input._key(root, event)
			elif how == "close":
				input._press(page._back, "mouse")
			else:
				GameState.farm_loaded.emit()
			host.hold = false
			if not page._closed or cancel not in host.sent:
				page.close()
				return "Pending page kept the turn."
			await root.get_tree().process_frame
			continue
		if not page._lost or not page._real.has_focus():
			page.close()
			return "Lost start lost focus or retry. %s %s %s" % [page._closed, page._lost, page._hint.text]
		host.lost = false
		input._press(page._real, "key")
		input._press(page._real, "key")
		if not page._lost or page._ticket != 77 or not page._pending:
			page.close()
			return "Lost finish gave up."
		GameState.egg_runs = {"day": day, "done": {ME: [0]}}
		page._process(0.1)
		page.close()
		if page._pending:
			return "Synced result missed."
	return ""

# With the game on, a retry must hand back the brakes she already chose.
func _retries(root: Window) -> String:
	var input := preload("res://tests/test_mug_trays.gd").new()
	var sent: Array = []
	var replies: Array = [null, {"ok": false, "reason": "Give them a moment.", "wait_ms": 500}, {"ok": true, "ticket": 77}]
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		if action == &"egg_start":
			return {"ok": true, "ticket": 77, "mode": MinigameSettings.Mode.STANDARD, "level": 1}
		if action == &"egg_finish":
			sent.append(args.duplicate())
			return replies.pop_front()
		return ""
	var day := GameClock.get_day_index()
	GameState.egg_runs = {}
	CoopWalkers.stand(ME, ForageView._ground(EggRuns.place(GameState, 0, day)))
	var page := EggUI.new()
	root.add_child(page)
	page.set_process(false)
	page.start(0, day)
	for frame: int in 4:
		await root.get_tree().process_frame
	page._process(0.1)
	for i: int in page._brakes.size():
		var low: int = page._row.lanes[page._lane].low
		var step := signi(low - page._brakes[page._lane])
		for j: int in absi(low - page._brakes[page._lane]):
			input._press(page._dial.get_child(2 if step > 0 else 0), "mouse")
		page._test.grab_focus()
		input._press(page._test, "key")
		page._process(1.51)
		input._press(page._real, "mouse")
		page._process(1.86)
		if page._rolling == "check":
			page._process(1.51)
		await root.get_tree().process_frame
	var problem := ""
	if sent.size() != 1 or not page._lost or page._real.text != "Ask again":
		problem = "No lost finish to retry. %s %s" % [sent, page._hint.text]
	if problem == "":
		input._press(page._real, "key")
		page._process(0.4)
		if sent.size() != 2 or page._hint.text != "Give them a moment." or page._real.visible or not page._waiting:
			problem = "A correct roll did not wait for the host. %s %s" % [sent, page._hint.text]
	if problem == "":
		page._process(0.11)
		if sent.size() != 3 or page._pending or page._hint.text != EggUI.caption(day, 0) + "\n" + Winnings.COUNTED:
			problem = "The roll did not finish on its own. %s %s" % [sent, page._hint.text]
	var chosen := [77, _answer(page._row)]
	if problem == "" and sent != [chosen, chosen, chosen]:
		problem = "A retry changed the brakes. %s" % [sent]
	page.close()
	return problem


func test_finished_wheels_stop_in_the_cup_range() -> String:
	var seen := {}
	for day: int in range(1, 501):
		var row := EggRoll.deal(384, day, 0)
		if row.rarity in seen:
			continue
		seen[row.rarity] = true
		var nest := EggRunsView.Nest.new()
		nest.build(row, false, true)
		for i: int in row.lanes.size():
			var brake := 3 - roundi(nest.wheels[i].rotation.z / 0.55)
			if EggRoll.land(row.lanes[i], brake) != "cup":
				nest.free()
				return "A finished %s wheel would miss." % row.rarity
		nest.free()
		if seen.size() == 4:
			return ""
	return "Missing a rarity."

func test_the_lower_egg_clears_the_crossed_bed() -> String:
	var day := 1
	while day < 500 and EggRoll.deal(384, day, 0).rarity != "rare":
		day += 1
	var row := EggRoll.deal(384, day, 0)
	if row.rarity != "rare":
		return "No crossed nest."
	for page: bool in [true, false]:
		var nest := EggRunsView.Nest.new()
		nest.build(row, page, false)
		var problem := _lower_run(nest)
		nest.free()
		if problem != "":
			return problem
	return ""

func _lower_run(nest: EggRunsView.Nest) -> String:
	var egg := nest.eggs[1] as MeshInstance3D
	var shell: PackedVector3Array = egg.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var post := nest._post(0)
	var wheel := nest.wheels[0] as MeshInstance3D
	var bounds := wheel.transform * wheel.get_aabb()
	# As in EggUI._move, rotate the shell along its run. The bed spans 32 straight sections.
	for step: int in range(9, 101):
		var t := step / 100.0
		var turn := Basis(Vector3.BACK, -t * nest.length / 0.12)
		var center := nest.stop(1, t)
		for point: Vector3 in shell:
			var tip := center + turn * point
			if tip.distance_to(Geometry3D.get_closest_point_to_segment(tip, post, wheel.position)) <= EggRunsView.Nest.POST_RADIUS:
				return "The shell hits the upper wheel post at %.2f." % t
			if bounds.has_point(tip):
				return "The shell hits the upper wheel at %.2f." % t
			var along := (tip.x + 0.225) / nest.length * 32
			if along < 0 or along >= 32:
				continue
			var j := floori(along)
			var upper := nest.path(0, j / 32.0).lerp(nest.path(0, (j + 1) / 32.0), along - j)
			if absf(tip.z - upper.z) <= 0.19 and tip.y >= upper.y - 0.092:
				return "The shell hits the upper bed at %.2f." % t
	return ""

func test_nest_prompts_on_eight_sides() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var saved := world._saved()
	var paused := GameClock.paused
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	var farm: Node = await world._open_farm()
	var problem := _nest_sides(farm)
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.paused = paused
	return problem

func _nest_sides(farm: Node) -> String:
	var view: EggRunsView = farm._eggs
	var problems: Array[String] = []
	for slot: int in EggRuns.COUNT:
		# Offer each spare through the same view, even on a day the main is free.
		for at: Vector2 in EggRuns.POINTS[slot]:
			var others: Dictionary[String, Array] = {}
			for side: int in range(-1, 8):
				var foot := at if side < 0 else at + Vector2.from_angle(side * TAU / 8) * 0.8
				CoopWalkers.stand(ME, ForageView._ground(foot))
				view.left.erase(slot)
				_near_nest(farm, side, others)
				view.left[slot] = at
				var target: Dictionary = farm.verb_target()
				if target.get("egg") != slot or target.get("action") != &"interact" or target.get("verb") != EggRunsView.PROMPT:
					problems.append("Nest %s from %s offered %s." % [at, foot, target.get("verb", "nothing")])
			print("Nest ", at, " other targets by side (-1 is center, 0 is east): ", others)
		view.refresh()
	return "\n".join(problems)

func _near_nest(farm: Node, side: int, others: Dictionary[String, Array]) -> void:
	# Ask for the runner-up and the nearby views a higher priority prompt could mask.
	var choices: Array[Dictionary] = [farm.verb_target(), farm._prop_target(), farm._frost_pool_or_npc(),
		farm._river_target(), farm._scenery_target(), farm._animal_in_reach(), FarmPumpUI.verb_target()]
	for view: Node in [farm._lots, farm._forage, farm._sand, farm._knocks, farm._mugs, farm._cores, farm._frost,
			farm._asterisk, farm._display, farm._grit, farm._radios, farm._rabbits, farm._dew, farm._pollen, farm._wash,
			farm._boats, farm._castles, farm._kites, farm._meetings, farm._nails, farm._gnats, farm._snow]:
		if view:
			choices.append(view.target())
	for other: Dictionary in choices:
		if other.is_empty():
			continue
		var label := "%s at %s" % [other.get("verb", ""), other.get("at")]
		var sides: Array = others.get_or_add(label, [])
		if side not in sides:
			sides.append(side)

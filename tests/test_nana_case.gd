extends "res://tests/coop_net.gd"
## Nana at Large (slice 460): what averaging buys and what waiting costs, where she can be,
## the commands, the choice, the quest and saves.

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 460
const SEEDS: int = 40
const BEFORE_STEPS: Array[String] = ["page", "count", "times", "ask", "choose", "told"]


func _with_farm(body: Callable, asked: bool = true) -> String:
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var was_open: bool = SaveGame.farm_open
	GameClock.morning_waits = false
	FarmCommands.guest = false
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(SEED)
	farm.reset_credibility()
	farm.steering.error = 0.0
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
	var walkers: WalkersScript = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	var commands: CommandsScript = CommandsScript.new()
	commands.state = farm
	commands.walkers = walkers
	if asked:
		_ask_for_it(farm)
		_walk(walkers, NanaCase.RADIO_AT + Vector2(0.8, 0.6))
	var result: Variant = body.call(farm, walkers)
	commands.free()
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	return result if result is String else "The test stopped early."


static func _part_four_done(farm: Node) -> void:
	farm.quest_state[NanaCase.BEFORE] = { "accepted": 5, "steps_done": BEFORE_STEPS.duplicate(), "base": {}, "shown": {}, "players": [], "done": 5 }


func _ask_for_it(farm: GameStateScript) -> void:
	_part_four_done(farm)
	QuestEngine.update(farm, farm.players_present(), true, {}, NanaCase.QUESTS)


func _walk(walkers: Node, at: Vector2, who: String = HOST) -> void:
	walkers.stand(who, Vector3(at.x, 0.0, at.y))


static func _book(farm: Node) -> Dictionary:
	return NanaCase.of(farm.second_state)


func _here(farm: GameStateScript, walkers: Node) -> void:
	_walk(walkers, NanaCase.here(_book(farm)))


## The circle a player draws: the dial's click nearest the honest one, from what everybody has.
static func _circle(farm: Node) -> int:
	return roundi(NanaCase.right_give(int(_book(farm).gone)))


func _phoned(farm: GameStateScript, key: String) -> int:
	var want: String = PlayerText.clean(NanaCase.line(key)).get_slice("%s", 0)
	return farm.phone_log.filter(func(entry: Variant) -> bool: return str(entry).contains(want)).size()


## Plays it through on `road`, the right way every time. `each` is called after every step
## and says "" or what is wrong. "" or what went wrong.
func _play(farm: GameStateScript, walkers: Node, road: String, each: Callable = func() -> String: return "") -> String:
	var steps: Array[Callable] = [func() -> Dictionary: return farm.nana_call(HOST), func() -> Dictionary: return farm.nana_choose(road, HOST)]
	if road == "park":
		for _i: int in NanaCase.park_min() / NanaCase.STITCH_PINGS:
			steps.append(func() -> Dictionary: return farm.nana_listen(HOST))
		steps.append(func() -> Dictionary: return farm.nana_fix(HOST))
		steps.append(func() -> Dictionary: return farm.nana_look(HOST))
	else:
		for _i: int in NanaCase.FIXES:
			steps.append(func() -> Dictionary: return farm.nana_listen(HOST))
			steps.append(func() -> Dictionary: return farm.nana_aim(NanaCase.right_ahead(int(_book(farm).gone)), _circle(farm), HOST))
			steps.append(func() -> Dictionary: return farm.nana_look(HOST))
	steps.append(func() -> Dictionary: return farm.nana_look(HOST))
	var why: String = each.call()
	for index: int in steps.size():
		if why != "":
			return why
		_here(farm, walkers)
		var said: Dictionary = steps[index].call()
		if not said.ok or str(_book(farm).miss) != "":
			return "Step %d of '%s' should go through: %s" % [index, road, said.line]
		why = each.call()
	return why


# --- The numbers ------------------------------------------------------------------

func test_averaging_shrinks_the_scatter_by_the_root_of_the_count() -> String:
	for pings: int in [1, 2, 3, 6, 9]:
		if absf(NanaCase.fix_give(pings * 4) - NanaCase.fix_give(pings) / 2.0) > 0.0001:
			return "Four times the pings should halve it: %d" % pings
	if absf(NanaCase.fix_give(1) - NanaCase.COVERAGE_K * NanaCase.PING_SD_M) > 0.0001 or absf(NanaCase.mean_m([10.0, 14.0, 12.0]) - 12.0) > 0.0001:
		return "One ping is good to twice its scatter, and an average is an average."
	if NanaCase.fix_give(NanaCase.park_min()) > NanaCase.PARK_GIVE_M or NanaCase.fix_give(NanaCase.park_min() - NanaCase.STITCH_PINGS) <= NanaCase.PARK_GIVE_M:
		return "The fewest pings should be the first that are good enough."
	return "" if NanaCase.line("chose_park_pim").contains(SP811.number(NanaCase.fix_give(1), 0)) else "Pim should say what one ping is good to."


func test_the_best_time_to_stop_listening_really_is_the_best() -> String:
	for row: int in range(NanaCase.ROW_MIN, NanaCase.ROW_MAX + 1):
		var best: int = 1
		for pings: int in range(1, row + 4 * NanaCase.STITCH_PINGS):
			if NanaCase.park_error2(pings, row) < NanaCase.park_error2(best, row):
				best = pings
		if best != row:
			return "With a row of %d the best is to hear all of it and no more: %d" % [row, best]
		# What a player can do: three stitches at a time.
		var most: int = NanaCase.park_most(row)
		if most < NanaCase.park_min() or most > row or most + NanaCase.STITCH_PINGS <= row:
			return "The fix should be open before the row ends: %d" % row
		for pings: int in range(NanaCase.STITCH_PINGS, row + 4 * NanaCase.STITCH_PINGS, NanaCase.STITCH_PINGS):
			if pings != most and NanaCase.park_error2(pings, row) <= NanaCase.park_error2(most, row):
				return "Row %d: stopping at %d should not beat stopping at %d." % [row, pings, most]
	# On the move it is the other way about: every ping more is a second more of her driving.
	for gone_s: int in [NanaCase.GONE_SHORT_S, NanaCase.GONE_LONG_S]:
		for pings: int in range(1, 13):
			if pings != NanaCase.QUICK_PINGS and NanaCase.chase_error2(pings, gone_s) <= NanaCase.chase_error2(NanaCase.QUICK_PINGS, gone_s):
				return "A quick fix of %d pings should be the best there is, not %d." % [NanaCase.QUICK_PINGS, pings]
	return ""


func test_the_circle_grows_with_the_time_gone() -> String:
	var last: float = 0.0
	for gone_s: int in [NanaCase.GONE_SHORT_S, NanaCase.GONE_LONG_S]:
		var right: float = NanaCase.right_give(gone_s)
		if right <= last or right <= NanaCase.fix_give(NanaCase.QUICK_PINGS) or right >= NanaCase.fix_give(NanaCase.QUICK_PINGS) + NanaCase.SPEED_GIVE_MPS * gone_s:
			return "The circle is more than the fix's and less than the two end to end: %s" % right
		last = right
		if absf(NanaCase.holds(right, gone_s) - 0.954) > 0.003:
			return "A k = 2 circle should hold her about 19 times in 20: %s" % NanaCase.holds(right, gone_s)
		var taken: int = 0
		for give: int in range(NanaCase.GIVE_MIN_M, NanaCase.GIVE_MAX_M + 1):
			if NanaCase.give_ok(float(give), gone_s):
				taken += 1
				if NanaCase.holds(float(give), gone_s) < 0.93 or NanaCase.holds(float(give), gone_s) > 0.975:
					return "A circle the game calls right should hold her about 19 in 20: %d" % give
		if taken < 1 or taken > 3 or not NanaCase.give_ok(float(roundi(right)), gone_s):
			return "The dial should have a right click or two for %d s: %d" % [gone_s, taken]
		var ahead: int = NanaCase.right_ahead(gone_s)
		if ahead % NanaCase.AHEAD_STEP_M != 0 or ahead <= 0 or ahead >= NanaCase.AHEAD_MAX_M:
			return "Speed times time should be a click of the dial, with room either side."
	return ""


func test_the_numbers_are_honest_on_forty_seeds() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var parked: int = 0
		var held: int = 0
		var late: int = 0
		var speeds: float = 0.0
		for world_seed: int in range(1, SEEDS + 1):
			farm.set_world_seed(world_seed)
			var secret: Dictionary = NanaCase.draw_secret(farm, world_seed)
			if NanaCase.secret_problem(secret) != "" or secret != NanaCase.draw_secret(farm, world_seed):
				return "Seed %d: the secret should be sound and the same every time." % world_seed
			var row: int = int(secret.row)
			var reads: Array = []
			for index: int in NanaCase.park_most(row):
				reads.append(NanaCase.park_reading(farm, secret, 0, index))
			if absf(NanaCase.mean_m(reads) - NanaCase.hop_m(farm, secret, 0)) <= NanaCase.fix_give(reads.size()):
				parked += 1
			# Hearing her leave drags the average after her.
			var dragged: Array = reads.duplicate()
			for index: int in range(reads.size(), reads.size() + 2 * NanaCase.STITCH_PINGS):
				dragged.append(NanaCase.park_reading(farm, secret, 0, index))
			if NanaCase.mean_m(dragged) - NanaCase.hop_m(farm, secret, 0) > NanaCase.PARK_GIVE_M:
				late += 1
			for fix: int in NanaCase.FIXES:
				var gone_s: int = NanaCase.gone_for(NanaCase.hop_m(farm, secret, fix))
				var quick: Array = [NanaCase.chase_reading(farm, secret, fix, 0), NanaCase.chase_reading(farm, secret, fix, 1)]
				if quick[0] <= 0.0 or quick[1] <= 0.0:
					return "Seed %d: a ping can't say she is behind the dish." % world_seed
				var out: float = absf(NanaCase.mean_m(quick) + NanaCase.right_ahead(gone_s) - NanaCase.hop_m(farm, secret, fix))
				if out <= float(roundi(NanaCase.right_give(gone_s))):
					held += 1
				speeds += float(secret.speeds[fix])
		if parked < SEEDS - 5:
			return "A long fix should hold her about 19 times in 20: %d of %d" % [parked, SEEDS]
		if held < SEEDS * NanaCase.FIXES - 14 or held == SEEDS * NanaCase.FIXES:
			return "A circle the game calls right should hold her about 19 times in 20, not always: %d of %d" % [held, SEEDS * NanaCase.FIXES]
		if late < SEEDS - 4:
			return "Listening past the row should nearly always spoil the fix: %d" % late
		var mean: float = speeds / float(SEEDS * NanaCase.FIXES)
		return "" if absf(mean - NanaCase.SPEED_MPS) < 0.5 else "Her speed should be Ballast's number, give or take: %s" % mean
	)


# --- Where she can be -------------------------------------------------------------

func test_her_places_are_on_open_ground_a_player_can_get_to() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var seen: Dictionary = {}
		for world_seed: int in range(1, SEEDS + 1):
			farm.set_world_seed(world_seed)
			MapFillNear.reset()  # the first draw must not depend on the dressing being laid out already
			var places: Array[Vector2] = NanaCase.draw_places(farm, world_seed)
			MapFillNear.layout(world_seed)
			if places != NanaCase.draw_places(farm, world_seed) or places.size() != NanaCase.PLACES:
				return "The same seed should give the same four places."
			seen[places[0]] = true
			var obstacles: Dictionary[Vector2i, String] = (context["fixed"] as Dictionary[Vector2i, String]).duplicate()
			for prop: Dictionary in BigScatter.props(world_seed):
				LayoutSweep._box(obstacles, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, String(prop.kind))
			var reachable: Dictionary = LayoutSweep._reachable(obstacles)
			var from: Vector2 = NanaCase.RADIO_AT
			for index: int in places.size():
				var at: Vector2 = places[index]
				var hop: float = at.distance_to(from)
				if hop < NanaCase.HOP_MIN_M or hop > NanaCase.HOP_MAX_M:
					return "Seed %d: place %d is %s m on, which is no drive of hers." % [world_seed, index, hop]
				from = at
				if at.length() < 45.0 or at.distance_to(SecondCase.LANDING) < 40.0 or at.distance_to(SecondCase.DATUM) < 40.0 or at.x < -30.0:
					return "Seed %d: place %d is on somebody's doorstep." % [world_seed, index]
				for other: int in index:
					if at.distance_to(places[other]) < NanaCase.APART_M:
						return "Seed %d: places %d and %d are on top of each other." % [world_seed, other, index]
				var cell: Vector2i = Terrain.cell_at(at)
				for x: int in [-1, 0, 1]:
					for z: int in [-1, 0, 1]:
						var by: Vector2i = cell + Vector2i(x, z)
						if (context["lane"] as Dictionary).has(by) or Terrain.is_near_water(by) or farm.dig_problem(by) != "":
							return "Seed %d: place %d is on a road, in water or on kept ground." % [world_seed, index]
						if TownFronts.plot_at(by) >= 0:
							return "Seed %d: place %d is on a shop front's plot." % [world_seed, index]
				if not LayoutSweep._has_approach(reachable, at):
					return "Seed %d: nobody can get to place %d at %s." % [world_seed, index, at]
		return "" if seen.size() > SEEDS / 2 else "She should not park in the same place on every farm."
	)


func test_her_places_keep_off_the_pod_and_what_is_built() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var free: Array[Vector2] = NanaCase.draw_places(farm, SEED)
		(farm.second_state as Dictionary)[PingCase.KEY] = PingCase.clean()
		farm.second_state[PingCase.KEY].found = [free[1].x, free[1].y]
		var moved: Array[Vector2] = NanaCase.draw_places(farm, SEED)
		for at: Vector2 in moved:
			if at.distance_to(free[1]) < NanaCase.APART_M:
				return "Her places should keep off the pod."
		farm.second_state.erase(PingCase.KEY)
		# Somebody builds on the place before it is found: it goes on the map beside it.
		var secret: Dictionary = NanaCase.ensure_secret(farm)
		var hers: Vector2 = NanaCase._at(secret.places[0])
		farm.dug[Terrain.cell_at(hers)] = true
		var state: Dictionary = NanaCase._mine(farm)
		NanaCase._reveal(farm, state, 0)
		var shown: Vector2 = NanaCase.spot(state, 0)
		return "" if shown != hers and shown.distance_to(hers) < 12.0 and PingCase._pod_fits(farm, Terrain.cell_at(shown)) else "A dug place should move to bare ground near by: %s" % shown
	)


func test_the_radio_stands_clear_and_can_be_walked_to() -> String:
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	var goal: Vector2i = Terrain.cell_at(NanaCase.RADIO_AT)
	var from: Vector2i = Terrain.cell_at(SecondCase.spot("ondine") + Vector2(0.0, 1.0))
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	var kept: bool = farm.dig_problem(goal) == QuillShip.dig_refusal()
	farm.free()
	if not kept or not QuillShip.covers(NanaCase.RADIO_AT):
		return "The radio should stand on the ship's kept ground, so nothing is built or dug under it."
	if fixed.get(goal, "QuillShip") != "QuillShip" or Terrain.is_near_water(goal):
		return "Something is in the radio's way at %s: %s" % [goal, fixed.get(goal, "water")]
	var hull_m: float = Vector2(QuillShip.SHIP_SIZE.x, QuillShip.SHIP_SIZE.z).length() / 2.0
	if NanaCase.RADIO_AT.distance_to(SecondCase.LANDING) < hull_m + 1.5:
		return "The radio touches the hull or a leg."
	for who: String in SecondCase.SPOTS:
		if NanaCase.RADIO_AT.distance_to(SecondCase.spot(who)) < 2.0:
			return "The radio crowds %s." % who
	for spot: Vector2 in [StarCase.SHIP_STAND, PingCase.CASE_AT, LiarCase.BOARD_AT]:
		if NanaCase.RADIO_AT.distance_to(spot) < 4.0:
			return "The radio crowds what the other parts left at %s." % spot
	# From the farm camera (south-east) the radio must not line up with the crew or the case.
	var across := Vector2(1.0, -1.0).normalized()
	var others: Array[Vector2] = [PingCase.CASE_AT, LiarCase.BOARD_AT]
	for who: String in SecondCase.SPOTS:
		others.append(SecondCase.spot(who))
	for other: Vector2 in others:
		if absf((NanaCase.RADIO_AT - other).dot(across)) < 1.4:
			return "Seen from the camera the radio stands before or behind %s." % other
	var queue: Array[Vector2i] = [from]
	var seen: Dictionary[Vector2i, bool] = { from: true }
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == goal:
			return ""
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + by
			if seen.has(next) or fixed.get(next, "QuillShip") != "QuillShip" or Terrain.is_near_water(next) \
					or Vector2(next - goal).length() * Terrain.CELL_M > 12.0:
				continue
			var step: float = Terrain.height(Vector2(next) * Terrain.CELL_M, {}, true) - Terrain.height(Vector2(cell) * Terrain.CELL_M, {}, true)
			if absf(step) <= Terrain.CELL_M:
				seen[next] = true
				queue.append(next)
	return "No way on foot from Ondine to the radio."


# --- The quest --------------------------------------------------------------------

func test_the_offer_waits_for_the_kindest_liar() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		QuestEngine.update(farm, farm.players_present(), true, {}, NanaCase.QUESTS)
		_walk(walkers, NanaCase.RADIO_AT)
		if NanaCase.open(farm) or farm.nana_call(HOST).ok or farm.second_secret.has(NanaCase.KEY) or farm.second_state.has(NanaCase.KEY):
			return "Nothing should happen before The Kindest Liar is done."
		_ask_for_it(farm)
		return "" if NanaCase.open(farm) and farm.nana_stage == "" else "Ondine should ask once it is done."
	, false)


func _through(road: String) -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var credits: float = farm.credits
		var stages: Array[String] = []
		var why: String = _play(farm, walkers, road, func() -> String:
			if stages.is_empty() or stages[-1] != farm.nana_stage:
				stages.append(farm.nana_stage)
			return NanaCase.problem(farm.second_state[NanaCase.KEY]) if farm.second_state.has(NanaCase.KEY) else "")
		if why != "":
			return why
		if stages != ["", "talk", road, "cave", "done"]:
			return "The quest should go one way only: %s" % [stages]
		var state: Dictionary = _book(farm)
		if int(farm.quest_state[NanaCase.QUEST_ID].done) < 0 or str(state.road) != road or not NanaCase.done(farm):
			return "The quest should be done."
		if farm.credits != credits:
			return "Neither way pays."
		if farm.nana_choose("park", HOST).ok or farm.nana_choose("chase", HOST).ok or farm.nana_look(HOST).ok or farm.nana_listen(HOST).ok:
			return "It is over, and the choice was made once."
		var keys: Array[String] = ["nana_hello", "nana_where", "chose_%s_nana" % road, "nana_echo", "nana_cave", "nana_kettle", "ondine_cave"]
		for who: String in ["ondine", "pim", "ballast"]:
			var said: String = "%s_%s" % [road, who]
			keys.append("%s_%d" % [said, int(state.held)] if said in NanaCase.COUNTED else said)
		for key: String in keys:
			if _phoned(farm, key) != 1:
				return "The phone should say '%s' once." % key
		var other: String = "chase" if road == "park" else "park"
		if _phoned(farm, other + "_ondine") != 0:
			return "The Quills' words should go with the road taken."
		var spots: Array = state.spots
		var secret: Dictionary = farm.second_secret[NanaCase.KEY]
		if spots.size() != NanaCase.stops(road) + 1 or NanaCase.cave_at(state) != NanaCase._at(secret.places[NanaCase.CAVE]):
			return "What stays is where she was, and the cave: %s" % [spots]
		if road == "park" and NanaCase.spot(state, 0) != NanaCase._at(secret.places[0]):
			return "The scarf should be where she parked."
		var view: Dictionary = NanaCase.view(farm)
		if str(view.step) != "done" or str(view.today) == "" or NanaCase.next_spot(farm.second_state) != {}:
			return "The radio should have something to say every day after."
		return ""
	)


func test_host_alone_asks_her_to_park() -> String:
	return _through("park")


func test_host_alone_chases_her() -> String:
	return _through("chase")


func test_the_two_roads_end_at_the_same_cave_and_leave_different_things() -> String:
	var caves: Array[Vector2] = []
	var left: Array[int] = []
	var said: Array[String] = []
	for road: String in NanaCase.ROADS:
		var why: String = _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
			farm.nana_call(HOST)
			# The cave is where it is before anybody chooses.
			var cave: Vector2 = NanaCase._at(farm.second_secret[NanaCase.KEY].places[NanaCase.CAVE])
			farm.second_state[NanaCase.KEY] = NanaCase.clean()
			var played: String = _play(farm, walkers, road)
			if NanaCase.cave_at(_book(farm)) != cave:
				return "Both roads should end at the same cave."
			caves.append(NanaCase.cave_at(_book(farm)))
			left.append((_book(farm).spots as Array).size())
			said.append(NanaCase.said_after(_book(farm), 1) + NanaCase.stays_line(_book(farm), 0))
			return played)
		if why != "":
			return why
	if not caves[0].is_finite() or not caves[1].is_finite():
		return "Both roads should end at the cave."
	return "" if left == [2, 4] and said[0] != said[1] else "A scarf on one post, or three flags: %s" % [left]


func test_a_wrong_answer_is_a_quarter_hour_and_a_hint() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		farm.nana_call(HOST)
		farm.nana_choose("park", HOST)
		var cost: float = NanaCase.WRONG_HOURS / GameClock.HOURS_PER_DAY
		var before: float = GameClock.elapsed_days
		if farm.nana_fix(HOST).ok or GameClock.elapsed_days != before:
			return "Nothing heard is nothing to call, and costs nothing."
		farm.nana_listen(HOST)
		var said: Dictionary = farm.nana_fix(HOST)
		if not said.ok or str(_book(farm).miss) != "short" or absf(GameClock.elapsed_days - before - cost) > 1.0e-6 or int(_book(farm).tries) != 1:
			return "Too few pings should cost a quarter of an hour."
		if not str(said.line).contains(SP811.number(NanaCase.fix_give(NanaCase.STITCH_PINGS), 1)) or NanaCase.view(farm).miss != said.line:
			return "The hint should say what three pings are good to: %s" % said.line
		# Listening on past the end of her row.
		var row: int = int(farm.second_secret[NanaCase.KEY].row)
		var heard: int = NanaCase.STITCH_PINGS
		while heard + NanaCase.STITCH_PINGS <= row:
			if int(_book(farm).left) != 0 or not farm.nana_listen(HOST).ok or str(_book(farm).miss) != "":
				return "Listening inside the row should be fine, and the row's length nobody's."
			heard += NanaCase.STITCH_PINGS
		before = GameClock.elapsed_days
		said = farm.nana_listen(HOST)
		var state: Dictionary = _book(farm)
		if not said.ok or str(state.miss) != "gone" or int(state.left) != row or not NanaCase.gone(state) or absf(GameClock.elapsed_days - before - cost) > 1.0e-6:
			return "Hearing her leave should cost a quarter of an hour and tell everybody her row."
		if not str(said.line).contains(SP811.integer(row)) or _phoned(farm, "nana_off") != 1:
			return "The hint should say when she left: %s" % said.line
		before = GameClock.elapsed_days
		if farm.nana_fix(HOST).ok or GameClock.elapsed_days != before or int(NanaCase.view(farm).still) != row:
			return "A fix with her leaving in it can't be called, and costs nothing more."
		if not farm.nana_listen(HOST).ok or (state.reads as Array).size() != NanaCase.STITCH_PINGS or int(state.row) != 1 or str(state.miss) != "":
			return "She parks again for another row."
		while (state.reads as Array).size() < NanaCase.park_most(row):
			farm.nana_listen(HOST)
		if str(state.miss) != "" or not farm.nana_fix(HOST).ok or int(state.fixes) != 1:
			return "A whole row heard and no more should be taken."
		return NanaCase.problem(state)
	) + _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.nana_call(HOST)
		farm.nana_choose("chase", HOST)
		farm.nana_listen(HOST)
		var state: Dictionary = _book(farm)
		var gone_s: int = int(state.gone)
		var ahead: int = NanaCase.right_ahead(gone_s)
		var cost: float = NanaCase.WRONG_HOURS / GameClock.HOURS_PER_DAY
		var tries: int = 0
		for wrong: Array in [[ahead - NanaCase.AHEAD_STEP_M, _circle(farm), "ahead_short"], [ahead + NanaCase.AHEAD_STEP_M, _circle(farm), "ahead_long"],
				[0, _circle(farm), "ahead_short"], [ahead, NanaCase.GIVE_MIN_M, "give_small"], [ahead, roundi(NanaCase.fix_give(NanaCase.QUICK_PINGS)), "give_small"],
				[ahead, NanaCase.GIVE_MAX_M, "give_big"]]:
			var before: float = GameClock.elapsed_days
			var said: Dictionary = farm.nana_aim(wrong[0], wrong[1], HOST)
			tries += 1
			if not said.ok or str(state.miss) != wrong[2] or int(state.tries) != tries or absf(GameClock.elapsed_days - before - cost) > 1.0e-6:
				return "A wrong aim should cost a quarter of an hour: %s" % [wrong]
			if str(said.line) == "" or str(said.line).contains("%") or int(state.fixes) != 0 or not (state.spots as Array).is_empty():
				return "A wrong aim should get a hint and find nothing: %s" % said.line
			if not str(said.line).contains(SP811.integer(gone_s)):
				return "The hint should say how long has gone: %s" % said.line
		if not farm.nana_aim(ahead, _circle(farm), HOST).ok or int(state.fixes) != 1 or str(state.miss) != "":
			return "The right aim is still open after any number of wrong ones."
		return NanaCase.problem(state)
	)


func test_the_host_checks_every_command() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		walkers.out.clear()
		if farm.nana_call(HOST).ok:
			return "Nothing works from the rover."
		_walk(walkers, NanaCase.RADIO_AT + Vector2(NanaCase.REACH_M + 1.0, 0.0))
		if farm.nana_call(HOST).ok:
			return "The radio is out of reach."
		_walk(walkers, NanaCase.RADIO_AT)
		for said: Dictionary in [farm.nana_choose("park", HOST), farm.nana_listen(HOST), farm.nana_fix(HOST), farm.nana_aim(33, 12, HOST), farm.nana_look(HOST),
				farm.nana_call("nobody"), farm.nana_call(farm.MANAGER_ID)]:
			if said.ok or str(said.line) == "" or said.size() != 2:
				return "Out of turn should be refused in words: %s" % said
		if farm.second_state.has(NanaCase.KEY) and _book(farm) != NanaCase.clean():
			return "A refusal changes nothing."
		if not farm.nana_call(HOST).ok or farm.nana_call(HOST).ok:
			return "The radio is answered once."
		for pick: String in ["", "stop", "PARK", "both"]:
			if farm.nana_choose(pick, HOST).ok or farm.nana_stage != "talk":
				return "There are two roads only: '%s'" % pick
		if farm.nana_listen(HOST).ok or farm.nana_aim(33, 12, HOST).ok or farm.nana_look(HOST).ok:
			return "Everything waits for the choice."
		if not farm.nana_choose("chase", HOST).ok or farm.nana_choose("park", HOST).ok or farm.nana_choose("chase", HOST).ok or str(_book(farm).road) != "chase":
			return "The choice is made once."
		if farm.nana_fix(HOST).ok or farm.nana_aim(33, 12, HOST).ok or farm.nana_look(HOST).ok:
			return "A chase has no long fix, and the aim waits for the quick one."
		if not farm.nana_listen(HOST).ok or farm.nana_listen(HOST).ok or (_book(farm).reads as Array).size() != NanaCase.QUICK_PINGS:
			return "A quick fix is taken once."
		var ahead: int = NanaCase.right_ahead(int(_book(farm).gone))
		for bad: Array in [[-11, 12], [ahead + 1, 12], [NanaCase.AHEAD_MAX_M + NanaCase.AHEAD_STEP_M, 12], [1 << 40, 12], [ahead, NanaCase.GIVE_MIN_M - 1],
				[ahead, NanaCase.GIVE_MAX_M + 1], [ahead, -3], [ahead, 1 << 40]]:
			if farm.nana_aim(bad[0], bad[1], HOST).ok or int(_book(farm).tries) != 0:
				return "Only the dials' clicks are answers, and anything else costs nothing: %s" % [bad]
		if not farm.nana_aim(ahead, _circle(farm), HOST).ok:
			return "The right aim should be taken."
		if farm.nana_listen(HOST).ok or farm.nana_aim(ahead, 12, HOST).ok or farm.nana_look(HOST).ok:
			return "The next fix waits until somebody has been to look, and looking is done there."
		_here(farm, walkers)
		_walk(walkers, NanaCase.here(_book(farm)) + Vector2(NanaCase.SPOT_REACH_M + 1.0, 0.0))
		if farm.nana_look(HOST).ok:
			return "Looking is done close up."
		_here(farm, walkers)
		if not farm.nana_look(HOST).ok or farm.nana_look(HOST).ok:
			return "A place is looked at once."
		_walk(walkers, NanaCase.RADIO_AT)
		if farm.nana_listen(HOST).ok:
			return "The next quick fix is taken from where she was, not from the ship."
		_here(farm, walkers)
		FarmCommands.guest = true
		var guests: Dictionary = NanaCase.listen(farm, HOST)
		FarmCommands.guest = false
		return "" if not guests.ok and (_book(farm).reads as Array).is_empty() and NanaCase.problem(_book(farm)) == "" else "A guest decides nothing."
	)


# --- Saves ------------------------------------------------------------------------

func _again(farm: GameStateScript) -> String:
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	if farm.farm_dict_problem(saved) != "":
		return farm.farm_dict_problem(saved)
	var state: Dictionary = farm.second_state.duplicate(true)
	var secret: Dictionary = farm.second_secret.duplicate(true)
	var stage: String = farm.nana_stage
	farm.farm_from_dict(saved)
	farm.update_quests_on_load()
	return "" if farm.second_state == state and farm.second_secret == secret and farm.nana_stage == stage else "Something was lost."


func test_every_stage_loads() -> String:
	var seen: Dictionary = {}
	for road: String in NanaCase.ROADS:
		var why: String = _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
			return _play(farm, walkers, road, func() -> String:
				seen["%s %s" % [farm.nana_stage, NanaCase.step(_book(farm))]] = true
				var said: String = _again(farm)
				return said if said == "" else "At '%s' (%s): %s" % [NanaCase.step(_book(farm)), road, said]))
		if why != "":
			return why
	for want: String in [" call", "talk choose", "park listen", "park look", "chase listen", "chase aim", "chase look", "cave cave", "done done"]:
		if not seen.has(want):
			return "The test never got to '%s': %s" % [want, seen.keys()]
	# And with a miss in it, on either road.
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.nana_call(HOST)
		farm.nana_choose("park", HOST)
		farm.nana_listen(HOST)
		farm.nana_fix(HOST)
		var said: String = _again(farm)
		for _i: int in NanaCase.ROW_MAX / NanaCase.STITCH_PINGS + 1:
			if said == "" and not NanaCase.gone(_book(farm)):
				farm.nana_listen(HOST)
				said = _again(farm)
		if said == "" and not NanaCase.gone(_book(farm)):
			return "She should have left by now."
		farm.nana_listen(HOST)
		return said if said != "" else _again(farm)
	) + _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.nana_call(HOST)
		farm.nana_choose("chase", HOST)
		farm.nana_listen(HOST)
		farm.nana_aim(0, NanaCase.GIVE_MAX_M, HOST)
		return _again(farm) if str(_book(farm).miss) != "" else "That should have been a miss."
	)


func test_a_farm_from_before_this_quest_loads_and_is_asked() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		_part_four_done(farm)
		var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if (old.second_state as Dictionary).has(NanaCase.KEY) or (old.second_secret as Dictionary).has(NanaCase.KEY):
			return "A farm that hasn't got to it saves nothing of it."
		old["quests_known"] = QuestEngine.all_ids().filter(func(id: String) -> bool: return id != NanaCase.QUEST_ID)
		if farm.farm_dict_problem(old) != "":
			return farm.farm_dict_problem(old)
		farm.farm_from_dict(old)
		farm.update_quests_on_load()
		return "" if NanaCase.open(farm) and farm.nana_stage == "" else "An old farm that is done with The Kindest Liar should be asked."
	, false)


func test_pings_with_no_secret_are_heard_again_and_places_stay() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		farm.nana_call(HOST)
		farm.nana_choose("chase", HOST)
		farm.nana_listen(HOST)
		farm.nana_aim(NanaCase.right_ahead(int(_book(farm).gone)), _circle(farm), HOST)
		_here(farm, walkers)
		farm.nana_look(HOST)
		farm.nana_listen(HOST)
		var first: Vector2 = NanaCase.spot(_book(farm), 0)
		farm.second_secret.erase(NanaCase.KEY)
		farm.update_quests_on_load()
		var state: Dictionary = _book(farm)
		if not (state.reads as Array).is_empty() or int(state.gone) != 0 or _phoned(farm, "pim_again") != 1 or NanaCase.problem(state) != "":
			return "Pings of somewhere nobody knows should be heard again."
		if not farm.nana_listen(HOST).ok or NanaCase._at(farm.second_secret[NanaCase.KEY].places[0]) != first or NanaCase.spot(state, 0) != first:
			return "A place that has been found stays where it is."
		farm.update_quests_on_load()
		return "" if (state.reads as Array).size() == NanaCase.QUICK_PINGS and _phoned(farm, "pim_again") == 1 else "A sound farm should be left alone."
	) + _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _play(farm, walkers, "park")
		var state: Dictionary = _book(farm)
		var cave: Vector2 = NanaCase.cave_at(state)
		farm.second_secret.erase(NanaCase.KEY)
		var secret: Dictionary = NanaCase.ensure_secret(farm)
		if NanaCase._at(secret.places[NanaCase.CAVE]) != cave or NanaCase._at(secret.places[0]) != NanaCase.spot(state, 0) or NanaCase.secret_problem(secret) != "":
			return "The cave and the post stay where everybody saw them."
		return why
	)


func test_bad_saves_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.nana_call(HOST)
		farm.nana_choose("chase", HOST)
		farm.nana_listen(HOST)
		farm.nana_aim(0, NanaCase.GIVE_MAX_M, HOST)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var good: Dictionary = saved.second_state[NanaCase.KEY]
		for change: Dictionary in [{ "called": false }, { "called": 1 }, { "road": "" }, { "road": "park" }, { "road": "home" }, { "road": 2 }, { "row": 1 }, { "row": -1 },
				{ "row": 0.5 }, { "reads": [] }, { "reads": [NAN, 1.0] }, { "reads": [12.0, "a"] }, { "reads": [1.0] }, { "reads": [1.0, 2.0, 3.0] }, { "reads": [1.0e9, 2.0] },
				{ "reads": "x" }, { "left": 30 }, { "left": 3 }, { "left": NAN }, { "gone": 0 }, { "gone": 5 }, { "gone": -3 }, { "gone": 3.5 }, { "fixes": 1 }, { "fixes": 4 },
				{ "fixes": -1 }, { "fixes": INF }, { "spots": [[1.0, 2.0]] }, { "spots": [[1.0]] }, { "spots": "x" }, { "seen": 1 }, { "seen": 0.5 }, { "done": true },
				{ "done": 1 }, { "miss": "" , "reads": []}, { "miss": "because" }, { "miss": "short" }, { "miss": "gone" }, { "tries": 0 }, { "tries": -1 }, { "tries": 0.5 },
				{ "tries": INF }, { "spots": [[NAN, 1.0]], "fixes": 1 }, { "spots": [[1.0, 9000.0]], "fixes": 1 }]:
			var bad: Dictionary = saved.duplicate(true)
			(bad.second_state[NanaCase.KEY] as Dictionary).merge(change, true)
			if bad.second_state[NanaCase.KEY] != good and farm.farm_dict_problem(bad) == "":
				return "This should be refused: %s" % change
		for change: Dictionary in [{ "places": [] }, { "places": "x" }, { "places": [[1.0, 2.0], [3.0, 4.0], [5.0, 6.0], [NAN, 1.0]] }, { "speeds": [11.0] },
				{ "speeds": [11.0, 11.0, 99.0] }, { "speeds": [11.0, NAN, 11.0] }, { "speeds": [11.0, "a", 11.0] }, { "row": 3 }, { "row": 99 }, { "row": 31.5 }, { "salt": 0 },
				{ "salt": -5 }, { "salt": "x" }, { "more": 1 }]:
			var bad: Dictionary = saved.duplicate(true)
			(bad.second_secret[NanaCase.KEY] as Dictionary).merge(change, true)
			if farm.farm_dict_problem(bad) == "":
				return "A bad secret should be refused: %s" % change
		for key: String in NanaCase.clean():
			var short: Dictionary = saved.duplicate(true)
			(short.second_state[NanaCase.KEY] as Dictionary).erase(key)
			if farm.farm_dict_problem(short) == "":
				return "A missing '%s' should be refused." % key
		var odd: Dictionary = saved.duplicate(true)
		odd.second_state[NanaCase.KEY] = [1, 2]
		if farm.farm_dict_problem(odd) == "":
			return "A log that is no dictionary should be refused."
		return farm.farm_dict_problem(saved)
	)


func test_no_quests_call_in_the_load() -> String:
	var text: String = FileAccess.get_file_as_string("res://scripts/quest/nana_case.gd")
	return "" if not text.contains("_quests(") and not text.contains("farm_from_dict") else "The load should not offer quests."


# --- Words and the world -----------------------------------------------------------

func test_every_line_named_in_the_scripts_exists() -> String:
	var find := RegEx.create_from_string("(?:NanaCase\\.line|[^_a-z.]line)\\(\"([a-z_0-9]*[a-z0-9])\"")
	var seen: int = 0
	for path: String in ["res://scripts/quest/nana_case.gd", "res://scripts/ui/nana_ui.gd", "res://scripts/world/nana_world.gd", "res://scripts/main_farm.gd"]:
		for hit: RegExMatch in find.search_all(FileAccess.get_file_as_string(path)):
			if path.ends_with("main_farm.gd") and not hit.get_string(0).begins_with("NanaCase"):
				continue
			seen += 1
			if NanaCase.line(hit.get_string(1)) == "":
				return "%s uses a line that isn't there: %s" % [path, hit.get_string(1)]
	var names: Array[String] = ["name_post", "name_cave", "sign_post", "sign_cave", "seen_post", "looked_post", "nana_cave", "nana_kettle", "ondine_cave"]
	for miss: String in NanaCase.MISSES:
		names.append("miss_" + miss)
	for odd: String in NanaCase.ODD:
		for key: String in ["name_", "sign_", "seen_", "looked_"]:
			names.append(key + odd)
	for fix: int in NanaCase.FIXES:
		names.append("chase_fixed_%d" % fix)
	for road: String in NanaCase.ROADS:
		for key: String in ["%s_ballast", "%s_ondine", "%s_pim", "chosen_%s", "chose_%s_nana", "chose_%s_pim", "ui_%s", "ui_%s_note", "ui_done_%s"]:
			names.append(key % road)
		for day: int in NanaCase.AFTER_LINES:
			names.append("after_%s_%d" % [road, day])
	for key: String in NanaCase.COUNTED:
		names.erase(key)
		for count: int in NanaCase.FIXES + 1:
			names.append("%s_%d" % [key, count])
	names.append_array(["fixed_chase", "fixed_chase_out", "chase_out_ballast"])
	for name: String in names:
		if NanaCase.line(name) == "":
			return "No line " + name
	for key: String in ["npcs/ondine/quests/nana_at_large_offer", "npcs/ondine/quests/nana_at_large_done"]:
		if str(DataManager.get_value(&"dialogue_dispatches", key, "")) == "":
			return "Ondine has no words for " + key
	return "" if seen > 40 else "Only %d lines found." % seen


func test_the_quest_names_the_key_and_the_pad_button() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var device: Controls.Device = Controls.last_device
		var pad: bool = Controls.pad_present_override
		Controls.pad_present_override = true
		var said: Array[String] = []
		for now: Controls.Device in [Controls.Device.KEY, Controls.Device.PAD]:
			Controls.last_device = now
			Controls.reset_shown()
			for row: Dictionary in QuestLog.of(farm, HOST)[QuestLog.OPEN]:
				if row.id == NanaCase.QUEST_ID:
					said.append(QuestLog.step_text(row))
		Controls.last_device = device
		Controls.pad_present_override = pad
		Controls.reset_shown()
		if said.size() != 2 or not said[0].contains("[%s]" % Controls.key_label(&"interact")) or not said[1].contains("[%s]" % Controls.pad_label(&"interact")):
			return "The step should name the key, and the button on a pad: %s" % [said]
		return ""
	)


func test_the_map_knows_where_every_step_is() -> String:
	var steps: Dictionary = DataManager.get_value(&"quest_places", "steps/" + NanaCase.QUEST_ID, {})
	for row: Dictionary in DataManager.get_value(&"quests", "quests", []):
		if row.get("id") == NanaCase.QUEST_ID:
			for step: Dictionary in row.steps:
				if steps.get(step.id) not in ["nana_radio", "nana_next"]:
					return "Step '%s' should be at the radio or where she was." % step.id
				for stage: String in step.is:
					if stage not in NanaCase.STAGES:
						return "Step '%s' waits for a stage there isn't: %s" % [step.id, stage]
			return "" if row.gates == { "quest_done": NanaCase.BEFORE } and not (row.rewards as Dictionary).has("credits") else "It follows The Kindest Liar and pays nothing."
	return "The quest is not in the table."


func test_e_is_the_radio_then_the_places_then_what_stays() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var use: Dictionary = NanaCase.use_at(farm.second_state, NanaCase.RADIO_AT)
		if use.get("nana") != "radio" or use.verb != NanaCase.line("verb_answer") or NanaCase.next_spot(farm.second_state).at != NanaCase.RADIO_AT:
			return "E at the radio answers it."
		if not NanaCase.use_at(farm.second_state, NanaCase.RADIO_AT + Vector2(9.0, 0.0)).is_empty() or not NanaCase.use_at(farm.second_state, Vector2.INF).is_empty():
			return "Nothing to use away from the radio."
		farm.nana_call(HOST)
		farm.nana_choose("chase", HOST)
		farm.nana_listen(HOST)
		farm.nana_aim(NanaCase.right_ahead(int(_book(farm).gone)), _circle(farm), HOST)
		var first: Vector2 = NanaCase.spot(_book(farm), 0)
		var next: Dictionary = NanaCase.next_spot(farm.second_state)
		if NanaCase.use_at(farm.second_state, first).get("nana") != "look" or next.at != first or next.name != NanaCase.line("name_track"):
			return "E at the place just found looks at it, and the hint points there."
		_here(farm, walkers)
		farm.nana_look(HOST)
		use = NanaCase.use_at(farm.second_state, first)
		if use.get("nana") != "radio" or use.verb != NanaCase.line("verb_set") or NanaCase.use_at(farm.second_state, NanaCase.RADIO_AT).get("nana") != "radio":
			return "The next fix is taken with the hand set, where she was."
		var why: String = ""
		for _fix: int in 2:
			_here(farm, walkers)
			farm.nana_listen(HOST)
			farm.nana_aim(NanaCase.right_ahead(int(_book(farm).gone)), _circle(farm), HOST)
			_here(farm, walkers)
			farm.nana_look(HOST)
		use = NanaCase.use_at(farm.second_state, first)
		if use.get("nana") != "sign" or NanaCase.stays_line(_book(farm), int(use.index)) != NanaCase.line("sign_track"):
			why = "A flag stays where she was, and can be read."
		var cave: Vector2 = NanaCase.cave_at(_book(farm))
		use = NanaCase.use_at(farm.second_state, cave)
		if use.get("nana") != "look" or use.verb != NanaCase.line("verb_cave") or NanaCase.next_spot(farm.second_state).name != NanaCase.line("name_cave"):
			why = "E at the cave's mouth listens."
		_here(farm, walkers)
		farm.nana_look(HOST)
		use = NanaCase.use_at(farm.second_state, cave)
		if use.get("nana") != "sign" or NanaCase.stays_line(_book(farm), int(use.index)) != NanaCase.line("sign_cave"):
			why = "The cave still hums when it is over."
		return why
	)


func test_the_looks_keep_their_dressing_off_her_places() -> String:
	var state: Dictionary = NanaCase.clean()
	if not NanaCase.kept_cells(state).is_empty():
		return "Nothing is kept before a place is on the map."
	state.road = "park"
	state.spots = [[40.0, 60.0], [90.0, 20.0]]
	var kept: Array[Vector2i] = NanaCase.kept_cells(state)
	if not kept.has(Terrain.cell_at(Vector2(40.0, 60.0))) or not kept.has(Terrain.cell_at(Vector2(90.0, 20.0))):
		return "Both the post and the cave's mouth are kept clear."
	return "" if kept.size() == 9 + 25 else "The cave's mouth keeps more ground than the post."


## Sets the quick fix everybody has heard so that the honest circle holds her, or just misses.
func _nudge(farm: GameStateScript, inside: bool) -> void:
	var state: Dictionary = _book(farm)
	var hop: float = NanaCase.hop_m(farm, farm.second_secret[NanaCase.KEY], int(state.fixes))
	var mean: float = hop - NanaCase.right_ahead(int(state.gone)) + (0.0 if inside else _circle(farm) + 3.0)
	state.reads = [mean - 1.0, mean + 1.0]


func test_an_honest_circle_that_misses_is_a_pass_and_is_said_so() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		farm.nana_call(HOST)
		farm.nana_choose("chase", HOST)
		for fix: int in NanaCase.FIXES:
			_here(farm, walkers)
			farm.nana_listen(HOST)
			_nudge(farm, fix != 1)
			var secret: Dictionary = farm.second_secret[NanaCase.KEY]
			var holds: bool = NanaCase.circle_holds(farm, secret, _book(farm), NanaCase.right_ahead(int(_book(farm).gone)), _circle(farm))
			if holds != (fix != 1):
				return "Fix %d: the host should work out whether the circle holds her." % fix
			var said: Dictionary = farm.nana_aim(NanaCase.right_ahead(int(_book(farm).gone)), _circle(farm), HOST)
			var name: String = NanaCase.name_of(fix, "chase")
			if not said.ok or str(_book(farm).miss) != "" or int(_book(farm).fixes) != fix + 1:
				return "Fix %d: an honest circle is a pass, in or out: %s" % [fix, said.line]
			if said.line != PlayerText.clean(NanaCase.line("fixed_chase" if holds else "fixed_chase_out") % name) and said.line != NanaCase.line("fixed_chase" if holds else "fixed_chase_out") % name:
				return "Fix %d: the reply should say whether she was in it: %s" % [fix, said.line]
			if int(_book(farm).held) != (fix + 1 if fix < 1 else fix) or _phoned(farm, "chase_out_ballast") != (0 if fix < 1 else 1):
				return "Fix %d: the count of circles that held her should be true." % fix
			_here(farm, walkers)
			farm.nana_look(HOST)
		_here(farm, walkers)
		if not farm.nana_look(HOST).ok or not NanaCase.done(farm):
			return "Two circles in three still finds her."
		var state: Dictionary = _book(farm)
		if not NanaCase.done_lines(state).has(NanaCase.line("chase_ondine_2")) or NanaCase.said_after(state, 2) != NanaCase.line("after_chase_2_2"):
			return "The Quills should say two of the three."
		var bad: Dictionary = state.duplicate(true)
		bad.held = 4
		var none: Dictionary = NanaCase.clean()
		none.called = true
		none.held = 1
		if NanaCase.problem(state) != "" or NanaCase.problem(bad) == "" or NanaCase.problem(none) == "":
			return "A save can't hold more circles than were sent."
		return "" if NanaCase.line("chase_ondine_3") != NanaCase.line("chase_ondine_2") else "The lines should differ by the count."
	)


func test_a_hint_with_no_secret_is_dropped_so_the_save_loads_again() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.nana_call(HOST)
		farm.nana_choose("chase", HOST)
		farm.nana_listen(HOST)
		farm.nana_aim(0, _circle(farm), HOST)
		if str(_book(farm).miss) != "ahead_short":
			return "Aiming at where she was should be a hint."
		farm.second_secret.erase(NanaCase.KEY)
		farm.update_quests_on_load()
		var state: Dictionary = _book(farm)
		if str(state.miss) != "" or not (state.reads as Array).is_empty() or NanaCase.problem(state) != "":
			return "With the pings gone the hint goes too, and the farm loads again: " + NanaCase.problem(state)
		return "" if farm.nana_listen(HOST).ok else "She can be heard again."
	)


func test_a_fix_is_measured_from_where_the_place_before_really_is() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		farm.nana_call(HOST)
		farm.nana_choose("chase", HOST)
		farm.nana_listen(HOST)
		farm.nana_aim(NanaCase.right_ahead(int(_book(farm).gone)), _circle(farm), HOST)
		var state: Dictionary = _book(farm)
		var secret: Dictionary = farm.second_secret[NanaCase.KEY]
		# Somebody had built on it, so it went on the map a little way off.
		var moved: Vector2 = NanaCase.spot(state, 0) + Vector2(9.0, -6.0)
		state.spots[0] = [moved.x, moved.y]
		var hop: float = moved.distance_to(NanaCase.place_now(farm, secret, 1))
		if absf(NanaCase.hop_m(farm, secret, 1) - hop) > 0.001 or NanaCase.listened_from(farm, secret, 1) != moved:
			return "The next fix is taken from where the place is on the map."
		_here(farm, walkers)
		farm.nana_look(HOST)
		_here(farm, walkers)
		farm.nana_listen(HOST)
		var out: float = absf(NanaCase.mean_m(state.reads) + NanaCase.right_ahead(int(state.gone)) - hop)
		return "" if out <= NanaCase.right_give(int(state.gone)) * 2.0 else "The pings should be of the real distance: %f m out." % out
	)


# --- What stands on the ground (slice 651) -----------------------------------------------------

const Sites: GDScript = preload("res://tests/test_star_case.gd")


func test_the_radio_and_every_place_stand_on_the_ground() -> String:
	var spots: Array = [[20.0, 30.0], [35.0, 31.0], [36.0, -30.0], [50.0, 40.0]]
	var why: String = ""
	for road: String in NanaCase.ROADS:
		for done: bool in [false, true]:
			var count: int = NanaCase.stops(road) + 1
			var state: Dictionary = NanaCase.clean()
			state.merge({ "called": true, "road": road, "spots": spots.slice(0, count), "fixes": count, "seen": NanaCase.stops(road) if done else 0, "done": done }, true)
			if why == "":
				why = Sites.in_story([NanaCase.QUEST_ID] as Array[String], { NanaCase.KEY: state }, _nana_stands.bind(road, state))
	return why


static func _nana_stands(road: String, state: Dictionary) -> String:
	var site: NanaWorld = NanaWorld.build()
	var again: NanaWorld = NanaWorld.build()
	var why: String = Sites.same_again(site, again)
	again.free()
	if why == "":
		why = Sites.stands_at(site._radio, NanaCase.RADIO_AT, Vector2(1.1, 0.9))
	# The dish on its stick and the call light are the radio's, and near its top.
	var room: AABB = Sites.room_of(site._radio)
	var dish: Array = Sites.shapes_of(site._radio).filter(func(mesh: MeshInstance3D) -> bool: return maxf(mesh.get_aabb().size.x, mesh.get_aabb().size.z) > 0.6 and mesh.position.y > 1.3)
	if why == "" and (dish.size() != 1 or site._light.get_parent() != site._radio or not room.has_point(Sites.place_of(site._light).origin)):
		why = "The radio should keep its one dish and its light."
	if why == "" and site._places.get_child_count() != (state.spots as Array).size():
		why = "Each place found should stand once, not %d." % site._places.get_child_count()
	for index: int in site._places.get_child_count():
		var cave: bool = index >= NanaCase.stops(road)
		var piece: Node3D = site._places.get_child(index)
		if why == "":
			why = Sites.stands_at(piece, NanaCase.spot(state, index), Vector2(3.4, 2.4) if cave else Vector2(1.0, 0.8), 0.0, 1.0 if cave else 0.25)
		if why == "" and cave:
			why = _heap(piece, bool(state.done))
	site.free()
	return why


## Four round rocks and one round dark way in under the lintel, and the kettle's light and
## three puffs of steam once she is found.
static func _heap(piece: Node3D, kettle: bool) -> String:
	var rocks: int = 0
	var small: int = 0
	var ways_in: int = 0
	for mesh: MeshInstance3D in Sites.shapes_of(piece):
		var ball: bool = mesh.mesh is SphereMesh
		rocks += int(ball and (mesh.mesh as SphereMesh).radius > 1.0)
		small += int(ball and (mesh.mesh as SphereMesh).radius < 0.5)
		ways_in += int(mesh.mesh is CylinderMesh and mesh.position.distance_to(Vector3(0.0, 1.0, -0.55)) < 0.1)
	if rocks != 4 or ways_in != 1 or small != (4 if kettle else 0):
		return "The cave should be a heap of four rocks with one way in: %d rocks, %d ways in, %d lights and puffs." % [rocks, ways_in, small]
	var room: AABB = Sites.room_of(piece)
	return "" if room.end.y - piece.position.y > 2.0 and room.end.y - piece.position.y < 3.5 else "The heap is %.2f m tall." % (room.end.y - piece.position.y)


func test_nana_and_her_chair_stand_by_the_ship() -> String:
	var state: Dictionary = EchoCase.clean()
	state.met = true
	return Sites.in_story([EchoCase.QUEST_ID] as Array[String], { EchoCase.KEY: state }, func() -> String:
		var site: NanaHome = NanaHome.build()
		var again: NanaHome = NanaHome.build()
		var chair: Node3D = site.get_node("NanaChair")
		var why: String = "" if Sites.parts_of(chair) == Sites.parts_of(again.get_node("NanaChair")) and Sites.parts_of(site).size() == Sites.parts_of(again).size() else "Her corner should be built the same the second time."
		again.free()
		if why == "":
			why = Sites.stands_at(site._piece, EchoCase.NANA_AT, Vector2(0.6, 0.6))
		if why == "":
			why = Sites.stands_at(chair, EchoCase.NANA_AT + Vector2(-1.15, 0.1), Vector2(0.7, 0.6))
		if why == "" and (site._solid.get_parent() != site._piece or site.find_children("*", "CollisionObject3D", true, false).size() != 1):
			why = "Only Nana herself is solid."
		site.free()
		return why
	)

extends "res://tests/coop_net.gd"
## Three Rings (slice 455): what a call's time is worth, where the rings cross, where the pod
## may be, the commands, the quest and saves.

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 455
const BEFORE: String = "who_is_lost"
## Well spread: whatever is inside them has a post on every side.
const CORNERS: Array[Vector2] = [Vector2(-60, -85), Vector2(95, -85), Vector2(95, 95), Vector2(-60, 95)]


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
		# The same pod every run: a new one each time is out of reach of three posts now and then.
		SecondCase.ensure_secret(farm)[PingCase.KEY] = PingCase.draw_secret(farm, SEED)
		_ask_for_it(farm)
	var result: Variant = body.call(farm, walkers)
	commands.free()
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	return result if result is String else "The test stopped early."


static func _part_two_done(farm: Node) -> void:
	farm.quest_state[BEFORE] = { "accepted": 5, "steps_done": ["borrow", "ship", "datum", "answer"], "base": {}, "shown": {}, "players": [], "done": 5 }


func _ask_for_it(farm: GameStateScript) -> void:
	_part_two_done(farm)
	QuestEngine.update(farm, farm.players_present(), true, {}, PingCase.QUESTS)


func _walk(walkers: Node, at: Vector2, who: String = HOST) -> void:
	walkers.stand(who, Vector3(at.x, 0.0, at.y))


## A pod at `at` that takes `extra` longer than its plate says.
static func _secret(at: Vector2, extra: float = 0.18, salt: int = 77) -> Dictionary:
	return { "pod": [at.x, at.y], "delay": PingCase.PLATE_US + extra, "salt": salt }


static func _posts(secret: Dictionary, spots: Array) -> Array:
	return spots.map(func(at: Vector2) -> Array: return [at.x, at.y, PingCase.reading(secret, at)])


## The knob where the rings come nearest to meeting, found as a player finds it.
static func _best_knob(posts: Array) -> float:
	var best: float = PingCase.PLATE_US
	var least: float = INF
	for i: int in range(roundi(PingCase.PLATE_US * 100.0), roundi(PingCase.KNOB_MAX_US * 100.0) + 1):
		var off: float = PingCase.crossing(posts, i / 100.0).off
		if off < least:
			least = off
			best = i / 100.0
	return best


## Borrows, puts posts at `spots`, turns the knob until they meet and marks the crossing.
func _to_mark(farm: GameStateScript, walkers: Node, spots: Array = CORNERS.slice(0, 3)) -> String:
	_walk(walkers, PingCase.CASE_AT)
	var said: Dictionary = farm.ping_borrow(HOST)
	if not said.ok:
		return said.line
	for at: Vector2 in spots:
		_walk(walkers, at)
		said = farm.ping_post(PingCase.NEXT, HOST)
		if not said.ok:
			return said.line
	var posts: Array = PingCase.of(farm.second_state).posts
	var delay: float = _best_knob(posts)
	said = farm.ping_knob(delay, HOST)
	if not said.ok:
		return said.line
	var at: Vector2 = PingCase.crossing(posts, delay).at
	said = farm.ping_mark(at.x, at.y, HOST)
	return "" if said.ok else str(said.line)


func _look_at_mark(farm: GameStateScript, walkers: Node) -> Dictionary:
	_walk(walkers, PingCase._at(PingCase.of(farm.second_state).mark) + Vector2(1.0, 0.5))
	return farm.ping_look(HOST)


func _phoned(farm: GameStateScript, key: String) -> int:
	var want: String = PlayerText.clean(PingCase.line(key)).get_slice("%s", 0)
	return farm.phone_log.filter(func(entry: Variant) -> bool: return str(entry).contains(want)).size()


# --- The numbers ------------------------------------------------------------------

func test_a_microsecond_there_and_back_is_150_m() -> String:
	if absf(PingCase.ring_m(PingCase.PLATE_US + 1.0, PingCase.PLATE_US) - 149.9) > 0.1:
		return "One microsecond there and back should be about 150 m."
	if absf(PingCase.time_us(149.9, 0.5) - 1.5) > 0.001:
		return "Time and distance should undo each other."
	if PingCase.ring_u_m() < 2.0 or PingCase.ring_u_m() > 4.0:
		return "A ring should be good to about 3 m: %.2f" % PingCase.ring_u_m()
	for extra: float in [PingCase.EXTRA_MIN_US, PingCase.EXTRA_MAX_US]:
		var metres: float = extra * PingCase.C_M_PER_US / 2.0
		if metres < 14.9 or metres > 40.0:
			return "The pod's extra delay should be worth 15 to 40 m: %.1f" % metres
	return ""


func test_the_same_spot_always_reads_the_same() -> String:
	var secret: Dictionary = _secret(Vector2(50, 40))
	var different: bool = false
	for i: int in 60:
		var at := Vector2(i * 1.5 - 40.0, -30.0 + i)
		var read: float = PingCase.reading(secret, at)
		if read != PingCase.reading(secret, at):
			return "Calling twice from one spot should give one time."
		var off: float = absf(PingCase.ring_m(read, float(secret.delay)) - at.distance_to(Vector2(50, 40)))
		if off > PingCase.ring_u_m():
			return "A ring should be as thick as its error can be: %.2f m off." % off
		different = different or off > 0.3
	return "" if different else "The readings should have some give in them."


func test_right_delay_meets_and_plate_does_not() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		for world_seed: int in range(1, 41):
			farm.set_world_seed(world_seed)
			var secret: Dictionary = PingCase.draw_secret(farm, world_seed)
			var pod: Vector2 = PingCase._at(secret.pod)
			var posts: Array = _posts(secret, CORNERS)
			if PingCase.meet(posts, PingCase.PLATE_US) or float(PingCase.crossing(posts, PingCase.PLATE_US).off) <= PingCase.MEET_M:
				return "Seed %d: with the plate's delay the rings meet." % world_seed
			var delay: float = _best_knob(posts)
			var cross: Dictionary = PingCase.crossing(posts, delay)
			var give: float = PingCase.give_m(posts, cross.at)
			if not PingCase.meet(posts, delay) or absf(delay - float(secret.delay)) > 0.0401:
				return "Seed %d: the rings should meet near the real delay: %.1f m off." % [world_seed, cross.off]
			if give > PingCase.NEAR_M or (cross.at as Vector2).distance_to(pod) > give:
				return "Seed %d: the crossing is %.1f m from the pod, and stated good to %.1f m." % [world_seed, (cross.at as Vector2).distance_to(pod), give]
		return ""
	)


func test_three_posts_that_meet_find_the_pod() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var told: int = 0
		for world_seed: int in range(1, 41):
			farm.set_world_seed(world_seed)
			var secret: Dictionary = PingCase.draw_secret(farm, world_seed)
			for skip: int in 4:
				var spots: Array = CORNERS.duplicate()
				spots.remove_at(skip)
				var posts: Array = _posts(secret, spots)
				var delay: float = snappedf(float(secret.delay), PingCase.KNOB_STEP_US)
				if not PingCase.meet(posts, delay):
					continue
				told += 1
				var cross: Vector2 = PingCase.crossing(posts, delay).at
				if cross.distance_to(PingCase._at(secret.pod)) > clampf(PingCase.give_m(posts, cross), PingCase.NEAR_M, PingCase.WIDE_M):
					return "Seed %d without post %d: rings that meet at the right delay should find the pod." % [world_seed, skip + 1]
		return "" if told > 80 else "Most sets of three spread posts should do: %d of 160." % told
	)


func test_posts_in_a_line_have_a_mirror_answer() -> String:
	var secret: Dictionary = _secret(Vector2(55, 48))
	var posts: Array = _posts(secret, [Vector2(-30, 0), Vector2(20, 0), Vector2(75, 0)])
	var along: Dictionary = PingCase.in_line(posts)
	if along.is_empty():
		return "Three posts in a row are in a line."
	var other: Vector2 = PingCase.mirror(posts, Vector2(55, 48))
	if other.distance_to(Vector2(55, -48)) > 0.1:
		return "The mirror spot is on the other side: %s" % other
	for at: Vector2 in [Vector2(55, 48), other]:
		if PingCase.off_m(posts, float(secret.delay), at) > PingCase.MEET_M:
			return "Both spots should be on every ring."
	var state: Dictionary = PingCase.clean()
	state.lent = true
	state.posts = posts
	if PingCase.line_line(state) != PingCase.line("in_line"):
		return "The map should say the posts are in a line."
	posts.append([20.0, 80.0, PingCase.reading(secret, Vector2(20, 80))])
	if not PingCase.in_line(posts).is_empty() or PingCase.off_m(posts, float(secret.delay), other) < 20.0 or PingCase.line_line(state) != "":
		return "A post off to the side should settle it."
	return ""


func test_posts_on_one_side_do_not_claim_to_meet() -> String:
	var secret: Dictionary = _secret(Vector2(85, 85))
	var state: Dictionary = PingCase.clean()
	state.lent = true
	state.posts = _posts(secret, [Vector2(0, 30), Vector2(15, 10), Vector2(35, 0)])
	state.delay = 0.68
	if PingCase.meet(state.posts, 0.68) or not PingCase.rings_line(state).ends_with(PingCase.line("rings_slant")):
		return "Posts all on one side should be told so: " + PingCase.rings_line(state)
	state.mark = [85.0, 85.0]
	if not PingCase.mark_line(state).contains(PingCase.line("mark_wide")) or not PingCase.mark_line(state).ends_with(PingCase.line("settle_fourth")):
		return "A smear should ask for the fourth post before the walk: " + PingCase.mark_line(state)
	state.posts = _posts(secret, CORNERS)
	state.delay = _best_knob(state.posts)
	return "" if PingCase.rings_line(state).ends_with(PingCase.line("rings_meet")) else PingCase.rings_line(state)


## Posts at random over the farm, at least 60 m from each other.
static func _scattered(rng: RandomNumberGenerator, count: int) -> Array:
	var spots: Array = []
	while spots.size() < count:
		var at := Vector2(rng.randf_range(-100.0, 100.0), rng.randf_range(-100.0, 100.0)).snappedf(0.1)
		if spots.all(func(other: Vector2) -> bool: return other.distance_to(at) >= 60.0):
			spots.append(at)
		elif rng.randi() % 50 == 0:
			spots.clear()
	return spots


## 200 pods, played as the panel says: the smallest miss it shows, then where the rings cross.
## Three posts are three unknowns, so this is what the stated give-or-take is worth.
func test_the_stated_give_holds_the_pod() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var began: int = Time.get_ticks_msec()
		var rng := RandomNumberGenerator.new()
		rng.seed = SEED
		var tally: Dictionary = {}
		var clicks: int = roundi((PingCase.KNOB_MAX_US - PingCase.PLATE_US) / PingCase.KNOB_STEP_US) + 1
		for pod_seed: int in range(1, 201):
			var secret: Dictionary = PingCase.draw_secret(farm, pod_seed)
			var pod: Vector2 = PingCase._at(secret.pod)
			for count: int in [3, 4]:
				for kind: String in ["spread", "scattered"]:
					var spots: Array = CORNERS.duplicate() if kind == "spread" else _scattered(rng, count)
					if spots.size() > count:
						spots.remove_at(pod_seed % 4)
					var posts: Array = _posts(secret, spots)
					var least: float = INF
					var delay: float = 0.0
					var cross: Vector2 = Vector2.ZERO
					for i: int in clicks:
						var now: float = PingCase.PLATE_US + i * PingCase.KNOB_STEP_US
						var best: Dictionary = PingCase.crossing(posts, now)
						if snappedf(best.off, 0.1) < least:
							least = snappedf(best.off, 0.1)
							delay = now
							cross = best.at
					var give: float = PingCase.give_m(posts, cross)
					var row: Dictionary = tally.get_or_add("%s %d" % [kind, count], { "n": 0, "in": 0, "stated": 0, "stated_in": 0, "found": 0 })
					row.n += 1
					row["in"] += int(cross.distance_to(pod) <= give)
					row.found += int(cross.distance_to(pod) <= clampf(give, PingCase.NEAR_M, PingCase.WIDE_M))
					if PingCase.fit(posts, delay).says == "meet":
						row.stated += 1
						row.stated_in += int(cross.distance_to(pod) <= give)
		print("Three Rings, the stated give: ", tally, " in ms ", Time.get_ticks_msec() - began)
		for key: String in tally:
			var row: Dictionary = tally[key]
			if row["in"] < 0.9 * row.n or row.stated_in < 0.9 * row.stated:
				return "The pod should be inside the stated give-or-take: %s %s" % [key, row]
			if key.begins_with("spread") and (row.found < 0.95 * row.n or row.stated < 0.95 * row.n):
				return "Well-spread posts should find the pod: %s %s" % [key, row]
			if row.stated < 0.2 * row.n:
				return "The panel should state a give for a good part of them: %s %s" % [key, row]
		return ""
	)


## Turning the knob up from the plate and stopping at the first green has to be safe.
func test_the_first_green_click_is_the_right_one() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var rng := RandomNumberGenerator.new()
		rng.seed = SEED
		var greens: int = 0
		var inside: int = 0
		for pod_seed: int in range(1, 41):
			var secret: Dictionary = PingCase.draw_secret(farm, pod_seed)
			for spots: Array in [CORNERS.slice(0, 3), CORNERS, _scattered(rng, 3)]:
				var posts: Array = _posts(secret, spots)
				var state: Dictionary = PingCase.clean()
				state.posts = posts
				for i: int in 41:
					state.delay = snappedf(PingCase.PLATE_US + i * PingCase.KNOB_STEP_US, PingCase.KNOB_STEP_US)
					var told: Dictionary = PingCase.fit(posts, state.delay)
					var best: Dictionary = PingCase.crossing(posts, state.delay)
					if not PingCase.rings_line(state, told).contains(PingCase._n(best.off, 1)):
						return "The miss should always be on the panel: " + PingCase.rings_line(state, told)
					state.mark = [best.at.x, best.at.y]
					if PingCase.mark_line(state, told).contains("k = 2") != (told.says == "meet"):
						return "A give is stated where it is true, and only there: " + PingCase.mark_line(state, told)
					if told.says == "meet":
						greens += 1
						inside += int((best.at as Vector2).distance_to(PingCase._at(secret.pod)) <= told.give)
						break
		return "" if greens >= 80 and inside >= 0.95 * greens else "Of %d first greens, %d hold the pod." % [greens, inside]
	)


func test_posts_in_a_line_are_never_green() -> String:
	var secret: Dictionary = _secret(Vector2(20, 60))
	var posts: Array = _posts(secret, [Vector2(-60, 0), Vector2(20, 0), Vector2(95, 0)])
	for i: int in 41:
		if PingCase.meet(posts, PingCase.PLATE_US + i * PingCase.KNOB_STEP_US):
			return "Two places fit posts in a line, so the panel must not say the rings meet."
	return ""


# --- Where the pod may be ----------------------------------------------------------

func test_the_pod_is_on_open_ground_a_player_can_walk_to() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var places: Dictionary = {}
		for world_seed: int in range(1, 41):
			farm.set_world_seed(world_seed)
			MapFillNear.reset()  # the first draw must not depend on the dressing being laid out already
			var pod: Vector2 = PingCase.draw_place(farm, world_seed)
			MapFillNear.layout(world_seed)
			places[pod] = true
			if pod != PingCase.draw_place(farm, world_seed):
				return "The same seed should give the same place."
			if pod.length() < 45.0 or pod.distance_to(SecondCase.LANDING) < 40.0 or pod.distance_to(SecondCase.DATUM) < 40.0 or pod.x < -30.0:
				return "Seed %d: the pod is on somebody's doorstep." % world_seed
			var obstacles: Dictionary[Vector2i, String] = (context["fixed"] as Dictionary[Vector2i, String]).duplicate()
			for prop: Dictionary in BigScatter.props(world_seed):
				LayoutSweep._box(obstacles, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, String(prop.kind))
			var cell: Vector2i = Terrain.cell_at(pod)
			for x: int in [-1, 0, 1]:
				for z: int in [-1, 0, 1]:
					var by: Vector2i = cell + Vector2i(x, z)
					if (context["lane"] as Dictionary).has(by) or Terrain.is_near_water(by) or farm.dig_problem(by) != "":
						return "Seed %d: the pod is on a road, in water or on kept ground." % world_seed
					if TownFronts.plot_at(by) >= 0:
						return "Seed %d: the pod is on a shop front's plot." % world_seed
			if not LayoutSweep._has_approach(LayoutSweep._reachable(obstacles), pod):
				return "Seed %d: nobody can get to the pod at %s." % [world_seed, pod]
		return "" if places.size() >= 38 else "Forty farms should have about forty places: %d" % places.size()
	)


func test_the_pod_keeps_off_what_the_player_built() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var first: Vector2 = PingCase.draw_place(farm, SEED)
		farm.dug[Terrain.cell_at(first)] = 1
		var second: Vector2 = PingCase.draw_place(farm, SEED)
		if second == first:
			return "The pod came down in somebody's hole."
		var moved: Vector2 = PingCase._clear_place(farm, first)
		if moved == first or moved.distance_to(first) > 12.0:
			return "A hole dug on the pod's place since should only push it aside: %s" % moved.distance_to(first)
		farm.dug.clear()
		return "" if PingCase._clear_place(farm, first) == first else "On bare ground the pod stays where it is."
	)


## A farm from before the shop fronts can have its pod dealt to one's plot. The pod stays where
## the rings say it is, and the front makes room once it is found.
func test_an_older_pod_on_a_front_s_plot_stays_and_the_front_goes() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.set_world_seed(SEED)
		var tried: int = 0
		for k: int in TownFronts.rows().size():
			if not TownFronts.stands(farm, k):
				continue
			for cell: Vector2i in TownFronts.rows()[k]["cells"]:
				var pod: Vector2 = PingCase._centre(cell)
				# Where the deal of that time could have put it.
				if not PingCase._pod_place(pod) or not PingCase._pod_fits(farm, cell):
					continue
				tried += 1
				if PingCase._clear_place(farm, pod) != pod:
					return "Front %d: a pod dealt before the fronts came must not move." % k
				farm.second_state[PingCase.KEY] = PingCase.clean()
				farm.second_state[PingCase.KEY].found = [pod.x, pod.y]
				TownFronts.forget()  # as the live game's second_changed does
				if TownFronts.stands(farm, k):
					return "Front %d stands on the pod." % k
				farm.second_state.erase(PingCase.KEY)
				TownFronts.forget()
		return "" if tried > 0 else "No pod could have been dealt to a front's plot, so this proves nothing."
	)


# --- Playing it -------------------------------------------------------------------

func test_the_offer_waits_for_who_is_lost() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		QuestEngine.update(farm, farm.players_present(), true, {}, PingCase.QUESTS)
		_walk(walkers, PingCase.CASE_AT)
		if PingCase.open(farm) or farm.ping_borrow(HOST).ok or not farm.second_secret.is_empty():
			return "Nothing should happen before Who Is Lost? is done."
		_ask_for_it(farm)
		return "" if PingCase.open(farm) else "Ondine should ask once it is done."
	, false)


func test_host_alone_plays_it_through() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var credits: int = farm.credits
		var why: String = _to_mark(farm, walkers, CORNERS.slice(0, 3))
		if why != "" or farm.ping_stage != "marked":
			return "The mark was refused: " + why
		# The check: the fourth post reads what the map said it would.
		_walk(walkers, CORNERS[3])
		if not farm.ping_post(PingCase.NEXT, HOST).ok:
			return "The fourth post was refused."
		var state: Dictionary = PingCase.of(farm.second_state)
		if float(state.told) <= 0.0 or PingCase.check_line(state) == "" or absf(float(state.told) - float(state.posts[3][2])) > 0.0801:
			return "The check should come out: %s" % PingCase.check_line(state)
		if farm.ping_post(PingCase.NEXT, HOST).ok:
			return "There are only four posts."
		var delay: float = _best_knob(state.posts)
		farm.ping_knob(delay, HOST)
		var at: Vector2 = PingCase.crossing(state.posts, delay).at
		farm.ping_mark(at.x, at.y, HOST)
		if not PingCase.of(farm.second_state).found.is_empty() or farm.ping_note(HOST).ok:
			return "The pod should not be there before somebody looks."
		var before: float = GameClock.elapsed_days
		var said: Dictionary = _look_at_mark(farm, walkers)
		state = PingCase.of(farm.second_state)
		if not said.ok or farm.ping_stage != "found" or GameClock.elapsed_days != before:
			return "The pod should be at the crossing: " + str(said.line)
		_walk(walkers, PingCase._at(state.found) + Vector2(0.0, -2.0))
		said = farm.ping_note(HOST)
		if not said.ok or said.line != PingCase.line("note_read") or farm.ping_stage != "done":
			return "The note should end it: " + str(said.line)
		if int(farm.quest_state[PingCase.QUEST_ID].done) < 0 or farm.credits != credits:
			return "The quest should be done, for no credits."
		for key: String in ["after_pim", "after_ondine", "after_ballast", "after_cable"]:
			if _phoned(farm, key) != 1:
				return "%s should be said once." % key
		if not farm.ping_note(HOST).ok or _phoned(farm, "after_pim") != 1:
			return "The note can be read again, and nobody says it all twice."
		return PingCase.problem(farm.second_state[PingCase.KEY])
	)


func test_a_wrong_mark_is_sand_half_an_hour_and_a_hint() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_mark(farm, walkers)
		if why != "":
			return why
		var good: Array = (PingCase.of(farm.second_state).mark as Array).duplicate()
		var delay: float = PingCase.of(farm.second_state).delay
		for i: int in PingCase.SAND_KEPT + 2:
			# Far from the pod wherever it is, and still on the map.
			var off: float = -40.0 if float(good[0]) > 0.0 else 40.0
			if i == 0:
				farm.ping_knob(PingCase.PLATE_US, HOST)
			else:
				farm.ping_knob(delay, HOST)
			farm.ping_mark(float(good[0]) + off, float(good[1]) + i, HOST)
			var before: float = GameClock.elapsed_days
			var said: Dictionary = _look_at_mark(farm, walkers)
			var state: Dictionary = PingCase.of(farm.second_state)
			var hours: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
			if hours > PingCase.WRONG_HOURS + 0.001 or hours < 0.01:
				return "Sand should cost half an hour at most: %.2f h" % hours
			if state.miss != ("plate" if i == 0 else "off") or not str(said.line).contains(PingCase.miss_line(state.miss)) or not state.found.is_empty():
				return "Look %d should give a hint: %s" % [i, said]
			if PingCase.problem(farm.second_state[PingCase.KEY]) != "" or farm.ping_stage != "rings":
				return "After sand the farm should still be sound, at the rings."
		if PingCase.of(farm.second_state).sand.size() != PingCase.SAND_KEPT:
			return "The map keeps the last few sandy spots only."
		farm.ping_mark(good[0], good[1], HOST)
		return "" if _look_at_mark(farm, walkers).ok and farm.ping_stage == "found" else "Seven wrong marks should close nothing."
	)


func test_a_hint_for_every_kind_of_miss() -> String:
	var secret: Dictionary = _secret(Vector2(50, 40))
	var state: Dictionary = PingCase.clean()
	state.posts = _posts(secret, CORNERS)
	if PingCase.why_missed(state, Vector2.ZERO) != "plate":
		return "With the plate's delay the hint is the plate."
	state.delay = 0.68
	if PingCase.why_missed(state, Vector2.ZERO) != "off":
		return "Off the rings is its own hint."
	state.delay = _best_knob(state.posts)
	if PingCase.why_missed(state, PingCase.crossing(state.posts, state.delay).at) != "else":
		return "At the smallest miss, on every ring, there is only the fourth post to say."
	state.delay += PingCase.KNOB_STEP_US
	if PingCase.why_missed(state, PingCase.crossing(state.posts, state.delay).at) != "knob":
		return "A click off the smallest miss is its own hint."
	state.posts = _posts(secret, [Vector2(-30, 0), Vector2(20, 0), Vector2(75, 0)])
	state.delay = _best_knob(state.posts)
	if PingCase.why_missed(state, Vector2(50, -40)) != "line":
		return "The mirror spot's hint is the line."
	state.posts = _posts(_secret(Vector2(85, 85)), [Vector2(20, 40), Vector2(40, 20), Vector2(10, 10)])
	state.delay = _best_knob(state.posts)
	return "" if PingCase.why_missed(state, Vector2(85, 85)) == "wide" else "All on one side is its own hint."


func test_posts_are_never_refused_and_can_be_moved() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_walk(walkers, PingCase.CASE_AT)
		farm.ping_borrow(HOST)
		for i: int in 3:  # all on one spot: useless, and allowed
			if not farm.ping_post(PingCase.NEXT, HOST).ok:
				return "A post was refused."
		var state: Dictionary = PingCase.of(farm.second_state)
		if PingCase.rings_line(state) != PingCase.line("rings_close") or PingCase.meet(state.posts, 0.5):
			return "Posts together should be told to spread out."
		if farm.ping_post(3, HOST).ok or farm.ping_post(-2, HOST).ok:
			return "A post that isn't out can't be moved."
		_walk(walkers, CORNERS[2])
		if not farm.ping_post(1, HOST).ok or PingCase.of(farm.second_state).posts.size() != 3:
			return "A post should move."
		return "" if PingCase._at(PingCase.of(farm.second_state).posts[1]).distance_to(CORNERS[2]) < 0.2 else "The moved post should stand where the player does."
	)


func test_the_host_checks_every_command() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		if farm.ping_post(PingCase.NEXT, HOST).ok or farm.ping_borrow(HOST).ok:
			return "Nothing works from the rover."
		_walk(walkers, PingCase.CASE_AT + Vector2(PingCase.REACH_M + 1.0, 0.0))
		if farm.ping_borrow(HOST).ok:
			return "The case is out of reach."
		_walk(walkers, PingCase.CASE_AT)
		for said: Dictionary in [farm.ping_post(PingCase.NEXT, HOST), farm.ping_knob(0.6, HOST), farm.ping_mark(0.0, 0.0, HOST), farm.ping_look(HOST),
				farm.ping_note(HOST), farm.ping_borrow("nobody"), farm.ping_borrow(farm.MANAGER_ID)]:
			if said.ok or str(said.line) == "":
				return "Out of turn should be refused in words: %s" % said
		if not farm.ping_borrow(HOST).ok or farm.ping_borrow(HOST).ok:
			return "The set is lent once."
		for delay: float in [NAN, INF, -INF, 0.49, 0.95, -1.0]:
			if farm.ping_knob(delay, HOST).ok:
				return "The knob has two ends: %s" % delay
		if farm.ping_mark(0.0, 0.0, HOST).ok:
			return "A mark needs three rings."
		for at: Vector2 in CORNERS.slice(0, 3):
			_walk(walkers, at)
			farm.ping_post(PingCase.NEXT, HOST)
		for at: Vector2 in [Vector2(NAN, 0), Vector2(0, INF), Vector2(500, 0), Vector2(0, -500)]:
			if farm.ping_mark(at.x, at.y, HOST).ok:
				return "A mark has to be on the map."
		farm.ping_mark(CORNERS[0].x, CORNERS[0].y, HOST)
		if farm.ping_look(HOST).ok or PingCase.of(farm.second_state).tries != 0:
			return "Looking needs somebody at the mark."
		FarmCommands.guest = true
		var guests: Dictionary = PingCase.post(farm, 0, HOST)
		FarmCommands.guest = false
		return "" if not guests.ok and PingCase.problem(farm.second_state[PingCase.KEY]) == "" else "A guest decides nothing."
	)


# --- Saves ------------------------------------------------------------------------

func _again(farm: GameStateScript) -> String:
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	if farm.farm_dict_problem(saved) != "":
		return farm.farm_dict_problem(saved)
	var state: Dictionary = farm.second_state.duplicate(true)
	var secret: Dictionary = farm.second_secret.duplicate(true)
	farm.farm_from_dict(saved)
	return "" if farm.second_state == state and farm.second_secret == secret else "Something was lost."


func test_every_stage_loads() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var seen: Array[String] = []
		var steps: Array[Callable] = [
			func() -> void: pass,
			func() -> void:
				_walk(walkers, PingCase.CASE_AT)
				farm.ping_borrow(HOST),
			func() -> void:
				_walk(walkers, CORNERS[0])
				farm.ping_post(PingCase.NEXT, HOST),
			func() -> void:
				for at: Vector2 in CORNERS.slice(1, 3):
					_walk(walkers, at)
					farm.ping_post(PingCase.NEXT, HOST),
			func() -> void:
				farm.ping_mark(-100.0, -100.0, HOST)
				_look_at_mark(farm, walkers),
			func() -> void:
				var posts: Array = PingCase.of(farm.second_state).posts
				farm.ping_knob(_best_knob(posts), HOST)
				var at: Vector2 = PingCase.crossing(posts, _best_knob(posts)).at
				farm.ping_mark(at.x, at.y, HOST),
			func() -> void:
				_walk(walkers, CORNERS[3])
				farm.ping_post(PingCase.NEXT, HOST),
			func() -> void: _look_at_mark(farm, walkers),
			func() -> void:
				_walk(walkers, PingCase._at(PingCase.of(farm.second_state).found))
				farm.ping_note(HOST),
		]
		for step: Callable in steps:
			step.call()
			seen.append(farm.ping_stage)
			var why: String = _again(farm)
			if why != "":
				return "At '%s': %s" % [farm.ping_stage, why]
		for stage: String in PingCase.STAGES:
			if stage not in seen:
				return "The test never got to '%s': %s" % [stage, seen]
		return "" if not PingCase.of(farm.second_state).found.is_empty() else "The pod should still be there after a load."
	)


func test_a_farm_from_before_this_quest_loads_and_is_asked() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		_part_two_done(farm)
		var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if (old.second_state as Dictionary).has(PingCase.KEY) or (old.second_secret as Dictionary).has(PingCase.KEY):
			return "A farm that hasn't got to it saves nothing of it."
		old["quests_known"] = QuestEngine.all_ids().filter(func(id: String) -> bool: return id != PingCase.QUEST_ID)
		if farm.farm_dict_problem(old) != "":
			return farm.farm_dict_problem(old)
		farm.farm_from_dict(old)
		farm.update_quests_on_load()
		return "" if PingCase.open(farm) else "An old farm that is done with Who Is Lost? should be asked."
	, false)


func test_posts_with_no_secret_come_up_again() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_mark(farm, walkers)
		if why != "":
			return why
		farm.second_secret.erase(PingCase.KEY)
		farm.update_quests_on_load()
		var state: Dictionary = PingCase.of(farm.second_state)
		if farm.ping_stage != "lent" or not state.posts.is_empty() or not state.mark.is_empty() or _phoned(farm, "pim_again") != 1:
			return "Times from a pod nobody has should be cleared, and said so: %s" % [state]
		if "posts" in farm.quest_state[PingCase.QUEST_ID].steps_done or PingCase.mend(farm):
			return "The quest should ask for the posts again, once."
		# The same with a farm that was not just loaded: the next command puts it right first.
		for at: Vector2 in CORNERS.slice(0, 3):
			_walk(walkers, at)
			farm.ping_post(PingCase.NEXT, HOST)
		farm.second_secret.clear()
		if not farm.ping_post(PingCase.NEXT, HOST).ok or PingCase.of(farm.second_state).posts.size() != 1:
			return "A post put down after the loss should be the first."
		return PingCase.problem(farm.second_state[PingCase.KEY])
	)


func test_a_found_pod_stays_when_the_secret_is_lost() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_mark(farm, walkers)
		if why != "" or not _look_at_mark(farm, walkers).ok:
			return "The pod should be found first. " + why
		var found: Array = PingCase.of(farm.second_state).found.duplicate()
		farm.second_secret.erase(PingCase.KEY)
		farm.update_quests_on_load()
		_walk(walkers, PingCase._at(found))
		if not farm.ping_note(HOST).ok or PingCase.of(farm.second_state).found != found:
			return "A pod that is found stays found."
		return PingCase.secret_problem(farm.second_secret[PingCase.KEY])
	)


func test_pim_has_the_real_delay_with_the_knob_untouched() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_mark(farm, walkers)
		if why != "":
			return why
		var secret: Dictionary = farm.second_secret[PingCase.KEY]
		farm.ping_knob(PingCase.PLATE_US, HOST)
		farm.ping_mark(secret.pod[0], secret.pod[1], HOST)
		if not _look_at_mark(farm, walkers).ok:
			return "On the pod is on the pod, whatever the knob says."
		_walk(walkers, PingCase._at(PingCase.of(farm.second_state).found))
		farm.ping_note(HOST)
		var extra: float = float(secret.delay) - PingCase.PLATE_US
		var want: String = PlayerText.clean(PingCase.line("after_cable") % [PingCase._n(extra, 2), PingCase._n(PingCase.cable_m(float(secret.delay)))])
		return "" if farm.phone_log.any(func(entry: Variant) -> bool: return str(entry).contains(want)) else "Pim should say how long the cable really is: " + want
	)


func test_the_quest_names_the_key_and_the_pad_button() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_walk(walkers, PingCase.CASE_AT)
		farm.ping_borrow(HOST)
		var device: Controls.Device = Controls.last_device
		var pad: bool = Controls.pad_present_override
		Controls.pad_present_override = true
		var said: Array[String] = []
		for now: Controls.Device in [Controls.Device.KEY, Controls.Device.PAD]:
			Controls.last_device = now
			Controls.reset_shown()
			for row: Dictionary in QuestLog.of(farm, HOST)[QuestLog.OPEN]:
				if row.id == PingCase.QUEST_ID:
					said.append(QuestLog.step_text(row))
		Controls.last_device = device
		Controls.pad_present_override = pad
		Controls.reset_shown()
		if said.size() != 2 or not said[0].contains("[%s]" % Controls.key_label(&"interact")) or not said[1].contains("[%s]" % Controls.pad_label(&"interact")):
			return "The step should name the key, and the button on a pad: %s" % [said]
		return "" if said[0].contains("away from any rover") else "It should say to leave the rover: " + said[0]
	)


func test_bad_saves_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to_mark(farm, walkers)
		if why != "":
			return why
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var good: Dictionary = saved.second_state[PingCase.KEY]
		for change: Dictionary in [{ "lent": 1 }, { "delay": NAN }, { "delay": 0.2 }, { "delay": 5.0 }, { "delay": "0.6" }, { "tries": 0.5 }, { "tries": -1 },
				{ "posts": [[0.0, 0.0]] }, { "posts": [[0.0, 0.0, NAN]] }, { "posts": [[0.0, 900.0, 1.0]] }, { "posts": [[0.0, 0.0, 99.0]] },
				{ "posts": good.posts + good.posts }, { "posts": [] }, { "mark": [1.0] }, { "mark": ["a", "b"] }, { "mark": [900.0, 0.0] }, { "miss": "because" },
				{ "miss": "off" }, { "sand": [[1.0, 1.0]] }, { "found": [1.0, 1.0] }, { "done": true }, { "lent": false }, { "told": 1.0 }, { "told": INF }]:
			var bad: Dictionary = saved.duplicate(true)
			(bad.second_state[PingCase.KEY] as Dictionary).merge(change, true)
			if farm.farm_dict_problem(bad) == "":
				return "This should be refused: %s" % change
		for change: Dictionary in [{ "pod": [1.0] }, { "pod": [NAN, 0.0] }, { "pod": [900.0, 0.0] }, { "delay": 0.5 }, { "delay": 3.0 }, { "delay": NAN }, { "salt": 0 }, { "salt": "x" }, { "more": 1 }]:
			var bad: Dictionary = saved.duplicate(true)
			(bad.second_secret[PingCase.KEY] as Dictionary).merge(change, true)
			if farm.farm_dict_problem(bad) == "":
				return "A bad secret should be refused."
		var short: Dictionary = saved.duplicate(true)
		(short.second_state[PingCase.KEY] as Dictionary).erase("sand")
		if farm.farm_dict_problem(short) == "":
			return "A missing key should be refused."
		return farm.farm_dict_problem(saved)
	)


# --- Words and the world -----------------------------------------------------------

func test_every_line_named_in_the_scripts_exists() -> String:
	var find := RegEx.create_from_string("(?:PingCase\\.line|[^_a-z.]line)\\(\"([a-z_0-9]*[a-z0-9])\"")
	var seen: int = 0
	for path: String in ["res://scripts/quest/ping_case.gd", "res://scripts/ui/ping_ui.gd", "res://scripts/world/ping_world.gd"]:
		for hit: RegExMatch in find.search_all(FileAccess.get_file_as_string(path)):
			seen += 1
			if PingCase.line(hit.get_string(1)) == "":
				return "%s uses a line that isn't there: %s" % [path, hit.get_string(1)]
	for miss: String in PingCase.MISSES:
		if PingCase.miss_line(miss) == "":
			return "No hint for " + miss
	return "" if seen > 40 else "Only %d lines found." % seen


func test_nothing_new_is_solid_and_the_pod_waits_to_be_found() -> String:
	var held: Dictionary = GameState.second_state
	var quests: Dictionary = GameState.quest_state
	GameState.quest_state = { PingCase.QUEST_ID: { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 } }
	var secret: Dictionary = _secret(Vector2(50, 40))
	var state: Dictionary = PingCase.clean()
	state.merge({ "lent": true, "posts": _posts(secret, CORNERS), "mark": [50.0, 40.0] }, true)
	GameState.second_state = { PingCase.KEY: state }
	var site: PingWorld = PingWorld.build()
	site.refresh()
	var why: String = ""
	var pod: Node3D = site.find_child("Pod", true, false)
	if not site.find_children("*", "CollisionObject3D", true, false).is_empty():
		why = "Nothing here should be solid."
	elif pod.visible or not pod.position.is_zero_approx() and Vector2(pod.position.x, pod.position.z).distance_to(Vector2(50, 40)) < 1.0:
		why = "There is no pod until it is found."
	elif not (site.find_child("Post4", true, false) as Node3D).visible or not (site.find_child("Flag", true, false) as Node3D).visible:
		why = "The posts and the flag should stand."
	state.found = [51.0, 41.0]
	state.tries = 1
	state.done = true
	site.refresh()
	if why == "" and (not pod.visible or Vector2(pod.position.x, pod.position.z).distance_to(Vector2(51, 41)) > 0.1 or (site.find_child("Post1", true, false) as Node3D).visible):
		why = "The pod stays once it is found, and the posts go home."
	if why == "" and PingCase.pod_cells(state).size() != 9:
		why = "The bushes should be told where the pod stands."
	site.free()
	GameState.second_state = held
	GameState.quest_state = quests
	return why


func test_the_map_knows_the_case() -> String:
	if StationLayout.site_at("ping_case") != PingCase.CASE_AT:
		return "The map should know where the case is."
	var steps: Dictionary = DataManager.get_value(&"quest_places", "steps/" + PingCase.QUEST_ID, {})
	return "" if steps.get("borrow") == "ping_case" else "The first step's place is the case: %s" % [steps]

extends "res://tests/coop_farm.gd"

const Rules := preload("res://scripts/world/horseshoes.gd")
const View := preload("res://scripts/world/horseshoe_view.gd")
const World := preload("res://tests/test_claim_world.gd")
const ME := GameState.HOST_PLAYER_ID
const LINE := Vector2(13, 50.3)


func _farm(check: Callable) -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(823)
	farm.walkers_node = WalkersScript.new()
	var before := GameClock.elapsed_days
	GameClock.elapsed_days = 0
	farm.walkers_node.stand(ME, Vector3(LINE.x, 0, LINE.y))
	var answer: Variant = check.call(farm)
	GameClock.elapsed_days = before
	farm.walkers_node.free()
	farm.free()
	return answer if answer is String else "Stopped early."


func test_lanes() -> String:
	var posts: Array[Vector2] = []
	for id: StringName in RoadLamps.lamp_ids():
		posts.append_array(DrawnPosts.lamps(id))
	for plaza: Dictionary in StationLayout.plazas():
		posts.append_array(DrawnPosts.plaza_lamps(plaza))
		posts.append(DrawnPosts.plaza_sign(plaza))
	for sign: Dictionary in ExitSignposts.signs():
		posts.append(DrawnPosts.exit_sign(sign))
	for at: Vector2 in Rules.SITES:
		var box := Rules.lane(at)
		for post: Vector2 in posts:
			if box.grow(0.8).has_point(post):
				return "Post at %s." % post
		for id: String in NpcRounds.ids():
			var route := NpcRounds.route_points(id)
			for i: int in route.size():
				if route[i].zone == "farm" and route[i-1].zone == "farm" and NpcDetours.hits_any(route[i-1].at, route[i].at, [box.grow(0.3)]):
					return "Across %s's walk." % id
		var heights := Vector2(INF, -INF)
		var sand := heights
		for x: int in 25:
			for y: int in 72:
				var p := box.position + Vector2(x, y) * 0.1
				var h := Terrain.height(p, GameState.dug, true)
				heights = Vector2(minf(h, heights.x), maxf(h, heights.y))
				if absf(p.x - at.x) <= 1 and absf(p.y - at.y) <= 1:
					sand = Vector2(minf(h, sand.x), maxf(h, sand.y))
				if DrawnPaths.on_drawn_path(p, 1) or BiomeData.on_road(p):
					return "On a road or path at %s." % p
		if heights.y - heights.x > 0.65 or sand.y - sand.x > (0.06 if at == Rules.SITES[0] else 0.22):
			return "Too steep at %s." % at
	return _farm(func(farm: Node) -> String:
		for world: int in [823, 384, 818, 1, 42]:
			farm.set_world_seed(world)
			for at: Vector2 in Rules.SITES:
				if Rules.site(farm) != at:
					return "Wrong site for seed %d." % world
				var box := Rules.lane(at)
				for prop: Dictionary in EnvScatter.permanent_props(world):
					if box.grow(0.8 * prop.scale).has_point(prop.at):
						return "Fixed prop in lane."
				for piece: Dictionary in MapFillNear.layout(world):
					if "orchard" in str(piece.place) and box.grow(piece.radius).has_point(piece.at):
						return "Orchard in lane."
				farm.dug[Terrain.cell_at(at)] = 1
			if Rules.site(farm).is_finite() or farm.dug.size() != 3:
				return "Covered old digging."
			farm.dug.clear()
		farm.structures[Terrain.cell_at(Rules.SITES[0])] = {"kind": "tool_barn", "rot": 0}
		return "" if Rules.site(farm) == Rules.SITES[1] and farm.structures.size() == 1 else "Built save.")


func _pitch(farm: Node, n: int, aim: float = 0, power: float = 0.6, line: int = 0, mode: int = 0) -> String:
	var day := GameClock.get_day_index()
	Rules.advance(farm, 1)
	return farm.swing_shoe(n, day, line, mode, ME) + farm.pitch_shoe(n, day, aim, power, line, mode, ME)


func test_duplicate_release() -> String:
	return _farm(func(farm: Node) -> String:
		for n: int in range(1, 5):
			if _pitch(farm, n) != "":
				return "No throw."
			var before: Dictionary = farm.pitch_runs.duplicate(true)
			# The reply was lost. Repeat both packets, including the paying fourth.
			var repeated: String = farm.pitch_shoe(n, 1, 0.0, 0.6, 0, 0, ME)
			Rules.advance(farm, 1)
			if repeated == "" or farm.swing_shoe(n, 1, 0, 0, ME) == "" or farm.pitch_runs[ME].shots != before[ME].shots:
				return "Repeated throw counted twice."
		return "" if farm.skill_xp("stamina", ME) == 1 else "Repeated pay.")


func test_daily_limit() -> String:
	return _farm(func(farm: Node) -> String:
		for n: int in range(1, 21):
			if n == 17:
				GameClock.elapsed_days = 1
			if _pitch(farm, n, 1, 0) != "" or farm.skill_xp("stamina", ME) != mini(3, n / 4) + int(n == 20):
				return "Wrong daily XP at shoe %d." % n
		return "")


func test_rover_and_leaving() -> String:
	return _farm(func(farm: Node) -> String:
		var w: Node = farm.walkers_node
		if farm.swing_shoe(1, 1, 0, 0, ME) != "":
			return "No swing."
		for bad: float in [NAN, INF, -1.1, 1.2]:
			if farm.pitch_shoe(1, 1, bad, 0.6, 0, 0, ME) == "" or farm.pitch_shoe(1, 1, 0, bad, 0, 0, ME) == "":
				return "Invalid throw."
		w.riding[ME] = "rover_1"
		if farm.pitch_shoe(1, 1, 0, 0.6, 0, 0, ME) == "":
			return "Accepted a release from a rover."
		Rules.advance(farm, 1)
		w.riding.clear()
		if farm.pitch_runs[ME].has("shots") or _pitch(farm, 2) != "":
			return "Kept the round in the rover."
		w.stand(ME, Vector3.ZERO)
		Rules.advance(farm, 1)
		return "" if not farm.pitch_runs[ME].has("shots") and farm.swing_shoe(3, 1, 0, 0, ME) != "" else "Threw from home.")


func test_results_and_firsts() -> String:
	return _farm(func(farm: Node) -> String:
		var leaners := 0
		var close := 0
		for n: int in range(1, 129):
			if _pitch(farm, n, 0.4) != "":
				return "Short round."
			var r: Dictionary = farm.pitch_runs[ME]
			if r.shots[-1].z == 2:
				if r.first != (leaners == 0):
					return "Wrong leaner cheer."
				leaners += 1
			elif r.shots[-1].z == 1:
				close += 1
		if leaners < 6 or leaners > 28 or close + leaners != 128:
			return "Near misses gave %d leaners." % leaners
		for i: int in 4:
			if _pitch(farm, 129 + i, 0, 0 if i == 3 else 0.6) != "":
				return "No ring."
			var r: Dictionary = farm.pitch_runs[ME]
			if r.shots[-1].z != [3, 4, 4, 0][i] or r.first != (i == 1):
				return "Wrong result or double cheer."
		return "")


func test_twists() -> String:
	return _farm(func(farm: Node) -> String:
		if Rules.band(1) <= Rules.band(0) or Rules.wind(823, 1, 3, 1) != 0 or Rules.wind(823, 1, 3, 0) == 0:
			return "Easy or breeze."
		if farm.swing_shoe(1, 1, 1, 0, ME) == "":
			return "Far too soon."
		for i: int in 4:
			farm.player_skill_xp[ME] = {"stamina": farm.xp_for_level([3, 6, 10, 10][i])}
			if i == 1:
				farm.walkers_node.stand(ME, Vector3(13, 0, 51.3))
			if _pitch(farm, i + 1, -Rules.wind(823, 1, 3, 0), 0.6, int(i > 0)) != "" or farm.pitch_runs[ME].news != [0, 1, 2, -1][i]:
				return "Missing or repeated twist %d." % i
		return "")


func test_book_and_sync() -> String:
	return _farm(func(farm: Node) -> String:
		for n: int in range(1, 6):
			if _pitch(farm, n) != "":
				return "No shoe."
		var saved: Dictionary = farm.farm_to_dict()
		if saved.has("pitch_runs") or farm.farm_from_dict(saved) != "" or not farm.pitch_runs.is_empty() or farm.pitch_book[ME] != PackedInt32Array([1, 1, 2]):
			return "Saved a round or lost pay."
		for bad: Variant in [[1, 0, 0], PackedInt32Array([0]), PackedInt32Array([2, 0, 0]), PackedInt32Array([1, 4, 0]), PackedInt32Array([-1, 1, 0]), PackedInt32Array([0, 0, 32])]:
			saved.pitch_book[ME] = bad
			if farm.farm_dict_problem(saved) == "":
				return "Accepted a broken tally."
		saved.pitch_book = {"player_5": PackedInt32Array([0, 1, 2])}
		if farm.farm_dict_problem(saved) == "" or not Rules.valid({ME: PackedInt32Array([0, 1, 2])}, {}, [], 0):
			return "Unknown guest or day zero."
		saved.erase("pitch_book")
		return "" if farm.farm_from_dict(saved) == "" and farm.pitch_book.is_empty() else "Old save.")


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return super._ask(end, action, args)


func test_two_players_and_late_join() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var other := _join()
		if other == null:
			return "Missing friend."
		CoopSession.players.assign(_host_end.players)
		for end: Node in [guest, other]:
			_walk(end.commands.state.local_player_id, LINE)
			var reply: Variant = _ask(end, &"swing_shoe", [1, 7, 0, 0])
			if reply != "":
				return "No shared swing. %s" % reply
		for end: Node in [guest, other]:
			if _ask(end, &"pitch_shoe", [1, 7, 0.1, 0.6, 0, 0]) != "" or _ask(end, &"pitch_shoe", [1, 7, 0.1, 0.6, 0, 0]) == "":
				return "Bad guest release."
		var late := _join()
		if not late or farm.pitch_runs.size() != 2 or late.commands.state.pitch_runs != farm.pitch_runs:
			return "Lost a flight on joining."
		var who: String = guest.commands.state.local_player_id
		if farm.stop_pitch(1, 7, who) != "" or not farm.pitch_runs[who].has("past"):
			return "The landed shoe was not kept."
		var ids: Array = farm.guest_ids.values()
		if not Rules.valid(farm.pitch_book, farm.pitch_runs, ids, 7):
			return "Refused a good sync."
		var friend: String = other.commands.state.local_player_id
		for bad: Vector3 in [Vector3.INF, Vector3(NAN, 0, 1), Vector3(0.9, 0, 1), Vector3(0, 0, 5), Vector3(0, 0, 0.5)]:
			for part: String in ["shots", "past"]:
				var runs: Dictionary = farm.pitch_runs.duplicate(true)
				if part == "shots":
					runs[friend].shots = PackedVector3Array([bad])
				else:
					runs[who].past.shots = PackedVector3Array([bad])
				if Rules.valid(farm.pitch_book, runs, ids, 7):
					return "Took a broken shoe %s in %s." % [bad, part]
		for change: Array in [["number", 2], ["number", 0], ["at", Vector2.ZERO], ["line", 2], ["first", 1], ["age", NAN], ["age", 5.0], ["shots", PackedVector3Array()], ["more", 1]]:
			var runs: Dictionary = farm.pitch_runs.duplicate(true)
			runs[who].past[change[0]] = change[1]
			if Rules.valid(farm.pitch_book, runs, ids, 7):
				return "Took a broken last throw: %s." % [change]
		return "")


func test_stopping_skips_no_wait() -> String:
	return _farm(func(farm: Node) -> String:
		if farm.swing_shoe(1, 1, 0, 0, ME) != "" or farm.swing_shoe(1, 1, 0, 0, ME) == "" or farm.swing_shoe(2, 1, 0, 0, ME) == "":
			return "A second swing with a shoe in the hand."
		if farm.pitch_shoe(1, 1, 0, 0.6, 0, 0, ME) != "" or farm.stop_pitch(1, 1, ME) != "" or farm.pitch_runs[ME].has("shots"):
			return "No throw to stop."
		for wait: float in [0.0, 0.4, 0.4]:
			Rules.advance(farm, wait)
			if farm.swing_shoe(2, 1, 0, 0, ME) == "":
				return "Stopping skipped the flight."
		Rules.advance(farm, 0.05)
		if farm.swing_shoe(2, 1, 0, 0, ME) != "" or farm.stop_pitch(2, 1, ME) != "" or farm.swing_shoe(3, 1, 0, 0, ME) != "":
			return "Refused a swing after the shoe landed."
		# A slow, honest player: a long aim and a late answer still count.
		for i: int in 80:
			Rules.advance(farm, 0.5)
		if farm.pitch_shoe(3, 1, 0, 0.6, 0, 0, ME) != "":
			return "Refused a slow throw."
		Rules.advance(farm, 1)
		if farm.swing_shoe(4, 1, 0, 0, ME) != "":
			return "No fourth swing."
		for i: int in 178:
			Rules.advance(farm, 0.5)
		if not farm.pitch_runs[ME].get("held", false):
			return "Put the shoe back too soon."
		Rules.advance(farm, 1.5)
		return "" if not farm.pitch_runs[ME].has("shots") and farm.pitch_shoe(4, 1, 0, 0.6, 0, 0, ME) != "" and farm.swing_shoe(5, 1, 0, 0, ME) == "" else "A forgotten swing never ended.")


# The host's next snapshot, as the others get it.
func _snapshot(seen: Callable) -> bool:
	_now += 1000000
	_host_sync.tick(_now)
	return _both(seen)


func test_friends_see_every_landing_and_a_rejoin_keeps_count() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var other := _join()
		if other == null:
			return "Missing friend."
		CoopSession.players.assign(_host_end.players)
		var who: String = guest.commands.state.local_player_id
		var copy: GameStateScript = other.commands.state
		_walk(who, LINE)
		for n: int in range(1, 5):
			if _ask(guest, &"swing_shoe", [n, 7, 0, 0]) != "" or _ask(guest, &"pitch_shoe", [n, 7, 0.0, 0.6, 0, 0]) != "":
				return "No throw %d." % n
			# The next swing, or the end of the round, comes before the friend hears of this throw.
			Rules.advance(farm, 0.9)
			if n == 4 and _ask(guest, &"swing_shoe", [5, 7, 0, 0]) != "":
				return "No new round."
			if not _snapshot(func() -> bool: return Rules.landed(copy.pitch_runs.get(who, {}), n).get("shots", []).size() == n):
				return "The friend missed landing %d." % n
		var problem := _laid_out(copy.pitch_runs, who)
		if problem != "":
			return problem
		if farm.skill_xp("stamina", who) != 1 or _ask(guest, &"stop_pitch", [5, 7]) != "":
			return "Wrong pay before leaving."
		var key: Variant = guest.profile.card()["key"]
		guest.leave()
		if not _both(func() -> bool: return who not in _host_end.players):
			return "Still here after leaving."
		CoopSession.players.assign(_host_end.players)
		Rules.advance(farm, 1)
		var back: Node = _session()
		back.profile._key = key
		var sync: Node = _watch(back)
		back.join(LOCAL, _host_end.port())
		if not _both(func() -> bool: return sync.has_farm()) or back.commands.state.local_player_id != who:
			return "Not back as the same player."
		CoopSession.players.assign(_host_end.players)
		_walk(who, LINE)
		var next: int = back.commands.state.pitch_runs[who].number + 1
		if next != 6 or _ask(back, &"swing_shoe", [1, 7, 0, 0]) == "" or _ask(back, &"swing_shoe", [next, 7, 0, 0]) != "" or _ask(back, &"pitch_shoe", [next, 7, 0.0, 0.6, 0, 0]) != "":
			return "Lost count on coming back: %d." % next
		return "" if farm.pitch_book[who][1] == 1 and back.commands.state.skill_xp("stamina", who) == 1 else "Coming back changed the pay.")


# What a friend's own pit shows from the copy of the farm that friend has.
func _laid_out(runs: Dictionary, who: String) -> String:
	var view := View.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var held: Dictionary = GameState.pitch_runs
	GameState.pitch_runs = runs.duplicate(true)
	view.center = Rules.SITES[0]
	view._process(0)
	var group: Node = view.sets.get(who + View.PAST)
	var shoes := 0
	if group:
		for i: int in 4:
			shoes += int(group.get_child(i).visible)
	var heard: int = view.heard.get(who + View.PAST, 0)
	GameState.pitch_runs = held
	view.free()
	return "" if shoes == 4 and heard == 4 else "The friend's pit showed %d shoes, last landing %d." % [shoes, heard]


# A friend who first hears of throw 4 once throw 5 is on its way.
func test_each_landing_sounds_once() -> String:
	var view := View.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var held: Dictionary = GameState.pitch_runs
	var effects := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	view.center = Rules.SITES[0]
	var problem := _frame_by_frame(view)
	GameSettings.set_reduced_effects(effects)
	GameState.pitch_runs = held
	view.free()
	return problem


func _frame_by_frame(view: View) -> String:
	var who := "player_2"
	var old := who + View.PAST
	var four := PackedVector3Array([Vector3(0.4, 0, 1), Vector3(0, 0.4, 1), Vector3(-0.4, 0, 1), Vector3(0, 0, 3)])
	var past := {"number": 4, "at": view.center, "line": 0, "shots": four, "age": 1.0, "first": false}
	var next := {"number": 5, "day": 1, "line": 0, "mode": 0, "at": view.center, "shots": PackedVector3Array(), "age": 0.0, "held": true, "first": false, "news": -1, "past": past}
	GameState.pitch_runs = {who: next}
	if _sounds(view, 5) != {old: 1} or not view.sets[old].visible or not view.sets[who].visible:
		return "Throw 4 did not sound once."
	next.shots = PackedVector3Array([Vector3(0.3, 0.3, 1)])
	next.held = false
	next.age = 0.3
	if _sounds(view, 5) != {} or not view.sets.has(old):
		return "Throw 4 went away, or sounded again, with throw 5 in the air."
	view.late[who][1] -= View.GLIMPSE_MS
	next.age = Rules.FLIGHT + 0.1
	if _sounds(view, 5) != {who: 1} or view.sets.has(old) or not view.sets[who].visible:
		return "The old round stayed under the new one."
	# A slow link: both landings arrive together.
	view.reset()
	var heard := _sounds(view, 5)
	if heard != {old: 1, who: 1} or not view.sets[old].visible or view.sets[who].visible:
		return "Two landings at once sounded %s." % heard
	view.late[who][1] -= View.GLIMPSE_MS
	if _sounds(view, 5) != {} or view.sets.has(old) or not view.sets[who].visible:
		return "The new round never took over."
	GameState.pitch_runs = {}
	view._process(0)
	return "" if view.heard.is_empty() and view.late.is_empty() and view.sets.is_empty() else "Kept the landings of a player who left."


# How often each set of shoes starts its sound over some frames.
func _sounds(view: View, frames: int) -> Dictionary:
	var out := {}
	for i: int in frames:
		view._process(0)
		for who: String in view.sets:
			var sound: AudioStreamPlayer3D = view.sets[who].get_child(9)
			if sound.stream:
				out[who] = out.get(who, 0) + 1
				sound.stream = null
	return out


# Forage and Meetings try odd metres, and SurveyNails also the metres between. So every whole metre
# from which a find would reach a lane, or a family would walk into one, must be taken on any farm:
# by the fixed ground, or for a few homes at the first pit by the drawn paths. Neither uses the seed.
# A metre to spare and the whole room a family asks for are only checked on six farms.
func test_no_find_can_lie_in_a_lane() -> String:
	var fixed := SurfaceScatter._fixed()
	var walk: float = Meetings.KINDS.values().map(func(kind: Dictionary) -> float: return kind.radius).max()
	var places: Array[Array] = []
	for pit: Vector2 in Rules.SITES:
		for home: bool in [false, true]:
			var near := Rules.lane(pit).grow(walk if home else Forage.RADIUS_M)
			var box := Rules.lane(pit).grow(1 + (Meetings.CLEAR if home else Forage.RADIUS_M))
			for x: int in range(ceili(box.position.x), floori(box.end.x) + 1):
				for y: int in range(ceili(box.position.y), floori(box.end.y) + 1):
					if near.has_point(Vector2(x, y)) and not fixed.has(Terrain.cell_at(Vector2(x, y))) and not (home and _by_a_path(Vector2(x, y))):
						return "Some farm could put something by the lane, at %s." % Vector2(x, y)
					places.append([Vector2(x, y), home])
	var world: int = GameState.world_seed
	var problem := ""
	for seed: int in [823, 384, 818, 1, 42, 7]:
		GameState.set_world_seed(seed)
		var ground := FarmBorders.open_ground(seed)
		for place: Array in places:
			var at: Vector2 = place[0]
			if ground.is_free(at, Meetings.CLEAR, {Terrain.cell_at(at): true}) if place[1] else Forage._free(at, ground, [], []):
				problem = "Seed %d could put something by the lane, at %s." % [seed, at]
		for day: int in [1, 4]:
			var today := Forage.layout(seed, day)
			var drawn: Array = (today.finds + today.homes).map(func(row: Dictionary) -> Vector2: return row.at)
			var nails := SurveyNails.spots(GameState, day).filter(func(at: Vector2) -> bool: return at.is_finite())
			if today.finds.is_empty() or today.homes.is_empty() or nails.is_empty():
				problem = "Nothing drawn for seed %d, day %d." % [seed, day]
			for at: Vector2 in drawn + nails:
				if at != at.round() or Rules.SITES.any(func(pit: Vector2) -> bool: return Rules.lane(pit).grow(1).has_point(at)):
					problem = "Seed %d, day %d drew something at %s." % [seed, day, at]
	GameState.set_world_seed(world)
	return problem


# The path rule in FarmBorders.Taken.is_free, for the room a family asks for.
func _by_a_path(at: Vector2) -> bool:
	var square := ((at / 8.0).floor() + Vector2.ONE * 0.5) * 8.0
	return OuterFill.on_drawn_path(square, 8.0) and OuterFill.on_drawn_path(at, Meetings.CLEAR + 0.6)


func test_bram() -> String:
	var stop := NpcRounds.pose({}, "bram", 20)
	var turn := View.bram_turn(823, 7, 20.3)
	if stop.at != Rules.SITES[0] + Rules.BRAM or stop.walking or turn.is_empty() or turn.shots.is_empty() or turn != View.bram_turn(823, 7, 20.3):
		return "Bram missed his turn."
	return "" if View.bram_turn(823, 7, 21).is_empty() else "Stayed after closing."


# From his 18:00 stop, over open ground, to whichever pit is in use.
func test_bram_walks_to_the_pit_in_use() -> String:
	var solids := Structures.fixed_solids(823)
	for i: int in 3:
		var pit: Vector2 = Rules.SITES[i]
		var detour := Rules.bram_walk(pit, [], solids)
		var state := NpcRounds.step({}, "bram", 19.4, 7, 1, [], [], detour)
		if NpcRounds.pose(state, "bram", 19.4, detour).at != NpcRounds.pose({}, "bram", 19.4).at:
			return "Another start for pit %d." % i
		var seconds := 0
		var last: Vector2 = NpcRounds.pose(state, "bram", 19.5, detour).at
		while NpcRounds.pose(state, "bram", 19.5, detour).walking and seconds < 60:
			seconds += 1
			state = NpcRounds.step(state, "bram", 19.5, 7, 1, [], [], detour)
			var at: Vector2 = NpcRounds.pose(state, "bram", 19.5, detour).at
			if NpcDetours.hits_any(last, at, solids) or Rules.lane(pit).has_point(at):
				return "Walked through something at %s for pit %d." % [at, i]
			last = at
		if seconds > Rules.BRAM_WALK[i] or last.distance_to(pit + Rules.BRAM) > 0.05:
			return "At %s after %d s for pit %d." % [last, seconds, i]
		var way := pit - last
		if absf(angle_difference(state.yaw, atan2(way.x, way.y))) > 0.6:
			return "His back to pit %d." % i
		var threw := false
		for s: int in range(Rules.BRAM_WALK[i], 45):
			threw = threw or not View.bram_turn(823, 7, 19.5 + s / 30.0, i).get("shots", []).is_empty()
		if not threw or not View.bram_turn(823, 7, 19.5 + (Rules.BRAM_WALK[i] - 1) / 30.0, i).is_empty():
			return "No turn, or one before he came, at pit %d." % i
		# Morning: back on his old loop before the stop after this one is due.
		for s: int in 120:
			state = NpcRounds.step(state, "bram", 21.5, 7, 1, [], [], detour)
		if NpcRounds.pose(state, "bram", 21.5, detour).walking:
			return "Never got home from pit %d." % i
	return ""


func test_bram_keeps_his_duty_on_old_farms() -> String:
	return _farm(func(farm: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 20.8)
		if farm.npc_pose("bram").at != Rules.SITES[0] + Rules.BRAM:
			return "Not at the first pit."
		for i: int in [1, 2]:
			farm.dug[Terrain.cell_at(Rules.SITES[i - 1])] = 1
			farm.terrain_changed.emit()
			var pose: Dictionary = farm.npc_pose("bram")
			if farm.pit_site() != Rules.SITES[i] or pose.at.distance_to(Rules.SITES[i] + Rules.BRAM) > 0.05 or pose.walking:
				return "At %s with pit %d in use." % [pose.at, i]
		farm.dug.clear()
		farm.terrain_changed.emit()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 18.2)
		var duty: Vector2 = NpcRounds.pose({}, "bram", 18.2).at
		var saved: Dictionary = farm.farm_to_dict()
		# Metres along the loop as it was before the pit.
		saved.npc_rounds = {"bram": {"s": 42.49, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 1}}
		var kept: Dictionary = saved.duplicate(true)
		saved.erase("pitch_book")
		if farm.farm_from_dict(saved) != "" or farm.npc_pose("bram").at != duty or farm.npc_pose("bram").walking:
			return "An old farm lost his place: %s, not %s." % [farm.npc_pose("bram"), duty]
		return "" if farm.farm_from_dict(kept) == "" and is_equal_approx(farm.npc_rounds.bram.s, 42.49) else "A new farm lost his place.")


func test_walk_controls() -> String:
	return await _in_the_farm(_buttons)


func test_lost_answers() -> String:
	return await _in_the_farm(_lost_answers)


func test_lanterns_cheers_and_ground() -> String:
	return await _in_the_farm(_looks)


func _in_the_farm(body: Callable) -> String:
	var world := World.new()
	var saved := world._saved()
	var mode := MinigameSettings.mode()
	var effects := GameSettings.reduced_effects()
	var paused := GameClock.paused
	var remote := FarmCommands.remote
	GameClock.paused = true
	GameState.set_world_seed(823)
	GameState.pitch_book.clear()
	GameState.pitch_runs.clear()
	var scene: Node = await world._open_farm()
	await world._stand(LINE)
	var answer: Variant = await body.call(world, scene._pitch)
	FarmCommands.remote = remote
	FarmCommands.guest = false
	world._end_farm(scene)
	world._put_back(saved)
	GameSettings.set_reduced_effects(effects)
	MinigameSettings.set_mode(mode)
	GameClock.paused = paused
	return answer if answer is String else "Stopped early."


# The far end of a guest's link: the host's own farm, whose changes come back at once.
func _as_host(action: StringName, args: Array) -> Variant:
	FarmCommands.guest = false
	var reply: Variant = GameState.callv(action, args)
	FarmCommands.guest = true
	return reply


func _throw(world: World, panel: Control, holding := Callable()) -> void:
	FarmCommands.guest = false
	Rules.advance(GameState, 1)
	FarmCommands.guest = true
	panel._process(0)
	var press := world._press(KEY_SPACE)
	world._tree().root.push_input(press, true)
	panel._process(1.44)
	if holding.is_valid():
		holding.call()
	press.pressed = false
	world._tree().root.push_input(press, true)


func _lost_answers(world: World, panel: Control) -> String:
	MinigameSettings.set_mode(0)
	var sent: Array = []
	var drop := [1]
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		if action == &"pitch_shoe":
			sent.append(args.duplicate())
			drop[0] -= 1
			if drop[0] >= 0:
				return null
		return _as_host(action, args)
	_throw(world, panel)
	var run: Dictionary = GameState.pitch_runs[ME]
	if sent.size() != 2 or sent[0] != sent[1] or run.held or run.shots.size() != 1 or panel.waiting or panel.note != "":
		return "A lost release was not sent again: %s" % [sent]
	sent.clear()
	drop[0] = 99
	_throw(world, panel)
	if sent.size() != panel.TRIES or GameState.pitch_runs[ME].has("shots") or panel.held or panel.waiting or panel.note != FarmCommands.MAYBE_DONE_TEXT:
		return "A shoe stuck in the hand after %d tries." % sent.size()
	# The throw counts and only its answer is lost.
	sent.clear()
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		var reply: Variant = _as_host(action, args)
		if action == &"pitch_shoe":
			sent.append(args)
			return null
		return reply
	_throw(world, panel)
	if sent.size() != 1 or GameState.pitch_runs[ME].shots.size() != 1 or panel.waiting or panel.note != "":
		return "Hid a throw that counted."
	# The answer is late, and the farm's next update already shows the shoe.
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		var reply: Variant = _as_host(action, args)
		if action == &"pitch_shoe":
			await world._frames(3)
			return null
		return reply
	_throw(world, panel)
	if not panel.waiting:
		return "No wait for a late answer."
	panel._process(0)
	if panel.waiting or panel.note != "" or GameState.pitch_runs[ME].shots.size() != 2:
		return "Kept waiting on a throw that counted."
	await world._frames(4)
	if panel.note != "":
		return "A late answer hid the result."
	# The first release lands, but its answer is lost and the farm's update is late. The next try finds it landed.
	var shown: Dictionary = {}
	var replies: Array = []
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		if action != &"pitch_shoe":
			return _as_host(action, args)
		if replies.is_empty():
			shown.before = GameState.pitch_runs.duplicate(true)
			replies.append(_as_host(action, args))
			shown.after = GameState.pitch_runs
			GameState.pitch_runs = shown.before
			return null
		GameState.pitch_runs = shown.after
		replies.append(_as_host(action, args))
		return replies[-1]
	_throw(world, panel)
	if replies != ["", Rules.COUNTED] or panel.waiting or panel.note != "" or GameState.pitch_runs[ME].get("shots", []).is_empty():
		return "A second try broke a throw that counted: %s, %s, %s" % [replies, panel.note, GameState.pitch_runs[ME]]
	# Another request still waits for its answer. The release waits its turn, for longer than its tries.
	sent.clear()
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		if action == &"pitch_shoe":
			sent.append(args)
		return _as_host(action, args)
	var before: int = GameState.pitch_runs[ME].shots.size()
	_throw(world, panel, func() -> void: FarmCommands._waiting = true)
	await panel.get_tree().create_timer(0.3 * (panel.TRIES + 1)).timeout
	if not sent.is_empty() or not panel.waiting or panel.held or not GameState.pitch_runs[ME].held:
		FarmCommands._waiting = false
		return "The release did not wait its turn."
	FarmCommands._waiting = false
	await panel.get_tree().create_timer(0.4).timeout
	if sent.size() != 1 or panel.waiting or panel.note != "" or GameState.pitch_runs[ME].held or GameState.pitch_runs[ME].shots.size() != before + 1:
		return "The release never had its turn: %d sent." % sent.size()
	# A held shoe this screen knows nothing of, and one held far too long.
	FarmCommands.remote = _as_host
	Rules.advance(GameState, 1)
	var next: int = GameState.pitch_runs[ME].number + 1
	if _as_host(&"swing_shoe", [next, GameClock.get_day_index(), 0, 0]) != "":
		return "No stray shoe."
	panel._process(2.1)
	if GameState.pitch_runs[ME].has("shots"):
		return "Left a stray shoe in the hand."
	panel._process(0)
	world._tree().root.push_input(world._press(KEY_SPACE), true)
	if not panel.held or not GameState.pitch_runs[ME].held:
		return "No long hold."
	panel._process(Rules.HOLD + 1)
	return "" if not panel.held and not GameState.pitch_runs[ME].has("shots") and panel.note == panel.BACK else "Held for ever."


func _looks(world: World, panel: Control) -> String:
	var pit: View = panel.pit
	for hour: float in [12.0, 20.2, 7.0]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, hour)
		pit.lamp_wait = 0
		pit._process(0)
		var lights := pit.find_children("*", "OmniLight3D", true, false)
		if lights.size() != 2 or lights.any(func(l: OmniLight3D) -> bool: return l.is_visible_in_tree() != (hour > 20) or l.shadow_enabled):
			return "Wrong lanterns at %.1f." % hour
	for at: Vector2 in View.LAMPS:
		if Rules.lane(Vector2.ZERO).grow(0.2).has_point(at) or Rules.BRAM.distance_to(at) < 1:
			return "A lantern in the way at %s." % at
	if not pit.find_children("*", "CollisionObject3D", true, false).is_empty():
		return "Something to bump into at the pit."
	var run := {"number": 2, "day": 1, "line": 0, "mode": 0, "at": pit.center, "age": Rules.FLIGHT + 0.3, "held": false, "first": true, "news": -1,
		"shots": PackedVector3Array([Vector3(0, 0, 3), Vector3(0, 0, 4)])}
	for still: bool in [false, true]:
		GameSettings.set_reduced_effects(still)
		GameState.pitch_runs = {ME: run.duplicate(true)}
		pit._process(0)
		if (pit.cap.rotation.y == 0) != still or pit.sets[ME].get_child(8).visible == still:
			return "Wrong first double ringer with reduced effects %s." % still
	GameState.pitch_runs = {}
	# The pit only hides the loose ground pieces on its own cells.
	var ground: SurfaceScatter = null
	for node: Node in panel.get_tree().root.find_children("*", "", true, false):
		if node is SurfaceScatter:
			ground = node
	if not ground or not is_instance_valid(ground.big):
		return "No ground scatter."
	var lane := Rules.clearing()
	ground._refresh()
	var with_pit := [ground._hidden.duplicate(), ground.big._hidden.duplicate()]
	var sites: Array[Vector2] = Rules._sites.duplicate()
	Rules._sites.assign([Vector2.INF])
	ground._refresh()
	var without := [ground._hidden.duplicate(), ground.big._hidden.duplicate()]
	Rules._sites.assign(sites)
	ground._refresh()
	var own: Array[Dictionary] = [{}, {}]
	for cell: Vector2i in lane:
		for i: int in ground.props_at(cell):
			own[0][i] = true
		for i: int in ground.big.big_props_at(cell):
			own[1][i] = true
	for i: int in 2:
		for index: int in with_pit[i]:
			if not without[i].has(index) and not own[i].has(index):
				return "The pit hid something elsewhere."
		for index: int in without[i]:
			if not with_pit[i].has(index):
				return "The pit brought something back."
	return ""


func _buttons(world: World, panel: Control) -> String:
	var root := world._tree().root
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_RIGHT_STICK
	for i: int in 4:
		MinigameSettings.set_mode([0, 0, 1, 3][i])
		panel._process(0)
		if not panel.visible:
			return "No pitch prompt."
		mouse.position = panel.get_global_rect().get_center()
		var press: InputEvent = [world._press(KEY_SPACE), mouse, pad, world._press(KEY_SPACE)][i]
		press.pressed = true
		root.push_input(press, true)
		panel._process(1.44)
		if i != 3 and (not panel.held or not is_equal_approx(panel.power, 0.42 if i == 2 else 0.6)):
			return "Wrong swing %d." % i
		if i == 3 and GameState.pitch_runs[ME].shots.size() != 4:
			return "Off needed a release."
		press.pressed = false
		root.push_input(press, true)
		GameSettings.set_reduced_effects(i == 1)
		Rules.advance(GameState, 1)
		panel.pit._process(0)
		panel._process(0)
		if GameState.pitch_runs[ME].shots.size() != i + 1 or panel.last == "":
			return "Lost throw %d." % i
		if i == 1 and (panel.pit.cap.rotation.y != 0 or panel.pit.sets[ME].get_child(8).visible):
			return "Effects stayed on."
	var remote := FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return null
	root.push_input(world._press(KEY_SPACE), true)
	var lost: bool = panel.note == FarmCommands.MAYBE_DONE_TEXT
	panel._process(0)
	FarmCommands.remote = func(_action: StringName, _args: Array) -> String:
		await world._frames()
		return "Late refusal"
	root.push_input(world._press(KEY_SPACE), true)
	var waiting: bool = panel.waiting and FarmCommands._waiting
	root.push_input(world._press(KEY_ESCAPE), true)
	FarmCommands.remote = remote
	FarmCommands.guest = false
	await world._frames(3)
	if not lost or not waiting or FarmCommands._waiting or panel.note != "" or panel.visible:
		return "A lost or late reply kept the wait."
	panel.reset()
	panel._process(0)
	MinigameSettings.set_mode(0)
	panel._process(0)
	root.push_input(world._press(KEY_SPACE), true)
	if not panel.held:
		return "No hold before load."
	GameState.farm_loaded.emit()
	return "" if not panel.held and not panel.waiting else "Held through load."

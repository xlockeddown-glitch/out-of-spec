extends "res://tests/coop_farm.gd"
## What the gem in a carried tool does, through the real commands, mining, clocks and scenes.

const ME := GameState.HOST_PLAYER_ID
const FRIEND := "player_2"
const GEMS := {"suit_wear": "ruby", "ore": "peridot", "water": "tidestone", "heat": "frostlight",
	"cold": "emberheart", "light": "ringlight", "stamina": "duskglass"}
const HOWS: Array[String] = ["gem", "none", "uncarried", "other"]
const SettingsTest: GDScript = preload("res://tests/test_gem_settings.gd")
const MineTest: GDScript = preload("res://tests/test_mine_on_foot.gd")
const TunnelTest: GDScript = preload("res://tests/test_tunnel_walk_scene.gd")

var _kit: RefCounted = SettingsTest.new()


## Forges a tool for `who`, sets a gem of `kind` in it and carries it, or one of the ways of not doing that.
func _arm(gs: GameStateScript, commands: Node, kind: String, how: String = "gem", who: String = ME, grade: int = 80) -> String:
	if how == "none":
		return ""
	var gem: String = GEMS[kind] if how != "other" else ("opal" if kind == "suit_wear" else "ruby")
	if not Smithing.worked(_kit._forge(commands, who)):
		return "No tool was forged for %s." % who
	var id: int = Smithing.rows(gs, who).back().id
	var stone: Dictionary = _kit._cut(gem, 3, grade)
	gs.gem_state[who] = {"stones": [stone]}
	var answer: String = _kit._host_ask(commands, &"set_gem", [id, Gems.stamp(stone)], who)
	if answer == "" and how != "uncarried":
		answer = _kit._host_ask(commands, &"carry_tool", [id], who)
	return answer


## A fresh farm with two smiths in the dome.
func _with_farm(body: Callable) -> String:
	return _kit._local(func(gs: GameStateScript, commands: Node) -> String:
		_kit._friend(gs)
		var walkers: Node = WalkersScript.new()
		walkers.farm = gs
		gs.walkers_node = walkers
		commands.walkers = walkers
		var problem: String = body.call(gs, commands)
		walkers.free()
		return problem)


## One whole swing at a mine crawl deposit, on the first ordinary day from `from`.
func _swing(gs: GameStateScript, commands: Node, node_id: String, from: int, who: String = ME,
		mode: int = MinigameSettings.Mode.STANDARD) -> Dictionary:
	var area: WalkArea = WalkArea.get_area(MineCrawl.ID)
	var row: Dictionary = area.node_in(node_id)
	var day: int = from
	while MiningBar.special(gs.world_seed, day, row):
		day += 1
	GameClock.elapsed_days = day + 0.5
	var at: Vector3 = area.cell_to_world(row.cell)
	gs.walkers_node.in_area[who] = {"area": area.id, "pose": [at.x, at.y, at.z, 0.0, 0.0]}
	gs.walk_areas.erase(area.id)
	var started: Dictionary = commands.execute(who, &"mine_start", [area.id, node_id, mode])
	if not started.ok:
		return started
	var plain: bool = started.style == "plain"  # a practised hand: no bar, and a shorter window
	gs._mining[who].started = Time.get_ticks_msec() - (1000 if plain or mode == MinigameSettings.Mode.OFF else 5300)
	return commands.execute(who, &"mine_finish", [0 if plain else (MiningBar.OFF_SCORE if mode == MinigameSettings.Mode.OFF else 500)])


func test_suit_wear_in_each_case_and_for_the_miner_only() -> String:
	for how: String in HOWS:
		var problem: String = _with_farm(func(gs: GameStateScript, commands: Node) -> String:
			var armed := _arm(gs, commands, "suit_wear", how)
			if armed != "":
				return armed
			var share: float = Smithing.share(gs, ME, "suit_wear")
			if (share > 0.0) != (how == "gem"):
				return "Only a carried tool with the right gem may help; the share is %s." % share
			for who: String in [ME, FRIEND]:
				var before: float = MechRules.condition(gs, "suit")
				var answer: Dictionary = _swing(gs, commands, "stone_seam", 10, who)
				if not answer.ok:
					return "The swing failed: %s" % [answer]
				var worn: float = before - MechRules.condition(gs, "suit")
				var full: float = MechRules.SUIT_WEAR_PER_NODE * SkillPaths.factor(gs, "suit_wear", who)
				var want: float = full * (1.0 - share) if who == ME else full
				if not is_equal_approx(worn, want):
					return "%s wore the suit %s, not %s." % [who, worn, want]
			return "")
		if problem != "":
			return "%s: %s" % [how, problem]
	return ""


func test_ore_answer_is_the_stock_added() -> String:
	var xp: Dictionary = {}
	for how: String in HOWS:
		var problem: String = _with_farm(func(gs: GameStateScript, commands: Node) -> String:
			var armed := _arm(gs, commands, "ore", how)
			if armed != "":
				return armed
			var seen: Dictionary = {}
			var skipped: Dictionary = {}
			var played: Dictionary = {}
			var day: int = 10
			for swing: int in 40:
				gs.stone = 0
				# Every other swing skips the mini-game.
				var mode: int = MinigameSettings.Mode.OFF if swing % 2 == 1 else MinigameSettings.Mode.STANDARD
				var answer: Dictionary = _swing(gs, commands, "stone_seam", day, ME, mode)
				day = floori(GameClock.elapsed_days) + 1
				if not answer.ok or answer.count != gs.stone:
					return "The screen says %s and the store got %d." % [answer, gs.stone]
				seen[answer.count] = true
				if mode == MinigameSettings.Mode.OFF:
					skipped[answer.count] = true
				else:
					played[answer.count] = true
			var want: Array = [2, 3] if how == "gem" else [2]
			var got: Array = seen.keys()
			got.sort()
			if got != want:
				return "Stone seams paid %s." % [got]
			if skipped.size() != want.size():
				return "Skipped swings paid %s." % [skipped.keys()]
			if played.size() != want.size():
				return "Played swings paid %s." % [played.keys()]
			xp[how] = gs.skill_xp("hand_mining", ME)
			return "")
		if problem != "":
			return "%s: %s" % [how, problem]
	return "" if xp.gem == xp.none else "The gem changed mining XP: %s." % [xp]


func test_ore_on_a_count_of_one_and_at_a_full_store() -> String:
	for how: String in ["gem", "none"]:
		var problem: String = _with_farm(func(gs: GameStateScript, commands: Node) -> String:
			var armed := _arm(gs, commands, "ore", how)
			if armed != "":
				return armed
			gs.tools["stone_pickaxe"] = 1
			gs.add_skill_xp(ME, "hand_mining", gs.xp_for_level(16))
			var day: int = 10
			var seen: Dictionary = {}
			for swing: int in 60:
				gs.crystal_ore = 0
				var answer: Dictionary = _swing(gs, commands, "quartz_seam", day)
				day = floori(GameClock.elapsed_days) + 1
				if not answer.ok or answer.count != gs.crystal_ore:
					return "The screen says %s and the store got %d." % [answer, gs.crystal_ore]
				seen[answer.count] = true
			if seen.has(2) != (how == "gem") or not seen.has(1):
				return "A quartz seam paid %s." % [seen.keys()]
			for swing: int in 40:
				gs.stone = StonePieces.MAX_STONE - 2
				var answer: Dictionary = _swing(gs, commands, "stone_seam", day)
				day = floori(GameClock.elapsed_days) + 1
				if not answer.ok or answer.count != 2 or gs.stone != StonePieces.MAX_STONE:
					return "A nearly full store took %s and holds %d." % [answer, gs.stone]
			return "")
		if problem != "":
			return "%s: %s" % [how, problem]
	return ""


func test_ore_bonus_is_seeded_and_averages_the_share() -> String:
	return _with_farm(func(gs: GameStateScript, commands: Node) -> String:
		var armed := _arm(gs, commands, "ore")
		if armed != "":
			return armed
		var node: Dictionary = WalkArea.get_area(MineCrawl.ID).node_in("stone_seam")
		var total: int = 0
		for index: int in 4000:
			var spot: String = "spot_%d" % index
			var first: int = HandMining.yield_count(gs, node, ME, 9, spot)
			if first != HandMining.yield_count(gs, node, ME, 9, spot):
				return "Asked twice, the deposit answered differently."
			total += first
		var mean: float = total / 4000.0
		var want: float = node.count * (1.0 + Smithing.share(gs, ME, "ore"))
		return "" if absf(mean - want) < 0.05 else "The mean is %s, not near %s." % [mean, want])


func test_ore_at_a_mine_seam_is_paid_per_deposit() -> String:
	var foot: RefCounted = MineTest.new()
	var session: Node = foot._session()
	var walkers: Node = foot._walkers(session)
	var farm: GameStateScript = walkers.farm
	var day_was: float = GameClock.elapsed_days
	var problem: String = _kit._own(farm)
	if problem == "":
		problem = _arm(farm, session.commands, "ore")
	var seen: Dictionary = {}
	var differs: bool = false
	for day: int in range(10, 50):
		if problem != "":
			break
		GameClock.elapsed_days = day + 0.5
		var today: int = GameClock.get_day_index()
		var paid: Array[int] = []
		for seam: Dictionary in HandMining.zone_seams(MineDepth.ZONE, farm.world_seed, 1, today).slice(0, 2):
			var at: Vector3 = TunnelRock.at_in(MineDepth.layout(farm.world_seed, 1, today).grid, seam.cell)
			foot._below(farm, 1, at)
			foot._stand(walkers, at, at)
			var want: int = HandMining.yield_count(farm, seam.node, ME, today, "%s:%s" % [MineDepth.ZONE, seam.id])
			farm.stone = 0
			var answer: Dictionary = farm.take_find_result(seam.id, today, ME)
			if not answer.ok or farm.stone != want:
				problem = "Day %d seam %s paid %d, not %d: %s" % [day, seam.id, farm.stone, want, answer]
				break
			paid.append(farm.stone)
			seen[farm.stone] = true
		differs = differs or (paid.size() == 2 and paid[0] != paid[1])
	if problem == "" and (not seen.has(2) or not seen.has(3) or not differs):
		problem = "Two seams of one type must roll apart: %s, differs %s." % [seen.keys(), differs]
	GameClock.elapsed_days = day_was
	return foot._end_with(problem)


func test_water_takes_the_largest_share_present_only() -> String:
	var problem: String = _water(20, 100)
	return problem if problem != "" else _water(100, 20)


## Two carriers of water gems with these grades, the host first.
func _water(my_grade: int, their_grade: int) -> String:
	for how: String in HOWS:
		var problem: String = _with_farm(func(gs: GameStateScript, commands: Node) -> String:
			gs.credits = 100000
			for x: int in 4:
				gs.till(Vector3i(x, 0, 0))
				gs.plant_crop(Vector3i(x, 0, 0))
			var drawn := func() -> float:
				gs.cistern_liters = 500.0
				gs._draw_cistern(1.0 / 24.0)
				return 500.0 - gs.cistern_liters
			var plain: float = drawn.call()
			var armed := _arm(gs, commands, "water", how, ME, my_grade)
			if armed != "" or plain <= 0.0:
				return "Setup: %s %s" % [armed, plain]
			var mine: float = Smithing.share(gs, ME, "water")
			if (mine > 0.0) != (how == "gem") or not is_equal_approx(drawn.call(), plain * (1.0 - mine)):
				return "One water gem carried: the cistern drew %s, and %s with no gem." % [drawn.call(), plain]
			armed = _arm(gs, commands, "water", how, FRIEND, their_grade)
			var theirs: float = Smithing.share(gs, FRIEND, "water")
			if armed != "" or (how == "gem" and (theirs > mine) != (their_grade > my_grade)):
				return "Second carrier: %s %s %s" % [armed, mine, theirs]
			return "" if is_equal_approx(drawn.call(), plain * (1.0 - maxf(mine, theirs))) else "Two water gems carried: only the better one counts, but the cistern drew %s, and %s with no gem." % [drawn.call(), plain])
		if problem != "":
			return "%s: %s" % [how, problem]
	return ""


## The host moving a player. The farm's own swing walkers have no session to tell.
func _move(gs: GameStateScript, who: String, zone: String, depth: int) -> void:
	var walkers: Node = gs.walkers_node
	gs.walkers_node = null
	gs._set_place(who, zone, depth)
	gs.walkers_node = walkers


## Puts `who` into `zone` afresh and returns the stamp they got.
func _enter(gs: GameStateScript, who: String, zone: String) -> float:
	_move(gs, who, ZonePresence.DOME, 0)
	gs._cold_kept.clear()
	_move(gs, who, zone, 1)
	return float(gs.cold_since.get(who, -1.0))


func test_cold_and_heat_readings() -> String:
	var zones: Dictionary = {IceDepth.ZONE: "cold", PolarDepth.ZONE: "cold", MoonDepth.ZONE: "cold",
		OlympusDepth.ZONE: "heat", VallesDepth.ZONE: "", BeltDepth.ZONE: ""}
	for kind: String in ["cold", "heat"]:
		for how: String in HOWS:
			var problem: String = _with_farm(func(gs: GameStateScript, commands: Node) -> String:
				var armed := _arm(gs, commands, kind, how)
				if armed != "":
					return armed
				var share: float = Smithing.share(gs, ME, kind)
				if (share > 0.0) != (how == "gem"):
					return "Only a carried tool with the right gem may help; the share is %s." % share
				for zone: String in zones:
					var since: float = _enter(gs, ME, zone)
					var friend_since: float = _enter(gs, FRIEND, zone)
					var slowed: float = share if zones[zone] == kind else 0.0
					GameClock.elapsed_days = since + 0.4 / 24.0 * (1.0 - slowed)
					var want: float = gs.cold_of(FRIEND)
					GameClock.elapsed_days = since + 0.4 / 24.0
					if want <= 0.0 or gs.cold_of(FRIEND) >= 100.0 or since != friend_since:
						return "%s: the test clock reads nothing." % zone
					if not is_equal_approx(gs.cold_of(ME), want) or float(gs.cold_since[ME]) != since:
						return "%s reads %s, not %s." % [zone, gs.cold_of(ME), want]
				return "")
			if problem != "":
				return "%s %s: %s" % [kind, how, problem]
	return ""


func test_overload_waits_with_the_reading_and_leaving_banks() -> String:
	for leave: String in ["stay", "in time", "too late"]:
		var problem: String = _with_farm(func(gs: GameStateScript, commands: Node) -> String:
			var armed := _arm(gs, commands, "heat")
			if armed != "":
				return armed
			var full_days: float = OlympusDepth.HEAT_MAX / OlympusDepth.HEAT_PER_HOUR / 24.0
			var slow_days: float = full_days / (1.0 - Smithing.share(gs, ME, "heat"))
			var since: float = _enter(gs, ME, OlympusDepth.ZONE)
			gs._olympus_trip_finds[ME] = [{"id": "x", "day": 5, "crystal_ore": 5, "credits": 0}]
			gs.crystal_ore = 10
			GameClock.elapsed_days = since + (full_days + slow_days) / 2.0
			gs.check_olympus_heat()
			if gs._olympus_overloaded.has(ME) or gs.cold_of(ME) >= 100.0:
				return "Overloaded before the carrier's reading was full."
			if leave != "stay":
				# Too late: the heat ran out, but no tick saw it before the player left.
				var late: bool = leave == "too late"
				GameClock.elapsed_days = since + slow_days + (0.00001 if late else -0.001)
				_move(gs, ME, ZonePresence.DOME, 0)
				if gs._olympus_trip_finds.has(ME):
					return "The trip's finds are still open after leaving."
				GameClock.elapsed_days += 1.0
				gs.check_olympus_heat()
				return "" if gs.crystal_ore == (5 if late else 10) else "Leaving left %d ore." % gs.crystal_ore
			GameClock.elapsed_days = since + slow_days + 0.00001
			if not is_equal_approx(gs.cold_of(ME), 100.0):
				return "The reading is %s." % gs.cold_of(ME)
			gs.check_olympus_heat()
			return "" if gs._olympus_overloaded.has(ME) and gs.crystal_ore == 5 else "No overload at a full reading.")
		if problem != "":
			return "leave %s: %s" % [leave, problem]
	return ""


func test_an_open_crawl_follows_the_carried_tool() -> String:
	var saved: Dictionary = SaveGame.snapshot()
	var guest: bool = FarmCommands.guest
	var held_days: float = GameClock.elapsed_days
	var plan: Array = [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	var arrival: Array = [ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from, WalkAreaScene.parked_on_entry]
	FarmCommands.guest = false
	GameState.new_farm()
	var problem: String = _kit._own(GameState)
	for area_id: String in [MineCrawl.ID, IceCrawl.ID]:
		if problem == "":
			problem = _crawl_case(area_id)
	SaveGame.restore(saved)
	FarmCommands.guest = guest
	GameClock.elapsed_days = held_days
	ZoneDepth.set_local(plan[0], plan[1], plan[2])
	ZoneDepth.arrive_at = arrival[0]
	ZoneDepth.arrive_pending = arrival[1]
	ZoneDepth.arrive_from = arrival[2]
	WalkAreaScene.parked_on_entry = arrival[3]
	return problem


func _crawl_case(area_id: String) -> String:
	GameState.player_places[ME] = [ZonePresence.DOME, 0]
	var ids: Dictionary = {}
	for kind: String in ["stamina", "light", "cold"]:
		var armed := _arm(GameState, FarmCommands, kind, "uncarried")
		if armed != "":
			return armed
		ids[kind] = Smithing.rows(GameState, ME).back().id
	WalkAreaScene.begin(area_id, Transform3D.IDENTITY)
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var numbers := func() -> Array:
		return [scene.stamina.climb_mult, scene.state.lamp_mult, scene.state.cold_perk]
	var plain: Array = numbers.call()
	var lit: float = scene.state.light_reach_m()
	var problem: String = ""
	for kind: String in ids:
		if problem != "":
			break
		problem = _kit._host_ask(FarmCommands, &"carry_tool", [ids[kind]])
		var share: float = Smithing.share(GameState, ME, kind)
		var want: Array = [plain[0] * (1.0 - share if kind == "stamina" else 1.0),
			plain[1] * (1.0 + share if kind == "light" else 1.0), plain[2] * (1.0 - share if kind == "cold" else 1.0)]
		var got: Array = numbers.call()
		for i: int in 3:
			if problem == "" and (share <= 0.0 or not is_equal_approx(got[i], want[i])):
				problem = "%s, carrying %s: %s, not %s." % [area_id, kind, got, want]
		var reach: float = scene.state.light_reach_m()
		var lamp_applies: bool = kind == "light" and scene.area.has_hazard("dark")
		if problem == "" and not is_equal_approx(reach, lit * (1.0 + share) if lamp_applies else lit):
			problem = "%s, carrying %s: the lamp reaches %s from %s." % [area_id, kind, reach, lit]
		if problem == "" and kind == "cold" and scene.area.has_hazard("cold"):
			scene.state.cold_used_s = 0.0
			scene.state.tick_cold(10.0)
			if not is_equal_approx(scene.state.cold_used_s, 10.0 * (1.0 - share)):
				problem = "The crawl's cold ran %s of 10 s." % scene.state.cold_used_s
	if problem == "":
		problem = _kit._host_ask(FarmCommands, &"carry_tool", [0])
		if problem == "" and numbers.call() != plain:
			problem = "Putting the tool back left %s." % [numbers.call()]
	scene.free()
	return problem


func test_tunnel_walker_lamp_follows_the_carried_tool() -> String:
	var walk: RefCounted = TunnelTest.new()
	await walk._open(0)
	var problem: String = _kit._own(GameState)
	if problem == "":
		problem = _arm(GameState, FarmCommands, "light", "uncarried")
	if problem != "":
		return walk._finish(problem)
	var id: int = Smithing.rows(GameState, ME).back().id
	GameState.player_places[ME] = [ZoneDepth.ZONE, 0]
	# A tool is picked in the dome; the walker below is told only by the signal.
	var carry := func(tool_id: int) -> String:
		GameState.player_places[ME] = [ZonePresence.DOME, 0]
		var answer: String = _kit._host_ask(FarmCommands, &"carry_tool", [tool_id])
		GameState.player_places[ME] = [ZoneDepth.ZONE, 0]
		return answer
	walk._key(KEY_F)
	await walk._settle()
	var lamp: OmniLight3D = walk._walkers()._lamp
	if lamp == null:
		return walk._finish("Nobody got out.")
	var plain: float = lamp.omni_range
	problem = carry.call(id)
	var share: float = Smithing.share(GameState, ME, "light")
	if problem == "" and (share <= 0.0 or not is_equal_approx(lamp.omni_range, plain * (1.0 + share))):
		problem = "The lamp reaches %s from %s." % [lamp.omni_range, plain]
	if problem == "":
		problem = carry.call(0)
		if problem == "" and not is_equal_approx(lamp.omni_range, plain):
			problem = "The lamp stayed at %s." % lamp.omni_range
	return walk._finish(problem)


func test_a_guest_gets_their_own_gem_and_the_host_does_not() -> String:
	return _play(func(gs: GameStateScript, guest: Node) -> String:
		var owned: String = _kit._own(gs)
		if owned != "":
			return owned
		var friend: String = guest.commands.state.local_player_id
		var copy: GameStateScript = guest.commands.state
		gs.player_places[friend] = [ZonePresence.DOME, 0]
		var stone: Dictionary = _kit._cut("emberheart", 6, 80)
		gs.gem_state[friend] = {"stones": [stone]}
		if _works(guest, &"forge_tool", ["hoe", 795, 332, 80]) == "" or Smithing.rows(gs, friend).size() != 1:
			return "The guest forged nothing."
		var id: int = Smithing.rows(gs, friend)[0].id
		if _works(guest, &"set_gem", [id, Gems.stamp(stone)]) != "":
			return "The guest set nothing."
		var heard: Array[int] = [0]
		copy.gem_pouch_changed.connect(func() -> void: heard[0] += 1)
		if _works(guest, &"carry_tool", [id]) != "":
			return "The guest did not carry the tool."
		var since: float = _enter(gs, ME, IceDepth.ZONE)
		_enter(gs, friend, IceDepth.ZONE)
		GameClock.elapsed_days = since + 0.4 / 24.0
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.gem_state == gs.gem_state and copy.cold_since == gs.cold_since):
			return "The guest's copy fell behind."
		if heard[0] == 0:
			return "The guest heard nothing about the carried tool."
		if Smithing.share(copy, friend, "cold") <= 0.0 or Smithing.share(gs, ME, "cold") != 0.0:
			return "The wrong player has the gem."
		if not gs.cold_of(friend) < gs.cold_of(ME) or not is_equal_approx(copy.cold_of(friend), gs.cold_of(friend)):
			return "Guest reads %s and %s, host %s." % [copy.cold_of(friend), gs.cold_of(friend), gs.cold_of(ME)]
		return "")

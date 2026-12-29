extends "res://tests/coop_net.gd"
## The Valles Marineris and Olympus Mons camps: the two cells in every hub outline, the tent shown
## and used only while open, the two quests that open them, the nights (host and guest), the suit
## after a night (GameState._warm_cold_campers, check_olympus_heat) and the saves.

const BedsScript: GDScript = preload("res://scripts/autoload/CoopBeds.gd")
const ClockScript: GDScript = preload("res://scripts/autoload/GameClock.gd")

const VALLES: String = "valles_marineris"
const OLYMPUS: String = "olympus_caves"
const FAR: Array[String] = [VALLES, OLYMPUS]
const QUESTS: Dictionary[String, String] = { VALLES: "a_night_in_the_wind", OLYMPUS: "stars_through_the_roof" }
const LEVELS: Dictionary[String, int] = { VALLES: 50, OLYMPUS: 55 }
const SCENES: Dictionary[String, String] = {
	VALLES: "res://scenes/valles_marineris.tscn", OLYMPUS: "res://scenes/olympus_caves.tscn",
}
const HOST: String = "player_1"
const GUEST: String = "player_2"
const SEED: int = 424242
const HOUR: float = 1.0 / 24.0


func _state(zone: String) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.zones_unlocked.append(zone)
	gs.credits = 500
	return gs


func _hub(gs: GameStateScript, zone: String, who: Array, opened: bool = true, supplies: int = 1) -> void:
	for player_id: String in who:
		gs.player_places[player_id] = [zone, 0]
		gs._trip_players[player_id] = true
	gs.rover_zone = zone
	gs.rover_depth = 0
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Camp.position(zone))
	if opened and not gs.camps_open.has(zone):
		gs.camps_open.append(zone)
	gs.camp_supplies = supplies


## Runs `body(gs, beds, clock)` on a farm at noon-ish with its own beds and clock, and the shared
## clock (which the suit reads) held at `at` days.
func _farm(zone: String, with_guest: bool, body: Callable, at: float = 0.5) -> String:
	var host: Node = _host()
	if with_guest:
		_guest(host)
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	GameClock.elapsed_days = at
	var clock: Node = ClockScript.new()
	var beds: Node = BedsScript.new()
	beds.start(host, clock)
	clock.elapsed_days = at
	var gs: GameStateScript = _state(zone)
	gs.recall_beds = beds
	var out: Variant = body.call(gs, beds, clock)
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	gs.free()
	beds.free()
	clock.free()
	GameClock.elapsed_days = held
	FarmCommands.guest = held_guest
	return _finish(problem)


## The night's end as GameClock.advance runs it: the clock at 06:00, then time_advanced, then day_started.
func _wake(gs: GameStateScript) -> void:
	var morning: float = floorf(GameClock.elapsed_days) + 1.0
	var step: float = morning - GameClock.elapsed_days
	GameClock.elapsed_days = morning
	gs._on_time_advanced(step)
	gs._on_day_started(GameClock.get_day_index())


func _quest(id: String) -> Dictionary:
	for quest: Dictionary in QuestEngine.quests():
		if str(quest.get("id", "")) == id:
			return quest
	return {}


func _count(gs: GameStateScript, who: String, key: String) -> int:
	return int(((gs.action_counts.get(who, {}) as Dictionary).get(key, {}) as Dictionary).get("count", 0))


func _paid(gs: GameStateScript, who: String, quest_id: String) -> int:
	var paid: int = 0
	for key: Variant in (gs.xp_certificates.get(who, {}) as Dictionary):
		if str(key).begins_with(quest_id):
			paid += int((gs.xp_certificates[who] as Dictionary)[key])
	return paid


## Takes the first find of Olympus depth 1 with the rover on it, then puts the player back in the hub.
func _take_olympus_find(gs: GameStateScript, who: String) -> String:
	var day: int = GameClock.get_day_index()
	var data: Dictionary = OlympusDepth.layout(SEED, 1, day)
	var find: Dictionary = (data["finds"] as Array)[0]
	gs.rover_depth = 1
	gs.rover_lent = true
	gs.player_places[who] = [OLYMPUS, 1]
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(data["grid"], find["cell"]))
	var why: String = gs.take_find(str(find["id"]), day, who)
	_hub(gs, OLYMPUS, [who])
	return why


# --- The cells --------------------------------------------------------------------------

func test_both_cells_are_clear_open_floor_in_every_outline() -> String:
	var problems: Array[String] = []
	for zone: String in FAR:
		if not Camp.CELLS.has(zone):
			problems.append("%s has no camp" % zone)
			continue
		var seen: Dictionary = {}
		for world_seed: int in range(60):
			var variant: int = ZoneDepth.hub_variant(zone, world_seed)
			if not seen.has(variant):
				seen[variant] = true
				problems.append_array(_cell_problems(zone, world_seed))
		if seen.size() != ZoneDepth.HUB_PLANS:
			problems.append("%s: sixty seeds did not give every outline" % zone)
	return "\n".join(problems)


func _cell_problems(zone: String, world_seed: int) -> Array[String]:
	var problems: Array[String] = []
	var valles: bool = zone == VALLES
	var spec: Dictionary = VallesDepth.plan_for(world_seed) if valles else OlympusDepth.plan_for(world_seed)
	var grid: PackedStringArray = ZoneDepth.grid_for(0, world_seed, 1, zone)
	var cell: Vector2i = Camp.cell(zone)
	var spots: Array[Vector2i] = [spec["hatch"], spec["sign"], ZoneDepth.UP_CELL, ZoneDepth.START_CELL,
			ZoneScatter.BEACON_CELL, VallesCrawl.HUB_HATCH_CELL if valles else OlympusCrawl.HUB_HATCH_CELL]
	if not valles:
		spots.append(spec["skylight"])
		for block: Array in spec["blocks"]:
			spots.append(block[0])
	# The tent spills into the cells east and west: all three must be floor.
	for dx: int in [-1, 0, 1]:
		if grid[cell.y][cell.x + dx] != ".":
			problems.append("%s seed %d: (%d, %d) is not open floor" % [zone, world_seed, cell.x + dx, cell.y])
	for other: Vector2i in spots:
		if maxi(absi(other.x - cell.x), absi(other.y - cell.y)) < 2:
			problems.append("%s seed %d: the camp %s is on or beside %s" % [zone, world_seed, cell, other])
	if not ZoneDepth.reachable(grid, ZoneDepth.START_CELL).has(cell):
		problems.append("%s seed %d: the camp cannot be reached" % [zone, world_seed])
	if valles and not VallesDepth.sheltered(grid, cell):
		problems.append("seed %d: the wind camp stands in the wind" % world_seed)
	# Nothing drawn on the floor runs through the tent: the trail's dashes and the big decor.
	var here: Vector3 = Camp.position(zone)
	var tent := Rect2(Vector2(here.x, here.z) - CampProps.FOOTPRINT_M * 0.5, CampProps.FOOTPRINT_M)
	for dash: Dictionary in ZoneTrails.markers(zone, 0, world_seed, 1):
		var at: Vector3 = dash["at"]
		if tent.has_point(Vector2(at.x, at.z)):
			problems.append("%s seed %d: the trail runs through the tent at %s" % [zone, world_seed, at])
	for decor: Rect2 in ZoneTrails.decor_footprints(zone, 0, {}, grid, world_seed):
		if decor.intersects(tent):
			problems.append("%s seed %d: decor at %s is in the tent" % [zone, world_seed, decor])
	return problems


# --- The hub scenes ---------------------------------------------------------------------

func test_the_tent_shows_and_works_only_while_open_and_other_spots_come_first() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var held: Dictionary = {}
	for key: String in ["camps_open", "world_seed", "rover_zone", "rover_depth", "camp_supplies", "credits", "player_places", "rover_transforms"]:
		var value: Variant = GameState.get(key)
		held[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	var held_local: Array = [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout.duplicate(true), ZoneDepth.arrive_pending]
	var held_days: float = GameClock.elapsed_days
	GameState.world_seed = SEED
	GameClock.elapsed_days = 0.25
	var problems: Array[String] = []
	for zone: String in FAR:
		GameState.camps_open.clear()
		var scene: Node = _built(tree, zone, 0)
		var props: Array[Node] = scene.find_children("*", "CampProps", true, false)
		if props.size() != 1:
			problems.append("%s: the hub has %d camps, wanted 1" % [zone, props.size()])
		else:
			problems.append_array(_scene_problems(scene, props[0] as CampProps, zone))
		_drop(tree, scene)
		GameState.camps_open.assign([zone])
		var below: Node = _built(tree, zone, 1)
		if not below.find_children("*", "CampProps", true, false).is_empty():
			problems.append("%s: there is no camp below the hub" % zone)
		_drop(tree, below)
	for key: String in held:
		var now: Variant = GameState.get(key)
		if now is Array or now is Dictionary:
			now.assign(held[key])
		else:
			GameState.set(key, held[key])
	GameState.camps_changed.emit()
	GameClock.elapsed_days = held_days
	ZoneDepth.local_zone = held_local[0]
	ZoneDepth.local_depth = held_local[1]
	ZoneDepth.local_layout = held_local[2]
	ZoneDepth.arrive_pending = held_local[3]
	return "\n".join(problems)


func _built(tree: SceneTree, zone: String, depth: int) -> Node:
	GameState.rover_zone = zone
	GameState.rover_depth = depth
	ZoneDepth.arrive_pending = false
	ZoneDepth.local_zone = zone
	ZoneDepth.local_depth = 0
	ZoneDepth.local_layout = {}
	if depth > 0:
		ZoneDepth.follow(depth, GameState.world_seed, GameClock.get_day_index(), zone)
	var scene: Node = (load(SCENES[zone]) as PackedScene).instantiate()
	tree.root.add_child(scene)
	return scene


func _drop(tree: SceneTree, scene: Node) -> void:
	tree.root.remove_child(scene)
	scene.free()


func _near(scene: Node, zone: String, at: Vector3) -> Dictionary:
	scene._rover.global_position = at
	return scene._valles_near() if zone == VALLES else scene._olympus_near()


func _scene_problems(scene: Node, prop: CampProps, zone: String) -> Array[String]:
	var problems: Array[String] = []
	var here: Vector3 = Camp.position(zone)
	if prop.is_shown() or not _near(scene, zone, here).is_empty():
		problems.append("%s: a shut camp shows nothing and is no target" % zone)
	GameState.camps_open.append(zone)
	GameState.camps_changed.emit()
	if not prop.is_shown():
		problems.append("%s: the camp shows once open" % zone)
	var near: Dictionary = _near(scene, zone, here)
	if near.get("kind", "") != "camp" or scene._hub_verb(near) == "":
		problems.append("%s: at the camp the hub offers %s" % [zone, near])
		return problems
	# The prompt is told in the log.
	scene._hub_near = near
	scene._told_hub = ""
	scene._tell_hub()
	var log_lines: Array = scene._hud._log_lines
	if log_lines.is_empty() or not str(log_lines[-1]).begins_with("CAMP:"):
		problems.append("%s: the camp's prompt is not told: %s" % [zone, log_lines])
	# E buys a night when none is held.
	GameState.camp_supplies = 0
	GameState.credits = 500
	GameState.player_places[GameState.local_player_id] = [zone, 0]
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, here)
	scene._use_hub(near)
	if GameState.camp_supplies != 1 or GameState.credits != 500 - Camp.SUPPLY_COST_CREDITS:
		problems.append("%s: E at the camp buys a night: %d held, %d CR" % [zone, GameState.camp_supplies, GameState.credits])
	# Wherever two are in reach, the way down, the sign and the crawl hatch come first.
	var firsts: Dictionary[String, Vector3] = {
		"hatch": VallesDepth.hatch_position() if zone == VALLES else OlympusDepth.hatch_position(),
		"sign": VallesDepth.sign_position() if zone == VALLES else OlympusDepth.sign_position(),
		"crawl_hatch": VallesCrawl.hub_position() if zone == VALLES else OlympusCrawl.hub_position(),
	}
	for kind: String in firsts:
		var other: Vector3 = firsts[kind]
		var edge: Vector3 = other.move_toward(here, ZoneDepth.REACH_M - 0.05)
		var got: String = str(_near(scene, zone, edge).get("kind", ""))
		if got == "camp" or got == "":
			problems.append("%s: at the edge of the %s's reach the hub offers '%s'" % [zone, kind, got])
	GameState.camps_open.clear()
	GameState.camps_changed.emit()
	if prop.is_shown():
		problems.append("%s: the camp hides again when shut" % zone)
	return problems


# --- The quests -------------------------------------------------------------------------

func test_both_quests_are_clean_data() -> String:
	var problems: Array[String] = []
	for zone: String in FAR:
		var quest: Dictionary = _quest(QUESTS[zone])
		if quest.is_empty():
			problems.append("%s is not shipped" % QUESTS[zone])
			continue
		if QuestEngine.data_problem(quest) != "":
			problems.append("%s: %s" % [QUESTS[zone], QuestEngine.data_problem(quest)])
		if quest.get("camp") != zone or quest.get("zone") != zone:
			problems.append("%s carries its camp and zone" % QUESTS[zone])
		for line: String in [str(quest["offer_line"]), str(quest["rewards"]["phone"])]:
			if QuestEngine.phone_line(line) == line:
				problems.append("%s: the line %s is missing" % [QUESTS[zone], line])
	return "\n".join(problems)


func test_each_quest_waits_for_a_visit_and_its_level_then_opens_its_camp() -> String:
	var problems: Array[String] = []
	for zone: String in FAR:
		var gs: GameStateScript = _state(zone)
		var who: Array[String] = [HOST]
		gs.lab_xp = gs.xp_for_level(LEVELS[zone])
		QuestEngine.update(gs, who)
		if gs.camps_open.has(zone):
			problems.append("%s: opened before a visit" % zone)
		gs.action_counts[HOST] = { "reached_" + zone: { "count": 1, "xp": 0 } }
		gs.lab_xp = gs.xp_for_level(LEVELS[zone] - 1)
		QuestEngine.update(gs, who)
		if gs.camps_open.has(zone):
			problems.append("%s: opened under level %d" % [zone, LEVELS[zone]])
		gs.lab_xp = gs.xp_for_level(LEVELS[zone])
		QuestEngine.update(gs, who)
		if not gs.camps_open.has(zone) or gs.camps_open.has(FAR[1 - FAR.find(zone)]):
			problems.append("%s: a visit at level %d opens its camp, not the other: %s" % [zone, LEVELS[zone], gs.camps_open])
		var title: String = str(_quest(QUESTS[zone]).get("title", "?"))
		var board: Array = NoticeBoard.lines(QuestEngine.quests(), gs.quest_state, gs.player_quest_state.get(HOST, {}), "zone", zone)
		if not board.any(func(line: String) -> bool: return line.contains(title)):
			problems.append("%s: the notice board lists %s" % [zone, title])
		gs.free()
	return "\n".join(problems)


## Shut, then the quest, supplies, a night and the pay: as host alone, and as a guest with a friend.
func test_the_whole_night_from_a_shut_camp_to_the_pay_as_host_and_as_guest() -> String:
	var problems: Array[String] = []
	for zone: String in FAR:
		for who: String in [HOST, GUEST]:
			var problem: String = _farm(zone, who == GUEST, func(gs: GameStateScript, beds: Node, clock: Node) -> String:
				return _whole_night(gs, beds, clock, zone, who))
			if problem != "":
				problems.append("%s as %s: %s" % [zone, who, problem])
	return "\n".join(problems)


func _whole_night(gs: GameStateScript, beds: Node, clock: Node, zone: String, who: String) -> String:
	var out: Array[String] = []
	_hub(gs, zone, [who], false, 0)
	if gs.buy_camp_supplies(who) == "" or gs.credits != 500:
		out.append("a shut camp sells nothing")
	gs.camp_supplies = 1
	if gs.go_to_bed(who) == "" or gs.camp_supplies != 1:
		out.append("a shut camp is no bed")
	gs.camp_supplies = 0
	gs.lab_xp = gs.xp_for_level(LEVELS[zone])
	gs.action_counts[who] = { "reached_" + zone: { "count": 1, "xp": 0 } }
	var ids: Array[String] = [who]
	QuestEngine.update(gs, ids)
	if gs.go_to_bed(who) != Camp.sleep_problem(zone, true, 0, true, true, 0):
		out.append("no supplies, no night")
	if gs.buy_camp_supplies(who) != "" or gs.credits != 500 - Camp.SUPPLY_COST_CREDITS:
		out.append("supplies cost %d CR: %d left" % [Camp.SUPPLY_COST_CREDITS, gs.credits])
	if who == GUEST and beds.go_to_bed(HOST) != "":
		out.append("the host goes to bed at home")
	if clock.get_day_index() != 1:
		out.append("the day waits for the camper")
	var why: String = gs.go_to_bed(who)
	if why != "" or clock.get_day_index() != 2:
		out.append("the night ends the day: '%s', %s" % [why, clock.format_now()])
	_wake(gs)
	QuestEngine.update(gs, ids)
	if gs.credits != 500 - Camp.SUPPLY_COST_CREDITS or gs.camp_supplies != 0:
		out.append("one supply and no fee: %d CR, %d held" % [gs.credits, gs.camp_supplies])
	if gs.place_of(who) != zone or gs.depth_of(who) != 0:
		out.append("they wake at the camp, not at %s" % gs.place_of(who))
	if _count(gs, who, "camp_night_" + zone) != 1 or _count(gs, who, Camp.NIGHT_COUNT) != 0:
		out.append("the night counts once, and not for Two Sunsets")
	var wanted: int = int(_quest(QUESTS[zone]).get("rewards", {}).get("xp_certificate", -1))
	if not QuestEngine.is_done(gs, QUESTS[zone], who) or _paid(gs, who, QUESTS[zone]) != wanted:
		out.append("the quest pays a %d XP certificate: %s" % [wanted, gs.xp_certificates])
	return "\n".join(out)


# --- The suit after a night ---------------------------------------------------------------

func test_a_camper_wakes_with_a_full_suit_and_the_day_drains_it_again() -> String:
	var problems: Array[String] = []
	for zone: String in FAR:
		var problem: String = _farm(zone, false, func(gs: GameStateScript, _beds: Node, _clock: Node) -> String:
			var out: Array[String] = []
			_hub(gs, zone, [HOST, GUEST])
			gs.cold_since[HOST] = 0.5
			gs.cold_since[GUEST] = 0.5
			if gs.go_to_bed(HOST) != "":
				out.append("the camper goes to bed")
			GameClock.elapsed_days = 0.99
			if gs.cold_of(HOST) < 100.0:
				out.append("setup: a night uses up a suit, got %d %%" % int(gs.cold_of(HOST)))
			_wake(gs)
			if gs.cold_of(HOST) != 0.0:
				out.append("the camper wakes with %d %% of the suit used" % int(gs.cold_of(HOST)))
			if gs.cold_of(GUEST) < 100.0:
				out.append("who did not camp gets no air: %d %%" % int(gs.cold_of(GUEST)))
			GameClock.elapsed_days += 2.0 * HOUR
			if gs.cold_of(HOST) <= 0.0:
				out.append("the new day uses the suit again")
			return "\n".join(out))
		if problem != "":
			problems.append("%s: %s" % [zone, problem])
	return "\n".join(problems)


func test_a_night_at_olympus_keeps_the_pay_for_the_trips_finds() -> String:
	return _farm(OLYMPUS, true, func(gs: GameStateScript, beds: Node, _clock: Node) -> String:
		var problems: Array[String] = []
		_hub(gs, OLYMPUS, [HOST])
		gs.cold_since[HOST] = GameClock.elapsed_days
		var before: Array[int] = [gs.credits, gs.crystal_ore]
		var why: String = _take_olympus_find(gs, HOST)
		var paid: Array[int] = [gs.credits, gs.crystal_ore]
		if why != "" or paid == before:
			return "setup: no find was paid ('%s')" % why
		if gs.go_to_bed(HOST) != "":
			problems.append("the camper goes to bed")
		# A friend is still up: the heat is checked through the evening too.
		GameClock.elapsed_days = 0.98
		gs.check_olympus_heat()
		beds.go_to_bed(GUEST)  # the last sleeper clears in_bed before the morning jump
		_wake(gs)
		if [gs.credits, gs.crystal_ore] != paid:
			problems.append("the night took the find's pay back: %s, had %s" % [[gs.credits, gs.crystal_ore], paid])
		# Yesterday's find is banked: today's heat cannot take it.
		GameClock.elapsed_days += 11.0 * HOUR
		gs.check_olympus_heat()
		if [gs.credits, gs.crystal_ore] != paid:
			problems.append("the next day's heat took yesterday's pay: %s, had %s" % [[gs.credits, gs.crystal_ore], paid])
		return "\n".join(problems), 0.5)


## The camp is no shelter from the heat rule: before the night, and on the day after one.
func test_heat_still_costs_a_trips_finds_without_a_camp_and_the_day_after() -> String:
	var problems: Array[String] = []
	for camped: bool in [false, true]:
		var problem: String = _farm(OLYMPUS, false, func(gs: GameStateScript, _beds: Node, _clock: Node) -> String:
			_hub(gs, OLYMPUS, [HOST])
			gs.cold_since[HOST] = GameClock.elapsed_days
			if camped:
				gs._olympus_overloaded[HOST] = true  # overheated yesterday, then camped
				if gs.go_to_bed(HOST) != "":
					return "the camper goes to bed"
				_wake(gs)
			var before: Array[int] = [gs.credits, gs.crystal_ore]
			if _take_olympus_find(gs, HOST) != "" or [gs.credits, gs.crystal_ore] == before:
				return "setup: no find was paid"
			GameClock.elapsed_days += 10.5 * HOUR
			gs.check_olympus_heat()
			if [gs.credits, gs.crystal_ore] != before:
				return "the heat did not take the find's pay: %s, had %s" % [[gs.credits, gs.crystal_ore], before]
			return "", 0.1)
		if problem != "":
			problems.append("%s: %s" % ["the day after a night" if camped else "no camp", problem])
	return "\n".join(problems)


## The camps that were here before: cold is reset at the Ice Caves and Polar Caps, nowhere else.
func test_nights_at_the_older_camps_are_as_before() -> String:
	var problems: Array[String] = []
	var wanted: Dictionary[String, bool] = {
		"lava_tubes": false, "flooded_aquifer": false, "colony_mine": false, "ice_caves": true, "polar_caps": true,
	}
	for zone: String in wanted:
		var problem: String = _farm(zone, false, func(gs: GameStateScript, _beds: Node, _clock: Node) -> String:
			var out: Array[String] = []
			_hub(gs, zone, [HOST], true, 2)
			gs.cold_since[HOST] = GameClock.elapsed_days
			if gs.go_to_bed(HOST) != "" or gs.camp_supplies != 1 or _count(gs, HOST, Camp.night_key(zone)) != 1:
				out.append("a night costs one supply and counts once")
			var stamp: float = gs.cold_since[HOST]
			var morning: float = floorf(GameClock.elapsed_days) + 1.0
			GameClock.elapsed_days = morning
			gs._warm_cold_campers()
			if gs.cold_since[HOST] != (morning if wanted[zone] else stamp):
				out.append("the stamp after the night is %s" % gs.cold_since[HOST])
			return "\n".join(out))
		if problem != "":
			problems.append("%s: %s" % [zone, problem])
	return "\n".join(problems)


# --- Saves --------------------------------------------------------------------------------

func test_both_camps_save_and_an_older_farm_still_loads() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state(VALLES)
	gs.camps_open.assign(FAR)
	gs.camp_supplies = 2
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var back: GameStateScript = _state(VALLES)
	if back.farm_from_dict(data) != "" or back.camps_open != gs.camps_open or back.camp_supplies != 2:
		problems.append("a farm with both camps open loads again: %s, %d" % [back.camps_open, back.camp_supplies])
	# A farm from before these camps: past the level and the visit, none of this saved.
	var old: Dictionary = data.duplicate(true)
	old["camps_open"] = ["ice_caves", "polar_caps"]
	for key: String in ["quest_state", "player_quest_state"]:
		if old.get(key) is Dictionary:
			(old[key] as Dictionary).clear()
	var older: GameStateScript = _state(VALLES)
	if older.farm_from_dict(old) != "" or older.camps_open != ["ice_caves", "polar_caps"]:
		problems.append("an older farm loads as it was: %s" % [older.camps_open])
	older.lab_xp = older.xp_for_level(55)
	older.action_counts[HOST] = { "reached_" + VALLES: { "count": 3, "xp": 0 }, "reached_" + OLYMPUS: { "count": 1, "xp": 0 } }
	var ids: Array[String] = [HOST]
	QuestEngine.update(older, ids)
	for zone: String in FAR:
		if not older.camps_open.has(zone):
			problems.append("an older farm that has been to %s is offered its night" % zone)
	for state: GameStateScript in [gs, back, older]:
		state.free()
	return "\n".join(problems)


func test_getting_up_at_olympus_exposes_the_finds_to_heat_again() -> String:
	return _farm(OLYMPUS, true, func(gs: GameStateScript, _beds: Node, _clock: Node) -> String:
		_hub(gs, OLYMPUS, [HOST])
		gs.cold_since[HOST] = GameClock.elapsed_days
		var before: Array[int] = [gs.credits, gs.crystal_ore]
		if _take_olympus_find(gs, HOST) != "" or [gs.credits, gs.crystal_ore] == before:
			return "Setup: no find was paid."
		if gs.go_to_bed(HOST) != "" or gs.get_up(HOST) != "":
			return "Setup: the camper could not sleep and get up."
		GameClock.elapsed_days += 10.5 * HOUR
		gs.check_olympus_heat()
		if gs.go_to_bed(HOST) != "" or gs.camp_supplies != 0:
			return "The second sleep must still be free."
		return "" if [gs.credits, gs.crystal_ore] == before else "The awake camper kept the finds at full heat.", 0.1)

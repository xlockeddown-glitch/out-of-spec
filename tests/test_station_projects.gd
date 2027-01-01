extends RefCounted
## Slices 1185 and 1186: the rules of the station projects. Deliveries, the two ends, the small daily thing and the save.

const Commands := preload("res://scripts/autoload/FarmCommands.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Session := preload("res://scripts/autoload/CoopSession.gd")
const Rovers := preload("res://scripts/autoload/CoopRovers.gd")
const ME: String = "player_1"
const PAL: String = "player_2"
const BRIDGE: String = StationProjects.FOOTBRIDGE
const LAMPS: String = StationProjects.LAMP_LINE
const KETTLE: String = StationProjects.KETTLE_ROOM
const PICNIC: String = StationProjects.PICNIC_SPOT
const BELT: String = "asteroid_belt"
const SEEDS: Array[int] = [1, 424242, 7, 990017]


## Runs `body` with a farm two players stand on, and frees it all again.
func _with(body: Callable) -> String:
	var clock: float = GameClock.elapsed_days
	var blocked: bool = GameClock.is_blocking_signals()
	GameClock.set_block_signals(true)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12.0)
	var farm := Farm.new()
	var walkers := Walkers.new()
	var session := Session.new()
	var rovers := Rovers.new()
	var commands := Commands.new()
	farm.local_player_id = ME
	farm.set_world_seed(424242)
	farm.build_registry()
	farm.ensure_player_rover(PAL)
	farm.guest_ids["pal".sha256_text()] = PAL
	farm.walkers_node = walkers
	farm.rovers_node = rovers
	session.players.assign([ME, PAL])
	walkers.farm = farm
	walkers.session = session
	walkers.rovers = rovers
	rovers.session = session
	rovers.farm = farm
	commands.rovers = rovers
	commands.state = farm
	commands.walkers = walkers
	commands.session = session
	for who: String in [ME, PAL]:
		farm.player_places[who] = [ZonePresence.FARM, 0]
	var said: Variant = body.call(farm, commands)
	for node: Node in [walkers, rovers, session, farm, commands]:
		node.free()
	GameClock.elapsed_days = clock
	GameClock.set_block_signals(blocked)
	return said if said is String else "The test stopped early."


func _put(farm: Node, who: String, at: Vector2) -> void:
	farm._walkers().stand(who, Vector3(at.x, 0.0, at.y))


func _crop(id: String, in_spec: bool = true, more: Dictionary = {}) -> Dictionary:
	return {"crop_id": id, "in_spec": in_spec}.merged(more)


## The open project with everything for `stage` brought.
func _ready_at(farm: Node, id: String, stage: int) -> void:
	farm.station_projects = StationProjects.fresh()
	farm.station_projects.open = id
	farm.station_projects.stage = stage
	for need: Dictionary in StationProjects.needs(id, stage):
		farm.station_projects.brought[need.item] = int(need.n)


# --- The table ------------------------------------------------------------------

func test_each_stage_takes_two_things_and_each_project_all_three_places() -> String:
	if StationProjects.ids() != ([BRIDGE, LAMPS, KETTLE, PICNIC] as Array[String]):
		return "Four projects, got %s." % [StationProjects.ids()]
	for id: String in StationProjects.ids():
		var from: Dictionary = {}
		if StationProjects.stages(id).size() != 3:
			return "%s needs three stages." % id
		for stage: int in 3:
			var row: Dictionary = StationProjects.stages(id)[stage]
			for key: String in ["name", "needs", "hold", "done"]:
				if not row.has(key):
					return "%s, stage %d has no %s." % [id, stage, key]
			for need: Dictionary in row.needs:
				var item: Dictionary = StationProjects.item(need.item)
				if item.is_empty() or int(need.n) < 1 or str(need.get("for", "")) == "":
					return "%s, stage %d: %s has no name, number or reason." % [id, stage, need.item]
				from[item.from] = true
				if item.from == "the fields" and DataManager.get_record(&"crops", StringName(need.item)).is_empty():
					return "%s is no crop." % need.item
		if not from.has_all(["the fields", "the mine", "the spider dome"]):
			return "%s should take things from the fields, the mine and the dome: %s." % [id, from.keys()]
	return ""


# --- Starting and bringing ---------------------------------------------------------

func test_one_project_is_open_at_a_time() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_put(farm, ME, StationProjects.board_at())
		_put(farm, PAL, StationProjects.board_at())
		if commands.execute(ME, &"start_station_project", ["a_moon"]) == "" or commands.execute(ME, &"start_station_project", [LAMPS]) == "":
			return "An unknown project, or one in caves nobody can reach yet, must not start."
		if commands.execute(PAL, &"start_station_project", [BRIDGE]) != "" or StationProjects.open_id(farm) != BRIDGE:
			return "The friend may pick one."
		farm.zones_unlocked.append("ice_caves")
		if commands.execute(ME, &"start_station_project", [LAMPS]) != StationProjects.word("one_open") or StationProjects.open_id(farm) != BRIDGE:
			return "A second one must wait."
		farm.station_projects = StationProjects.fresh()
		farm.station_projects.done[BRIDGE] = 3
		if commands.execute(ME, &"start_station_project", [BRIDGE]) == "":
			return "A finished one can't be started again."
		return commands.execute(ME, &"start_station_project", [LAMPS]))


func test_a_press_brings_what_is_needed_and_no_more() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_put(farm, ME, StationProjects.board_at())
		_put(farm, PAL, StationProjects.board_at())
		farm.stone = 5
		commands.execute(ME, &"start_station_project", [BRIDGE])
		var needed: int = StationProjects.needs(BRIDGE, 0)[0].n
		if commands.execute(ME, &"bring_station_project", [BRIDGE, 0, "stone", 0]) != "" or farm.stone != 0 or StationProjects.brought(farm, "stone") != 5:
			return "All five stones should be there: %s." % farm.station_projects
		farm.stone = 100
		# The friend's page still said 0, and mine too if I pressed twice.
		for who: String in [ME, PAL]:
			if commands.execute(who, &"bring_station_project", [BRIDGE, 0, "stone", 0]) != StationProjects.word("changed") or farm.stone != 100:
				return "A late press took stone."
		if commands.execute(PAL, &"bring_station_project", [BRIDGE, 0, "stone", 5]) != "" or farm.stone != 100 - needed + 5:
			return "Only what was missing goes: %d left." % farm.stone
		if commands.execute(PAL, &"bring_station_project", [BRIDGE, 0, "stone", needed]) == "" or farm.stone != 100 - needed + 5:
			return "A full pile takes nothing."
		for args: Array in [[BRIDGE, 1, "stone", 0], [LAMPS, 0, "stone", 0], [BRIDGE, 0, "silk", 0], [BRIDGE, 0, "credits", 0], [BRIDGE, -1, "stone", 0]]:
			if commands.execute(ME, &"bring_station_project", args) == "":
				return "This must be refused: %s." % [args]
		if commands.execute(ME, &"bring_station_project", [BRIDGE, 0, "dust_turnip", 0]) != StationProjects.word("short"):
			return "None on the farm, none brought."
		return "")


func test_the_worst_goes_first_and_what_is_spoken_for_stays() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_put(farm, ME, StationProjects.board_at())
		commands.execute(ME, &"start_station_project", [BRIDGE])
		var n: int = StationProjects.needs(BRIDGE, 0)[1].n
		farm.harvest_bin.clear()
		farm.harvest_bin.append(_crop("dust_turnip", true, {"gift_id": "a"}))
		farm.harvest_bin.append(_crop("dust_turnip", true, {"advance": 4}))
		farm.harvest_bin.append(_crop("biscuit_reed", false))
		for i: int in n:
			farm.harvest_bin.append(_crop("dust_turnip"))
		farm.harvest_bin.append(_crop("dust_turnip", false))
		farm.harvest_bin.append(_crop("dust_turnip", false))
		if StationProjects.stock(farm, "dust_turnip") != n + 2:
			return "The gift and the crop sold ahead don't count: %d." % StationProjects.stock(farm, "dust_turnip")
		var problem: String = commands.execute(ME, &"bring_station_project", [BRIDGE, 0, "dust_turnip", 0])
		var left: Array = farm.harvest_bin.filter(func(entry: Dictionary) -> bool: return entry.crop_id == "dust_turnip")
		if problem != "" or left.size() != 4 or left.any(func(entry: Dictionary) -> bool: return not entry.in_spec) \
				or not left.any(func(entry: Dictionary) -> bool: return entry.has("gift_id")) or not left.any(func(entry: Dictionary) -> bool: return entry.has("advance")):
			return "%s Left: %s." % [problem, left]
		return "")


func test_silk_ore_and_ice_come_off_the_farms_own_counts() -> String:
	return _with(func(farm: Node, _commands: Node) -> String:
		farm.optical_silk_spools = 6
		farm.crystal_ore = 20
		farm.ice_cores_held = 3
		for item: String in ["silk", "crystal_ore", "ice_core"]:
			var before: int = StationProjects.stock(farm, item)
			StationProjects._take(farm, item, 2)
			if before < 3 or StationProjects.stock(farm, item) != before - 2:
				return "%s went from %d to %d." % [item, before, StationProjects.stock(farm, item)]
		return "")


# --- The two ends --------------------------------------------------------------------

func test_two_players_put_a_stage_up_together() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_ready_at(farm, BRIDGE, 0)
		_put(farm, ME, StationProjects.site_at(BRIDGE))
		_put(farm, PAL, StationProjects.site_at(BRIDGE))
		if commands.execute(ME, &"hold_station_project", [BRIDGE, 0]) != "" or not StationProjects.holds(farm, ME, BRIDGE) or StationProjects.built(farm, BRIDGE) != 0:
			return "The first press only holds: %s." % farm.project_hold
		if commands.execute(ME, &"hold_station_project", [BRIDGE, 0]) != StationProjects.word("held") or StationProjects.built(farm, BRIDGE) != 0:
			return "One player can't be both ends."
		if StationProjects.site_state(farm, PAL, BRIDGE) != "help" or commands.execute(PAL, &"hold_station_project", [BRIDGE, 0]) != "":
			return "The friend takes the other end."
		if StationProjects.built(farm, BRIDGE) != 1 or not farm.project_hold.is_empty() or not farm.station_projects.brought.is_empty():
			return "Stage one is up: %s." % farm.station_projects
		if commands.execute(PAL, &"hold_station_project", [BRIDGE, 0]) != StationProjects.word("late") or StationProjects.built(farm, BRIDGE) != 1:
			return "A late press does nothing."
		return "")


func test_alone_a_prop_takes_the_other_end() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_ready_at(farm, BRIDGE, 2)
		_put(farm, ME, StationProjects.site_at(BRIDGE))
		commands.execute(ME, &"hold_station_project", [BRIDGE, 2])
		var at: int = farm.project_hold.at
		var wait: int = int(StationProjects.number("hold", "alone_s") * 1000.0)
		StationProjects.tidy(farm, at + wait - 50)
		if StationProjects.is_done(farm, BRIDGE):
			return "Too soon."
		StationProjects.tidy(farm, at + wait)
		if not StationProjects.is_done(farm, BRIDGE) or StationProjects.open_id(farm) != "" or not farm.project_hold.is_empty():
			return "After the wait it is up: %s." % farm.station_projects
		return "")


func test_walking_off_lets_go_and_a_friend_can_start_again() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_ready_at(farm, BRIDGE, 0)
		_put(farm, ME, StationProjects.site_at(BRIDGE))
		_put(farm, PAL, StationProjects.site_at(BRIDGE))
		commands.execute(PAL, &"hold_station_project", [BRIDGE, 0])
		_put(farm, PAL, StationProjects.site_at(BRIDGE) + Vector2(9.0, 0.0))
		if commands.execute(ME, &"hold_station_project", [BRIDGE, 0]) != "" or not StationProjects.holds(farm, ME, BRIDGE) or StationProjects.built(farm, BRIDGE) != 0:
			return "A friend who walked off doesn't count as the other end."
		_put(farm, ME, StationProjects.site_at(BRIDGE) + Vector2(9.0, 0.0))
		StationProjects.tidy(farm, farm.project_hold.at + 60000)
		if not farm.project_hold.is_empty() or StationProjects.built(farm, BRIDGE) != 0 or StationProjects.dropped_text(farm, BRIDGE) == "":
			return "Nobody there, nothing held, nothing built."
		_put(farm, PAL, StationProjects.site_at(BRIDGE))
		commands.execute(PAL, &"hold_station_project", [BRIDGE, 0])
		farm._walkers().session.players.assign([ME])
		StationProjects.tidy(farm, farm.project_hold.at + 100)
		if not farm.project_hold.is_empty():
			return "A friend who left the game still holds it."
		return "")


func test_nothing_goes_up_with_something_missing() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_ready_at(farm, BRIDGE, 1)
		farm.station_projects.brought["silk"] = 1
		_put(farm, ME, StationProjects.site_at(BRIDGE))
		var said: String = commands.execute(ME, &"hold_station_project", [BRIDGE, 1])
		var left: int = int(StationProjects.needs(BRIDGE, 1)[0].n) - 1
		if not farm.project_hold.is_empty() or not "%d silk spools" % left in said:
			return "It should say what is missing: %s" % said
		if StationProjects.site_state(farm, ME, BRIDGE) != "missing":
			return "Got %s." % StationProjects.site_state(farm, ME, BRIDGE)
		return "")


func test_the_ice_caves_need_the_player_in_the_cave() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_ready_at(farm, LAMPS, 0)
		var at: Vector2 = StationProjects.site_at(LAMPS)
		_put(farm, ME, at)
		if commands.execute(ME, &"hold_station_project", [LAMPS, 0]) != StationProjects.word("far_site"):
			return "The same spot on the farm isn't the cave."
		farm.rover_zone = "ice_caves"
		farm.rover_depth = 0
		farm.player_places[ME] = ["ice_caves", 0]
		farm._walkers().out.erase(ME)
		farm._walkers().in_zone[ME] = {"zone": "ice_caves", "depth": 0, "pose": [at.x, 0.0, at.y, 0.0, 0.0]}
		var said: String = commands.execute(ME, &"hold_station_project", [LAMPS, 0])
		if said != "":
			return "On foot in the first hall: %s" % said
		farm.rover_depth = 1
		farm.player_places[ME] = ["ice_caves", 1]
		farm._walkers().in_zone[ME].depth = 1
		if StationProjects.by_site(farm, ME, LAMPS):
			return "One level down isn't there."
		return "")


# --- Every day after --------------------------------------------------------------------

func test_each_player_has_one_visit_a_day() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		var day: int = GameClock.get_day_index()
		_put(farm, ME, StationProjects.site_at(BRIDGE, true))
		_put(farm, PAL, StationProjects.site_at(BRIDGE, true))
		if commands.execute(ME, &"visit_station_project", [BRIDGE, day]) == "":
			return "There is no bridge yet."
		farm.station_projects = StationProjects.fresh()
		farm.station_projects.done[BRIDGE] = day
		var skill: Dictionary = farm.player_skill_xp.get(ME, {}).duplicate()
		if commands.execute(ME, &"visit_station_project", [BRIDGE, day]) != "" or StationProjects.today(farm, BRIDGE) != [ME]:
			return "My visit counts: %s." % farm.station_projects
		var after: Dictionary = farm.player_skill_xp.get(ME, {}).duplicate()
		if after == skill:
			return "A visit gives a little skill."
		if commands.execute(ME, &"visit_station_project", [BRIDGE, day]) == "" or farm.player_skill_xp[ME] != after:
			return "Once a day."
		if commands.execute(PAL, &"visit_station_project", [BRIDGE, day]) != "" or StationProjects.today(farm, BRIDGE) != [ME, PAL]:
			return "My friend has their own."
		if not "twig" in StationProjects.visit_text(farm, PAL, BRIDGE, false):
			return "It tells of the race."
		GameClock.elapsed_days += 1.0
		if not StationProjects.today(farm, BRIDGE).is_empty() or commands.execute(ME, &"visit_station_project", [BRIDGE, day]) == "" \
				or commands.execute(ME, &"visit_station_project", [BRIDGE, day + 1]) != "":
			return "The next day it is new, and a press from yesterday is late."
		return "")


func test_the_twig_takes_the_same_time_for_everyone_who_looks() -> String:
	var seen: Dictionary = {}
	for day: int in 20:
		var took: float = StationProjects.twig_s(5, day, ME)
		seen[took] = true
		if took < 6.0 or took > 15.0 or took != StationProjects.twig_s(5, day, ME):
			return "Day %d: %s." % [day, took]
	return "" if seen.size() > 10 else "It hardly changes."


# --- The save -----------------------------------------------------------------------------

func test_a_farm_goes_through_a_file() -> String:
	return _with(func(farm: Node, _commands: Node) -> String:
		var next: Node = Farm.new()
		next.build_registry()
		next.local_player_id = ME
		_ready_at(farm, LAMPS, 1)
		farm.next_player_number = 3
		farm.station_projects.done[BRIDGE] = 4
		farm.station_projects.day = 7
		farm.station_projects.today = {BRIDGE: [ME]}
		farm.project_hold = {"id": LAMPS, "stage": 1, "by": ME, "at": 5}
		var data: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var problem: String = next.farm_dict_problem(data)
		if problem == "":
			next.farm_from_dict(data)
			if next.station_projects != farm.station_projects or typeof(next.station_projects.stage) != TYPE_INT:
				problem = "Got %s, wanted %s." % [next.station_projects, farm.station_projects]
			elif not next.project_hold.is_empty() or data.has("project_hold"):
				problem = "Who holds an end is not for the file."
		if problem == "":
			data.gem_state[StationProjects.KEY].open = "a_moon"
			data.gem_state[StationProjects.KEY].done["a_star"] = 2
			next.farm_from_dict(data)
			if next.station_projects.open != "" or next.station_projects.done != {BRIDGE: 4}:
				problem = "One this game doesn't know goes: %s." % next.station_projects
		if problem == "":
			data.gem_state.erase(StationProjects.KEY)
			problem = next.farm_dict_problem(data)
			next.farm_from_dict(data)
			if problem == "" and not next.station_projects.is_empty():
				problem = "An older save has none."
		if problem == "":
			data.gem_state[StationProjects.KEY] = {"open": 3}
			if next.farm_dict_problem(data) == "":
				problem = "A damaged save must be refused."
		next.free()
		return problem)


func test_only_a_sound_save_is_taken() -> String:
	var good: Dictionary = StationProjects.fresh()
	if StationProjects.saved_problem(good) != "" or StationProjects.saved_problem({}) != "":
		return "A new one is sound."
	for change: Dictionary in [{"open": 2}, {"stage": 3}, {"stage": 0.5}, {"stage": -1}, {"brought": []}, {"brought": {"stone": -1}},
			{"done": {"footbridge": "x"}}, {"today": {"footbridge": "me"}}, {"today": {"footbridge": [1]}}, {"day": NAN}, {"more": 1}]:
		if StationProjects.saved_problem(good.merged(change, true)) == "":
			return "This must be refused: %s." % change
	for bad: Variant in [[], {"id": BRIDGE}, {"id": "x", "stage": 0, "by": ME, "at": 1}, {"id": BRIDGE, "stage": 9, "by": ME, "at": 1},
			{"id": PICNIC, "stage": 1, "by": ME, "at": 1}, {"id": PICNIC, "stage": 1, "by": ME, "at": 1, "work": [0, 0, 4, 0], "mate": ""}, {"id": PICNIC, "stage": 1, "by": ME, "at": 1, "work": [0, 0, 0], "mate": ""},
			{"id": KETTLE, "stage": 2, "by": ME, "at": 1, "work": [NAN, 0], "mate": ""}, {"id": KETTLE, "stage": 2, "by": ME, "at": 1, "work": [20.0, 0], "mate": 2},
			{"id": KETTLE, "stage": 0, "by": ME, "at": 1, "work": [20.0, 0], "mate": ""}]:
		if StationProjects.hold_problem(bad) == "":
			return "This hold must be refused: %s." % [bad]
	var over: Dictionary = StationProjects.fresh()
	over.open = BRIDGE
	over.brought = {"stone": 999, "silk": 3}
	over = StationProjects.clean(over)
	return "" if over.brought == {"stone": int(StationProjects.needs(BRIDGE, 0)[0].n)} else "No more than is needed: %s." % over.brought


# --- Where it all stands -------------------------------------------------------------------

func _cells(box: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var low: Vector2i = Terrain.cell_at(box.position)
	var high: Vector2i = Terrain.cell_at(box.end)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			out.append(Vector2i(x, z))
	return out


func test_the_ground_is_free_on_every_farm() -> String:
	var problems: PackedStringArray = []
	for thing: Array in [["the project board", ProjectBoard.footprint()], ["the footbridge", Footbridge.footprint()]]:
		var box: Rect2 = thing[1]
		for other: Dictionary in StationProjects.ids().map(func(id: String) -> Dictionary: return {"id": id}):
			if thing[0] == "the project board" and box.grow(3.0).has_point(StationProjects.site_at(other.id)) and StationProjects.row(other.id).zone == "farm":
				problems.append("%s is on a site." % thing[0])
		for stop: Dictionary in CoffeeTruck.stops():
			if box.grow(0.5).has_point(stop.post) or box.grow(1.0).has_point(stop.hatch):
				problems.append("%s is at a truck stop." % thing[0])
		for pitch: Vector2 in GameState.Shoes.SITES:
			if GameState.Shoes.lane(pitch).grow(0.5).intersects(box):
				problems.append("%s is in the horseshoe lane at %s." % [thing[0], pitch])
		for at: Vector2 in CoffeeTruck.loop_points():
			if at.distance_to(at.clamp(box.position, box.end)) < CoffeeTruck.width_m() * 0.5 + 0.2:
				problems.append("The coffee truck drives through %s at %s." % [thing[0], at])
				break
		for id: String in NpcRounds.ids():
			for i: int in floori(NpcRounds.route_length(id) / 0.5):
				var spot: Dictionary = NpcRounds.point_at(id, i * 0.5)
				var at: Vector2 = spot["at"]
				if spot["zone"] == NpcRounds.FARM and at.distance_to(at.clamp(box.position, box.end)) < 0.5:
					problems.append("%s walks through %s at %s." % [id, thing[0], at])
					break
		for world_seed: int in SEEDS:
			for prop: Dictionary in SurfaceScatter.props(world_seed) + BigScatter.props(world_seed):
				for cell: Vector2i in prop["cells"]:
					if Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M).intersects(box):
						problems.append("Seed %d: %s stands in %s." % [world_seed, prop["kind"], thing[0]])
			for prop: Dictionary in EnvScatter.permanent_props(world_seed):
				var at: Vector2 = prop["at"]
				if at.distance_to(at.clamp(box.position, box.end)) < 0.6 * float(prop["scale"]):
					problems.append("Seed %d: a plant at %s stands in %s." % [world_seed, at, thing[0]])
			# A parasol beside the board would hide the plan on it.
			var room: float = 1.5 if thing[0] == "the project board" else 0.0
			for piece: Dictionary in MapFillNear.layout(world_seed):
				var at: Vector2 = piece["at"]
				if at.distance_to(at.clamp(box.position, box.end)) < float(piece["radius"]) + room:
					problems.append("Seed %d: %s at %s is too close to %s." % [world_seed, piece["kind"], at, thing[0]])
	return "\n".join(problems.slice(0, 12))


## The board, both ends of the bridge, the spot to lift from and the part that lies there: every kind of structure,
## every digging and every stone piece is refused on each cell a player needs free.
func test_nobody_digs_or_builds_there() -> String:
	return _with(func(farm: Node, _commands: Node) -> String:
		farm.diggers[ME] = 0
		var bridge: Array[Vector2] = [StationProjects.site_at(BRIDGE), Footbridge.world_of(Footbridge.PART_AT.x, Footbridge.PART_AT.y)]
		for along: float in [-7.4, -6.6, -5.0, 0.0, 5.0, 6.6, 7.4]:
			bridge.append(Footbridge.world_of(along))
		var spots: Array = [[StationProjects.board_at(), ProjectBoard.DIG_REFUSAL]]
		for at: Vector2 in bridge:
			spots.append([at, Footbridge.DIG_REFUSAL])
		for spot: Array in spots:
			var cell: Vector2i = Terrain.cell_at(spot[0])
			_put(farm, ME, spot[0])
			for said: String in [farm.dig_problem(cell), farm.place_stone(Vector3i(cell.x, 0, cell.y), StonePieces.PAD)]:
				if said != spot[1]:
					return "At %s: %s" % [spot[0], said]
			for kind: Dictionary in Structures.KINDS:
				for rot: int in 2:
					var said: String = Structures.problem(cell, kind.id, rot, {}, {}, [], {}, farm.world_seed, [], 99)
					if said == "" or (spot[1] == ProjectBoard.DIG_REFUSAL and said != spot[1]):
						return "%s at %s: '%s'" % [kind.id, spot[0], said]
		# The ground beside the board is still the players'.
		var beside: String = Structures.problem(Terrain.cell_at(StationProjects.board_at()) + Vector2i(0, -2), "fence", 0, {}, {}, [], {}, farm.world_seed, [], 99)
		return "" if beside == "" else "Beside the board: %s" % beside)


# --- Another kind of work at the end of a stage ----------------------------------------------

## `who` walks about at the belt hub, at `at`.
func _at_belt(farm: Node, who: String, at: Vector2) -> void:
	farm.player_places[who] = [BELT, 0]
	farm.shuttle_trips[who] = {"moon": BELT, "ends_at": GameClock.elapsed_days + 2.0, "expedition": true}
	var pose: Array = [at.x, 0.0, at.y, 0.0, 0.0]
	if who == ME:
		farm._walkers().my_room = {"moon": BELT, "pose": pose}
	else:
		farm._walkers().on_moon[who] = {"moon": BELT, "pose": pose}


## `who` walks about on the floor of Valles Marineris, `off` from the picnic spot.
func _at_valles(farm: Node, who: String, off: Vector2) -> void:
	var at: Vector2 = StationProjects.site_at(PICNIC) + off
	farm.rover_zone = "valles_marineris"
	farm.rover_depth = 0
	farm.trip_on_foot = true
	farm.player_places[who] = ["valles_marineris", 0]
	farm._walkers().out.erase(who)
	farm._walkers().in_zone[who] = {"zone": "valles_marineris", "depth": 0, "pose": [at.x, 0.0, at.y, 0.0, 0.0]}


func test_one_player_knocks_in_all_four_pegs() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_ready_at(farm, PICNIC, 1)
		_at_valles(farm, ME, Vector2.ZERO)
		if StationProjects.site_state(farm, ME, PICNIC) != "corner" or commands.execute(ME, &"hold_station_project", [PICNIC, 1]) != StationProjects.word("peg_far") or not farm.project_hold.is_empty():
			return "In the middle there is no peg: %s." % StationProjects.site_state(farm, ME, PICNIC)
		var spots: Array[Vector2] = StationProjects.peg_spots()
		var full: int = int(StationProjects.number("pegs", "knocks"))
		for i: int in spots.size():
			_at_valles(farm, ME, spots[i])
			if StationProjects.site_state(farm, ME, PICNIC) != "peg" or StationProjects.peg_by(farm, ME, PICNIC) != i:
				return "Peg %d: %s." % [i, StationProjects.site_state(farm, ME, PICNIC)]
			for knock: int in full:
				if StationProjects.built(farm, PICNIC) != 1 or commands.execute(ME, &"hold_station_project", [PICNIC, 1]) != "":
					return "Peg %d, knock %d." % [i, knock]
				if StationProjects.hold_problem(farm.project_hold) != "":
					return "A guest would refuse %s." % farm.project_hold
				StationProjects.tidy(farm, farm.project_hold.get("at", 0) + 90000)
			if i < 3 and (StationProjects.pegs_in(farm, PICNIC) != i + 1 or StationProjects.peg_by(farm, ME, PICNIC) == i):
				return "Peg %d is in: %s." % [i, farm.project_hold]
			StationProjects.let_go(farm, ME)
		return "" if StationProjects.built(farm, PICNIC) == 2 and farm.project_hold.is_empty() and "all four pegs" in farm.phone_log[-1] else "The awning is up: %s, %s" % [farm.station_projects, farm.phone_log[-1]])


func test_a_friend_does_the_other_pegs() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_ready_at(farm, PICNIC, 1)
		var spots: Array[Vector2] = StationProjects.peg_spots()
		for i: int in spots.size():
			var who: String = [ME, PAL][i % 2]
			_at_valles(farm, who, spots[i])
			for knock: int in int(StationProjects.number("pegs", "knocks")):
				if commands.execute(who, &"hold_station_project", [PICNIC, 1]) != "":
					return "Peg %d by %s." % [i, who]
		if StationProjects.built(farm, PICNIC) != 2 or not "knocked in the pegs" in farm.phone_log[-1]:
			return "Both did it: %s" % farm.phone_log[-1]
		return "" if commands.execute(ME, &"hold_station_project", [PICNIC, 1]) == StationProjects.word("late") else "A late knock is harmless.")


## Plays the bellows by hand with a clock of its own. Returns how many seconds the stage took, or -1.
func _pumps(farm: Node, damped: bool, limit_s: float) -> float:
	var now_ms: int = 1000
	StationProjects.hold(farm, ME, KETTLE, 2, now_ms)
	if damped:
		StationProjects.hold(farm, PAL, KETTLE, 2, now_ms)
	while now_ms < 1000 + int(limit_s * 1000.0):
		now_ms += 100
		StationProjects.tidy(farm, now_ms)
		if StationProjects.is_done(farm, KETTLE):
			return (now_ms - 1000) / 1000.0
		if StationProjects._fire_now(farm.project_hold, now_ms).x < 62.0 and now_ms % 300 == 0:
			StationProjects.hold(farm, ME, KETTLE, 2, now_ms)
	return -1.0


func test_the_bellows_work_alone_and_take_fewer_pushes_with_a_friend() -> String:
	return _with(func(farm: Node, _commands: Node) -> String:
		var pushes: Array[int] = []
		for damped: bool in [false, true]:
			_ready_at(farm, KETTLE, 2)
			_at_belt(farm, ME, StationProjects.site_at(KETTLE))
			_at_belt(farm, PAL, StationProjects.site_at(KETTLE) + Vector2(0.5, 0.0))
			var n: Array[int] = [0]
			var count := func() -> void: n[0] += 1
			farm.project_hold_changed.connect(count)
			var took: float = _pumps(farm, damped, 30.0)
			farm.project_hold_changed.disconnect(count)
			pushes.append(n[0])
			if took < StationProjects.number("pump", "good_s") or took > 20.0:
				return "With a friend (%s) it took %s s." % [damped, took]
			if not ("held the damper" if damped else "got the fire going") in farm.phone_log[-1]:
				return "It is told: %s" % farm.phone_log[-1]
		return "" if pushes[1] < pushes[0] else "The damper should save pushes: %s." % [pushes])


func test_too_hot_spills_and_a_cold_fire_is_left_alone() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_ready_at(farm, KETTLE, 2)
		_at_belt(farm, ME, StationProjects.site_at(KETTLE))
		for i: int in 8:
			StationProjects.hold(farm, ME, KETTLE, 2, 1000)
			if StationProjects.hold_problem(farm.project_hold) != "":
				return "A guest would refuse %s." % farm.project_hold
		if farm.project_hold.work[0] != StationProjects.number("pump", "spilled"):
			return "Eight pushes at once are too many: %s." % farm.project_hold
		StationProjects.tidy(farm, 1000 + 5000)
		if farm.project_hold.is_empty() or StationProjects.is_done(farm, KETTLE):
			return "It only cools."
		StationProjects.tidy(farm, 1000 + 60000)
		if not farm.project_hold.is_empty() or StationProjects.is_done(farm, KETTLE):
			return "A cold fire nobody works is out: %s." % farm.project_hold
		if StationProjects.site_state(farm, ME, KETTLE) != "pump" or commands.execute(ME, &"hold_station_project", [KETTLE, 2]) != "":
			return "And can be started again."
		_at_belt(farm, ME, StationProjects.site_at(KETTLE) + Vector2(12.0, 0.0))
		StationProjects.tidy(farm, farm.project_hold.at + 100)
		return "" if farm.project_hold.is_empty() and StationProjects.dropped_text(farm, KETTLE) == StationProjects.word("pump_left") else "Walking off lets go: %s." % farm.project_hold)


func test_the_damper_has_one_hand_and_whoever_stays_keeps_the_fire() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_ready_at(farm, KETTLE, 2)
		var third: String = "player_3"
		farm.ensure_player_rover(third)
		farm.guest_ids["third".sha256_text()] = third
		farm._walkers().session.players.append(third)
		for who: String in [ME, PAL, third]:
			_at_belt(farm, who, StationProjects.site_at(KETTLE))
		commands.execute(ME, &"hold_station_project", [KETTLE, 2])
		if StationProjects.site_state(farm, PAL, KETTLE) != "damper" or commands.execute(PAL, &"hold_station_project", [KETTLE, 2]) != "" or farm.project_hold.mate != PAL:
			return "The friend takes the damper: %s." % farm.project_hold
		var heat: float = farm.project_hold.work[0]
		if commands.execute(PAL, &"hold_station_project", [KETTLE, 2]) != "" or farm.project_hold.work[0] > heat:
			return "The one at the damper doesn't pump."
		if commands.execute(third, &"hold_station_project", [KETTLE, 2]) != StationProjects.word("pump_full") or StationProjects.site_state(farm, third, KETTLE) != "full":
			return "There is work for two."
		_at_belt(farm, ME, StationProjects.site_at(KETTLE) + Vector2(12.0, 0.0))
		StationProjects.tidy(farm, farm.project_hold.at + 100)
		if farm.project_hold.get("by", "") != PAL or farm.project_hold.mate != "" or StationProjects.site_state(farm, PAL, KETTLE) != "pump":
			return "The friend keeps it: %s." % farm.project_hold
		return "")


func test_the_belt_project_waits_for_a_first_trip_and_a_player_there() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		_put(farm, ME, StationProjects.board_at())
		if not "the asteroid belt" in commands.execute(ME, &"start_station_project", [KETTLE]):
			return "Nobody has been there yet."
		if not "way to Valles" in commands.execute(ME, &"start_station_project", [PICNIC]):
			return "The canyon is closed."
		farm.action_counts[PAL] = {farm.REACHED_PREFIX + BELT: {"count": 1, "xp": 0}}
		if commands.execute(ME, &"start_station_project", [KETTLE]) != "":
			return "One of us has been there: %s" % StationProjects.start_problem(farm, KETTLE)
		_ready_at(farm, KETTLE, 0)
		_put(farm, ME, StationProjects.site_at(KETTLE))
		if commands.execute(ME, &"hold_station_project", [KETTLE, 0]) != StationProjects.word("far_site"):
			return "The same spot on the farm isn't the belt."
		_at_belt(farm, ME, StationProjects.site_at(KETTLE))
		if commands.execute(ME, &"hold_station_project", [KETTLE, 0]) != "":
			return "At the hub it works."
		farm.shuttle_trips[ME].ends_at = GameClock.elapsed_days - 0.1
		return "" if not StationProjects.by_site(farm, ME, KETTLE) else "The flight home has left.")


func test_tea_and_pie_once_a_day_for_each() -> String:
	return _with(func(farm: Node, commands: Node) -> String:
		var day: int = GameClock.get_day_index()
		for id: String in [KETTLE, PICNIC]:
			farm.station_projects = StationProjects.fresh()
			farm.station_projects.done[id] = day
			for who: String in [ME, PAL]:
				if id == KETTLE:
					_at_belt(farm, who, StationProjects.site_at(id))
				else:
					_at_valles(farm, who, Vector2.ZERO)
				var verb: String = StationProjects.site_verb(farm, id, StationProjects.site_state(farm, who, id))
				if verb != StationProjects.row(id).daily["verb" if who == ME else "verb_after_friend"]:
					return "%s at %s reads '%s'." % [who, id, verb]
				var first: String = commands.execute(who, &"visit_station_project", [id, day])
				if first != "" or commands.execute(who, &"visit_station_project", [id, day]) != StationProjects.row(id).daily.again:
					return "%s has one at %s: %s %s" % [who, id, first, farm.station_projects]
			if StationProjects.today(farm, id) != [ME, PAL] or not "left" in StationProjects.visit_text(farm, PAL, id, false):
				return "%s: %s" % [id, StationProjects.visit_text(farm, PAL, id, false)]
		return "")


# --- What is said -------------------------------------------------------------------

func test_each_finished_stage_is_told_in_whole_sentences() -> String:
	return _with(func(farm: Node, _commands: Node) -> String:
		for id: String in StationProjects.ids():
			for stage: int in StationProjects.stages(id).size():
				for hands: Array in [[ME], [ME, PAL]]:
					_ready_at(farm, id, stage)
					var before: int = farm.phone_count
					StationProjects._finish_stage(farm, hands)
					var told: String = farm.phone_log[-1]
					var row: Dictionary = StationProjects.stages(id)[stage]
					if farm.phone_count == before or not row.name in told or not row.done in told:
						return "%s, stage %d isn't told: %s" % [id, stage, told]
					if ".." in told or "  " in told or not told.ends_with(".") or "%" in told:
						return "%s, stage %d: %s" % [id, stage, told]
		return "")


func test_only_walking_off_is_called_walking_off() -> String:
	return _with(func(farm: Node, _commands: Node) -> String:
		_ready_at(farm, BRIDGE, 0)
		_put(farm, ME, StationProjects.site_at(BRIDGE))
		if StationProjects.dropped_text(farm, BRIDGE) != "":
			return "Still at the spot: %s" % StationProjects.dropped_text(farm, BRIDGE)
		_put(farm, ME, StationProjects.site_at(BRIDGE) + Vector2(9.0, 0.0))
		return "" if "walked off" in StationProjects.dropped_text(farm, BRIDGE) else "Nine meters away is walking off.")


func test_lamps_a_friend_lit_are_not_offered_to_light_again() -> String:
	return _with(func(farm: Node, _commands: Node) -> String:
		farm.station_projects = StationProjects.fresh()
		farm.station_projects.done = {LAMPS: 2, BRIDGE: 2}
		farm.station_projects.day = GameClock.get_day_index()
		var daily: Dictionary = StationProjects.row(LAMPS).daily
		if StationProjects.site_verb(farm, LAMPS, "visit") != daily.verb:
			return "Dark lamps can be lit: %s" % StationProjects.site_verb(farm, LAMPS, "visit")
		farm.station_projects.today = {LAMPS: [PAL], BRIDGE: [PAL]}
		if StationProjects.site_verb(farm, LAMPS, "visit") != daily.verb_after_friend or "light" in daily.verb_after_friend:
			return "They burn already: %s" % StationProjects.site_verb(farm, LAMPS, "visit")
		return "" if StationProjects.site_verb(farm, BRIDGE, "visit") == StationProjects.row(BRIDGE).daily.verb else "A twig race is the same for the second one.")

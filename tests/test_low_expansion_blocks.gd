extends "res://tests/coop_net.gd"
## Low-expansion gauge blocks (docs/design/zones.md section 14.1 answer 11): one find
## a day at most on Phobos and Deimos depth 1 holds one, never a find on Mars. The
## material follows from the cell, so saves and guests need no new field.

const PhobosTests := preload("res://tests/test_phobos_deep.gd")

const HOST: String = "player_1"
const GUEST: String = "player_2"
const SEED: int = 717171
const DAYS: int = 60


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	_ready_for_moons(gs, HOST)
	return gs


func _ready_for_moons(gs: GameStateScript, who: String) -> void:
	gs.lab_gates_kept = [PhobosDepth.DEEP_GATE, DeimosDepth.DEEP_GATE]
	(gs.action_counts.get_or_add(who, {}) as Dictionary)["reached_deimos"] = { "count": 1, "xp": 0 }
	QuestEngine.update(gs, [who])


## The first day from 2 on whose find on `moon` holds a block: { day, id, find, other },
## where `other` is a find of that day that holds none, or "".
func _day_with_block(world_seed: int, moon: String) -> Dictionary:
	for day: int in range(2, DAYS):
		var data: Dictionary = _layout(world_seed, moon, day)
		var id: String = _holder(world_seed, moon, data)
		if id == "":
			continue
		var out: Dictionary = { "day": day, "id": id, "find": {}, "other": "" }
		for find: Dictionary in data["finds" if moon == Shuttle.PHOBOS else "crates"]:
			if str(find["id"]) == id:
				out["find"] = find
			else:
				out["other"] = str(find["id"])
		return out
	return {}


func _layout(world_seed: int, moon: String, day: int) -> Dictionary:
	return PhobosDepth.layout(world_seed, day) if moon == Shuttle.PHOBOS else DeimosDepth.layout(world_seed, day)


func _holder(world_seed: int, moon: String, data: Dictionary) -> String:
	return PhobosDepth.block_find_id(world_seed, data) if moon == Shuttle.PHOBOS else DeimosDepth.block_crate_id(world_seed, data)


func _go(gs: GameStateScript, moon: String, who: String = HOST) -> void:
	gs.player_places[who] = [moon, 0]
	if moon == Shuttle.PHOBOS:
		gs.enter_phobos_deep(who)
		gs.wipe_phobos_dust(who)
	else:
		gs.enter_deimos_deep(who)
		gs.wipe_deimos_dust(who)


func _take(gs: GameStateScript, moon: String, id: String, day: int, who: String = HOST) -> String:
	return PhobosTests.take_at_case(gs, id, day, who) if moon == Shuttle.PHOBOS else gs.open_deimos_crate(id, day, who)


func _pay(moon: String, find: Dictionary) -> int:
	if moon == Shuttle.PHOBOS:
		return PhobosDepth.reward_credits(str(find["kind"]))
	return DeimosDepth.reward_credits(str(find["kind"]), bool(find["locked"]), bool(find["mislabeled"]))


## Runs `body(moon, pick)` for each moon with the clock on the day the pick is for.
func _on_each_moon(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var problems: Array[String] = []
	for moon: String in LowExpansionBlocks.COLUMNS:
		var pick: Dictionary = _day_with_block(SEED, moon)
		if pick.is_empty():
			problems.append("%s: no find holds a block in %d days." % [moon, DAYS])
			continue
		GameClock.elapsed_days = float(int(pick["day"]) - 1) + 0.25
		var out: Variant = body.call(moon, pick)
		if not out is String:
			problems.append("%s: the test stopped early." % moon)
		elif out != "":
			problems.append("%s: %s" % [moon, out])
	GameClock.elapsed_days = held
	return "\n".join(problems)


func test_a_find_on_each_moon_gives_one_beside_its_pay() -> String:
	return _on_each_moon(func(moon: String, pick: Dictionary) -> String:
		var gs: GameStateScript = _state()
		var problem: String = ""
		_go(gs, moon)
		if pick["other"] != "":
			var plain: String = _take(gs, moon, pick["other"], pick["day"])
			if plain != "" or not gs.found_blocks.is_empty():
				problem = "a find that holds none gave %s, reply '%s'." % [gs.found_blocks, plain]
		var before: int = gs.credits
		var reply: String = _take(gs, moon, pick["id"], pick["day"])
		var cells: Array = gs.found_blocks.keys()
		if reply != "" or cells.size() != 1 or LowExpansionBlocks.moon_of(cells[0]) != moon:
			problem = "expected one of its blocks, got %s, reply '%s'." % [cells, reply]
		elif gs.credits != before + _pay(moon, pick["find"]):
			problem = "the find paid %d, expected %d." % [gs.credits - before, _pay(moon, pick["find"])]
		elif gs.gauge_pieces().size() != 1 or int(gs.action_counts[HOST].get("find_block", {}).get("count", 0)) != 1:
			problem = "the block must be a piece of the set and count as a block found."
		elif _take(gs, moon, pick["id"], pick["day"]) == "" or gs.found_blocks.size() != 1:
			problem = "the same find gave a second block."
		gs.free()
		return problem)


func test_which_finds_hold_one() -> String:
	var days_with: Dictionary[String, int] = { Shuttle.PHOBOS: 0, Shuttle.DEIMOS: 0 }
	for world_seed: int in [1, 424242, SEED]:
		for day: int in range(1, 101):
			for moon: String in days_with:
				var data: Dictionary = _layout(world_seed, moon, day)
				var id: String = _holder(world_seed, moon, data)
				if id != _holder(world_seed, moon, _layout(world_seed, moon, day)):
					return "The find that holds a block must be the same each time."
				if id == "":
					continue
				days_with[moon] += 1
				if moon == Shuttle.PHOBOS and PhobosDepth.find_in(data, id).is_empty():
					return "Phobos day %d: '%s' is no find of the day." % [day, id]
				if moon == Shuttle.DEIMOS:
					var crate: Dictionary = DeimosDepth.crate_in(data, id)
					if crate.is_empty() or crate["kind"] != "lost_standard" or crate["mislabeled"]:
						return "Deimos day %d: only a lost standard with a true label may hold a block, got %s." % [day, crate]
	var phobos: int = days_with[Shuttle.PHOBOS]
	var expected: float = 300.0 / LowExpansionBlocks.number("one_day_in")
	if absf(phobos - expected) > 40.0:
		return "Phobos had a block on %d of 300 days, expected about %.0f." % [phobos, expected]
	if days_with[Shuttle.DEIMOS] == 0 or days_with[Shuttle.DEIMOS] > phobos + 40:
		return "Deimos had a block on %d of 300 days." % days_with[Shuttle.DEIMOS]
	return ""


func test_none_on_mars() -> String:
	var gs: GameStateScript = _state()
	var problem: String = ""
	if LowExpansionBlocks.count_in(MineDepth.block_cells(SEED)) != 0:
		problem = "A buried farm block is low-expansion."
	# Every other cache draws from the farm's buried blocks: the walk areas' by this call.
	gs._pay_walk_reward({ "items": { "gauge_blocks": 5 } })
	if problem == "" and (gs.found_blocks.size() != 5 or LowExpansionBlocks.count_in(gs.found_blocks.keys()) != 0):
		problem = "A cache on Mars gave %s." % [gs.found_blocks.keys()]
	# The land itself holds none, out to its edge and past it.
	@warning_ignore("integer_division")
	var edge: int = Terrain.HALF_M / Terrain.CELL_M + 2
	for x: int in range(-edge, edge):
		for y: int in range(-edge, edge):
			if LowExpansionBlocks.is_low_expansion(Vector2i(x, y)):
				problem = "Land cell (%d, %d) is a moon's." % [x, y]
	if gs.dig(Vector3i(LowExpansionBlocks.COLUMNS[Shuttle.PHOBOS], 0, 0)) == "" or gs.found_blocks.size() != 5:
		problem = "A moon's cell can't be dug on the farm."
	gs.free()
	return problem


func test_the_interval_is_longer_and_a_farm_blocks_is_not() -> String:
	var farm_cell: Vector2i = MineDepth.block_cells(SEED)[0]
	var times: float = LowExpansionBlocks.number("interval_multiplier")
	if times <= 1.0:
		return "interval_multiplier must be above 1, got %s." % times
	for ordinary: int in [5, 30, 120]:
		if LowExpansionBlocks.interval_days(farm_cell, ordinary) != ordinary:
			return "A farm block's interval changed."
		for moon: String in LowExpansionBlocks.COLUMNS:
			var days: int = LowExpansionBlocks.interval_days(LowExpansionBlocks.cells(moon)[0], ordinary)
			if days != roundi(ordinary * times) or days <= ordinary:
				return "%s: %d days for an ordinary block's %d." % [moon, days, ordinary]
	return ""


func test_the_text_does_not_say_low_expansion_stops_drift() -> String:
	var text: String = LowExpansionBlocks.ABOUT_TEXT
	for words: String in ["temperature", "20 °C", "uncertainty", "wear", "drift"]:
		if not words in text:
			return "The line must speak of %s: '%s'." % [words, text]
	return ""


func test_a_moon_block_is_a_block_like_any_other() -> String:
	var sizes: int = GaugeSet.size_count()
	for moon: String in LowExpansionBlocks.COLUMNS:
		var cells: Array[Vector2i] = LowExpansionBlocks.cells(moon)
		if cells.size() != sizes:
			return "%s must have enough blocks for an empty set." % moon
		for cell: Vector2i in cells:
			var block: Dictionary = ReferenceBlock.at(SEED, cell)
			if block.is_empty() or block != ReferenceBlock.at(SEED, cell) or not block["certified"] in ReferenceBlock.ANGLES_DEG \
					or absf(block["true_value"] - block["certified"]) > ReferenceBlock.U_DEG + 1.0e-9 or block["u"] != ReferenceBlock.U_DEG:
				return "%s holds %s." % [cell, block]
		if GaugeSet.pieces(SEED, cells).size() != sizes:
			return "%s: its blocks must fill a set." % moon
		for past: Vector2i in [Vector2i(cells[0].x, -1), Vector2i(cells[0].x, sizes)]:
			if not ReferenceBlock.at(SEED, past).is_empty():
				return "%s must hold no block." % past
	return ""


func test_a_full_set_gets_no_block_and_the_81st_can_be_one() -> String:
	return _on_each_moon(func(moon: String, pick: Dictionary) -> String:
		var problem: String = ""
		var farm_cells: Array[Vector2i] = MineDepth.block_cells(SEED)
		for held: int in [GaugeSet.size_count() - 1, GaugeSet.size_count()]:
			var gs: GameStateScript = _state()
			for cell: Vector2i in farm_cells.slice(0, held):
				gs.found_blocks[cell] = true
			_go(gs, moon)
			var before: int = gs.credits
			var told: Array[int] = [0]
			gs.blocks_changed.connect(func() -> void: told[0] += 1)
			var reply: String = _take(gs, moon, pick["id"], pick["day"])
			var gained: int = GaugeSet.size_count() - held
			if reply != "" or gs.credits != before + _pay(moon, pick["find"]):
				problem = "with %d held the find must pay as usual, reply '%s'." % [held, reply]
			elif gs.found_blocks.size() != GaugeSet.size_count() or not GaugeSet.is_complete(gs.gauge_pieces()) \
					or LowExpansionBlocks.count_in(gs.found_blocks.keys()) != gained or told[0] != gained:
				problem = "with %d held the farm ends with %d blocks." % [held, gs.found_blocks.size()]
			gs.free()
		return problem)


func test_old_saves_keep_their_blocks_and_new_ones_are_checked() -> String:
	var gs: GameStateScript = _state()
	var other: GameStateScript = _state()
	var farm_cells: Array[Vector2i] = MineDepth.block_cells(SEED).slice(0, 7)
	for cell: Vector2i in farm_cells:
		gs.found_blocks[cell] = true
	var old: Dictionary = gs.farm_to_dict()
	var pieces: Dictionary = gs.gauge_pieces()
	var problem: String = other.farm_from_dict(old)
	if problem == "" and (other.found_blocks.keys() != farm_cells or other.gauge_pieces() != pieces \
			or LowExpansionBlocks.count_in(other.found_blocks.keys()) != 0):
		problem = "An old save's blocks changed: %s." % [other.found_blocks.keys()]
	var moon_cell: Vector2i = LowExpansionBlocks.cells(Shuttle.DEIMOS)[3]
	if problem == "":
		gs.found_blocks[moon_cell] = true
		problem = other.farm_from_dict(gs.farm_to_dict())
		if problem == "" and (other.found_blocks != gs.found_blocks or LowExpansionBlocks.count_in(other.found_blocks.keys()) != 1):
			problem = "A save with a moon block came back as %s." % [other.found_blocks.keys()]
	if problem == "":
		var bad: Dictionary = gs.farm_to_dict()
		bad["found_blocks"][Vector2i(moon_cell.x, GaugeSet.size_count())] = true
		if other.farm_dict_problem(bad) == "":
			problem = "A save with a block past the moon's last must be refused."
	gs.free()
	other.free()
	return problem


func test_a_guest_finds_one_and_sees_the_hosts_material() -> String:
	var held: float = GameClock.elapsed_days
	var host: Node = _host()
	var farm: GameStateScript = host.commands.state
	var guest: Node = _guest(host)
	var copy: GameStateScript = guest.commands.state
	_ready_for_moons(farm, GUEST)
	var problem: String = ""
	var expected: int = 0
	for moon: String in LowExpansionBlocks.COLUMNS:
		var pick: Dictionary = _day_with_block(farm.world_seed, moon)
		if pick.is_empty():
			problem = "%s: no find holds a block." % moon
			break
		GameClock.elapsed_days = float(int(pick["day"]) - 1) + 0.25
		_go(farm, moon, GUEST)
		var action: StringName = &"take_phobos_find" if moon == Shuttle.PHOBOS else &"open_deimos_crate"
		var held_poses := CoopWalkers.on_moon.duplicate()
		if moon == Shuttle.PHOBOS:
			CoopWalkers.on_moon[GUEST] = PhobosTests.at_case(pick["find"])
		var got: Array = _request(guest, action, [pick["id"], pick["day"]])
		_until(func() -> bool: return not got.is_empty())
		CoopWalkers.on_moon = held_poses
		expected += 1
		if got != [""] or farm.found_blocks.size() != expected:
			problem = "%s: reply %s, the host has %s." % [moon, got, farm.found_blocks.keys()]
			break
		if copy.found_blocks.size() != expected - 1:
			problem = "The guest's own copy must wait for the host."
			break
		FarmCommands.guest = true
		var sync: String = FarmSync.update(FarmSync.capture(farm), copy)
		FarmCommands.guest = false
		if sync != "" or copy.found_blocks != farm.found_blocks or copy.world_seed != farm.world_seed \
				or LowExpansionBlocks.moon_of(copy.block_in_hand()["cell"]) != moon or copy.block_in_hand() != farm.block_in_hand():
			problem = "%s: the guest sees %s, '%s'." % [moon, copy.found_blocks.keys(), sync]
			break
	GameClock.elapsed_days = held
	return _finish(problem)


func test_the_scenes_and_the_tool_roll_say_so() -> String:
	var held_state: Dictionary = {}
	for key: String in ["world_seed", "lab_gates_kept", "player_places", "shuttle_trips", "phobos_finds_taken", "deimos_crates_opened",
			"found_blocks", "action_counts", "quest_state", "player_quest_state", "credits", "_on_phobos_deck", "_phobos_wiped", "_on_deimos_deck", "_deimos_wiped"]:
		var value: Variant = GameState.get(key)
		held_state[key] = value.duplicate(true) if value is Dictionary or value is Array else value
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var me: String = GameState.local_player_id
	GameState.world_seed = SEED
	GameState.found_blocks.clear()
	_ready_for_moons(GameState, me)
	var held: float = GameClock.elapsed_days
	var problems: Array[String] = []
	if ToolRollUI.slots(ToolRollUI.TAB_BLOCKS).size() != 0:
		problems.append("The blocks tab must start empty.")
	var count: int = 0
	for moon: String in LowExpansionBlocks.COLUMNS:
		var pick: Dictionary = _day_with_block(SEED, moon)
		GameClock.elapsed_days = float(int(pick["day"]) - 1) + 0.25
		GameState.phobos_finds_taken = {}
		GameState.deimos_crates_opened = {}
		GameState.shuttle_trips[me] = { "moon": moon, "ends_at": 1.0e9 }
		_go(GameState, moon, me)
		var path: String = PhobosDeep.SCENE_PATH if moon == Shuttle.PHOBOS else DeimosDeep.SCENE_PATH
		var deep: Node = (load(path) as PackedScene).instantiate()
		root.add_child(deep)
		var ids: Array[String] = []
		if pick["other"] != "":
			ids.append(pick["other"])
		ids.append(pick["id"])
		for id: String in ids:
			var find: Dictionary = PhobosDepth.find_in(PhobosDepth.layout(SEED, pick["day"]), id) if moon == Shuttle.PHOBOS \
					else DeimosDepth.crate_in(DeimosDepth.layout(SEED, pick["day"]), id)
			var at: Vector3 = PhobosDepth.cell_to_world(find["cell"]) if moon == Shuttle.PHOBOS else DeimosDepth.cell_to_world(find["cell"])
			deep.walker.position = at
			if moon == Shuttle.PHOBOS:
				CoopWalkers.moon_moved(CoopWalkers.MOON_DECK_1, at, 0.0, 0.0)
				await deep._on_find_clicked(at, id, find["kind"], pick["day"])
			else:
				await deep._on_crate_clicked(at, id, find["kind"], find["locked"], find["mislabeled"], pick["day"])
			if (LowExpansionBlocks.FOUND_TEXT in deep._hint.text) != (id == pick["id"]):
				problems.append("%s: '%s' said '%s'." % [moon, id, deep._hint.text])
		root.remove_child(deep)
		deep.free()
		count += 1
		var slot: Dictionary = {}
		for item: Dictionary in ToolRollUI.slots(ToolRollUI.TAB_BLOCKS):
			if item["id"] == "low_expansion_blocks":
				slot = item
		if slot.get("count", "") != str(count) or slot.get("detail", "") != LowExpansionBlocks.ABOUT_TEXT:
			problems.append("%s: the tool roll shows %s." % [moon, slot])
	GameClock.elapsed_days = held
	for key: String in held_state:
		GameState.set(key, held_state[key])
	return "\n".join(problems)

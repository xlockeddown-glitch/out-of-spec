extends RefCounted
## Slice 188: Lava Tubes "loose basalt" hazard ([ASSUMPTION]):
## cleared layout opens cells only for that day/depth, uncleared layouts unchanged,
## clear_loose_basalt refusals/ore cost/action_counts, steering knock once per player
## per depth per day (not when cleared, not going up, host only), save round-trip and
## pruning with wrong-zone key rejection, FarmSync join/update, and FarmCommands.problem
## argument shapes.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const HOST := "player_1"
const GUEST := "player_2"
const SEED := 424242
const NO_FALL_SEEDS: Array[int] = [424242, 1, 77777, 999999, -12345]
const ZONE := "lava_tubes"


func _state(level: int = 10, lift3: bool = true) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	gs.lab_xp = gs.xp_for_level(level)
	gs.credits = 1000
	gs.crystal_ore = 20
	if lift3:
		gs.lifts_repaired = { ZONE: [3] }
	return gs


func _at(elapsed: float, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = elapsed
	var out: Variant = body.call()
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


func _rover_at(gs: GameStateScript, depth: int, at: Vector3) -> void:
	gs.rover_zone = ZONE
	gs.rover_lent = true
	gs.rover_depth = depth
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	gs.player_places[HOST] = [ZONE, depth]


func _day_with_fall(depth: int, from_day: int = 1) -> int:
	for day: int in range(from_day, from_day + 60):
		var data: Dictionary = ZoneDepth.layout(SEED, ZONE, depth, day)
		if not (data.get("fall", {}) as Dictionary).is_empty():
			return day
	return -1


func _day_without_fall(depth: int, from_day: int = 1, seed_val: int = SEED) -> int:
	for day: int in range(from_day, from_day + 200):
		if (ZoneDepth.layout(seed_val, ZONE, depth, day).get("fall", {}) as Dictionary).is_empty():
			return day
	return -1


## The steering's change for BASALT_KNOCK_M of usage, taken from a fresh encoder of the same
## kind through add_usage itself (no assumption that the wear is linear or has a fixed sign).
func _knock_size(gs: GameStateScript) -> float:
	var other: GameStateScript = _state()
	other.steering.error = 0.0
	other.steering.add_usage(ZoneDepth.BASALT_KNOCK_M)
	var size: float = absf(other.steering.error)
	other.free()
	return size


func test_cleared_layout_opens_cells_only_for_that_day_and_depth_and_uncleared_unchanged() -> String:
	var day: int = _day_with_fall(4)
	if day < 0:
		return "No day with a depth-4 loose basalt fall."
	var plain: Dictionary = ZoneDepth.layout(SEED, ZONE, 4, day)
	var explicit_false: Dictionary = ZoneDepth.layout(SEED, ZONE, 4, day, false)
	if var_to_bytes(plain) != var_to_bytes(explicit_false):
		return "Uncleared layout with default and false differ."
	var cleared: Dictionary = ZoneDepth.layout(SEED, ZONE, 4, day, true)
	var fall: Dictionary = plain["fall"]
	var cleared_fall: Dictionary = cleared["fall"]
	if not bool(cleared_fall.get("cleared", false)):
		return "Cleared layout fall does not carry cleared = true."
	for cell: Vector2i in fall["cells"]:
		if plain["grid"][cell.y][cell.x] != "#":
			return "Uncleared cell %s is not rock." % str(cell)
		if cleared["grid"][cell.y][cell.x] != ".":
			return "Cleared cell %s did not reopen to floor." % str(cell)
	if var_to_str(plain["finds"]) != var_to_str(cleared["finds"]):
		return "Clearing loose basalt changed the layout's finds."
	var fall_cells: Array = fall["cells"]
	for y: int in (plain["grid"] as PackedStringArray).size():
		for x: int in (plain["grid"] as PackedStringArray)[y].length():
			var same: bool = plain["grid"][y][x] == cleared["grid"][y][x]
			if same == (Vector2i(x, y) in fall_cells):
				return "Cleared and uncleared grids differ at (%d, %d) %s the fall's cells." % [x, y, "outside" if same == false else "not only at"]
	# Only for that day and depth: Farm/ZoneDepth storage is scoped by day and depth.
	var cleared_map: Dictionary = ZoneDepth.with_taken({}, ZONE, day, ZoneDepth.basalt_storage_id(4))
	if not ZoneDepth.basalt_cleared_today(cleared_map, day, 4):
		return "Depth 4 was not marked cleared for day %d." % day
	if ZoneDepth.basalt_cleared_today(cleared_map, day, 5):
		return "Clearing depth 4 cleared depth 5."
	if ZoneDepth.basalt_cleared_today(cleared_map, day + 1, 4):
		return "Clearing day %d carried over to day %d." % [day, day + 1]
	return ""


func test_clear_loose_basalt_refusals_ore_cost_and_count() -> String:
	var day: int = _day_with_fall(4, 2)
	if day < 0:
		return "No day with a depth-4 loose basalt fall."
	var data: Dictionary = ZoneDepth.layout(SEED, ZONE, 4, day)
	var beside: Vector3 = TunnelRock.at_in(data["grid"], data["fall"]["beside"])
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		# Stale day refused.
		_rover_at(gs, 4, beside)
		if gs.clear_loose_basalt(day - 1, HOST) != "The floor has changed since yesterday. Look again.":
			problems.append("Stale day was not refused.")
		# Wrong depth / no loose basalt here (depth 1 has no fall).
		_rover_at(gs, 1, ZoneDepth.start_transform().origin)
		if gs.clear_loose_basalt(day, HOST) != "No loose basalt here.":
			problems.append("Depth 1 did not refuse with 'No loose basalt here.'")
		# Wrong zone.
		gs.rover_zone = MineDepth.ZONE
		gs.player_places[HOST] = [MineDepth.ZONE, 4]
		if gs.clear_loose_basalt(day, HOST) != "No loose basalt here.":
			problems.append("Wrong zone did not refuse with 'No loose basalt here.'")
		# Too far.
		_rover_at(gs, 4, ZoneDepth.start_transform().origin)
		if gs.clear_loose_basalt(day, HOST) != "Too far.":
			problems.append("Far rover did not refuse with 'Too far.'")
		# Not enough crystal ore.
		_rover_at(gs, 4, beside)
		gs.crystal_ore = ZoneDepth.BASALT_CLEAR_ORE - 1
		if gs.clear_loose_basalt(day, HOST) != "Not enough crystal ore.":
			problems.append("Short ore did not refuse with 'Not enough crystal ore.'")
		if gs.crystal_ore != ZoneDepth.BASALT_CLEAR_ORE - 1:
			problems.append("Refusal changed crystal_ore.")
		# Success spends ore, marks cleared, counts action_counts per player.
		gs.crystal_ore = 10
		var commands: Node = CommandsScript.new()
		commands.state = gs
		gs.player_places[GUEST] = [ZONE, 4]
		var ok: String = commands.execute(GUEST, &"clear_loose_basalt", [day])
		if ok != "":
			problems.append("Guest clear_loose_basalt failed: '%s'." % ok)
		if gs.crystal_ore != 10 - ZoneDepth.BASALT_CLEAR_ORE:
			problems.append("Ore after clear is %d, expected %d." % [gs.crystal_ore, 10 - ZoneDepth.BASALT_CLEAR_ORE])
		if not ZoneDepth.basalt_cleared_today(gs.basalt_cleared, day, 4):
			problems.append("basalt_cleared did not record depth 4.")
		if int(gs.action_counts.get(GUEST, {}).get(GameStateScript.BASALT_CLEAR_COUNT, {}).get("count", 0)) != 1:
			problems.append("Guest clear_loose_basalt count is not 1.")
		if int(gs.action_counts.get(HOST, {}).get(GameStateScript.BASALT_CLEAR_COUNT, {}).get("count", 0)) != 0:
			problems.append("Guest clear_loose_basalt counted for host.")
		# Already cleared today.
		if gs.clear_loose_basalt(day, HOST) != "Already cleared today.":
			problems.append("Second clear did not refuse with 'Already cleared today.'")
		if gs.crystal_ore != 10 - ZoneDepth.BASALT_CLEAR_ORE:
			problems.append("Second clear spent ore.")
		# Manager is not counted in action_counts.
		var mgr: GameStateScript = _state()
		_rover_at(mgr, 4, beside)
		mgr.player_places[GameStateScript.MANAGER_ID] = [ZONE, 4]
		if mgr.clear_loose_basalt(day, GameStateScript.MANAGER_ID) != "":
			problems.append("Manager clear_loose_basalt failed.")
		if mgr.action_counts.has(GameStateScript.MANAGER_ID) and (mgr.action_counts[GameStateScript.MANAGER_ID] as Dictionary).has(GameStateScript.BASALT_CLEAR_COUNT):
			problems.append("Manager clear_loose_basalt was counted.")
		mgr.free()
		commands.free()
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_steering_knock_once_per_player_per_depth_per_day() -> String:
	var day: int = _day_with_fall(4, 2)
	while day >= 0 and (ZoneDepth.layout(SEED, ZONE, 5, day).get("fall", {}) as Dictionary).is_empty():
		day = _day_with_fall(4, day + 1)
	if day < 0:
		return "No day with loose basalt falls at depths 4 and 5."
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		gs.steering.error = 0.0  # |error| is clamped, so zero it before each step and look for a jump
		var messages: Array[String] = []
		gs.phone_message.connect(func(line: String) -> void: messages.append(line))
		# Host goes down to depth 4: knocked once.
		_rover_at(gs, 3, ZoneDepth.descent_position(3))
		if gs.change_depth(4, HOST) != "":
			problems.append("Host could not go down to depth 4.")
		if is_equal_approx(gs.steering.error, 0.0):
			problems.append("Going down into uncleared depth 4 did not knock steering.")
		if not is_equal_approx(absf(gs.steering.error), _knock_size(gs)):
			problems.append("The knock was %f, wanted exactly BASALT_KNOCK_M of usage (%f)." % [absf(gs.steering.error), _knock_size(gs)])
		if not ZoneDepth.basalt_knocked_today(gs.basalt_knocked, day, 4, HOST) or (gs.basalt_knocked[ZONE]["ids"] as Array).size() != 1:
			problems.append("basalt_knocked does not hold exactly depth 4's id for the host.")
		if not ZoneDepth.basalt_knock_line() in messages:
			problems.append("Knock did not post phone message.")
		# Going up to 3 and down to 4 again on the same day does not knock host again.
		gs.steering.error = 0.0
		_rover_at(gs, 4, ZoneDepth.ascent_position())
		if gs.change_depth(3, HOST) != "":
			problems.append("Host could not go up to depth 3.")
		if not is_equal_approx(gs.steering.error, 0.0):
			problems.append("Going up knocked steering.")
		_rover_at(gs, 3, ZoneDepth.descent_position(3))
		if gs.change_depth(4, HOST) != "":
			problems.append("Host second descent to depth 4 failed.")
		if not is_equal_approx(gs.steering.error, 0.0):
			problems.append("Host was knocked twice at depth 4 on the same day.")
		# Guest going down to depth 4 on the same day IS knocked once.
		gs.steering.error = 0.0
		_rover_at(gs, 3, ZoneDepth.descent_position(3))
		gs.player_places[GUEST] = [ZONE, 3]
		if gs.change_depth(4, GUEST) != "":
			problems.append("Guest could not go down to depth 4.")
		if is_equal_approx(gs.steering.error, 0.0):
			problems.append("Guest going down into uncleared depth 4 did not knock steering.")
		# Host going down to depth 5 on the same day IS knocked (depth 5 is separate).
		gs.steering.error = 0.0
		_rover_at(gs, 4, ZoneDepth.descent_position(4))
		if gs.change_depth(5, HOST) != "":
			problems.append("Host could not go down to depth 5.")
		if is_equal_approx(gs.steering.error, 0.0):
			problems.append("Going down into uncleared depth 5 did not knock steering.")
		# If depth 6 is already cleared today, going down does NOT knock.
		var day6_cleared: int = _day_with_fall(6, day)
		if day6_cleared < 0:
			problems.append("No day with a depth-6 loose basalt fall to test the cleared case.")
		else:
			GameClock.elapsed_days = float(day6_cleared - 1) + 0.25
			gs.basalt_cleared = ZoneDepth.with_taken({}, ZONE, day6_cleared, ZoneDepth.basalt_storage_id(6))
			gs.steering.error = 0.0
			_rover_at(gs, 5, ZoneDepth.descent_position(5))
			if gs.change_depth(6, HOST) != "":
				problems.append("Host could not go down to cleared depth 6.")
			if not is_equal_approx(gs.steering.error, 0.0):
				problems.append("Cleared depth 6 knocked steering.")
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_knock_is_host_only_and_a_guest_instance_records_nothing() -> String:
	var day: int = _day_with_fall(4)
	if day < 0:
		return "No day with a depth-4 loose basalt fall."
	var held_guest: bool = FarmCommands.guest
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		gs.steering.error = 0.0
		_rover_at(gs, 3, ZoneDepth.descent_position(3))
		FarmCommands.guest = true
		var reply: String = gs.change_depth(4, HOST)
		FarmCommands.guest = false
		if reply != "":
			problems.append("The guest-side change_depth was refused: %s" % reply)
		if not is_equal_approx(gs.steering.error, 0.0):
			problems.append("A guest instance knocked the steering.")
		if not gs.basalt_knocked.is_empty():
			problems.append("A guest instance recorded basalt_knocked.")
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_no_knock_without_a_fall_above_the_deep_depths_or_after_a_reload_and_a_lift_knocks() -> String:
	var problems: Array[String] = []
	# A deep depth with no fall today: the generator places a fall on every day searched at
	# depths 4-6, so there is no such day to test; this fails if that stops being true silently.
	for deep: int in [4, 5, 6]:
		if _day_without_fall(deep) >= 0:
			problems.append("Depth %d now has a day with no fall: add its no-knock case." % deep)
	var run_shallow: String = _at(0.25, func() -> String:
		var gs: GameStateScript = _state()
		for seed_val: int in NO_FALL_SEEDS:
			gs.set_world_seed(seed_val)
			if gs.world_seed != seed_val:
				problems.append("set_world_seed(%d) left world_seed at %d." % [seed_val, gs.world_seed])
			gs.lifts_repaired = { ZONE: [3] }
			gs.basalt_knocked = {}
			GameClock.elapsed_days = 0.25
			for depth: int in [1, 2, 3]:
				var plain_shallow: Dictionary = ZoneDepth.layout(seed_val, ZONE, depth, 1, false)
				var cleared_shallow: Dictionary = ZoneDepth.layout(seed_val, ZONE, depth, 1, true)
				if not (plain_shallow.get("fall", {}) as Dictionary).is_empty():
					problems.append("Seed %d depth %d unexpectedly has a fall." % [seed_val, depth])
				if var_to_bytes(plain_shallow) != var_to_bytes(cleared_shallow):
					problems.append("Seed %d depth %d cleared layout differs without a fall." % [seed_val, depth])
				gs.steering.error = 0.0
				_rover_at(gs, depth - 1, ZoneDepth.descent_position(depth - 1))
				if gs.change_depth(depth, HOST) != "":
					problems.append("Seed %d could not go down to depth %d." % [seed_val, depth])
				if not is_equal_approx(gs.steering.error, 0.0):
					problems.append("Seed %d going down to depth %d knocked the steering." % [seed_val, depth])
				if not gs.basalt_knocked.is_empty():
					problems.append("Seed %d going down to depth %d recorded a knock." % [seed_val, depth])
		gs.free()
		return "")
	if run_shallow != "":
		return run_shallow
	var day: int = _day_with_fall(6)
	if day < 0:
		return "No day with a depth-6 loose basalt fall."
	var run_lift: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		gs.lifts_repaired = { ZONE: [3, 6] }
		gs.steering.error = 0.0
		_rover_at(gs, 0, ZoneDepth.lift_position(0))
		var reply: String = gs.use_lift(6)  # "" resolves to the local player, as change_depth does
		if reply != "":
			problems.append("use_lift to depth 6 was refused: %s" % reply)
		elif not is_equal_approx(absf(gs.steering.error), _knock_size(gs)):
			problems.append("The lift down to uncleared depth 6 did not knock steering by BASALT_KNOCK_M.")
		elif not ZoneDepth.basalt_knocked_today(gs.basalt_knocked, day, 6, HOST):
			problems.append("The lift's knock was not recorded.")
		# No second knock after a save and a load.
		var back: GameStateScript = _state()
		back.lifts_repaired = { ZONE: [3, 6] }
		if back.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict()))) != "":
			problems.append("Load refused the saved farm.")
		back.steering.error = 0.0
		_rover_at(back, 5, ZoneDepth.descent_position(5))
		if back.change_depth(6, HOST) != "" or not is_equal_approx(back.steering.error, 0.0):
			problems.append("The host was knocked again at depth 6 after a save and load.")
		back.free()
		gs.free()
		return "")
	return run_lift if run_lift != "" else "\n".join(problems)


func test_rockfall_props_swap_pile_and_rubble_and_leave_one_node_and_the_cache_follows_the_record() -> String:
	var day: int = _day_with_fall(4)
	if day < 0:
		return "No day with a depth-4 loose basalt fall."
	var props := ZoneDepthProps.new()
	var plain: Dictionary = ZoneDepth.layout(SEED, ZONE, 4, day)
	var cleared: Dictionary = ZoneDepth.layout(SEED, ZONE, 4, day, true)
	var problems: Array[String] = []
	props.build_rockfall(plain)
	props.build_rockfall(plain)
	props.build_rockfall(cleared)
	props.build_rockfall(plain)
	if props.find_children("Rockfall", "", false, false).size() != 1:
		problems.append("A rebuild left %d Rockfall nodes, wanted 1." % props.find_children("Rockfall", "", false, false).size())
	if props.get_child_count() != 1:
		problems.append("A rebuild left %d children, wanted exactly the one Rockfall." % props.get_child_count())
	var pile: Node = props.get_node("Rockfall")
	if pile.find_children("*", "Label3D", true, false).is_empty():
		problems.append("The uncleared pile has no LOOSE BASALT label.")
	props.build_rockfall(cleared)
	if props.get_node("Rockfall").find_children("*", "Label3D", true, false).size() != 0 or props.get_node("Rockfall").get_child_count() != 3:
		problems.append("The cleared rubble is not three small boxes with no label.")
	if props.find_children("Rockfall", "", false, false).size() != 1:
		problems.append("Clearing left more than one Rockfall node.")
	props.free()
	# The caller's record, not the autoload's, decides the layout and its cache.
	var record: Dictionary = ZoneDepth.with_taken({}, ZONE, day, ZoneDepth.basalt_storage_id(4))
	if var_to_bytes(ZoneDepth.grid_for(4, SEED, day, ZONE, record)) != var_to_bytes(cleared["grid"]):
		problems.append("grid_for ignored the cleared record it was given.")
	if var_to_bytes(ZoneDepth.grid_for(4, SEED, day, ZONE, {})) != var_to_bytes(plain["grid"]):
		problems.append("grid_for with an empty record is not the uncleared grid.")
	var held_depth: int = ZoneDepth.local_depth
	var held_layout: Dictionary = ZoneDepth.local_layout
	var held_zone: String = ZoneDepth.local_zone
	ZoneDepth.follow(4, SEED, day, ZONE, {})
	if bool((ZoneDepth.local_for(SEED, day, {})["fall"] as Dictionary).get("cleared", false)):
		problems.append("local_for built a cleared layout from an empty record.")
	if not bool((ZoneDepth.local_for(SEED, day, record)["fall"] as Dictionary).get("cleared", false)):
		problems.append("local_for kept a layout cached before the clear.")
	ZoneDepth.set_local(held_depth, held_layout, held_zone)
	return "\n".join(problems)


func test_guest_use_lift_records_no_knock() -> String:
	var day: int = _day_with_fall(6)
	if day < 0:
		return "No day with a depth-6 loose basalt fall."
	var held_guest: bool = FarmCommands.guest
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		gs.lifts_repaired = { ZONE: [3, 6] }
		gs.steering.error = 0.0
		_rover_at(gs, 0, ZoneDepth.lift_position(0))
		FarmCommands.guest = true
		var reply: String = gs.use_lift(6, HOST)
		FarmCommands.guest = false
		if reply != "":
			problems.append("The guest-side use_lift was refused: %s" % reply)
		if not is_equal_approx(gs.steering.error, 0.0) or not gs.basalt_knocked.is_empty():
			problems.append("A guest instance's use_lift knocked the steering or recorded a knock.")
		gs.free()
		return "")
	FarmCommands.guest = held_guest
	return run if run != "" else "\n".join(problems)


func test_a_rover_parked_in_a_reopened_cell_survives_a_save_and_load_and_cleared_cells_drive() -> String:
	var day: int = _day_with_fall(4)
	if day < 0:
		return "No day with a depth-4 loose basalt fall."
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var cleared_layout: Dictionary = ZoneDepth.layout(SEED, ZONE, 4, day, true)
		var cell: Vector2i = (cleared_layout["fall"]["cells"] as Array)[0]
		var spot: Vector3 = TunnelRock.at_in(cleared_layout["grid"], cell) + Vector3(0.0, 0.05, 0.0)
		var gs: GameStateScript = _state()
		gs.basalt_cleared = ZoneDepth.with_taken({}, ZONE, day, ZoneDepth.basalt_storage_id(4))
		_rover_at(gs, 4, spot)
		var back: GameStateScript = _state()
		back.lifts_repaired = gs.lifts_repaired
		if back.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict()))) != "":
			problems.append("Load refused the saved farm.")
		if back.rover_depth != 4 or not back.rover_transforms.has(back.TUNNEL_ROVER) \
				or back.parked_rover_transform(back.TUNNEL_ROVER).origin.distance_to(spot) > 0.01:
			problems.append("A rover parked in a reopened cell was moved by settle_rover_depth on load.")
		# The same pose is out of bounds when the basalt is not cleared.
		if TunnelRock.holds_in(ZoneDepth.grid_for(4, SEED, day, ZONE, {}), spot):
			problems.append("The reopened cell is already open when uncleared.")
		if not TunnelRock.holds_in(ZoneDepth.grid_for(4, SEED, day, ZONE, gs.basalt_cleared), spot):
			problems.append("The reopened cell is not held when cleared.")
		# take_find on a cleared depth 4 still validates through the cleared layout.
		var find: Dictionary = (cleared_layout["finds"] as Array)[0]
		_rover_at(gs, 4, TunnelRock.at_in(cleared_layout["grid"], find["cell"]) + Vector3(0.0, 0.05, 0.0))
		var got: String = gs.take_find(str(find["id"]), day, HOST) if gs.has_method("take_find") else "no take_find"
		if got != "":
			problems.append("take_find on a cleared depth 4 was refused: %s" % got)
		back.free()
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_scene_rebuilds_in_place_on_a_clear_with_magma_pile_and_colliders() -> String:
	var day: int = _day_with_fall(4)
	if day < 0:
		return "No day with a depth-4 loose basalt fall."
	var held: Dictionary = {
		"zone": GameState.rover_zone, "depth": GameState.rover_depth, "lent": GameState.rover_lent,
		"tf": GameState.rover_transforms.duplicate(true), "seed": GameState.world_seed,
		"cleared": GameState.basalt_cleared.duplicate(true), "l_zone": ZoneDepth.local_zone,
		"l_depth": ZoneDepth.local_depth, "l_layout": ZoneDepth.local_layout.duplicate(true),
	}
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		GameState.world_seed = SEED
		GameState.rover_lent = true
		GameState.rover_zone = ZONE
		GameState.rover_depth = 4
		GameState.rover_transforms.erase(GameState.TUNNEL_ROVER)
		GameState.basalt_cleared = {}
		var tubes: Node = (load("res://scenes/basalt_tunnels.tscn") as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(tubes)
		var rock: TunnelRock = tubes.get_node("WorldView/WorldViewport/World/Rock") as TunnelRock
		var others_before: int = rock.get_children().filter(func(n: Node) -> bool: return n is StaticBody3D and not str(n.name).begins_with("Rock")).size()
		var before: int = rock.get_children().filter(func(n: Node) -> bool: return n is StaticBody3D and str(n.name).begins_with("Rock")).size()
		var cell: Vector2i = (ZoneDepth.local_layout["fall"]["cells"] as Array)[0]
		if TunnelRock.tile(cell) != "#":
			problems.append("The fall's cell is not rock before the clear.")
		GameState.basalt_cleared = ZoneDepth.with_taken({}, ZONE, day, ZoneDepth.basalt_storage_id(4))
		tubes._resync_depth()  # what _process does each frame: no depth change needed
		if TunnelRock.tile(cell) != ".":
			problems.append("The scene did not reopen the fall's cell after the clear.")
		var after: int = rock.get_children().filter(func(n: Node) -> bool: return n is StaticBody3D and str(n.name).begins_with("Rock")).size()
		if after == before:
			problems.append("The rock colliders did not change with the clear.")
		var others_after: int = rock.get_children().filter(func(n: Node) -> bool: return n is StaticBody3D and not str(n.name).begins_with("Rock")).size()
		if others_after != others_before:
			problems.append("rebuild_from_layout changed the non-Rock bodies from %d to %d." % [others_before, others_after])
		for kept: String in ["Blocks", "Magma"]:
			if rock.get_children().filter(func(n: Node) -> bool: return str(n.name).begins_with(kept)).size() != 1:
				problems.append("Not exactly one %s child after the rebuild." % kept)
		if not ZoneDepth.local_layout["fall"].get("cleared", false) or not tubes._built_basalt_cleared:
			problems.append("The scene's built flag does not follow the built layout.")
		# A later local_for call without the record must not undo the clear.
		if not bool(ZoneDepth.local_for(SEED, day)["fall"].get("cleared", false)):
			problems.append("local_for without a record un-cleared the layout.")
		var props: Node = tubes._depth_props
		if props.find_children("Rockfall", "", false, false).size() != 1 or props.get_node("Rockfall").find_children("*", "Label3D", true, false).size() != 0:
			problems.append("The scene still shows the loose basalt pile after the clear.")
		tubes.get_parent().remove_child(tubes)
		tubes.free()
		return "")
	GameState.rover_zone = held["zone"]
	GameState.rover_depth = held["depth"]
	GameState.rover_lent = held["lent"]
	GameState.rover_transforms = held["tf"]
	GameState.world_seed = held["seed"]
	GameState.basalt_cleared = held["cleared"]
	ZoneDepth.set_local(held["l_depth"], held["l_layout"], held["l_zone"])
	return run if run != "" else "\n".join(problems)


func test_clear_and_knock_emit_lava_changed_and_a_refusal_does_not() -> String:
	var day: int = _day_with_fall(4)
	if day < 0:
		return "No day with a depth-4 loose basalt fall."
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		var heard: Array[int] = [0]
		gs.lava_changed.connect(func() -> void: heard[0] += 1)
		var layout: Dictionary = ZoneDepth.layout(SEED, ZONE, 4, day)
		_rover_at(gs, 4, TunnelRock.at_in(layout["grid"], layout["fall"]["beside"]) + Vector3(0.0, 0.05, 0.0))
		if gs.clear_loose_basalt(day - 1, HOST) == "" or heard[0] != 0:
			problems.append("A refused clear (yesterday's floor) succeeded or emitted lava_changed.")
		gs.crystal_ore = 0
		if gs.clear_loose_basalt(day, HOST) == "" or heard[0] != 0:
			problems.append("A refused clear (no ore) succeeded or emitted lava_changed.")
		gs.crystal_ore = 20
		var reply: String = gs.clear_loose_basalt(day, HOST)
		if reply != "" or heard[0] != 1:
			problems.append("A clear gave '%s' and emitted lava_changed %d times, wanted success and 1." % [reply, heard[0]])
		if gs.clear_loose_basalt(day, HOST) == "" or heard[0] != 1:
			problems.append("A second clear succeeded or emitted again.")
		gs.basalt_cleared = {}
		_rover_at(gs, 3, ZoneDepth.descent_position(3))
		heard[0] = 0
		if gs.change_depth(4, HOST) != "" or heard[0] != 1:
			problems.append("The knock emitted lava_changed %d times, wanted 1." % heard[0])
		gs.free()
		return "")
	return run if run != "" else "
".join(problems)


func test_save_round_trip_pruning_and_wrong_zone_rejected() -> String:
	var day: int = 5
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		gs.basalt_cleared = ZoneDepth.with_taken({}, ZONE, day, ZoneDepth.basalt_storage_id(4))
		gs.basalt_knocked = ZoneDepth.with_taken({}, ZONE, day, ZoneDepth.basalt_knock_id(4, HOST))
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		if gs.farm_dict_problem(saved) != "":
			problems.append("Valid save refused: %s" % gs.farm_dict_problem(saved))
		var back: GameStateScript = _state()
		if back.farm_from_dict(saved) != "":
			problems.append("Load refused valid save.")
		if not ZoneDepth.basalt_cleared_today(back.basalt_cleared, day, 4):
			problems.append("basalt_cleared did not survive save round-trip.")
		if not ZoneDepth.basalt_knocked_today(back.basalt_knocked, day, 4, HOST):
			problems.append("basalt_knocked did not survive save round-trip.")
		# Past-day entries are pruned on save and load.
		gs.basalt_cleared = ZoneDepth.with_taken({}, ZONE, day - 1, ZoneDepth.basalt_storage_id(4))
		gs.basalt_knocked = ZoneDepth.with_taken({}, ZONE, day - 1, ZoneDepth.basalt_knock_id(4, HOST))
		var pruned_save: Dictionary = gs.farm_to_dict()
		if (pruned_save["basalt_cleared"] as Dictionary).has(ZONE) or (pruned_save["basalt_knocked"] as Dictionary).has(ZONE):
			problems.append("Past-day basalt entries were not pruned on save.")
		var stale: Dictionary = bytes_to_var(var_to_bytes(saved))
		stale["basalt_cleared"] = ZoneDepth.with_taken({}, ZONE, day - 1, ZoneDepth.basalt_storage_id(4))
		stale["basalt_knocked"] = ZoneDepth.with_taken({}, ZONE, day - 1, ZoneDepth.basalt_knock_id(4, HOST))
		if back.farm_from_dict(stale) != "" or back.basalt_cleared.has(ZONE) or back.basalt_knocked.has(ZONE):
			problems.append("Past-day basalt entries survived load.")
		# Wrong-zone keys are rejected.
		for field: String in ["basalt_cleared", "basalt_knocked"]:
			var bad: Dictionary = bytes_to_var(var_to_bytes(saved))
			bad[field] = { "colony_mine": { "day": day, "ids": [ZoneDepth.basalt_storage_id(4)] } }
			if gs.farm_dict_problem(bad) == "":
				problems.append("Wrong-zone key in %s was accepted." % field)
		back.free()
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


func test_farmsync_join_update_and_commands_shapes() -> String:
	var day: int = _day_with_fall(5, 2)
	if day < 0:
		return "No day with a depth-5 loose basalt fall."
	var held_guest: bool = FarmCommands.guest
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var host: GameStateScript = _state()
		var guest: GameStateScript = _state()
		guest.local_player_id = GUEST
		host.basalt_cleared = ZoneDepth.with_taken({}, ZONE, day, ZoneDepth.basalt_storage_id(4))
		host.basalt_knocked = ZoneDepth.with_taken({}, ZONE, day, ZoneDepth.basalt_knock_id(4, HOST))
		FarmCommands.guest = true
		if FarmSync.join(FarmSync.capture(host), guest) != "":
			problems.append("FarmSync.join failed.")
		if not ZoneDepth.basalt_cleared_today(guest.basalt_cleared, day, 4):
			problems.append("FarmSync.join did not copy basalt_cleared.")
		if not ZoneDepth.basalt_knocked_today(guest.basalt_knocked, day, 4, HOST):
			problems.append("FarmSync.join did not copy basalt_knocked.")
		var heard: Array[int] = [0]
		guest.lava_changed.connect(func() -> void: heard[0] += 1)
		var guest_messages: Array[String] = []
		guest.phone_message.connect(func(line: String) -> void: guest_messages.append(line))
		FarmCommands.guest = false
		_rover_at(host, 4, ZoneDepth.descent_position(4))
		host.player_places[GUEST] = [ZONE, 4]
		# Host-side apply only: the host moves the guest's rover (the guest never issues the command here).
		if host.change_depth(5, GUEST) != "":
			problems.append("Host could not move guest to depth 5.")
		if not ZoneDepth.basalt_knocked_today(host.basalt_knocked, day, 5, GUEST):
			problems.append("Host change_depth did not record the guest's knock before the sync.")
		if not is_equal_approx(absf(host.steering.error), _knock_size(host)):
			problems.append("Host change_depth did not knock the steering before the sync.")
		if not ZoneDepth.basalt_knock_line("PLAYER 2") in host.phone_log:
			problems.append("Host change_depth did not post the knock line before the sync.")
		host.basalt_cleared = ZoneDepth.with_taken(host.basalt_cleared, ZONE, day, ZoneDepth.basalt_storage_id(5))
		FarmCommands.guest = true
		if FarmSync.update(FarmSync.capture(host), guest) != "":
			problems.append("FarmSync.update failed.")
		if not ZoneDepth.basalt_cleared_today(guest.basalt_cleared, day, 5):
			problems.append("FarmSync.update did not copy basalt_cleared.")
		if not ZoneDepth.basalt_knocked_today(guest.basalt_knocked, day, 5, GUEST):
			problems.append("FarmSync.update did not copy basalt_knocked.")
		if heard[0] != 1:
			problems.append("FarmSync.update emitted lava_changed %d times, wanted 1." % heard[0])
		var knock_line: String = ZoneDepth.basalt_knock_line("PLAYER 2")
		if not knock_line in guest_messages:
			problems.append("Guest did not hear the loose basalt knock phone line.")
		if not knock_line in guest.phone_log:
			problems.append("Guest phone_log does not hold the loose basalt knock line.")
		FarmCommands.guest = false
		host.free()
		guest.free()
		return "")
	FarmCommands.guest = held_guest
	if run != "":
		return run
	var commands: Node = CommandsScript.new()
	if not &"clear_loose_basalt" in commands.ACTIONS or not &"clear_loose_basalt" in commands.BELOW_ONLY:
		problems.append("clear_loose_basalt missing from FarmCommands lists.")
	if commands.problem(&"clear_loose_basalt", [3]) != "":
		problems.append("clear_loose_basalt with (day) was refused.")
	for bad: Array in [[], ["3"], [3.5], [3, 4], [3, "a"]]:
		if commands.problem(&"clear_loose_basalt", bad) == "":
			problems.append("clear_loose_basalt accepted %s." % str(bad))
	commands.free()
	if CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		problems.append("CoopSession.PROTOCOL is %d, expected %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED])
	return "\n".join(problems)


func test_knock_line_per_player() -> String:
	var day: int = _day_with_fall(4, 2)
	if day < 0:
		return "No day with a depth-4 loose basalt fall."
	var host_line: String = "Loose basalt: your steering takes a knock."  # nobody else is in
	var guest_line: String = "Loose basalt: PLAYER 2's steering takes a knock."
	var problems: Array[String] = []
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		var gs: GameStateScript = _state()
		_rover_at(gs, 3, ZoneDepth.descent_position(3))
		if gs.change_depth(4, HOST) != "":
			problems.append("Host could not go down to depth 4.")
		if gs.phone_log.count(host_line) != 1 or guest_line in gs.phone_log:
			problems.append("After host knock, phone_log did not hold only the host's knock line.")
		var before_guest: int = gs.phone_log.size()
		_rover_at(gs, 3, ZoneDepth.descent_position(3))
		gs.player_places[GUEST] = [ZONE, 3]
		if gs.change_depth(4, GUEST) != "":
			problems.append("Guest could not go down to depth 4.")
		var guest_posted: Array = gs.phone_log.slice(before_guest)
		if guest_posted.count(guest_line) != 1 or host_line in guest_posted:
			problems.append("After guest knock, newly posted lines did not hold only the guest's knock line.")
		if gs.phone_log.count(host_line) != 1 or gs.phone_log.count(guest_line) != 1:
			problems.append("Host phone_log does not hold exactly one knock line for each player.")
		var gs_guest: GameStateScript = _state()
		_rover_at(gs_guest, 3, ZoneDepth.descent_position(3))
		gs_guest.player_places[GUEST] = [ZONE, 3]
		if gs_guest.change_depth(4, GUEST) != "":
			problems.append("Guest alone could not go down to depth 4.")
		if gs_guest.phone_log.count(guest_line) != 1 or host_line in gs_guest.phone_log:
			problems.append("After guest-only knock, phone_log did not hold only the guest's knock line.")
		gs_guest.free()
		gs.free()
		return "")
	return run if run != "" else "\n".join(problems)


## Alone the phone says "your". With a friend in, everyone reads the line, so it says the name
## on the character screen. No phone line shows a player's id.
func test_the_phone_names_the_driver_and_never_an_id() -> String:
	var day: int = _day_with_fall(4, 2)
	if day < 0:
		return "No day with a depth-4 loose basalt fall."
	var held_players: Array[String] = CoopSession.players.duplicate()
	var id_like := RegEx.create_from_string("(?i)player_\\d")
	var run: String = _at(float(day - 1) + 0.25, func() -> String:
		for row: Array in [
				[[], HOST, "Loose basalt: your steering takes a knock."],
				[[HOST], HOST, "Loose basalt: your steering takes a knock."],
				[[HOST, GUEST], HOST, "Loose basalt: Ada's steering takes a knock."],
				[[HOST, GUEST], GUEST, "Loose basalt: %s 100 %'s steering takes a knock."]]:
			CoopSession.players.assign(row[0])
			var gs: GameStateScript = _state()
			gs.player_loadouts = { HOST: { "name": "Ada", "parts": {} }, GUEST: { "name": "%s 100 %", "parts": {} } }
			_rover_at(gs, 3, ZoneDepth.descent_position(3))
			gs.player_places[row[1]] = [ZONE, 3]
			var problem: String = gs.change_depth(4, row[1])
			gs.rescue_from_tunnels(row[1])
			var log: Array = gs.phone_log.duplicate()
			gs.free()
			if problem != "" or log.count(row[2]) != 1:
				return "%s in, %s drives down: wanted '%s', the phone says %s %s" % [row[0], row[1], row[2], log, problem]
			for line: String in log:
				if id_like.search(line) != null:
					return "A code name on the phone: %s" % line
		return "")
	CoopSession.players.assign(held_players)
	return run

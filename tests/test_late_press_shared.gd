extends RefCounted
## Slice 1161. Work in the caves and at home that two players can press at once, and what the key of LatePress does.

const Late := preload("res://tests/late_walk.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const MOSS: String = "frontier_moss"
const SAND: String = "rust_sand"


func _on_the_farm(body: Callable) -> String:
	return preload("res://tests/test_river_pump.gd").new()._with_farm(body)


## The host stands at `cell` inside, and every door but `shut` is open.
static func _in_area(farm: Node, walkers: Node, area: WalkArea, cell: Vector2i, shut: String) -> void:
	var state: WalkAreaState = farm.walk_area_state(area.id)
	for door: Dictionary in area.doors:
		if door.id != shut:
			state.solved.append(door.id)
	farm.save_walk_area(area.id, state)
	var at: Vector3 = area.cell_to_world(cell)
	walkers.out.erase(HOST)
	walkers.in_area[HOST] = {"area": area.id, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func test_a_steam_valve_turns_once() -> String:
	return _on_the_farm(func(farm: Node, walkers: Node) -> String:
		var area: WalkArea = WalkArea.get_area(OlympusCrawl.ID)
		_in_area(farm, walkers, area, area.valve_in("v1").cell, "d_steam")
		var turn: Array = ["turn_walk_valve", [area.id, "v1"]]
		var why: String = Late.play(farm, [turn, turn])
		return why if why != "" or farm.walk_area_state(area.id).valve_pos.get("v1") == 2 else "Two turns left the valve at %s." % farm.walk_area_state(area.id).valve_pos)


func test_a_mirror_turns_once() -> String:
	return _on_the_farm(func(farm: Node, walkers: Node) -> String:
		var area: WalkArea = WalkArea.get_area(IceCrawl.ID)
		_in_area(farm, walkers, area, area.piece_in("m1").cell, "d_beam")
		var turn: Array = ["use_walk_piece", [area.id, "m1", ""]]
		return Late.play(farm, [turn, turn]))


func test_a_late_turn_does_not_undo_the_inlet() -> String:
	return _on_the_farm(func(farm: Node, walkers: Node) -> String:
		var area: WalkArea = WalkArea.get_area(AquiferCrawl.ID)
		_in_area(farm, walkers, area, area.piece_in("inlet").cell, area.piece_in("inlet").door)
		return Late.play(farm, [["use_walk_piece", [area.id, "inlet", ""]]]))


func test_a_late_bed_does_not_replace_the_new_one() -> String:
	return _on_the_farm(func(farm: Node, walkers: Node) -> String:
		walkers.out.erase(HOST)
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		farm.substrate_stock = {MOSS: 2, SAND: 2}
		return Late.play(farm, [["lay_substrate", ["main", MOSS], [["lay_substrate", ["main", MOSS]], ["lay_substrate", ["main", SAND]]]]]))


## Every press with a key is a real command that still works without one, and takes only words as its key.
func test_the_commands_take_a_key() -> String:
	var faults: PackedStringArray = []
	for action: StringName in LatePress.TAKES:
		if action not in FarmCommands.ACTIONS:
			faults.append("%s is no command." % action)
			continue
		var sent: Array = []
		for argument: Dictionary in GameState.get_method_list().filter(func(row: Dictionary) -> bool: return row.name == action)[0].args.slice(0, LatePress.TAKES[action]):
			sent.append(type_convert(0, argument.type) if argument.type != TYPE_STRING else "main")
		for good: Array in [[], [""], ["[1]"]]:
			if FarmCommands.problem(action, sent + good) != "":
				faults.append("%s refuses %s: %s" % [action, sent + good, FarmCommands.problem(action, sent + good)])
		for bad: Array in [[1], ["a", "b"]]:
			if FarmCommands.problem(action, sent + bad) == "":
				faults.append("%s takes %s." % [action, sent + bad])
		if FarmCommands.with_stage(action, sent).size() != sent.size() + 1:
			faults.append("A guest's %s goes without a key." % action)
	return "\n".join(faults)


## The same press from the page as it is now still counts, each time.
func test_a_press_in_time_counts() -> String:
	return _on_the_farm(func(farm: Node, _walkers: Node) -> String:
		var held: Node = FarmCommands.state
		FarmCommands.state = farm
		farm.river_power(true)
		farm.river_speed(15)
		Late.stand_with_host(farm)
		var said: Array[String] = []
		for _i: int in 2:
			var hours: float = farm.river_state.hours
			var answer: Dictionary = FarmCommands.execute(Late.GUEST, &"river_listen", FarmCommands.with_stage(&"river_listen", []))
			if not answer.ok or farm.river_state.hours <= hours:
				said.append("It was told %s." % answer)
		FarmCommands.state = held
		return "\n".join(said))


# --- Over the network -----------------------------------------------------------------

## The other player notches the lever while the guest still gives the answer that was right before it.
func test_a_late_answer_to_chet_over_the_network() -> String:
	var chet := preload("res://tests/test_chet_case.gd").new()
	return _late_over_the_network(func(farm: Node, _walkers: Node, players: Array) -> void:
		chet.open_call(farm)
		for who: String in players:
			farm.player_places[who] = [ZonePresence.DOME, 0]
		for row: Array in chet.STEPS.slice(0, 8):
			farm.callv(row[0], row[1]),
		[&"chet_notch", []], [&"chet_judge", ["unsure"]], func(farm: Node) -> Variant: return farm.chet_state)


## Both look for the same noise at the river pump. The second half hour is not spent.
func test_a_late_listen_at_the_pump_over_the_network() -> String:
	return _late_over_the_network(func(farm: Node, walkers: Node, players: Array) -> void:
		for who: String in players:
			walkers.stand(who, Vector3(RiverPump.PUMP_AT.x, 0.0, RiverPump.PUMP_AT.y))
		RiverPump.wake(farm)
		farm.river_power(true)
		farm.river_speed(15),
		[&"river_listen", []], [&"river_listen", []], func(farm: Node) -> Variant: return farm.river_state)


## `set_up` the farm, the guest sees it, `first` is the host's press and `late` the guest's, made before the guest
## has seen the host's. Then the guest sees it and presses `late` again, which the host must take up.
func _late_over_the_network(set_up: Callable, first: Array, late: Array, state: Callable) -> String:
	var net := preload("res://tests/test_nana_coop.gd").new()
	return net._play(func(farm: Node, guest: Node) -> String:
		set_up.call(farm, net._host_end.commands.walkers, [HOST, guest.commands.state.local_player_id])
		var synced := func() -> bool:
			net._host_sync.send_farm()
			return net._both(func() -> bool: return state.call(guest.commands.state) == state.call(farm))
		if not synced.call():
			return "The guest doesn't see the work."
		var said: Dictionary = farm.callv(first[0], first[1])
		if not said.ok:
			return "The host's press was told %s." % said
		var clock: float = GameClock.elapsed_days
		var seen: Dictionary = state.call(farm).duplicate(true)
		var reply: Variant = net._ask(guest, late[0], late[1])
		if not reply is Dictionary or reply.ok or reply.get("reason") != LatePress.words():
			return "The late press was told %s." % reply
		if state.call(farm) != seen or GameClock.elapsed_days != clock:
			return "The late press counted: %s, now %s." % [seen, state.call(farm)]
		if not synced.call():
			return "The guest doesn't see what the host did."
		reply = net._ask(guest, late[0], late[1])
		var counted: bool = state.call(farm) != seen or GameClock.elapsed_days != clock
		return "" if reply is Dictionary and reply.get("reason", "") != LatePress.words() and counted else "The next press was told %s." % reply)

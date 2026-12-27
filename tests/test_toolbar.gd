extends RefCounted

const Tool = FarmTools.Tool


func test_new_farm_and_each_block_keep_the_same_numbers() -> String:
	var original: Dictionary[Vector2i, bool] = GameState.found_blocks
	GameState.found_blocks = {}
	var tools := FarmTools.new()
	var added: Array[Tool] = tools.refresh(true)
	var start: Array[Tool] = tools.slots
	GameState.found_blocks[Vector2i.ZERO] = true
	var first: Array[Tool] = tools.refresh(true)
	GameState.found_blocks[Vector2i.ONE] = true
	var second: Array[Tool] = tools.refresh(true)
	var all: Array[Tool] = tools.slots
	tools.refresh(false)
	var walking: Array[Tool] = tools.slots
	var back: Array[Tool] = tools.refresh(true)
	GameState.found_blocks = original
	if start != [1, 2, 3, 6] or not added.is_empty() or walking != [1, 2]:
		return "Unexpected first tools: %s, on foot %s" % [start, walking]
	if all != [1, 2, 3, 4, 5, 6] or first != [Tool.CHECK] or second != [Tool.STACK] or not back.is_empty():
		return "Only a newly found tool should slide in."
	return ""


func test_two_players_and_two_seats_keep_their_picks() -> String:
	var one := FarmTools.for_player("first")
	var two := FarmTools.for_player("second")
	one.refresh(true)
	two.refresh(true)
	one.pick(Tool.SURVEY)
	one.refresh(false)
	one.pick(Tool.PROBE)
	if two.picked() != Tool.HANDS or one.picked() != Tool.PROBE or one.pick(Tool.SEEDS):
		return "One player's tools changed another's or seeds worked on foot."
	one.refresh(true)
	two.step(-1)
	two.step(1)
	if one.picked() != Tool.SURVEY or two.picked() != Tool.HANDS:
		return "Selections did not wrap or survive getting back in."
	return ""


func test_person_prompt_wins_over_picked_tool() -> String:
	var tools := FarmTools.new()
	tools.refresh(false)
	tools.pick(Tool.PROBE)
	var person: Dictionary = {"at": Vector3.ZERO, "verb": "Talk", "action": &"interact", "npc": "lin"}
	if tools.for_press(person) != Tool.HANDS or tools.for_press({}) != Tool.PROBE:
		return "The probe took the person's prompt."
	return ""


func test_picking_never_spends_or_sends() -> String:
	var tools := FarmTools.new()
	tools.refresh(true)
	var before: int = GameState.credits
	var sent: Array[StringName] = []
	var guest: bool = FarmCommands.guest
	var remote: Callable = FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _args: Array) -> String:
		sent.append(action)
		return ""
	for tool: Tool in tools.slots:
		tools.pick(tool)
		tools.step(1)
	FarmCommands.guest = guest
	FarmCommands.remote = remote
	if not sent.is_empty() or before != GameState.credits:
		return "Picking cost credits or sent %s." % [sent]
	return ""


func test_each_tool_knows_when_it_can_work() -> String:
	var cell := Vector3i.ZERO
	var tags: Array[String] = GameState.tagged_instruments
	var tilled: Dictionary = GameState.tilled_cells
	var planted: Dictionary = GameState.plantings
	GameState.tagged_instruments = []
	GameState.tilled_cells = {}
	GameState.plantings = {}
	var sensor: String = GameState.STEERING_ID
	var ok: bool = FarmTools.problem(Tool.SEEDS, cell, true, sensor) != ""
	GameState.tilled_cells[cell] = true
	for tool: Tool in FarmTools.NAMES:
		ok = ok and FarmTools.problem(tool, cell, true, sensor) == ""
	for tool: Tool in [Tool.CHECK, Tool.STACK, Tool.SURVEY]:
		ok = ok and FarmTools.problem(tool, cell, false, sensor) != ""
	GameState.plantings[cell] = {}
	GameState.tagged_instruments.append(GameState.SOIL_PROBE_ID)
	GameState.tagged_instruments.append(sensor)
	for tool: Tool in [Tool.PROBE, Tool.SEEDS, Tool.CHECK, Tool.SURVEY]:
		ok = ok and FarmTools.problem(tool, cell, true, sensor) != ""
	GameState.tagged_instruments = tags
	GameState.tilled_cells = tilled
	GameState.plantings = planted
	return "" if ok else "The toolbar promised an unavailable action or blocked a valid one."

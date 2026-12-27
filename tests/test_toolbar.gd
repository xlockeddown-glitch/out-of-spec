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


func test_bar_hides_under_a_screen_and_forgets_a_loaded_farm() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var bar := FarmToolbar.new()
	root.add_child(bar)
	bar.sync(true)
	bar._process(0.0)
	var shown: bool = bar.visible
	var screen := Control.new()
	root.add_child(screen)
	screen.add_to_group(QuestsUI.MODAL_GROUP)
	bar._process(0.0)
	var covered: bool = bar.visible
	screen.free()
	bar._process(0.0)
	var back: bool = bar.visible
	bar.tools.pick(Tool.SEEDS)
	bar._reset()
	var cleared: bool = bar.tools == null and not bar.visible
	bar.free()
	return "" if shown and not covered and back and cleared else "The toolbar must hide under a screen and reset on load."


func test_bar_fits_the_clear_view_and_lifts_the_pick() -> String:
	var bar := FarmToolbar.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(bar)
	var blocks: Dictionary[Vector2i, bool] = GameState.found_blocks
	GameState.found_blocks = {Vector2i.ZERO: true, Vector2i.ONE: true}
	bar.sync(true)
	bar.tools.pick(Tool.STACK)
	var problem: String = ""
	for pixels: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080)]:
		for zoom: float in [1.0, 1.25]:
			for share: float in [1.0, 0.5]:
				var screen: Vector2 = pixels / zoom
				var area := Rect2(0, 0, screen.x * share * 0.70, screen.y)
				bar.present(area, "Wring blocks", {})
				var box: Rect2 = bar.get_global_rect()
				var north := Rect2(area.end - Vector2(72, 190), Vector2(60, 60))
				if not area.grow(1).encloses(box) or box.intersects(north) or box.position.y < area.end.y - FarmToolbar.HEIGHT:
					problem = "Bar %s crosses the phone, compass or hint line at %s." % [box, area]
				if bar.slot_rect(4).position.y >= bar.slot_rect(3).position.y:
					problem = "The selected slot did not lift."
	GameState.found_blocks = blocks
	bar.free()
	return problem


func test_new_tools_only_move_with_effects() -> String:
	var bar := FarmToolbar.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(bar)
	var blocks: Dictionary[Vector2i, bool] = GameState.found_blocks
	var reduced: bool = GameSettings.reduced_effects()
	GameState.found_blocks = {}
	bar.sync(true)
	GameState.found_blocks[Vector2i.ZERO] = true
	bar.sync(true)
	bar.present(Rect2(0, 0, 960, 720), "", {})
	GameSettings.set_reduced_effects(false)
	var start: Rect2 = bar.slot_rect(3)
	GameSettings.set_reduced_effects(true)
	var still: Rect2 = bar.slot_rect(3)
	bar._process(0.25)
	var settled: Rect2 = bar.slot_rect(3)
	GameSettings.set_reduced_effects(reduced)
	GameState.found_blocks = blocks
	bar.free()
	return "" if start != still and still == settled else "A newly found block must slide once, unless motion is off."

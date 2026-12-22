extends RefCounted
## The collapse on the farm map and on screen: the three things gone wonky, the walk-in, their card,
## and the radio in the dome.

const UiRules: GDScript = preload("res://tests/test_certainty_ui.gd")
const Rules: GDScript = preload("res://tests/test_certainty.gd")
const Collapse: GDScript = preload("res://tests/test_collapse.gd")
const FARM: PackedScene = preload("res://scenes/main_farm.tscn")

var _ui: UiRules = UiRules.new()


func _with_state(body: Callable) -> String:
	return await _ui._with_state(func() -> void:
		var out: Dictionary = CoopWalkers.out.duplicate(true)
		GameState.credibility = 40
		GameState.lab_xp = 1000000
		Rules._in_date(GameState)
		GameState.job_log.clear()
		GameState.active_jobs.clear()
		await body.call()
		CoopWalkers.out = out
		GameState.active_jobs.clear()
		GameState.job_log.clear())


func _problem(text: String) -> void:
	_ui._problems.append(text)


func test_they_show_only_while_the_colony_is_wonky() -> String:
	return await _with_state(func() -> void:
		var colony := WonkyColony.new()
		_ui._tree.root.add_child(colony)
		if not colony.find_children("*", "StaticBody3D", true, false).is_empty():
			_problem("Scenery: nobody can be stuck on it.")
		var shown: Callable = func() -> int:
			return colony.props.values().filter(func(prop: Inspectable) -> bool: return prop.visible and prop.enabled).size()
		if colony.props.size() != 3 or shown.call() != 0 or colony.visitor.enabled:
			_problem("Nothing before that morning.")
		Collapse.wonky(GameState)
		if shown.call() != 3 or colony.visitor.visible:
			_problem("All three, and nobody at the airlock yet.")
		CertaintyCase.dawn(GameState, 12)
		if not colony.visitor.visible or colony.visitor.verb != "Talk to %s" % CollapseCase.at_door(GameState).name:
			_problem("The walk-in: %s" % colony.visitor.verb)
		for id: String in colony.props:
			var heard: Array[String] = []
			colony.props[id].inspected.connect(func(text: String) -> void: heard.append(text))
			colony.props[id].activate()
			if heard.size() != 1 or heard[0].contains("%") or not heard[0].begins_with(colony.props[id].hint + ": ") or heard[0].length() < 40:
				_problem("%s says %s." % [id, heard])
		CollapseCase._fold(GameState, 13)
		if shown.call() != 0 or colony.visitor.visible or colony.is_processing():
			_problem("They stop with the company.")
		colony.free())


func test_the_rover_only_turns_left_and_follows_the_clock() -> String:
	var turned: float = 0.0
	var before: Dictionary = WonkyColony.rover_pose(12.0)
	var step: float = 1.0 / WonkyColony.TURNS_PER_DAY / 40.0
	for i: int in 40:
		var next: Dictionary = WonkyColony.rover_pose(12.0 + (i + 1) * step)
		var turn: float = angle_difference(before.yaw, next.yaw)
		if turn <= 0.0:  # Seen from above, a growing yaw is a turn to the left.
			return "Step %d turns right." % i
		var went: Vector2 = next.at - before.at
		if went.normalized().dot(Vector2(-sin(before.yaw), -cos(before.yaw))) < 0.98:
			return "It should drive where it points."
		turned += turn
		before = next
	if not is_equal_approx(turned, TAU):
		return "Forty steps should be one round: %s" % turned
	if WonkyColony.rover_pose(12.3, true) != WonkyColony.rover_pose(15.8, true):
		return "With reduced effects it stands still."
	return "" if WonkyColony.rover_pose(5012.25) == WonkyColony.rover_pose(5012.25) else "Everybody sees it in the same place."


## Inside a plaza, where nobody digs or builds, and off its lamps and sign in both looks.
func test_the_props_stand_on_clear_ground() -> String:
	var reach: float = Vector2(WonkyColony.ROVER_RING_M + WonkyColony.ROVER_HALF_M, WonkyColony.ROVER_HALF_M).length()
	for row: Array in [[WonkyColony.ROVER_AT, reach], [WonkyColony.SCALE_AT, 0.5], [WonkyColony.DOOR_AT, 1.3]]:
		var plaza: Dictionary = {}
		for one: Dictionary in StationLayout.plazas():
			if row[0].distance_to(StationLayout.point(one.at)) + row[1] <= StationLayout.plaza_radius(one) + 1.0:
				plaza = one
		if plaza.is_empty():
			return "%s isn't on a plaza." % row[0]
		for post: Vector2 in StationPlazas.lamp_spots(plaza) + DrawnPosts.plaza_lamps(plaza) + [StationPlazas.sign_at(plaza)]:
			if post.distance_to(row[0]) < row[1] + 0.2:
				return "%s stands in the post at %s." % [row[0], post]
	for at: Vector2 in CollapseCase.SPOTS:
		if BiomeData.is_road_cell(Terrain.cell_at(at)) or at.distance_to(LandMeasure.AIRLOCK) > 7.0:
			return "%s is on a road, or not by the airlock." % at
	return ""


func test_the_door_opens_for_somebody_and_shuts_again() -> String:
	return await _with_state(func() -> void:
		var colony := WonkyColony.new()
		_ui._tree.root.add_child(colony)
		Collapse.wonky(GameState)
		var me: String = GameState.local_player_id
		GameState.player_places[me] = [ZonePresence.FARM, 0]
		CoopWalkers.out[me] = [WonkyColony.DOOR_AT.x + 1.0, 0.0, WonkyColony.DOOR_AT.y + 1.0, 0.0, 0.0]
		if colony._leaf.is_empty():
			_problem("The door has no leaf to slide.")
		for i: int in 20:
			colony._move(0.1)
		if not is_equal_approx(colony._open_m, WonkyColony.LEAF_M) or colony._leaf[0].position == colony._leaf_rest[0]:
			_problem("It should open: %s" % colony._open_m)
		CoopWalkers.out[me] = [0.0, 0.0, 0.0, 0.0, 0.0]
		for i: int in 20:
			colony._move(0.1)
		if colony._open_m != 0.0 or colony._leaf[0].position != colony._leaf_rest[0]:
			_problem("And shut again: %s" % colony._open_m)
		colony.free())


## The farm's own E, on foot: look at a prop, and talk to the walk-in.
func test_the_farms_e_finds_them() -> String:
	return await _with_state(func() -> void:
		Collapse.wonky(GameState)
		CertaintyCase.dawn(GameState, 12)
		var farm: Node = FARM.instantiate()
		_ui._tree.root.add_child(farm)
		await _ui._tree.process_frame
		var me: String = GameState.local_player_id
		GameState.player_places[me] = [ZonePresence.FARM, 0]
		for row: Array in [[WonkyColony.SCALE_AT, "Look"], [WonkyColony.DOOR_AT, "Look"], [CollapseCase.spot(GameState), "Talk to %s" % CollapseCase.at_door(GameState).name]]:
			CoopWalkers.out[me] = [row[0].x + 1.0, 0.0, row[0].y + 0.5, 0.0, 0.0]
			var target: Dictionary = farm.verb_target()
			if target.get("verb", "") != row[1] or not target.has("prop"):
				_problem("At %s E is %s." % [row[0], target])
				continue
			(target.prop as Inspectable).activate()
			await _ui._tree.process_frame
			var card: Node = _ui._tree.get_first_node_in_group(CertaintyUI.GROUP)
			if (card is WalkInUI) != (row[1] != "Look"):
				_problem("At %s the card is %s." % [row[0], card])
			if card != null:
				card.free()
			elif row[1] == "Look" and not farm._hover_hint.text.contains(": "):
				_problem("It should be read out: '%s'" % farm._hover_hint.text)
		# Between the airlock's door, which has a stage of its own, and the walk-in: the nearer one has E.
		GameState.quest_state[DoorGrease.AFTER] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": 2 }
		var person: Vector2 = CollapseCase.spot(GameState)
		var door: Vector2 = DoorGrease.spot()
		for near: Vector2 in [person, door]:
			var at: Vector2 = near.lerp(person if near == door else door, 0.2)
			CoopWalkers.out[me] = [at.x, 0.0, at.y, 0.0, 0.0]
			if DoorGreaseUI.reach_problem() != "":
				_problem("The door should be in reach from %s." % at)
			if farm.verb_target().has("door") != (near == door):
				_problem("Nearer to %s, E is %s." % ["the door" if near == door else "the walk-in", farm.verb_target()])
		CoopWalkers.out[me] = [0.0, 0.0, 0.0, 0.0, 0.0]
		farm.get_node("WorldView/WorldViewport/World/WonkyColony").visitor.activate()
		if _ui._tree.get_first_node_in_group(CertaintyUI.GROUP) != null or farm._hover_hint.text != CollapseCase.line("door_far"):
			_problem("A click from far off opens nothing: '%s'" % farm._hover_hint.text)
		farm.free())


## With the window at 1280 by 720.
func _small(body: Callable) -> String:
	return await _with_state(func() -> void:
		var tree: SceneTree = _ui._tree
		var old_size: Vector2i = tree.root.content_scale_size
		var old_window: Vector2i = tree.root.size
		tree.root.content_scale_size = Vector2i(1280, 720)
		tree.root.size = Vector2i(1280, 720)
		await body.call()
		tree.root.size = old_window
		tree.root.content_scale_size = old_size)


func test_the_card_fits_and_works() -> String:
	return await _small(func() -> void:
		var tree: SceneTree = _ui._tree
		if WalkInUI.open_for(_ui._holder):
			_problem("Nobody is there yet.")
		Collapse.wonky(GameState)
		var people: int = CertaintyCase.lines("walk_ins").size()
		for i: int in people + 1:
			CertaintyCase.dawn(GameState, 12 + i)
			if i == people:
				for id: String in GameState.standard_ids():
					GameState.get_sensor(id).cal_due_day = 1
			WalkInUI.open_for(_ui._holder)
			_ui._screen = tree.get_first_node_in_group(CertaintyUI.GROUP)
			var here: Dictionary = CollapseCase.at_door(GameState)
			await _ui._check(here.name)
			if not _ui._text().contains(here.name) or not _ui._text().contains(SP811.integer(here.job.pay)):
				_problem("The card: " + _ui._text())
			if (_ui._screen.button_for("take") == null) != (i == people) or _ui._screen.button_for("decline") == null or _ui._screen.button_for("folder") != null:
				_problem("The choices for %s." % here.name)
			if tree.root.gui_get_focus_owner() != _ui._screen.button_for("close"):
				_problem("Nothing is taken in by a second press.")
			if i < people:
				_ui._screen.free()
		_ui._screen.free()
		Rules._in_date(GameState)
		Collapse.walk_up(GameState, GameState.local_player_id)
		WalkInUI.open_for(_ui._holder)
		_ui._screen = tree.get_first_node_in_group(CertaintyUI.GROUP)
		await _ui._press("take")
		await _ui._check("taken in")
		if GameState.active_jobs.size() != 1 or not _ui._text().contains(CollapseCase.line("door_nobody")):
			_problem("Taken in: " + _ui._text())
		_ui._screen.free())


func test_the_radio_plays_a_recording() -> String:
	return await _small(func() -> void:
		var tree: SceneTree = _ui._tree
		Rules.reach(GameState, "subscribed")
		for id: String in GameState.unit_ids():
			Rules.let_go(GameState, id)
		CertaintyCase._put_on(GameState, 6)
		var radio := ChetRadio.new()
		tree.root.add_child(radio)
		var verb: String = radio.click.verb
		Collapse.wonky(GameState)
		if radio.click.verb == verb or radio.click.hint != CollapseCase.line("stand_hint_wonky"):
			_problem("The radio: %s, %s" % [radio.click.verb, radio.click.hint])
		for stage: String in ["wonky", "folded"]:
			if stage == "folded":
				CollapseCase._fold(GameState, 21)
			CertaintyUI.open_for(_ui._holder)
			_ui._screen = tree.get_first_node_in_group(CertaintyUI.GROUP)
			await _ui._check(stage)
			if _ui._screen.button_for("subscribe") != null or _ui._screen.button_for("cancel") != null or _ui._screen.button_for("folder") == null:
				_problem("Nothing is sold any more, and the folder is still there.")
			if not _ui._text().contains("%s: recalled day 11" % GameState.instrument_name("hygrometer")):
				_problem("What is suspect still: " + _ui._text())
			_ui._screen.free()
		GameState.suspect_units.clear()
		radio.free())

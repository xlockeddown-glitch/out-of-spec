extends RefCounted
## Short Measure (slice 407): the screen, the meter on the farm and the key that joins them.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const ShortTests: GDScript = preload("res://tests/test_short_case.gd")

var _tree: SceneTree
var _holder: Button
var _screen: ShortUI
var _problems: Array[String] = []
var _helper: StateHelper = StateHelper.new()


func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_out: Dictionary = CoopWalkers.out.duplicate(true)
	var old_block: bool = RoverController.input_blocked
	var was_guest: bool = CoopWalkers._was_guest
	var old_remote: Callable = FarmCommands.remote
	var old_waits: bool = GameClock.morning_waits
	CoopWalkers._was_guest = false
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
		GameClock.morning_waits = false
		GameState.short_state = ShortCase.clean()
		GameState.marmalade_state = ShortTests.sold_run(2)
		_stand(ShortCase.SPOT)
		if ShortUI.open_for(_holder):
			_screen = _tree.get_first_node_in_group(ShortUI.GROUP) as ShortUI
		if not is_instance_valid(_screen):
			return "Couldn't open at the meter: " + ShortUI.reach_problem()
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		return "\n".join(_problems))
	_holder.free()
	GameClock.morning_waits = old_waits
	CoopWalkers.out = old_out
	CoopWalkers._was_guest = was_guest
	FarmCommands.remote = old_remote
	RoverController.input_blocked = old_block
	return result


func _stand(at: Vector2) -> void:
	CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0.0, at.y))


func _press(key: String) -> void:
	var button: Button = _screen.button_for(key)
	if button == null:
		_problems.append("Missing or locked: " + key)
		return
	_screen._message.text = ""
	button.pressed.emit()
	await _tree.process_frame
	await _tree.process_frame
	if _screen._message.text == "":
		_problems.append("No reply to " + key)


func _check_fit(when: String) -> void:
	await _tree.process_frame
	await _tree.process_frame
	var panel: Rect2 = _screen._panel.get_global_rect()
	if panel.size.x > 1256 or panel.size.y > 696:
		_problems.append("The panel overflows 1280 by 720 at %s: %s." % [when, panel])
	for control: Control in _screen.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button):
			continue
		if not panel.encloses(control.get_global_rect()) or control.get_theme_font_size(&"font_size") < 22:
			_problems.append("Doesn't fit at %s: %s." % [when, control.text])


func test_play_it_through_at_1280_by_720() -> String:
	return await _run(func() -> void:
		var old_size: Vector2i = _tree.root.content_scale_size
		var old_window: Vector2i = _tree.root.size
		_tree.root.content_scale_size = Vector2i(1280, 720)
		_tree.root.size = Vector2i(1280, 720)
		_screen._fit()
		await _check_fit("the start")
		if _screen.button_for("own:check") != null or _screen.button_for("hear") == null:
			_problems.append("Ask Bram before weighing.")
		for key: String in ["hear", "own:check", "bnh:check", "own:half", "bnh:half", "own:full", "bnh:full"]:
			await _press(key)
			await _check_fit(key)
			if _screen.button_for(key) != null or _screen.button_for("name:percent") != null:
				_problems.append("%s should be done and prove nothing on its own." % key)
		if _screen._gaps.half.text != "10 kg" or _screen._gaps.full.text != "15 kg" or _screen._gaps.check.text != "0 kg":
			_problems.append("The gaps should be on the screen.")
		for key: String in ["read", "name:fixed", "name:step", "name:scale", "name:sticker", "name:percent"]:
			await _press(key)
			await _check_fit(key)
		await _press("settle:vance")
		await _check_fit("the end")
		if _screen.button_for("settle:quiet") != null or not _screen._sticker.text.contains("20"):
			_problems.append("Settled once, with the new sticker.")
		GameState.short_state.bench_day = GameClock.get_day_index()
		GameState.marmalade_changed.emit()  # All a guest hears of a new morning.
		await _check_fit("the bench")
		if _screen._paid.text != PlayerText.glue(ShortCase.line("ui_paid")):
			_problems.append("Bram should be paid by now.")
		_tree.root.size = old_window
		_tree.root.content_scale_size = old_size)


func test_keys_move_and_walking_away_closes() -> String:
	return await _run(func() -> void:
		await _press("hear")
		var before: Control = _tree.root.gui_get_focus_owner()
		var down := InputEventAction.new()
		down.action = &"ui_down"
		down.pressed = true
		_screen._input(down)
		if _tree.root.gui_get_focus_owner() == before or _tree.root.gui_get_focus_owner() not in _screen._stops:
			_problems.append("Down should move to the next job.")
		_stand(ShortCase.SPOT + Vector2.LEFT * (ShortCase.REACH_M + 2.0))
		await _tree.process_frame
		await _tree.process_frame
		if is_instance_valid(_screen) or _tree.root.gui_get_focus_owner() != _holder:
			_problems.append("Walking away should close and give focus back.")
		if ShortUI.open_for(_holder):
			_problems.append("The screen should not open from here."))


func test_e_at_the_meter_opens_the_screen() -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	var run: Dictionary = GameState.marmalade_state
	var was: Dictionary = GameState.short_state
	var farm: Node = await world._open_farm()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.short_state = ShortCase.clean()
	GameState.marmalade_state = {}
	GameState.marmalade_changed.emit()
	await world._stand(ShortCase.SPOT)
	var problem: String = ""
	if farm.verb_target().has("short") or farm._buying_meter._meter.visible:
		problem = "No meter before two drums are sold."
	GameState.marmalade_state = ShortTests.sold_run(2)
	GameState.marmalade_changed.emit()
	if not farm._buying_meter._meter.visible or world._verb(farm) != ShortCase.line("verb_ask"):
		problem = "The meter should stand there and answer E."
	var tree: SceneTree = world._tree()
	tree.root.push_input(world._press(KEY_E))
	await world._frames(3)
	var screen: ShortUI = tree.get_first_node_in_group(ShortUI.GROUP) as ShortUI
	if screen == null:
		problem = "E should open the meter's screen."
	else:
		screen.free()
	# Bram still answers from beside him.
	await world._stand(Vector2(10.0, -2.8))
	if farm.verb_target().has("short"):
		problem = "The meter must not take the key from Bram."
	world._end_farm(farm)
	GameState.marmalade_state = run
	GameState.short_state = was
	world._put_back(saved)
	GameClock.morning_waits = waits
	return problem


func test_the_meter_and_bench() -> String:
	var site: BuyingMeter = BuyingMeter.build()
	var problem: String = _site_problem(site)
	site.free()
	if problem != "":
		return problem
	# Reopened after a settings reset and brought to a late state at once, with no steps between.
	GameSettings.reset()
	var late: BuyingMeter = BuyingMeter.build()
	late.refresh("vance", ShortCase.clean().merged({ "ending": "vance", "bench_day": 9 }, true), 9)
	var solids: int = late.find_children("*", "StaticBody3D", true, false).size()
	if not late._meter.visible or not late._bench.visible or solids != 5 or not late._big.text.contains("20"):
		problem = "A late state should show the meter and the bench at once (%d solids)." % solids
	late.free()
	return problem


func _site_problem(site: BuyingMeter) -> String:
	var solids: Callable = func() -> int: return site.find_children("*", "StaticBody3D", true, false).size()
	if site._meter.visible or site._bench.visible or solids.call() != 0:
		return "Nothing stands there, or stops a rover, at first."
	site.refresh("ready", ShortCase.clean(), 5)
	if not site._meter.visible or site._bench.visible or site._big.text != ShortCase.line("mark_big") or solids.call() != 4:
		return "The meter should come with its big sticker."
	for way: String in ShortCase.ENDINGS:
		var state: Dictionary = ShortCase.clean().merged({ "ending": way, "bench_day": 9 }, true)
		site.refresh(way, state, 8)
		if site._bench.visible:
			return "No bench before its day."
		site.refresh(way, state, 9)
		if not site._bench.visible or solids.call() != 5 or site._big.text.contains("20") != (way == "vance"):
			return "%s should bring the bench and the right sticker." % way
	for piece: Node in site._meter.get_children() + [site._bench]:
		if piece.get_child_count() == 0:
			return "%s has nothing to show." % piece.name
	site.refresh("", ShortCase.clean(), 9)
	return "" if solids.call() == 0 else "A hidden meter must not be solid."


## Nothing the player builds can stand where it comes.
func test_the_ground_is_kept() -> String:
	for at: Vector2 in [BuyingMeter.METER_AT, BuyingMeter.SCALE_AT, BuyingMeter.WEIGHT_AT, BuyingMeter.BENCH_AT] + BuyingMeter.RACK_AT:
		if not BuyingMeter.FOOTPRINT.has_point(at) or Structures.bare_ground_problem(Terrain.cell_at(at), 381) == "":
			return "%s should be kept clear." % at
	for solid: Rect2 in BuyingMeter.solid_rects():
		if not BuyingMeter.FOOTPRINT.encloses(solid):
			return "%s sticks out of the kept ground." % solid
		if solid.has_point(ShortCase.SPOT):
			return "%s is where the player stands." % solid
		for id: String in NpcRounds.ids():
			for point: Dictionary in NpcRounds.route_points(id):
				if solid.grow(NpcDetours.BODY_M).has_point(point["at"]):
					return "%s is on a round: %s." % [solid, id]
	# Nor does anyone's way from one point to the next cross it, so no walk changes.
	var wide: Array[Rect2] = []
	for solid: Rect2 in BuyingMeter.solid_rects():
		wide.append(solid.grow(NpcDetours.BODY_M))
	for id: String in NpcRounds.ids():
		var points: Array[Dictionary] = NpcRounds.route_points(id)
		for i: int in points.size():
			var next: Dictionary = points[(i + 1) % points.size()]
			if points[i]["zone"] == "farm" and next["zone"] == "farm" and NpcDetours.hits_any(points[i]["at"], next["at"], wide):
				return "%s walks through the meter's ground after point %d." % [id, i]
	# No world lays a boulder, or anything else solid, across it.
	for world_seed: int in [0, 1, 7, 42, 357, 999, 5150, 31337]:
		var others: Array[Rect2] = Structures._yard_solids(world_seed)
		for id: StringName in FarmBoulders.ROCKS:
			var half: Vector2 = FarmBoulders.half_size(id)
			others.append(Rect2(FarmBoulders.position_of(id, world_seed) - half, half * 2.0))
		for own: Rect2 in BuyingMeter.solid_rects():
			others.erase(own)
			for other: Rect2 in others:
				if own.intersects(other) and not other in BuyingMeter.solid_rects():
					return "World %d puts %s on %s." % [world_seed, other, own]
	return ""

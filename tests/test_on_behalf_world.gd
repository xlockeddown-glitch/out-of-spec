extends RefCounted
## On Behalf Of on the farm map and on screen: the three before and after, Dot, and her pages.

const UiRules: GDScript = preload("res://tests/test_certainty_ui.gd")
const World: GDScript = preload("res://tests/test_collapse_world.gd")
const Case: GDScript = preload("res://tests/test_on_behalf.gd")

var _world: World = World.new()
var _ui: UiRules = _world._ui


func _problem(text: String) -> void:
	_ui._problems.append(text)


func _colony() -> WonkyColony:
	var colony := WonkyColony.new()
	_ui._tree.root.add_child(colony)
	return colony


func _do(colony: WonkyColony, id: String) -> void:
	Case.do_stop(GameState, id)
	for i: int in 3:
		colony.after._look_left_s = 0.0
		colony.after._process(1.0)


func test_each_one_changes_for_good_when_it_is_right() -> String:
	return await _world._with_state(func() -> void:
		var paused: bool = GameClock.paused
		GameClock.paused = false  # They hold still while it is.
		var colony: WonkyColony = _colony()
		var after: OnBehalfProps = colony.after
		Case.folded(GameState)
		if after.dot.visible or after.is_processing() or colony.props["rover"].visible:
			_problem("Nothing on the day it folds.")
		Case.offered(GameState)
		if not after.dot.enabled or after.dot.verb != "Talk to Dot Plimsoll" or not after.is_processing():
			_problem("Dot should stand there: %s" % after.dot.verb)
		if not colony.find_children("*", "StaticBody3D", true, false).is_empty():
			_problem("Scenery: nobody can be stuck on it.")
		for id: String in colony.props:
			var prop: WonkyColony.Look = colony.props[id]
			if not prop.visible or not prop.enabled or not after.cards[id].visible or not prop.text().contains("Awaiting somebody who measures"):
				_problem("%s waits with a card: %s" % [id, prop.text()])
			if prop.has_node(^"Mark") and prop.get_node(^"Mark").visible:
				_problem("%s says nothing yet." % id)
		var parked: Vector3 = colony.props["rover"].position
		GameClock.elapsed_days += 0.004
		after._process(1.0)
		if colony.props["rover"].position != parked or after.flag.visible:
			_problem("It's parked.")
		Case.go(GameState, "hear")
		Case.go(GameState, "ref", "lab")
		_do(colony, "scale")
		var mark: Label3D = colony.props["scale"].get_node(^"Mark")
		if not mark.visible or mark.text != "(5.000 ± 0.006) kg\nHello." or after.cards["scale"].visible or not after.cards["door"].visible:
			_problem("The scale: %s" % mark.text)
		_do(colony, "door")
		if after._leaf.size() != colony._leaf.size() or after._leaf.keys().any(func(part: Node3D) -> bool: return part.position.x >= after._leaf[part].x) or colony.props["door"].get_node(^"Mark").text != "After you":
			_problem("The door opens the other way.")
		_do(colony, "rover")
		var seen: Array[Vector3] = []
		for i: int in 8:
			GameClock.elapsed_days += 0.0021
			after._process(0.1)
			seen.append(colony.props["rover"].position)
			if Vector2(seen[-1].x, seen[-1].z).distance_to(WonkyColony.ROVER_AT) > WonkyColony.ROVER_RING_M + 0.01:
				_problem("It stays inside its old ring.")
			var off: Vector2 = Vector2(seen[-1].x, seen[-1].z) - WonkyColony.ROVER_AT
			if absf(off.cross(Vector2.from_angle(deg_to_rad(OnBehalfProps.LINE_DEG)))) > 0.01:
				_problem("It should drive straight.")
		if not after.flag.visible or seen[0].is_equal_approx(seen[1]):
			_problem("It drives, with a flag.")
		var still: bool = GameSettings.reduced_effects()
		for id: String in colony.props:
			var heard: Array[String] = []
			colony.props[id].inspected.connect(func(text: String) -> void: heard.append(text))
			Case.stand(GameState, id)
			colony.props[id].activate()
			if heard.size() != 1 or not heard[0].ends_with(OnBehalfCase.line(GameState, "stops/%s/done" % id)):
				_problem("%s says it is right: %s" % [id, heard])
		if still != GameSettings.reduced_effects():
			_problem("Left as it was.")
		Case.go(GameState, "label", "warm")
		OnBehalfCase.dawn(GameState, 22)
		Case.Base.set_day(22)
		colony.refresh()
		if after.dot.visible or not colony.props["rover"].visible or not after.flag.visible:
			_problem("Dot goes home, and the three stay right.")
		GameState.certainty_state = {}
		GameState.certainty_changed.emit()
		if colony.props["rover"].visible or after.is_processing() or not mark.visible or mark.text != CertaintyCase.line("wonky/scale/mark") or not is_equal_approx(mark.pixel_size, 0.006) or colony.props["door"].get_node(^"Mark").position != Vector3(0, 2.6, 0):
			_problem("Another farm starts afresh: %s" % mark.text)
		GameClock.paused = paused
		colony.free())


func test_from_too_far_off_it_only_says_so() -> String:
	return await _world._with_state(func() -> void:
		var colony: WonkyColony = _colony()
		Case.offered(GameState)
		CoopWalkers.out.erase(GameState.local_player_id)
		for look: WonkyColony.Look in colony.props.values() + [colony.after.dot]:
			var heard: Array[String] = []
			look.inspected.connect(func(text: String) -> void: heard.append(text))
			look.activate()
			if heard.size() != 1 or heard[0].length() < 20 or heard[0].contains("{") or _ui._tree.get_first_node_in_group(CertaintyUI.GROUP) != null:
				_problem("%s: %s" % [look.id, heard])
		colony.free())


func _open(id: String) -> void:
	Case.stand(GameState, id)
	if not OnBehalfUI.open_for_id(_ui._holder, id):
		_problem("%s should open." % id)
		return
	_ui._screen = _ui._tree.get_first_node_in_group(CertaintyUI.GROUP) as CertaintyUI
	_ui._screen._fit()
	await _ui._check(id)


func _shut() -> void:
	if is_instance_valid(_ui._screen):
		_ui._screen.free()


## Every page, with every answer pressed, at 1280 by 720.
func test_play_it_through_on_screen() -> String:
	return await _world._small(func() -> void:
		if OnBehalfUI.open_for_id(_ui._holder, "dot"):
			_problem("Nobody is there yet.")
		Case.offered(GameState)
		await _open("dot")
		await _ui._press("hear")
		await _ui._check("the tin")
		if not _ui._text().contains("(5.000 ± 0.002) kg") or not _ui._text().contains("two years ago"):
			_problem("The certificate: " + _ui._text())
		for key: String in ["tin", "send"]:
			await _ui._press(key)
			await _ui._check(key)
		if _ui._screen.button_for("send") != null or _ui._screen.button_for("lab") == null:
			_problem("Only the lab's own are left to choose.")
		_shut()
		await _open("scale")
		if _ui._screen.button_for("write") != null or not _ui._text().contains("at OIRM"):
			_problem("Nothing to measure against: " + _ui._text())
		_shut()
		await _open("dot")
		await _ui._press("lab")
		await _ui._check("the list")
		_shut()
		for id: String in Case.RIGHT:
			await _open(id)
			for at: int in Case.RIGHT[id].size():
				for pick: String in OnBehalfCase.step_now(GameState, id).options.keys():
					if pick != Case.RIGHT[id][at]:
						await _ui._press(pick)
						await _ui._check("%s %d %s" % [id, at, pick])
				await _ui._press(Case.RIGHT[id][at])
				await _ui._check("%s %d" % [id, at])
			_shut()
			if OnBehalfUI.open_for_id(_ui._holder, id):
				_problem("%s is done." % id)
		await _open("dot")
		await _ui._press("dry")
		await _ui._check("the end")
		if not _ui._text().contains("only wanted lunch") or GameState.on_behalf_stage != "done":
			_problem("One line says who it is for: " + _ui._text())
		_shut())


func test_keys_move_and_cancel_closes() -> String:
	return await _world._small(func() -> void:
		Case.offered(GameState)
		Case.go(GameState, "hear")
		await _open("dot")
		var seen: Array = []
		for i: int in 4:
			_ui._send(&"ui_down")
			seen.append(_ui._tree.root.gui_get_focus_owner().get_meta(&"station_key", ""))
		if seen != ["tin", "send", "lab", "close"]:
			_problem("Down goes through them all: %s" % [seen])
		var screen: CertaintyUI = _ui._screen
		_ui._send(&"ui_cancel")
		await _ui._tree.process_frame
		await _ui._tree.process_frame
		if is_instance_valid(screen):
			_problem("Cancel closes it.")
			screen.free())

extends RefCounted
## The closer look at a tank in the dome (TankCloseup): a click on any kind of tank brings the
## camera up to its spider, whole and inside the part of the screen the panel leaves free at every
## text size, and every way out puts the camera back exactly where it was.

const StateHelper = preload("res://tests/test_planboard_kestrel_ui.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
const TEMP: String = "user://test_tank_closeup.cfg"
const GUESTS: Array[String] = ["basalt_thermal_vent", "banded_regolith_runner", "brass_glint_reticle",
	"low_g_titan_carapace", "tin_can_drifter", "frostline_ember_knee"]

var _dome: Node
var _look: TankCloseup
var _camera: Camera3D


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frame() -> void:
	await _tree().process_frame


## A dome with every tank lived in, on settings of its own. `body` returns "" or what is wrong.
func _in_dome(body: Callable, size: float = 1.0) -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var root: Window = _tree().root
		var path_before: String = GameSettings.path
		var size_before: float = root.content_scale_factor
		GameSettings.path = TEMP
		DirAccess.remove_absolute(TEMP)
		GameSettings.reset()
		root.content_scale_factor = size
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		GameState.pairing_state = Pairing.clean()
		for id: StringName in GameState.CATCHABLE:
			GameState.catch_species(String(id))
		for id: String in GUESTS:
			GameState.catch_species(id)
		_dome = DOME.instantiate()
		root.add_child(_dome)
		_look = _dome.closeup
		_camera = _dome.get_node("Camera3D")
		await _frame()
		await _frame()
		var problem: String = await body.call()
		root.remove_child(_dome)
		_dome.free()
		_dome = null
		Clickable.hovered = null
		Controls.last_device = Controls.Device.KEY
		Controls.pad_present_override = false
		Controls.settle_text = false
		Controls.reset_shown()
		root.content_scale_factor = size_before
		GameSettings.path = path_before
		GameSettings.reset()
		DirAccess.remove_absolute(TEMP)
		return problem)


## Lets the panel lay itself out and the glide end.
func _settle() -> void:
	for i: int in 3:
		await _frame()
		await _frame()
		_look.advance(10.0)


func _guest(id: String) -> Clickable:
	return GuestTanks.inspect_of((_dome.get_node("GuestTanks") as GuestTanks).tanks[id])


func _pairing() -> PairingTank:
	return _dome.get_node("PairingTank")


func _pair_up(mother: String, slings: int = 0) -> void:
	GameState.pairing_state = Pairing.clean()
	if mother != "":
		GameState.pairing_state["parents"] = [mother]
		GameState.pairing_state["stage"] = Pairing.COURTING
	if slings > 0:
		GameState.pairing_state["slings"] = { String(GameState.dome_species_id): slings }
	GameState.pairing_changed.emit()


## Every kind of tank, by name, with the click on it.
func _tanks() -> Dictionary[String, Clickable]:
	var out: Dictionary[String, Clickable] = {
		"the terrarium": _dome._terrarium_click,
		"the spinner's tank": _dome._spinner_tank.get_node("Inspect"),
		"the redknee's show tank": _dome.find_child("RedkneeTank", true, false).get_node("Inspect"),
		"the black's show tank": _dome.find_child("BrazilianBlackTank", true, false).get_node("Inspect"),
		"the pairing tank": _pairing().click,
	}
	for tank: Terrarium in _dome._kestrel_tanks:
		out["Kestrel's %s tank" % tank.species_id] = tank.get_node("Inspect")
	for id: String in GUESTS:
		out["the hanging %s tank" % id] = _guest(id)
	if _dome._sentinel_click.enabled and not _look.subject_points(_dome._sentinel_click).is_empty():
		out["the sentinel's tank"] = _dome._sentinel_click
	if _dome._terracotta_click.enabled and not _look.subject_points(_dome._terracotta_click).is_empty():
		out["the terracotta's tank"] = _dome._terracotta_click
	return out


## "" when all of her is in the free part of the screen, in front of the lens.
func _whole(name: String, click: Clickable) -> String:
	var free: Rect2 = _look.free_rect(click)
	var points: PackedVector3Array = _look.subject_points(click)
	if points.is_empty():
		return "There is nobody to see in %s." % name
	for point: Vector3 in points:
		if _camera.is_position_behind(point):
			return "A part of the one in %s is behind the lens." % name
		var spot: Vector2 = _camera.unproject_position(point)
		if not free.grow(1.0).has_point(spot):
			return "A part of the one in %s is at %s, outside the free %s." % [name, spot, free]
	return ""


## "" when she takes up a fair share of the free part: close, not a dot.
func _close_enough(name: String, click: Clickable) -> String:
	var free: Rect2 = _look.free_rect(click)
	var box := Rect2(_camera.unproject_position(_look.subject_points(click)[0]), Vector2.ZERO)
	for point: Vector3 in _look.subject_points(click):
		box = box.expand(_camera.unproject_position(point))
	var share: float = maxf(box.size.x / free.size.x, box.size.y / free.size.y)
	return "" if share > 0.45 else "The one in %s only takes %.2f of the free part." % [name, share]


func _is_home(home: Transform3D, fov: float, how: String) -> String:
	if _look.is_away() or _look.tank_shown() != null:
		return "After %s the lens is still away." % how
	if _camera.global_transform != home or _camera.fov != fov:
		return "After %s the camera is at %s with %s, not back at %s with %s." % [
			how, _camera.global_transform.origin, _camera.fov, home.origin, fov]
	return ""


func _all_sizes(body: Callable) -> String:
	for size: float in GameSettings.TEXT_SIZES:
		var problem: String = await _in_dome(body, size)
		if problem != "":
			return "At text size %s: %s" % [size, problem]
	return ""


func test_a_click_on_every_kind_of_tank_shows_all_of_its_spider() -> String:
	return await _all_sizes(func() -> String:
		_pair_up(String(GameState.dome_species_id))
		await _frame()
		var home: Transform3D = _camera.global_transform
		var fov: float = _camera.fov
		var tanks: Dictionary[String, Clickable] = _tanks()
		if tanks.size() < 13:
			return "Only %d kinds of tank had somebody in them." % tanks.size()
		for name: String in tanks:
			var click: Clickable = tanks[name]
			if name == "the terrarium":
				continue  # she is in the pairing tank: see the test of the empty tanks
			click.activate()
			await _settle()
			var panel: Control = _look._panel_of(click)
			var open: bool = panel != null and panel.visible
			if click == _pairing().click and not open:
				return "The click on the pairing tank must still open its panel."
			if _look.tank_shown() != click:
				var free: Rect2 = _look.free_rect(click)
				if open and minf(free.size.x, free.size.y) < TankCloseup.MIN_FREE_PX:
					panel.hide()
					continue  # the panel leaves no room for her at this size
				return "A click on %s did not bring the camera to it." % name
			if _dome.get_viewport().get_camera_3d() != _camera:
				return "The dome's own camera must be the one that moves."
			var problem: String = _whole(name, click)
			if problem == "":
				problem = _close_enough(name, click)
			if problem != "":
				return problem
			if open:
				panel.hide()
			else:
				_look.leave()
			await _settle()
			problem = _is_home(home, fov, "leaving %s" % name)
			if problem != "":
				return problem
		return "")


func test_every_species_in_the_pairing_tank_and_the_slings_fit_beside_its_panel() -> String:
	return await _all_sizes(func() -> String:
		var click: Clickable = _pairing().click
		var panel: Control = _dome.get_node("UI/PairingUI")
		var mothers: Array[String] = Pairing.mothers(GameState)
		if mothers.size() < 8:
			return "Expected a mother of every species, got %s." % [mothers]
		for mother: String in mothers + [""]:
			_pair_up(mother, 6 if mother == "" else 0)
			await _frame()
			click.activate()
			await _settle()
			var free: Rect2 = _look.free_rect(click)
			var name: String = "the pairing tank with %s" % (mother if mother != "" else "slings")
			if minf(free.size.x, free.size.y) < TankCloseup.MIN_FREE_PX:
				if _look.is_away():
					return "With no room beside the panel the camera must stay."
			elif _look.tank_shown() != click:
				return "The camera did not go to %s." % name
			else:
				var problem: String = _whole(name, click)
				if problem != "":
					return problem
			panel.hide()
			await _settle()
		return "")


func test_the_pair_shows_beside_the_panel_at_the_plain_text_size() -> String:
	return await _in_dome(func() -> String:
		_pair_up(String(GameState.dome_species_id))
		await _frame()
		_pairing().click.activate()
		await _settle()
		var panel: PairingUI = _dome.get_node("UI/PairingUI")
		if not panel.visible or _look.tank_shown() != _pairing().click:
			return "One click opens the panel and brings the camera to the pair."
		var free: Rect2 = _look.free_rect(_pairing().click)
		if free.intersects(panel._panel.get_global_rect()):
			return "The free part %s must be clear of the panel %s." % [free, panel._panel.get_global_rect()]
		return _whole("the pairing tank", _pairing().click))


func test_the_substrate_panel_opens_in_the_same_click_and_closing_it_goes_back() -> String:
	return await _all_sizes(func() -> String:
		GameState.substrate_stock = { "frontier_moss": 2, "rust_sand": 1 }
		var home: Transform3D = _camera.global_transform
		var fov: float = _camera.fov
		var click: Clickable = _dome._terrarium_click
		var panel: SubstratePanel = _dome._substrates
		click.activate()
		if not panel.visible:
			return "The click must still open the bed panel at once."
		await _settle()
		if _look.tank_shown() != click:
			return "The camera must go to the terrarium beside its panel."
		var box: Rect2 = (panel.find_children("*", "PanelContainer", true, false)[0] as Control).get_global_rect()
		if _look.free_rect(click).intersects(box):
			return "The free part must be clear of the bed panel."
		var problem: String = _whole("the terrarium", click)
		if problem != "":
			return problem
		if _look._back.visible:
			return "With a panel open, its own Close is the way back."
		panel.close()
		await _settle()
		return _is_home(home, fov, "closing the bed panel"))


func test_esc_the_button_pad_b_and_a_click_on_nothing_go_back_to_the_start() -> String:
	return await _in_dome(func() -> String:
		var home: Transform3D = _camera.global_transform
		var fov: float = _camera.fov
		var click: Clickable = _guest("tin_can_drifter")
		var ways: Array[Callable] = [
			func() -> void:
				var key := InputEventAction.new()
				key.action = &"ui_cancel"
				key.pressed = true
				_look._unhandled_input(key),
			func() -> void: _look._back.pressed.emit(),
			func() -> void:
				var pad := InputEventJoypadButton.new()
				pad.button_index = JOY_BUTTON_B
				pad.pressed = true
				_look._unhandled_input(pad),
			func() -> void:
				var press := InputEventMouseButton.new()
				press.button_index = MOUSE_BUTTON_LEFT
				press.pressed = true
				press.position = Vector2(4.0, _dome.get_viewport().get_visible_rect().size.y - 4.0)
				_look._unhandled_input(press),
		]
		for i: int in ways.size():
			click.activate()
			await _settle()
			if _look.tank_shown() != click or _camera.global_transform == home:
				return "The click must bring the camera to the hanging tank."
			if not _look._back.visible or not _look._back.text.contains(Controls.prompt(&"ui_cancel")):
				return "With no panel open there must be a way back on screen, got '%s'." % _look._back.text
			if _look._back.focus_mode != Control.FOCUS_NONE:
				return "The way back must not take the focus."
			ways[i].call()
			if _look.tank_shown() != null:
				return "Way out %d did not start the way back." % i
			_look.advance(TankCloseup.GLIDE_S / 2.0)
			if _camera.global_transform == home or not _look.is_away():
				return "The way back is a glide."
			await _settle()
			var problem: String = _is_home(home, fov, "way out %d" % i)
			if problem != "":
				return problem
			if _look._back.visible:
				return "The way back must go when the camera is home."
		return "")


func test_reduced_effects_cut_instead_of_glide() -> String:
	return await _in_dome(func() -> String:
		var home: Transform3D = _camera.global_transform
		var fov: float = _camera.fov
		var click: Clickable = _guest("low_g_titan_carapace")
		click.activate()
		_look.advance(TankCloseup.GLIDE_S / 2.0)
		var half: Vector3 = _camera.global_position
		_look.advance(10.0)
		var there: Vector3 = _camera.global_position
		if half == home.origin or half == there or there == home.origin:
			return "With effects on the camera glides: %s, %s, %s." % [home.origin, half, there]
		if half.distance_to(there) >= home.origin.distance_to(there):
			return "Half way must be nearer to the tank than the start."
		_look.leave()
		await _settle()
		GameSettings.set_reduced_effects(true)
		click.activate()
		if _camera.global_position.distance_to(there) > 0.05 or _camera.fov != TankCloseup.FOV:
			return "With reduced effects the click cuts to the tank, got %s for %s." % [_camera.global_position, there]
		_look.leave()
		return _is_home(home, fov, "a cut back"))


func test_the_pad_picks_a_tank_looks_and_comes_back_with_its_pick() -> String:
	return await _in_dome(func() -> String:
		Controls.pad_present_override = true
		Controls.last_device = Controls.Device.PAD
		var home: Transform3D = _camera.global_transform
		var fov: float = _camera.fov
		var pointer: DomePadPointer = _dome.get_node("DomePadPointer")
		var click: Clickable = _guest("brass_glint_reticle")
		pointer.selected = click
		pointer.sync_state()
		await _frame()
		if pointer.active_selection() != click:
			return "The pad must be able to pick the hanging tank."
		var use := InputEventAction.new()
		use.action = &"interact"
		use.pressed = true
		pointer.handle_unhandled_input(use)
		if _look.tank_shown() != click:
			return "Using the picked tank with the pad must bring the camera to it."
		for step: float in [0.1, 0.2, 10.0]:
			_look.advance(step)
			await _frame()
			if pointer.active_selection() != click:
				return "The pick must stay on the tank on the way there."
			if _dome._verb_prompt.visible and _dome.get_viewport().get_camera_3d() != _camera:
				return "The verb label must go by the camera that moves."
		var problem: String = _whole("the hanging tank", click)
		if problem != "":
			return problem
		var b := InputEventJoypadButton.new()
		b.button_index = JOY_BUTTON_B
		b.pressed = true
		_look._unhandled_input(b)
		for step: float in [0.1, 0.2, 10.0]:
			_look.advance(step)
			await _frame()
			if pointer.active_selection() != click:
				return "The pick must stay on the tank on the way back."
		await _frame()
		if pointer.always_seen != null:
			return "Home again, the pick goes by what is on screen as before."
		if pointer.active_selection() != click:
			return "Home again the pick is still on the tank."
		return _is_home(home, fov, "pad B"))


func test_a_tank_that_empties_or_changes_never_keeps_the_camera() -> String:
	return await _in_dome(func() -> String:
		var home: Transform3D = _camera.global_transform
		var fov: float = _camera.fov
		# The hanging tank's spider is let go.
		var click: Clickable = _guest("tin_can_drifter")
		click.activate()
		await _settle()
		if _look.tank_shown() != click:
			return "The camera must go to the hanging tank."
		GameState.enclosures.erase("tin_can_drifter")
		GameState.enclosures_changed.emit()
		await _settle()
		var problem: String = _is_home(home, fov, "the hanging tank emptied")
		if problem != "":
			return problem
		# The terrarium's spider moves to the pairing tank.
		click = _dome._terrarium_click
		click.activate()
		await _settle()
		if _look.tank_shown() != click:
			return "The camera must go to the terrarium."
		_pair_up(String(GameState.dome_species_id))
		await _settle()
		problem = _is_home(home, fov, "the terrarium emptied")
		if problem != "":
			return problem
		click.activate()
		await _settle()
		if _look.is_away():
			return "There is no closer look at an empty tank."
		# The pair is swapped for another, then taken out, with the panel open.
		var panel: Control = _dome.get_node("UI/PairingUI")
		_pairing().click.activate()
		await _settle()
		if _look.tank_shown() != _pairing().click:
			return "The camera must go to the pair."
		_pair_up(String(_dome._spinner_tank.species_id))
		await _settle()
		if _look.tank_shown() == _pairing().click:
			problem = _whole("the pairing tank with another mother", _pairing().click)
			if problem != "":
				return problem
		_pair_up("")
		await _settle()
		problem = _is_home(home, fov, "the pairing tank emptied")
		if problem != "":
			return problem
		if not panel.visible:
			return "The panel itself stays open."
		_pair_up(String(GameState.dome_species_id))
		await _settle()
		if _look.tank_shown() != _pairing().click:
			return "A pair let in while the panel is open is looked at."
		panel.hide()
		await _settle()
		return _is_home(home, fov, "closing the pairing panel"))


func test_another_panel_or_leaving_the_dome_never_keeps_the_camera() -> String:
	return await _in_dome(func() -> String:
		var home: Transform3D = _camera.global_transform
		var fov: float = _camera.fov
		var click: Clickable = _guest("tin_can_drifter")
		click.activate()
		await _settle()
		var forced := Control.new()
		forced.add_to_group(QuestsUI.MODAL_GROUP)
		_dome.get_node("UI").add_child(forced)
		await _settle()
		forced.free()
		var problem: String = _is_home(home, fov, "another panel opened")
		if problem != "":
			return problem
		# Half way there, the node goes (a load, the airlock): the camera is put back at once.
		click.activate()
		_look.advance(TankCloseup.GLIDE_S / 2.0)
		var glass: GeometryInstance3D = null
		for shape: GeometryInstance3D in _look.faded():
			glass = shape
		if glass == null or glass.transparency <= 0.0:
			return "Half way there the glass in front must be going."
		_dome.remove_child(_look)
		if _camera.global_transform != home or _camera.fov != fov or glass.transparency != 0.0:
			return "Taking the closer look away must put the camera and the glass back."
		_dome.add_child(_look)
		return "")


func test_a_click_on_another_tank_goes_straight_there_and_home_is_the_first_start() -> String:
	return await _in_dome(func() -> String:
		var home: Transform3D = _camera.global_transform
		var fov: float = _camera.fov
		var first: Clickable = _guest("tin_can_drifter")
		var second: Clickable = _dome.find_child("RedkneeTank", true, false).get_node("Inspect")
		first.activate()
		await _settle()
		var at_first: Vector3 = _camera.global_position
		second.activate()
		if _look.tank_shown() != second:
			return "A click on another tank must go to it."
		await _settle()
		if _camera.global_position.distance_to(at_first) < 0.5:
			return "The camera must have moved on to the other tank."
		var problem: String = _whole("the show tank", second)
		if problem != "":
			return problem
		if _look.home() != home:
			return "Home is where the camera was before the first tank."
		# An empty tank clicked from here: nothing to look at, so back home.
		_look.leave()
		await _settle()
		return _is_home(home, fov, "two tanks"))


func test_nothing_stays_in_front_of_the_lens() -> String:
	return await _in_dome(func() -> String:
		var click: Clickable = _guest("tin_can_drifter")
		var tank: Terrarium = (_dome.get_node("GuestTanks") as GuestTanks).tanks["tin_can_drifter"]
		click.activate()
		await _settle()
		# Somebody walks in between.
		var walker := MeshInstance3D.new()
		walker.mesh = BoxMesh.new()
		walker.transparency = 0.25
		_dome.add_child(walker)
		var her: Vector3 = tank.tarantula.global_position
		walker.global_position = _camera.global_position.lerp(her, 0.5)
		(walker.mesh as BoxMesh).size = Vector3.ONE * 0.05
		_look.advance(TankCloseup.LOOK_S * 2.0)
		_look.advance(0.0)
		var names: Array = _look.in_the_way().map(func(shape: Node) -> String: return String(shape.name))
		if not walker in _look.in_the_way() or walker.transparency != 1.0:
			return "Somebody between the lens and her must go from the picture, got %s." % [names]
		if not "glass" in names and not "Glass" in names:
			return "Her own tank's glass must go from the picture, got %s." % [names]
		for shape: GeometryInstance3D in _look.in_the_way():
			if tank.tarantula.is_ancestor_of(shape) or shape.name in ["substrate", "decor"]:
				return "She and her bed must stay in the picture, got %s." % [names]
		for label: Node in _dome.find_children("*", "Label3D", true, false):
			if (label as Label3D).no_depth_test and label.is_visible_in_tree() and (label as Label3D).transparency != 1.0:
				return "A sign that shows through everything must go while close: %s." % label.name
		var faded: Array[GeometryInstance3D] = _look.faded()
		_look.leave()
		await _settle()
		if walker.transparency != 0.25:
			return "Home again, the one who walked in is as before."
		for shape: GeometryInstance3D in faded:
			if shape != walker and shape.transparency != 0.0:
				return "Home again, %s must be back in the picture." % shape.name
		walker.free()
		return "")

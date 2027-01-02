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


## Sees what no one took: it is first in the tree, so it is asked last.
class Probe extends Node:
	var seen: Array[InputEvent] = []

	func _unhandled_input(event: InputEvent) -> void:
		seen.append(event)


func _probe() -> Probe:
	var probe := Probe.new()
	_tree().root.add_child(probe)
	_tree().root.move_child(probe, 0)
	return probe


## A press of the left mouse button at this spot of the picture, through the window as a real one
## comes: the panels first, then whoever takes what they leave, then the things in the room.
func _press(spot: Vector2) -> void:
	var root: Window = _tree().root
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = root.get_final_transform() * spot
		event.global_position = event.position
		root.push_input(event)
	# The room's own turn at a click nobody took.
	await _tree().physics_frame
	await _tree().physics_frame


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		_tree().root.push_input(event)


func _pad_button(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		_tree().root.push_input(event)


## What a click at this spot is for while close: "tank" (another tank, or a thing in this one),
## "glass" (her own tank, nothing to click on it) or "" (nothing: the way back).
func _spot_kind(spot: Vector2) -> String:
	var found: Clickable = _look._under(spot)
	var tank: Node = _look._watched[_look.tank_shown()]["tank"]
	if found != null and (_look._watched.has(found) or tank.is_ancestor_of(found)):
		return "tank"
	return "glass" if _look.on_her_tank(spot) else ""


## A spot of the picture of this kind, or (-1, -1). The way back's own button is never it.
func _spot(kind: String, also: String = "") -> Vector2:
	var view: Vector2 = _dome.get_viewport().get_visible_rect().size
	for wanted: String in [kind, also]:
		for row: int in 9:
			for column: int in 9:
				var spot := Vector2(view.x * (column + 0.5) / 9.0, view.y * (row + 0.5) / 9.0)
				if wanted == "glass" and not _look.free_rect(_look.tank_shown()).has_point(spot):
					continue
				if _look._back.get_global_rect().grow(8.0).has_point(spot) or (_dome.get_node("UI/StatusPanel") as Control).get_global_rect().has_point(spot):
					continue
				if _spot_kind(spot) == wanted:
					return spot
		if also == "":
			break
	return Vector2(-1.0, -1.0)


## Without the cup a click on her own glass is a click on nothing, where she fills the picture.
func _empty_spot() -> Vector2:
	return _spot("", "glass")


func _took_cancel(probe: Probe) -> String:
	for event: InputEvent in probe.seen:
		if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"open_pause"):
			return "The way back must keep its press to itself (the pause menu is on the same key)."
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			return "A click while close must not go on to the room behind."
	return ""


## Every way out of every kind of tank, by real presses through the window.
func test_esc_the_button_pad_b_and_a_click_on_nothing_go_back_from_every_tank() -> String:
	return await _in_dome(func() -> String:
		var home: Transform3D = _camera.global_transform
		var fov: float = _camera.fov
		var probe: Probe = _probe()
		var tanks: Dictionary[String, Clickable] = _tanks()
		if tanks.size() < 13:
			return "Only %d kinds of tank had somebody in them." % tanks.size()
		var ways: Array[String] = ["Esc", "the button", "pad B", "a click on nothing"]
		var problem: String = ""
		for name: String in tanks:
			var click: Clickable = tanks[name]
			var panel: Control = _look._panel_of(click)
			# The pairing tank is looked at with a mother in it, and she comes from the terrarium.
			_pair_up(String(GameState.dome_species_id) if name == "the pairing tank" else "")
			await _frame()
			for way: String in ways:
				click.activate()
				await _settle()
				if _look.tank_shown() != click or _camera.global_transform == home:
					problem = "The click must bring the camera to %s." % name
					break
				probe.seen.clear()
				if panel != null and panel.is_visible_in_tree():
					# Its panel is the way back: Esc or B closes it, and the view goes home with it.
					if _look._back.visible:
						problem = "With a panel open, its own Close is the way back (%s)." % name
						break
					if way == "pad B":
						_pad_button(JOY_BUTTON_B)
					else:
						_key(KEY_ESCAPE)
					if panel.is_visible_in_tree():
						problem = "%s must close the panel of %s." % [way, name]
						break
				else:
					if not _look._back.visible or not _look._back.text.contains(Controls.prompt(&"ui_cancel")):
						problem = "With no panel open there must be a way back on screen, got '%s'." % _look._back.text
						break
					if _look._back.focus_mode != Control.FOCUS_NONE:
						problem = "The way back must not take the focus."
						break
					match way:
						"Esc":
							_key(KEY_ESCAPE)
						"the button":
							await _press(_look._back.get_global_rect().get_center())
						"pad B":
							_pad_button(JOY_BUTTON_B)
						_:
							var spot: Vector2 = _empty_spot()
							if spot.x < 0.0:
								problem = "Setup: no empty spot of the picture at %s." % name
								break
							await _press(spot)
					if _look.tank_shown() != null:
						problem = "%s did not start the way back from %s." % [way, name]
						break
					_look.advance(TankCloseup.GLIDE_S / 2.0)
					if _camera.global_transform == home or not _look.is_away():
						problem = "The way back is a glide."
						break
				problem = _took_cancel(probe)
				if problem != "":
					problem = "%s from %s: %s" % [way, name, problem]
					break
				await _settle()
				await _tree().physics_frame
				await _settle()
				problem = _is_home(home, fov, "%s from %s" % [way, name])
				if problem == "" and _look._back.visible:
					problem = "The way back must go when the camera is home."
				if problem == "" and _look.tank_shown() != null:
					problem = "%s from %s must not look at a tank again (a click that went through)." % [way, name]
				if problem != "":
					break
				Controls.last_device = Controls.Device.KEY
			if problem != "":
				break
		probe.free()
		return problem)


## The house wing has no tanks of its own and looks through its own camera: while it does, the
## closer look lets go and a click on a tank brings no lens.
func test_the_house_wing_view_never_shares_the_camera() -> String:
	return await _in_dome(func() -> String:
		var home: Transform3D = _camera.global_transform
		var fov: float = _camera.fov
		var wing: HouseWing = _dome.get_node("HouseWing")
		if not wing.find_children("*", "Terrarium", true, false).is_empty() or not wing.find_children("*", "DisplayTank", true, false).is_empty():
			return "A tank in the house wing needs a closer look of its own."
		var click: Clickable = _guest("tin_can_drifter")
		click.activate()
		await _settle()
		if _look.tank_shown() != click:
			return "Setup: the camera must go to the hanging tank."
		wing.view_floor(0)
		await _settle()
		if _look.tank_shown() != null or _look.hint_text() != "":
			return "With the house wing in view the closer look must let go."
		var problem: String = _is_home(home, fov, "the house wing in view")
		if problem != "":
			return problem
		click.activate()
		_key(KEY_ESCAPE)
		await _press(Vector2(8.0, 8.0))
		await _settle()
		if _look.tank_shown() != null or _look.is_away():
			return "A click on a tank must not move the dome's camera under the house wing's view."
		wing.restore_camera()
		await _settle()
		return _is_home(home, fov, "back from the house wing"))


# --- The feeding cup while close ---

func _take_cup() -> FeederBox:
	var feeder: FeederBox = _dome._feeder
	GameState.credits = 500
	SpiderCare.settle(GameState)
	for tank: String in feeder.clicks:
		GameState.spider_care["fed"][tank] = GameClock.elapsed_days - 30.0
	(GameState.spider_care["eats"] as Dictionary).clear()
	(GameState.spider_care["loose"] as Dictionary).clear()
	if not feeder.carrying:
		feeder._on_box()
	return feeder


func _key_of(feeder: FeederBox, click: Clickable) -> String:
	for tank: String in feeder.clicks:
		if feeder.clicks[tank] == click:
			return tank
	return ""


func _glass_spot(_click: Clickable) -> Vector2:
	return _spot("glass")


func test_with_the_cup_a_click_on_her_own_tank_feeds_her_and_stays_close() -> String:
	return await _all_sizes(func() -> String:
		var home: Transform3D = _camera.global_transform
		var fov: float = _camera.fov
		var click: Clickable = _dome._terrarium_click
		click.activate()
		await _settle()
		if _look.tank_shown() != click:
			return "Setup: the camera must go to the terrarium."
		var spot: Vector2 = _glass_spot(click)
		if spot.x < 0.0:
			return "Setup: no spot of her own glass to click."
		var feeder: FeederBox = _take_cup()
		var tank: String = _key_of(feeder, click)
		if tank == "" or not click.instead.is_valid():
			return "Setup: the terrarium must take the cup."
		var said: Array[String] = []
		feeder.said.connect(func(text: String) -> void: said.append(text))
		var before: int = GameState.credits
		await _press(spot)
		await _frame()
		await _frame()
		if not SpiderCare.has_meal(GameState, tank):
			return "With the cup, a click on her own tank must feed her."
		if before - GameState.credits != int(SpiderCare.num("feed_credits")) or said.size() != 1:
			return "One click is one roach: %d CR gone, %d lines said." % [before - GameState.credits, said.size()]
		if _look.tank_shown() != click or not _look.is_away():
			return "Feeding her must keep the lens on her."
		await _settle()
		if _look.tank_shown() != click:
			return "The lens must still be on her after the roach is in."
		# The cup back in the box: the same click is the way back again.
		if feeder.carrying:
			feeder._on_box()
		await _press(spot)
		if _look.tank_shown() != null:
			return "Without the cup, a click on her own tank is the way back, as before."
		await _settle()
		return _is_home(home, fov, "a click on her own tank"))


## A spot of the picture that is on her, or (-1, -1). One well inside her comes first: she
## breathes and shuffles, so a spot on her very edge may be off her by the time of the click.
func _her_spot(click: Clickable) -> Vector2:
	var points: PackedVector3Array = _look.subject_points(click)
	var free: Rect2 = _look.free_rect(click)
	var middle := Vector2.ZERO
	for point: Vector3 in points:
		middle += _camera.unproject_position(point) / float(points.size())
	var spots: Array[Vector2] = [middle]
	for row: int in 31:
		for column: int in 31:
			spots.append(free.position + free.size * Vector2((column + 0.5) / 31.0, (row + 0.5) / 31.0))
	var plain := Vector2(-1.0, -1.0)
	var edge := Vector2(-1.0, -1.0)
	var plain_inside: bool = false
	for spot: Vector2 in spots:
		if free.has_point(spot) and _look.on_her(spot) and not _look._back.get_global_rect().grow(8.0).has_point(spot) \
				and not (_dome.get_node("UI/StatusPanel") as Control).get_global_rect().has_point(spot):
			# The hard case first: a spot on her with another tank's box behind it.
			var other: Clickable = _look._under(spot)
			var inside: bool = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN].all(
					func(way: Vector2) -> bool: return _look.on_her(spot + way * 5.0))
			if other != null and _look._watched.has(other):
				if inside:
					return spot
				if edge.x < 0.0:
					edge = spot
			elif plain.x < 0.0 or (inside and not plain_inside):
				plain = spot
				plain_inside = inside
	return edge if edge.x >= 0.0 else plain


## A click on the spider herself is for her, whatever tank stands behind her in the picture.
func test_a_click_on_her_is_for_her_in_every_tank_whatever_stands_behind() -> String:
	return await _in_dome(func() -> String:
		# Nobody is on her way to a dry dish, or she walks out from under the spot.
		SpiderCare.settle(GameState)
		GameState.spider_care["water"] = GameClock.elapsed_days
		var tanks: Dictionary[String, Clickable] = _tanks()
		var feeder: FeederBox = _dome._feeder
		var behind: int = 0
		var fed: int = 0
		for name: String in tanks:
			var click: Clickable = tanks[name]
			_pair_up(String(GameState.dome_species_id) if name == "the pairing tank" else "")
			await _frame()
			for cup: bool in [false, true]:
				if feeder.carrying:
					feeder._on_box()
				click.activate()
				await _settle()
				if _look.tank_shown() != click:
					return "Setup: the camera must go to %s." % name
				var panel: Control = _look._panel_of(click)
				if panel != null and panel.is_visible_in_tree():
					# Its panel takes the clicks here.
					_key(KEY_ESCAPE)
					await _settle()
					break
				var spot: Vector2 = _her_spot(click)
				if spot.x < 0.0:
					return "Setup: she must be on screen to click in %s." % name
				# Another tank's box right behind her, as the room has it from some angles: stood
				# there for this click, and put back after.
				var other: Clickable = _dome._spinner_tank.get_node("Inspect") if click == _dome._terrarium_click else _dome._terrarium_click
				var was: Transform3D = other.global_transform
				other.global_position = _camera.project_position(spot, _camera.global_position.distance_to(_look.subject_points(click)[0]) + 1.5)
				await _dome.get_tree().physics_frame
				await _dome.get_tree().physics_frame
				if _look._under(spot) == other:
					behind += 1
				var other_key: String = _key_of(feeder, other)
				if not cup:
					await _press(spot)
					if _look.tank_shown() != null:
						return "Without the cup a click on her in %s steps back and goes nowhere else, got %s." % [name, _look.tank_shown().name]
					other.global_transform = was
					await _settle()
					continue
				_take_cup()
				_dome._toast_left = 0.0
				var tank: String = _key_of(feeder, click)
				if tank == "" or not click.instead.is_valid():
					# Nobody to feed here: the click on her is the way back, as without the cup.
					await _press(spot)
					if _look.tank_shown() != null:
						return "With the cup a click on her in %s (not fed from the cup) steps back only." % name
					other.global_transform = was
					await _settle()
					continue
				var before: int = GameState.credits
				await _press(spot)
				await _frame()
				await _frame()
				if _look.tank_shown() != click:
					return "With the cup a click on her in %s must keep the lens on her." % name
				if not SpiderCare.has_meal(GameState, tank):
					return "With the cup a click on her in %s must feed her." % name
				if other_key != "" and SpiderCare.has_meal(GameState, other_key):
					return "A click on her in %s must not feed the one in the tank behind." % name
				if before - GameState.credits != int(SpiderCare.num("feed_credits")):
					return "One click on her in %s is one roach, got %d CR gone." % [name, before - GameState.credits]
				fed += 1
				other.global_transform = was
				if feeder.carrying:
					feeder._on_box()
				_look.leave()
				await _settle()
		if behind < tanks.size():
			return "Setup: only %d clicks had another tank's box behind her." % behind
		if fed < 2:
			return "Setup: only %d tanks took the cup." % fed
		return "")


func test_with_the_cup_a_click_on_another_tank_feeds_that_one_and_the_view_goes_there() -> String:
	return await _in_dome(func() -> String:
		var first: Clickable = _dome._terrarium_click
		var feeder: FeederBox = _take_cup()
		var other: Clickable = null
		var other_key: String = ""
		first.activate()
		await _frame()
		if _look.tank_shown() != null or not SpiderCare.has_meal(GameState, _key_of(feeder, first)):
			return "From the room, the cup feeds her and the lens stays home, as before."
		feeder._on_box()
		first.activate()
		await _settle()
		if _look.tank_shown() != first:
			return "Setup: the camera must go to the terrarium."
		feeder = _take_cup()
		for tank: String in feeder.clicks:
			var click: Clickable = feeder.clicks[tank]
			if click != first and click.instead.is_valid() and not _look.subject_points(click).is_empty():
				var at: Vector2 = _camera.unproject_position(click.global_position)
				if not _camera.is_position_behind(click.global_position) and _look._under(at) == click:
					other = click
					other_key = tank
					break
		if other == null:
			return "Setup: no other tank to click from the terrarium."
		var before: int = GameState.credits
		await _press(_camera.unproject_position(other.global_position))
		await _frame()
		await _frame()
		if not SpiderCare.has_meal(GameState, other_key) or before - GameState.credits != int(SpiderCare.num("feed_credits")):
			return "With the cup, a click on another tank feeds that one, once (%d CR gone)." % (before - GameState.credits)
		if _look.tank_shown() != other:
			return "The view must go to the tank that was fed."
		await _settle()
		return _whole("the other tank", other))


func test_her_dish_and_the_roach_stay_in_the_picture() -> String:
	return await _in_dome(func() -> String:
		var click: Clickable = _dome._terrarium_click
		var feeder: FeederBox = _take_cup()
		var tank: String = _key_of(feeder, click)
		var dish: SpiderDish = click.get_parent().get_node("SpiderDish")
		click.activate()
		await _frame()
		feeder._on_box()
		if not SpiderCare.has_meal(GameState, tank):
			return "Setup: she must have a roach in."
		dish._process(0.0)
		var roach: Node3D = dish.roach_seen()
		if roach == null:
			return "Setup: the roach must be in sight."
		var bare: PackedVector3Array = _look.subject_points(click)
		var framed: PackedVector3Array = _look.framed_points(click)
		if framed.size() <= bare.size():
			return "The roach must be framed with her while it is there."
		click.activate()
		await _settle()
		if _look.tank_shown() != click:
			return "Setup: the camera must go to the terrarium."
		var free: Rect2 = _look.free_rect(click).grow(1.0)
		for point: Vector3 in _look.framed_points(click):
			if _camera.is_position_behind(point) or not free.has_point(_camera.unproject_position(point)):
				return "The roach must be in the free part of the screen with her, got %s." % _camera.unproject_position(point)
		# Put right between the lens and her, they still stay: only what is not hers goes.
		var kept: Vector3 = dish.global_position
		dish.global_position += _camera.global_position.lerp(click.get_parent().tarantula.global_position, 0.6) - roach.global_position
		_look.advance(TankCloseup.LOOK_S * 2.0)
		_look.advance(0.0)
		for shape: GeometryInstance3D in _look.in_the_way():
			if dish.is_ancestor_of(shape):
				return "Her dish and the roach must never go from the picture: %s." % shape.name
		for shape: Node in dish.find_children("*", "GeometryInstance3D", true, false):
			if (shape as GeometryInstance3D).transparency != 0.0:
				return "Her dish and the roach must stay solid: %s." % shape.name
		dish.global_position = kept
		GameState.spider_care["eats"].clear()
		dish._eats = -1.0
		dish._process(0.0)
		if dish.roach_seen() != null or _look.framed_points(click).size() != _look.subject_points(click).size():
			return "With the roach gone, only she is framed."
		return "")


func test_the_pounce_holds_the_aim_and_a_walk_is_followed_without_a_new_glide() -> String:
	return await _in_dome(func() -> String:
		var click: Clickable = _guest("tin_can_drifter")
		var tank: Terrarium = (_dome.get_node("GuestTanks") as GuestTanks).tanks["tin_can_drifter"]
		var dish: SpiderDish = tank.get_node("SpiderDish")
		click.activate()
		await _settle()
		if _look._t < 1.0:
			return "Setup: the glide must be over."
		var her: Node3D = tank.tarantula
		var start: Vector3 = her.position
		var held: Transform3D = _camera.global_transform
		var room: float = float(_look._pose(click, _look.free_rect(click))["distance"])
		var step: Vector3 = _camera.global_transform.basis.x * room * 0.3
		# The pounce: she jumps well over the slack, and the lens holds still.
		dish._strike = 0.0
		if not dish.pouncing():
			return "Setup: she must be in her pounce."
		her.global_position += step
		for i: int in 20:
			_look.advance(0.05)
		if not _camera.global_transform.is_equal_approx(held) or _look._t < 1.0:
			return "The lens must hold its aim through the pounce."
		dish._strike = -1.0
		# A walk: the lens follows a little each frame, never back to the start of a glide.
		var last: Vector3 = _camera.global_position
		var most: float = 0.0
		for i: int in 60:
			her.global_position += step / 60.0
			_look.advance(1.0 / 60.0)
			if _look._t < 1.0:
				return "A walking spider must never start the glide again."
			most = maxf(most, _camera.global_position.distance_to(last))
			last = _camera.global_position
		if _camera.global_transform.is_equal_approx(held):
			return "The lens must follow her as she walks."
		if most > room * 0.05:
			return "The lens must follow smoothly, not in jumps (%.4f m in a frame, %.3f m away)." % [most, room]
		for i: int in 240:
			_look.advance(1.0 / 60.0)
		var problem: String = _whole("the walker", click)
		var want: Transform3D = _look._pose(click, _look.free_rect(click))["transform"]
		var off: float = _camera.global_position.distance_to(want.origin)
		her.position = start
		if problem != "":
			return problem
		if off > TankCloseup.FOLLOW * room + 0.001:
			return "After her walk the lens must be within its slack of the best place (%.4f m off, %.3f m away)." % [off, room]
		return "")


# --- The hint line while close ---

func _hint() -> Label:
	return _dome.get_node("%HintLabel")


func test_the_hint_line_says_what_a_click_does_up_close_and_how_to_go_back() -> String:
	return await _all_sizes(func() -> String:
		var label: Label = _hint()
		var click: Clickable = _guest("tin_can_drifter")
		for i: int in 3:
			await _frame()
		var at_home: String = label.text
		if label.has_theme_stylebox_override(&"normal"):
			return "At home the hint line is as it was."
		click.activate()
		await _settle()
		# What the click said about her has had its time.
		_dome._toast_left = 0.0
		await _frame()
		var cancel: String = Controls.prompt(&"ui_cancel")
		if label.text != TankCloseup.HINT_KEYS % cancel or not label.text.contains(cancel) or label.text == at_home:
			return "Close, the hint line must say what a click does and how to go back, got '%s'." % label.text
		if label.text.contains("calibrate") or label.text.length() > 110:
			return "Close, the hint is about being close, and short: '%s'." % label.text
		var plate: StyleBoxFlat = label.get_theme_stylebox(&"normal") as StyleBoxFlat
		if not label.has_theme_stylebox_override(&"normal") or plate == null or plate.bg_color.a < 0.7 or plate.bg_color.get_luminance() > 0.1:
			return "Close, the hint line needs a dark plate to read over the bright floor."
		if label.get_theme_color(&"font_color").get_luminance() < 0.5:
			return "The hint text must be light on its dark plate."
		var view: Rect2 = Rect2(Vector2.ZERO, _dome.get_viewport().get_visible_rect().size)
		if not view.encloses(label.get_global_rect()) or label.get_line_count() > 2:
			return "The hint line must be whole on screen in two lines at most, got %s." % label.get_global_rect()
		# The mouse is nearly always on something: on her own tank, or on a thing a click would
		# not use from here, the line still says what the click does. On another tank it names it.
		var other: Clickable = _dome._terrarium_click
		for thing: Clickable in [click, _dome.get_node("HouseWing").find_children("*", "Clickable", true, false)[0]]:
			thing.set_hover(true)
			await _frame()
			await _frame()
			if label.text != TankCloseup.HINT_KEYS % cancel:
				return "With the mouse on %s the hint must still be about being close, got '%s'." % [thing.name, label.text]
			thing.set_hover(false)
		var clear: Rect2 = _look.free_rect(click)
		other.set_hover(true)
		await _frame()
		await _frame()
		# The dome's card opens for the main tank, but not up close: the lens would move with it.
		if not _look.free_rect(click).is_equal_approx(clear):
			return "Up close the mouse on the main tank must leave the view as it was: %s, was %s." % [_look.free_rect(click), clear]
		if other.hint == "" or label.text != other.hint:
			return "With the mouse on another tank the hint names that tank, got '%s'." % label.text
		other.set_hover(false)
		# The cup in hand: the carrying text wins.
		var feeder: FeederBox = _take_cup()
		await _frame()
		await _frame()
		if label.text != SpiderCare.line("taken"):
			return "Right after the cup is taken its own line shows, got '%s'." % label.text
		# That was the toast. Once it has gone the line is the cup's own up close: the box is out of
		# reach from here, so it must not offer it.
		_dome._toast_left = 0.0
		await _frame()
		await _frame()
		if label.text != TankCloseup.HINT_CUP % cancel or label.text.contains("box"):
			return "Up close with the cup the line says what a click does here, got '%s'." % label.text
		var free_one: Rect2 = _look.free_rect(click)
		_dome._feeder.box_click.set_hover(true)
		await _frame()
		await _frame()
		if label.text != TankCloseup.HINT_CUP % cancel:
			return "With the mouse on the feeder box up close the line stays the cup's, got '%s'." % label.text
		_dome._feeder.box_click.set_hover(false)
		if click.instead.is_valid():
			click.set_hover(true)
			await _frame()
			await _frame()
			if click.hint == "" or label.text != click.hint:
				return "With the cup, the mouse on her own tank says the click feeds her, got '%s'." % label.text
			click.set_hover(false)
		# A second row of words leaves the lens where it is, once it has stopped easing after her.
		await _settle()
		var steady: Transform3D = _camera.global_transform
		label.text = "One row.\nAnd a second row."
		await _frame()
		if not _look.free_rect(click).is_equal_approx(free_one):
			return "A two-row hint must not change the free part of the screen: %s, was %s." % [_look.free_rect(click), free_one]
		await _frame()
		await _frame()
		if _camera.global_position.distance_to(steady.origin) > 0.001 or not _camera.global_basis.is_equal_approx(steady.basis):
			return "A two-row hint must not nudge the lens: %s, was %s." % [_camera.global_transform, steady]
		feeder._on_box()
		_dome._toast_left = 0.0
		# The pad.
		Controls.pad_present_override = true
		Controls.last_device = Controls.Device.PAD
		Controls.reset_shown()
		await _frame()
		await _frame()
		var back: String = Controls.prompt(&"ui_cancel")
		if not _look.hint_text().contains(back) or _look.hint_text() == TankCloseup.HINT_KEYS % cancel:
			return "On the pad the hint names the pad's buttons, got '%s'." % _look.hint_text()
		if not label.text.contains(back) or not label.text.contains("step back"):
			return "On the pad the hint line must still say how to go back, got '%s'." % label.text
		# The cup in hand on the pad: nothing to click there, so the line names the pad's buttons.
		_take_cup()
		_dome._toast_left = 0.0
		if _dome._pad_pointer != null:
			_dome._pad_pointer.clear_selection()
		await _frame()
		await _frame()
		if label.text != TankCloseup.HINT_CUP_PAD % [Controls.prompt(&"interact"), back] or label.text.contains("lick"):
			return "On the pad with the cup the line names the pad's buttons, got '%s'." % label.text
		feeder._on_box()
		_dome._toast_left = 0.0
		Controls.last_device = Controls.Device.KEY
		Controls.pad_present_override = false
		Controls.reset_shown()
		_look.leave()
		await _settle()
		_dome._toast_left = 0.0
		await _frame()
		if label.has_theme_stylebox_override(&"normal") or label.text.contains("Up close"):
			return "Home again, the hint line is as it was, got '%s'." % label.text
		# With a panel open, the panel is the way back.
		_pair_up(String(GameState.dome_species_id))
		await _frame()
		_pairing().click.activate()
		await _settle()
		_dome._toast_left = 0.0
		await _frame()
		if label.text != TankCloseup.HINT_PANEL:
			return "With its panel open the hint says to close the panel, got '%s'." % label.text
		return "")


# --- The panels and the status card ---

func _thermometer_in_service() -> String:
	GameState.owned_standards["field_meter_dc"] = 1
	for id: String in GameState.standard_ids():
		GameState.get_sensor(id).error = 0.0
		GameState.get_sensor(id).cal_due_day = 900
		GameState.certificates[id] = { "id": "TEST-1", "standard_id": id, "day": 1, "due_day": 900 }
	for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		if not GameState.calibrate(id).get("traceable", false):
			return "Setup: the %s must calibrate." % id
		GameState.get_sensor(id).cal_due_day = 900
	return ""


## "" when the box is on screen, over the hint line and clear of the status card.
func _clear_of_card(what: String, box: Rect2) -> String:
	var view: Vector2 = _dome.get_viewport().get_visible_rect().size
	var card: Rect2 = (_dome.get_node("UI/StatusPanel") as Control).get_global_rect()
	if box.intersects(card):
		return "%s %s covers the status card %s." % [what, box, card]
	if box.position.x < 0.0 or box.position.y < 0.0 or box.end.x > view.x + 0.5 or box.end.y > view.y - 80.0:
		return "%s %s must be on the screen %s and over the hint line." % [what, box, view]
	return ""


func test_the_pairing_panel_never_covers_the_status_card() -> String:
	return await _all_sizes(func() -> String:
		var ui: PairingUI = _dome.get_node("UI/PairingUI")
		for both: bool in [false, true]:
			if both:
				var setup: String = _thermometer_in_service()
				if setup != "":
					return setup
				GameState.calibration_recorded.emit({})
				await _frame()
			for mother: String in ["", String(GameState.dome_species_id)]:
				_pair_up(mother)
				_pairing().click.activate()
				await _settle()
				await _settle()
				var shown: int = 0
				for quantity: String in ui._gauges:
					shown += 1 if (ui._gauges[quantity]["box"] as Control).is_visible_in_tree() else 0
				if both and mother == "" and shown != 2:
					return "Setup: with the thermometer in service there are two gauges, got %d." % shown
				var problem: String = _clear_of_card("The pairing panel (%d gauges)" % shown, ui._panel.get_global_rect())
				if problem != "":
					return problem
				if not ui._close.is_visible_in_tree():
					return "The buttons must always show."
				# All of it shows: nothing is cut off and nothing has to scroll.
				for part: Control in [ui._mother, ui._fact, ui._close]:
					if part.is_visible_in_tree() and not ui._panel.get_global_rect().grow(1.0).encloses(part.get_global_rect()):
						return "%s must be inside the panel." % part.name
				for quantity: String in ui._gauges:
					var gauge: Control = ui._gauges[quantity]["box"]
					if gauge.is_visible_in_tree() and not ui._panel.get_global_rect().grow(1.0).encloses(gauge.get_global_rect()):
						return "The %s gauge must be whole inside the panel." % quantity
				_key(KEY_ESCAPE)
				await _settle()
				if ui.visible:
					return "Esc must close the pairing panel."
		return "")


func test_the_substrate_panel_never_covers_the_status_card() -> String:
	return await _all_sizes(func() -> String:
		var setup: String = _thermometer_in_service()
		if setup != "":
			return setup
		GameState.calibration_recorded.emit({})
		var panel: SubstratePanel = _dome._substrates
		for stock: Dictionary in [{ "frontier_moss": 2 }, { "frontier_moss": 2, "rust_sand": 1, "volcanic_grit": 1 }]:
			GameState.substrate_stock = stock
			_dome._terrarium_click.activate()
			await _settle()
			await _settle()
			if not panel.visible:
				return "Setup: the bed panel must open."
			var box: Control = panel.find_children("*", "PanelContainer", true, false)[0]
			var problem: String = _clear_of_card("The bed panel (%d beds)" % stock.size(), box.get_global_rect())
			if problem != "":
				return problem
			if panel._scroll.size.y < SubstratePanel.SHORT_PX:
				return "The list of beds must be tall enough to choose from, got %s px." % panel._scroll.size.y
			if _look.tank_shown() != _dome._terrarium_click:
				return "The camera must still go to the terrarium beside the bed panel."
			problem = _whole("the terrarium", _dome._terrarium_click)
			if problem != "":
				return problem
			panel.close()
			await _settle()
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
		_dome.walk.position.z = -2.65
		var stood: Vector3 = _dome.walk.position
		# Straight at the tank: the gem case stands due east of here.
		var tank_at: Vector3 = _dome.walk.point(click) - stood
		_dome.walk.facing = Vector2(tank_at.x, tank_at.z).normalized()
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
			if _look.is_away() and pointer.active_selection() != click:
				return "The pick must stay on the tank on the way back."
		await _frame()
		if pointer.always_seen != null:
			return "Home again, the pick goes by what is on screen as before."
		if pointer.active_selection() != null or _dome.walk.position != stood or _dome.walk.target != click:
			return "Home again the walker should face the tank with the pointer put away."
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


func test_a_burrow_is_seen_through_its_dug_glass_by_night_and_by_day() -> String:
	return await _in_dome(func() -> String:
		var bad: PackedStringArray = []
		var deep: int = 0
		for name: String in _tanks():
			var click: Clickable = _tanks()[name]
			var tank: Node3D = _look._watched[click]["tank"]
			var glass := tank.get_node_or_null("TankModel") as ModelSlot
			if glass == null or not TankRoom.is_deep(glass):
				continue
			deep += 1
			for spot: Vector3 in [TankRoom.BURROW_BED, TankRoom.BURROW_MOUTH]:
				if _look._front(tank, glass.to_global(spot)).dot(glass.global_basis.z.normalized()) < 0.99:
					bad.append(name)
		return "" if deep > 0 and bad.is_empty() else "%d burrow homes, seen from the side: %s" % [deep, bad])

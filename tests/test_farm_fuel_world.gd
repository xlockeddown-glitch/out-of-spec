extends RefCounted
## Slice 375: the farm fuel tank, pump and prover can in the world, and the pump screen.

signal pump_reply

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const NEAR := Vector3(1.0, 0.0, 0.0)
const FAR := Vector3(25.0, 0.0, 0.0)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(17)
	return gs


## Autoload state the pump reads; held and put back around each test.
func _hold() -> Dictionary:
	return {
		"guest": FarmCommands.guest,
		"days": GameClock.elapsed_days,
		"open": SaveGame.farm_open,
		"out": CoopWalkers.out.duplicate(true),
		"riding": CoopWalkers.riding.duplicate(true),
		"in_zone": CoopWalkers.in_zone.duplicate(true),
		"fuel": GameState.rover_fuel.duplicate(true),
		"transforms": GameState.rover_transforms.duplicate(true),
	}


func _restore(held: Dictionary) -> void:
	FarmCommands.guest = held["guest"]
	GameClock.elapsed_days = held["days"]
	SaveGame.farm_open = held["open"]
	CoopWalkers.out = held["out"]
	CoopWalkers.riding = held["riding"]
	CoopWalkers.in_zone = held["in_zone"]
	GameState.rover_fuel = held["fuel"]
	GameState.rover_transforms = held["transforms"]


func _stand(player: String, at: Vector3) -> void:
	CoopWalkers.riding.erase(player)
	CoopWalkers.in_zone.erase(player)
	CoopWalkers.out[player] = [at.x, at.y, at.z, 0.0, 0.0]


func _station(gs: GameStateScript) -> FarmFuelStation:
	var station := FarmFuelStation.new()
	station.set_farm(gs)
	_tree().root.add_child(station)
	return station


func _screen(gs: GameStateScript, commands: Node) -> FarmPumpUI:
	var screen := FarmPumpUI.new()
	screen.set_farm(gs, commands)
	_tree().root.add_child(screen)
	return screen


## True when BiomeData.SCENE_SPOTS keeps scatter off a box of `size` at `at`.
func _spot_covers(at: Vector3, size: Vector3) -> bool:
	for spot: Vector4 in BiomeData.SCENE_SPOTS:
		if is_equal_approx(spot.x, at.x) and is_equal_approx(spot.y, at.z):
			return spot.z >= size.x * 0.5 - 0.001 and spot.w >= size.z * 0.5 - 0.001
	return false


func test_props_stand_at_their_spots_and_are_solid() -> String:
	var gs: GameStateScript = _state()
	var station: FarmFuelStation = _station(gs)
	var problem: String = ""
	var wanted: Array = [
		["FarmFuelTank", FarmFuel.TANK_SPOT, FarmFuelStation.TANK_SIZE, FarmFuelStation.TANK_MODEL],
		["FarmFuelPump", FarmFuel.PUMP_SPOT, FarmFuelStation.PUMP_SIZE, FarmFuelStation.PUMP_MODEL],
	]
	for row: Array in wanted:
		var body := station.get_node_or_null(str(row[0])) as StaticBody3D
		if body == null:
			problem = "%s is missing." % row[0]
			break
		var shape := body.get_node_or_null("Shape") as CollisionShape3D
		var model := body.get_node_or_null("Model") as ModelSlot
		if not body.position.is_equal_approx(row[1]):
			problem = "%s stands at %s, not %s." % [row[0], body.position, row[1]]
		elif body.collision_layer != 5 or shape == null or shape.disabled or not shape.shape is BoxShape3D:
			problem = "%s needs a solid farm collider." % row[0]
		elif not (shape.shape as BoxShape3D).size.is_equal_approx(row[2]):
			problem = "%s collider is %s, not %s." % [row[0], (shape.shape as BoxShape3D).size, row[2]]
		elif model == null or model.model_path != row[3] or not is_equal_approx(model.model_scale, 0.05) or model.get_child_count() == 0:
			problem = "%s is missing its model." % row[0]
		elif not _spot_covers(row[1], row[2]):
			problem = "BiomeData.SCENE_SPOTS does not cover %s." % row[0]
		if problem != "":
			break
	if problem == "" and FarmFuel.PUMP_SPOT.x <= FarmFuel.TANK_SPOT.x:
		problem = "The pump belongs on the tank's +X side."
	var prover := station.get_node_or_null("ProverStand/ProverCan") as ModelSlot
	if problem == "" and (prover == null or prover.model_path != FarmFuelStation.PROVER_MODEL or prover.get_child_count() == 0):
		problem = "The prover can is missing."
	if problem == "":
		var stand: Node3D = station.get_node("ProverStand")
		if not stand.find_children("*", "CollisionObject3D", true, false).is_empty():
			problem = "The prover can must not be solid."
		elif stand.position.distance_to(FarmFuel.PUMP_SPOT) > 1.0:
			problem = "The prover can belongs right beside the pump."
	station.free()
	gs.free()
	return problem


func test_the_farm_scene_has_the_props_and_the_screen() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var opened: bool = SaveGame.farm_open
	SaveGame.farm_open = false
	var scene: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	_tree().root.add_child(scene)
	var station := scene.find_child("FarmFuelStation", true, false) as FarmFuelStation
	var screen := scene.find_child("FarmPumpUI", true, false) as FarmPumpUI
	var problem: String = ""
	if station == null or station.get_parent() != scene.get_node("WorldView/WorldViewport/World"):
		problem = "The farm world is missing its fuel tank and pump."
	elif not station.get_node("FarmFuelPump").global_position.is_equal_approx(FarmFuel.PUMP_SPOT):
		problem = "The pump stands at %s in the farm, not %s." % [station.get_node("FarmFuelPump").global_position, FarmFuel.PUMP_SPOT]
	elif screen == null or screen.station != station or screen.visible or not screen.chooser.is_valid():
		problem = "The farm is missing its closed pump screen."
	scene.free()
	var restored: String = SaveGame.restore(held)
	SaveGame.farm_open = opened
	CoopWalkers.forget()
	return problem if problem != "" else restored


## The box of every mesh under `node`, in `node`'s own space.
func _mesh_box(node: Node, into: Transform3D = Transform3D.IDENTITY) -> AABB:
	var box := AABB()
	var first: bool = true
	for child: Node in node.get_children():
		var child_3d := child as Node3D
		if child_3d == null:
			continue
		var here: Transform3D = into * child_3d.transform
		var found := AABB()
		var mesh := child as MeshInstance3D
		if mesh != null and mesh.mesh != null:
			found = here * mesh.mesh.get_aabb()
			box = found if first else box.merge(found)
			first = false
		var below: AABB = _mesh_box(child, here)
		if below.size != Vector3.ZERO:
			box = below if first else box.merge(below)
			first = false
	return box


func test_models_fill_their_colliders() -> String:
	var wanted: Array = [
		[FarmFuelStation.TANK_MODEL, FarmFuelStation.TANK_SIZE],
		[FarmFuelStation.PUMP_MODEL, FarmFuelStation.PUMP_SIZE],
		[FarmFuelStation.PROVER_MODEL, Vector3(0.4, 0.55, 0.4)],
	]
	for row: Array in wanted:
		var scene := load(str(row[0])) as PackedScene
		if scene == null:
			return "%s did not load." % row[0]
		var root: Node3D = scene.instantiate()
		var box: AABB = _mesh_box(root, Transform3D.IDENTITY.scaled(Vector3.ONE * FarmFuelStation.MODEL_SCALE))
		root.free()
		var size: Vector3 = row[1]
		var center: Vector3 = box.get_center()
		var off: Vector3 = (box.size - size).abs()
		if maxf(off.x, maxf(off.y, off.z)) > 0.11:
			return "%s is %s m, not %s m." % [row[0], box.size, size]
		if absf(center.x) > 0.06 or absf(center.z) > 0.06 or absf(box.position.y) > 0.06:
			return "%s is not centered on its spot or does not sit on the ground: %s." % [row[0], box]
	return ""


func test_pump_face_shows_the_meter() -> String:
	var gs: GameStateScript = _state()
	gs.farm_fuel_tank = 100.0
	var station: FarmFuelStation = _station(gs)
	var readout := station.get_node_or_null("FarmFuelPump/MeterReadout") as Label3D
	var problem: String = ""
	if readout == null or readout.position.z <= FarmFuelStation.PUMP_SIZE.z * 0.5:
		problem = "The meter readout belongs on the pump's +Z face."
	elif readout.text != "0.0 L":
		problem = "A meter that has not run reads 0.0 L, not %s." % readout.text
	if problem == "":
		gs.farm_fuel_tank = 90.0
		gs.farm_fuel_changed.emit()
		var meter: DriftingSensor = gs.get_sensor(FarmFuel.METER_ID)
		var want: float = FarmFuel.meter_reading_for_15(10.0, FarmFuel.ambient_temp_c(GameClock.get_hour()), meter.error if meter != null else 0.0)
		if readout.text != FarmFuelStation.meter_text(want) or not is_equal_approx(station.meter_l, want):
			problem = "After 10 L left the tank the face reads %s, not %s." % [readout.text, FarmFuelStation.meter_text(want)]
	if problem == "":
		# A delivery into the tank does not run the meter.
		var before: String = readout.text
		gs.farm_fuel_tank = 190.0
		gs.farm_fuel_changed.emit()
		if readout.text != before:
			problem = "A bulk delivery must not move the meter."
	if problem == "":
		gs.farm_fuel_proving = {"day": 0, "meter_reading": 10.4, "prover_reading": 10.0, "temp_c": 5.0}
		gs.farm_fuel_changed.emit()
		if readout.text != "10.4 L":
			problem = "After a proving run the face reads %s, not 10.4 L." % readout.text
	station.free()
	gs.free()
	return problem


func test_screen_opens_only_in_reach_on_foot() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var who: String = gs.local_player_id
	var screen: FarmPumpUI = _screen(gs, null)
	var problem: String = ""
	if screen.visible:
		problem = "The pump screen starts closed."
	_stand(who, FarmFuel.PUMP_SPOT + FAR)
	if problem == "" and (screen.open() or screen.visible or not FarmPumpUI.verb_target(gs).is_empty()):
		problem = "The pump screen opened out of reach."
	_stand(who, FarmFuel.PUMP_SPOT + NEAR)
	CoopWalkers.riding[who] = gs.ROVER
	if problem == "" and (screen.open() or screen.visible or not FarmPumpUI.verb_target(gs).is_empty()):
		problem = "A seated player opened the pump screen."
	_stand(who, FarmFuel.PUMP_SPOT + NEAR)
	var target: Dictionary = FarmPumpUI.verb_target(gs)
	if problem == "" and (target.get("verb", "") != FarmPumpUI.VERB or target.get("action", &"") != &"interact" or target.get("at", Vector3.INF) != FarmFuel.PUMP_SPOT):
		problem = "In reach on foot the prompt offers the pump on the interact key: %s" % [target]
	if problem == "" and (not screen.open() or not screen.visible):
		problem = "The pump screen did not open in reach on foot."
	if problem == "" and not screen.is_in_group(QuestsUI.MODAL_GROUP):
		problem = "The pump screen must count as an open panel."
	if problem == "":
		var focus: Control = screen.get_viewport().gui_get_focus_owner()
		if not focus is Button or not screen.is_ancestor_of(focus):
			problem = "Opening the screen must focus one of its buttons for the keyboard and the pad."
	if problem == "":
		var explain := screen.find_child("Explain", true, false) as Label
		if explain == null or explain.text != FarmPumpUI.EXPLAIN or not explain.is_visible_in_tree():
			problem = "The warm-fuel line must always show."
	if problem == "":
		var cancel := InputEventAction.new()
		cancel.action = &"ui_cancel"
		cancel.pressed = true
		screen._unhandled_input(cancel)
		if screen.visible:
			problem = "The cancel key must close the pump screen."
	if problem == "":
		screen.open()
		_stand(who, FarmFuel.PUMP_SPOT + FAR)
		screen._process(0.1)
		if screen.visible:
			problem = "Walking away must close the pump screen."
	screen.free()
	_restore(held)
	gs.free()
	return problem


## A press of the pad's button right after opening must not spend: the bulk order is never handed to the player.
func test_the_screen_opens_on_a_button_that_costs_nothing() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	_stand(gs.local_player_id, FarmFuel.PUMP_SPOT + NEAR)
	gs.credits = 5000
	gs.farm_fuel_tank = 0.0
	var screen: FarmPumpUI = _screen(gs, null)
	var picked := func() -> Button: return screen.get_viewport().gui_get_focus_owner() as Button
	var problem: String = ""
	screen.open()
	if screen._buttons[&"order"].disabled:
		problem = "An empty tank and a full wallet should leave the bulk order to be had."
	elif picked.call() != screen._close_button:
		problem = "With nothing free to press the screen opens on Close, not %s." % picked.call().text
	screen.hide()
	gs.farm_fuel_tank = 30.0
	screen.open()
	if problem == "" and picked.call() != screen._buttons[&"can_10"]:
		problem = "The screen opens on the first button that costs nothing, not %s." % picked.call().text
	gs.farm_fuel_tank = 0.0
	screen._refresh()
	if problem == "" and picked.call() != screen._close_button:
		problem = "A button that goes grey hands the pad to one that costs nothing, not %s." % picked.call().text
	screen._focus(&"order")
	if problem == "" and picked.call() != screen._buttons[&"order"]:
		problem = "The player can still go to the bulk order."
	screen.free()
	_restore(held)
	gs.free()
	return problem


func test_interact_opens_only_when_the_pump_is_the_verb() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	_stand(gs.local_player_id, FarmFuel.PUMP_SPOT + NEAR)
	var screen: FarmPumpUI = _screen(gs, null)
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	var problem: String = ""
	screen.chooser = func() -> Dictionary: return {"verb": "Pick up the part", "action": &"interact"}
	screen._unhandled_input(press)
	if screen.visible:
		problem = "Another verb in reach keeps the key; the pump screen must stay closed."
	screen.chooser = func() -> Dictionary: return FarmPumpUI.verb_target(gs)
	screen._unhandled_input(press)
	if problem == "" and not screen.visible:
		problem = "The interact key at the pump must open its screen."
	screen.free()
	_restore(held)
	gs.free()
	return problem


func test_the_open_screen_swallows_the_fuel_can_key() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	_stand(gs.local_player_id, FarmFuel.PUMP_SPOT + NEAR)
	gs.farm_fuel_tank = 60.0
	gs.rover_fuel[gs.ROVER] = 0.0
	gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, FarmFuel.PUMP_SPOT + NEAR))
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	_tree().root.add_child(viewport)
	var screen := FarmPumpUI.new()
	screen.set_farm(gs, null)
	viewport.add_child(screen)
	var problem: String = "" if screen.open() else "The pump screen must open."
	await _tree().process_frame
	await _tree().process_frame
	for action: StringName in [&"fuel_can", &"phone_toggle"]:
		var press: InputEventKey = null
		for bound: InputEvent in InputMap.action_get_events(action):
			if bound is InputEventKey:
				press = bound.duplicate() as InputEventKey
		if press == null:
			problem = "Missing key for %s." % action
			break
		press.pressed = true
		viewport.push_input(press)
		if not viewport.is_input_handled() or not screen.visible:
			problem = "%s must stay inside the pump screen." % action
	# The pad still moves between rows and activates the focused button.
	screen._focus(&"tractor_10")
	for step: Array in [[&"ui_down", &"can_10"], [&"ui_up", &"tractor_10"]]:
		var move := InputEventAction.new()
		move.action = step[0]
		move.pressed = true
		viewport.push_input(move)
		if problem == "" and viewport.gui_get_focus_owner() != screen._buttons[step[1]]:
			problem = "%s must focus %s on the pump screen." % step
	var pressed: Array[int] = [0]
	screen._close_button.pressed.connect(func() -> void: pressed[0] += 1)
	screen._close_button.grab_focus()
	for down: bool in [true, false]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_A
		pad.pressed = down
		viewport.push_input(pad)
	if problem == "" and (pressed[0] != 1 or screen.visible):
		problem = "A pad must press Close exactly once on the pump screen."
	screen.open()
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	var was_open: bool = PlaytestNotes.is_open()
	PlaytestNotes._box.show()
	screen._unhandled_input(cancel)
	if problem == "" and (not PlaytestNotes.is_typing() or not screen.visible):
		problem = "Cancel while typing must leave the pump screen open."
	PlaytestNotes._box.visible = was_open
	viewport.push_input(cancel)
	if problem == "" and screen.visible:
		problem = "Cancel must still close the pump screen."
	viewport.free()
	_restore(held)
	gs.free()
	return problem


func test_buttons_grey_out_with_the_reason() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var who: String = gs.local_player_id
	gs.credits = 0
	gs.farm_fuel_tank = 0.0
	gs.farm_fuel_pending = 0.0
	gs.farm_fuel_proving = {}
	_stand(who, FarmFuel.PUMP_SPOT + NEAR)
	var screen: FarmPumpUI = _screen(gs, null)
	screen.open()
	var problem: String = ""
	var wanted: Dictionary[StringName, String] = {
		&"order": "The balance is 0 CR.",
		&"pour": "You have no fuel can in your hands.",
		&"tractor_10": "Park your tractor beside the pump.",
		&"tractor_fill": "Park your tractor beside the pump.",
		&"can_10": FarmPumpUI.TANK_EMPTY,
		&"can_fill": FarmPumpUI.TANK_EMPTY,
		&"prove": "It needs 10 L in the farm tank.",
		&"adjust": "Prove the meter first today.",
	}
	for id: StringName in FarmPumpUI.BUTTONS:
		var button := screen.find_child("Pump_" + String(id), true, false) as Button
		if button == null or not button.is_visible_in_tree():
			problem = "Button %s must be shown, not hidden." % id
		elif not button.disabled or not button.text.ends_with(": " + wanted[id]):
			problem = "Button %s must be grey and say why (%s): %s" % [id, wanted[id], button.text]
		if problem != "":
			break
	if problem == "":
		# With fuel, credits and a tractor at the pump the buttons come alive.
		gs.credits = 1000
		gs.farm_fuel_tank = 60.0
		gs.rover_fuel[gs.ROVER] = 0.0
		gs.park_rover(gs.ROVER, Transform3D(Basis.IDENTITY, FarmFuel.PUMP_SPOT + Vector3(2.0, 0.0, 0.0)))
		gs.farm_fuel_changed.emit()
		for id: StringName in [&"order", &"tractor_10", &"tractor_fill", &"can_10", &"can_fill"]:
			var button := screen.find_child("Pump_" + String(id), true, false) as Button
			if button.disabled or button.text.contains(": "):
				problem = "Button %s should be usable: %s" % [id, button.text]
				break
	if problem == "":
		gs.farm_fuel_pending = FarmFuel.BULK_ORDER_L
		var states: Dictionary = FarmPumpUI.button_states(gs, who)
		if states[&"order"]["reason"] != "A bulk fuel delivery is already on the way.":
			problem = "A second order must say one is on the way: %s" % states[&"order"]["reason"]
		_stand(who, FarmFuel.PUMP_SPOT + FAR)
		states = FarmPumpUI.button_states(gs, who)
		if problem == "" and states[&"can_10"]["reason"] != FarmPumpUI.AT_PUMP:
			problem = "Away from the pump the reason is where to stand: %s" % states[&"can_10"]["reason"]
	screen.free()
	_restore(held)
	gs.free()
	return problem


func _park_empty_tractor(gs: GameStateScript, rover_id: String) -> void:
	FarmCommands.guest = false
	gs.farm_fuel_tank = 60.0
	gs.farm_fuel_book = 60.0
	gs.rover_fuel[rover_id] = 0.0
	gs.park_rover(rover_id, Transform3D(Basis.IDENTITY, FarmFuel.PUMP_SPOT + Vector3(2.0, 0.0, 0.0)))
	_stand(gs.local_player_id, FarmFuel.PUMP_SPOT + NEAR)


func test_host_pump_signals_keep_focus_on_the_pump_button() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	_park_empty_tractor(gs, gs.ROVER)
	var host: Node = CommandsScript.new()
	host.state = gs
	var screen: FarmPumpUI = _screen(gs, host)
	screen.open()
	var button: Button = screen._buttons[&"tractor_10"]
	button.grab_focus()
	button.pressed.emit()
	var problem: String = ""
	if gs.rover_fuel_liters(gs.ROVER) < 9.0 or button.disabled or not button.has_focus():
		problem = "Pumping once must leave the host ready to pump again."
	screen.free()
	host.free()
	_restore(held)
	gs.free()
	return problem


func test_guest_pump_refresh_keeps_focus_on_the_pump_button() -> String:
	return _guest_press(false)


func test_guest_button_reaches_the_host_command() -> String:
	return _guest_press(true)


func _guest_press(move_to_close: bool) -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	var guest_id: String = "player_2"
	var guest_rover: String = gs.ensure_player_rover(guest_id)
	gs.local_player_id = guest_id
	gs.credits = 1000
	_park_empty_tractor(gs, guest_rover)
	var host: Node = CommandsScript.new()
	host.state = gs
	var asker: Node = CommandsScript.new()
	asker.state = gs
	asker.guest = true
	var heard: Array = []
	asker.remote = func(action: StringName, arguments: Array) -> Variant:
		heard.append([action, arguments])
		if action == &"pump_into_tractor":
			await pump_reply
		# The host runs it as host.
		FarmCommands.guest = false
		var answer: Variant = host.execute(guest_id, action, arguments)
		FarmCommands.guest = true
		return answer
	FarmCommands.guest = true
	var screen: FarmPumpUI = _screen(gs, asker)
	screen.open()
	var problem: String = ""
	var button := screen.find_child("Pump_tractor_10", true, false) as Button
	if button == null or button.disabled:
		problem = "The guest's Pump 10 L button should be usable: %s" % (button.text if button != null else "missing")
	if problem == "":
		button.grab_focus()
		button.pressed.emit()
		if move_to_close:
			screen._close_button.grab_focus()
		screen._process(FarmPumpUI.REFRESH_S)
		var expected: Button = screen._close_button if move_to_close else button
		var stayed: bool = button.disabled and expected.has_focus()
		pump_reply.emit()
		var result := screen.find_child("Result", true, false) as Label
		if heard.size() != 1 or heard[0][0] != &"pump_into_tractor" or heard[0][1] != [guest_rover, false]:
			problem = "The press must ask the host to pump into the guest's tractor: %s" % [heard]
		elif not is_equal_approx(gs.farm_fuel_tank + gs.rover_fuel_liters(guest_rover), 60.0) or gs.rover_fuel_liters(guest_rover) < 9.0:
			problem = "The host did not pump: tank %s, tractor %s." % [gs.farm_fuel_tank, gs.rover_fuel_liters(guest_rover)]
		elif not stayed or not expected.has_focus() or button.disabled:
			problem = "The refresh and delayed answer must leave focus on %s." % expected.text
		elif not result.text.begins_with("The meter said ") or not result.text.contains("went into your tractor"):
			problem = "The screen must say what the meter said: %s" % result.text
	if problem == "":
		heard.clear()
		(screen.find_child("Pump_order", true, false) as Button).pressed.emit()
		if heard.size() != 1 or heard[0][0] != &"order_bulk_fuel" or not is_equal_approx(gs.farm_fuel_pending, FarmFuel.BULK_ORDER_L):
			problem = "The guest's order must reach the host: %s, pending %s." % [heard, gs.farm_fuel_pending]
	screen.free()
	asker.free()
	host.free()
	_restore(held)
	gs.free()
	return problem


## "" when `text` keeps SP 811: a space before unit symbols, "liter", no x for multiply.
func _sp811(text: String) -> String:
	var tight := RegEx.create_from_string("\\d(L|°C|CR|m)\\b|\\d°")
	var times := RegEx.create_from_string("\\d\\s?[xX]\\s?\\d")
	if tight.search(text) != null:
		return "No space before the unit symbol: %s" % text
	if times.search(text) != null:
		return "x used for multiply: %s" % text
	if text.to_lower().contains("litre") or text.contains("degC") or text.contains(" l ") or text.contains("ltr"):
		return "Unit not written the SP 811 way: %s" % text
	return ""


func test_screen_text_keeps_sp811() -> String:
	var gs: GameStateScript = _state()
	var held: Dictionary = _hold()
	FarmCommands.guest = false
	var who: String = gs.local_player_id
	gs.farm_fuel_tank = 120.0
	gs.farm_fuel_book = 100.0
	gs.farm_fuel_pending = 100.0
	gs.farm_fuel_proving = {"day": 0, "meter_reading": 10.42, "prover_reading": 10.0, "temp_c": 5.5}
	var texts: PackedStringArray = [FarmPumpUI.EXPLAIN, FarmPumpUI.VERB, FarmPumpUI.AT_PUMP, FarmPumpUI.TANK_EMPTY, FarmFuelStation.meter_text(1234.5)]
	texts.append_array(FarmPumpUI.reading_lines(gs, 10.42))
	for at: Vector3 in [NEAR, FAR]:
		_stand(who, FarmFuel.PUMP_SPOT + at)
		for tank: float in [0.0, 5.0, 120.0, 200.0]:
			gs.farm_fuel_tank = tank
			var states: Dictionary = FarmPumpUI.button_states(gs, who)
			for id: StringName in FarmPumpUI.BUTTONS:
				texts.append(str(states[id]["label"]))
				texts.append(str(states[id]["reason"]))
	var pumped: Dictionary = {"ok": true, "shown_l": 10.37, "temp_c": 31.5}
	var proved: Dictionary = {"ok": true, "meter_reading": 10.42, "prover_reading": 10.0, "temp_c": 5.5}
	for id: StringName in FarmPumpUI.BUTTONS:
		var line: String = FarmPumpUI.result_line(id, proved if id == &"prove" else pumped, 9.5)
		if line == "":
			_restore(held)
			gs.free()
			return "Button %s shows no result line." % id
		texts.append(line)
	_restore(held)
	gs.free()
	if not FarmPumpUI.EXPLAIN.contains("15 °C") or not FarmPumpUI.EXPLAIN.contains("liters"):
		return "The warm-fuel line must name liters and 15 °C."
	for text: String in texts:
		var problem: String = _sp811(text)
		if problem != "":
			return problem
	return ""

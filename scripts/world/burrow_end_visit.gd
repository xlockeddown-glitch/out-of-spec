class_name BurrowEndVisit
extends Node3D
## Only this screen's visit. The room and the clock keep going behind the words.
## Sizes, colours, times and camera framing are [PLACEHOLDER].

const TOUR_S := 20.0
const WIDE_M := 26.0
const CHAIR_TURN := 1.17  # From -Z toward the beds.
const SEATS := { "chair1": 0.415, "chair2": 0.46 }  # Tops of the worn and new cushions.
const ROUTE := [1, 2, 3, 6, 5, 4]
const CLEAR_M := 0.8  # She is not solid, so the player is moved out of her on the porch.
const AGAIN_MS := 600  # A pad's second press on the last line must not start the talk again.

var figure: NpcFigure
var box: Node3D
var panel: BurrowLastUi
var touring := false
var _room: BurrowEndRoom
var _scene: WalkAreaScene
var _place := ""
var _box_next := false
var _after := ""
var _waiting := false
var _asked := false
var _invited := false
var _hint_place := ""
var _origin: Vector3
var _aim := Node3D.new()
var _camera_was: Array = []
var _warm: Dictionary = {}
var _hint_top: float
var _look := ""
var _elapsed := 0.0
var _still := false
var _door: Vector3
var _again_ms := 0


func build(scene: WalkAreaScene, room: BurrowEndRoom) -> void:
	name = "Visit"
	_scene = scene
	_room = room
	add_child(_aim)
	GameState.burrow_invited.connect(_invite)
	GameState.farm_loaded.connect(_leave)
	GameState.burrow_end_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var now: String = "chair2" if is_instance_valid(panel) else BurrowVisits.lin(GameState)
	if _place != now:
		_place = now
		_box_next = false
		if is_instance_valid(figure):
			figure.free()
		if now != "":
			_lin()
	if ZoneSign.is_up(GameState) != is_instance_valid(box):
		_box_next = false
		if is_instance_valid(box):
			box.free()
		else:
			_turnips()
	var chair: Array = _scene._interactions.get("burrow_end:chairs", [])
	if not chair.is_empty() and _hint_place != _place:
		_hint_place = _place
		_scene._hint_dirty = true
		(chair[1] as Clickable).hint = BurrowEndRoom.hint("chairs")


func _lin() -> void:
	figure = NpcFigure.make("lin")
	figure.name = "Lin"
	figure.position = _scene.area.cell_to_world(BurrowVisits.PLACES[_place])
	add_child(figure)
	var tag := figure.get_node("NameTag") as Label3D
	tag.pixel_size = BurrowEndKeeper.TAG_PIXEL
	tag.position.y = BurrowEndKeeper.TAG_M
	(figure.get_node("MoodIcon") as Node3D).hide()
	if _place != "porch":
		figure.rotation.y = CHAIR_TURN
		figure.position.y = SEATS[_place] - FigurePoses.SEAT_M
		figure.position += -figure.basis.z * 0.14
		figure.act(FigurePoses.SIT, true)
		tag.position.y -= 0.3


func _turnips() -> void:
	box = Node3D.new()
	box.name = "TurnipBox"
	box.position = _scene.area.cell_to_world(Vector2i(3, 1))
	add_child(box)
	_room._box(box, Vector3(0, 0.17, 0), Vector3(1.05, 0.34, 0.70), BurrowEndRoom.WOOD)
	for side: float in [-1.0, 1.0]:
		_room._box(box, Vector3(0, 0.32, side * 0.36), Vector3(1.08, 0.12, 0.05), BurrowEndRoom.CLAY)
	for i: int in 6:
		var at := Vector3((i % 3 - 1) * 0.31, 0.4, -0.15 if i < 3 else 0.15)
		box.add_child(TunnelLook.part(TunnelLook.sphere(0.15), at, TunnelLook.flat_mat(BurrowEndRoom.CREAM)))
		for side: float in [-1.0, 1.0]:
			var leaf := TunnelLook.part(TunnelLook.sphere(0.07), at + Vector3(side * 0.05, 0.18, 0), TunnelLook.flat_mat(Color("#789554")))
			leaf.scale = Vector3(0.55, 1.35, 0.6)
			leaf.rotation.z = -side * 0.65
			box.add_child(leaf)
	_room._box(box, Vector3(0, 0.23, 0.39), Vector3(0.54, 0.22, 0.01), BurrowEndRoom.CREAM)


## The sign keeps its own time on screen before the next line.
func use(station: String) -> bool:
	if is_instance_valid(panel) or QuestsUI.other_panel_open(get_tree()):
		return true
	if station == "chairs" and Time.get_ticks_msec() < _again_ms:
		return true
	stop()
	_after = ""
	refresh()
	if station == "sign":
		if _place == "porch" and not _box_next:
			_after = BurrowVisits.lin_line(GameState)
			_box_next = is_instance_valid(box)
		elif is_instance_valid(box):
			_after = BurrowCase.line("visit/box")
			_box_next = false
		return false
	if station != "chairs" or BurrowCase.ORDER.find(GameState.burrow_end_stage) < BurrowCase.ORDER.find("met"):
		return false
	if _place == "chair2":
		if GameState.burrow_end_state["last"] != 0:
			_talk(false)
		elif not _asked:
			_ask()
		return true
	_scene._toast(BurrowVisits.lin_line(GameState) if _place == "chair1" else BurrowCase.line("says/chairs"))
	if GameClock.get_hour() >= SpiderCare.num("dawn_hour") and GameClock.get_hour() < SpiderCare.num("dusk_hour"):
		_after = BurrowCase.line("visit/quiet")
	touring = true
	_begin()
	_rest("bays")
	return true


func _ask() -> void:
	_asked = true
	var reply: Dictionary = await FarmCommands.request(&"burrow_last")
	if not is_inside_tree():
		return
	_asked = false
	if reply.get("replay", false):
		if not _invited and not is_instance_valid(panel):
			_talk(false)
	elif not reply.get("ok", false):
		_scene._toast(WellUI.said_by(reply))


func _invite() -> void:
	_invited = true
	if QuestsUI.other_panel_open(get_tree()):
		_waiting = true
	else:
		_talk(true)


func _talk(first: bool) -> void:
	if is_instance_valid(panel) or _scene._leaving:
		return
	stop()
	_after = ""
	_begin()
	# Leave her greeting above the low panel for the usual reading time.
	_hint_top = _scene._hint.offset_top
	_scene._hint.offset_top = -350.0
	var greeting: String = BurrowVisits.lin_line(GameState)
	if greeting != "":
		_scene._toast(greeting)
	if not _still:
		for child: Node in _room.get_children():
			if child is OmniLight3D:
				_warm[child] = (child as OmniLight3D).light_energy
	CoopSession.burrow_reading = first
	panel = BurrowLastUi.new()
	panel.steps = BurrowVisits.last_steps(GameState)
	panel.looking.connect(_rest)
	panel.tree_exiting.connect(_finished)
	add_child(panel)
	refresh()


func _finished() -> void:
	if panel.index >= panel.steps.size():
		_again_ms = Time.get_ticks_msec() + AGAIN_MS
	panel = null
	if is_instance_valid(_scene._hint):
		_scene._hint.offset_top = _hint_top
	CoopSession.burrow_reading = false
	CoopSession.burrow_readers.erase(GameState.local_player_id)
	_restore()
	if is_inside_tree():
		refresh.call_deferred()


func _begin() -> void:
	_room.stop_watching()
	_origin = _scene.walker.position
	_still = GameSettings.reduced_effects()
	var sounds := _scene.get_node_or_null(^"PlaceSounds/BurrowSounds") as BurrowSounds
	if sounds != null:
		sounds.ask(&"chair")
	var camera: IsoCamera = _scene.camera
	if not is_instance_valid(camera):
		return
	_camera_was = [camera.target, camera.follow_smoothing, camera.ortho_size_m, camera.v_offset]
	_aim.global_position = camera.target.global_position if is_instance_valid(camera.target) else global_position
	camera.target = _aim
	camera.follow_smoothing = 0.0


func _rest(place: String) -> void:
	if place != _look:
		_look = place
		if place == "door":
			var door: Dictionary = BurrowVisits.door(GameState)
			var at: Vector2 = door["at"]
			_door = _bay(door["bay"] + 1) + Vector3(at.x, 0, at.y)
		_elapsed = 0.0
		_frame(0.0)


func _bay(number: int) -> Vector3:
	return (_room.get_node("Bay%d" % number) as Node3D).position


func _pass() -> Vector3:
	var t: float = clampf(_elapsed / (TOUR_S if touring else 14.0), 0.0, 1.0) * (ROUTE.size() - 1)
	var i: int = mini(floori(t), ROUTE.size() - 2)
	return _bay(ROUTE[i]).lerp(_bay(ROUTE[i + 1]), smoothstep(0.0, 1.0, t - i))


## This player's own walker only: the others do the same on their own screens.
func _make_way() -> void:
	var away: Vector3 = _scene.walker.position - figure.position
	away.y = 0.0
	if away.length() >= CLEAR_M:
		return
	# The wall is close on her left, so that side is no way out.
	if away.length() < 0.01 or away.x < 0.0:
		away = Vector3.RIGHT
	var clear: Vector3 = figure.position + away.normalized() * CLEAR_M
	_scene.walker.position = Vector3(clear.x, _scene.walker.position.y, clear.z)


func _frame(delta: float) -> void:
	var weight: float = 1.0 if _still else 1.0 - exp(-2.0 * delta)
	for light: OmniLight3D in _warm:
		light.light_energy = lerpf(light.light_energy, _warm[light] * 0.67, weight)
	if _camera_was.is_empty() or not is_instance_valid(_scene.camera):
		return
	var camera: IsoCamera = _scene.camera
	var at := Vector3.ZERO
	var height: float = WIDE_M
	if not _still:
		match _look:
			"chairs":
				at = _scene.area.cell_to_world(BurrowEnd.CELLS["chairs"]) + Vector3(1, 0.7, 1)
				height = 7.0
			"bays":
				at = _pass()
				height = 9.0
			"door":
				at = _door
				height = 6.0
	_aim.position = _aim.position.lerp(at, weight)
	camera.show_height(lerpf(camera.ortho_size_m, height, weight))
	camera.v_offset = lerpf(camera.v_offset, 0.0 if touring else -height * 0.14, weight)


func stop() -> void:
	if touring:
		touring = false
		_after = ""
		_restore()


func _restore() -> void:
	_look = ""
	for light: OmniLight3D in _warm:
		if is_instance_valid(light):
			light.light_energy = _warm[light]
	_warm.clear()
	if not _camera_was.is_empty() and is_instance_valid(_scene.camera):
		var camera: IsoCamera = _scene.camera
		camera.target = _camera_was[0]
		camera.follow_smoothing = _camera_was[1]
		camera.show_height(_camera_was[2])
		camera.v_offset = _camera_was[3]
	_camera_was.clear()


func _leave() -> void:
	_waiting = false
	_invited = false
	stop()
	if is_instance_valid(panel):
		panel.close()


func _exit_tree() -> void:
	_restore()


func _unhandled_input(event: InputEvent) -> void:
	if touring and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		stop()


func _process(delta: float) -> void:
	refresh()
	if _place == "porch" and is_instance_valid(figure):
		BurrowEndKeeper.turn_to_nearest(_scene, figure, delta)
		_make_way()
	if is_instance_valid(panel) and _scene._toast_left <= 0.0:
		_scene._hint.offset_top = _hint_top
		_scene._hint.text = ""  # The room's keys do nothing during the talk.
	if _after != "" and _scene._toast_left <= 0.0:
		_scene._toast(_after)
		_after = ""
	if _waiting and not QuestsUI.other_panel_open(get_tree()):
		_waiting = false
		if CoopSession.burrow_talk_goes_on():
			_talk(true)
	if not touring and not is_instance_valid(panel):
		return
	if _scene._leaving or _scene.walker.position.distance_to(_origin) > 0.01 or not CoopWalkers.is_in_area(GameState.local_player_id, BurrowEnd.ID):
		_leave()
		return
	_elapsed += delta
	if touring and (_elapsed >= TOUR_S or QuestsUI.other_panel_open(get_tree())):
		stop()
	else:
		_frame(delta)

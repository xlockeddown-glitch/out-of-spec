class_name BurrowEndVisit
extends Node3D
## Only this screen's visit. The room and the clock keep going behind the words.
## Sizes, colours, times and camera framing are [PLACEHOLDER].

const TOUR_S := 20.0
const WIDE_M := 26.0
const CHAIR_TURN := 0.15  # Between the beds on their left and each other's company.
const LAST_AT := Vector3(11.0, 0.7, 2.0)  # Both chairs, the stove, the bench and Taddy.
const LAST_M := 11.0
const SEAT_FORWARD_M := 0.14
const SUIT_UP_M := 0.085  # A suit is thicker than her skirt, and lies on the cushion, not in it.
const BESIDE: Array[Vector3] = [Vector3(9.6, 0, 4.2), Vector3(11.2, 0, 4.2), Vector3(6.6, 0, 4.4)]  # On the floor before the chairs.
const BESIDE_CLEAR_M := 0.7
const LIN_TURN := { "bays": 1.0, "door": 1.0, "chairs": -1.7, "wide": -1.7 }  # From the chair's front, left is plus.
const BODY_TURN := 0.45  # The most she turns in the seat. Her head does the rest.
const SEATS := { "chair1": 0.415, "chair2": 0.46 }  # Tops of the worn and new cushions.
const DRIFT_PER_S := 0.8  # Slowly out from the chairs at the end.
const STOOLS := { "chair1": 0.4, "chair2": 0.45 }  # Just under the boots of whoever sits there.
const STOOL_Z := -0.64  # Before the chair, still off the floor people walk on.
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
var _first := false
var _hint_place := ""
var _origin: Vector3
var _aim := Node3D.new()
var _camera_was: Array = []
var _warm: Dictionary = {}
var _look := ""
var _elapsed := 0.0
var _still := false
var _door: Vector3
var _again_ms := 0
var _turn := 0.0
var _taken := false  # Somebody else has the rust chair on this screen.
var _drawn: WalkerModel  # This player's own body, while the talk moves it.
var _friend := ""
var _friend_at: Vector3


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
	_turn = 0.0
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
		figure.position += -figure.basis.z * SEAT_FORWARD_M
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
	if reply.get("replay", false) and _invited:
		_taken = true  # Two sat down at once, and the other was first.
	if reply.get("replay", false):
		if not _invited and not is_instance_valid(panel):
			_talk(false)
	elif not reply.get("ok", false):
		_scene._toast(WellUI.said_by(reply))


func _invite() -> void:
	_invited = true
	_first = _asked and not CoopSession.burrow_talk_goes_on()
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
	_scene._hint.hide()  # The room's own line waits until the talk is over.
	_taken = not _first if first else CoopSession.burrow_talk_goes_on()
	var greeting: PackedStringArray = BurrowVisits.lin_line(GameState).split(": ", true, 1)
	if not _still:
		for child: Node in _room.get_children():
			if child is OmniLight3D:
				_warm[child] = (child as OmniLight3D).light_energy
	CoopSession.burrow_reading = first
	panel = BurrowLastUi.new()
	panel.steps = BurrowVisits.last_steps(GameState)
	if greeting.size() == 2:
		panel.steps.push_front({ "id": "greeting", "who": greeting[0], "line": greeting[1], "look": "chairs" })
	panel.looking.connect(_rest)
	panel.tree_exiting.connect(_finished)
	add_child(panel)
	refresh()
	_sit()
	_look_round(0.0)


func _finished() -> void:
	if panel.index >= panel.steps.size():
		_again_ms = Time.get_ticks_msec() + AGAIN_MS
	panel = null
	if is_instance_valid(_scene._hint):
		_scene._hint.show()
		_scene._hint_dirty = true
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
	# The glass is close on her right, so that side is no way out.
	if away.length() < 0.01 or away.x > 0.0:
		away = Vector3.LEFT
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
	if not touring and (_still or _look == "wide"):
		at = LAST_AT
		height = LAST_M
	elif not _still:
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
	if _look == "wide" and not _still:
		weight = 1.0 - exp(-DRIFT_PER_S * delta)
	_aim.position = _aim.position.lerp(at, weight)
	camera.show_height(lerpf(camera.ortho_size_m, height, weight))
	camera.v_offset = lerpf(camera.v_offset, 0.0 if touring else -height * 0.14, weight)


func stop() -> void:
	if touring:
		touring = false
		_after = ""
		_restore()


## Drawing only, on this screen: this player's body in the rust chair, or beside it if a friend has it.
## The walker itself stays on the floor where it stood, so getting up is putting the body back.
func _sit() -> void:
	_drawn = _scene.walker.model
	var seat := Transform3D(Basis(Vector3.UP, CHAIR_TURN), _scene.area.cell_to_world(BurrowVisits.PLACES["chair1"]))
	seat.origin += Vector3(0, SEATS["chair1"] + SUIT_UP_M, 0) - seat.basis.z * SEAT_FORWARD_M
	_seat_friend(seat)
	if not _taken:
		_seat(_drawn, seat)
		return
	_drawn.set_seated(false)
	var spot: Vector3 = BESIDE[0]
	for place: Vector3 in BESIDE:
		if not _scene.friends.values().any(func(friend: Node3D) -> bool: return friend.position.distance_to(place) < BESIDE_CLEAR_M):
			spot = place
			break
	var to: Vector3 = _scene.area.cell_to_world(BurrowVisits.PLACES["chair2"]) - spot
	_drawn.global_transform = Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), spot)


## The one who sits is the friend by the chairs. Nobody sends more than where they stand.
func _seat_friend(seat: Transform3D) -> void:
	if _taken and _friend == "":
		var best: float = WalkAreaScene.REACH_M
		for id: String in _scene.friends:
			var at: Vector3 = _scene.friends[id].position
			var away: float = at.distance_to(_scene.area.cell_to_world(BurrowEnd.CELLS["chairs"]))
			if away < best:
				best = away
				_friend = id
				_friend_at = at
	if _friend == "" or not _scene.friends.has(_friend):
		return
	var model: WalkerModel = _scene.friends[_friend]
	var pose: Array = CoopWalkers.area_poses(BurrowEnd.ID).get(_friend, [])
	if not CoopSession.burrow_talk_goes_on() or pose.is_empty() or CoopWalkers.spot(pose).distance_to(_friend_at) > 0.1:
		if model.is_seated():
			model.set_seated(false)
			model.position = _friend_at
		return
	_seat(model, seat)


## In the chair, with both feet on the stool.
func _seat(model: WalkerModel, seat: Transform3D) -> void:
	if not model.is_seated():
		model.set_seated(true)
		model._hero.rest_feet((STOOLS["chair1"] - SEATS["chair1"] - SUIT_UP_M) / WalkerModel.FIGURE_SCALE)
	model.global_transform = seat


func _stand_up() -> void:
	if is_instance_valid(_drawn):
		_drawn.set_seated(false)
		_drawn.transform = Transform3D.IDENTITY
	_drawn = null
	if _friend != "" and is_instance_valid(_scene) and is_instance_valid(_scene.friends.get(_friend)):
		var model: WalkerModel = _scene.friends[_friend]
		model.set_seated(false)
		model.position = _friend_at
	_friend = ""
	_taken = false


## Dr. Lin looks at the beds while the talk is there, and else at who sits with her.
func _look_round(delta: float) -> void:
	if not is_instance_valid(figure) or _place == "porch":
		return
	var want := 0.0
	if is_instance_valid(panel):
		want = LIN_TURN.get(_look, 0.0)
	elif _place == "chair1" and touring and _scene._toast_left > 0.0:
		var to: Vector3 = _scene.walker.position - figure.position
		want = clampf(wrapf(atan2(-to.x, -to.z) - CHAIR_TURN, -PI, PI), -1.7, 1.7)
	_turn = lerpf(_turn, want, 1.0 if GameSettings.reduced_effects() else 1.0 - exp(-3.0 * delta))
	var body: float = clampf(_turn, -BODY_TURN, BODY_TURN)
	figure.rotation.y = CHAIR_TURN + body
	figure.look_yaw = _turn - body


func _restore() -> void:
	_look = ""
	_stand_up()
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
	_look_round(delta)
	if is_instance_valid(panel) and _scene._toast_left <= 0.0:
		_scene._hint.text = ""  # The room's keys do nothing during the talk.
	if _after != "" and _scene._toast_left <= 0.0:
		_scene._toast(_after)
		_after = ""
	if _waiting and not QuestsUI.other_panel_open(get_tree()):
		_waiting = false
		if _first or CoopSession.burrow_talk_goes_on():  # Whoever sat down first gets the talk in any case.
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
		if not touring:
			_sit()  # The walker's own step would put the body back on its feet.
		_frame(delta)

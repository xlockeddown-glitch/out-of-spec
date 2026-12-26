extends Node3D

const Models: GDScript = MeetingsView.Models
const REST: float = -2.35

var scene: WalkAreaScene
var meeting: Dictionary = {}
var day: int
var drawings: Array[MultiMeshInstance3D] = []
var poses: Array[Transform3D] = []
var _waiting: float
var _turn: float
var _step: float
var _side: Vector3
var _asking: bool
var _size: float


func _ready() -> void:
	scene = get_parent() as WalkAreaScene
	GameState.world_seed_changed.connect(layout)
	layout()


func layout() -> void:
	for drawing: MultiMeshInstance3D in drawings:
		drawing.free()
	drawings.clear()
	poses.clear()
	day = GameClock.get_day_index()
	_waiting = 0
	_turn = REST
	_step = 0
	meeting = {}
	set_process(false)
	var room := Meetings.has_room(scene.area.id)
	var today := Meetings.rooms_for_day(GameState.world_seed, day) if room else Meetings.cave_for_day(GameState.world_seed, day)
	for m: Dictionary in today:
		if m.area == scene.area.id:
			meeting = m
			position = m.at
			var animal: String = Meetings.ROOMS[m.kind].animal if room else Meetings.CAVES[m.kind].animal
			var model: String = "sleepers" if m.kind == "lava_goat" else animal
			var count := 2 if m.kind.ends_with("_rabbits") else 1
			for i: int in count:
				var draw := Models.drinking if m.kind == "aquifer_rabbits" and i == 0 else Callable(Models, model)
				drawings.append(MeetingsView._batch(self, Models.model(draw), 1))
			_size = GameState.animal_group("dome_" + animal).model_scale * (0.67 if animal == "goat" else 0.76)
			set_process(true)
			_pose(1.0)
			break


func target() -> Dictionary:
	if meeting.is_empty() or day != GameClock.get_day_index() or scene._dist(position) > WalkArea.REACH_M:
		return {}
	if GameState.met_today(meeting.id, GameState.local_player_id):
		return {}
	var words: Dictionary = DataManager.get_value(&"animals", "meetings/" + meeting.kind)
	return {"call": _meet, "hint": "[%s] %s  %s" % [Controls.prompt(&"interact"), words.name, words.verb]}


func _meet() -> void:
	if _asking or scene._busy:
		return
	_asking = true
	var kind: String = meeting.kind
	var asked := day
	var answer: String = await FarmCommands.request(&"meet_animal", [kind, day])
	_asking = false
	if is_inside_tree():
		scene._toast(answer)
		var lines: Array = DataManager.get_value(&"animals", "meetings/" + kind + "/lines")
		if day == asked and lines.any(func(line: String) -> bool: return answer.begins_with(line)):
			MeetingsView.puff(self, Vector3.UP * 1.4)


func _process(delta: float) -> void:
	# Keep the rabbits inside the same circle of visibility as a friend in the snow.
	if scene.area.id == WhiteWalk.ID:
		visible = WhiteWalk.air_is_clear(GameState) or scene._dist(position) <= SupperQuest.LANTERN_M
	var here := scene.walker.position
	var shown := 1.0
	if day != GameClock.get_day_index():
		_waiting += delta
		shown = 1.0 - smoothstep(20.0, 20.7, _waiting)
		if shown <= 0 or scene._dist(position) > 6 or not scene.camera.is_position_in_frustum(position + Vector3.UP * 0.5):
			layout()
			return
	# A visiting friend can be nearer than the local walker.
	for friend: Node3D in scene.friends.values():
		if friend.position.distance_squared_to(position) < here.distance_squared_to(position):
			here = friend.position
	var offset := here - position
	offset.y = 0
	var still := GameSettings.reduced_effects()
	if still:
		_turn = REST
		_step = 0
	else:
		var distance := offset.length()
		var angle := REST if distance > 4 else atan2(-offset.x, -offset.z)
		if distance > 0.35:
			_turn = MeetingsView.move_toward_angle(_turn, angle, delta * 5)
		var aside: bool = scene.area.world_to_cell(here) == meeting.cell
		if aside and _step == 0:
			_side = offset.normalized().cross(Vector3.UP) if distance > 0 else Vector3.RIGHT
		_step = move_toward(_step, float(aside), delta * 5)
	_pose(shown)


func _pose(shown: float) -> void:
	var spin := Basis(Vector3.UP, _turn)
	var hop := _side * _step * 0.29 + Vector3.UP * (sin(_step * PI) * 0.14 - CrawlGround.RELIEF_M * 0.5)
	poses.clear()
	for i: int in drawings.size():
		var shape := Vector3.ONE
		if meeting.kind == "lava_goat":
			shape.y = 0.65
		var at := spin.x * (i - 0.5) * 0.56 if drawings.size() == 2 else Vector3.ZERO
		var pose := Transform3D(spin.scaled_local(shape * _size * shown), hop + at * shown)
		poses.append(pose)
		drawings[i].multimesh.set_instance_transform(0, pose)

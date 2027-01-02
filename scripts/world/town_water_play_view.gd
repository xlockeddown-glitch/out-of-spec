class_name TownWaterPlayView
extends Node3D
## The table, gauge and rock stay on the ground. Each screen moves its own skink and
## keeps its own pile of finished parcels. There are no bodies or reserved plots.

const Play := preload("res://scripts/world/town_water_play.gd")
const SOUNDS: Dictionary[StringName, AudioStreamWAV] = {
	&"patter": preload("res://assets/sounds/sand_pat.wav"),
	&"chirp": preload("res://assets/sounds/daily_chirp.wav"),
}
const LOUD_DB := -17.0
const TAILS := 3
## Where the finished parcels of this visit go on the table.
const PILE: Array[Vector3] = [Vector3(-0.60, 0.735, 0.20), Vector3(0.52, 0.735, 0.22), Vector3(0.50, 0.905, 0.22)]
## The float runs in the glass tube of the gauge.
const FLOAT_AT := Vector3(-0.07, 0.80, 0.165)
## How much of the tail's length shows in the den, so it doesn't stick out at the back.
const TUCKED := 0.3
const DEN_DOOR := Vector3(0.0, 0.03, 0.10)

var notice: Callable
var panel_host: Node
var _sites: Dictionary[String, Vector2] = {}
var _props: Dictionary[String, MeshInstance3D] = {}
var _float: MeshInstance3D
var _pile: Array[MeshInstance3D] = []
var _skink: Node3D
var _head: MeshInstance3D
var _tail: MeshInstance3D
var _tail_kind := -1
var _legs: Array[MeshInstance3D] = []
var _path := PackedVector2Array()
var _share := 0.0
var _age := 0.0
var _sound := AudioStreamPlayer.new()
var _day := -1
var _dirty := true
var _night := false
var _poll := 0.0
var _watching := false
var _asking := false
var _watch_at := Vector2.INF
var _watch_foot := Vector2.INF
var _watch_day := -1
var _opened := 0
var _landed := 0
var _fled := 0
var _fled_from := 0.0


func _ready() -> void:
	_sound.volume_db = LOUD_DB
	add_child(_sound)
	_props[Play.PARCEL] = _part(self, "ParcelTable", &"pastime_table")
	_props[Play.RIVER] = _part(self, "RiverGauge", &"pastime_gauge")
	_props[Play.SKINK] = _part(self, "SkinkRock", &"pastime_den")
	_float = _part(_props[Play.RIVER], "Float", &"pastime_float")
	for at: Vector3 in PILE:
		var parcel := _part(_props[Play.PARCEL], "Parcel", &"pastime_parcel")
		parcel.position = at
		parcel.rotation.y = at.x * 0.5 + at.y
		parcel.hide()
		_pile.append(parcel)
	_skink = Node3D.new()
	_skink.name = "Skink"
	_skink.scale = Vector3.ONE * float(Play.spec(Play.SKINK).size)
	_props[Play.SKINK].add_child(_skink)
	_part(_skink, "Body", &"pastime_skink_body")
	_head = _part(_skink, "Head", &"pastime_skink_head")
	_head.position = Vector3(0.125, 0.055, 0)
	_tail = _part(_skink, "Tail", &"pastime_skink_tail_0")
	_tail.position = Vector3(-0.125, 0.008, 0)
	for k: int in 2:
		_legs.append(_part(_skink, "Legs%d" % k, StringName("pastime_skink_legs_%d" % k)))
	for mesh: MeshInstance3D in _props.values():
		mesh.hide()
	for changed: Signal in [GameState.world_seed_changed, GameState.terrain_changed,
			GameState.stone_changed, GameState.structures_changed, GameState.second_changed,
			GameState.crops_changed, GameState.pockets_changed, GameState.nails_changed,
			GameState.well_changed, GameState.boulders_changed, GameState.carts_changed]:
		changed.connect(_changed)
	GameState.soil_tilled.connect(_changed.unbind(1))
	GameState.farm_loaded.connect(_loaded)


static func _part(parent: Node3D, title: String, kind: StringName) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = StreetKit.model(kind).mesh()
	parent.add_child(part)
	return part


func _loaded() -> void:
	_watching = false
	_landed = 0
	_fled = 0
	for parcel: MeshInstance3D in _pile:
		parcel.hide()
	_changed()


func _changed() -> void:
	_dirty = true


func _process(delta: float) -> void:
	var day := GameClock.get_day_index()
	_poll -= delta
	if _poll <= 0.0 or day != _day:
		_poll = Play.setting("poll_s")
		if day != _day or _dirty or _night != GameState.forage_night():
			_update_sites(day)
	_age += delta
	if _props[Play.RIVER].visible:
		_float.position = FLOAT_AT + Vector3.UP * (0.07 * sin(_age * 0.9) + 0.03 * sin(_age * 2.3))
		_float.rotation.z = 0.12 * sin(_age * 1.7)
	_watch(day)


func _update_sites(day: int) -> void:
	_dirty = false
	_day = day
	_night = GameState.forage_night()
	var tail := ZoneDepth.draw(ZoneDepth.stream(GameState.world_seed, Play.SKINK, 0, day), 0, TAILS)
	if tail != _tail_kind:
		_tail_kind = tail
		_tail.mesh = StreetKit.model(StringName("pastime_skink_tail_%d" % tail)).mesh()
	for id: String in Play.IDS:
		var at := PastimeSites.place(GameState, id, day)
		var prop := _props[id]
		prop.visible = at.is_finite()
		_sites[id] = at
		if prop.visible:
			prop.position = Vector3(at.x, RoadSurface.ground_m(at, GameState.dug, {}), at.y)
			prop.basis = ClaimPatch.lean(at, Play.setting("footprint_m"))


func target() -> Dictionary:
	if _day != GameClock.get_day_index() or RoverController.input_blocked:
		return {}
	var at := PastimeSites.foot(GameState, GameState.local_player_id)
	for id: String in _sites:
		if id == Play.SKINK and (_asking or _watching):
			continue
		if PastimeSites.near(at, _sites[id]):
			return {"at": _props[id].position + Vector3.UP * (0.5 if id == Play.SKINK else 1.0),
				"verb": Play.spec(id).prompt, "action": &"interact", "pastime": id}
	return {}


func use(id: String) -> void:
	if target().get("pastime") != id:
		return
	if id != Play.SKINK:
		var page := TownWaterPlayUI.open_for(panel_host, id, _can_continue.bind(id, _sites[id]))
		if page != null and id == Play.PARCEL:
			page.finished.connect(_add_parcel)
		return
	_asking = true
	_landed = 0
	_fled = 0
	_watch_at = _sites[id]
	_watch_foot = PastimeSites.foot(GameState, GameState.local_player_id)
	_watch_day = _day
	var day := _watch_day
	var reply: Variant = await FarmCommands.request(&"meet_animal", [Play.WATCH, day])
	if not is_inside_tree():
		return
	_asking = false
	if reply != "":
		notice.call(_reply_text(reply))
	elif day != GameClock.get_day_index():
		notice.call(Play.word("fresh"))
	else:
		_opened = Time.get_ticks_msec()
		_watching = true
		_share = 0.0
		_path = _walk_to(_watch_foot)
		notice.call(Play.spec(Play.SKINK).help)


func _add_parcel() -> void:
	for parcel: MeshInstance3D in _pile:
		if not parcel.visible:
			parcel.show()
			parcel.scale = Vector3.ONE * 0.6
			create_tween().tween_property(parcel, ^"scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			return


func _can_continue(id: String, at: Vector2) -> bool:
	return _sites.get(id) == at and PastimeSites.near(PastimeSites.foot(GameState, GameState.local_player_id), at)


func _watch(day: int) -> void:
	if not _props[Play.SKINK].visible:
		_watching = false
		return
	if _watching:
		var foot := PastimeSites.foot(GameState, GameState.local_player_id)
		if _sites.get(Play.SKINK) != _watch_at or not foot.is_finite() \
				or foot.distance_to(_watch_foot) > Play.setting("still_m") or day != _watch_day:
			_watching = false
			_run_home()
			notice.call(Play.word("fresh") if day != _watch_day else Play.spec(Play.SKINK).miss)
		else:
			_share = (Time.get_ticks_msec() - _opened) / (float(Play.spec(Play.SKINK).seconds) * 1000.0)
			_pose(_covered_share(_share), _share)
			if _share >= 1.0:
				_finish_watch(day)
	elif _landed > 0:
		var rest := (Time.get_ticks_msec() - _landed) / 1000.0
		_greet(rest)
		if rest > float(Play.spec(Play.SKINK).visit_s):
			_landed = 0
			_run_home()
	elif _fled > 0:
		var gone := (Time.get_ticks_msec() - _fled) / 1000.0 / float(Play.spec(Play.SKINK).home_s)
		_pose(lerpf(_fled_from, 0.0, minf(gone, 1.0)), -1.0)
		if gone >= 1.0:
			_fled = 0
	else:
		_peek()


func _run_home() -> void:
	_fled = Time.get_ticks_msec()
	_fled_from = _covered_share(_share)
	_play(&"patter", 1.5)


func _play(id: StringName, pitch: float) -> void:
	_sound.stream = SOUNDS[id]
	_sound.pitch_scale = pitch
	_sound.play()


## Out of the door, then around the rock to a spot beside the player's boots, where the camera can see it.
func _walk_to(foot: Vector2) -> PackedVector2Array:
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x if camera != null else Vector3.RIGHT
	var side := Vector2(right.x, right.z).normalized()
	var gap := float(Play.spec(Play.SKINK).stop_m)
	var stops: Array[Vector2] = []
	for sign_x: float in [1.0, -1.0]:
		# Mostly to one side, and a little toward the camera.
		var spot := foot + side.rotated(sign_x * 0.5) * sign_x * gap
		var there := _props[Play.SKINK].to_local(Vector3(spot.x, _props[Play.SKINK].position.y, spot.y))
		stops.append(Vector2(there.x, there.z))
	# The side that is easier to reach from the door, unless the rock is in the way there.
	stops.sort_custom(func(a: Vector2, b: Vector2) -> bool: return _detour(a) < _detour(b))
	var stop := stops[0]
	var turn := wrapf(stop.angle() - PI / 2.0, -PI, PI)
	var far := maxf(0.85, stop.length())
	var out := PackedVector2Array([Vector2(DEN_DOOR.x, DEN_DOOR.z), Vector2(0, 0.45)])
	for k: int in 9:
		var t := k / 8.0
		out.append(Vector2.from_angle(PI / 2.0 + turn * smoothstep(0.0, 1.0, t)) * lerpf(0.66, far, t))
	return out


static func _detour(stop: Vector2) -> float:
	return absf(wrapf(stop.angle() - PI / 2.0, -PI, PI)) + (9.0 if stop.length() < 0.5 else 0.0)


## The skink crosses its path in short dashes with rests between. Each row is start, end and how far.
static func _covered_share(share: float) -> float:
	var done := 0.0
	for dash: Array in Play.spec(Play.SKINK).dashes:
		if share < dash[0]:
			break
		done = lerpf(done, dash[2], smoothstep(dash[0], dash[1], share))
	return done


## Puts the skink `walked` of the way along its path. A `share` under 0 is a run home.
func _pose(walked: float, share: float) -> void:
	if _path.size() < 2:
		return
	var total := 0.0
	for k: int in _path.size() - 1:
		total += _path[k].distance_to(_path[k + 1])
	var left := walked * total
	var at := _path[0]
	for k: int in _path.size() - 1:
		var step := _path[k].distance_to(_path[k + 1])
		if left <= step or k == _path.size() - 2:
			at = _path[k].move_toward(_path[k + 1], left)
			break
		left -= step
	var old := Vector2(_skink.position.x, _skink.position.z)
	var moved := at - old
	var speed := moved.length() / maxf(get_process_delta_time(), 0.001)
	var is_running := speed > 0.03
	if is_running:
		var heading := atan2(-moved.y, moved.x)
		_skink.rotation.y = lerp_angle(_skink.rotation.y, heading, 1.0 - exp(-16.0 * get_process_delta_time()))
	_skink.position = Vector3(at.x, _ground_under(at), at.y)
	_tail.scale.x = lerpf(TUCKED, 1.0, smoothstep(0.15, 0.7, at.length()))
	var gait := sin(_age * 26.0) if is_running else 0.0
	_legs[0].rotation.y = gait * 0.34
	_legs[1].rotation.y = -gait * 0.34
	_tail.rotation.y = gait * 0.28 if is_running else 0.30 * sin(_age * 1.9)
	_head.rotation = Vector3(0, -gait * 0.12, 0) if is_running else _look_about()
	_skink.rotation.z = 0.0
	if is_running and share >= 0.0 and not _sound.playing:
		_play(&"patter", 1.9)


func _ground_under(at: Vector2) -> float:
	var den := _props[Play.SKINK]
	var spot := den.to_global(Vector3(at.x, 0, at.y))
	var ground := RoadSurface.ground_m(Vector2(spot.x, spot.z), GameState.dug, {})
	return den.to_local(Vector3(spot.x, ground, spot.z)).y + 0.004


## Between dashes it looks one way, then the other, and lifts its chin.
func _look_about() -> Vector3:
	var turn := clampf(sin(_age * 1.5) * 2.4, -1.0, 1.0) * 0.55
	return Vector3(0, turn, 0.16 + 0.07 * sin(_age * 5.0))


## Nobody is waiting: only its nose shows at the door now and then.
func _peek() -> void:
	var out := smoothstep(0.2, 0.7, sin(_age * 0.7))
	_skink.position = Vector3(DEN_DOOR.x, DEN_DOOR.y, lerpf(-0.14, 0.06, out))
	_skink.rotation = Vector3(0, -PI / 2.0, 0)
	_head.rotation = _look_about() * out
	_tail.rotation.y = 0.0
	_tail.scale.x = TUCKED


## It bows twice on its front feet, then looks up at the player and wags.
func _greet(rest: float) -> void:
	var bow := maxf(0.0, sin(rest * 6.5)) if rest > 0.3 and rest < 2.2 else 0.0
	_skink.rotation.z = 0.17 * bow
	var there := _props[Play.SKINK].to_local(Vector3(_watch_foot.x, _props[Play.SKINK].position.y, _watch_foot.y)) - _skink.position
	_skink.rotation.y = lerp_angle(_skink.rotation.y, atan2(-there.z, there.x), 1.0 - exp(-7.0 * get_process_delta_time()))
	_legs[0].rotation.y = 0.0
	_legs[1].rotation.y = 0.0
	_head.rotation = Vector3(0, 0, 0.30) if rest >= 2.2 else Vector3(0, 0, 0.1 + 0.2 * bow)
	_head.rotation.x = 0.28 * sin((rest - 2.2) * 2.4) if rest >= 2.2 else 0.0
	_tail.rotation.y = 0.5 * sin(rest * 11.0)


func _finish_watch(day: int) -> void:
	_watching = false
	_asking = true
	_landed = Time.get_ticks_msec()
	var reply: Variant = await FarmCommands.request(&"meet_animal", [Play.SKINK, day])
	if not is_inside_tree():
		return
	_asking = false
	var words := _reply_text(reply)
	if words in [Play.spec(Play.SKINK).success, Play.spec(Play.SKINK).again]:
		_play(&"chirp", 1.6)
	notice.call(words)


func _reply_text(reply: Variant) -> String:
	if FarmCommands._no_answer.get(&"meet_animal", false) or not reply is String:
		return Play.word("no_reply")
	return reply

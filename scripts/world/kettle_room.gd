class_name KettleRoom
extends Node3D
## The kettle room at the belt hub, a station project (StationProjects). While somebody works the bellows, this
## node plays the fire from the last push: the needle, the five small lamps and the lid.

const PROJECT: String = StationProjects.KETTLE_ROOM
## The middle of its round floor. The room opens toward the camera, and the players stand a step in front of it.
const CLEAR_M: float = 3.2
const MIDDLE := Vector3(10.5, 0.0, 11.5)
const PART_AT := Vector3(0.3, 0.05, 1.9)
const LID_AT := Vector3(0.0, 0.45, 0.0)
const DIAL_LEAN: float = -24.0
## The gauge is this much bigger while somebody works by it [PLACEHOLDER].
const DIAL_BIG: float = 1.9
const DIAL_NEAR := Vector3(0.1, 0.5, 0.7)
const SQUEEZE_S: float = 0.35
const HOP_S: float = 0.8
const PUFFS: int = 4
const GLOW_AT := Vector3(-0.6, 0.13, 0.6)

signal said(text: String)

var heat: float = 0.0
var lamps_lit: int = 0

var _shown: Array = []
var _cups_shown: int = -1
var _held: Dictionary = {}
var _held_ms: int = 0
var _mine: bool = false
var _hop_s: float = 0.0
var _squeeze_s: float = 0.0
var _clock_s: float = 0.0
var _place: Node3D
var _cups: Node3D
var _lid: Node3D
var _bellows: Node3D
var _dial: Node3D
var _needle: Node3D
var _damper: Node3D
var _glow: Node3D
var _lamps: Array[Node3D] = []
var _steam: Array[MeshInstance3D] = []
var _solid: StaticBody3D


func _init() -> void:
	name = "KettleRoom"
	position = MIDDLE
	rotation_degrees.y = 45.0
	# What stands here changes while the hub is open, so the trail is never laid by it.
	set_meta(ZoneTrailsOpen.DAILY_META, true)


func _ready() -> void:
	GameState.gem_pouch_changed.connect(refresh)
	GameState.project_hold_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	GameClock.day_started.connect(_on_day)
	GameClock.guest_time_shown.connect(refresh)
	refresh()


func _on_day(_day: int) -> void:
	refresh()


func refresh() -> void:
	var now: Array = [StationProjects.built(GameState, PROJECT), ProjectPart.state(GameState, PROJECT)]
	if now != _shown:
		_shown = now
		_draw(now[0], now[1])
	_pour(StationProjects.today(GameState, PROJECT).size())
	_take_hold()
	var mine: bool = StationProjects.holds(GameState, GameState.local_player_id, PROJECT)
	if _mine and not mine and StationProjects.dropped_text(GameState, PROJECT) != "":
		said.emit(StationProjects.dropped_text(GameState, PROJECT))
	_mine = mine


func _take_hold() -> void:
	var held: Dictionary = GameState.project_hold
	if held.get("id", "") != PROJECT or not held.has("work"):
		held = {}
	if held == _held:
		return
	var before: Dictionary = _held
	_held = held
	_held_ms = Time.get_ticks_msec()
	if held.is_empty() or held.mate != before.get("mate", ""):
		return  # A hand on the damper, or somebody who left: no push.
	_squeeze_s = SQUEEZE_S
	if not before.is_empty() and is_equal_approx(held.work[0], StationProjects.number(StationProjects.PUMP, "spilled")):
		_hop_s = HOP_S
		if held.by == GameState.local_player_id:
			said.emit(StationProjects.word("pump_spilled"))


func _draw(built: int, part: Array) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_lamps.clear()
	_steam.clear()
	_lid = null
	_dial = null
	_cups = null
	_glow = null
	_cups_shown = -1
	_place = KettleRoomLook.build(built)
	add_child(_place)
	if built > 0:
		add_child(TunnelLook.label("KETTLE ROOM", Vector3(0, 2.5, -2.3)))
		_lid = RoundKit.node(_place.get_node("Kettle"), "Lid", "kettle_room_lid", KettleRoomLook.lid, LID_AT)
		_solid = _walls(built)
		add_child(_solid)
	if built > 1:
		_bellows = _place.get_node("Bellows")
		_dial = RoundKit.node(_place, "Dial", "kettle_room_dial", KettleRoomLook.dial, KettleRoomLook.DIAL, Vector3(DIAL_LEAN, 0, 0))
		_needle = RoundKit.node(_dial, "Needle", "kettle_room_needle", KettleRoomLook.needle, Vector3(0, 0, 0.23))
		_damper = RoundKit.node(_place, "Damper", "kettle_room_damper", KettleRoomLook.damper, KettleRoomLook.STOVE + Vector3(-0.3, 1.3, -0.16))
		for i: int in KettleRoomLook.LAMPS:
			_lamps.append(null)
			_hang(i, built > 2)
		lamps_lit = KettleRoomLook.LAMPS if built > 2 else 0
		heat = 70.0 if built > 2 else 0.0
		for i: int in PUFFS:
			_steam.append(_puff())
	if built > 2:
		_glow = MeshInstance3D.new()
		_glow.name = "Glow"
		_glow.mesh = LampLine._pool_mesh()
		_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glow.position = GLOW_AT
		_place.add_child(_glow)
	if not part.is_empty():
		var lifted: Node3D = ProjectPart.build(PROJECT, part[0], part[1])
		lifted.position = PART_AT
		add_child(lifted)
	set_process(built > 1)


func _hang(i: int, lit: bool) -> void:
	if _lamps[i] != null:
		_lamps[i].queue_free()
	_lamps[i] = KettleRoomLook.lamp(_place, i, lit)


## A cup on the small table for everyone who has been today.
func _pour(cups: int) -> void:
	if cups == _cups_shown or _shown[0] < StationProjects.stages(PROJECT).size():
		return
	_cups_shown = cups
	if _cups != null:
		_cups.queue_free()
	_cups = Node3D.new()
	_cups.name = "Cups"
	_place.add_child(_cups)
	for i: int in cups:
		KettleRoomLook.cup(_cups, i)


func _process(delta: float) -> void:
	_clock_s += delta
	var works: bool = not _held.is_empty()
	if _shown[0] == 2:
		_play_fire(delta)
	_dial.scale = _dial.scale.lerp(Vector3.ONE * (DIAL_BIG if works else 1.0), minf(delta * 9.0, 1.0))
	_dial.position = _dial.position.lerp(KettleRoomLook.DIAL + (DIAL_NEAR if works else Vector3.ZERO), minf(delta * 9.0, 1.0))
	_needle.rotation_degrees.z = lerpf(_needle.rotation_degrees.z, KettleRoomLook.needle_turn(heat), minf(delta * 14.0, 1.0))
	_damper.rotation_degrees.z = lerpf(_damper.rotation_degrees.z, 55.0 if works and _held.mate != "" else 0.0, minf(delta * 8.0, 1.0))
	_squeeze_s = maxf(_squeeze_s - delta, 0.0)
	_bellows.scale.y = 1.0 - 0.5 * sin(PI * _squeeze_s / SQUEEZE_S)
	_hop_s = maxf(_hop_s - delta, 0.0)
	_lid.position = LID_AT + Vector3(0, absf(sin(_hop_s / HOP_S * TAU)) * 0.55 * _hop_s / HOP_S, 0)
	_lid.rotation_degrees.z = sin(_hop_s * 22.0) * 30.0 * _hop_s
	if heat > 50.0 and _hop_s <= 0.0:
		_lid.rotation_degrees.z = sin(_clock_s * 11.0) * 2.5
	if _glow != null:
		_glow.scale = Vector3.ONE * (1.1 + sin(_clock_s * 2.3) * 0.03 + sin(_clock_s * 5.1) * 0.02)
	for i: int in _steam.size():
		var t: float = fposmod(_clock_s * 0.4 + i / float(PUFFS), 1.0)
		var big: float = clampf((heat - 25.0) / 50.0, 0.0, 1.0) * sin(PI * t)
		_steam[i].visible = big > 0.02
		_steam[i].position = KettleRoomLook.STOVE + Vector3(0.55 + sin(t * 5.0 + i) * 0.07, 1.5 + t * 0.95, 0.38)
		_steam[i].scale = Vector3.ONE * maxf(big * (0.55 + t * 0.7), 0.01)


func _play_fire(delta: float) -> void:
	var lit: int = 0
	if _held.is_empty():
		heat = maxf(heat - StationProjects.number(StationProjects.PUMP, "fall_per_s") * 3.0 * delta, 0.0)
	else:
		var fire: Vector2 = StationProjects.fire_at(_held.work, (Time.get_ticks_msec() - _held_ms) / 1000.0, _held.mate != "")
		heat = fire.x
		lit = clampi(int(fire.y / StationProjects.number(StationProjects.PUMP, "good_s") * KettleRoomLook.LAMPS), 0, KettleRoomLook.LAMPS)
	if lit != lamps_lit:
		for i: int in KettleRoomLook.LAMPS:
			if (i < lit) != (i < lamps_lit):
				_hang(i, i < lit)
		lamps_lit = lit


static var _puff_mesh: SphereMesh

func _puff() -> MeshInstance3D:
	if _puff_mesh == null:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1, 1, 1, 0.5)
		_puff_mesh = SphereMesh.new()
		_puff_mesh.radius = 0.2
		_puff_mesh.height = 0.36
		_puff_mesh.radial_segments = 14
		_puff_mesh.rings = 7
		_puff_mesh.material = mat
	var out := MeshInstance3D.new()
	out.name = "Puff"
	out.mesh = _puff_mesh
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visible = false
	_place.add_child(out)
	return out


## Nobody walks through the stove, the wall or the bench.
static func _walls(built: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_mask = 0
	body.input_ray_pickable = false
	var round_shape := CylinderShape3D.new()
	round_shape.radius = 0.66
	round_shape.height = 1.6
	_block(body, round_shape, KettleRoomLook.STOVE + Vector3(0, 0.8, 0), 0.0)
	if built > 1:
		for i: int in 13:
			var turn: float = lerpf(-98.0, 98.0, i / 12.0)
			var seat: bool = turn > 30.0
			var box := BoxShape3D.new()
			box.size = Vector3(0.75, 1.2, 0.9 if seat else 0.25)
			_block(body, box, KettleRoomLook.on_curve(turn, 2.28 if seat else KettleRoomLook.WALL_M, 0.6), -turn)
		var table := CylinderShape3D.new()
		table.radius = 0.42
		table.height = 1.0
		_block(body, table, KettleRoomLook.TABLE + Vector3(0, 0.5, 0), 0.0)
	return body


static func _block(body: StaticBody3D, shape: Shape3D, at: Vector3, turn: float) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = at
	node.rotation_degrees.y = turn
	body.add_child(node)

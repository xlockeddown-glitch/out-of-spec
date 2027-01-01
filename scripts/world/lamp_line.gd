class_name LampLine
extends Node3D
## The lamp line along the wall of the first hall in the ice caves, a station project (StationProjects).
## Its lamps are out each morning until somebody lights them. Nothing of it is solid.

const PROJECT: String = StationProjects.LAMP_LINE
const MIDDLE := Vector3(0.0, 0.0, -2.5)
const PART_AT := Vector3(-3.1, 0.0, 0.95)
## The lamps come on one after another, this far apart [PLACEHOLDER].
const EACH_S: float = 0.35
const POOL_M: float = 4.6
const POOL_TINT := Color(1.0, 0.68, 0.32, 0.5)

signal said(text: String)

var _shown: Array = []
var _lit: int = 0
var _next_s: float = 0.0
var _mine: bool = false
var _lamps: Array[Node3D] = []


func _init() -> void:
	name = "LampLine"
	position = MIDDLE


func _ready() -> void:
	GameState.station_projects_changed.connect(refresh)
	GameState.project_hold_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	GameClock.day_started.connect(_on_day)
	GameClock.guest_time_shown.connect(refresh)
	if _burns():
		_lit = LampLineLook.POSTS.size()
	refresh()
	set_process(_burns() and _lit < LampLineLook.POSTS.size())


static func _burns() -> bool:
	return not StationProjects.today(GameState, PROJECT).is_empty()


func _on_day(_day: int) -> void:
	refresh()


func refresh() -> void:
	var now: Array = [StationProjects.built(GameState, PROJECT), ProjectPart.state(GameState, PROJECT)]
	if not _burns():
		if _lit > 0:
			_lit = 0
			_shown = []
	elif _lit < LampLineLook.POSTS.size():
		set_process(true)
	if now != _shown:
		_shown = now
		_draw(now[0], now[1])
	var mine: bool = StationProjects.holds(GameState, GameState.local_player_id, PROJECT)
	if _mine and not mine and StationProjects.dropped_text(GameState, PROJECT) != "":
		said.emit(StationProjects.dropped_text(GameState, PROJECT))
	_mine = mine


func _draw(built: int, part: Array) -> void:
	_lamps.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	add_child(LampLineLook.build(built))
	if built >= StationProjects.stages(PROJECT).size():
		for i: int in LampLineLook.POSTS.size():
			_lamps.append(null)
			_hang(i, i < _lit)
	if not part.is_empty():
		var lifted: Node3D = ProjectPart.build(PROJECT, part[0], part[1])
		lifted.position = PART_AT
		add_child(lifted)


func _hang(i: int, lit: bool) -> void:
	if _lamps[i] != null:
		_lamps[i].queue_free()
	_lamps[i] = LampLineLook.hung(self, i, lit)
	if lit:
		var pool := MeshInstance3D.new()
		pool.name = "Pool"
		pool.mesh = _pool_mesh()
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.position.y = 0.07 - LampLineLook.HOOK.y
		_lamps[i].add_child(pool)


func _process(delta: float) -> void:
	_next_s -= delta
	if _next_s > 0.0:
		return
	_next_s = EACH_S
	if _lit < _lamps.size():
		_hang(_lit, true)
		_lit += 1
	else:
		_next_s = 0.0
		set_process(false)


static var _pool: PlaneMesh

## Warm light on the floor under a lamp: drawn, so the hall keeps its count of real lights.
static func _pool_mesh() -> PlaneMesh:
	if _pool == null:
		var fade := Gradient.new()
		fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		var round_fade := GradientTexture2D.new()
		round_fade.gradient = fade
		round_fade.fill = GradientTexture2D.FILL_RADIAL
		round_fade.fill_from = Vector2(0.5, 0.5)
		round_fade.fill_to = Vector2(1.0, 0.5)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = POOL_TINT
		mat.albedo_texture = round_fade
		_pool = PlaneMesh.new()
		_pool.size = Vector2(POOL_M, POOL_M)
		_pool.material = mat
	return _pool

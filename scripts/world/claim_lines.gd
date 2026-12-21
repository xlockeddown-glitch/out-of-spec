class_name ClaimLines
extends Node3D
## Roz's claim on the ground for everyone (slice 381): the two lines shot from the rover, a
## ring where they cross, and the stake. Drawn from GameState.claim_state, again only when
## the claim or the ground changes. Lines and ring go once the stake is good; the stake
## stays. Colors and sizes are [PLACEHOLDER].

## Says Roz's verdict on a new stake, on every screen on the farm.
signal stake_judged(text: String)

## The same blue and purple as the claim board's map, lighter to show on the orange ground.
const COLORS: Array[Color] = [Color("#3f9be8"), Color("#b264d6")]
const RING_COLOR := Color("#ffd23f")
const LENGTH_M: float = 45.0
## Good lines and a stake inside the ring are always good enough.
const RING_M: float = ClaimCase.GOOD_M
const RING_STEPS: int = 32
const POP_S: float = 0.35

var _lines: Array[MeshInstance3D] = []
var _ring: MeshInstance3D
var _stake: Node3D
var _plate: Label3D
var _tries: int = 0  # Stakes already told about


func _ready() -> void:
	name = "ClaimLines"
	for color: Color in COLORS:
		_lines.append(_ribbon(color))
	_ring = _ribbon(RING_COLOR)
	_stake = Node3D.new()
	_stake.name = "ClaimStake"
	ClaimPatch.model(_stake, "claim_stake", 0.05, Vector3(0.2, 1.7, 0.2))
	_stake.rotation.y = ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG)
	_plate = ClaimPatch.label(ClaimCase.line("stake_plate"), 24, 0.003)
	_plate.name = "NamePlate"
	_plate.position = Vector3(0.075, 0.7, -0.37)
	_plate.rotation.y = PI
	_stake.add_child(_plate)
	add_child(_stake)
	GameState.claim_changed.connect(_claim_changed)
	GameState.terrain_changed.connect(refresh)
	GameState.farm_loaded.connect(_forget)
	_forget()


func _ribbon(color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	var line := MeshInstance3D.new()
	line.mesh = ImmediateMesh.new()
	line.material_override = material
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.visible = false
	add_child(line)
	return line


## A loaded save or a joined farm brings its stake with it: nothing to announce.
func _forget() -> void:
	_tries = int(GameState.claim_state.tries)
	refresh()


func _claim_changed() -> void:
	refresh()
	var tries: int = int(GameState.claim_state.tries)
	var stake: Dictionary = GameState.claim_state.stake
	if tries > _tries and not stake.is_empty():
		stake_judged.emit(ClaimCase.stake_line(stake))
		_pop()
	_tries = tries


func refresh() -> void:
	var state: Dictionary = GameState.claim_state
	var good: bool = ClaimCase.is_good(state)
	var lines: Array = state.lines
	for i: int in _lines.size():
		_lines[i].visible = not good and i < lines.size()
		if _lines[i].visible:
			var from := Vector2(float(lines[i].from[0]), float(lines[i].from[1]))
			_strip(_lines[i], line_points(from, float(lines[i].bearing)))
	var cross: Vector2 = ClaimCase.crossing(lines)
	_ring.visible = not good and ClaimCase.crosses(cross)
	if _ring.visible:
		_strip(_ring, ring_points(cross), true)
	var stake: Dictionary = state.stake
	_stake.visible = not stake.is_empty()
	if _stake.visible:
		_stake.position = ClaimPatch.ground(Vector2(float(stake.at[0]), float(stake.at[1])))


## A small bounce as the stake goes in; none with reduced effects.
func _pop() -> void:
	if GameSettings.reduced_effects() or not is_inside_tree():
		return
	_stake.scale = Vector3(1.0, 0.6, 1.0)
	create_tween().tween_property(_stake, "scale", Vector3.ONE, POP_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func _inside(at: Vector2) -> bool:
	var edge: float = float(Terrain.HALF_M) - SurveyLine.WIDTH_M
	return absf(at.x) < edge and absf(at.y) < edge


## The points along a line, every SurveyLine.STEP_M for LENGTH_M, stopping at the map's edge.
static func line_points(from: Vector2, bearing: float) -> PackedVector2Array:
	var way: Vector2 = OrePocket.way(bearing)
	var out := PackedVector2Array()
	for step: int in roundi(LENGTH_M / SurveyLine.STEP_M) + 1:
		var at: Vector2 = from + way * SurveyLine.STEP_M * step
		if not _inside(at):
			break
		out.append(at)
	return out


static func ring_points(at: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for step: int in RING_STEPS + 1:
		out.append(at + Vector2.from_angle(TAU * step / RING_STEPS) * RING_M)
	return out


## A ribbon SurveyLine.WIDTH_M wide on the ground through `points`.
static func _strip(line: MeshInstance3D, points: PackedVector2Array, closed: bool = false) -> void:
	var mesh := line.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if points.size() < 2:
		line.visible = false
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in points.size():
		var ahead: Vector2 = points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		if closed:
			ahead = points[(i + 1) % (points.size() - 1)] - points[(i - 1 + points.size() - 1) % (points.size() - 1)]
		var side: Vector2 = ahead.normalized().orthogonal() * SurveyLine.WIDTH_M * 0.5
		for point: Vector2 in [points[i] - side, points[i] + side]:
			mesh.surface_add_vertex(Vector3(point.x, Terrain.height(point, GameState.dug) + SurveyLine.LIFT_M, point.y))
	mesh.surface_end()

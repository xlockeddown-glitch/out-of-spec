class_name SurveyPins
extends Node3D
## Orin's survey on the ground, for everyone (slice 406): a painted cross and a numbered post
## where the map says each pin is, a tripod once it is sighted, the flagged pin where it turned
## out to be with an arrow to it, the mark, the empty holes and the tin. Drawn from
## GameState.survey_state alone, and again only when the survey or the ground changes.
## Nothing here is solid. The tin and the posts are plain boxes until they have models.
## Colors and sizes are [PLACEHOLDER].

const CREAM := Color("#fff1d3")
const ARROW := Color("#2fc7a2")
const ARROW_OUT := Color("#8d7f78")  # a pin left out of the sums
const MARK := Color("#ffd23f")
const FRESH_DIRT := Color("#5c2a18")
const HOLE := Color("#2a1510")
const WOOD := Color("#8a5a33")
const TIN := Color("#7f97a3")
const STICKER := Color("#e8b53a")

const CROSS_ARM_M: float = 1.3
const CROSS_WIDE_M: float = 0.3
const ARROW_WIDE_M: float = 0.24
const ARROW_GAP_M: float = 1.4  # the arrow starts and stops this far from the cross and the pin
const HEAD_M: float = 2.2
const POST_M := Vector3(0.12, 2.0, 0.12)
const PLATE_M := Vector3(0.8, 0.7, 0.08)
const TRIPOD_OFF := Vector2(1.5, 0.6)
const POP_S: float = 0.35
const RING_STEPS: int = 32

var _drawn: String = ""
var _pins_shown: Array[int] = []


## The crosses, and the ground 40 m east of the four that nobody moved. Scatter keeps off them.
static func landmark_footprints() -> Dictionary[String, Rect2]:
	var out: Dictionary[String, Rect2] = {}
	for pin: int in range(1, SurveyCase.CROSSES.size() + 1):
		var cross: Vector2 = SurveyCase.cross_at(pin)
		out["SurveyCross%d" % pin] = LandmarkDressing.footprint(cross, Vector2.ONE * 1.5)
		if pin != SurveyCase.ROZ_PIN:
			out["SurveyPin%d" % pin] = LandmarkDressing.footprint(cross + SurveyCase.SHIFT, Vector2.ONE * 2.0)
	return out


func _ready() -> void:
	name = "SurveyPins"
	GameState.survey_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	GameState.terrain_changed.connect(_draw_again)
	GameState.farm_loaded.connect(_loaded)
	_loaded()


## A loaded save or a joined farm brings its pins with it: they don't pop up.
func _loaded() -> void:
	_pins_shown.clear()
	for row: Dictionary in GameState.survey_state.sights:
		_pins_shown.append(int(row.pin))
	_draw_again()


func _draw_again() -> void:
	_drawn = ""
	refresh()


func refresh() -> void:
	var open: bool = SurveyCase.open(GameState)
	var now: String = var_to_str(GameState.survey_state) if open else "closed"
	if now == _drawn:
		return
	_drawn = now
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	if not open:
		return
	var view: Dictionary = SurveyCase.view(GameState)
	for row: Dictionary in view.pins:
		_cross(row)
		if bool(row.sighted):
			_pin(row)
	for i: int in (view.holes as Array).size():
		_hole("Hole%d" % i, view.holes[i])
	if view.has("mark"):
		if bool(GameState.survey_state.found):
			_tin(view.mark)
		else:
			_mark(view.mark)


static func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, Terrain.height(at, GameState.dug), at.y)


func _piece(node_name: String, at: Vector2) -> Node3D:
	var piece := Node3D.new()
	piece.name = node_name
	piece.position = _ground(at)
	add_child(piece)
	return piece


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color, turn: Vector3 = Vector3.ZERO) -> void:
	parent.add_child(TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(color), turn))


func _cross(row: Dictionary) -> void:
	var at: Vector2 = row.cross
	var arm := Vector2.ONE * CROSS_ARM_M * sqrt(0.5)
	_paint("Cross%d" % row.pin, CREAM, CROSS_WIDE_M, [_way(at - arm, at + arm),
		_way(at + arm * Vector2(-1.0, 1.0), at + arm * Vector2(1.0, -1.0))])
	var post := _piece("Post%d" % row.pin, at + Vector2(0.0, -CROSS_ARM_M - 0.3))
	post.rotation.y = ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG)
	_box(post, POST_M, Vector3(0.0, POST_M.y * 0.5, 0.0), WOOD)
	_box(post, PLATE_M, Vector3(0.0, POST_M.y, 0.0), WOOD)
	var number := ClaimPatch.label(SP811.integer(int(row.pin)), 96, 0.006)
	number.name = "Number"
	number.position = Vector3(0.0, POST_M.y, -PLATE_M.z * 0.5 - 0.02)
	number.rotation.y = PI
	post.add_child(number)
	if bool(row.sighted):
		ClaimPatch.model(_piece("Tripod%d" % row.pin, at + TRIPOD_OFF), "field_survey_tripod", 0.1, Vector3(0.8, 1.6, 0.8))


func _pin(row: Dictionary) -> void:
	var at: Vector2 = row.at
	var pin := _piece("Pin%d" % row.pin, at)
	ClaimPatch.model(pin, "env_survey_stake_flag", 0.1, Vector3(0.3, 1.8, 0.3))
	if int(row.pin) == SurveyCase.ROZ_PIN:
		_dirt("Dirt%d" % row.pin, at, 0.9, FRESH_DIRT, 7)  # there to be noticed before anybody presses a key
	var from: Vector2 = row.cross
	var way: Vector2 = from.direction_to(at)
	var tip: Vector2 = at - way * ARROW_GAP_M
	_paint("Arrow%d" % row.pin, ARROW_OUT if bool(row.left_out) else ARROW, ARROW_WIDE_M, [
		_way(from + way * (CROSS_ARM_M + 0.4), tip),
		_way(tip, tip - way.rotated(deg_to_rad(28.0)) * HEAD_M), _way(tip, tip - way.rotated(deg_to_rad(-28.0)) * HEAD_M)])
	if int(row.pin) not in _pins_shown:
		_pins_shown.append(int(row.pin))
		_pop(pin)


## Where the board says to dig: a ring as wide as a hole reaches, and a small cross in it.
func _mark(at: Vector2) -> void:
	var ring := PackedVector2Array()
	for step: int in RING_STEPS + 1:
		ring.append(at + Vector2.from_angle(TAU * step / RING_STEPS) * SurveyCase.HOLE_M)
	var arm := Vector2(0.7, 0.7)
	_paint("Mark", MARK, ARROW_WIDE_M, [ring, _way(at - arm, at + arm),
		_way(at + arm * Vector2(-1.0, 1.0), at + arm * Vector2(1.0, -1.0))])


func _hole(node_name: String, at: Vector2) -> void:
	_dirt(node_name, at, 1.2, HOLE, 9)


## A flat patch of turned ground with clods round it. The clods stand in fixed places, so
## every player sees the same ones.
func _dirt(node_name: String, at: Vector2, radius: float, color: Color, clods: int) -> void:
	var patch := _piece(node_name, at)
	var half: float = radius * 0.7
	patch.basis = ClaimPatch.lean(at, half)
	patch.add_child(TunnelLook.part(TunnelLook.cylinder(radius, 0.08), Vector3(0.0, 0.05, 0.0), TunnelLook.flat_mat(color)))
	for i: int in clods:
		var out: Vector2 = Vector2.from_angle(TAU * i / clods + 0.4) * radius * (0.95 + 0.14 * (i % 3))
		var big: float = 0.16 + 0.05 * (i % 3)
		_box(patch, Vector3.ONE * big, Vector3(out.x, big * 0.4, out.y), FRESH_DIRT, Vector3(0.0, 31.0 * i, 0.0))


## A plain-box stand-in: a tin with its lid off, the sticker on the lid, and the page.
func _tin(at: Vector2) -> void:
	_hole("TinHole", at)
	var tin := _piece("Tin", at)
	tin.basis = ClaimPatch.lean(at, 0.5)
	_box(tin, Vector3(0.7, 0.4, 0.5), Vector3(0.0, 0.28, 0.0), TIN)
	_box(tin, Vector3(0.74, 0.08, 0.54), Vector3(0.62, 0.16, 0.2), TIN, Vector3(0.0, 24.0, 0.0))
	_box(tin, Vector3(0.24, 0.02, 0.24), Vector3(0.62, 0.21, 0.2), STICKER, Vector3(0.0, 24.0, 0.0))
	_box(tin, Vector3(0.4, 0.02, 0.3), Vector3(0.0, 0.49, 0.0), CREAM, Vector3(0.0, -12.0, 0.0))


## A small bounce as a pin's flag comes up; none with reduced effects.
func _pop(node: Node3D) -> void:
	if GameSettings.reduced_effects() or not is_inside_tree():
		return
	node.scale = Vector3(1.0, 0.5, 1.0)
	node.create_tween().tween_property(node, "scale", Vector3.ONE, POP_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Paint on the ground --------------------------------------------------------

static func _way(from: Vector2, to: Vector2) -> PackedVector2Array:
	var steps: int = maxi(1, ceili(from.distance_to(to) / SurveyLine.STEP_M))
	var out := PackedVector2Array()
	for step: int in steps + 1:
		out.append(from.lerp(to, float(step) / steps))
	return out


## Ribbons `wide` meters across that follow the ground, all in one mesh.
func _paint(node_name: String, color: Color, wide: float, strokes: Array) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	var mesh := ImmediateMesh.new()
	for points: PackedVector2Array in strokes:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i: int in points.size():
			var ahead: Vector2 = points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
			var side: Vector2 = ahead.normalized().orthogonal() * wide * 0.5
			for point: Vector2 in [points[i] - side, points[i] + side]:
				mesh.surface_add_vertex(_ground(point) + Vector3.UP * SurveyLine.LIFT_M)
		mesh.surface_end()
	var line := MeshInstance3D.new()
	line.name = node_name
	line.mesh = mesh
	line.material_override = material
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)

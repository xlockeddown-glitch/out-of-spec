class_name SurveyPins
extends Node3D
## Orin's survey on the ground, for everyone (slice 406): a painted cross and a numbered post
## where the map says each pin is, a tripod once it is sighted, the flagged pin where it turned
## out to be with an arrow to it, the mark, the empty holes and the tin. Drawn from
## GameState.survey_state alone, and again only when the survey or the ground changes.
## Nothing here is solid.
## Colors and sizes are [PLACEHOLDER].

const CREAM := Color("#fff1d3")
const ARROW := Color("#2fc7a2")
const ARROW_OUT := Color("#8d7f78")  # a pin left out of the sums
const MARK := Color("#ffd23f")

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


func _cross(row: Dictionary) -> void:
	var at: Vector2 = row.cross
	var arm := Vector2.ONE * CROSS_ARM_M * sqrt(0.5)
	_paint("Cross%d" % row.pin, CREAM, CROSS_WIDE_M, [_way(at - arm, at + arm),
		_way(at + arm * Vector2(-1.0, 1.0), at + arm * Vector2(1.0, -1.0))])
	var post := _piece("Post%d" % row.pin, at + Vector2(0.0, -CROSS_ARM_M - 0.3))
	post.rotation.y = ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG)
	RoundKit.node(post, "Stake", "orin_post", CampSurveyArt.post)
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
		_dirt("Dirt%d" % row.pin, at, true)  # there to be noticed before anybody presses a key
	var from: Vector2 = row.cross
	var way: Vector2 = from.direction_to(at)
	var tip: Vector2 = at - way * ARROW_GAP_M
	_paint("Arrow%d" % row.pin, ARROW_OUT if bool(row.left_out) else ARROW, ARROW_WIDE_M, [
		_way(from + way * (CROSS_ARM_M + 0.4), tip),
		_way(tip, tip - way.rotated(deg_to_rad(28.0)) * HEAD_M), _way(tip, tip - way.rotated(deg_to_rad(-28.0)) * HEAD_M)], bool(row.left_out))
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
	_dirt(node_name, at, false)


func _dirt(node_name: String, at: Vector2, fresh: bool) -> void:
	var patch := _piece(node_name, at)
	patch.basis = ClaimPatch.lean(at, (0.9 if fresh else 1.2) * 0.7)
	RoundKit.node(patch, "Rim", "orin_soil" if fresh else "orin_hole", CampSurveyArt.soil.bind(fresh))


func _tin(at: Vector2) -> void:
	_hole("TinHole", at)
	var tin := _piece("Tin", at)
	tin.basis = ClaimPatch.lean(at, 0.5)
	RoundKit.node(tin, "OpenTin", "orin_tin", CampSurveyArt.survey_tin)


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


## Paint is local to this stretch of ground and rebuilt after a dig.
func _paint(node_name: String, color: Color, wide: float, strokes: Array[PackedVector2Array], broken: bool = false) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_color = color
	var line := MeshInstance3D.new()
	line.name = node_name
	line.mesh = CampSurveyArt.paint(strokes, wide, broken)
	line.material_override = material
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)

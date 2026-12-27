class_name BigLoud
extends Node3D
## The walking billboard of Ta-Dah. Its place comes only from the shared game clock and the quest
## stage, so host and guests see it alike. No physics body: it never shoves or traps a walker, and
## its legs are long enough to walk under.

## A boast panel has just come off. A hook for a sound.
signal panel_fell(panel: String)

## Its record in data/slam_cards.json.
const CARD_ID: String = "big_loud"
## The clear stretch of the ring road, in town degrees from right toward away. It stays left of 90,
## where the Gantry would hide it and anyone at its feet.
const FROM_DEG: float = 108.0
const TO_DEG: float = 156.0
const STAND_DEG: float = 134.0
const ROAD_AT_M: float = HullabalooTown.ROAD_M.x + 0.02
## How far the standing face turns from the middle of town, toward the camera.
const STAND_TURN_DEG: float = -24.0
## The horn's lip in front of the middle: the 1 m mark is measured from here.
const FACE_M: float = 1.0
## The walker can stand anywhere on the circle, including with one foot on the rim.
const MARK_M: float = 0.9
const STEPS_PER_S: float = 1.2
const FALL_S: float = 0.5
const LIE_S: float = 2.0
## StoryClay works in tenths of a meter: the tall figure is 80 of them.
const UNIT: float = StoryClay.UNIT_M
const LEG_X: Array[float] = [-14.0, 0.0, 14.0]
const LEG_Z: Array[float] = [-3.4, 4.0]
const PANEL_AT: Array[Vector2] = [Vector2(-8.6, 58.5), Vector2(8.6, 58.5), Vector2(-8.6, 49.0), Vector2(8.6, 49.0)]
## Everything that moves by itself, or can be taken off, is a part of the model.
const PARTS: Array[String] = ["leg_0", "leg_1", "leg_2", "leg_3", "leg_4", "leg_5", "face",
	"panel_checked", "panel_measured", "panel_powered", "panel_verdict", "sign"]

## The modelled figure. Without a whole one it is drawn in simple rounded clay.
static var model_path: String = "res://assets/voxels_cute/big_loud.glb"

var _model: Dictionary = {}
var _figure := Node3D.new()
var _face := Node3D.new()
var _legs: Array[Node3D] = []
var _panels: Array[Node3D] = []
var _sign: Node3D
var _marks := Node3D.new()
var _ad: Label3D
var _first := true
var _short: bool = false
var _still: bool = false


## Where it is heading, in degrees round the ring.
static func arc_deg(seconds: float, stage: String) -> float:
	if LoudCase.standing(stage):
		return STAND_DEG
	var phase: float = fposmod(seconds / maxf(LoudCase.num("parade_seconds"), 1.0), 1.0)
	return lerpf(FROM_DEG, TO_DEG, 0.5 - 0.5 * cos(TAU * phase))


## Its middle, in town meters (right, away).
static func spot_at(deg: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(deg)) * ROAD_AT_M


## Which way the face looks, in town degrees.
static func face_deg(deg: float, stage: String) -> float:
	return deg + 180.0 + (STAND_TURN_DEG if LoudCase.standing(stage) else 0.0)


static func _mark(from_face_m: float) -> Vector2:
	var toward := Vector2.from_angle(deg_to_rad(face_deg(STAND_DEG, "lent")))
	return spot_at(STAND_DEG) + toward * (FACE_M + from_face_m)


## The mark for the meter, 1 m in front of the horn.
static func near_mark() -> Vector2:
	return _mark(LoudCase.num("claim_m"))


## The crowd's line.
static func far_mark() -> Vector2:
	return _mark(LoudCase.num("crowd_m"))


static func height_m(stage: String) -> float:
	return LoudCase.num("short_m" if LoudCase.reached(stage, "shrunk") else "tall_m")


func _init() -> void:
	name = "BigLoud"
	_model = TadahArt.parts(model_path, PARTS)
	_figure.name = "Figure"
	_figure.position.y = 0.05  # surface of the ring road
	_face.name = "Face"
	_marks.name = "Marks"
	_marks.top_level = true
	add_child(_marks)
	add_child(_figure)
	_figure.add_child(_face)
	_build_legs()
	_build_body()
	for i: int in LoudCase.PANEL_STAGES.size():
		_build_panel(i)
	_build_sign()


## The slam card shows the same panels a new arrival sees in the street.
static func portrait() -> Node3D:
	var model := BigLoud.new()
	model._still = true
	model.pose(GameState.loud_stage, 0.0)
	model.position = Vector3.ZERO
	model.rotation_degrees.y = 164.0
	return model


func _ready() -> void:
	if _still:
		set_process(false)
		return
	_ad = _words("", Vector3(0.0, 8.5, 0), 38, HullabalooTown.CREAM, self, 0.0)
	_ad.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_ad.outline_size = 9
	_ad.outline_modulate = HullabalooTown.PLUM.darkened(0.55)
	_build_mark(near_mark(), LoudCase.line("mark_near"), LoudCase.num("claim_m"))
	_build_mark(far_mark(), LoudCase.line("mark_far"), LoudCase.num("crowd_m"))
	refresh()


func _process(_delta: float) -> void:
	refresh()


static func shared_seconds() -> float:
	return GameClock.elapsed_days * GameClock.seconds_per_day


## A clock jump or a new arrival takes exactly the same path as a running game.
func refresh() -> void:
	pose(GameState.loud_stage, shared_seconds())


func pose(stage: String, seconds: float) -> void:
	var angle := arc_deg(seconds, stage)
	position = HullabalooTown.spot(spot_at(angle))
	# The figure's front is +Z, which is town degrees 270 before the town's own turn.
	rotation_degrees.y = face_deg(angle, stage) + 90.0 + HullabalooTown.TURN_DEG
	_marks.visible = LoudCase.standing(stage)
	if _ad != null:
		_ad.visible = stage == ""
		if _ad.visible:
			var ad: int = floori(seconds / LoudCase.num("ad_seconds")) % 2
			_ad.text = LoudCase.line("ad_a" if ad == 0 else "ad_b")
	_resize(stage, _first)
	_step(seconds, not LoudCase.standing(stage))
	for i: int in _panels.size():
		var gone: bool = LoudCase.panel_fallen(stage, LoudCase.PANEL_STAGES[i])
		if gone and _panels[i].visible and not _first:
			_drop(i)
		_panels[i].visible = not gone
	_first = false


func _resize(stage: String, at_once: bool) -> void:
	var small: bool = LoudCase.reached(stage, "shrunk")
	if small == _short and not at_once:
		return
	_short = small
	_sign.visible = small
	var size := Vector3.ONE * (height_m(stage) / LoudCase.num("tall_m"))
	if at_once or GameSettings.reduced_effects() or not is_inside_tree():
		_figure.scale = size
	else:
		create_tween().tween_property(_figure, "scale", size, FALL_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _step(seconds: float, walking: bool) -> void:
	var bouncing: bool = walking and not GameSettings.reduced_effects()
	var beat: float = fposmod(seconds * STEPS_PER_S, 1.0) * TAU
	# Telescope the feet over anyone in the way. Only the pose changes, never the
	# route or a walker's physics. Even the little sign can tuck up under its eyes.
	var feet: Array[Vector3] = []
	var hub := get_parent() as HullabalooHub
	if hub != null and hub.walker != null:
		feet.append(_figure.to_local(hub.walker.global_position))
		var friends := hub.get_node_or_null("MoonWalkers") as MoonWalkers
		if friends != null:
			for id: String in CoopSession.players:
				var friend := friends.shown_as(id)
				if friend != null and friend != hub.walker:
					feet.append(_figure.to_local(friend.global_position))
	var lift := 0.0
	for foot: Vector3 in feet:
		var gap := Vector2(maxf(absf(foot.x) - 2.02, 0.0), maxf(absf(foot.z) - FACE_M, 0.0)).length() * _figure.scale.x
		var room := 1.0 - smoothstep(Walker.RADIUS_M, Walker.RADIUS_M + 0.6, gap)
		lift = maxf(lift, room * (foot.y + (Walker.TALL_M * WalkerModel.FIGURE_SCALE + 0.25) / _figure.scale.y))
	var tuck := clampf((lift - 2.8) / 5.2, 0.0, 0.65)
	_face.scale.y = 1.0 - tuck
	_face.position.y = 8.0 * tuck + (absf(sin(beat)) * 0.08 if bouncing else 0.0)
	for i: int in _legs.size():
		var side: float = 1.0 if i in [0, 3, 4] else -1.0
		var step := maxf(0.0, sin(beat) * side) if bouncing else 0.0
		var rise := maxf(step * 0.18, lift)
		var hip := 3.3 + 4.7 * tuck
		_legs[i].position = Vector3(side * cos(beat) * 0.1 if bouncing else 0.0, rise, 0.0)
		_legs[i].scale.y = maxf(0.02, (hip - rise) / 3.3)


func _clay(clay: StoryClay, parent: Node3D) -> void:
	var part := MeshInstance3D.new()
	part.mesh = clay.mesh()
	parent.add_child(part)


func _build_legs() -> void:
	for x: float in LEG_X:
		for z: float in LEG_Z:
			var leg := Node3D.new()
			_figure.add_child(leg)
			_legs.append(leg)
			if not _model.is_empty():
				TadahArt.hang(_model, "leg_%d" % (_legs.size() - 1), leg)
				continue
			var clay := StoryClay.new()
			var knee := Vector3(x * 1.05, 17.0, z * 1.2)
			var ankle := Vector3(x * 1.05, 3.0, z * 1.1)
			clay.tube([Vector3(x, 33.0, z), knee, ankle], [2.6, 1.9, 1.4], HullabalooTown.TEAL)
			clay.ball(knee, Vector3.ONE * 5.0, HullabalooTown.MUSTARD)
			clay.ball(Vector3(ankle.x, 1.6, ankle.z + 0.6), Vector3(7.0, 3.2, 7.6), HullabalooTown.PLUM)
			_clay(clay, leg)


func _build_body() -> void:
	if not _model.is_empty():
		TadahArt.hang(_model, "face", _face)
		return
	var clay := StoryClay.new()
	clay.block(Vector3(0.0, 51.0, 0.0), Vector3(37.0, 41.0, 8.0), HullabalooTown.CREAM)
	clay.tube(_frame(Vector2(0.0, 51.0), Vector2(18.0, 20.0), 6.0), _thick(2.2), HullabalooTown.MAGENTA)
	# Two round lamps on stalks: its eyes, and the top of its 8 m.
	for x: float in [-8.0, 8.0]:
		clay.tube([Vector3(x, 71.0, 0.0), Vector3(x, 74.0, 0.0)], [1.2, 1.2], HullabalooTown.TEAL)
		clay.ball(Vector3(x, 75.5, 0.0), Vector3(9.0, 9.0, 7.0), Color.WHITE)
		clay.ball(Vector3(x * 0.92, 75.0, 3.4), Vector3(3.2, 3.6, 1.6), HullabalooTown.INK)
	for i: int in 7:
		clay.ball(Vector3(-13.5 + i * 4.5, 66.5, 4.6), Vector3.ONE * 2.6,
			HullabalooTown.MUSTARD if i % 2 == 0 else HullabalooTown.ORANGE)
	# The speaker horn it talks through.
	var bell: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(3, 2.6), Vector2(6, 3.6), Vector2(8.5, 6.5)]:
		var loop := PackedVector3Array()
		for i: int in 20:
			var point := Vector2.from_angle(TAU * i / 20.0) * ring.y
			loop.append(Vector3(point.x, 38.0 + point.y * 0.68, ring.x))
		bell.append(loop)
	clay.skin(bell, HullabalooTown.TEAL)
	clay.ball(Vector3(0.0, 38.0, 9.0), Vector3(11.0, 7.4, 1.6), HullabalooTown.INK)
	clay.hoop(Vector3(0.0, 38.0, 8.5), Vector2(13.0, 9.0), 1.5, HullabalooTown.MUSTARD)
	_clay(clay, _face)


## A rounded rectangle, closed on itself.
static func _frame(middle: Vector2, half: Vector2, corner: float) -> Array:
	var out: Array = []
	for quarter: int in 4:
		var turn: float = PI * 0.5 * quarter
		var center: Vector2 = middle + Vector2(signf(cos(turn + PI * 0.25)), signf(sin(turn + PI * 0.25))) * (half - Vector2.ONE * corner)
		for i: int in 5:
			var at: Vector2 = center + Vector2.from_angle(turn + PI * 0.5 * i / 4.0) * corner
			out.append(Vector3(at.x, at.y, 2.6))
	out.append(out[0])
	return out


static func _thick(radius: float) -> Array:
	var out: Array = []
	out.resize(21)
	out.fill(radius)
	return out


func _words(text: String, at: Vector3, font_px: int, color: Color, parent: Node3D, wide_m: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = ScopeTheme.display_font()
	label.font_size = font_px
	label.pixel_size = 0.01
	label.modulate = color
	label.outline_size = 0
	label.position = at
	label.line_spacing = -6.0
	if wide_m > 0.0:
		label.width = wide_m / label.pixel_size
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


## A soft board with painted words, hung at `at` (in clay units) on the face. `part` is its model.
func _board(part: String, at: Vector2, size: Vector2, fill: Color, text: String, font_px: int) -> Node3D:
	var board := Node3D.new()
	board.position = Vector3(at.x, at.y, 5.6) * UNIT
	if _model.is_empty():
		var clay := StoryClay.new()
		clay.block(Vector3.ZERO, Vector3(size.x, size.y, 2.0), fill)
		_clay(clay, board)
	else:
		TadahArt.hang(_model, part, board)
	_words(text, Vector3(0.0, 0.0, 0.14), font_px, HullabalooTown.INK, board, (size.x - 1.6) * UNIT)
	_face.add_child(board)
	return board


func _build_panel(i: int) -> void:
	var fills: Array[Color] = [HullabalooTown.MUSTARD, HullabalooTown.ORANGE, HullabalooTown.GLOW, HullabalooTown.SAGE]
	var board: Node3D = _board("panel_" + LoudCase.PANEL_STAGES[i], PANEL_AT[i], Vector2(16.4, 8.8), fills[i], LoudCase.line("panel_" + LoudCase.PANEL_STAGES[i]), 30)
	if _model.is_empty():
		var clips := StoryClay.new()
		for x: float in [-5.4, 5.4]:
			clips.hoop(Vector3(x, 4.1, 0.6), Vector2(1.8, 2.4), 0.35, HullabalooTown.PLUM, Vector3(0, 0.8, 0))
		_clay(clips, board)
	board.name = "Panel" + LoudCase.PANEL_STAGES[i].capitalize()
	_panels.append(board)


func _build_sign() -> void:
	_sign = _board("sign", Vector2(0.0, 53.0), Vector2(31.0, 15.0), Color.WHITE, LoudCase.line("sign"), 64)
	_sign.name = "NewSign"
	_sign.visible = false


## The panel tips off beside the road with a caption, lies a moment and is gone.
func _drop(i: int) -> void:
	panel_fell.emit(LoudCase.PANEL_STAGES[i])
	if not is_inside_tree():
		return
	var side: float = -1.0 if PANEL_AT[i].x < 0.0 else 1.0
	var falling := Node3D.new()
	add_child(falling)
	falling.top_level = true
	falling.global_transform = _face.global_transform
	var loose := _panels[i].duplicate() as Node3D
	loose.visible = true
	falling.add_child(loose)

	var caption := Node3D.new()
	caption.position = Vector3(side * 2.4, PANEL_AT[i].y * UNIT, 1.1)
	falling.add_child(caption)
	var star := _star_shape()
	caption.add_child(star)
	_words(LoudCase.line("krrang"), Vector3(0.0, 0.0, 0.03), 52, HullabalooTown.MAGENTA.darkened(0.35), caption, 0.0)

	var tween: Tween = falling.create_tween()
	if GameSettings.reduced_effects():
		loose.visible = false
	else:
		tween.set_parallel()
		tween.tween_property(loose, "position", Vector3(side * 2.8, 0.15, 1.4), FALL_S).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(loose, "rotation", Vector3(-PI * 0.5, side * 0.5, 0.0), FALL_S)
		tween.set_parallel(false)
	tween.tween_interval(LIE_S)
	tween.tween_callback(falling.queue_free)


func _star_shape() -> MeshInstance3D:
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	fan.set_normal(Vector3.BACK)
	var points := PackedVector2Array()
	for i: int in 20:
		points.append(Vector2.from_angle(TAU * i / 20.0) * (Vector2(1.5, 0.85) if i % 2 == 0 else Vector2(1.05, 0.55)))
	for i: int in points.size():
		for point: Vector2 in [Vector2.ZERO, points[(i + 1) % points.size()], points[i]]:
			fan.add_vertex(Vector3(point.x, point.y, 0.0))
	var star := MeshInstance3D.new()
	star.mesh = fan.commit()
	star.material_override = HullabalooTown.paint(HullabalooTown.CREAM)
	return star


## A flat ring on the ground with its distance.
func _build_mark(at: Vector2, words: String, meters: float) -> void:
	var mark := Node3D.new()
	mark.position = HullabalooTown.spot(at, 0.065)
	mark.rotation_degrees.y = HullabalooTown.TURN_DEG
	_marks.add_child(mark)
	for ring: Array in [[0.55, 0.02, HullabalooTown.MAGENTA], [0.38, 0.03, HullabalooTown.CREAM]]:
		var disc := CylinderMesh.new()
		disc.top_radius = ring[0]
		disc.bottom_radius = ring[0]
		disc.height = ring[1]
		var part := MeshInstance3D.new()
		part.mesh = disc
		part.material_override = HullabalooTown.paint(ring[2])
		mark.add_child(part)
	var label: Label3D = _words(words % SP811.number(meters, 0), Vector3(0.0, 0.06, 0.0), 40, HullabalooTown.INK, mark, 0.0)
	label.rotation_degrees.x = -90.0

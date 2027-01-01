class_name ZoomLabel
extends Label3D
## A sign over a place or a thing: light letters with a thick dark edge, one size on every screen.
##
## It keeps its size as the camera draws back (LabelZoom; in the dome, SCREEN_EM_PX at any depth)
## and follows the player's text size. Signs in GROUP never cover each other: where two would, the
## one nearer to who the camera follows shows, as with names (NameTag), but a warning always comes
## before a place or a thing (`warns`). One under a control in
## COVER is out too. It fades by the alpha of its two colours, as a name does. Its `visible` stays
## with the verb prompt and the caves, its `transparency` with a camera that needs it out of the way.
## Worked out on each screen, never saved or sent.
## Every number is a [PLACEHOLDER].

const GROUP: StringName = &"place_label"
## Controls that hide the signs behind them (the dome's card).
const COVER: StringName = &"sign_cover"

## The letters' size on a screen 720 lines high, px: capitals 12 px tall, 15 px with their edge.
const SCREEN_EM_PX: float = 16.7
const SCREEN_LINES: float = 720.0
const EDGE: Color = Color("#0B0E13")
## The edge, as a part of the font size, and how much of a place's own colour the letters keep.
const EDGE_PART: float = 0.38
const TINT: float = 0.35
## A sign that shows gives way only to one this much nearer, and signs fade this fast.
const KEEP_M: float = 1.0
## What a line of the font leaves empty over and under its letters, as a part of the font size.
const LOOSE_PART: float = 0.3
const FADE_PER_S: float = 6.0

## Sized by the screen instead of LabelZoom: for the dome, where the camera is close.
var by_screen: bool = false
## A danger or a countdown: no sign of a place or a thing takes its room, however near.
var warns: bool = false
var _base_scale: Vector3 = Vector3.ONE
var _shows: bool = true
## False until its first picture: a sign with no room is never seen to go.
var _seen: bool = false
var _measured: String = ""
var _measured_font: int = 0
var _words: Vector2 = Vector2.ZERO
## The frame each view's signs were last settled in, by the view's id.
static var _settled: Dictionary[int, int] = {}


## The one look of a place sign, for any label.
static func dress(label: Label3D, color: Color) -> void:
	label.modulate = letters(color)
	label.outline_modulate = EDGE
	label.outline_size = roundi(label.font_size * EDGE_PART)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 1
	label.outline_render_priority = 0


## `color` as letters: light enough to read on the dark edge, and still that place's colour.
static func letters(color: Color) -> Color:
	return ScopeTheme.INK.lerp(color, TINT)


func _ready() -> void:
	_base_scale = scale


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		scale = _base_scale
		return
	_fit(camera)
	if is_in_group(GROUP):
		_settle(camera)
		var there: float = 1.0 if _shows else 0.0
		modulate.a = move_toward(modulate.a, there, FADE_PER_S * delta) if _seen else there
		outline_modulate.a = modulate.a
		_seen = true


func _fit(camera: Camera3D) -> void:
	scale = _base_scale * _factor(camera) * GameSettings.text_size()
	scale *= LabelZoom.for_phone(self, camera)


func _factor(camera: Camera3D) -> float:
	if not by_screen:
		return LabelZoom.factor_for(camera, global_position)
	return SCREEN_EM_PX / SCREEN_LINES * view_height_m(camera, global_position) / GameSettings.taller() / (font_size * pixel_size)


## True while this sign gives no way to another (it may still be fading).
func shows() -> bool:
	return _shows


## How many metres high the camera's picture is where `at` is.
static func view_height_m(camera: Camera3D, at: Vector3) -> float:
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return camera.size
	var depth: float = -(camera.global_transform.affine_inverse() * at).z
	return 2.0 * maxf(depth, camera.near) * tan(deg_to_rad(camera.fov) * 0.5)


## Where the sign's words are on the camera's picture, in the units of its viewport.
func box_on(camera: Camera3D) -> Rect2:
	var per_m: float = camera.get_viewport().get_visible_rect().size.y / view_height_m(camera, global_position)
	var by: Vector3 = global_basis.get_scale()
	var size: Vector2 = _words_px() * pixel_size * Vector2(by.x, by.y) * per_m
	return Rect2(camera.unproject_position(global_position) - size * 0.5, size)


## The words as the font sets them, edge and all, without the empty part of the line, px. (A label that faces the camera has a cube for
## its AABB, so that says nothing of its height.)
func _words_px() -> Vector2:
	if text != _measured or font_size != _measured_font:
		_measured = text
		_measured_font = font_size
		var face: Font = font if font != null else ThemeDB.fallback_font
		_words = face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, font_size) + Vector2(outline_size * 0.5, -LOOSE_PART * font_size)
	return _words


## Once a frame for each view: lets the warnings and then the nearest signs show, and puts out
## those they would cover.
static func _settle(camera: Camera3D) -> void:
	var view: Viewport = camera.get_viewport()
	var frame: int = Engine.get_process_frames()
	if _settled.get(view.get_instance_id(), -1) == frame:
		return
	_settled[view.get_instance_id()] = frame
	var picture: Rect2 = view.get_visible_rect()
	var near: Array[Dictionary] = []
	for node: Node in camera.get_tree().get_nodes_in_group(GROUP):
		var sign := node as ZoomLabel
		if sign == null or sign.text == "" or not sign.is_visible_in_tree() or sign.get_viewport() != view or camera.is_position_behind(sign.global_position):
			continue
		sign._fit(camera)
		var box: Rect2 = sign.box_on(camera)
		if picture.intersects(box):
			near.append({"sign": sign, "box": box, "away": _away_m(camera, sign.global_position) - (KEEP_M if sign._shows else 0.0)})
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var warns: bool = (a["sign"] as ZoomLabel).warns
		return a["away"] < b["away"] if warns == (b["sign"] as ZoomLabel).warns else warns)
	var taken: Array[Rect2] = []
	for node: Node in camera.get_tree().get_nodes_in_group(COVER):
		var cover := node as Control
		if cover == null or not cover.is_visible_in_tree():
			continue
		if cover.get_viewport() == view:
			taken.append(cover.get_global_rect())
		elif view.get_parent() is PhoneWorldView and view.get_parent().get_viewport() == cover.get_viewport():
			# The farm hint lives beside the world view, in the same screen units.
			taken.append(Rect2(cover.global_position - (view.get_parent() as PhoneWorldView).global_position, cover.get_global_rect().size))
	for entry: Dictionary in near:
		var box: Rect2 = entry["box"]
		var room: bool = not taken.any(box.intersects)
		(entry["sign"] as ZoomLabel)._shows = room
		if room:
			taken.append(box)


## Metres over the ground from who the camera follows, or from the camera where it follows nobody.
static func _away_m(camera: Camera3D, at: Vector3) -> float:
	var iso := camera as IsoCamera
	var from: Node3D = iso.target if iso != null and is_instance_valid(iso.target) and iso.target.is_inside_tree() else camera
	var way: Vector3 = at - from.global_position
	return Vector2(way.x, way.z).length()

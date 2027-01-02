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
## And one that shows may reach this far over an edge, a control or a person before it goes,
## px, so that a walk cycle or a drifting camera doesn't blink it.
const KEEP_PX: float = 4.0
## What a line of the font leaves empty over and under its letters, as a part of the font size.
const LOOSE_PART: float = 0.3
const FADE_PER_S: float = 6.0

## Sized by the screen instead of LabelZoom: for the dome, where the camera is close.
var by_screen: bool = false
## A danger or a countdown: no sign of a place or a thing takes its room, however near.
var warns: bool = false
## QuestGuide place id when this sign marks a destination; the active quest step never gives way.
var place_id: String = ""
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


## The place id of the current quest step or errand, or "".
static func active_quest_place(tree: SceneTree) -> String:
	if QuestGuide.on_errand() and GameState.tractor_job <= GameState.TRACTOR_JOB_PICK_UP:
		return GameState.TRACTOR_ERRAND_SITE
	var guide := tree.get_first_node_in_group(QuestGuide.GROUP) as QuestGuide
	return guide._place if guide != null else ""


## True when this sign belongs to the current quest step.
func is_quest_step(quest_place: String) -> bool:
	return place_id != "" and place_id == quest_place


## The unobstructed world area in `view` units: beside an open phone, or the whole view.
static func _view_rect(view: Viewport) -> Rect2:
	var world_view := view.get_parent() as PhoneWorldView
	if world_view != null:
		var clear: Rect2 = world_view.clear_rect()
		if clear.has_area():
			return clear
	return view.get_visible_rect()


## Screen-space rectangle covering a visible person's name tag and body below it.
static func _person_box(tag: NameTag, camera: Camera3D) -> Rect2:
	var head: Vector2 = camera.unproject_position(tag.global_position)
	var per_m: float = camera.get_viewport().get_visible_rect().size.y / view_height_m(camera, tag.global_position)
	var feet_world: Vector3 = tag.global_position - Vector3.UP * 1.8
	var feet: Vector2 = head + Vector2(0.0, 1.8 * per_m) if camera.is_position_behind(feet_world) else camera.unproject_position(feet_world)
	var face: Font = tag.font if tag.font != null else ThemeDB.fallback_font
	var words_px: Vector2 = face.get_multiline_string_size(tag.text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, tag.font_size)
	var by: Vector3 = tag.global_basis.get_scale()
	var tag_size: Vector2 = words_px * tag.pixel_size * Vector2(by.x, by.y) * per_m
	var tag_rect := Rect2(head - tag_size * 0.5, tag_size)
	var body_half_w: float = 0.55 * per_m
	var body_top: float = minf(head.y, feet.y)
	var body_bottom: float = maxf(head.y, feet.y)
	var body_rect := Rect2(
		Vector2(minf(head.x, feet.x) - body_half_w, body_top),
		Vector2(absf(feet.x - head.x) + body_half_w * 2.0, body_bottom - body_top))
	return tag_rect.merge(body_rect)


## Once a frame for each view: lets warnings, the current quest step, and then the nearest
## unclipped signs show, and puts out those covered by HUD controls, people or higher-priority signs.
static func _settle(camera: Camera3D) -> void:
	var view: Viewport = camera.get_viewport()
	var frame: int = Engine.get_process_frames()
	if _settled.get(view.get_instance_id(), -1) == frame:
		return
	_settled[view.get_instance_id()] = frame
	var picture: Rect2 = _view_rect(view)
	var quest_place: String = active_quest_place(camera.get_tree())
	var near: Array[Dictionary] = []
	for node: Node in camera.get_tree().get_nodes_in_group(GROUP):
		var sign := node as ZoomLabel
		if sign == null or sign.get_viewport() != view:
			continue
		var was_showing: bool = sign._shows
		sign._shows = false
		if sign.text == "" or not sign.is_visible_in_tree() or camera.is_position_behind(sign.global_position):
			continue
		sign._fit(camera)
		var box: Rect2 = sign.box_on(camera)
		var quest: bool = sign.is_quest_step(quest_place)
		var held: Rect2 = box.grow(-KEEP_PX) if was_showing else box
		var fits: bool = picture.intersects(box) if (quest or sign.warns) else picture.encloses(held)
		if fits:
			near.append({"sign": sign, "box": box, "held": held, "quest": quest, "away": _away_m(camera, sign.global_position) - (KEEP_M if was_showing else 0.0)})
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_warn: bool = (a["sign"] as ZoomLabel).warns
		var b_warn: bool = (b["sign"] as ZoomLabel).warns
		if a_warn != b_warn:
			return a_warn
		var a_quest: bool = bool(a["quest"])
		var b_quest: bool = bool(b["quest"])
		if a_quest != b_quest:
			return a_quest
		return float(a["away"]) < float(b["away"]))
	var covers: Array[Rect2] = []
	for node: Node in camera.get_tree().get_nodes_in_group(COVER):
		var cover := node as Control
		if cover == null or not cover.is_visible_in_tree():
			continue
		if cover.get_viewport() == view:
			covers.append(cover.get_global_rect())
		elif view.get_parent() is PhoneWorldView and view.get_parent().get_viewport() == cover.get_viewport():
			# The farm hint and toolbar live beside the world view, in the same screen units.
			covers.append(Rect2(cover.global_position - (view.get_parent() as PhoneWorldView).global_position, cover.get_global_rect().size))
	var people: Array[Rect2] = []
	for node: Node in camera.get_tree().get_nodes_in_group(NameTag.GROUP):
		var tag := node as NameTag
		if tag == null or tag.text == "" or not tag._shows or not tag.is_visible_in_tree() or tag.get_viewport() != view or camera.is_position_behind(tag.global_position):
			continue
		people.append(_person_box(tag, camera))
	var taken: Array[Rect2] = []
	for entry: Dictionary in near:
		var sign := entry["sign"] as ZoomLabel
		var box: Rect2 = entry["box"]
		var held: Rect2 = entry["held"]
		var quest: bool = bool(entry["quest"])
		var room: bool
		if quest:
			# The current quest step's sign never gives way to other signs, people or bars.
			room = true
		elif sign.warns:
			room = not covers.any(held.intersects) and not taken.any(box.intersects)
		else:
			room = not covers.any(held.intersects) and not people.any(held.intersects) and not taken.any(box.intersects)
		sign._shows = room
		if room:
			taken.append(box)


## Metres over the ground from who the camera follows, or from the camera where it follows nobody.
static func _away_m(camera: Camera3D, at: Vector3) -> float:
	var iso := camera as IsoCamera
	var from: Node3D = iso.target if iso != null and is_instance_valid(iso.target) and iso.target.is_inside_tree() else camera
	var way: Vector3 = at - from.global_position
	return Vector2(way.x, way.z).length()

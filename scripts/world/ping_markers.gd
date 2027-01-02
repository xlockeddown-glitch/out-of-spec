class_name PingMarkers
extends Node3D
## Draws the co-op signals (CoopPing) in a scene that shows the other players: Here as a
## ring and a pointer on the farm's ground, Help, Wait and a wave over the player who made
## it. Each has the player's suit color and name. One that is out of view gets an arrow at
## the edge of the view (not a wave). It also reads the signals' own actions: middle mouse
## for Here under the pointer, and the actions menu's rows, where Here is in front of the
## player. A panel under the pointer keeps the mouse, as this sits in the world's viewport.
##
## A marker only ever says who and where, never what is there.

## From the actions menu, Here is this far in front of the player [PLACEHOLDER].
const AHEAD_M: float = 4.0
## Over the feet of someone on foot, and over a rover's middle [PLACEHOLDER].
const HEAD_M: float = 2.6
const ROVER_M: float = 3.4
## Players in one rover stack this far apart [PLACEHOLDER].
const STACK_M: float = 2.4
## A wave with an answer moves this far aside, clear of the face that answers [PLACEHOLDER].
const ASIDE_M: float = 1.3
## [PLACEHOLDER] How far the pointer bobs, how often, and how far the hand swings.
const BOB_M: float = 0.25
const BOB_HZ: float = 1.0
const SWING_RAD: float = 0.45
## The light edge around a sign's tiles, both sides together [PLACEHOLDER].
const EDGE_M: float = 0.14
## The arrow stays this far inside the view, px: left and top, then right and bottom, where
## the hint line is [PLACEHOLDER].
const EDGE_NEAR := Vector2(70, 90)
const EDGE_FAR := Vector2(70, 130)
const ARROW_PX: float = 26.0
## The way from the camera to the ground is felt out in steps this long.
const RAY_STEP_M: float = 0.25
const RAY_MAX_M: float = 200.0

## What this scene is, as GameState.player_places has it.
var place: String = ""
var depth: int = 0
var camera: Camera3D
## (player_id: String) -> Node3D this scene shows them as, or null.
var node_of: Callable

## Player -> its Mark, made anew for each signal.
var _shown: Dictionary = {}
var _overlay: CanvasLayer


class Mark extends Node3D:
	var made: int = 0
	var kind: String = ""
	## The side an answered wave stands on, seen from the camera: 1 right, -1 left.
	var side: float = 0.0
	var label := Label3D.new()
	## What moves: the pointer or the hand.
	var moving := Node3D.new()
	var materials: Array[StandardMaterial3D] = []
	var arrow := Node2D.new()
	var arrow_head := Polygon2D.new()
	var arrow_label := Label.new()


static func make(with_place: String, with_depth: int, with_camera: Camera3D, with_node_of: Callable) -> PingMarkers:
	var markers := PingMarkers.new()
	markers.name = "PingMarkers"
	markers.place = with_place
	markers.depth = with_depth
	markers.camera = with_camera
	markers.node_of = with_node_of
	return markers


func _ready() -> void:
	top_level = true
	add_to_group(&"player_finder")  # LevelUps
	_overlay = CanvasLayer.new()
	add_child(_overlay)


func _unhandled_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	for action: StringName in CoopPing.ACTIONS:
		if (CoopPing.together() or CoopPing.ACTIONS[action] == CoopPing.WAVE) and event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			if not QuestsUI.other_panel_open(get_tree()):
				_signal(CoopPing.ACTIONS[action], event as InputEventMouse)
			return


## `mouse` is null for a row of the actions menu.
func _signal(kind: String, mouse: InputEventMouse) -> void:
	if kind != CoopPing.HERE:
		CoopPing.ping(kind)
		return
	if place != ZonePresence.FARM:
		return
	var at: Vector2 = ground_at(mouse.position) if mouse != null else spot_ahead()
	if at.is_finite():
		CoopPing.ping(kind, at)


## The farm's ground under a point of the view, or not finite off the land.
func ground_at(screen: Vector2) -> Vector2:
	var from: Vector3 = camera.project_ray_origin(screen)
	var way: Vector3 = camera.project_ray_normal(screen)
	var gone_m: float = 0.0
	while gone_m <= RAY_MAX_M:
		var at: Vector3 = from + way * gone_m
		if at.y <= Terrain.height(Vector2(at.x, at.z), GameState.dug):
			# Half a step back is nearer than the first step under the ground.
			at -= way * RAY_STEP_M * 0.5
			return Vector2(at.x, at.z) if maxf(absf(at.x), absf(at.z)) <= Terrain.HALF_M else Vector2.INF
		gone_m += RAY_STEP_M
	return Vector2.INF


## The spot in front of this screen's player, on foot or in a rover, held to the land.
func spot_ahead() -> Vector2:
	var node: Node3D = _node(GameState.local_player_id)
	if node == null:
		return Vector2.INF
	var ahead: Vector3 = -node.global_transform.basis.z
	var at := Vector2(node.global_position.x, node.global_position.z) + Vector2(ahead.x, ahead.z).normalized() * AHEAD_M
	return at.clampf(-Terrain.HALF_M, Terrain.HALF_M)


func _node(player_id: String) -> Node3D:
	var found: Variant = node_of.call(player_id) if node_of.is_valid() else null
	return found as Node3D if is_instance_valid(found) else null


func _process(_delta: float) -> void:
	if CoopPing.marks.is_empty() and _shown.is_empty():
		return
	show_marks(Time.get_ticks_msec(), GameSettings.reduced_effects())


## Everything CoopPing has for this place, as it looks at `now`.
func show_marks(now: int, still: bool) -> void:
	for player_id: String in _shown.keys():
		if not _is_here(CoopPing.marks.get(player_id, {})):
			_drop(player_id)
	var over: Dictionary = {}
	for player_id: String in CoopPing.marks:
		var mark: Dictionary = CoopPing.marks[player_id]
		if not _is_here(mark):
			continue
		var at: Vector3 = _spot(player_id, mark, over)
		var shown: Mark = _shown.get(player_id)
		if shown == null or shown.made != int(mark["made"]) or shown.kind != mark["kind"]:
			_drop(player_id)
			shown = _build(player_id, mark)
			_shown[player_id] = shown
		# Someone this scene no longer shows (they went indoors) takes their signal along.
		shown.visible = at.is_finite()
		shown.arrow.visible = false
		if not at.is_finite():
			continue
		shown.global_position = at
		_look(shown, CoopPing.strength(mark, now), 0.0 if still else (now - shown.made) / 1000.0)
		if shown.kind == CoopPing.WAVE:
			# Give the greeting and its face room while the hand is up.
			var answer: String = mark.get("answer", "")
			shown.label.visible = not CoopPing.answering(answer)
			if answer != "" and camera != null:
				if shown.side == 0.0:
					shown.side = _side_away(answer, at)
				shown.global_position += camera.global_basis.x * ASIDE_M * shown.side
		else:
			_point(shown, at)


## The side of `at` away from the person who answers. In line with them it is the right:
## they face the player, so their raised hand is on the left.
func _side_away(answer: String, at: Vector3) -> float:
	var pose: Dictionary = GameState.npc_pose(answer)
	if pose.is_empty():
		return 1.0
	var way := Vector3(pose.at.x - at.x, 0.0, pose.at.y - at.z)
	return -1.0 if way.dot(camera.global_basis.x) > 0.3 else 1.0


func _is_here(mark: Dictionary) -> bool:
	return not mark.is_empty() and mark["place"] == place and mark["depth"] == depth


## Where a signal stands. `over`: node -> how many already stand over it.
func _spot(player_id: String, mark: Dictionary, over: Dictionary) -> Vector3:
	if mark["kind"] == CoopPing.HERE:
		var flat := Vector2(mark["x"], mark["z"])
		return Vector3(flat.x, Terrain.height(flat, GameState.dug), flat.y)
	var node: Node3D = _node(player_id)
	if node == null:
		return Vector3.INF
	var stack: int = over.get(node, 0)
	over[node] = stack + 1
	return node.global_position + Vector3.UP * ((ROVER_M if node is RoverController else HEAD_M) + stack * STACK_M)


## Its strength, and its motion at `age_s` (0 with reduced effects: it holds still).
func _look(shown: Mark, strength: float, age_s: float) -> void:
	var turn: float = sin(age_s * TAU * BOB_HZ)
	if shown.kind == CoopPing.HERE:
		shown.moving.position.y = BOB_M * turn
	elif shown.kind == CoopPing.WAVE:
		shown.moving.rotation.z = SWING_RAD * turn
	for material: StandardMaterial3D in shown.materials:
		material.albedo_color.a = strength
	shown.label.modulate.a = strength
	shown.label.outline_modulate.a = strength
	shown.arrow.modulate.a = strength


## The arrow at the edge of the view, for a signal outside it.
func _point(shown: Mark, at: Vector3) -> void:
	var view: Rect2 = view_rect()
	var screen: Vector2 = camera.unproject_position(at)
	var middle: Vector2 = view.get_center()
	if camera.is_position_behind(at) and camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		# Behind it, only the side is right.
		var side: Vector3 = camera.global_transform.affine_inverse() * at
		screen = middle + Vector2(side.x, -side.y).normalized() * view.size.length()
	elif view.has_point(screen):
		return
	var edge: Vector2 = edge_point(view, screen)
	shown.arrow.visible = true
	shown.arrow.position = edge
	shown.arrow_head.rotation = (screen - middle).angle()
	# The words sit on the inner side of the arrow.
	var size: Vector2 = shown.arrow_label.get_combined_minimum_size()
	var inward: Vector2 = (middle - screen).normalized()
	shown.arrow_label.position = inward * (ARROW_PX + 8.0) + (inward * 0.5 - Vector2.ONE * 0.5) * size


## The part of the view the phone does not cover.
func view_rect() -> Rect2:
	var view := get_viewport().get_parent() as PhoneWorldView
	return view.clear_rect() if view != null else get_viewport().get_visible_rect()


## Where the way from the middle of `view` to `to` meets the edge kept for arrows.
static func edge_point(view: Rect2, to: Vector2) -> Vector2:
	var inner := Rect2(view.position + EDGE_NEAR, view.size - EDGE_NEAR - EDGE_FAR)
	var middle: Vector2 = view.get_center()
	var way: Vector2 = to - middle
	var share: float = 1.0
	for axis: int in 2:
		if way[axis] > 0.0:
			share = minf(share, (inner.end[axis] - middle[axis]) / way[axis])
		elif way[axis] < 0.0:
			share = minf(share, (inner.position[axis] - middle[axis]) / way[axis])
	return middle + way * maxf(share, 0.0)


func _drop(player_id: String) -> void:
	if _shown.has(player_id):
		_shown[player_id].arrow.queue_free()
		_shown[player_id].queue_free()
		_shown.erase(player_id)


func _build(player_id: String, mark: Dictionary) -> Mark:
	var shown := Mark.new()
	shown.made = mark["made"]
	shown.kind = mark["kind"]
	var color: Color = WalkerModel.suit_for(player_id, CoopSession.players)
	var words: String = CoopPing.text(shown.kind, CoopUI.player_name(player_id))
	add_child(shown)
	shown.add_child(shown.moving)
	var label_m: float = 1.8
	match shown.kind:
		CoopPing.HERE:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.75
			ring.outer_radius = 1.0
			_part(shown, shown, ring, Vector3(0.0, 0.12, 0.0), color)
			var rim := TorusMesh.new()
			rim.inner_radius = 1.0
			rim.outer_radius = 1.12
			_part(shown, shown, rim, Vector3(0.0, 0.1, 0.0), ScopeTheme.INK)
			var tip := CylinderMesh.new()
			tip.top_radius = 0.5
			tip.bottom_radius = 0.0
			tip.height = 1.0
			_part(shown, shown.moving, tip, Vector3(0.0, 1.3, 0.0), color)
			label_m = 2.7
		CoopPing.HELP:
			_tile(shown, Vector2(0.34, 0.8), Vector2(0.0, 1.0), color)
			_tile(shown, Vector2(0.34, 0.3), Vector2(0.0, 0.17), color)
		CoopPing.WAIT:
			for x: float in [-0.3, 0.3]:
				_tile(shown, Vector2(0.3, 1.0), Vector2(x, 0.55), color)
		CoopPing.WAVE:
			_tile(shown, Vector2(0.72, 0.56), Vector2(0.0, 0.36), color)
			for finger: int in 4:
				_tile(shown, Vector2(0.13, 0.5), Vector2(-0.295 + finger * 0.197, 0.85), color)
			_tile(shown, Vector2(0.34, 0.17), Vector2(0.5, 0.36), color)
	if shown.kind != CoopPing.HERE and camera != null:
		# Flat shapes: they face the camera, which never turns.
		shown.rotation.y = camera.global_rotation.y
	shown.label.text = words
	shown.label.pixel_size = WatchBoard.FARM_PIXEL
	shown.label.font_size = 36
	shown.label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shown.label.no_depth_test = true
	shown.label.render_priority = 1
	shown.label.outline_render_priority = 0
	shown.label.outline_size = 10
	shown.label.modulate = ScopeTheme.INK
	shown.label.outline_modulate = Color(0, 0, 0, 1)
	shown.label.position.y = label_m
	shown.add_child(shown.label)
	_build_arrow(shown, color, words)
	return shown


func _build_arrow(shown: Mark, color: Color, words: String) -> void:
	shown.arrow.visible = false
	_overlay.add_child(shown.arrow)
	shown.arrow.add_child(shown.arrow_head)
	var rim := Polygon2D.new()
	rim.polygon = PackedVector2Array([Vector2(ARROW_PX, 0), Vector2(-ARROW_PX, -ARROW_PX), Vector2(-ARROW_PX, ARROW_PX)])
	rim.color = ScopeTheme.INK
	shown.arrow_head.add_child(rim)
	var fill := Polygon2D.new()
	fill.polygon = PackedVector2Array([Vector2(ARROW_PX - 9.0, 0), Vector2(5.0 - ARROW_PX, 8.0 - ARROW_PX), Vector2(5.0 - ARROW_PX, ARROW_PX - 8.0)])
	fill.color = color
	shown.arrow_head.add_child(fill)
	shown.arrow_label.text = words
	shown.arrow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown.arrow_label.add_theme_font_size_override(&"font_size", 24)
	shown.arrow_label.add_theme_color_override(&"font_color", ScopeTheme.INK)
	shown.arrow_label.add_theme_color_override(&"font_outline_color", ScopeTheme.SHADOW)
	shown.arrow_label.add_theme_constant_override(&"outline_size", 8)
	shown.arrow.add_child(shown.arrow_label)


## A flat tile of a sign over a player, in the player's color on a light edge.
func _tile(shown: Mark, size: Vector2, at: Vector2, color: Color) -> void:
	for edge: bool in [true, false]:
		var box := BoxMesh.new()
		box.size = Vector3(size.x, size.y, 0.05) + (Vector3(EDGE_M, EDGE_M, 0.0) if edge else Vector3.ZERO)
		_part(shown, shown.moving, box, Vector3(at.x, at.y, -0.06 if edge else 0.0), ScopeTheme.INK if edge else color)
		# The light edge is drawn first, so it never covers a tile beside it.
		shown.materials[-1].render_priority = -1 if edge else 0


func _part(shown: Mark, parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	shown.materials.append(material)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = at
	parent.add_child(part)

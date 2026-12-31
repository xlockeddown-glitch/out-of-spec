class_name PimChalk
extends Node3D

const Q := preload("res://scripts/quest/pim_map_quest.gd")
const BOARD := 4
var _pick := ""

static func board_at() -> Vector3:
	var at: Array = Q.tune().board_m
	return Vector3(at[0], 0, at[1])

static func near(at: Vector3) -> Dictionary:
	var row: Dictionary = GameState.side_state[Q.ID]
	if row.stage == "":
		return {}
	at.y = 0
	if row.stage == "named" and at.distance_to(board_at()) <= Q.tune().reach_m:
		return {"kind": "chalk", "id": BOARD}
	for i: int in 4:
		if at.distance_to(Q.stop(i)) <= Q.tune().reach_m:
			return {"kind": "chalk", "id": i}
	return {}

func _ready() -> void:
	GameState.side_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	if row.stage == "":
		return
	if not get_child_count():
		for i: int in 4:
			var mark := _paint(self, i, "", Vector2i(230, 200), 0.011)
			mark.position = Q.stop(i) + Vector3.UP * 0.04
			mark.render_priority = 2
			mark.rotation_degrees = Vector3(-90, 45, 0)
	if row.stage == "named" and _pick != row.pick:
		_pick = row.pick
		var board := Node3D.new()
		board.position = board_at()
		board.rotation_degrees.y = 45
		add_child(board)
		FarCampArt.board(board, false)
		var sheet := _paint(board, BOARD, _pick, Vector2i(580, 300), 0.003)
		sheet.position = Vector3(0, 1.1, 0.14)

func _paint(parent: Node3D, i: int, pick: String, pixels: Vector2i, unit: float) -> Sprite3D:
	var view := SubViewport.new()
	view.size = pixels
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(view)
	view.add_child(Drawing.new(i, pick))
	var sprite := Sprite3D.new()
	sprite.texture = view.get_texture()
	sprite.pixel_size = unit
	sprite.shaded = false
	parent.add_child(sprite)
	return sprite

class Drawing extends Control:
	const HAND := preload("res://assets/fonts/patrickhand/PatrickHand-Regular.ttf")
	const INK := Color("#30334b")
	const SUN := Color("#ffce75")
	const PAPER := Color("#fff0ce")
	const COLORS := [SUN, Color("#ff9875"), Color("#83e2dd"), Color8(255, 182, 204)]
	var mark: int
	var note: String

	func _init(i: int, pick: String) -> void:
		mark = i
		note = pick

	func _draw() -> void:
		if mark != BOARD:
			_icon(mark, Vector2(115, 80), 1.05)
			draw_string_outline(HAND, Vector2(0, 187), Q.tune().marks[mark], HORIZONTAL_ALIGNMENT_CENTER, 230, 60, 12, INK)
			draw_string(HAND, Vector2(0, 187), Q.tune().marks[mark], HORIZONTAL_ALIGNMENT_CENTER, 230, 60, PAPER)
			return
		draw_style_box(ScopeTheme.box(PAPER, SUN, 6, 22), Rect2(0, 0, 580, 300))
		var points := [Vector2(64, 151), Vector2(183, 68), Vector2(367, 82), Vector2(499, 168)]
		for i: int in 3:
			draw_dashed_line(points[i], points[i + 1], INK, 6, 13)
		for i: int in 4:
			_icon(i, points[i], 0.69)
			draw_string(HAND, points[i] + Vector2(-72, 72), Q.tune().marks[i], HORIZONTAL_ALIGNMENT_CENTER, 144, 39, INK)
		draw_line(Vector2(366, 164), Vector2(325, 232), INK, 4)
		draw_colored_polygon([Vector2(369, 159), Vector2(353, 168), Vector2(366, 177)], INK)
		if note == "magnet":
			draw_arc(Vector2(322, 245), 29, 0, PI, 32, Color.FIREBRICK, 15, true)
			for x: int in [293, 351]:
				draw_line(Vector2(x, 248), Vector2(x, 216), Color.FIREBRICK, 15)
				draw_line(Vector2(x, 224), Vector2(x, 210), INK, 15)
		else:
			draw_string(HAND, Vector2(0, 277), Q.line(note), HORIZONTAL_ALIGNMENT_CENTER, 580, 41, INK)

	func _icon(i: int, center: Vector2, factor: float) -> void:
		draw_set_transform(center, [-0.07, 0.1, -0.08, 0.08][i], Vector2.ONE * factor)
		draw_circle(Vector2.ZERO, 61, INK, true, -1, true)
		draw_circle(Vector2.ZERO, 55, COLORS[i], false, 5, true)
		var color: Color = COLORS[i]
		match i:
			0:
				draw_style_box(ScopeTheme.box(color, INK, 2, 12), Rect2(-26, -38, 52, 76))
				draw_circle(Vector2(13, 5), 5, INK)
			1:
				draw_style_box(ScopeTheme.box(color, color, 0, 10), Rect2(-26, -36, 31, 62))
				draw_style_box(ScopeTheme.box(color, color, 0, 11), Rect2(-26, 7, 62, 25))
				draw_line(Vector2(-30, -25), Vector2(9, -25), PAPER, 7)
			2:
				draw_circle(Vector2(-10, 5), 27, color, true, -1, true)
				draw_colored_polygon([Vector2(-9, 31), Vector2(30, 11), Vector2(42, -13), Vector2(28, -7), Vector2(16, -17), Vector2(21, 5), Vector2(-9, 3)], color)
				draw_circle(Vector2(-22, 2), 5, INK)
				draw_arc(Vector2(-25, 8), 11, 0.3, 2.3, 12, INK, 3, true)
				for x: int in [-18, -4]:
					draw_circle(Vector2(x, -32), 5, PAPER)
			3:
				draw_arc(Vector2.ZERO, 31, 0, PI, 32, color, 14, true)
				for x: int in [-19, 0, 19]:
					draw_circle(Vector2(x, -11), 13, PAPER)
				draw_line(Vector2(-40, 0), Vector2(40, 0), color, 8)
		draw_set_transform(Vector2.ZERO)

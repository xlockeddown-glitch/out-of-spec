extends Control

const Q := UmbraBlanketQuest
const CLOTH := Rect2(-74, 12, 55, 51)
const OPENING := Rect2(-7, -52, 75, 115)

var page: SideCardUI
var _dragging := false
var _drag_at := Vector2.ZERO


func _ready() -> void:
	custom_minimum_size = Vector2(166, 151)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS
	GameState.side_changed.connect(queue_redraw)


func _gui_input(event: InputEvent) -> void:
	var stage: String = SideCase.stage_of(GameState, Q.ID)
	if stage not in ["hang", "test"]:
		_dragging = false
		return
	var at: Vector2
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch:
		at = event.position - size * 0.5
		if event.pressed:
			_dragging = CLOTH.has_point(at)
			_drag_at = at
		elif _dragging:
			_dragging = false
			if OPENING.has_point(at):
				page._send(&"side_answer", Q.HANG)
		else:
			return
	elif _dragging and (event is InputEventMouseMotion or event is InputEventScreenDrag):
		_drag_at = event.position - size * 0.5
	else:
		return
	accept_event()
	queue_redraw()


func _draw() -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	var origin := size * 0.5
	var count: int = row.found & Q.COUNT
	draw_set_transform(origin)
	draw_rect(OPENING, PaperTheme.HONEY)
	var open: bool = bool(row.found & Q.OPEN)
	if count > 0:
		var width: float = 16 if open else (OPENING.size.x if row.found & Q.GAP else OPENING.size.x - 7)
		var blanket := Rect2(OPENING.position, Vector2(width, OPENING.size.y))
		draw_rect(blanket, PaperTheme.LILAC.darkened(0.08 * count))
		for stripe: int in 3:
			draw_line(blanket.position + Vector2(2, 17 + stripe * 34), blanket.position + Vector2(width - 2, 17 + stripe * 34),
				PaperTheme.LILAC.darkened(0.03 * count), 3.0, true)
	draw_line(Vector2(67, -60), Vector2(67, 65), PaperTheme.RUST_INK, 5.0, true)
	draw_line(Vector2(-12, -56), Vector2(71, -56), PaperTheme.RUST_INK, 5.0, true)
	if row.stage in ["hang", "test"]:
		var swatch: Rect2 = Rect2(_drag_at - CLOTH.size * 0.5, CLOTH.size) if _dragging else CLOTH
		draw_rect(swatch, PaperTheme.LILAC.darkened(0.26))
		draw_line(swatch.position + Vector2(5, 10), swatch.position + Vector2(50, 10), PaperTheme.LILAC, 3.0, true)

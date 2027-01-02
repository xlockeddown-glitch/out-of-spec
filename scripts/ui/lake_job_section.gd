extends Control
## What the three lake jobs draw beside their words: rounded shapes in ink outline on one middle point.

const SHADE := Color(PaperTheme.TITLE_INK, 0.16)
const PAPER: Color = NotebookPaper.PAPER
static var CARD: Color = ScopeTheme.TERRA.lerp(PaperTheme.HONEY, 0.75)
static var BRASS: Color = ScopeTheme.GOLD
static var WATER: Color = PaperTheme.MINT * PaperTheme.MINT
static var FLAME: Color = ScopeTheme.AMBER.lerp(PaperTheme.HONEY, 0.5)

var page: SideCardUI


func _ready() -> void:
	custom_minimum_size = Vector2(236, 190)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS
	GameState.side_changed.connect(queue_redraw)


func _oval(at: Vector2, half: Vector2, tint: Color, edge := 2.0, turn := 0.0) -> void:
	_shape(oval(at, half, turn), tint, edge)


static func oval(at: Vector2, half: Vector2, turn := 0.0) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i: int in 32:
		path.append(at + (Vector2.from_angle(TAU * i / 32.0) * half).rotated(turn))
	return path


func _shape(path: PackedVector2Array, tint: Color, edge := 2.0) -> void:
	draw_colored_polygon(path, tint)
	if edge > 0.0:
		var round_it := path.duplicate()
		round_it.append(path[0])
		draw_polyline(round_it, PaperTheme.INK, edge, true)


func _slab(box: Rect2, tint: Color, corner := 8, edge := 2, line := PaperTheme.INK) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(corner)
	style.set_border_width_all(edge)
	style.border_color = line
	draw_style_box(style, box)


## A bend through its points, so a rope or handle has no corners.
func _bend(from: Vector2, by: Vector2, to: Vector2, tint: Color, thick: float) -> void:
	var path := PackedVector2Array()
	for i: int in 13:
		path.append(from.bezier_interpolate(from.lerp(by, 0.67), to.lerp(by, 0.67), to, i / 12.0))
	draw_polyline(path, tint, thick, true)


func _text(at: Vector2, words: String, tint := PaperTheme.INK, big := 18) -> void:
	var font := get_theme_default_font()
	draw_string_outline(font, at - Vector2(60, -6), words, HORIZONTAL_ALIGNMENT_CENTER, 120, big, 6, Color.WHITE)
	draw_string(font, at - Vector2(60, -6), words, HORIZONTAL_ALIGNMENT_CENTER, 120, big, tint)


func _tick(at: Vector2) -> void:
	draw_circle(at, 9, PaperTheme.GOOD, true, -1, true)
	draw_polyline(PackedVector2Array([at + Vector2(-4, 0), at + Vector2(-1, 4), at + Vector2(5, -4)]), Color.WHITE, 2.5, true)

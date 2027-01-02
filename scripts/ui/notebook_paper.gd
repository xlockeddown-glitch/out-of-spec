class_name NotebookPaper
extends Control
## The open field notebook, drawn in code: a cloth cover, two sheets of ruled paper, the
## wire through them, a strip of tape and a mug's ring. NotebookUI lays its words on top.
## Only a picture: it takes no input. Every size and colour is a [PLACEHOLDER].

const COVER: float = 16.0
const SPINE: float = 44.0
const PAGE: Vector2 = Vector2(540, 676)
## Where the sheets start: the tabs stick out above them.
const TOP: float = 52.0
const STRIP: float = 54.0
const SIZE: Vector2 = Vector2(COVER * 2.0 + PAGE.x * 2.0 + SPINE, TOP + PAGE.y + STRIP)
## The ruled part of a page: its first line, the lines' distance and how many.
const HEAD: float = 92.0
const LINE: float = 76.0
const LINES: int = 7
const MARGIN: float = 26.0

const PAPER: Color = Color("#FBF4E1")
const PAPER_EDGE: Color = Color("#E3D6B8")
const RULE: Color = Color("#C9D8DF")
## The two inks of a drawing on paper. Words in them read too.
const TEAL_INK: Color = Color("#0D7468")
const RUST_INK: Color = Color("#A3480F")
const MARGIN_RULE: Color = Color("#EBC0B8")
const CLOTH: Color = Color("#8E5A6B")
const CLOTH_DARK: Color = Color("#6B3F50")
const WIRE: Color = Color("#8B8F99")
const WIRE_SHINE: Color = Color("#E4E7EC")
const HOLE: Color = Color("#6E5B52")
const TAPE: Color = Color(0.98, 0.78, 0.74, 0.82)
const TAPE_STRIPE: Color = Color(1, 1, 1, 0.5)
const COFFEE: Color = Color(0.55, 0.36, 0.2, 0.13)
# The page where each player chooses who they are: a card, and a round patch of color behind each figure.
const CARD: Color = Color("#FFFDF4")
const HERO_SKY: Dictionary[String, Color] = { "mika": Color("#DCD5F4"), "timo": Color("#FBDDB4"), "tuss": Color("#D5E5BC") }
const HERO_LIGHT: Color = Color("#FFF3E2")
const HERO_SHADOW: Color = Color(0.36, 0.2, 0.22, 0.4)
const RINGS: int = 13
const TURN_S: float = 0.18

## The sheet that is turning: -1 to the left, 1 to the right, and how far it has come.
var _way: int = 0
var _turned: float = 1.0
var _tween: Tween


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The top left corner of the left (0) or right (1) page.
static func page_at(side: int) -> Vector2:
	return Vector2(COVER + side * (PAGE.x + SPINE), TOP)


## Swings a blank sheet over the wire. The words under it have already changed.
func turn(way: int) -> void:
	if _tween != null:
		_tween.kill()
	_way = way
	_turned = 0.0
	_tween = create_tween()
	_tween.tween_method(_swing, 0.0, 1.0, TURN_S)


func _swing(part: float) -> void:
	_turned = part
	queue_redraw()


## The part drawn over the words: the turning sheet, then the wire.
func draw_over(on: Control) -> void:
	if _turned < 1.0:
		# From one side to the other: narrow over the wire, wide over a page.
		var reach: float = cos(_turned * PI) * _way
		var middle: float = SIZE.x / 2.0
		var width: float = PAGE.x * absf(reach)
		var sheet := Rect2(middle if reach > 0.0 else middle - width, TOP + 4.0, width, PAGE.y - 8.0)
		on.draw_rect(sheet, PAPER.darkened(0.06 * (1.0 - absf(reach))))
		on.draw_rect(sheet, PAPER_EDGE, false, 2.0)
	_draw_wire(on)


func _draw() -> void:
	var cloth: StyleBoxFlat = ScopeTheme.box(CLOTH, CLOTH_DARK, 4, 22, 0)
	cloth.border_width_bottom = 9
	cloth.shadow_color = Color(0, 0, 0, 0.45)
	cloth.shadow_size = 14
	draw_style_box(cloth, Rect2(0, TOP - 14.0, SIZE.x, SIZE.y - TOP + 14.0))
	for side: int in 2:
		var at: Vector2 = page_at(side)
		# The sheets below show at the outer edge.
		var out: float = -1.0 if side == 0 else 1.0
		for under: int in [2, 1]:
			draw_style_box(ScopeTheme.box(PAPER_EDGE, PAPER_EDGE.darkened(0.12), 1, 12, 0), Rect2(at + Vector2(out * under * 3.0, under * 3.0), PAGE))
		draw_style_box(ScopeTheme.box(PAPER, PAPER_EDGE, 1, 12, 0), Rect2(at, PAGE))
		for i: int in LINES * 2 + 1:
			var y: float = at.y + HEAD + i * LINE / 2.0
			draw_line(Vector2(at.x + 6.0, y), Vector2(at.x + PAGE.x - 6.0, y), RULE if i % 2 == 0 else Color(RULE, 0.45), 2.0)
		var rule_x: float = at.x + MARGIN - 8.0
		draw_line(Vector2(rule_x, at.y + 6.0), Vector2(rule_x, at.y + PAGE.y - 6.0), MARGIN_RULE, 2.0)
	var mug: Vector2 = page_at(1) + PAGE - Vector2(96, 70)
	draw_arc(mug, 52.0, 0.3, TAU + 0.05, 48, COFFEE, 7.0, true)
	draw_arc(mug, 46.0, 1.2, TAU - 0.4, 40, COFFEE, 2.0, true)
	_draw_tape(page_at(0) + Vector2(4, 8), -0.7)
	_draw_tape(page_at(1) + Vector2(PAGE.x - 4.0, 8), 0.7)


func _draw_tape(at: Vector2, turned: float) -> void:
	draw_set_transform(at, turned)
	draw_rect(Rect2(-46, -13, 92, 26), TAPE)
	for i: int in 6:
		draw_line(Vector2(-38 + i * 15, -13), Vector2(-44 + i * 15, 13), TAPE_STRIPE, 4.0)
	draw_set_transform(Vector2.ZERO)


func _draw_wire(on: Control) -> void:
	var middle: float = SIZE.x / 2.0
	for i: int in RINGS:
		var y: float = TOP + 34.0 + i * (PAGE.y - 68.0) / (RINGS - 1)
		for side: float in [-1.0, 1.0]:
			on.draw_circle(Vector2(middle + side * (SPINE / 2.0 + 9.0), y), 6.0, HOLE)
		for wire: float in [-4.0, 4.0]:
			var loop: PackedVector2Array = []
			for step: int in 17:
				var angle: float = PI + PI * step / 16.0
				loop.append(Vector2(middle + cos(angle) * (SPINE / 2.0 + 9.0), y + wire * 0.6 + sin(angle) * 13.0))
			on.draw_polyline(loop, WIRE, 5.0, true)
			on.draw_polyline(loop, WIRE_SHINE, 1.5, true)

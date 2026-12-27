extends Button
## The whole island moves inside a stationary hit box.
enum Mark { OPEN, PICKED, WAITING, WRONG, RIGHT }
const TREE: Texture2D = preload("res://assets/ui/bottle_chart/tree.png")
const COVE: Texture2D = preload("res://assets/ui/bottle_chart/cove.png")
const BOTTLE: Texture2D = preload("res://assets/ui/bottle_chart/bottle.png")
const ROCKS: Array[Texture2D] = [
	preload("res://assets/ui/bottle_chart/tall.png"),
	preload("res://assets/ui/bottle_chart/twin.png"),
	preload("res://assets/ui/bottle_chart/three.png"),
]
const PAPER := NotebookPaper.PAPER
const INK := NotebookSticker.INK
const EDGE := NotebookPaper.CLOTH_DARK
const FIELD := Vector2(240, 220)
var island := Control.new()
var trees := Control.new()
var rocks := Control.new()
var mark: Mark = Mark.OPEN
## Has the focus: the bay that Accept sends.
var active: bool
## Only under the mouse.
var warm: bool
var elapsed: float
var duration: float
var lift: float
var shake: float
var hop: float
var glint: float


func _init() -> void:
	custom_minimum_size.y = FIELD.y
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state: StringName in [&"normal", &"focus", &"pressed", &"hover", &"hover_pressed", &"disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for child: Control in [island, trees, rocks]:
		child.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(island)
	island.draw.connect(_paint)
	island.add_child(trees)
	island.add_child(rocks)
	resized.connect(_place)
	set_process(false)


static func group(holder: Control, texture: Texture2D, count: int, width: float, gap: float) -> void:
	for old: Node in holder.get_children():
		old.free()
	holder.custom_minimum_size = Vector2.ZERO
	var height: float = width * texture.get_height() / texture.get_width()
	holder.size = Vector2(count * (width + gap) - gap, height)
	for i: int in count:
		var part := TextureRect.new()
		part.texture = texture
		part.flip_h = i % 2 == 1
		part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		part.mouse_filter = MOUSE_FILTER_IGNORE
		part.size = Vector2(width, height)
		part.position.x = (width + gap) * i
		holder.add_child(part)


func fill(count: int, kind: int, picked: bool) -> void:
	disabled = false
	group(trees, TREE, count, 51, 10)
	trees.position = Vector2(120 - trees.size.x / 2, 87 - trees.size.y)
	group(rocks, ROCKS[kind], kind + 1, [41, 40, 36][kind], 9)
	rocks.position = Vector2(108 - rocks.size.x / 2, 191 - rocks.size.y)
	active = false
	warm = false
	show_mark(Mark.PICKED if picked else Mark.OPEN)


func show_mark(next: Mark) -> void:
	mark = next
	_react(0.28 if mark == Mark.WRONG else 0.42 if mark == Mark.RIGHT else 0.0)


func highlight(focused: bool, hovered: bool = false) -> void:
	if active == focused and warm == hovered:
		return
	var woke: bool = focused and not active or hovered and not warm and not focused
	active = focused
	warm = hovered
	if mark in [Mark.OPEN, Mark.PICKED] and (woke or not active and not warm):
		_react(0.32 if woke else 0.0)
	queue_redraw()


func _react(seconds: float) -> void:
	elapsed = 0
	duration = seconds
	_process(0)


func _process(delta: float) -> void:
	if GameSettings.reduced_effects():
		duration = 0
	elapsed = minf(elapsed + delta, duration)
	var t: float = elapsed / duration if duration > 0 else 1.0
	var wave: float = sin(PI * t) if t < 1 else 0.0
	shake = 6 * (1 - t) * sin(t * TAU * 2) if mark == Mark.WRONG else 0.0
	hop = absf(sin(t * PI * 1.5)) * 32 * (1 - t) if mark == Mark.RIGHT else 0.0
	glint = wave if (active or warm) and mark in [Mark.OPEN, Mark.PICKED] else 0.0
	lift = glint * 7
	_place()
	set_process(t < 1)


func _place() -> void:
	island.scale = Vector2.ONE * minf(size.x / FIELD.x, size.y / FIELD.y)
	island.position = (size - FIELD * island.scale) / 2 + Vector2(shake, -lift)
	island.queue_redraw()
	queue_redraw()


## Focus has a thick edge and a second line inside it. A resting mouse only tints the paper.
func frames() -> Array[StyleBoxFlat]:
	var edge: Color = EDGE if active or warm or mark != Mark.OPEN else NotebookPaper.PAPER_EDGE
	var paper: Color = PAPER.lightened(0.45)
	var face: Color = NotebookUI.HIGHLIGHTER if active else paper.lerp(NotebookUI.HIGHLIGHTER, 0.35) if warm else paper
	var frame := ScopeTheme.box(face, edge, 5 if active else 2, 20, 0)
	frame.border_width_bottom += 3
	var out: Array[StyleBoxFlat] = [frame]
	if active:
		var ring := ScopeTheme.box(face, EDGE, 3, 14, 0)
		ring.draw_center = false
		ring.set_expand_margin_all(-9)
		out.append(ring)
	return out


func _draw() -> void:
	for frame: StyleBoxFlat in frames():
		draw_style_box(frame, Rect2(Vector2.ZERO, size))
	if mark == Mark.OPEN:
		return
	var seal := Vector2(size.x - 13, 13)
	draw_circle(seal, 21, PAPER, true, -1, true)
	draw_circle(seal, 18, EDGE, true, -1, true)
	match mark:
		Mark.PICKED:
			draw_circle(seal, 8, PAPER, false, 4, true)
		Mark.WAITING:
			for i: int in [-1, 0, 1]:
				draw_circle(seal + Vector2(i * 9, 0), 3, PAPER)
		Mark.WRONG:
			for i: int in [-1, 1]:
				var arm := Vector2(8, 8 * i)
				draw_line(seal - arm, seal + arm, PAPER, 4, true)
		Mark.RIGHT:
			draw_polyline([seal + Vector2(-10, 0), seal + Vector2(-3, 7), seal + Vector2(10, -7)], PAPER, 4, true)


func _paint() -> void:
	var shore := Rect2(12, 54, 216, 151)
	if get_index() == 1:
		shore.size.x *= -1
	island.draw_texture_rect(COVE, shore, false)
	for start: Vector2 in [Vector2(87, 107), Vector2(64, 122), Vector2(122, 115)]:
		island.draw_polyline([start, start + Vector2(6, 2), start + Vector2(14, 0)], Color(PAPER, 0.52), 2, true)
	for row: Control in [trees, rocks]:
		for part: TextureRect in row.get_children():
			island.draw_set_transform(row.position + Vector2(part.position.x + part.size.x / 2, row.size.y - 2), 0, Vector2(1, 0.27))
			island.draw_circle(Vector2.ZERO, part.size.x * 0.45, Color(INK, 0.27), true, -1, true)
	island.draw_set_transform(Vector2.ZERO)
	var at := Vector2(151, 119)
	if glint > 0:
		var star := PackedVector2Array()
		for i: int in 8:
			var ray := Vector2.RIGHT.rotated(i * PI / 4) * glint * (13 if i % 2 == 0 else 4)
			star.append(at + ray)
		island.draw_colored_polygon(star, PAPER)
	if mark == Mark.RIGHT:
		island.draw_set_transform(Vector2(158, 143), 0, Vector2(1, 0.26))
		island.draw_circle(Vector2.ZERO, 23, Color(INK, 0.38))
		island.draw_arc(Vector2.ZERO, 24, 0.3, 2.9, 22, PAPER, 4, true)
		island.draw_set_transform(Vector2.ZERO)
		island.draw_texture_rect(BOTTLE, Rect2(141, 98 - hop, 36, 48), false)

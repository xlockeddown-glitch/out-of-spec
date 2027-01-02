class_name GemWheelView
extends Control
## The picture in the middle of the gem wheel's screen: the wash bowl, the wheel with its angle gauge,
## the polishing pad and the finished stone. It shows only what the player set and what the gauge reads.

signal rubbed(length: float)
signal moved

enum Scene { NONE, WASH, READY, GAUGE, DOME, POLISH, DONE, CHECK }

const Art := preload("res://scripts/ui/gem_instrument_art.gd")
const DIRT: Shader = preload("res://assets/shaders/gem_dirt.gdshader")
const SIZE := Vector2(560, 292)
const MIDDLE := Vector2(280, 142)
const STONE: float = 236.0
const MASK: int = 56
const LOUPE := Vector2(452, 136)
const LOUPE_R: float = 96.0
const MAST_X: float = 292.0
const LAP := Vector2(160, 240)
const ARM: float = 176.0
const SCALE_R: float = 128.0
const DOME_PX: float = 1.15
## The close-up in the check opens a small gap this many times wider.
const CLOSE_TIMES: float = 14.0
const GOLD := ScopeTheme.GOLD
const DARK := NotebookPaper.CLOTH_DARK
const PEACH := NotebookSticker.COLOURS[0]
const HONEY := NotebookSticker.COLOURS[3]
const MINT := NotebookSticker.COLOURS[5]

var scene: Scene = Scene.NONE
## What the gauge reads, in tenths of a degree, or how far off center a dome is from -100 to 100.
var reading: int = 0
## In the check: how far the arm is from lying flat on the block, in degrees.
var gap: float = 0.0
var grinding: bool = false
## The stone was cut before, so it has facets already.
var again: bool = false
var waiting: bool = false
## From 0 to 1, for the bar under the picture.
var progress: float = 0.0
var jewel := GemJewel.new()
var _picture := TextureRect.new()
var _mud := TextureRect.new()
var _mask := Image.create(MASK, MASK, false, Image.FORMAT_L8)
var _mask_texture: ImageTexture
## Where the stone is, on the mask's grid.
var _stone := PackedByteArray()
var _stone_count: int = 1
var _dirt: int = 0
var _sweep: float = 0.0
var _tool := MIDDLE + Vector2(120, 60)
var _dragging: bool = false
var _spin: float = 0.0
var _clock: float = 0.0
var _glint: float = 0.0
var _spark: Tween
## The name the player gave the stone, or "".
var _named: String = ""


func _init() -> void:
	custom_minimum_size = SIZE
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	set_meta(&"station_key", "view")
	for part: Control in [_picture, _mud, jewel]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# The tools and the frame are drawn on top by the last child.
		add_child(part)
	for part: TextureRect in [_picture, _mud]:
		part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var dirt := ShaderMaterial.new()
	dirt.shader = DIRT
	_mask_texture = ImageTexture.create_from_image(_mask)
	dirt.set_shader_parameter(&"mask", _mask_texture)
	_mud.material = dirt
	var front := Control.new()
	front.name = "Front"
	front.size = SIZE
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.draw.connect(_draw_front.bind(front))
	add_child(front)
	draw.connect(front.queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## Shows one scene. `named` is the name the player gave the stone, or "" when it has none.
func show_scene(next: Scene, picture: Texture2D, named: String) -> void:
	if scene != next:
		_dragging = false
	scene = next
	_named = named
	_picture.texture = picture
	_mud.texture = picture
	_mud.visible = scene == Scene.WASH
	var cutting: bool = scene in [Scene.GAUGE, Scene.DOME]
	jewel.visible = named != "" and (scene in [Scene.POLISH, Scene.DONE] or (cutting and (again or progress > 0.0)))
	_picture.visible = picture != null and (scene in [Scene.WASH, Scene.READY] or (cutting and not again and progress < 0.3))
	if jewel.visible:
		jewel.show_gem(named)
	_picture.modulate.a = 1.0 - clampf(progress / 0.3, 0.0, 1.0) if cutting else 1.0
	jewel.modulate.a = clampf(progress / 0.25, 0.0, 1.0) if cutting and not again else 1.0
	if cutting:
		jewel.cut = 1.0 if again and progress <= 0.0 else progress
		jewel.shine = 0.0
	else:
		jewel.cut = 1.0
	jewel.turning = scene == Scene.DONE
	var side: float = 176.0 if cutting else 252.0 if scene == Scene.DONE else 232.0
	var at: Vector2 = LOUPE if cutting else MIDDLE
	jewel.size = Vector2.ONE * side
	jewel.position = at - jewel.size / 2.0
	for part: TextureRect in [_picture, _mud]:
		part.size = Vector2.ONE * (150.0 if cutting else STONE)
		part.position = at - part.size / 2.0
	queue_redraw()


# --- The dirt ----------------------------------------------------------------------

## Covers the stone again. `day` picks how the dirt lies and says nothing about the stone.
func soil(day: int) -> void:
	_stone.resize(MASK * MASK)
	_stone_count = 0
	var shape: Image = _picture.texture.get_image() if _picture.texture != null else null
	if shape != null and not shape.is_empty():
		if shape.is_compressed():
			shape.decompress()
		shape.resize(MASK, MASK, Image.INTERPOLATE_BILINEAR)
	else:
		shape = null
	var rng := RandomNumberGenerator.new()
	rng.seed = day
	_dirt = 0
	for y: int in MASK:
		for x: int in MASK:
			var on: bool = shape.get_pixel(x, y).a > 0.4 if shape != null else Vector2(x, y).distance_to(Vector2.ONE * MASK / 2.0) < MASK * 0.36
			_stone[y * MASK + x] = int(on)
			_stone_count += int(on)
			_mask.set_pixel(x, y, Color(Color.WHITE, 1.0).darkened(rng.randf() * 0.16))
	_stone_count = maxi(_stone_count, 1)
	_dirt = _stone_count
	_sweep = 0.0
	_mask_texture.update(_mask)
	queue_redraw()


## How much of the stone is clean, from 0 to 1.
func clean_part() -> float:
	return 1.0 - float(_dirt) / _stone_count


## Takes the dirt off under the brush, from one point to the next.
func scrub(from: Vector2, to: Vector2) -> void:
	var corner: Vector2 = MIDDLE - Vector2.ONE * STONE / 2.0
	var a: Vector2 = (from - corner) / STONE * MASK
	var b: Vector2 = (to - corner) / STONE * MASK
	var radius: float = float(GemCutting.numbers().brush_px) / STONE * MASK
	var low := Vector2i((a.min(b) - Vector2.ONE * radius).floor()).clamp(Vector2i.ZERO, Vector2i.ONE * MASK)
	var high := Vector2i((a.max(b) + Vector2.ONE * radius).ceil()).clamp(Vector2i.ZERO, Vector2i.ONE * MASK)
	for y: int in range(low.y, high.y):
		for x: int in range(low.x, high.x):
			var spot := Vector2(x + 0.5, y + 0.5)
			var far: float = spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, a, b))
			if far >= radius:
				continue
			var before: float = _mask.get_pixel(x, y).r
			var after: float = minf(before, clampf((far / radius - 0.72) / 0.28, 0.0, 1.0))
			if before > 0.3 and after <= 0.3 and _stone[y * MASK + x] == 1:
				_dirt -= 1
			_mask.set_pixel(x, y, Color.WHITE.darkened(1.0 - after))
	_mask_texture.update(_mask)
	_tool = to
	queue_redraw()


## Moves the brush along its own path over the stone, for keys, a pad and a held button.
func sweep(pixels: float) -> void:
	while pixels > 0.0:
		var from: Vector2 = _sweep_at(_sweep)
		var part: float = minf(pixels, 12.0)
		_sweep += part
		scrub(from, _sweep_at(_sweep))
		pixels -= part


## Rows from top to bottom, then again from the top.
func _sweep_at(far: float) -> Vector2:
	var gap_px: float = float(GemCutting.numbers().brush_px) * 1.1
	var rows: int = ceili(STONE / gap_px) + 1
	var row: int = int(far / STONE)
	var along: float = fposmod(far, STONE) if row % 2 == 0 else STONE - fposmod(far, STONE)
	return MIDDLE + Vector2(along - STONE / 2.0, minf((row % rows) * gap_px, STONE) - STONE / 2.0)


# --- The pointer --------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if waiting:
		_dragging = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_dragging = event.pressed
		if event.pressed:
			_use(event.position, event.position)
	elif event is InputEventMouseMotion and _dragging:
		accept_event()
		_use(event.position - event.relative, event.position)


func _use(from: Vector2, to: Vector2) -> void:
	match scene:
		Scene.WASH:
			scrub(from, to)
			rubbed.emit(from.distance_to(to))
		Scene.POLISH:
			_tool = to
			queue_redraw()
			if to.distance_to(MIDDLE) < 140.0:
				rubbed.emit(from.distance_to(to))
		Scene.GAUGE, Scene.CHECK:
			if grinding:
				return
			grab_focus()
			var way: Vector2 = to - _hub()
			if way.length() > 30.0 and to.x < MAST_X:
				set_reading(roundi(rad_to_deg(atan2(-way.x, maxf(way.y, 0.01))) * 10.0))
		Scene.DOME:
			grab_focus()
			if to.x < MAST_X + 20.0:
				set_reading(roundi((to.x - LAP.x) / DOME_PX))


func set_reading(value: int) -> void:
	var book: Dictionary = GemCutting.numbers()
	var next: int = clampi(value, -int(book.dome_setting_max), int(book.dome_setting_max)) if scene == Scene.DOME \
			else clampi(value, int(book.gauge_low), int(book.gauge_high))
	if next != reading:
		reading = next
		queue_redraw()
		moved.emit()


# --- Drawing -------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree() or GameSettings.reduced_effects():
		return
	_clock += delta
	if grinding:
		_spin += delta * 7.0
	if grinding or scene in [Scene.DONE, Scene.WASH, Scene.READY]:
		queue_redraw()


func sparkle() -> void:
	if _spark != null:
		_spark.kill()
	_spark = create_tween().set_trans(Tween.TRANS_SINE)
	_spark.tween_method(_shine, 0.0, 1.0, 0.25)
	_spark.tween_method(_shine, 1.0, 0.0, 0.9)


func _shine(amount: float) -> void:
	_glint = amount
	queue_redraw()


func _tint() -> Color:
	match scene:
		Scene.WASH, Scene.READY:
			return NotebookPaper.RULE
		Scene.POLISH, Scene.DONE:
			return GemJewel.color_of(jewel.gem).lerp(PEACH, 0.45) if jewel.gem != "" else PEACH
	return HONEY


func _draw() -> void:
	var tint: Color = _tint()
	draw_style_box(ScopeTheme.box(tint.lerp(Color.WHITE, 0.45), GOLD, 4, 24, 0), Rect2(Vector2.ZERO, SIZE))
	match scene:
		Scene.WASH, Scene.READY:
			_bowl()
		Scene.GAUGE, Scene.DOME:
			_bench()
			_lap()
			if scene == Scene.GAUGE:
				_gauge()
			else:
				_dome_stick()
			_loupe()
		Scene.CHECK:
			_bench()
			_block()
			_gauge()
			_close_up()
		Scene.POLISH:
			_glow(tint, 1.0)
			_pad()
		Scene.DONE:
			_glow(tint, 1.0)
			_rays(tint)
			_shadow(tint)
		Scene.NONE:
			_bench()
			_lap()


static func _oval(on: Control, at: Vector2, radius: Vector2, color: Color, width: float = -1.0) -> void:
	var points := PackedVector2Array()
	for i: int in 48:
		points.append(at + radius * Vector2.from_angle(i * TAU / 48.0))
	if width < 0.0:
		on.draw_colored_polygon(points, color)
	else:
		points.append(points[0])
		on.draw_polyline(points, color, width, true)


func _glow(tint: Color, strength: float) -> void:
	for i: int in 9:
		draw_circle(MIDDLE, 190.0 - i * 17.0, Color(tint.lerp(Color.WHITE, 0.5 + 0.05 * i), 0.16 * strength), true, -1, true)


func _rays(tint: Color) -> void:
	for i: int in 14:
		var way: float = i * TAU / 14.0 + _clock * 0.08
		var long: float = 260.0 if i % 2 == 0 else 190.0
		draw_colored_polygon(PackedVector2Array([MIDDLE, MIDDLE + Vector2.from_angle(way - 0.07) * long,
				MIDDLE + Vector2.from_angle(way + 0.07) * long]), Color(tint.lerp(Color.WHITE, 0.75), 0.42))


func _shadow(tint: Color) -> void:
	for i: int in 5:
		_oval(self, MIDDLE + Vector2(14, 122), Vector2(118 - i * 14, 17 - i * 2), Color(tint.darkened(0.25), 0.11))


func _bench() -> void:
	draw_style_box(ScopeTheme.box(PEACH.lerp(GOLD, 0.25), GOLD, 0, 20, 0), Rect2(4, 252, SIZE.x - 8, SIZE.y - 256))
	draw_line(Vector2(6, 253), Vector2(SIZE.x - 6, 253), Color.WHITE, 3)


func _bowl() -> void:
	# Seen from above: an enamel bowl with a blue rim, and water with slow ripples.
	draw_circle(MIDDLE + Vector2(5, 9), 139, Color(DARK, 0.16), true, -1, true)
	draw_circle(MIDDLE, 138, NotebookPaper.CLOTH, true, -1, true)
	draw_circle(MIDDLE, 133, Color.WHITE, true, -1, true)
	draw_circle(MIDDLE, 124, ScopeTheme.TEAL.lerp(Color.WHITE, 0.55), true, -1, true)
	draw_circle(MIDDLE + Vector2(-6, -8), 108, ScopeTheme.TEAL.lerp(Color.WHITE, 0.68), true, -1, true)
	for i: int in 3:
		var part: float = fposmod(_clock * 0.16 + i / 3.0, 1.0)
		draw_arc(MIDDLE, 60.0 + 62.0 * part, 0, TAU, 64, Color(Color.WHITE, 0.6 * (1.0 - part)), 2.5, true)
	for i: int in 12:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var rise: float = fposmod(_clock * (0.05 + 0.012 * (i % 4)) + i * 0.137, 1.0)
		var at := Vector2(MIDDLE.x + side * (165 + 17 * (i % 6)) + 6.0 * sin(_clock + i), lerpf(270, 24, rise))
		_bubble(self, at, 6.0 + 3.0 * (i % 4))


static func _bubble(on: Control, at: Vector2, radius: float) -> void:
	on.draw_circle(at, radius, Color(Color.WHITE, 0.45), true, -1, true)
	on.draw_circle(at, radius, Color(ScopeTheme.TEAL, 0.5), false, 1.6, true)
	on.draw_circle(at + Vector2(-0.35, -0.35) * radius, radius * 0.25, Color.WHITE, true, -1, true)


## [PLACEHOLDER] The wheel, its mast and its arm are drawn with simple shapes until the art is done.
func _lap() -> void:
	draw_style_box(ScopeTheme.box(NotebookPaper.CLOTH, DARK, 3, 14, 0), Rect2(LAP.x - 118, 246, 236, 34))
	draw_rect(Rect2(LAP.x - 14, 236, 28, 20), DARK)
	_oval(self, LAP + Vector2(0, 7), Vector2(134, 21), DARK)
	_oval(self, LAP, Vector2(134, 21), ScopeTheme.TEAL.lerp(Color.WHITE, 0.25))
	_oval(self, LAP, Vector2(134, 21), Color.WHITE, 2.0)
	for i: int in 10:
		var way := Vector2.from_angle(_spin + i * TAU / 10.0)
		draw_line(LAP + way * Vector2(26, 4), LAP + way * Vector2(122, 18), Color(Color.WHITE, 0.4), 3, true)
	_oval(self, LAP, Vector2(18, 4), GOLD)


func _tilt() -> float:
	return deg_to_rad(reading / 10.0)


## The stone hangs above the wheel until the player starts to cut.
func _lift() -> float:
	return 0.0 if grinding or scene == Scene.CHECK else 26.0


func _hub() -> Vector2:
	return Vector2(MAST_X, LAP.y - 14.0 - _lift() - ARM * cos(_tilt()))


func _gauge() -> void:
	var hub: Vector2 = _hub()
	draw_line(Vector2(MAST_X, 24), Vector2(MAST_X, 254), DARK, 15, true)
	draw_line(Vector2(MAST_X - 2, 24), Vector2(MAST_X - 2, 254), GOLD, 8, true)
	draw_circle(Vector2(MAST_X, 22), 10, GOLD, true, -1, true)
	var low: float = float(GemCutting.numbers().gauge_low) / 10.0
	var high: float = float(GemCutting.numbers().gauge_high) / 10.0
	var from: float = PI / 2.0 + deg_to_rad(low - 2.5)
	var to: float = PI / 2.0 + deg_to_rad(high + 2.5)
	draw_arc(hub, SCALE_R, from, to, 48, DARK, 42, true)
	draw_arc(hub, SCALE_R, from + 0.01, to - 0.01, 48, Color.WHITE, 37, true)
	var font: Font = ScopeTheme.body_font()
	var font_size: int = PhoneZoom.drawn(self, 19)
	var grown: float = font_size / 19.0
	for degree: int in range(ceili(low), floori(high) + 1):
		var way := Vector2.from_angle(PI / 2.0 + deg_to_rad(degree))
		var long: float = 17.0 if degree % 5 == 0 else 9.0
		draw_line(hub + way * (SCALE_R + 18), hub + way * (SCALE_R + 18 - long), DARK, 2.4 if degree % 5 == 0 else 1.3, true)
		if degree % 10 == 0:
			draw_string(font, hub + way * (SCALE_R - 10) + Vector2(-12, 7) * grown, str(degree), HORIZONTAL_ALIGNMENT_CENTER, 24.0 * grown, font_size, ScopeTheme.CARD_INK)
	var arm := Vector2.from_angle(PI / 2.0 + _tilt())
	var end: Vector2 = hub + arm * ARM
	draw_line(hub, end, DARK, 15, true)
	draw_line(hub, end, GOLD, 10, true)
	draw_line(hub + arm.orthogonal() * 2.5, end + arm.orthogonal() * 2.5, Color.WHITE, 2, true)
	draw_line(hub + arm * (SCALE_R - 18), hub + arm * (SCALE_R + 19), ScopeTheme.RED, 3, true)
	draw_circle(hub, 19, DARK, true, -1, true)
	draw_circle(hub, 16, GOLD, true, -1, true)
	Art.star(self, hub, 11, Color.WHITE)
	if scene == Scene.CHECK:
		return
	# The stone on the end of the arm, in the color of the gem the player named.
	var side: Vector2 = arm.orthogonal()
	var tone: Color = GemJewel.color_of(_named) if _named != "" else PEACH
	var tip: Vector2 = end + arm * 4.0
	draw_colored_polygon(PackedVector2Array([tip - side * 15, tip + side * 15, tip + side * 17 + arm * 7, tip + side * 6 + arm * 17,
			tip - side * 6 + arm * 17, tip - side * 17 + arm * 7]), tone)
	draw_line(tip - side * 15, tip + side * 15, tone.lightened(0.5), 3, true)
	if grinding:
		_sparks(end + arm * 15.0)


func _sparks(at: Vector2) -> void:
	if GameSettings.reduced_effects():
		return
	for i: int in 9:
		var part: float = fposmod(_clock * 2.3 + i * 0.37, 1.0)
		var way := Vector2(-0.4 - 0.13 * (i % 5), -0.55 + 0.12 * (i % 7))
		Art.star(self, at + way * 88.0 * part + Vector2(0, 46.0 * part * part), 8.0 * (1.0 - part) + 1.5, HONEY if i % 2 == 0 else Color.WHITE)


func _dome_stick() -> void:
	# The mark is where the middle of the wheel is.
	draw_colored_polygon(PackedVector2Array([LAP + Vector2(0, -20), LAP + Vector2(-11, -38), LAP + Vector2(11, -38)]), Color(ScopeTheme.CARD_OK, 0.95))
	draw_dashed_line(LAP + Vector2(0, -40), Vector2(LAP.x, 32), ScopeTheme.CARD_OK, 3, 9)
	var at := Vector2(LAP.x + reading * DOME_PX, LAP.y - 8.0 - _lift())
	draw_line(at - Vector2(0, 42), at - Vector2(0, 150), DARK, 17, true)
	draw_line(at - Vector2(0, 42), at - Vector2(0, 150), GOLD, 12, true)
	draw_circle(at - Vector2(0, 156), 18, DARK, true, -1, true)
	draw_circle(at - Vector2(0, 156), 15, HONEY, true, -1, true)
	var tone: Color = GemJewel.color_of(_named) if _named != "" else PEACH
	var bowl := PackedVector2Array()
	for i: int in 21:
		bowl.append(at + Vector2(0, -34) + Vector2(cos(i * PI / 20.0) * 40.0, sin(i * PI / 20.0) * 36.0))
	draw_colored_polygon(bowl, tone)
	draw_style_box(ScopeTheme.box(tone.darkened(0.15), DARK, 2, 6, 0), Rect2(at - Vector2(43, 45), Vector2(86, 13)))
	draw_arc(at + Vector2(0, -34), 28, PI * 0.62, PI * 0.88, 10, Color(Color.WHITE, 0.8), 5, true)
	if grinding:
		_sparks(at)


func _loupe() -> void:
	draw_line(LOUPE + Vector2(0, LOUPE_R), LOUPE + Vector2(0, 254), DARK, 13, true)
	draw_line(LOUPE + Vector2(0, LOUPE_R), LOUPE + Vector2(0, 254), GOLD, 8, true)
	draw_circle(LOUPE, LOUPE_R + 5, DARK, true, -1, true)
	draw_circle(LOUPE, LOUPE_R + 3, GOLD, true, -1, true)
	draw_circle(LOUPE, LOUPE_R - 4, Color.WHITE, true, -1, true)
	draw_circle(LOUPE, LOUPE_R - 8, NotebookPaper.RULE.lerp(Color.WHITE, 0.62), true, -1, true)


func _block() -> void:
	# The slope starts where the arm ends, so the arm can lie along it.
	var foot := Vector2(MAST_X - ARM * 0.7071 - 34, 252)
	var top := foot + Vector2(148, -148)
	var base := Vector2(top.x, 252)
	draw_colored_polygon(PackedVector2Array([foot, top, base]), ScopeTheme.TEAL.lerp(Color.WHITE, 0.3))
	draw_polyline(PackedVector2Array([foot, top, base, foot]), DARK, 3, true)
	draw_line(foot + Vector2(12, -5), top + Vector2(2, 11), Color(Color.WHITE, 0.75), 3, true)
	var words: String = "%s degrees" % SP811.number(int(GemCutting.numbers().block_tenths) / 10.0, 1)
	draw_string(NotebookUI.hand_font(), foot + Vector2(-16, 27), words, HORIZONTAL_ALIGNMENT_CENTER, 180, PhoneZoom.drawn(self, 25), DARK)


## The gap between the arm and the block, many times larger.
func _close_up() -> void:
	_loupe()
	var radius: float = LOUPE_R - 9.0
	var slope: float = -PI / 4.0
	var along := Vector2.from_angle(slope)
	var open: float = clampf(deg_to_rad(gap) * CLOSE_TIMES, -0.5, 0.5)
	var arm := Vector2.from_angle(slope + open)
	# The two touch at one end: the lower end when the arm is too steep, the upper when it is too flat.
	var touch: Vector2 = -along * radius * 0.82 * signf(-open if not is_zero_approx(open) else 1.0)
	_segment(touch, along, 1.0, radius, ScopeTheme.TEAL.lerp(Color.WHITE, 0.3))
	_segment(touch, arm, -1.0, radius, GOLD.lerp(HONEY, 0.4))
	draw_circle(LOUPE, radius + 1.0, GOLD, false, 6, true)


## The part of the lens on one side of a line.
func _segment(through: Vector2, way: Vector2, side: float, radius: float, color: Color) -> void:
	var out := PackedVector2Array()
	var normal := Vector2(-way.y, way.x) * side
	for i: int in 180:
		var point := Vector2.from_angle(i * TAU / 180.0) * radius
		if (point - through).dot(normal) > 0.0:
			out.append(LOUPE + point)
	if out.size() > 2:
		draw_colored_polygon(out, color)
	var foot: Vector2 = through - way * through.dot(way)
	var half: float = sqrt(maxf(radius * radius - foot.length_squared(), 0.0))
	draw_line(LOUPE + foot - way * half, LOUPE + foot + way * half, DARK, 3, true)


func _pad() -> void:
	draw_circle(MIDDLE + Vector2(5, 8), 133, Color(DARK, 0.14), true, -1, true)
	draw_circle(MIDDLE, 132, GOLD, true, -1, true)
	draw_circle(MIDDLE, 127, NotebookUI.STAMP_INK.lerp(Color.WHITE, 0.72), true, -1, true)
	for i: int in 24:
		draw_line(MIDDLE + Vector2.from_angle(i * TAU / 24.0) * 116, MIDDLE + Vector2.from_angle(i * TAU / 24.0) * 122, Color.WHITE, 3, true)


## The tools, the sparkles and the frame, over the stone.
func _draw_front(on: Control) -> void:
	match scene:
		Scene.WASH:
			_brush(on, _tool)
		Scene.POLISH:
			_cloth(on, _tool)
		Scene.DONE, Scene.READY:
			_twinkle(on)
	if _glint > 0.01:
		for i: int in 11:
			var way := Vector2.from_angle(i * TAU / 11.0 + 0.3)
			Art.star(on, MIDDLE + way * (96.0 + 46.0 * _glint + 9.0 * (i % 3)), 17.0 * _glint, Color.WHITE if i % 2 == 0 else HONEY)
	if scene in [Scene.WASH, Scene.POLISH] or (grinding and scene in [Scene.GAUGE, Scene.DOME]):
		var bar := Rect2(SIZE.x / 2.0 - 150, SIZE.y - 27, 300, 17)
		on.draw_style_box(ScopeTheme.box(Color.WHITE, DARK, 2, 9, 0), bar)
		if progress > 0.04:
			var full := bar.grow(-3)
			full.size.x *= clampf(progress, 0.0, 1.0)
			on.draw_style_box(ScopeTheme.box(ScopeTheme.CARD_OK, GOLD, 0, 6, 0), full)
	var frame := ScopeTheme.box(Color.TRANSPARENT, ScopeTheme.CARD_OK if has_focus() else GOLD, 6 if has_focus() else 4, 24, 0)
	frame.draw_center = false
	on.draw_style_box(frame, Rect2(Vector2.ZERO, SIZE))


func _twinkle(on: Control) -> void:
	const SPOTS: Array[Vector2] = [Vector2(-128, -84), Vector2(134, -58), Vector2(118, 88), Vector2(-142, 52), Vector2(172, 22), Vector2(-186, -20)]
	for i: int in SPOTS.size():
		var size_now: float = 5.0 + 8.0 * absf(sin(_clock * 0.9 + i * 1.3))
		Art.star(on, MIDDLE + SPOTS[i], size_now, Color.WHITE)


func _brush(on: Control, at: Vector2) -> void:
	on.draw_set_transform(at, 0.62)
	for i: int in 9:
		on.draw_line(Vector2(-20 + i * 5, -2), Vector2(-23 + i * 5.8, 17), HONEY if i % 2 == 0 else Color.WHITE, 5, true)
	on.draw_style_box(ScopeTheme.box(GOLD, DARK, 2, 6, 0), Rect2(-25, -18, 50, 19))
	on.draw_style_box(ScopeTheme.box(ScopeTheme.MARS_LIT, DARK, 2, 9, 0), Rect2(-10, -92, 20, 76))
	on.draw_circle(Vector2(0, -82), 4, Color.WHITE, true, -1, true)
	on.draw_set_transform(Vector2.ZERO)
	for i: int in 5:
		_bubble(on, at + Vector2(-26 + i * 13, 14 + 7 * (i % 2)), 5.0 + 2.0 * (i % 3))


func _cloth(on: Control, at: Vector2) -> void:
	var points := PackedVector2Array()
	for i: int in 40:
		var way: float = i * TAU / 40.0
		points.append(at + Vector2.from_angle(way) * (30.0 + 3.5 * sin(way * 7.0)))
	on.draw_colored_polygon(points, HONEY)
	points.append(points[0])
	on.draw_polyline(points, GOLD, 2.5, true)
	for i: int in 3:
		on.draw_arc(at + Vector2(-3 + i * 3, 2 - i * 5), 19.0 - i * 5.0, 0.4 + i, 2.5 + i, 14, Color(GOLD, 0.7), 2, true)

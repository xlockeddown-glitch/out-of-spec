class_name HandPictures
## The pictures of the jobs that HandWork puts on a side quest's page.

## The same colors as the things themselves have in the world.
const Rail := preload("res://scripts/world/glove_rail.gd")
const Lamps := preload("res://scripts/world/pea_lamp.gd")
const INK := OlympusSwing.INK
const CREAM := Rail.YARN
const WOOD := OlympusSwing.ROPE
const BRASS := OlympusSwing.BRASS
const BLUE := OlympusSwing.BLUE
const RED := OlympusSwing.RED
const CLAY := OlympusSwing.CLAY
const SNOW := Rail.SNOW
const PINK := Lamps.PINK
const HEAT := Rail.HEAT
const LEAF := Lamps.STEM
const PALE := Lamps.PALE
const GLAZE := Lamps.GLAZE
const STEEL := ScopeTheme.INK_MUTED
const SAND := ScopeTheme.MARS_LIT
const SKIN := Rail.WOOD
const HIGH := 128.0


static func ground(c: Control, color: Color, at := Rect2()) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(14)
	c.draw_style_box(box, at if at.has_area() else Rect2(Vector2.ZERO, c.size))


static func dot(c: Control, at: Vector2, r: float, color: Color) -> void:
	c.draw_circle(at, r, color, true, -1, true)


## A thick line with round ends.
static func bar(c: Control, from: Vector2, to: Vector2, width: float, color: Color) -> void:
	c.draw_line(from, to, color, width, true)
	dot(c, from, width / 2, color)
	dot(c, to, width / 2, color)


static func oval(c: Control, at: Vector2, half: Vector2, angle: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i: int in 28:
		points.append(at + (Vector2.from_angle(i * TAU / 28) * half).rotated(angle))
	c.draw_colored_polygon(points, color)
	points.append(points[0])
	c.draw_polyline(points, color, 1.2, true)


static func text(c: Control, words: String, middle: Vector2, color: Color, points := 18) -> void:
	var font := ScopeTheme.body_font()
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	c.draw_string(font, middle + Vector2(-wide / 2, points * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)


## A round dial. The green part shows where to stop.
static func gauge(c: HandWork.Bench, at: Vector2, r: float, top: float, words: String) -> void:
	dot(c, at, r, BRASS)
	dot(c, at, r - 5, CREAM)
	var from := PI * 0.8
	var sweep := PI * 1.4
	c.draw_arc(at, r - 12, from + sweep * c.place.x / top, from + sweep * c.place.y / top, 16, LEAF, 9, true)
	for i: int in 13:
		var ray := Vector2.from_angle(from + sweep * i / 12)
		c.draw_line(at + ray * (r - 15), at + ray * (r - 8), INK, 2, true)
	bar(c, at, at + Vector2.from_angle(from + sweep * clampf(c.value / top, 0, 1)) * (r - 14), 4, RED)
	dot(c, at, 6, INK)
	text(c, words, at + Vector2(0, r * 0.58), INK, 16)


## Wendell's wall on the left, with the lengths so far. On the right, the worn end close to the last mark.
static func wall(c: HandWork.Bench, value: float, done: int) -> void:
	var t := RulerQuest.tune()
	ground(c, STEEL)
	ground(c, CREAM, Rect2(8, 8, c.size.x * 0.42 - 8, HIGH - 16))
	var foot := HIGH - 14
	var scale: float = (HIGH - 34) / RulerQuest.shown_cm()
	var x := c.size.x * 0.15
	var wood := WOOD.darkened(0.2)
	for i: int in done:
		var low: float = foot - i * t.length_cm * scale
		var high: float = maxf(low - t.length_cm * scale, foot - RulerQuest.shown_cm() * scale)
		c.draw_rect(Rect2(x - 9, high + 1, 18, low - high - 2), wood if i % 2 == 0 else wood.darkened(0.18))
		c.draw_line(Vector2(x - 17, high), Vector2(x + 17, high), INK, 2, true)
	var line_y := HIGH - 14 - RulerQuest.shown_cm() * scale
	c.draw_line(Vector2(x - 24, line_y), Vector2(x + 52, line_y), RED, 3, true)
	var bird := Vector2(x + 44, line_y + 22)
	oval(c, bird, Vector2(13, 10), 0.1, BLUE)
	dot(c, bird + Vector2(10, -9), 7.5, BLUE)
	oval(c, bird + Vector2(-3, 1), Vector2(8, 5), 0.5, BLUE.darkened(0.2))
	c.draw_colored_polygon([bird + Vector2(16, -12), bird + Vector2(24, -8), bird + Vector2(16, -6)], BRASS)
	dot(c, bird + Vector2(12, -11), 1.8, INK)
	# The closer look.
	var left := c.size.x * 0.42 + 8
	var view := Rect2(left, 8, c.size.x - left - 8, HIGH - 16)
	ground(c, CREAM, view)
	var mark := 78.0
	var end := mark - (value - 10.0) * 3.4
	var mid := view.get_center().x
	ground(c, Color(LEAF, 0.35), Rect2(mid - 46, mark - (c.place.y - 10) * 3.4, 92, (c.place.y - c.place.x) * 3.4))
	c.draw_rect(Rect2(mid - 26, view.position.y, 52, maxf(end - view.position.y - 8, 0)), wood)
	oval(c, Vector2(mid, end - 9), Vector2(26, 9), 0, wood)
	for i: int in 12:
		var y := end - 14 - i * 9.0
		if y > view.position.y + 2:
			c.draw_line(Vector2(mid - 26, y), Vector2(mid - (8 if i % 5 == 0 else 15), y), INK, 2, true)
	bar(c, Vector2(mid - 50, mark), Vector2(mid + 50, mark), 3, INK)
	# Wendell's hand keeps it on the wall.
	var hand := Vector2(mid + 24, clampf(end - 48, 22, 90))
	for i: int in 3:
		bar(c, hand + Vector2(4, i * 9 - 8), hand + Vector2(-17, i * 9 - 9), 9, SKIN)
	oval(c, hand + Vector2(14, 1), Vector2(17, 15), 0, SKIN)


static func _bolt(c: Control, at: Vector2, r: float, angle: float) -> void:
	dot(c, at + Vector2(0, 2), r + 1, INK)
	dot(c, at, r, BLUE)
	var head := PackedVector2Array()
	for i: int in 6:
		head.append(at + Vector2.from_angle(i * TAU / 6 + angle) * r * 0.66)
	c.draw_colored_polygon(head, BRASS)
	head.append(head[0])
	c.draw_polyline(head, BRASS.darkened(0.25), 2, true)
	bar(c, at + Vector2.UP * r * 0.74, at + Vector2.UP * r * 0.94, 4.5, CREAM)
	var ray := Vector2.UP.rotated(angle)
	bar(c, at - ray * r * 0.2, at + ray * r * 0.48, 4.5, CREAM)


## All four bolts. When a bolt is being tightened the wrench sits on it, and its dial is beside them.
static func bolts(c: HandWork.Bench, value: float, straight: int, at_work: int) -> void:
	ground(c, CLAY)
	var room := c.size.x - (126.0 if at_work >= 0 else 0.0)
	var step := room / 4
	var r := minf(step * 0.4, 36.0)
	var y := HIGH * 0.5 - (0.0 if at_work >= 0 else 10.0)
	for pair: int in 2:
		ground(c, INK, Rect2(step * pair * 2 + 4, y - r - 9, step * 2 - 8, r * 2 + 18))
	for i: int in 4:
		var turned: float = 0.0 if straight & (1 << i) else [0.8, -0.65, 1.0, -0.9][i]
		if i == at_work:
			turned *= 1.0 - clampf(value / c.place.x, 0, 1)
		var at := Vector2(step * (i + 0.5), y)
		_bolt(c, at, r, turned)
		if at_work < 0:
			text(c, SP811.integer(i + 1), at + Vector2(0, r + 24), CREAM, 20)
		elif i == at_work:
			var arm := Vector2.DOWN.rotated(0.5 - value / SorryBoltQuest.tune().pull.top * 1.0)
			bar(c, at + arm * r * 0.7, at + arm * 74, 11, STEEL.lightened(0.4))
			bar(c, at + arm * 54, at + arm * 78, 15, RED)
			c.draw_arc(at, r * 0.72, 0, TAU, 28, STEEL.lightened(0.4), 6, true)
	if at_work >= 0:
		gauge(c, Vector2(c.size.x - 64, HIGH / 2), 58, SorryBoltQuest.tune().pull.top, SP811.integer(roundi(value)) + " N·m")


static func _glove(c: Control, at: Vector2, color: Color, heat: float) -> void:
	for i: int in 4:
		bar(c, at + Vector2(i * 9 - 14, -4), at + Vector2(i * 10 - 16, -30 + absf(i - 1.4) * 4), 11, color)
	bar(c, at + Vector2(-16, 12), at + Vector2(-30, -4), 12, color)
	ground(c, color, Rect2(at + Vector2(-20, -10), Vector2(40, 38)))
	ground(c, CREAM, Rect2(at + Vector2(-22, 22), Vector2(44, 13)))
	var glow := STEEL.lerp(HEAT, heat)
	dot(c, at + Vector2(0, 5), 17, Color(HEAT, heat * 0.35))
	dot(c, at + Vector2(0, 5), 10, glow)


static func _battery(c: Control, at: Vector2, color: Color) -> void:
	ground(c, INK, Rect2(at + Vector2(-9, -19), Vector2(18, 8)))
	ground(c, color, Rect2(at + Vector2(-14, -14), Vector2(28, 34)))
	bar(c, at + Vector2(-5, 3), at + Vector2(5, 3), 3, CREAM)
	bar(c, at + Vector2(0, -2), at + Vector2(0, 8), 3, CREAM)


## One glove has its battery out on the ice. The other battery is in the pocket of the player's coat.
static func gloves(c: HandWork.Bench, value: float) -> void:
	ground(c, BLUE.darkened(0.25))
	var half := c.size.x / 2
	oval(c, Vector2(half * 0.44, HIGH + 8), Vector2(half * 0.5, 44), 0, SNOW)
	var left := 1.0 - smoothstep(WarmerQuest.hours(false) * 0.82, WarmerQuest.hours(false), value)
	_glove(c, Vector2(half * 0.3, 62), RED, left)
	_battery(c, Vector2(half * 0.66, 92), BLUE)
	c.draw_polyline([Vector2(half * 0.3, 96), Vector2(half * 0.42, 112), Vector2(half * 0.58, 104)], INK, 3, true)
	# The coat, open at the pocket.
	var coat := Vector2(half * 1.64, 0)
	ground(c, HEAT, Rect2(coat.x - 44, 20, 88, HIGH))
	oval(c, coat + Vector2(0, 21), Vector2(36, 13), 0, CREAM)
	c.draw_line(coat + Vector2(0, 32), coat + Vector2(0, HIGH), INK, 3, true)
	_battery(c, coat + Vector2(22, 78), BLUE)
	ground(c, HEAT.darkened(0.16), Rect2(coat + Vector2(5, 80), Vector2(34, 30)))
	_glove(c, coat + Vector2(-32, 72), Rail.WOOLS[2], 1.0)
	# The stopwatch has one mark for each half hour.
	var at := Vector2(half, 66)
	var r := 42.0
	ground(c, INK, Rect2(at.x - 7, 8, 14, 20))
	dot(c, at, r, INK)
	dot(c, at, r - 5, CREAM)
	var top: float = WarmerQuest.tune().watch.top
	var points: int = PhoneZoom.drawn(c, 10)
	var font: Font = ScopeTheme.body_font()
	for i: int in int(top) * 2:
		var ray := Vector2.UP.rotated(TAU * i / (top * 2))
		c.draw_line(at + ray * (r - (15 if i % 2 == 0 else 11)), at + ray * (r - 7), INK, 2.5 if i % 2 == 0 else 1.5, true)
		if i % 2 == 0:
			var words: String = SP811.integer(int(i / 2.0)) if i > 0 else SP811.integer(int(top))
			if points == 10:
				var width: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
				PhoneZoom.paint_word(c, font, at + ray * (r - 20) + Vector2(-width / 2, points * 0.36),
					words, HORIZONTAL_ALIGNMENT_LEFT, -1, points, INK)
			else:
				var next_to: Vector2 = at + ray * (r + 9)
				if i == 0:
					next_to.x += 18  # Beside the winding knob.
				var box: Rect2 = PhoneZoom.word_box(font, words, points, next_to)
				var y: float = clampf(box.position.y, 0, c.size.y - box.size.y)
				PhoneZoom.paint_word(c, font, Vector2(box.position.x, y + font.get_ascent(points)),
					words, HORIZONTAL_ALIGNMENT_LEFT, -1, points, CREAM)
	bar(c, at, at + Vector2.UP.rotated(TAU * value / top) * (r - 14), 3.5, RED)
	dot(c, at, 4.5, INK)


static func _pea(c: Control, soil: Vector2, pale: bool) -> void:
	var color := PALE if pale else LEAF
	var tip := soil + (Vector2(20, -46) if pale else Vector2(2, -50))
	var stem := PackedVector2Array()
	for i: int in 17:
		var u := i / 16.0
		stem.append(soil.lerp(tip, u) + Vector2((sin(u * PI) * -14 if pale else sin(u * TAU) * 4), (sin(u * PI) * -12 if pale else 0.0)))
	c.draw_polyline(stem, color.darkened(0.12), 3 if pale else 5, true)
	for i: int in (3 if pale else 5):
		var side := 1 if i % 2 else -1
		var at := stem[4 + i * (5 if pale else 3)]
		var half := Vector2(8, 4) if pale else Vector2(15 - i, 8.5)
		var tilt := side * (0.75 if pale else -0.35)
		oval(c, at + Vector2(side * half.x, 4 if pale else -3), half, tilt, color.lightened(0.05 * i))
	if not pale:
		c.draw_arc(tip + Vector2(6, -3), 6, PI, TAU * 1.2, 14, LEAF.lightened(0.4), 3, true)


static func peas(c: Control, _value: float) -> void:
	ground(c, Lamps.NAVY)
	for side: int in 2:
		var x := c.size.x * (0.27 + side * 0.46)
		var light := PINK if side else SNOW
		c.draw_colored_polygon([Vector2(x - 24, 24), Vector2(x + 24, 24), Vector2(x + 52, HIGH - 8), Vector2(x - 52, HIGH - 8)], Color(light, 0.28))
		c.draw_line(Vector2(x, 0), Vector2(x, 12), BRASS, 5, true)
		oval(c, Vector2(x, 24), Vector2(28, 8), 0, light)
		ground(c, PINK.darkened(0.3) if side else STEEL.lightened(0.3), Rect2(x - 26, 7, 52, 17))
		ground(c, GLAZE, Rect2(x - 23, 96, 46, 26))
		ground(c, GLAZE.lightened(0.25), Rect2(x - 27, 90, 54, 11))
		_pea(c, Vector2(x, 91), side == 0)


## Looking down at the near edge of a ditch. The mark that crosses the edge says how far the plank is out.
static func plank(c: Control, out: float, long: float) -> void:
	const PX_PER_CM := 2.0
	var edge := c.size.x * 0.45
	ground(c, CLAY.darkened(0.55))
	for i: int in 4:
		ground(c, CLAY.darkened(0.4 - i * 0.1), Rect2(0, 0, edge + 28 - i * 9, HIGH))
	ground(c, SAND, Rect2(0, 0, edge, HIGH))
	for i: int in 5:
		oval(c, Vector2(edge * (0.12 + i * 0.19), 14 + i % 2 * 98), Vector2(10, 5), 0, SAND.darkened(0.12))
	var back := edge + (out - long) * PX_PER_CM
	var front := edge + out * PX_PER_CM
	var left := maxf(back, 0)
	var right := minf(front, c.size.x)
	c.draw_rect(Rect2(left, 40, right - left, 56), INK.lightened(0.1))
	c.draw_rect(Rect2(left, 36, right - left, 54), BRASS)
	for y: float in [50, 74]:
		c.draw_rect(Rect2(left, y, right - left, 2), BRASS.darkened(0.12))
	for cm: int in range(0, int(long) + 1, 10):
		var x := front - cm * PX_PER_CM
		if x < left or x > right:
			continue
		var named := cm % 20 == 0 and cm > 0 and cm < long
		c.draw_rect(Rect2(x - 1, 36, 2, 16 if named else 9), INK)
		if named and x > 18 and x < c.size.x - 18:
			text(c, str(cm), Vector2(x, 66), INK, 17)
	c.draw_line(Vector2(edge, 24), Vector2(edge, 36), RED, 4, true)
	c.draw_line(Vector2(edge, 92), Vector2(edge, 104), RED, 4, true)
	text(c, "cm", Vector2(edge - 18, 110), INK, 15)


static func _tire(c: Control, at: Vector2, r: float, angle: float) -> void:
	dot(c, at, r, INK)
	for i: int in 14:
		var ray := Vector2.from_angle(angle + i * TAU / 14)
		bar(c, at + ray * (r - 5), at + ray * (r - 1), 5, INK.lightened(0.2))
	dot(c, at, r * 0.58, CREAM)
	dot(c, at, r * 0.46, STEEL)
	dot(c, at, r * 0.22, BRASS)
	var down := Vector2.DOWN.rotated(angle)
	bar(c, at + down * r * 0.66, at + down * (r - 2), 7, Color.WHITE)


## The last stretch of Nana's rope at the striped post. What hangs past the post is what she knitted too much.
static func rope(c: HandWork.Bench, value: float) -> void:
	ground(c, SNOW)
	ground(c, SNOW.darkened(0.12), Rect2(0, 104, c.size.x, HIGH - 104))
	var pull: float = clampf(value / c.place.x, 0, 1)
	var lean: float = maxf(value - c.place.y, 0) * 0.8
	var from := Vector2(38, 32)
	var to := Vector2(c.size.x - 88 - lean, 32)
	bar(c, Vector2(from.x, 110), from - Vector2(0, 8), 13, WOOD)
	bar(c, Vector2(c.size.x - 88, 110), to - Vector2(0, 8), 13, CREAM)
	for i: int in 4:
		var at := Vector2(c.size.x - 88, 104).lerp(to, i / 4.0 + 0.1)
		c.draw_line(at - Vector2(6.5, 0), at + Vector2(6.5, 0), RED, 9)
	var line := PackedVector2Array()
	for i: int in 25:
		var t := i / 24.0
		line.append(from.lerp(to, t) + Vector2(0, lerpf(58, 7, pull) * 4 * t * (1 - t)))
	c.draw_polyline(line, RED, 9, true)
	for i: int in range(3, 24, 6):
		c.draw_colored_polygon([line[i] + Vector2(-9, 3), line[i] + Vector2(9, 3), line[i] + Vector2(0, 24)], BRASS if i % 4 == 1 else BLUE)
	var end := to + Vector2(12 + 34 * pull, 10 + 20 * pull)
	bar(c, to, end, 9, RED)
	dot(c, end + Vector2(8, 3), 11, SKIN)


## A tap goes down through the ice and comes back up. What the pickup hears is drawn on the paper to the right.
static func echo(c: HandWork.Bench, value: float) -> void:
	ground(c, BLUE.lightened(0.55))
	ground(c, CLAY, Rect2(0, HIGH - 20, c.size.x, 20))
	var middle := minf(c.size.x * 0.46, 230)
	var plate := Vector2(44, 32)
	var pickup := Vector2(middle - 40, 32)
	var rock := Vector2(middle / 2, HIGH - 22)
	bar(c, Vector2(8, 38), Vector2(middle, 38), 7, SNOW)
	bar(c, plate - Vector2(17, 0), plate + Vector2(17, 0), 9, INK)
	bar(c, pickup, pickup - Vector2(0, 17), 17, RED)
	var paper := Rect2(middle + 14, 10, c.size.x - middle - 24, HIGH - 42)
	ground(c, CREAM, paper)
	var bumps := PackedVector2Array()
	var trip := value / c.place.x
	for i: int in 121:
		var at := i / 120.0 * c.place.y
		var beat := 0.0
		for hit: float in [0.0, c.place.x]:
			beat += exp(-pow((at - hit - 0.35) * 5, 2)) * sin((at - hit) * 18)
		if at <= value:
			bumps.append(Vector2(paper.position.x + 10 + (paper.size.x - 20) * i / 120.0, paper.get_center().y - 30 * beat))
	if bumps.size() > 1:
		c.draw_polyline(bumps, INK, 3, true)
	if value <= 0:
		bar(c, plate + Vector2(8, -18), plate + Vector2(30, -26), 6, BRASS)
		return
	bar(c, plate + Vector2(4, -9), plate + Vector2(28, -11), 6, BRASS)
	var down := plate.lerp(rock, minf(trip * 2, 1))
	c.draw_dashed_line(plate, down, INK, 2, 6)
	if trip > 0.5:
		var up := rock.lerp(pickup, minf(trip * 2 - 1, 1))
		c.draw_dashed_line(rock, up, INK, 2, 6)
		down = up
	dot(c, down, 9, RED)


## The pickup in loose snow. It falls to the left by itself, and a push too far sends it to the right.
static func pickup(c: HandWork.Bench, value: float) -> void:
	ground(c, BLUE.lightened(0.55))
	var foot := Vector2(c.size.x / 2, 100)
	var up := Vector2.UP.rotated(clampf((value - (c.place.x + c.place.y) / 2) / 75, -0.8, 0.8))
	bar(c, foot, foot + up * 62, 34, RED)
	bar(c, foot + up * 60, foot + up * 66, 24, BRASS)
	dot(c, foot + up * 42 + up.orthogonal() * 24, 13, SKIN)
	dot(c, foot + up * 42 - up.orthogonal() * 24, 13, SKIN)
	ground(c, SNOW, Rect2(0, 92, c.size.x, HIGH - 92))


## The chalk mark comes down once in every turn.
static func roll(c: HandWork.Bench, value: float) -> void:
	var t := SpeedingQuest.tape()
	ground(c, SAND)
	ground(c, CLAY, Rect2(0, 94, c.size.x, HIGH - 94))
	var step: float = (c.size.x - 60) / t.roll.top
	for i: int in int(t.turns):
		c.draw_rect(Rect2(30 + i * step, 100, step - 2, 11), BRASS if i % 2 else CREAM)
	for i: int in floori(value + 0.04) + 1:
		if i <= int(t.turns):
			bar(c, Vector2(30 + i * step, 94), Vector2(30 + i * step, 98), 5, Color.WHITE)
	_tire(c, Vector2(30 + value * step, 64), 30, value * TAU)
	text(c, SP811.integer(floori(value + 0.04)) + " of " + SP811.integer(int(t.turns)), Vector2(c.size.x / 2, 17), INK, 20)


## Nana's cart passes the ship's landing. The stones show how fast it goes.
static func drive(c: HandWork.Bench, value: float) -> void:
	ground(c, SAND.lightened(0.3))
	var room := c.size.x - 128
	oval(c, Vector2(room * 0.25, 88), Vector2(room * 0.34, 30), 0, SAND.darkened(0.06))
	oval(c, Vector2(room * 0.8, 90), Vector2(room * 0.3, 22), 0, SAND.darkened(0.12))
	ground(c, CLAY, Rect2(0, 92, c.size.x, HIGH - 92))
	c.set_meta(&"road", float(c.get_meta(&"road", 0.0)) + value * c.get_process_delta_time() * 7)
	var road: float = c.get_meta(&"road")
	for i: int in 5:
		oval(c, Vector2(fposmod(i * room * 0.24 - road, room * 1.2) - 10, 112 + i % 2 * 7), Vector2(9, 4), 0, CLAY.darkened(0.18))
	var at := Vector2(room * 0.5, 70 + sin(road * 0.08) * minf(value / 20, 1.5))
	ground(c, BRASS, Rect2(at + Vector2(-46, -6), Vector2(92, 26)))
	ground(c, CREAM, Rect2(at + Vector2(-48, -2), Vector2(96, 6)))
	bar(c, at + Vector2(-34, -8), at + Vector2(-40, -36), 15, RED)
	bar(c, at + Vector2(-30, -8), at + Vector2(-8, -8), 14, RED)
	bar(c, at + Vector2(24, -6), at + Vector2(14, -25), 5, INK)
	for x: float in [-28, 28]:
		_tire(c, Vector2(at.x + x, 88), 17, road / 17)
	gauge(c, Vector2(c.size.x - 64, HIGH / 2), 58, SpeedingQuest.tape().drive.top, SP811.integer(roundi(value)) + " km/h")

## Gerald's pot on the kitchen scale. The can only tips while somebody pours.
static func gerald(c: HandWork.Bench, value: float, pouring: bool, up: bool) -> void:
	ground(c, Lamps.NAVY)
	var x := c.size.x * (0.4 if pouring else 0.5)
	oval(c, Vector2(x, 20), Vector2(70, 9), 0, Color(PINK, 0.35))
	ground(c, STEEL, Rect2(x - 62, 112, 124, 14))
	ground(c, CLAY, Rect2(x - 25, 82, 50, 31))
	ground(c, CLAY.lightened(0.2), Rect2(x - 30, 76, 60, 11))
	_pea(c, Vector2(x, 77), not up)
	if not pouring:
		return
	var can := Vector2(x - 84, 40 if value > 0.0 else 84)
	if value > 0.0:
		bar(c, can + Vector2(38, -8), Vector2(x - 16, 76), 4, BLUE.lightened(0.35))
	bar(c, can, can + Vector2(36, -8 if value > 0.0 else -22), 8, BLUE)
	ground(c, BLUE, Rect2(can - Vector2(26, 18), Vector2(40, 38)))
	gauge(c, Vector2(c.size.x - 70, HIGH / 2), 58, GeraldQuest.tune().pour.top, SP811.integer(roundi(value)) + " g")


## Everything from the warming shelf, with what the thermometer said about it.
static func supper(c: Control, _value: float, found: int) -> void:
	ground(c, CREAM)
	ground(c, WOOD, Rect2(0, 92, c.size.x, c.size.y - 92))
	var shine := STEEL.lightened(0.45)
	for i: int in 5:
		var thing: int = SilverBowlQuest.THINGS.keys()[i]
		var at := Vector2(c.size.x * (i + 0.5) / 5, 92)
		match thing:
			0:
				oval(c, at - Vector2(0, 18), Vector2(33, 20), 0, shine)
				c.draw_rect(Rect2(at - Vector2(34, 40), Vector2(68, 20)), CREAM)
				oval(c, at - Vector2(0, 21), Vector2(33, 6), 0, CLAY)
			SilverBowlQuest.SPOON:
				bar(c, at + Vector2(32, -5), at + Vector2(-8, -7), 5, shine)
				oval(c, at + Vector2(-18, -8), Vector2(15, 8), 0, shine)
			SilverBowlQuest.TEAPOT:
				c.draw_arc(at + Vector2(-24, -20), 11, PI * 0.5, PI * 1.5, 12, shine, 5, true)
				bar(c, at + Vector2(18, -14), at + Vector2(35, -31), 7, shine)
				oval(c, at - Vector2(0, 19), Vector2(25, 19), 0, shine)
				dot(c, at - Vector2(0, 40), 4, shine)
			SilverBowlQuest.CROCK:
				ground(c, CLAY, Rect2(at - Vector2(24, 36), Vector2(48, 36)))
				ground(c, CLAY.darkened(0.15), Rect2(at - Vector2(28, 42), Vector2(56, 11)))
			SilverBowlQuest.CUP:
				ground(c, WOOD.darkened(0.3), Rect2(at - Vector2(17, 32), Vector2(34, 32)))
		if SilverBowlQuest.shiny(thing):
			dot(c, at + Vector2(-12, -12), 3, Color.WHITE)
		var said := "?"
		if found & (1 << thing):
			said = SilverBowlQuest.line("reads_shiny" if SilverBowlQuest.shiny(thing) else "reads_dull")
		text(c, said, Vector2(at.x, 22), INK, 20)

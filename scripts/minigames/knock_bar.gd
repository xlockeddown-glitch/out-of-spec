class_name KnockBar
extends RefCounted

const RINGS := ["wide", "twin", "skip", "drip"]
const MORE := 10
const DRIP := 25
const WAIT := 180
const OVER := "That turn is over."

# The first digit of each row is the pebble. Only misses may repeat.
static func seams(world: int, day: int, slot: int, level: int, mode: int) -> Array[String]:
	var rows: Array[String] = []
	if mode == MinigameSettings.Mode.OFF:
		return rows
	var sizes: Array = [3, 4, 4] if level >= DRIP else ([4, 4] if level >= MORE else [3, 3])
	var kinds := 4 if level >= DRIP else 3
	var base := ZoneDepth.stream(world, "seams", slot, day)
	for i: int in sizes.size():
		var count: int = sizes[i]
		if mode != MinigameSettings.Mode.STANDARD:
			count = 3 if mode == MinigameSettings.Mode.RELAXED else 4
		var note := ZoneDepth.draw(base, 10 * i, kinds)
		var hit := ZoneDepth.draw(base, 10 * i + 1, count)
		var row := str(note)
		var first := ZoneDepth.draw(base, 10 * i + 2, kinds - 1)
		for bump: int in count:
			row += str(note if hit == bump else (note + 1 + first % (kinds - 1)) % kinds)
			first += int(hit != bump)
		rows.append(row)
	return rows

static func picks(rows: Array[String]) -> int:
	var answer := 0
	for row: String in rows:
		answer = answer * 10 + row.find(row[0], 1)
	return answer

# Soft stone strikes. A long tail, a pair, a skitter, a falling drop, wood, wedge and split.
static var _sounds: Dictionary[int, AudioStreamWAV] = {}

static func sound(id: int) -> AudioStreamWAV:
	if id in _sounds:
		return _sounds[id]
	var beats: Array = [[0], [0, 110], [0, 65, 225], [0, 290], [0], [0, 38], [0, 54, 123, 194]][id]
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 16000
	var data := PackedByteArray()
	data.resize(24000)
	for i: int in data.size() / 2:
		var value := 0.0
		for j: int in beats.size():
			var t := float(i - beats[j] * 16) / wave.mix_rate
			if t < 0:
				continue
			var pitch: float = [460, 650, 535, 780, 145, 305, 395][id]
			var phase := TAU * t * (pitch + (-285 if id == 3 else 49) * j)
			var decay: float = [6, 19, 23, 14, 48, 32, 11][id]
			value += minf(t * 650, 1) * exp(-t * decay) * (sin(phase) + 0.31 * sin(phase * 2.71))
		data.encode_s16(2 * i, int(value * 6600))
	wave.data = data
	_sounds[id] = wave
	return wave


# The sand and stone keep their draw commands between taps. Only the pressed
# pearl moves. The little hammer pivots on its own canvas item.
class Picture extends Control:
	const SAND := KnockStonesView.SAND
	const CREAM := ScopeTheme.ENAMEL_TOP
	const LIGHT := ScopeTheme.INK
	const TAPS := [1.35, 1.87, 2.4]
	var clay: Color
	var count := 0
	var seam := false
	var item := -1
	var hammer := Control.new()
	# The little stone rolls between the hammer and the two big halves.
	var tiny := Control.new()
	var front := Control.new()
	var moment := 0.0
	var _on: CanvasItem = self
	var _shades: Dictionary[Color, GradientTexture2D] = {}
	var _round := PackedVector2Array()
	var _crown := PackedVector2Array()
	var _body_shape := PackedVector2Array()

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		for layer: Control in [hammer, tiny, front]:
			layer.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(layer)
			layer.hide()
		hammer.draw.connect(_hammer)
		tiny.draw.connect(_onto.bind(tiny, _little))
		front.draw.connect(_onto.bind(front, _halves))
		for i: int in 48:
			_round.append(Vector2.from_angle(i * TAU / 48))

		# A flattened foot and a higher shoulder on the left. The belly curves
		# down over the cream layer instead of following the outer edge.
		var crown := PackedVector2Array()
		var foot := PackedVector2Array()
		var band := PackedVector2Array()
		for i: int in 41:
			var a := PI * i / 40
			var x := -cos(a)
			var y := maxf(0, sin(a))
			crown.append(Vector2(x, -pow(y, 0.77) * (1 - 0.12 * x)))
			foot.append(Vector2(-x, pow(y, 0.65)))
			band.append(Vector2(-x, 0.53 * y - 0.08 * x * y))
		_body_shape = crown + foot
		_crown = crown + band

	# The same light falls across the shoulder of each stone, pearl and gem.
	func _shade(tint: Color) -> GradientTexture2D:
		if tint not in _shades:
			var shade := GradientTexture2D.new()
			shade.width = 128
			shade.height = 128
			shade.fill = GradientTexture2D.FILL_RADIAL
			shade.fill_from = Vector2(0.33, 0.24)
			shade.fill_to = Vector2(0.86, 0.77)
			shade.gradient = Gradient.new()
			shade.gradient.colors = PackedColorArray([tint.lightened(0.35), tint, tint.darkened(0.34)])
			shade.gradient.offsets = PackedFloat32Array([0.0, 0.54, 1.0])
			_shades[tint] = shade
		return _shades[tint]

	func _onto(canvas: CanvasItem, art: Callable) -> void:
		_on = canvas
		art.call()
		_on = self

	func _oval(p: Vector2, r: Vector2, color: Color) -> void:
		_on.draw_colored_polygon(Transform2D(0, r, 0, p) * _round, color)

	func _paint(p: Vector2, r: Vector2, tint: Color, shape: PackedVector2Array) -> void:
		var uv := Transform2D(0, Vector2.ONE * 0.5, 0, Vector2.ONE * 0.5) * shape
		_on.draw_colored_polygon(Transform2D(0, r, 0, p) * shape, Color.WHITE, uv, _shade(tint))

	func pearl(canvas: Control, p: Vector2, radius: float) -> void:
		var extent := Vector2.ONE * radius
		canvas.draw_circle(p + Vector2(0.07, 0.11) * radius, radius * 1.05, clay.darkened(0.49), true, -1, true)
		canvas.draw_colored_polygon(Transform2D(0, extent, 0, p) * _round, Color.WHITE,
			Transform2D(0, Vector2.ONE * 0.5, 0, Vector2.ONE * 0.5) * _round, _shade(CREAM))
		canvas.draw_circle(p - extent * 0.35, radius * 0.18, LIGHT, true, -1, true)
		canvas.draw_circle(p - Vector2(0.08, 0.55) * radius, radius * 0.07, LIGHT, true, -1, true)

	func _sand(p: Vector2, r: Vector2) -> void:
		_oval(p + Vector2.DOWN * 4, r, SAND.darkened(0.22))
		_oval(p, r, SAND.lightened(0.32))
		_oval(p, r * Vector2(0.96, 0.86), SAND)
		for i: int in 24:
			var a := i * 2.4
			var q := p + Vector2(cos(a), sin(a)) * r * (0.74 + 0.055 * (i % 4))
			_oval(q, Vector2(2 + i % 3, 1.6), SAND.lightened(0.45) if i % 2 else SAND.darkened(0.17))
		for side: int in [-1, 1]:
			var rock := p + Vector2(side * r.x * 0.84, r.y * 0.21)
			for j: int in 2:
				var q := rock + Vector2(side * j * 14, -j * 6)
				var v := Vector2(9, 6) / (j + 1)
				_oval(q + Vector2(2, 2), v, SAND.darkened(0.24))
				_paint(q, v, SAND.lightened(0.48), _round)

	func _draw() -> void:
		if size.y < 1:
			return
		var gap := size.x / (count + 1)
		var inset := gap if count > 0 and item < 0 else 0.0
		var p := Vector2((size.x + inset) * 0.5, size.y * 0.74 - 3)
		var w := (size.x - inset) * 0.49
		_sand(p, Vector2(w, size.y * 0.23))
		if item < 0:
			_body(p, w)
		else:
			_open(p, w)

	func _body(p: Vector2, w: float) -> void:
		var r := Vector2(w * 0.82, size.y * 0.424)
		var mid := p - Vector2.DOWN * r.y * 0.64
		_oval(p + Vector2.RIGHT * 8, r * Vector2(1.04, 0.44), SAND.darkened(0.27))
		_oval(p, r * Vector2(0.91, 0.38), SAND.darkened(0.39))
		_paint(mid + Vector2.DOWN * 3, r, clay.darkened(0.42), _body_shape)
		_paint(mid, r, CREAM, _body_shape)
		_paint(mid, r, clay.lerp(KnockStones.FINDS[2][2], 0.22), _crown)
		_oval(mid - r * Vector2(0.52, 0.08), r * Vector2(0.07, 0.048), clay.lightened(0.39))
		for i: int in 9:
			var a := PI * (i + 0.5) / 9
			var spot := mid + r * Vector2(cos(a) * 0.96, sin(a) * (0.74 + 0.06 * sin(i * 5)))
			_paint(spot, Vector2(0.11, 0.084) * r.y, clay, _round)
		if seam:
			var line := PackedVector2Array()
			for i: int in 13:
				var x := (i - 6) / 8.0
				line.append(mid + r * Vector2(x, 0.42 - 0.34 * x * x - 0.11 * (i % 2)))
			draw_polyline(line, LIGHT, 3, true)
		if not count:
			for i: int in [-1, 0, 1]:
				pearl(self, mid + r * Vector2(i * 0.51, -0.66 + absf(i) * 0.13), r.y * 0.42)

	func _fit() -> float:
		return minf(size.x * 0.49 / 286, size.y / 248)

	func _open(p: Vector2, w: float) -> void:
		var scale_fit := _fit()
		for side: int in [-1, 1]:
			var at := p + Vector2(side * w * 0.60, -29 * scale_fit)
			_oval(at + Vector2(7, 21) * scale_fit, Vector2(92, 27) * scale_fit, SAND.darkened(0.31))
		var center := p - Vector2.DOWN * 67 * scale_fit
		var foot := Vector2(-24, 78) if item == 9 else Vector2(0, 97)
		_oval(center + foot * scale_fit, Vector2(34 if item == 9 else 62, 11) * scale_fit, SAND.darkened(0.25))
		draw_set_transform(center, 0, Vector2.ONE * scale_fit)
		var tint: Color = KnockStones.FINDS[item][2]
		_find(tint)
		if item >= 4:
			_star(Vector2(51, -88 if item == 9 else -61), 16)
		if item >= 7:
			_star(Vector2(60, -2) if item == 9 else Vector2(-64, 19), 10)
		front.show()
		front.queue_redraw()
		if item == 9:
			reveal(moment)

	func _halves() -> void:
		var scale_fit := _fit()
		for side: int in [-1, 1]:
			var at := Vector2(size.x * (0.5 + side * 0.294), size.y * 0.74 - 3 - 29 * scale_fit)
			front.draw_set_transform(at, side * 0.21, Vector2.ONE * scale_fit)
			_half()

	# How far the little stone has rolled (0 to 1), how hard the hammer is
	# down, how many taps have landed, and how far the halves have parted.
	static func little(t: float) -> Dictionary:
		return {"roll": smoothstep(0.22, 1.12, t), "taps": int(t >= TAPS[0]) + int(t >= TAPS[1]),
			"hit": 1 - smoothstep(0, 0.22, minf(absf(t - TAPS[0]), absf(t - TAPS[1]))),
			"split": smoothstep(TAPS[2] - 0.04, TAPS[2] + 0.2, t)}

	func _trip() -> float:
		return 20 + size.x * 0.294 / _fit()

	func reveal(t: float) -> void:
		var old := little(moment)
		var now := little(t)
		moment = t
		var scale_fit := _fit()
		# No room yet. The first drawing places everything.
		if scale_fit <= 0:
			return
		var center := Vector2(size.x * 0.5, size.y * 0.74 - 3 - 67 * scale_fit)
		hammer.show()
		hammer.position = center + Vector2(-36, 68) * scale_fit
		hammer.scale = Vector2.ONE * 0.8 * scale_fit
		hammer.rotation = lerpf(0.12, 0.9, now.hit)
		# It starts out of sight behind the big half on the left.
		tiny.show()
		tiny.position = center + Vector2(42 - _trip() * (1 - now.roll), 94) * scale_fit
		tiny.scale = Vector2(1 + 0.1 * now.hit, 1 - 0.13 * now.hit) * scale_fit
		if old.roll != now.roll or old.taps != now.taps or old.split != now.split:
			tiny.queue_redraw()

	# Drawn from its foot, so a tap squashes it into the sand.
	func _little() -> void:
		var now := little(moment)
		_oval(Vector2(4, -1), Vector2(22 + 16 * now.split, 6), SAND.darkened(0.31))
		if now.split > 0:
			for side: int in [-1, 1]:
				tiny.draw_set_transform(Vector2(side * 18 * now.split, -13), side * 0.21 * now.split, Vector2.ONE * 0.2)
				_half()
			return
		var mid := Vector2(0, -19)
		_paint(mid, Vector2.ONE * 20, clay.darkened(0.42), _round)
		_paint(mid, Vector2.ONE * 18.5, clay, _round)
		# The light stays put. Only the band and the specks turn.
		tiny.draw_set_transform(mid, _trip() * (now.roll - 1) / 19, Vector2.ONE)
		var band := PackedVector2Array()
		for i: int in 13:
			var x := (i - 6) / 6.0
			band.append(Vector2(17 * x, 2 + 6 * (1 - x * x)))
		tiny.draw_polyline(band, CREAM.darkened(0.2), 7, true)
		tiny.draw_polyline(band, CREAM, 5, true)
		for q: Vector2 in [Vector2(-8, -6), Vector2(3, -11), Vector2(9, -3)]:
			_oval(q, Vector2(2.4, 1.9), clay.lightened(0.39))
		if now.taps:
			var crack := PackedVector2Array()
			for i: int in 3 + 3 * now.taps:
				crack.append(Vector2(3 if i % 2 else -2, -18 + 4 * i))
			tiny.draw_polyline(crack, clay.darkened(0.6), 2, true)

	func _half() -> void:
		_paint(Vector2.ZERO, Vector2(86, 65), clay, _round)
		_oval(Vector2(0, -26), Vector2(83, 49), clay.darkened(0.29))
		_paint(Vector2(0, -31), Vector2(83, 48), CREAM, _round)
		_oval(Vector2(0, -33), Vector2(69, 37), clay.darkened(0.6))
		_oval(Vector2(0, -27), Vector2(61, 29), clay.darkened(0.42))
		for i: int in 8:
			_oval(Vector2(43 * cos(i * 1.8), -27 + 15 * sin(i * 1.8)), Vector2(4, 3), clay.darkened(0.19))
		for i: int in 12:
			var a := i * TAU / 12
			var q := Vector2(cos(a) * 58, -31 + sin(a) * 28)
			var h := (26 - 12 * sin(a)) * (1 + 0.18 * sin(i * 5))
			_shard(q, Vector2(cos(a) * 8, -h), 10, ScopeTheme.SKILL_GROUPS.Lab.lightened(0.4))
		for i: int in [-1, 0, 1]:
			_paint(Vector2(42 * i, 37 - absf(i) * 8), Vector2(6, 5), clay.lightened(0.29), _round)

	func _shard(base: Vector2, axis: Vector2, width: float, tint: Color) -> void:
		var side := axis.normalized().orthogonal() * width
		var tip := base + axis
		var mid := base + axis * 0.64
		var face := PackedVector2Array([base - side, mid - side, tip, mid + side, base + side])
		_on.draw_colored_polygon(face, tint)
		_on.draw_colored_polygon(PackedVector2Array([base, mid, tip, mid + side, base + side]), tint.darkened(0.26))
		_on.draw_colored_polygon(PackedVector2Array([mid - side, tip, mid]), tint.lightened(0.65))
		_on.draw_polyline(face, tint.darkened(0.43), 1.6, true)

	func _star(p: Vector2, r: float) -> void:
		var shape := PackedVector2Array()
		for i: int in 8:
			shape.append(p + Vector2.from_angle(i * PI / 4) * r * (1 if i % 2 == 0 else 0.28))
		draw_colored_polygon(shape, LIGHT)
		shape.append(shape[0])
		draw_polyline(shape, ScopeTheme.GOLD, 2, true)

	func _find(tint: Color) -> void:
		match item:
			0, 1:
				var n := 1 if item == 0 else 2
				for i: int in range(-n, n + 1):
					_shard(Vector2(14 * i, 49), Vector2(19 * i, -114 + absf(i) * 25), 21 if n == 1 else 13, tint)
				_paint(Vector2(0, 48), Vector2(41, 11), tint, _round)
			2:
				for q: Vector2 in [Vector2(-30, 0), Vector2(30, 0), Vector2(0, -50)]:
					var x := Vector2(30, 14)
					var y := Vector2(-30, 14)
					var z := Vector2(0, 36)
					draw_colored_polygon(PackedVector2Array([q, q + x, q + x + y, q + y]), tint.lightened(0.44))
					for side: Vector2 in [x, y]:
						var edge := q + x + y
						var face := tint.darkened(0.3) if side == x else tint
						draw_colored_polygon(PackedVector2Array([q + side, edge, edge + z, q + side + z]), face)
					draw_polyline(PackedVector2Array([q + y, q + x + y, q + x]), LIGHT, 2, true)
			3:
				for i: int in [2, -2, 1, -1, 0]:
					var axis := Vector2.UP.rotated(i * 0.35)
					var mid := Vector2(0, 37) + axis * 43
					var shape := Transform2D(i * 0.35, Vector2(17, 49), 0, mid) * _round
					draw_colored_polygon(shape, tint.lightened(0.1 * (i + 2)))
					shape.append(shape[0])
					draw_polyline(shape, tint.darkened(0.26), 3, true)
			4:
				for i: int in 4:
					var mid := Vector2(0, 30 - 20 * i)
					var r := Vector2(58 - i * 11, 24)
					_oval(mid + Vector2.DOWN * 5, r, tint.darkened(0.32))
					_paint(mid, r, tint.lightened(i * 0.14), _round)
			5:
				for q: Vector2 in [Vector2(-28, 15), Vector2(25, 23), Vector2(4, -28)]:
					_oval(q + Vector2.DOWN * 5, Vector2.ONE * 30, tint.darkened(0.42))
					_paint(q, Vector2.ONE * 30, tint, _round)
					draw_arc(q, 22, 0, TAU, 40, tint.lightened(0.52), 3, true)
					for side: int in [-1, 1]:
						draw_circle(q + Vector2(side * 8, 0), 4, tint.darkened(0.6))
			6:
				var crown := PackedVector2Array([Vector2(-46, 36), Vector2(-62, -34), Vector2(-26, -6),
					Vector2(0, -55), Vector2(26, -6), Vector2(62, -34), Vector2(46, 36)])
				draw_colored_polygon(crown, tint)
				draw_polyline(crown, tint.darkened(0.4), 4, true)
				draw_line(Vector2(-47, 32), Vector2(47, 32), tint.darkened(0.3), 14, true)
				_shard(Vector2(0, 16), Vector2(0, -32), 9, CREAM)
			7:
				var drop := PackedVector2Array([Vector2(0, -1.55)])
				for i: int in 41:
					drop.append(Vector2.from_angle(lerpf(-0.65, PI + 0.65, i / 40.0)))
				var p := Vector2(0, 12)
				var r := Vector2.ONE * 46
				_paint(p, r, tint, drop)
				drop.append(drop[0])
				draw_polyline(Transform2D(0, r, 0, p) * drop, ScopeTheme.GOLD, 4, true)
				_oval(Vector2(-21, -4), Vector2(7, 12), LIGHT)
				_oval(Vector2(-31, 14), Vector2(3, 4), LIGHT)
			8:
				var star := PackedVector2Array()
				for i: int in 10:
					star.append(Vector2.UP.rotated(i * PI / 5) * (65 if i % 2 == 0 else 32))
				for i: int in 10:
					draw_colored_polygon(PackedVector2Array([star[i - 1], star[i], Vector2.ZERO]),
						tint.darkened(0.22) if i % 2 else tint.lightened(0.28))
			9:
				_star(Vector2(-59, -67), 12)

	func _hammer() -> void:
		var wood := ScopeTheme.TERRA.lerp(ScopeTheme.GOLD, 0.38)
		var edge := ScopeTheme.CARD_WARN
		var metal: Color = KnockStones.FINDS[9][2]
		var handle := Rect2(-11, -95, 22, 108)
		hammer.draw_style_box(ScopeTheme.box(wood, edge, 3, 10), handle)
		hammer.draw_line(Vector2(-4, -66), Vector2(-4, -14), wood.lightened(0.44), 4, true)
		var head := Rect2(-51, -119, 102, 53)
		hammer.draw_style_box(ScopeTheme.box(metal, edge, 4, 16), head)
		hammer.draw_style_box(ScopeTheme.box(metal.darkened(0.21), edge, 0, 9), Rect2(-45, -84, 90, 13))
		for x: int in [-52, 30]:
			hammer.draw_style_box(ScopeTheme.box(metal, edge, 3, 9), Rect2(x, -122, 22, 58))
		hammer.draw_line(Vector2(-24, -108), Vector2(13, -108), LIGHT, 5, true)
		hammer.draw_circle(Vector2(0, -90), 9, edge, true, -1, true)
		hammer.draw_circle(Vector2(0, -91), 6, clay.lightened(0.28), true, -1, true)

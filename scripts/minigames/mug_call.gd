class_name MugCall
extends RefCounted

const ASK := ["The shape?", "The handle?", "What's on it?", "Underneath?"]
const FEATURES := [["tall", "squat", "tapered"], ["loop", "square", "double"], ["stripe", "leaf", "rocket"], ["star", "line", "circle"]]
const SIZE_ASK := "Small like this one?"
const SIZES := ["small", "normal", "huge"]
const SCALE := {"small": 0.72, "normal": 1.0, "huge": 1.15}
const TIERS := ["common", "uncommon", "rare", "legendary"]
const UNAIDED := 10
const SHARED := 25
const WAIT := 180
# Mugs closer in drawn height than this count as the same size.
const NEAR := 0.03
# Mugs sit CELL either side of their middle, and the picture ends there too.
const CELL := 0.23
const STEP := 0.46
const EDGE_SLACK := 0.003
const LATER := "They'll ring again."

static func free_clue(level: int, mode: int) -> bool:
	return mode == MinigameSettings.Mode.RELAXED or (mode == MinigameSettings.Mode.STANDARD and level < UNAIDED)

static func picks(row: Dictionary, mode: int) -> int:
	var result := 0
	if mode != MinigameSettings.Mode.OFF:
		for person: Dictionary in row.calls:
			result = result * 10 + int(person.right)
	return result

static func valid(row: Dictionary) -> bool:
	if row.rarity not in TIERS or row.mugs.size() != (3 if row.rarity == "common" else 4) or row.calls.size() != (2 if row.rarity == "rare" else 1):
		return false
	var sizes: Array = row.get("sizes", [])
	if not sizes.is_empty() and (sizes.size() != row.mugs.size() or sizes.any(func(s: String) -> bool: return s not in SIZES) or sizes.all(func(s: String) -> bool: return s == sizes[0])):
		return false
	for i: int in row.mugs.size():
		var mug: Array = row.mugs[i]
		if mug.size() != ASK.size() or range(row.mugs.size()).any(func(j: int) -> bool: return j != i and row.mugs[j] == mug and (sizes.is_empty() or sizes[j] == sizes[i])):
			return false
		for f: int in ASK.size():
			if mug[f] not in FEATURES[f]:
				return false
		if not sizes.is_empty() and range(row.mugs.size()).any(func(j: int) -> bool: return j != i and row.mugs[j] == mug and absf(drawn(row, i) - drawn(row, j)) < NEAR + 0.01):
			return false
	for person: Dictionary in row.calls:
		var words: Dictionary = person.get("size", {})
		if sizes.is_empty() != words.is_empty() or (not words.is_empty() and (words.size() != 3 or ["same", "less", "more"].any(func(k: String) -> bool: return str(words.get(k, "")).is_empty()))):
			return false
		if not (person.right is float or person.right is int) or int(person.right) != person.right or person.right < 1 or person.right > row.mugs.size() or person.answers.size() != ASK.size():
			return false
		var expected: Array = row.mugs[int(person.right) - 1]
		for feature: String in expected:
			if not person.answers.has(feature):
				return false
	return row.calls.size() == 1 or (row.calls[0].right != row.calls[1].right and row.calls[0].caller != row.calls[1].caller)

# How tall a mug is drawn, the one thing every size answer is judged by.
static func scale_of(row: Dictionary, i: int) -> float:
	var s: float = SCALE[row.sizes[i]] if row.has("sizes") else 1.0
	if row.rarity == "legendary" and int(row.calls[0].right) == i + 1:
		s *= 1.28
	return s

static func drawn(row: Dictionary, i: int) -> float:
	return MugTraysView.height(row.mugs[i][0]) * scale_of(row, i)

# How the caller's mug compares with the one in your hand: same, less or more.
static func compare(row: Dictionary, mine: int, held: int) -> String:
	var gap := drawn(row, mine) - drawn(row, held)
	return "same" if absf(gap) < NEAR else ("less" if gap < 0 else "more")

# How far a drawn mug, handles included, reaches to the left and to the right of its middle.
static func reach(row: Dictionary, i: int) -> Vector2:
	var mug: Array = row.mugs[i]
	var r := MugTraysView.rim(mug[0])
	var mid := (r + MugTraysView.foot(mug[0])) * 0.5
	var out := r
	var left := r
	match mug[1]:
		"double":
			out = mid + 0.066 + 0.019
			left = out
		"loop":
			out = mid + 0.066 + 0.019
		"square":
			out = 1.63 * mid + 0.019
	var s := scale_of(row, i)
	return Vector2(left, maxf(out, r)) * s

# Where each mug stands across the picture. A last or first mug whose handle would pass
# the edge slides in, so nothing is cut off.
static func spots(row: Dictionary) -> Array[float]:
	var n: int = row.mugs.size()
	var at: Array[float] = []
	for i: int in n:
		at.append((i - 0.5 * (n - 1)) * STEP)
	var first := reach(row, 0).x
	var last := reach(row, n - 1).y
	if first > CELL + EDGE_SLACK:
		at[0] += first - CELL
	if last > CELL + EDGE_SLACK:
		at[n - 1] -= last - CELL
	return at

static func relation(row: Dictionary, person: Dictionary, held: int) -> String:
	return compare(row, int(person.right) - 1, held)

static func _tier(world: int, day: int, slot: int) -> String:
	var roll := ZoneDepth.draw(ZoneDepth.stream(world, "mugs", slot, day), 0, 100)
	for name: String in TIERS:
		roll -= int(Fishing.rarity_weight(name))
		if roll < 0:
			return name
	return "legendary"

static func _quiet(world: int, day: int, tier: String) -> bool:
	for slot: int in MugTrays.COUNT:
		if _tier(world, day, slot) == tier:
			return false
	return true

# Take opposite ends of the same deck on consecutive days. With eight
# cases, even four draws leave four fresh ones. An isolated day can use
# any part of a shorter deck without having to replay the farm's history.
static func deal(world: int, day: int, tray: int) -> Dictionary:
	var tier := _tier(world, day, tray)
	var index := 0
	for slot: int in tray:
		if _tier(world, day, slot) == tier:
			index += 1
	var deck := DataManager.get_records(&"mug_cases").filter(func(row: Dictionary) -> bool: return row.rarity == tier)
	if deck.is_empty():
		return {}
	var start := ZoneDepth.stream(world, tier, 0, 0)
	if deck.size() >= 8:
		index = (index + ZoneDepth.draw(start, day, 4)) % 4
	elif _quiet(world, day - 1, tier) and _quiet(world, day + 1, tier):
		index += ZoneDepth.draw(start, day, deck.size())
	if day % 2:
		index = deck.size() - 1 - index
	return deck[posmod(start + index, deck.size())]

# Bell, lift, turn, dull clink and bright clink.
static var _sounds: Dictionary[int, AudioStreamWAV] = {}

static func sound(id: int) -> AudioStreamWAV:
	if id not in _sounds:
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = 16000
		var data := PackedByteArray()
		data.resize(19200)
		for i: int in data.size() / 2:
			var t := float(i) / wave.mix_rate
			var pitch: float = [1160, 370, 510, 286, 835][id]
			var phase := TAU * t * (pitch + (310 * t if id == 1 else 0.0))
			var decay: float = [8, 25, 15, 28, 12][id]
			var strike := sin(phase) + 0.36 * sin(phase * 2.63) + 0.21 * sin(phase * 1.53)
			data.encode_s16(i * 2, int(5200 * minf(1, t * 840) * exp(-decay * t) * strike))
		wave.data = data
		_sounds[id] = wave
	return _sounds[id]

# Use the very same pottery as the farm, with one pivot through each belly.
class Picture extends TextureRect:
	var view := SubViewport.new()
	var cups: Array[Node3D] = []
	var flipped: Array[int] = []
	var spilled := false
	var _moving: Tween

	func build(row: Dictionary) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		expand_mode = EXPAND_IGNORE_SIZE
		stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
		var n: int = row.mugs.size()
		view.size = Vector2i(n * 256, 334)
		view.own_world_3d = true
		view.gui_disable_input = true
		view.transparent_bg = true
		view.msaa_3d = Viewport.MSAA_4X
		add_child(view)
		texture = view.get_texture()
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 0.6
		camera.environment = Environment.new()
		camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		camera.environment.ambient_light_color = PaperPanel.PAPER
		camera.environment.ambient_light_energy = 0.70
		view.add_child(camera)
		camera.position = Vector3(0, 1.2, 3.6)
		camera.look_at(Vector3.UP * 0.16)
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-42, -27, 0)
		light.light_energy = 0.74
		view.add_child(light)
		var board := Node3D.new()
		view.add_child(board)
		var at := MugCall.spots(row)
		RoundKit.node(board, "Tray", "call_tray%d_%s" % [n, row.id], func(k: RoundKit) -> void:
			k.box(Vector3(0.454 * n, 0.065, 0.53), MugTraysView.WOOD, Vector3.DOWN * 0.044, Vector3.ZERO, 0.115)
			k.box(Vector3(0.454 * n - 0.02, 0.04, 0.51), MugTraysView.HONEY, Vector3.DOWN * 0.02, Vector3.ZERO, 0.105)
			for i: int in n:
				k.ball(Vector3(0.36, 0.012, 0.36), PaperPanel.PAPER, Vector3(at[i], 0, 0)))
		for i: int in n:
			var pivot := Node3D.new()
			board.add_child(pivot)
			var cup := MugTraysView.make(pivot, row, i)
			var half := MugTraysView.height(row.mugs[i][0]) * cup.scale.y * 0.5
			pivot.position = Vector3(at[i], half, 0)
			cup.position.y = -half
			cups.append(pivot)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE

	func turn(i: int) -> void:
		if _moving and _moving.is_running():
			_moving.custom_step(1)
		var pivot := cups[i]
		if i in flipped:
			flipped.erase(i)
		else:
			flipped.append(i)
		var cup := pivot.get_child(0) as MeshInstance3D
		var pitch := -1.85 if i in flipped else 0.0
		var y := 0.18 if i in flipped else -cup.position.y
		var tiny := cup.get_child(0) as MeshInstance3D if cup.get_child_count() and not spilled else null
		spilled = spilled or tiny != null
		var tip := Vector3(-0.136, 0.006, 0.18)
		if GameSettings.reduced_effects():
			pivot.rotation.x = pitch
			pivot.position.y = y
			if tiny:
				tiny.reparent(pivot.get_parent())
				tiny.rotation = Vector3.ZERO
				tiny.position = Vector3(pivot.position.x, 0, 0) + tip
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			return
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_moving = create_tween().set_trans(Tween.TRANS_SINE)
		_moving.tween_property(pivot, "position:y", 0.27, 0.16)
		_moving.parallel().tween_property(pivot, "rotation:x", pitch, 0.31)
		_moving.tween_property(pivot, "position:y", y, 0.13)
		if tiny:
			tiny.reparent(pivot.get_parent())
			_moving.parallel().tween_property(tiny, "position", Vector3(pivot.position.x, 0, 0) + tip, 0.32)
			_moving.parallel().tween_property(tiny, "rotation:z", TAU, 0.32)
		_moving.tween_callback(view.set.bind("render_target_update_mode", SubViewport.UPDATE_ONCE))

static func clue(on: Control, feature: String) -> void:
	var ink := PaperPanel.INK
	on.draw_set_transform(on.size * 0.5, 0, Vector2.ONE * on.size.y / 44)
	on.draw_circle(Vector2.ZERO, 21, NotebookSticker.COLOURS[3], true, -1, true)
	match feature:
		"loop", "double", "square":
			for side: int in ([-1, 1] if feature == "double" else [1]):
				if feature == "square":
					on.draw_rect(Rect2(2, -9, 12, 18), ink, false, 3)
				else:
					on.draw_circle(Vector2(side * 6, 0), 9, ink, false, 3, true)
			on.draw_rect(Rect2(-6, -12, 12, 24), PaperPanel.PAPER)
			on.draw_rect(Rect2(-6, -12, 12, 24), ink, false, 2)
		"tall", "squat", "tapered":
			var h := 8 if feature == "squat" else 14
			var r := 13 if h == 8 else 10
			var b := 5 if feature == "tapered" else r
			on.draw_polyline(PackedVector2Array([Vector2(-r, -h), Vector2(-b, h), Vector2(b, h), Vector2(r, -h), Vector2(-r, -h)]), ink, 3, true)
		"stripe":
			on.draw_rect(Rect2(-12, -11, 24, 22), ink, false, 2)
			on.draw_line(Vector2(-12, 0), Vector2(12, 0), ink, 6)
		"leaf":
			on.draw_set_transform(on.size * 0.5, 0.7, Vector2(0.58, 1) * on.size.y / 44)
			on.draw_circle(Vector2.ZERO, 14, ink, true, -1, true)
			on.draw_line(Vector2(0, 14), Vector2(0, -7), PaperPanel.PAPER, 3)
		"rocket":
			on.draw_colored_polygon(PackedVector2Array([Vector2(0, -16), Vector2(7, -5), Vector2(7, 2), Vector2(13, 12), Vector2(0, 7), Vector2(-13, 12), Vector2(-7, 2), Vector2(-7, -5)]), ink)
			on.draw_circle(Vector2(0, -3), 3, PaperPanel.PAPER)
		"circle":
			on.draw_circle(Vector2.ZERO, 11, ink, false, 3, true)
		"line":
			on.draw_line(Vector2(-12, 0), Vector2(12, 0), ink, 4)
		"star":
			for j: int in 5:
				on.draw_line(Vector2.ZERO, Vector2.UP.rotated(j * TAU / 5) * 14, ink, 4, true)

# Two cups on the ground line: the one in your hand drawn open, theirs solid.
static func size_clue(on: Control, held: String, relation_to: String) -> void:
	var ink := PaperPanel.INK
	on.draw_set_transform(on.size * 0.5, 0, Vector2.ONE * on.size.y / 44)
	on.draw_circle(Vector2.ZERO, 21, NotebookSticker.COLOURS[3], true, -1, true)
	var a := 0.6 + 0.25 * SIZES.find(held)
	var b := minf(a * (1.0 if relation_to == "same" else (0.65 if relation_to == "less" else 1.3)), 1.2)
	for side: int in [-1, 1]:
		var k := a if side < 0 else b
		var at := Vector2(side * 10, 10)
		var shape := PackedVector2Array([at + Vector2(-7, -17) * k, at + Vector2(-5.5, 0) * k, at + Vector2(5.5, 0) * k, at + Vector2(7, -17) * k])
		if side < 0:
			on.draw_polyline(shape + PackedVector2Array([shape[0]]), ink, 2.5, true)
		else:
			on.draw_colored_polygon(shape, ink)
		on.draw_arc(at + Vector2(8, -9) * k, 4 * k, -PI * 0.5, PI * 0.5, 8, ink, 2, true)

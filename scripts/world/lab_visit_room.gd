class_name LabVisitRoom
extends Node3D
## The small lab of a visit (LabVisits), seen whole behind the page: two benches along the back wall
## with four instruments each, and for every instrument its sticker, its certificate on the wall and
## its notebook. What is wrong can be seen here too: a vent right above it, a stove beside it, a
## bubble outside its ring. All made in code. Sizes and colors are [PLACEHOLDER].

const BENCH_Y: float = 0.85
const WALL_Z: float = -1.6
const WALL_M: float = 7.0
## Where the eight stand, from left to right.
const AT_X: Array[float] = [-4.4, -3.4, -2.4, -1.4, 1.0, 2.0, 3.0, 4.0]
## The notebook lies this far to the right of its instrument, so it never hides the sticker.
const BOOK_X: float = 0.48
const HUNG: Array[String] = ["dial", "tube", "spring"]
const FOV: float = 52.0
const MOVE_S: float = 0.45
const CREAM := Color("#fff3d8")
const BRASS := Color("#dcae54")
const STEEL := Color("#b9c6cf")
const DARK := Color("#40394a")
const INK := Color("#4a3d52")
const STICKER := Color("#a8dcc0")
const RED := Color("#e2604f")
const GLASS := Color("#cfeaf2")
const GREEN := Color("#7ecb8f")
const LOOKS: Dictionary = {
	"burrow_end": { "wall": Color("#b88c6e"), "low": Color("#8c6250"), "floor": Color("#a97856"), "plank": Color("#9c6b4c"), "bench": Color("#d79a66"), "leg": Color("#8f5d3f"),
		"rug": [Color("#e8a48c"), Color("#9cc7ae")], "ambient": Color("#ffe3c8"), "sun": Color("#ffd9a8"), "sky": Color("#3a2621") },
	"phobos": { "wall": Color("#6f7fa6"), "low": Color("#4f5c84"), "floor": Color("#77809a"), "plank": Color("#6c7590"), "bench": Color("#cfd6e6"), "leg": Color("#5b6788"),
		"rug": [Color("#e6bd76"), Color("#a9a2dd")], "ambient": Color("#dfe6ff"), "sun": Color("#fff0d6"), "sky": Color("#171a30"), "no_flue": true },
}

var camera := Camera3D.new()
var owner_figure: NpcFigure
var boards: Dictionary = {}
var _look: Dictionary
var _units := Node3D.new()
var _eye := Vector3.ZERO
var _aim := Vector3.ZERO
var _move: Tween


func build(place: Dictionary) -> void:
	_look = LOOKS.get(place.id, LOOKS.burrow_end)
	_light()
	_shell(place.id)
	add_child(_units)
	owner_figure = NpcFigure.make(place.npc)
	for extra: String in ["NameTag", "MoodIcon"]:
		var node: Node3D = owner_figure.get_node_or_null(extra)
		if node != null:
			node.visible = false
	owner_figure.position = Vector3(0, 0, -0.35)
	owner_figure.rotation_degrees.y = 180.0
	add_child(owner_figure)
	for i: int in 2:
		var side: String = LabVisits.SIDES[i]
		boards[side] = RoundKit.node(self, "Board_" + side, "visit board", func(kit: RoundKit) -> void:
			kit.box(Vector3(0.3, 0.02, 0.42), Color("#b9835a"), Vector3.ZERO, Vector3.ZERO, 0.04)
			kit.box(Vector3(0.25, 0.012, 0.35), CREAM, Vector3(0, 0.014, 0.01), Vector3.ZERO, 0.02)
			kit.box(Vector3(0.12, 0.03, 0.05), BRASS, Vector3(0, 0.02, -0.18), Vector3.ZERO, 0.02), Vector3(-0.72 if i == 0 else 0.72, 0.72, 0.2), Vector3(35, 0, 0))
		RoundKit.node(boards[side], "Stand", "visit board stand " + _look.leg.to_html(), func(kit: RoundKit) -> void:
			kit.can(0.045, 0.045, 0.6, _look.leg, Vector3(0, -0.62, 0))
			kit.can(0.18, 0.16, 0.06, _look.leg, Vector3(0, -0.66, 0)))
		(boards[side].get_child(0) as Node3D).rotation_degrees.x = -35
	look_at_all(true)


# --- The room itself -----------------------------------------------------------------------------

func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _look.sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _look.ambient
	env.ambient_light_energy = 0.66
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -26, 0)
	sun.light_color = _look.sun
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	add_child(sun)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = FOV
	add_child(camera)


func _shell(id: String) -> void:
	var look: Dictionary = _look
	RoundKit.node(self, "Shell", "visit shell " + id, func(kit: RoundKit) -> void:
		for i: int in 12:
			kit.box(Vector3(11.0, 0.1, 0.49), look.floor if i % 2 == 0 else look.plank, Vector3(0, -0.05, WALL_Z + 0.2 + i * 0.5), Vector3.ZERO, 0.02)
		kit.square_box(Vector3(11.4, WALL_M, 0.2), look.wall, Vector3(0, WALL_M * 0.5, WALL_Z - 0.1))
		kit.box(Vector3(11.4, 0.7, 0.12), look.low, Vector3(0, 0.35, WALL_Z + 0.04))
		kit.box(Vector3(11.4, 0.09, 0.18), look.bench, Vector3(0, 0.72, WALL_Z + 0.06))
		for side: float in [-1.0, 1.0]:
			# A bench with thick rounded legs, a shelf under it and a rug in front.
			kit.box(Vector3(4.3, 0.12, 0.95), look.bench, Vector3(side * 2.7, BENCH_Y - 0.06, WALL_Z + 0.52), Vector3.ZERO, 0.08)
			for x: float in [-1.9, 1.9]:
				for z: float in [0.18, 0.84]:
					kit.can(0.08, 0.06, BENCH_Y - 0.1, look.leg, Vector3(side * 2.7 + x, 0, WALL_Z + z))
			kit.box(Vector3(3.9, 0.07, 0.7), look.leg, Vector3(side * 2.7, 0.28, WALL_Z + 0.5), Vector3.ZERO, 0.05)
			kit.can(1.0, 1.0, 0.03, look.rug[int(side > 0.0)], Vector3(side * 2.7, 0.0, 0.7), Vector3.ZERO, 26)
			kit.ring(0.86, 0.03, CREAM, Vector3(side * 2.7, 0.03, 0.7), Vector3.ZERO, 26, RoundKit.MATTE, 0.4)
			for i: int in 3:
				var tint: Color = [Color("#d98c6c"), Color("#8fb7a0"), Color("#e3bd6b")][i]
				kit.box(Vector3(0.5, 0.3, 0.4), tint, Vector3(side * 2.7 - 1.2 + i * 1.2, 0.47, WALL_Z + 0.5), Vector3(0, i * 7.0 - 6.0, 0), 0.08))
	# These two would throw their shade over half the instruments.
	RoundKit.node(self, "Sides", "visit sides " + id, func(kit: RoundKit) -> void:
		for side: float in [-1.0, 1.0]:
			kit.square_box(Vector3(0.2, WALL_M, 6.0), look.low, Vector3(side * 5.3, WALL_M * 0.5, WALL_Z + 2.9))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if id == "phobos":
		_phobos_wall()
	else:
		_burrow_wall()


func _burrow_wall() -> void:
	RoundKit.node(self, "Dress", "visit burrow dress", func(kit: RoundKit) -> void:
		for x: float in [-5.0, -2.5, 0.0, 2.5, 5.0]:
			kit.rod(Vector3(x, 2.95, WALL_Z + 0.08), Vector3(x, WALL_M, WALL_Z + 0.08), 0.1, Color("#8a5b3e"))
		kit.rod(Vector3(-5.2, 2.98, WALL_Z + 0.12), Vector3(5.2, 2.98, WALL_Z + 0.12), 0.11, Color("#8a5b3e"))
		# Seed bags and herbs hang from the beam.
		for i: int in 7:
			var x: float = -4.5 + i * 1.5
			if i % 2 == 0:
				for j: int in 5:
					kit.leaf(0.34, 0.11, Color("#8fae6a").lightened(j * 0.05), Vector3(x, 2.9, WALL_Z + 0.26), Vector3(0, 0, -130.0 + j * 20.0))
			else:
				kit.ball(Vector3(0.3, 0.36, 0.24), Color("#e3c79a"), Vector3(x, 2.68, WALL_Z + 0.24))
				kit.can(0.05, 0.1, 0.1, Color("#e3c79a"), Vector3(x, 2.83, WALL_Z + 0.24))
				kit.ring(0.06, 0.02, RED, Vector3(x, 2.84, WALL_Z + 0.24))
		# A shelf of potted moss, high up.
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(2.9, 0.08, 0.34), Color("#c98d5c"), Vector3(side * 2.7, 3.6, WALL_Z + 0.2), Vector3.ZERO, 0.04)
			for i: int in 5:
				var at := Vector3(side * 2.7 - 1.1 + i * 0.55, 3.64, WALL_Z + 0.2)
				kit.can(0.1, 0.14, 0.2, Color("#cf7f5a") if i % 2 == 0 else Color("#7ba796"), at)
				kit.ball(Vector3(0.28, 0.22, 0.28), Color("#8dbb6e").darkened((i % 3) * 0.08), at + Vector3(0, 0.25, 0))
				if i % 2 == 0:
					kit.ball(Vector3(0.07, 0.07, 0.07), Color("#ffd3de"), at + Vector3(0.06, 0.36, 0.06)))
	_bulbs(Color("#ffd68f"))


func _phobos_wall() -> void:
	RoundKit.node(self, "Dress", "visit phobos dress", func(kit: RoundKit) -> void:
		for x: float in [-5.0, -1.7, 1.7, 5.0]:
			kit.rod(Vector3(x, 2.95, WALL_Z + 0.06), Vector3(x, WALL_M, WALL_Z + 0.06), 0.09, Color("#93a1c4"))
		kit.rod(Vector3(-5.2, 2.98, WALL_Z + 0.1), Vector3(5.2, 2.98, WALL_Z + 0.1), 0.09, Color("#93a1c4"))
		# The round window: a dark sky, Mars, and the small shadow they all came for.
		kit.can(0.86, 0.86, 0.06, Color("#141734"), Vector3(0, 3.95, WALL_Z), Vector3(90, 0, 0), 30)
		kit.ring(0.88, 0.1, CREAM, Vector3(0, 3.95, WALL_Z + 0.08), Vector3(90, 0, 0), 30)
		kit.ball(Vector3(0.86, 0.86, 0.12), Color("#dd7f55"), Vector3(0.18, 3.82, WALL_Z + 0.08), Vector3.ZERO, 20)
		kit.ball(Vector3(0.18, 0.14, 0.05), Color("#7d4434"), Vector3(0.3, 3.95, WALL_Z + 0.14))
		for at: Vector2 in [Vector2(-0.55, 0.3), Vector2(-0.3, 0.55), Vector2(-0.5, -0.25), Vector2(0.1, 0.62), Vector2(-0.18, -0.62), Vector2(0.56, 0.42)]:
			kit.ball(Vector3(0.05, 0.05, 0.03), Color("#fff3c8"), Vector3(at.x, 3.95 + at.y, WALL_Z + 0.07), Vector3.ZERO, 8, RoundKit.GLOW)
		# The society's pennants: a moon in front of a sun.
		for side: float in [-1.0, 1.0]:
			kit.rod(Vector3(side * 1.3, 3.4, WALL_Z + 0.12), Vector3(side * 4.6, 3.4, WALL_Z + 0.12), 0.02, CREAM)
			for i: int in 5:
				var at := Vector3(side * (1.65 + i * 0.65), 3.18, WALL_Z + 0.12)
				kit.box(Vector3(0.4, 0.44, 0.04), [Color("#f0bd66"), Color("#b6a8ea"), Color("#8fc9d6")][i % 3], at, Vector3.ZERO, 0.02)
				kit.can(0.12, 0.12, 0.03, CREAM, at + Vector3(0, 0, 0.01), Vector3(90, 0, 0), 16)
				kit.can(0.09, 0.09, 0.03, Color("#3c4266"), at + Vector3(0.05, 0.03, 0.02), Vector3(90, 0, 0), 16))
	_bulbs(Color("#ffe9b8"))


func _bulbs(tint: Color) -> void:
	RoundKit.node(self, "Bulbs", "visit bulbs " + tint.to_html(), func(kit: RoundKit) -> void:
		for side: float in [-1.0, 1.0]:
			kit.rod(Vector3(side * 2.7, 3.1, -0.5), Vector3(side * 2.7, WALL_M, -0.5), 0.015, DARK)
			kit.can(0.26, 0.07, 0.2, Color("#e9795f"), Vector3(side * 2.7, 2.98, -0.5), Vector3.ZERO, 18)
			kit.ball(Vector3(0.16, 0.16, 0.16), tint, Vector3(side * 2.7, 2.97, -0.5), Vector3.ZERO, 12, RoundKit.GLOW))


# --- The instruments ------------------------------------------------------------------------------

static func is_hung(unit: Dictionary) -> bool:
	return unit.shape in HUNG or (unit.shape == "gauge" and not unit.has("ref"))


## Where the middle of instrument `i` is.
static func spot(i: int, unit: Dictionary) -> Vector3:
	return Vector3(AT_X[i], 1.5, WALL_Z + 0.1) if is_hung(unit) else Vector3(AT_X[i], BENCH_Y, WALL_Z + 0.42)


func show_units(made: Dictionary) -> void:
	for node: Node in _units.get_children():
		node.queue_free()
	var warm_at: float = 0.0
	var warm: String = ""
	var vent: bool = false
	for i: int in LabVisits.UNITS:
		var unit: Dictionary = made.units[i]
		warm = unit.get("warm", warm)
		if unit.fault == "heat":
			warm_at = AT_X[i] + 0.5
		if unit.fault == "draft":
			_vent(Vector3(AT_X[i], 2.34, WALL_Z + 0.34), true)
			vent = true
		_unit(i, unit)
	if not vent:  # High up, over nobody's instrument.
		_vent(Vector3(0.62, 5.35, WALL_Z + 0.34), false)
	_stove(warm_at)


func _unit(i: int, unit: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Unit%d" % i
	root.position = spot(i, unit)
	_units.add_child(root)
	var tool: MeshInstance3D = RoundKit.node(root, "Tool", "visit tool %s %s" % [unit.shape, unit.has("ref")], _draw_tool.bind(unit.shape, unit.has("ref")))
	var face: Vector3 = { "probe": Vector3(0.13, 0.12, 0.16), "dial": Vector3(0.0, -0.25, 0.1), "scale": Vector3(0.12, 0.07, 0.235), "tube": Vector3(0.13, -0.16, 0.07), "case": Vector3(0.17, 0.05, 0.155),
		"weight": Vector3(0.2, 0.05, 0.14), "balance": Vector3(0.13, 0.05, 0.19), "gauge": Vector3(0.0, -0.24, 0.1), "watch": Vector3(0.18, 0.05, 0.15), "ruler": Vector3(0.14, 0.05, 0.12), "spring": Vector3(0.12, 0.02, 0.07) }[unit.shape]
	if unit.fault == "level":
		tool.rotation_degrees.z = -10.0
		tool.position.y = 0.05
		RoundKit.node(root, "Wedge", "visit wedge", func(kit: RoundKit) -> void:
			kit.box(Vector3(0.24, 0.05, 0.34), Color("#9d6bb0"), Vector3(-0.17, 0.027, 0), Vector3.ZERO, 0.015)
			kit.box(Vector3(0.22, 0.045, 0.3), Color("#e0b352"), Vector3(-0.19, 0.072, 0), Vector3(0, 9, 0), 0.015))
	if "level" in unit.get("can", []):
		# The bubble sits in its ring, or well outside it.
		RoundKit.node(tool, "Bubble", "visit bubble %s" % (unit.fault == "level"), func(kit: RoundKit) -> void:
			kit.can(0.075, 0.075, 0.02, Color("#e9f6c9"), Vector3(-0.14, 0.085, 0.22), Vector3(68, 0, 0), 18)
			kit.ring(0.032, 0.006, DARK, Vector3(-0.14, 0.095, 0.243), Vector3(68, 0, 0), 16)
			kit.ball(Vector3(0.036, 0.014, 0.036), Color("#63b85c"), Vector3(-0.14 + (-0.048 if unit.fault == "level" else 0.0), 0.095, 0.244), Vector3(68, 0, 0), 10))
	if not unit.sticker.is_empty():
		var tag: MeshInstance3D = RoundKit.node(tool, "Sticker", "visit sticker", func(kit: RoundKit) -> void:
			kit.box(Vector3(0.21, 0.014, 0.13), CREAM, Vector3.ZERO, Vector3(90, 0, 0), 0.03)
			kit.box(Vector3(0.19, 0.014, 0.11), STICKER, Vector3(0, 0, 0.004), Vector3(90, 0, 0), 0.025), face)
		_words(tag, "%s\nDay %s" % [unit.sticker.no, SP811.integer(unit.sticker.due)], Vector3(0, 0, 0.014), 0.0011)
	if unit.fault == "dropped":
		RoundKit.node(tool, "Note", "visit note", func(kit: RoundKit) -> void:
			kit.box(Vector3(0.18, 0.012, 0.16), Color("#ffe27a"), Vector3.ZERO, Vector3(90, 0, 6), 0.01)
			for i_line: int in 3:
				kit.box(Vector3(0.12 - i_line * 0.02, 0.006, 0.012), INK, Vector3(-i_line * 0.008, 0.035 - i_line * 0.034, 0.008), Vector3(90, 0, 6), 0.004)
			kit.box(Vector3(0.09, 0.01, 0.035), CREAM, Vector3(0, 0.08, 0.008), Vector3(90, 0, 4), 0.01), face + Vector3(-0.25, 0.1, 0.02))
	if unit.fault == "worn":
		RoundKit.node(root, "Job", "visit job " + unit.prop, _draw_job.bind(unit.prop))
	_paper(i, unit)
	_book(i, unit)
	# Its own number, on the edge of the bench.
	var plate: MeshInstance3D = RoundKit.node(_units, "Plate%d" % i, "visit plate", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.36, 0.03, 0.16), BRASS, Vector3.ZERO, Vector3(90, 0, 0), 0.05)
		kit.box(Vector3(0.32, 0.03, 0.12), CREAM, Vector3(0, 0, 0.006), Vector3(90, 0, 0), 0.04), Vector3(AT_X[i], BENCH_Y - 0.08, WALL_Z + 1.0))
	_words(plate, unit.no, Vector3(0, 0, 0.026), 0.0018)


## The certificate in its frame, or the empty nail.
func _paper(i: int, unit: Dictionary) -> void:
	var at := Vector3(AT_X[i], 2.28 if is_hung(unit) else 1.82, WALL_Z + 0.03)
	if unit.cert.is_empty():
		RoundKit.node(_units, "Nail%d" % i, "visit nail " + _look.wall.to_html(), func(kit: RoundKit) -> void:
			kit.box(Vector3(0.44, 0.006, 0.34), _look.wall.darkened(0.12), Vector3.ZERO, Vector3(90, 0, 0), 0.02)
			kit.ball(Vector3(0.05, 0.05, 0.07), BRASS, Vector3(0, 0.12, 0.03)), at)
		return
	var frame: MeshInstance3D = RoundKit.node(_units, "Cert%d" % i, "visit cert", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.46, 0.05, 0.36), Color("#a06f4a"), Vector3.ZERO, Vector3(90, 0, 0), 0.04)
		kit.box(Vector3(0.39, 0.05, 0.29), CREAM, Vector3(0, 0, 0.008), Vector3(90, 0, 0), 0.02)
		for row: int in 2:
			kit.box(Vector3(0.26 - row * 0.08, 0.01, 0.014), Color("#c9b8a6"), Vector3(-0.04 - row * 0.04, -0.035 - row * 0.045, 0.034), Vector3(90, 0, 0), 0.005)
		kit.can(0.04, 0.04, 0.014, RED, Vector3(0.13, -0.085, 0.03), Vector3(90, 0, 0), 14)
		kit.box(Vector3(0.022, 0.008, 0.06), RED, Vector3(0.12, -0.13, 0.034), Vector3(90, 0, 8), 0.004), at)
	_words(frame, "%s\n%s" % [unit.cert.no, unit.cert.number], Vector3(0, 0.062, 0.036), 0.0013)


## The notebook on its little stand, open at the last page.
func _book(i: int, unit: Dictionary) -> void:
	var book: MeshInstance3D = RoundKit.node(_units, "Book%d" % i, "visit book %s" % unit.book.blot, func(kit: RoundKit) -> void:
		kit.box(Vector3(0.46, 0.03, 0.3), Color("#c9665a"), Vector3.ZERO, Vector3(90, 0, 0), 0.03)
		for side: float in [-1.0, 1.0]:
			kit.box(Vector3(0.205, 0.03, 0.26), CREAM, Vector3(side * 0.106, 0, 0.012), Vector3(90, 0, side * 1.5), 0.02)
			if side < 0.0:
				for row: int in 4:
					kit.box(Vector3(0.14, 0.006, 0.01), Color("#b9a9c0"), Vector3(-0.106, 0.075 - row * 0.05, 0.03), Vector3(90, 0, 0), 0.003)
		if unit.book.blot:
			kit.ball(Vector3(0.13, 0.05, 0.014), Color("#2e2733"), Vector3(-0.1, 0.0, 0.034), Vector3(0, 0, 8))
			kit.ball(Vector3(0.08, 0.05, 0.014), Color("#2e2733"), Vector3(-0.14, 0.01, 0.034), Vector3(0, 0, -12)), Vector3(AT_X[i] + BOOK_X, BENCH_Y + 0.11, WALL_Z + 0.78), Vector3(-42, 0, 0))
	_words(book, "%s\n%s" % [unit.book.words, unit.book.by], Vector3(0.106, 0.02, 0.032), 0.00085)


func _words(parent: Node3D, said: String, at: Vector3, pixel: float) -> void:
	var label := Label3D.new()
	label.text = said
	label.font = NotebookUI.hand_font()
	label.font_size = 44
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = INK
	label.line_spacing = -8.0
	label.position = at
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)


static func _draw_tool(kit: RoundKit, shape: String, ref: bool) -> void:
	var z := Vector3(90, 0, 0)
	match shape:
		"probe":  # In its flowerpot.
			kit.can(0.15, 0.2, 0.24, Color("#d4835c"), Vector3.ZERO, Vector3.ZERO, 18)
			kit.ring(0.2, 0.03, Color("#e09a70"), Vector3(0, 0.23, 0), Vector3.ZERO, 18)
			kit.can(0.17, 0.17, 0.03, Color("#5c4034"), Vector3(0, 0.215, 0))
			kit.rod(Vector3(0, 0.2, 0), Vector3(0, 0.5, 0), 0.018, STEEL)
			kit.can(0.11, 0.11, 0.07, Color("#f0c05c"), Vector3(0, 0.55, -0.02), z, 18)
			kit.can(0.085, 0.085, 0.02, CREAM, Vector3(0, 0.55, 0.045), z, 18)
			kit.rod(Vector3(0, 0.55, 0.07), Vector3(0.04, 0.6, 0.07), 0.008, RED)
		"dial", "gauge":
			var tint: Color = Color("#7bb8a6") if shape == "dial" else Color("#e08a62")
			if ref:
				_draw_box(kit)
			var up: float = 0.22 if ref else 0.0
			kit.can(0.2, 0.2, 0.1, Color("#b6a0e0") if ref else tint, Vector3(0, up, -0.04), z, 24)
			kit.can(0.16, 0.16, 0.02, CREAM, Vector3(0, up, 0.055), z, 24)
			for i: int in 7:
				var way: float = deg_to_rad(210.0 - i * 40.0)
				kit.ball(Vector3(0.02, 0.02, 0.012), DARK, Vector3(cos(way) * 0.125, up + sin(way) * 0.125, 0.076), Vector3.ZERO, 8)
			kit.rod(Vector3(0, up, 0.08), Vector3(0.07, up + 0.07, 0.08), 0.01, RED)
			kit.can(0.022, 0.022, 0.03, DARK, Vector3(0, up, 0.07), z)
			if not ref:
				kit.can(0.04, 0.05, 0.1, BRASS, Vector3(0, -0.29, 0.0))
				kit.ring(0.04, 0.014, BRASS, Vector3(0, 0.23, 0.0), z)
		"scale":
			kit.box(Vector3(0.52, 0.13, 0.42), Color("#f3dfb8"), Vector3(0, 0.075, 0), Vector3.ZERO, 0.08)
			kit.can(0.06, 0.06, 0.06, STEEL, Vector3(0, 0.13, -0.03))
			kit.can(0.2, 0.25, 0.05, STEEL, Vector3(0, 0.18, -0.03), Vector3.ZERO, 22)
			kit.box(Vector3(0.16, 0.05, 0.02), Color("#37544c"), Vector3(0.11, 0.1, 0.0), Vector3.ZERO, 0.01)
			kit.ball(Vector3(0.26, 0.18, 0.22), Color("#d7b07c"), Vector3(0, 0.3, -0.03))
			kit.can(0.05, 0.08, 0.06, Color("#d7b07c"), Vector3(0, 0.37, -0.03))
		"balance":
			kit.box(Vector3(0.48, 0.09, 0.36), Color("#86a9c9"), Vector3(0, 0.055, 0), Vector3.ZERO, 0.07)
			kit.can(0.12, 0.12, 0.03, STEEL, Vector3(0, 0.12, -0.02), Vector3.ZERO, 20)
			kit.ball(Vector3(0.1, 0.07, 0.1), Color("#8e6a86"), Vector3(0, 0.19, -0.02))
			kit.lathe([Vector2(0.18, 0.1), Vector2(0.18, 0.34), Vector2(0.13, 0.43), Vector2(0.0, 0.46)], [Color(GLASS, 0.35)], Vector3(0, 0, -0.02), Vector3.ZERO, 22, RoundKit.GLASS)
			kit.ball(Vector3(0.06, 0.06, 0.06), BRASS, Vector3(0, 0.48, -0.02))
		"tube":
			kit.box(Vector3(0.2, 0.05, 0.56), Color("#f0c877"), Vector3(0, 0.02, 0), z, 0.09)
			kit.rod(Vector3(-0.02, -0.14, 0.05), Vector3(-0.02, 0.2, 0.05), 0.026, CREAM, 10)
			kit.rod(Vector3(-0.02, -0.14, 0.065), Vector3(-0.02, 0.06, 0.065), 0.018, RED, 8)
			kit.ball(Vector3(0.085, 0.085, 0.07), RED, Vector3(-0.02, -0.17, 0.06))
			for i: int in 6:
				kit.box(Vector3(0.04 if i % 2 == 0 else 0.025, 0.01, 0.01), DARK, Vector3(0.045, -0.1 + i * 0.055, 0.05), z, 0.003)
		"case":
			_draw_box(kit)
			kit.rod(Vector3(-0.17, 0.13, 0.03), Vector3(0.16, 0.13, 0.03), 0.02, STEEL, 10)
			kit.ball(Vector3(0.09, 0.07, 0.07), Color("#b6a0e0"), Vector3(0.18, 0.13, 0.03))
		"weight":
			kit.box(Vector3(0.52, 0.03, 0.36), Color("#f4f0f6"), Vector3(0, 0.02, 0), Vector3.ZERO, 0.03)
			kit.can(0.09, 0.09, 0.13, BRASS, Vector3(-0.03, 0.03, -0.03), Vector3.ZERO, 20)
			kit.can(0.03, 0.03, 0.04, BRASS, Vector3(-0.03, 0.15, -0.03))
			kit.ball(Vector3(0.09, 0.06, 0.09), BRASS, Vector3(-0.03, 0.2, -0.03))
			if ref:
				kit.lathe([Vector2(0.16, 0.03), Vector2(0.16, 0.26), Vector2(0.11, 0.35), Vector2(0.0, 0.38)], [Color(GLASS, 0.3)], Vector3(-0.03, 0, -0.03), Vector3.ZERO, 22, RoundKit.GLASS)
				kit.ball(Vector3(0.05, 0.05, 0.05), BRASS, Vector3(-0.03, 0.4, -0.03))
		"watch":
			kit.box(Vector3(0.52, 0.06, 0.34), Color("#8a6fae"), Vector3(0, 0.03, 0), Vector3.ZERO, 0.06)
			kit.can(0.15, 0.15, 0.06, BRASS, Vector3(-0.06, 0.2, -0.02), Vector3(72, 0, 0), 22)
			kit.can(0.12, 0.12, 0.02, CREAM, Vector3(-0.06, 0.216, 0.034), Vector3(72, 0, 0), 22)
			kit.rod(Vector3(-0.06, 0.222, 0.056), Vector3(-0.06, 0.3, 0.03), 0.008, RED)
			kit.can(0.03, 0.03, 0.06, BRASS, Vector3(-0.06, 0.34, -0.05))
		"ruler":
			kit.box(Vector3(0.66, 0.02, 0.24), Color("#8fb7d2"), Vector3(0, 0.012, 0.0), Vector3.ZERO, 0.04)
			kit.box(Vector3(0.6, 0.02, 0.1), Color("#dfe8ee"), Vector3(0, 0.05, -0.04), Vector3(20, 0, 0), 0.02)
			for i: int in 14:
				kit.box(Vector3(0.007, 0.006, 0.06 if i % 5 == 0 else 0.035), DARK, Vector3(-0.27 + i * 0.041, 0.063, -0.045), Vector3(20, 0, 0), 0.002)
		"spring":
			kit.ring(0.05, 0.014, BRASS, Vector3(0, 0.3, 0.02), z)
			kit.can(0.07, 0.07, 0.36, Color("#7fb6c9"), Vector3(0, -0.12, 0.02), Vector3.ZERO, 16)
			kit.box(Vector3(0.05, 0.02, 0.26), CREAM, Vector3(0, 0.05, 0.085), z, 0.02)
			kit.box(Vector3(0.05, 0.02, 0.016), RED, Vector3(0, 0.02, 0.097), z, 0.004)
			kit.rod(Vector3(0, -0.12, 0.02), Vector3(0, -0.22, 0.02), 0.014, STEEL)
			kit.ring(0.045, 0.014, STEEL, Vector3(0, -0.27, 0.02), z)


## The open box a reference lives in, lined with cloth.
static func _draw_box(kit: RoundKit) -> void:
	kit.box(Vector3(0.54, 0.1, 0.3), Color("#8a5b6e"), Vector3(0, 0.05, 0), Vector3.ZERO, 0.04)
	kit.box(Vector3(0.47, 0.03, 0.23), Color("#efd7e4"), Vector3(0, 0.1, 0), Vector3.ZERO, 0.03)
	kit.box(Vector3(0.54, 0.05, 0.3), Color("#8a5b6e"), Vector3(0, 0.23, -0.17), Vector3(80, 0, 0), 0.04)
	kit.box(Vector3(0.46, 0.03, 0.23), Color("#efd7e4"), Vector3(0, 0.23, -0.14), Vector3(80, 0, 0), 0.03)


## The everyday job a reference was given.
static func _draw_job(kit: RoundKit, prop: String) -> void:
	match prop:
		"jam":
			kit.can(0.1, 0.1, 0.2, Color("#c8324a"), Vector3(-0.33, 0, 0.05), Vector3.ZERO, 16)
			kit.can(0.115, 0.1, 0.06, Color("#f6e3c0"), Vector3(-0.33, 0.19, 0.05), Vector3.ZERO, 16)
			for at: Vector3 in [Vector3(-0.1, 0.16, 0.07), Vector3(0.02, 0.15, 0.08), Vector3(-0.02, 0.12, 0.1)]:
				kit.ball(Vector3(0.07, 0.035, 0.05), Color("#d83a54"), at)
		"tea":
			kit.can(0.07, 0.11, 0.14, Color("#8fc9d6"), Vector3(-0.34, 0, 0.05), Vector3.ZERO, 16)
			kit.can(0.095, 0.095, 0.012, Color("#a8683c"), Vector3(-0.34, 0.132, 0.05), Vector3.ZERO, 16)
			kit.ring(0.045, 0.014, Color("#8fc9d6"), Vector3(-0.46, 0.08, 0.05), Vector3(90, 0, 0))
			kit.can(0.15, 0.15, 0.015, CREAM, Vector3(-0.34, 0, 0.05), Vector3.ZERO, 16)
		"papers":
			for i: int in 5:
				kit.box(Vector3(0.44, 0.012, 0.32), CREAM.darkened(0.03 * (i % 2)), Vector3(0.0, 0.045 + i * 0.011, 0.02), Vector3(0, i * 9.0 - 18.0, 0), 0.01)
			kit.can(0.1, 0.1, 0.13, BRASS, Vector3(-0.03, 0.1, 0.0), Vector3.ZERO, 20)
		"coat":
			kit.ball(Vector3(0.42, 0.5, 0.2), Color("#e0a04e"), Vector3(0.12, 0.17, 0.1))
			kit.ball(Vector3(0.16, 0.36, 0.14), Color("#d08f40"), Vector3(0.32, 0.15, 0.12), Vector3(0, 0, 12))
			kit.can(0.2, 0.2, 0.03, Color("#6d5aa8"), Vector3(0, 0.42, 0.0), Vector3.ZERO, 20)
			kit.can(0.13, 0.11, 0.13, Color("#6d5aa8"), Vector3(0, 0.43, 0.0), Vector3.ZERO, 20)


## The air vent. Over an instrument its ribbons blow down at it.
func _vent(at: Vector3, blows: bool) -> void:
	RoundKit.node(_units, "Vent", "visit vent %s" % blows, func(kit: RoundKit) -> void:
		kit.rod(Vector3(0, 0.05, -0.1), Vector3(0, WALL_M - at.y, -0.1), 0.13, STEEL, 14)
		kit.can(0.25, 0.16, 0.16, STEEL.darkened(0.1), Vector3.ZERO, Vector3.ZERO, 18)
		kit.can(0.2, 0.2, 0.02, DARK, Vector3(0, -0.008, 0), Vector3.ZERO, 18)
		for i: int in 4:
			var x: float = -0.15 + i * 0.1
			var tint: Color = [Color("#8fd0e6"), CREAM, Color("#f3a9a0"), CREAM][i]
			if blows:
				kit.tube([Vector3(x, 0, 0.14), Vector3(x * 1.15 + 0.03, -0.1, 0.17), Vector3(x * 1.3 - 0.03, -0.2, 0.17), Vector3(x * 1.5 + 0.03, -0.3, 0.2)] as Array[Vector3], 0.014, tint)
			else:
				kit.tube([Vector3(x, 0, 0.14), Vector3(x, -0.12, 0.15)] as Array[Vector3], 0.014, tint), at)


## The stove, or the heater. It stands in the middle, or right beside the thermometer.
func _stove(x: float) -> void:
	RoundKit.node(_units, "Stove", "visit stove %s %s" % [x != 0.0, _look.has("no_flue")], func(kit: RoundKit) -> void:
		var low: float = BENCH_Y if x != 0.0 else 0.0
		var wide: float = 0.19 if x != 0.0 else 0.34
		kit.can(wide, wide * 0.92, wide * 2.5, Color("#6b5a6e"), Vector3(0, low + 0.05, 0), Vector3.ZERO, 20)
		kit.can(wide * 1.1, wide * 1.1, 0.05, Color("#857087"), Vector3(0, low + 0.05 + wide * 2.5, 0), Vector3.ZERO, 20)
		kit.can(wide * 0.55, wide * 0.55, 0.05, Color("#ff9a4a"), Vector3(0, low + 0.05 + wide * 1.2, wide * 0.86), Vector3(90, 0, 0), 16, -1.0, RoundKit.GLOW)
		kit.ring(wide * 0.58, 0.025, BRASS, Vector3(0, low + 0.05 + wide * 1.2, wide * 0.95), Vector3(90, 0, 0), 16)
		if x != 0.0 or not _look.has("no_flue"):  # It would stand in front of the window.
			kit.rod(Vector3(0, low + wide * 2.5, -0.05), Vector3(0, WALL_M, -0.05), wide * 0.3, Color("#857087"), 12), Vector3(x, 0, WALL_Z + 0.42))


# --- Looking --------------------------------------------------------------------------------------

func look_at_all(now: bool = false) -> void:
	_go(Vector3(0, 2.7, 8.7), Vector3(0, 1.95, WALL_Z), now)


func look_at_half(side: String, now: bool = false) -> void:
	var x: float = -2.7 if side == "left" else 2.7
	_go(Vector3(x, 2.2, 3.5), Vector3(x, 1.5, WALL_Z), now)


func look_at_unit(i: int, now: bool = false) -> void:
	var x: float = AT_X[i] + BOOK_X * 0.5
	_go(Vector3(x, 1.95, 0.9), Vector3(x, 1.42, WALL_Z), now)


func _go(eye: Vector3, aim: Vector3, now: bool) -> void:
	if _move != null:
		_move.kill()
	if now or not is_inside_tree() or GameSettings.reduced_effects():
		_step(1.0, eye, aim, eye, aim)
		return
	_move = create_tween()
	_move.tween_method(_step.bind(_eye, _aim, eye, aim), 0.0, 1.0, MOVE_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _step(part: float, eye: Vector3, aim: Vector3, to_eye: Vector3, to_aim: Vector3) -> void:
	_eye = eye.lerp(to_eye, part)
	_aim = aim.lerp(to_aim, part)
	camera.look_at_from_position(_eye, _aim, Vector3.UP)


func is_moving() -> bool:
	return _move != null and _move.is_running()


## The instrument nearest to a press on the picture, or -1.
func unit_at(pixel: Vector2) -> int:
	var best: int = -1
	var least: float = INF
	for i: int in LabVisits.UNITS:
		var at: Vector3 = Vector3(AT_X[i], 1.45, WALL_Z + 0.4)
		if camera.is_position_behind(at):
			continue
		var mid: Vector2 = camera.unproject_position(at)
		var wide: float = camera.unproject_position(at + Vector3(0.5, 0, 0)).distance_to(mid)
		if absf(pixel.x - mid.x) < wide and absf(pixel.y - mid.y) < wide * 2.2 and absf(pixel.x - mid.x) < least:
			least = absf(pixel.x - mid.x)
			best = i
	return best

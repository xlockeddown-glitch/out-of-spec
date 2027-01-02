extends Node3D
## What the four Field Day quests leave at the camp (slice 1264): the tug-of-war rope with its three scales, the
## slide, which stands as steep as it was last set, the snail's garden with last night's trail, and the board with
## the stick to catch and a string of flags. Nothing here is solid. Every old thing has a tiny painted snail on it.
const ROPE_AT := Vector2(-83.75, 0.37)
const SLIDE_AT := Vector2(-80.75, 1.25)
const GARDEN_AT := Vector2(-79.1, -5.35)
const STICK_AT := Vector2(-86.75, -3.2)
const FLAGS_AT := Vector2(-87.3, -8.7)
const WOOD := Color("#c98a4b")
const DARK := Color("#7a4d33")
const CREAM := Color("#fff1ca")
const TERRACOTTA := Color("#e0714f")
const GOLD := Color("#ffbf35")
const BLUE := Color("#5ba7cf")
const TEAL := Color("#45b7ad")
const PINK := Color("#e98fa6")
const LEAF := Color("#7fb95b")
const INK := Color("#3a2a33")
const STONE := Color("#b9aea6")
## Half the rope, and the three places to stand on each side.
const ROPE_HALF := 1.45
const SPOTS: Array[float] = [0.5, 0.84, 1.18]
## Where the slide touches down, east of its middle.
const FOOT := 0.95
const FLAT := 0.3
const WIDE := 0.74
## The garden, and the trail's scale in it.
const GARDEN_R := 0.66
const TRAIL_SCALE := 0.36

var _rope: Node3D
var _rope_rule: Label3D
var _middle: MeshInstance3D
var _slide: Node3D
var _bed: MeshInstance3D
var _landing: MeshInstance3D
var _stone: MeshInstance3D
var _garden: Node3D
var _trail: MeshInstance3D
var _snail: MeshInstance3D
var _garden_sign: Node3D
var _garden_words: Label3D
var _stick: Node3D
var _stick_board: Node3D
var _stick_words: Label3D
var _stick_best: Label3D
var _flags: Node3D


func _init() -> void:
	name = "FieldDayLawn"


func _ready() -> void:
	_rope = _part("Rope", ROPE_AT)
	RoundKit.node(_rope, "Line", "field_rope", _build_rope)
	_middle = _mesh(_rope, "Middle", Vector3(0, _sag(0.0), 0))
	var rule := _part("Sign", Vector2.ZERO, _rope)
	rule.position = Vector3(-0.1, 0, -ROPE_HALF - 0.32)
	RoundKit.node(rule, "Board", "field_sign", _build_sign.bind(0.98, 0.56, TERRACOTTA))
	_words(rule, RopeScaleQuest.line("sign"), 26, Vector3(0, 0.92, 0.07), 250)
	_rope_rule = _words(rule, "", 24, Vector3(0, 0.74, 0.07), 250)

	_slide = _part("Slide", SLIDE_AT)
	_bed = _mesh(_slide, "Bed")
	_landing = _mesh(_slide, "Landing", Vector3(FOOT + FLAT + 0.5, 0, 0))
	_stone = _mesh(_slide, "Stone")
	_stone.mesh = RoundKit.made("field_stone", _build_stone)
	RoundKit.node(_slide, "Seats", "field_seats", _build_seats, Vector3(0.05, 0, -0.72))
	var tray := _part("Sign", Vector2.ZERO, _slide)
	tray.position = Vector3(1.45, 0, -0.78)
	RoundKit.node(tray, "Board", "field_sign_slide", _build_sign.bind(0.98, 0.56, TEAL))
	_words(tray, SlideQuest.line("sign"), 30, Vector3(0, 0.92, 0.07), 250)
	_words(tray, SlideQuest.line("sign_rule"), 20, Vector3(0, 0.74, 0.07), 250)

	_garden = _part("SnailGarden", GARDEN_AT)
	RoundKit.node(_garden, "Bed", "field_garden", _build_garden)
	_trail = _mesh(_garden, "Trail")
	_snail = _mesh(_garden, "Snail")
	_snail.mesh = RoundKit.made("field_snail", _build_snail)
	_garden_sign = _part("Sign", Vector2.ZERO, _garden)
	_garden_sign.position = Vector3(0, 0, -GARDEN_R - 0.06)
	RoundKit.node(_garden_sign, "Board", "field_sign_garden", _build_sign.bind(1.12, 0.56, LEAF))
	_garden_words = _words(_garden_sign, "", 24, Vector3(0, 0.84, 0.07), 280)

	_stick = _part("StickBoard", STICK_AT)
	_stick_board = _part("Board", Vector2.ZERO, _stick)
	RoundKit.node(_stick_board, "Wood", "field_stick_board", _build_stick_board)
	_stick_words = _words(_stick_board, "", 26, Vector3(0.14, 1.12, 0.08), 200)
	_stick_best = _words(_stick_board, "", 19, Vector3(0.14, 0.76, 0.08), 200)
	RoundKit.node(_stick, "Stick", "field_stick", _build_stick, Vector3(-0.38, 0.6, 0.09))

	_flags = _part("Flags", FLAGS_AT)
	RoundKit.node(_flags, "String", "field_flags", _build_flags)

	GameState.side_changed.connect(_refresh)
	GameClock.day_started.connect(_refresh.unbind(1))
	GameClock.guest_time_shown.connect(_refresh)
	_refresh()


func _part(part_name: String, at: Vector2, parent: Node3D = null) -> Node3D:
	var part := Node3D.new()
	part.name = part_name
	if parent == null:
		part.position = ClaimPatch.ground(at)
	(parent if parent != null else self as Node3D).add_child(part)
	return part


func _mesh(parent: Node3D, part_name: String, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = part_name
	out.position = at
	parent.add_child(out)
	return out


## Dark words on a cream board, read from the south like every sign of the camp.
func _words(parent: Node3D, text: String, size: int, at: Vector3, wide: float) -> Label3D:
	var label := ClaimPatch.label(text, size, 0.0036)
	label.position = at
	label.width = wide
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = INK
	label.outline_size = 0
	parent.add_child(label)
	return label


func _refresh() -> void:
	var farm: Node = GameState
	var rope: Dictionary = farm.side_state[RopeScaleQuest.ID]
	_rope.visible = rope.stage != ""
	_rope_rule.text = RopeScaleQuest.line("sign_rule", {"n": FieldDay.n(RopeScaleQuest.fits_each())}) if rope.stage in ["told", "chosen"] else ""
	_middle.visible = rope.pick != ""
	if _middle.visible:
		_middle.mesh = RoundKit.made("field_middle_" + rope.pick, _build_middle.bind(rope.pick))

	var slide: Dictionary = farm.side_state[SlideQuest.ID]
	_slide.visible = slide.stage != ""
	var slope: int = SlideQuest.slope(slide)
	_bed.mesh = RoundKit.made("field_slide_%d" % slope, _build_slide.bind(slope))
	_stone.visible = slide.stage in ["told", "chosen"]
	var path := slide_path(slope)
	_stone.position = Vector3(path[0].x + 0.14, path[0].y + 0.02, -WIDE * 0.5 + 0.12)
	_landing.visible = slide.pick != ""
	if _landing.visible:
		_landing.mesh = RoundKit.made("field_landing_" + slide.pick, _build_landing.bind(slide.pick))

	var snail: Dictionary = farm.side_state[SnailTrailQuest.ID]
	_garden.visible = snail.stage in ["told", "chosen"]
	_garden_sign.visible = snail.pick != ""
	if _garden.visible:
		var line := trail_line(SnailTrailQuest.trail(farm, snail))
		_trail.mesh = RoundKit.made("field_trail_%d" % hash(line), _build_trail.bind(line))
		_snail.position = line[-1]
		var way: Vector3 = line[-1] - line[-2]
		_snail.rotation.y = atan2(-way.z, way.x)
	if _garden_sign.visible:
		_garden_words.text = "%s\n%s" % [SnailTrailQuest.line("sign", {"name": SnailTrailQuest.line(snail.pick).to_upper()}),
			SnailTrailQuest.line("sign_rule", {"m": SnailTrailQuest.meters(SnailTrailQuest.long_cm(farm, snail))})]

	var stick: Dictionary = farm.side_state[CatchStickQuest.ID]
	_stick.visible = stick.stage != ""
	_flags.visible = stick.stage == "chosen"
	_stick_words.text = CatchStickQuest.line(stick.pick).to_upper() if stick.pick != "" else ""
	var best: int = FieldDay.best_of(stick, 0) if stick.stage == "chosen" else 0
	_stick_best.text = "" if stick.pick == "" else CatchStickQuest.line("sign_best", {"cm": FieldDay.n(best)}) if best > 0 else CatchStickQuest.line("sign_none")


# --- Shared pieces ----------------------------------------------------------------------

## The tiny snail that somebody painted on everything, in the plane that faces +Z before `turn`.
static func _tiny_snail(k: RoundKit, at: Vector3, size: float, turn: Vector3 = Vector3.ZERO) -> void:
	var put := RoundKit.pose(at, turn)
	k.ball(Vector3(1.0, 0.26, 0.2) * size, GOLD, put * (Vector3(0.05, -0.3, 0) * size), turn, 10)
	k.ball(Vector3(0.68, 0.68, 0.24) * size, TERRACOTTA, put * (Vector3(-0.08, 0.02, 0) * size), turn, 12)
	k.ball(Vector3(0.3, 0.3, 0.2) * size, CREAM, put * (Vector3(-0.08, 0.02, 0.07) * size), turn, 10)
	k.ball(Vector3(0.3, 0.32, 0.2) * size, GOLD, put * (Vector3(0.5, -0.14, 0) * size), turn, 10)
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3.ONE * 0.11 * size, INK, put * (Vector3(0.52 + side * 0.1, 0.1, 0.02) * size), turn, 8)


static func _build_sign(k: RoundKit, wide: float, tall: float, tint: Color) -> void:
	for side: float in [-1.0, 1.0]:
		k.can(0.05, 0.042, 1.2, WOOD, Vector3(side * wide * 0.4, 0, -0.02), Vector3.ZERO, 12, 0.02)
		k.ball(Vector3.ONE * 0.12, GOLD, Vector3(side * wide * 0.4, 1.2, -0.02), Vector3.ZERO, 14)
	k.box(Vector3(wide, 0.06, tall), tint, Vector3(0, 0.83, 0.015), Vector3(90, 0, 0), 0.1, 0.025)
	k.box(Vector3(wide - 0.09, 0.04, tall - 0.09), CREAM, Vector3(0, 0.83, 0.04), Vector3(90, 0, 0), 0.08, 0.018)
	_tiny_snail(k, Vector3(wide * 0.36, 0.83 - tall * 0.33, 0.065), 0.1)


# --- The rope -----------------------------------------------------------------------------

static func _sag(z: float) -> float:
	return 0.46 + 0.14 * (z / ROPE_HALF) * (z / ROPE_HALF)


static func _build_rope(k: RoundKit) -> void:
	var path: Array[Vector3] = []
	for i: int in 25:
		var z: float = (i / 12.0 - 1.0) * ROPE_HALF
		path.append(Vector3(0, _sag(z), z))
	k.tube(path, 0.032, CREAM.darkened(0.06), 8)
	# The twist of the rope: thin darker rings along it.
	for i: int in 46:
		var z: float = ((i + 0.5) / 23.0 - 1.0) * ROPE_HALF
		k.ring(0.029, 0.008, WOOD.lightened(0.25), Vector3(0, _sag(z), z), Vector3(62, 0, 18), 8)
	for side: float in [-1.0, 1.0]:
		k.can(0.1, 0.075, 0.68, WOOD, Vector3(0, 0, side * ROPE_HALF), Vector3.ZERO, 16, 0.03)
		k.can(0.17, 0.13, 0.08, DARK, Vector3(0, 0, side * ROPE_HALF), Vector3.ZERO, 16, 0.035)
		k.ring(0.085, 0.03, CREAM.darkened(0.06), Vector3(0, 0.6, side * ROPE_HALF), Vector3.ZERO, 16)
		k.ring(0.086, 0.03, CREAM.darkened(0.1), Vector3(0, 0.55, side * ROPE_HALF), Vector3.ZERO, 16)
		k.ball(Vector3.ONE * 0.19, BLUE if side < 0.0 else TERRACOTTA, Vector3(0, 0.74, side * ROPE_HALF), Vector3.ZERO, 16)
		_scale(k, Vector3(0, _sag(1.0), side * 1.0))
		for i: int in SPOTS.size():
			var tint: Color = [BLUE, TEAL, BLUE.lightened(0.2)][i] if side < 0.0 else [TERRACOTTA, GOLD, TERRACOTTA.lightened(0.2)][i]
			var x: float = 0.24 if i % 2 == 0 else -0.24
			k.can(0.15, 0.14, 0.035, tint, Vector3(x, 0, side * SPOTS[i]), Vector3.ZERO, 18, 0.012)
			k.ring(0.1, 0.01, CREAM, Vector3(x, 0.036, side * SPOTS[i]), Vector3.ZERO, 18)
	_tiny_snail(k, Vector3(0.115, _sag(1.0) - 0.055, 1.0), 0.075, Vector3(-25, 50, 0))


## A round scale in the rope: a brass rim, a cream face and a red needle, turned a little to the sky.
static func _scale(k: RoundKit, at: Vector3) -> void:
	var turn := Vector3(0, 0, -42)
	var put := RoundKit.pose(at, turn)
	k.can(0.115, 0.115, 0.07, GOLD, put * Vector3(0, -0.035, 0), turn, 20, 0.022)
	k.can(0.092, 0.088, 0.02, CREAM, put * Vector3(0, 0.03, 0), turn, 20, 0.006)
	for i: int in 5:
		var way: float = deg_to_rad(-70.0 + i * 35.0)
		k.ball(Vector3.ONE * 0.014, INK, put * Vector3(-cos(way) * 0.068, 0.05, sin(way) * 0.068), turn, 8)
	k.rod(put * Vector3(0.02, 0.054, 0), put * Vector3(-0.055, 0.054, 0.02), 0.006, TERRACOTTA, 6)
	k.ball(Vector3.ONE * 0.026, INK, put * Vector3(0.02, 0.052, 0), turn, 8)


static func _build_middle(k: RoundKit, pick: String) -> void:
	match pick:
		"bell":
			k.ring(0.035, 0.012, WOOD, Vector3(0, -0.03, 0), Vector3(90, 0, 0), 14)
			var line: Array[Vector2] = [Vector2(0, -0.06), Vector2(0.05, -0.065), Vector2(0.078, -0.09), Vector2(0.088, -0.15), Vector2(0.1, -0.21), Vector2(0.132, -0.25), Vector2(0.136, -0.268), Vector2(0.11, -0.262), Vector2(0, -0.2)]
			line.reverse()
			k.lathe(line, [GOLD] as Array[Color], Vector3.ZERO, Vector3.ZERO, 22)
			k.ring(0.096, 0.01, TERRACOTTA, Vector3(0, -0.2, 0), Vector3.ZERO, 22)
			k.ball(Vector3.ONE * 0.06, DARK, Vector3(0, -0.27, 0), Vector3.ZERO, 12)
		"mitten":
			k.can(0.062, 0.068, 0.075, CREAM, Vector3(0, -0.1, 0), Vector3.ZERO, 16, 0.028)
			for i: int in 8:
				var way: float = TAU * i / 8.0
				k.rod(Vector3(cos(way) * 0.066, -0.09, sin(way) * 0.066), Vector3(cos(way) * 0.066, -0.04, sin(way) * 0.066), 0.011, CREAM.darkened(0.07), 6)
			k.ball(Vector3(0.17, 0.24, 0.11), PINK, Vector3(0, -0.2, 0), Vector3.ZERO, 18)
			k.ball(Vector3(0.075, 0.13, 0.08), PINK, Vector3(0.095, -0.165, 0), Vector3(0, 0, 38), 14)
			k.ball(Vector3(0.06, 0.055, 0.02), CREAM, Vector3(-0.005, -0.2, 0.05), Vector3.ZERO, 12)
			k.ring(0.02, 0.011, TERRACOTTA, Vector3(0, -0.03, 0), Vector3(90, 0, 0), 12)
		_:
			k.ball(Vector3.ONE * 0.2, GOLD, Vector3(0, -0.13, 0), Vector3.ZERO, 14)
			var tints: Array[Color] = [GOLD, CREAM, TERRACOTTA, GOLD.lightened(0.2)]
			for i: int in 90:
				var y: float = 1.0 - (i + 0.5) / 45.0
				var flat: float = sqrt(1.0 - y * y)
				var way: float = i * 2.39996
				var out := Vector3(cos(way) * flat, y, sin(way) * flat)
				k.ball(Vector3.ONE * (0.05 + 0.008 * (i % 3)), tints[i % 4], Vector3(0, -0.13, 0) + out * 0.105, Vector3.ZERO, 8)
			k.rod(Vector3.ZERO, Vector3(0, -0.05, 0), 0.012, TERRACOTTA, 6)


# --- The slide -----------------------------------------------------------------------------

## The line down the middle of the slide: a flat top, the slope, and a flat end close to the ground.
static func slide_path(slope: int) -> Array[Vector2]:
	var long: float = SlideQuest.tune().slide_m
	var lean: float = deg_to_rad(slope)
	var foot := Vector2(FOOT, 0.13)
	var top := foot + Vector2(-cos(lean), sin(lean)) * long
	return [top - Vector2(FLAT, 0), top, foot, foot + Vector2(FLAT, -0.03)]


static func _build_slide(k: RoundKit, slope: int) -> void:
	var path := slide_path(slope)
	var knots: Array[Vector3] = []
	var lean := (path[2] - path[1]).normalized()
	for at: Vector2 in [path[0], path[1] - Vector2(0.12, 0), path[1] + lean * 0.14, path[1].lerp(path[2], 0.35), path[1].lerp(path[2], 0.65), path[2] - lean * 0.16, path[2] + Vector2(0.1, -0.015), path[3]] as Array[Vector2]:
		knots.append(Vector3(at.x, at.y, 0))
	var run := RoundKit.curve(knots, 5)
	var rows: Array[PackedVector3Array] = []
	for at: Vector3 in run:
		var row := PackedVector3Array()
		for j: int in 9:
			var across: float = j / 4.0 - 1.0
			row.append(at + Vector3(0, 0.05 * pow(absf(across), 3.0), across * WIDE * 0.5))
		rows.append(row)
	k.cloth(rows, func(_i: int, j: int) -> Color: return CREAM if j in [3, 4] else BLUE)
	for side: float in [-1.0, 1.0]:
		var rail: Array[Vector3] = []
		for at: Vector3 in run:
			rail.append(at + Vector3(0, 0.065, side * WIDE * 0.5))
		k.tube(rail, 0.045, TERRACOTTA, 10)
		for end: Vector3 in [rail[0], rail[-1]] as Array[Vector3]:
			k.ball(Vector3.ONE * 0.12, GOLD, end, Vector3.ZERO, 14)
		# Legs under the top and halfway down, and a handle to hold on to while sitting down.
		var top := Vector3(path[0].x + 0.05, path[0].y, side * WIDE * 0.5)
		var half := Vector3((path[1].x + path[2].x) * 0.5, (path[1].y + path[2].y) * 0.5, side * WIDE * 0.46)
		for leg: Vector3 in [top, Vector3(path[1].x, path[1].y, top.z), half] as Array[Vector3]:
			k.can(0.05, 0.042, leg.y, WOOD, Vector3(leg.x, 0, leg.z), Vector3.ZERO, 12, 0.015)
			k.can(0.085, 0.065, 0.05, DARK, Vector3(leg.x, 0, leg.z), Vector3.ZERO, 14, 0.02)
		k.tube(RoundKit.curve([top + Vector3(0, 0.06, 0), top + Vector3(0.02, 0.3, 0), top + Vector3(0.13, 0.36, 0), top + Vector3(0.26, 0.28, 0), top + Vector3(0.28, 0.06, 0)] as Array[Vector3], 4), 0.026, GOLD, 8)
		k.rod(top + Vector3(-0.3, -path[0].y + 0.02, 0), top + Vector3(-0.03, 0.02, 0), 0.035, WOOD, 10)
		k.ball(Vector3.ONE * 0.075, WOOD, top + Vector3(-0.3, -path[0].y + 0.03, 0), Vector3.ZERO, 10)
	var steps: int = maxi(3, roundi(path[0].y / 0.24))
	for i: int in range(1, steps + 1):
		var up: float = (i - 0.3) / steps
		k.rod(Vector3(path[0].x - 0.25 + 0.27 * up, path[0].y * up, -WIDE * 0.5), Vector3(path[0].x - 0.25 + 0.27 * up, path[0].y * up, WIDE * 0.5), 0.032, GOLD if i % 2 else CREAM, 10)
	_tiny_snail(k, Vector3(path[2].x - lean.x * 0.5, path[2].y - lean.y * 0.5 + 0.02, WIDE * 0.5 + 0.06), 0.1)


## The stone that would not slide. It has a shell, and it has eyes now.
static func _build_stone(k: RoundKit) -> void:
	_build_snail(k)


static func _build_seats(k: RoundKit) -> void:
	# The tea tray leans on the rolled mat, and the blanket lies folded beside them.
	k.can(0.085, 0.085, 0.62, INK.lightened(0.22), Vector3(-0.31, 0.085, 0), Vector3(0, 0, -90), 16, 0.02)
	for x: float in [-0.18, 0.18]:
		k.ring(0.088, 0.014, GOLD, Vector3(x, 0.085, 0), Vector3(0, 0, 90), 16)
	k.can(0.25, 0.27, 0.035, GOLD, Vector3(0.02, 0.255, 0.1), Vector3(70, 0, 0), 24, 0.014)
	k.ring(0.255, 0.018, TERRACOTTA, Vector3(0.02, 0.267, 0.132), Vector3(70, 0, 0), 24)
	_tiny_snail(k, Vector3(0.02, 0.27, 0.145), 0.17, Vector3(-20, 0, 0))
	for i: int in 3:
		k.box(Vector3(0.42 - i * 0.015, 0.06, 0.32), [PINK, CREAM, PINK.lightened(0.15)][i], Vector3(0.62, 0.035 + i * 0.055, 0.02), Vector3(0, 8 - i * 5, 0), 0.09, 0.028)


static func _build_landing(k: RoundKit, pick: String) -> void:
	match pick:
		"cushions":
			for spot: Array in [[Vector3(-0.22, 0, -0.2), TEAL, 15.0], [Vector3(-0.2, 0, 0.24), PINK, -12.0], [Vector3(0.22, 0, 0.02), GOLD, 40.0], [Vector3(0.02, 0.13, 0.0), TERRACOTTA, 25.0]]:
				k.box(Vector3(0.46, 0.18, 0.46), spot[1], spot[0] + Vector3(0, 0.09, 0), Vector3(0, spot[2], 0), 0.13, 0.085)
				k.ball(Vector3(0.07, 0.035, 0.07), (spot[1] as Color).lightened(0.35), spot[0] + Vector3(0, 0.18, 0), Vector3.ZERO, 12)
		"sheets":
			# A small parachute lying in folds: a soft heap of wedges in two colors.
			var rows: Array[PackedVector3Array] = []
			for i: int in 8:
				var row := PackedVector3Array()
				var out: float = i / 7.0
				for j: int in 49:
					var way: float = TAU * j / 48.0
					var wave: float = 0.5 + 0.5 * cos(way * 12.0)
					var wide: float = 0.56 * out * (1.0 - 0.07 * wave * out)
					row.append(Vector3(cos(way) * wide, maxf(0.27 * (1.0 - out * out) + 0.055 * wave * sin(out * PI), 0.006), sin(way) * wide * 0.92))
				rows.append(row)
			k.cloth(rows, func(_i: int, j: int) -> Color: return CREAM if (j / 4) % 2 else TERRACOTTA)
			for i: int in 6:
				var way: float = TAU * (i + 0.3) / 6.0
				var from := Vector3(cos(way) * 0.52, 0.02, sin(way) * 0.48)
				k.tube(RoundKit.curve([from, from * 1.12 + Vector3(0.03, 0, 0.04), from * 1.2 + Vector3(-0.05, 0, 0.02)] as Array[Vector3], 4), 0.009, WOOD, 5)
		_:
			k.ball(Vector3(1.0, 0.34, 0.9), LEAF.lerp(GOLD, 0.5), Vector3(0, 0.02, 0), Vector3.ZERO, 18)
			for i: int in 46:
				var way: float = i * 2.39996
				var out: float = sqrt((i + 0.5) / 46.0) * 0.5
				var high: float = 0.03 + 0.15 * sqrt(maxf(1.0 - out * out * 4.0, 0.0))
				var tint: Color = [LEAF.lerp(GOLD, 0.65), GOLD.lightened(0.15), LEAF.lerp(GOLD, 0.3)][i % 3]
				k.leaf(0.24, 0.075, tint, Vector3(cos(way) * out, high, sin(way) * out * 0.9), Vector3(0, -rad_to_deg(way) + (i % 5) * 30.0 - 60.0, 12.0 - out * 50.0))
			for i: int in 5:
				var way: float = i * 1.3
				k.ball(Vector3(0.15, 0.045, 0.05), LEAF, Vector3(cos(way) * 0.26, 0.19, sin(way) * 0.24), Vector3(0, i * 50.0, 0), 12)


# --- The snail's garden --------------------------------------------------------------------

## The real trail made small, across the bed from the left to the right.
static func trail_line(path: PackedVector2Array) -> Array[Vector3]:
	var wide: float = path[-1].x * TRAIL_SCALE
	var out: Array[Vector3] = []
	for at: Vector2 in path:
		out.append(Vector3(at.x * TRAIL_SCALE - wide * 0.5 - 0.02, 0.117, at.y * TRAIL_SCALE * 0.8 + 0.08))
	return out


static func _build_trail(k: RoundKit, line: Array[Vector3]) -> void:
	k.tube(line, 0.013, Color("#e6f2f5"), 6)


static func _build_garden(k: RoundKit) -> void:
	k.can(GARDEN_R - 0.05, GARDEN_R - 0.07, 0.11, Color("#8a5f45"), Vector3.ZERO, Vector3.ZERO, 30, 0.02)
	for i: int in 17:
		var way: float = TAU * i / 17.0
		var big: float = 0.2 + 0.035 * ((i * 7) % 3)
		k.ball(Vector3(big, 0.17 + 0.02 * (i % 3), big * 0.85), [STONE, STONE.lightened(0.18), STONE.darkened(0.1)][i % 3], Vector3(cos(way) * (GARDEN_R - 0.03), 0.06, sin(way) * (GARDEN_R - 0.03)), Vector3(0, -rad_to_deg(way) + 90.0, 0), 12)
	# Moss, pea leaves and two mushrooms along the back, and a water dish at the front.
	for moss: Array in [[Vector3(-0.36, 0.1, -0.3), 0.24], [Vector3(-0.16, 0.1, -0.43), 0.2], [Vector3(0.4, 0.1, -0.24), 0.2], [Vector3(-0.45, 0.1, 0.26), 0.16]]:
		k.ball(Vector3(moss[1], moss[1] * 0.55, moss[1]), LEAF.darkened(0.12), moss[0], Vector3.ZERO, 14)
		k.ball(Vector3(moss[1], moss[1] * 0.6, moss[1]) * 0.6, LEAF, moss[0] + Vector3(moss[1] * 0.3, moss[1] * 0.06, moss[1] * 0.24), Vector3.ZERO, 12)
	for i: int in 6:
		k.leaf(0.24, 0.12, [LEAF, LEAF.lightened(0.15)][i % 2], Vector3(0.18, 0.11, -0.38), Vector3(0, i * 60.0, 38))
	for cap: Array in [[Vector3(-0.3, 0.14, -0.2), 1.0], [Vector3(-0.4, 0.12, -0.12), 0.65]]:
		var size: float = cap[1]
		k.can(0.03 * size, 0.024 * size, 0.12 * size, CREAM, cap[0], Vector3.ZERO, 12, 0.008)
		k.ball(Vector3(0.17, 0.11, 0.17) * size, TERRACOTTA, cap[0] + Vector3(0, 0.13 * size, 0), Vector3.ZERO, 16)
		for i: int in 5:
			k.on_ball(0.083 * size, Vector3(cos(i * 1.3), 1.1, sin(i * 1.3)), Vector2.ONE * 0.03 * size, CREAM, cap[0] + Vector3(0, 0.115 * size, 0), 0.0, true, 0.004)
	k.can(0.1, 0.12, 0.045, BLUE.darkened(0.15), Vector3(0.24, 0.1, 0.42), Vector3.ZERO, 18, 0.015)
	k.can(0.095, 0.095, 0.01, Color("#bfe6f2"), Vector3(0.24, 0.138, 0.42), Vector3.ZERO, 18, 0.0)


## The snail: a long soft foot, a wound shell in two colors, and two eyes on stalks that look at you. It looks along +X.
static func _build_snail(k: RoundKit) -> void:
	var skin := Color("#f3cf9a")
	k.ball(Vector3(0.27, 0.06, 0.1), skin, Vector3(0.005, 0.022, 0), Vector3.ZERO, 16)
	k.ball(Vector3(0.095, 0.115, 0.09), skin, Vector3(0.115, 0.066, 0), Vector3(0, 0, -14), 16)
	k.ball(Vector3(0.175, 0.17, 0.12), TERRACOTTA, Vector3(-0.025, 0.11, 0), Vector3.ZERO, 20)
	for side: float in [-1.0, 1.0]:
		var turn: Array[Vector3] = []
		for i: int in 26:
			var way: float = i * 0.5
			var out: float = 0.068 * (1.0 - i / 29.0)
			turn.append(Vector3(-0.025 + cos(way) * out, 0.11 + sin(way) * out, side * (0.061 - out * 0.34)))
		k.tube(turn, 0.0085, CREAM, 6, 0.6)
		var eye := Vector3(0.15, 0.165, side * 0.032)
		k.rod(Vector3(0.125, 0.1, side * 0.018), eye, 0.008, skin, 8)
		k.ball(Vector3.ONE * 0.036, Color("#fffaf0"), eye, Vector3.ZERO, 12)
		k.ball(Vector3.ONE * 0.022, INK, eye + Vector3(0.0105, 0.0015, side * 0.004), Vector3.ZERO, 10)
		k.ball(Vector3(0.02, 0.014, 0.012), PINK, Vector3(0.146, 0.062, side * 0.032), Vector3.ZERO, 8)
	k.tube(RoundKit.curve([Vector3(0.161, 0.052, -0.014), Vector3(0.166, 0.045, 0), Vector3(0.161, 0.052, 0.014)] as Array[Vector3], 4), 0.003, INK, 5)


# --- The stick and the flags --------------------------------------------------------------

static func _build_stick_board(k: RoundKit) -> void:
	for side: float in [-1.0, 1.0]:
		k.can(0.06, 0.048, 1.5, WOOD, Vector3(side * 0.52, 0, -0.03), Vector3.ZERO, 12, 0.02)
		k.can(0.1, 0.08, 0.07, DARK, Vector3(side * 0.52, 0, -0.03), Vector3.ZERO, 14, 0.025)
		k.ball(Vector3.ONE * 0.15, GOLD, Vector3(side * 0.52, 1.5, -0.03), Vector3.ZERO, 16)
	k.box(Vector3(1.2, 0.07, 0.88), BLUE, Vector3(0, 0.96, 0.01), Vector3(90, 0, 0), 0.13, 0.03)
	k.box(Vector3(1.1, 0.04, 0.78), CREAM, Vector3(0, 0.96, 0.04), Vector3(90, 0, 0), 0.1, 0.018)
	# Two round hooks that hold the stick.
	for y: float in [0.72, 1.2]:
		k.ring(0.042, 0.012, DARK, Vector3(-0.38, y, 0.09), Vector3.ZERO, 14)


## The stick is as long as it is in the game, with a mark for every tenth of a second and the snail beside the old one.
static func _build_stick(k: RoundKit) -> void:
	var long: float = CatchStickQuest.stick_cm() / 100.0
	k.can(0.026, 0.026, long, GOLD.lightened(0.3), Vector3.ZERO, Vector3.ZERO, 14, 0.01)
	for end: float in [0.0, long]:
		k.ball(Vector3.ONE * 0.072, TERRACOTTA, Vector3(0, end, 0), Vector3.ZERO, 14)
	for i: int in range(1, 5):
		k.ring(0.027, 0.006, INK, Vector3(0, CatchStickQuest.fallen(i * 0.1) / 100.0 + 0.02, 0), Vector3.ZERO, 14)
	var old: float = CatchStickQuest.tune().quade_cm / 100.0 + 0.02
	k.ring(0.027, 0.005, TEAL, Vector3(0, old, 0), Vector3.ZERO, 14)
	_tiny_snail(k, Vector3(0.085, old, 0), 0.085)


static func _build_flags(k: RoundKit) -> void:
	const HALF := 2.25
	const HIGH := 2.95
	for side: float in [-1.0, 1.0]:
		k.can(0.07, 0.05, HIGH, WOOD, Vector3(side * HALF, 0, 0), Vector3.ZERO, 14, 0.02)
		k.can(0.13, 0.1, 0.09, DARK, Vector3(side * HALF, 0, 0), Vector3.ZERO, 16, 0.035)
		k.ball(Vector3.ONE * 0.18, GOLD, Vector3(side * HALF, HIGH + 0.03, 0), Vector3.ZERO, 16)
	var line: Array[Vector3] = []
	for i: int in 29:
		var x: float = i / 14.0 - 1.0
		line.append(Vector3(x * HALF, HIGH - 0.08 - 0.26 * (1.0 - x * x), 0))
	k.tube(line, 0.014, CREAM, 6)
	var tints: Array[Color] = [TERRACOTTA, GOLD, TEAL, PINK, BLUE]
	for i: int in 14:
		var at: Vector3 = line[i * 2].lerp(line[i * 2 + 2], 0.5)
		# A flag with a round tip, blown a little to one side.
		var rows: Array[PackedVector3Array] = []
		for down: int in 7:
			var part: float = down / 6.0
			var half: float = 0.115 * sqrt(maxf(1.0 - pow(part, 2.4), 0.0))
			var row := PackedVector3Array()
			for j: int in 5:
				var across: float = j / 2.0 - 1.0
				row.append(at + Vector3(across * half, -part * 0.25, 0.05 * sin(part * 2.2) + 0.012 * sin(across * 3.0 + i)))
			rows.append(row)
		var tint: Color = tints[i % tints.size()]
		k.cloth(rows, func(row: int, _j: int) -> Color: return CREAM if row == 1 else tint)
		if i % 5 == 2:
			_tiny_snail(k, at + Vector3(0, -0.14, 0.05), 0.09)

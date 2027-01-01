extends Node3D
## The crew hangs the gloves by their cuffs. The cords loop back into the wool.

const WOOD := Color("#A25331")
const HONEY := Color("#EF9441")
const YARN := Color("#FFF2CE")
const INK := Color("#412046")
const HEAT := Color("#FF8127")
const SNOW := Color("#EBF8FF")
const WOOLS := [Color("#E33154"), Color("#00A89F"), Color("#9252DC"), Color("#FFA525")]
var writing: Label3D
## The glove whose battery lies out on the ice during the test.
var _test: Node3D

func _ready() -> void:
	name = "GloveRail"
	position = WarmerQuest.stop()
	rotation_degrees.y = 30
	RoundKit.node(self, "Pegs", "glove_rail", _rail)
	var box := RoundKit.node(self, "Box", "warmer_box", _box, Vector3(0, 3.02, 0.01), Vector3(-17, 0, 0))
	writing = MaybeYardProps.words(box, "", Vector3(0, 0, 0.225), INK, 0.0026)
	writing.font = ScopeTheme.body_font()
	writing.font_size = 48
	writing.width = 484
	writing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_test = RoundKit.node(self, "IceTest", "warmer_ice_test", _ice_test, Vector3(0, 0, 0.72))
	add_child(TunnelLook.label("HAND WARMERS", Vector3.UP * 4.1))
	var glow := OmniLight3D.new()
	glow.light_color = HEAT
	glow.light_energy = 1.35
	glow.omni_range = 2.3
	glow.position = Vector3(0, 1.36, 1.05)
	add_child(glow)
	GameState.side_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[WarmerQuest.ID]
	visible = row.stage != ""
	_test.visible = row.found & 2 and row.stage in ["asked", "ran", "hours", "why"]
	writing.text = WarmerQuest.line(row.pick if row.pick in WarmerQuest.PICKS else "original")
	writing.modulate = Color("#254F9C") if row.pick == "ice" else INK

static func _box(k: RoundKit) -> void:
	k.box(Vector3(1.55, 0.85, 0.4), WOOLS[0], Vector3.ZERO)
	k.box(Vector3(1.59, 0.15, 0.44), HONEY, Vector3.UP * 0.4)
	k.box(Vector3(1.42, 0.66, 0.04), YARN, Vector3(0, -0.03, 0.2))

static func _ice_test(k: RoundKit) -> void:
	k.ball(Vector3(1.5, 0.2, 0.62), SNOW, Vector3(0, 0.03, 0))
	k.frame = RoundKit.pose(Vector3(-0.3, 0.26, 0), Vector3(-90, 0, 0))
	_glove(k, Vector3.ZERO, WOOLS[2], 1)
	k.frame = Transform3D.IDENTITY
	k.box(Vector3(0.28, 0.17, 0.36), WOOLS[1], Vector3(0.5, 0.2, 0.02), Vector3(0, -14, 0), 0.06, 0.05)
	k.box(Vector3(0.13, 0.1, 0.07), INK, Vector3(0.54, 0.2, -0.19), Vector3(0, -14, 0), 0.03, 0.02)
	k.tube(RoundKit.curve([Vector3(0.53, 0.21, -0.22), Vector3(0.4, 0.14, -0.3), Vector3(0.12, 0.16, -0.27), Vector3(-0.1, 0.3, -0.2)]), 0.024, INK)

static func _rail(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		var foot := Vector3(side * 1.55, 0, 0)
		k.can(0.14, 0.12, 2.6, WOOD, foot)
		k.ball(Vector3(0.7, 0.34, 0.65), SNOW, foot)
		k.ball(Vector3(0.36, 0.21, 0.35), SNOW, foot + Vector3.UP * 2.6)
	k.box(Vector3(3.7, 0.4, 0.24), WOOD, Vector3.UP * 2.27)
	k.box(Vector3(3.64, 0.23, 0.09), HONEY, Vector3(0, 2.28, 0.11))
	for i: int in 9:
		k.ball(Vector3(0.77, 0.17 + 0.07 * (i % 3), 0.39), SNOW, Vector3((i - 4) * 0.39, 2.49, 0))
	for i: int in WOOLS.size():
		var at := Vector3((i - 1.5) * 0.84, 2.26, 0.38)
		k.rod(at + Vector3.FORWARD * 0.3, at, 0.065, WOOD)
		k.ball(Vector3.ONE * 0.19, HONEY, at)
		_glove(k, at + Vector3.DOWN * 0.73, WOOLS[i], 1 if i % 2 else -1)

static func _glove(k: RoundKit, p: Vector3, wool: Color, side: int) -> void:
	k.tube(RoundKit.curve([p + Vector3(-0.12, 0.43, 0), p + Vector3(0, 0.79, -0.05),
		p + Vector3(0.22, 0.59, 0), p + Vector3(0.11, 0.36, 0)]), 0.03, INK)
	k.box(Vector3(0.61, 0.74, 0.4), wool, p, Vector3.ZERO, 0.17, 0.14)
	for i: int in 4:
		var finger := p + Vector3((i - 1.5) * 0.14, -0.35 - 0.08 * sin(i), 0)
		k.ball(Vector3(0.185, 0.54, 0.34), wool, finger)
	k.ball(Vector3(0.23, 0.49, 0.3), wool, p + Vector3(side * 0.279, -0.1, 0.04), Vector3(0, 0, side * 32))
	k.box(Vector3(0.63, 0.24, 0.44), wool.darkened(0.15), p + Vector3.UP * 0.36, Vector3.ZERO, 0.14, 0.09)
	for i: int in 9:
		var x := (i - 4) * 0.065
		k.ball(Vector3(0.071, 0.24, 0.1), YARN if i % 2 else wool, p + Vector3(x, 0.36, 0.2))
	# Rows of paired stitches around the warmer's orange light.
	for i: int in range(-2, 3):
		for j: int in range(-2, 3):
			var v := p + Vector3(i * 0.1, j * 0.09, 0.2 - abs(i) * 0.008)
			var bright := absi(i) + absi(j) <= 1
			var color := HEAT if bright else YARN if abs(j) == 2 else wool.lightened(0.22)
			for s: int in [-1, 1]:
				k.ball(Vector3(0.04, 0.092, 0.045), color, v + Vector3.RIGHT * s * 0.02,
					Vector3(0, 0, -s * 30), 6, RoundKit.GLOW if bright else RoundKit.MATTE)

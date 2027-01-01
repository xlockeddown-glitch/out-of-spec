class_name CoatHooks
extends Node3D
## The ledge by the north wall of the Lava Tubes hub. It is always there. Slice 1210 puts Ilse's
## eleven coat hooks over it, and on the days her class is in the crawlspace their coats hang here.

const Q := preload("res://scripts/quest/eleven_hooks_quest.gd")
const RUST := Color("#8C4350")
const CLAY := Color("#C4694F")
const WARM := Color("#E59A6E")
const DUSK := Color("#63405F")
const INK := Color("#402746")
const WOOD := Color("#EDBE7C")
const WOOD_DARK := Color("#C98F55")
const BRASS := Color("#FFB03D")
const PAINT := Color("#FFF8DA")
const BRINE := Color("#22CDB9")
const SIGN_TINT := Color("ffe3a3")
## The same place as the page draws it (HoseView).
const PAGE_ROCK := Color("#4B3049")
const PAGE_LUMP := Color("#5A3B56")
const PAGE_STRIPES: Array[Color] = [Color("#8C4F5B"), Color("#B5654F"), Color("#6E4466")]
const PAGE_LEDGE := Color("#9A5A55")
const PAGE_LEDGE_TOP := Color("#D08A6C")
const PAGE_DARK := Color("#2B1B2E")
const PAGE_WOOD_LIT := Color("#FFE0AE")
const PAGE_BRINE_LIT := Color("#8DF5E4")
const PAGE_GLOVE := Color("#F4764F")
const PAGE_MITTEN := Color("#F7D154")
const COATS: Array[Color] = [Color("#F4564E"), Color("#FFB03D"), Color("#3FA7E0"), Color("#F58FB4"), Color("#58C27D"),
	Color("#9A7BE0"), Color("#FF8A4C"), Color("#2FC4B8"), Color("#F7D154"), Color("#D9648F"), Color("#7FB8F0")]
const PAGE_LAMP := Color("#FFD97B")
const PAGE_CLEAR := Color("#CFE6E4")
const PAGE_AIR := Color("#F3FFFD")
const PAGE_AIR_EDGE := Color("#9CCFCB")
const PAGE_LENS_BACK := Color("#E9F4F1")
const ROCKS: Array[Color] = [Color("#9A7BE0"), Color("#3FA7E0"), Color("#F4564E"), Color("#58C27D"), Color("#FFB03D"),
	Color("#F58FB4"), Color("#2FC4B8"), Color("#F7D154"), Color("#D9648F"), Color("#7FB8F0"), Color("#FF8A4C")]
## What is painted over each hook: a hen, a cat, a tortoise, a rabbit, a fish, a mouse, a snail, the tortoise again, a bee, an elephant and a hedgehog.
const ANIMALS: Array[int] = [0, 1, 2, 3, 4, 5, 6, 2, 7, 8, 9]
## Where the first hook is. The rail ends before the arch, which hides what is under it from the camera.
const FIRST_X := -5.0
## Where Ilse stands, on the low end of the ledge, so she needs no room on the floor.
const ILSE := Vector3(2.9, 0.06, 0.42)
const FACE := Vector3(90, 0, 0)

var rail := Node3D.new()
var coats := MeshInstance3D.new()
var ilse: Node3D
var sign: Label3D
var _fixed := Node3D.new()
var _marks := MeshInstance3D.new()
var _hose := MeshInstance3D.new()


func _ready() -> void:
	name = "CoatHooks"
	position = Vector3(0, 0, Q.stop().z - TunnelRock.CELL_M * 0.5)
	RoundKit.node(self, "Ledge", "coat_ledge", _ledge)
	TunnelWalker.prop_box(self, Vector3(-0.8, 0.5, 0.35), Vector3(9.9, 1.0, 0.7))
	add_child(_fixed)
	_fixed.add_child(rail)
	rail.position = Vector3(FIRST_X, Q.tune().first_cm * 0.01, 0.34)
	RoundKit.node(rail, "Rail", "coat_rail", _rail)
	for part: MeshInstance3D in [coats, _marks]:
		rail.add_child(part)
	_fixed.add_child(_hose)
	RoundKit.node(_fixed, "Lantern", "coat_lantern", _lantern, Vector3(-2.55, 2.45, 0.62))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-2.55, 1.95, 1.0)
	lamp.light_color = Color("#FFB664")
	lamp.omni_range = 4.2
	lamp.light_energy = 1.3
	_fixed.add_child(lamp)
	sign = TunnelLook.label(Q.line("sign"), Vector3(-1.5, 3.2, 0.5), SIGN_TINT)
	_fixed.add_child(sign)
	GameState.side_changed.connect(show_row)
	GameState.quests_changed.connect(show_row)
	GameState.farm_loaded.connect(show_row)
	GameClock.day_started.connect(show_row.unbind(1))
	GameClock.guest_time_shown.connect(show_row)
	show_row()


func show_row() -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	_fixed.visible = Q.stands(GameState)
	_show_ilse(Q.offered(GameState))
	if not _fixed.visible:
		return
	rail.rotation.z = atan((Q.rail_end(row) - Q.tune().first_cm) * 0.01 / _long())
	_marks.visible = row.pick != ""
	if _marks.visible:
		_marks.mesh = RoundKit.made("coat_marks_" + row.pick, _mark_all.bind(row.pick))
	coats.visible = Q.class_is_here(GameState)
	if coats.visible and coats.mesh == null:
		coats.mesh = RoundKit.made("coat_eleven", _coats)
	_hose.visible = row.stage in ["hose", "middle", "level", "hung"]
	if _hose.visible:
		var away: bool = row.stage in ["level", "hung"]
		_hose.mesh = RoundKit.made("coat_hose_" + str(away), _coil if away else _hose_out)


func _show_ilse(here: bool) -> void:
	if here == (ilse != null):
		return
	if not here:
		ilse.queue_free()
		ilse = null
		return
	ilse = Node3D.new()
	ilse.name = "Ilse"
	ilse.position = ILSE
	add_child(ilse)
	var figure := NpcFigure.make("ilse")
	(figure.get_node(^"NameTag") as Node3D).visible = false
	(figure.get_node(^"MoodIcon") as Node3D).visible = false
	figure.rotation.y = ChancePerson.REST
	# The lantern is too far away to show her face.
	var glow := OmniLight3D.new()
	glow.position = Vector3(-0.5, 1.9, 1.3)
	glow.light_color = Color("#FFB664")
	glow.omni_range = 2.8
	glow.light_energy = 0.9
	ilse.add_child(glow)
	ilse.add_child(figure)
	CuteLook.add_blob_shadow(ilse, Vector2(0.75, 0.75))
	ilse.add_child(TunnelLook.label(NpcMoods.definition("ilse").name.to_upper(), Vector3.UP * ChancePerson.SIGN_M, SIGN_TINT))


# --- Shapes ----------------------------------------------------------------------

## From the first hook to the last one, in meters.
static func _long() -> float:
	return (Q.tune().hooks - 1) * Q.tune().apart_m


static func _ledge_top(x: float) -> float:
	var ends: Array = Q.tune().ledge_cm
	return lerpf(ends[0], ends[1], clampf((x - FIRST_X) / _long(), -0.1, 1.14)) * 0.01


static func _ledge(k: RoundKit) -> void:
	var lean := Vector3(0, 0, -rad_to_deg(atan((Q.tune().ledge_cm[0] - Q.tune().ledge_cm[1]) * 0.01 / _long())))
	# The wall behind the hooks, and the colored layers in it that run the way the ledge does.
	for i: int in 6:
		var x := -5.1 + i * 1.7
		var tall := 2.5 + sin(i * 2.3) * 0.18
		k.box(Vector3(2.0, tall, 0.5), DUSK.lerp(RUST, 0.3 + 0.2 * sin(i * 1.7)), Vector3(x, tall * 0.5 - 0.05, 0.05), lean + Vector3(0, sin(i * 3.1) * 3, 0), 0.22, 0.16)
	for i: int in 3:
		var path: Array[Vector3] = []
		for j: int in 12:
			var x := -5.9 + j * 0.87
			path.append(Vector3(x, _ledge_top(x) + 0.5 + i * 0.52 + sin(j * 0.9 + i * 2.0) * 0.025, 0.26))
		k.tube(path, [0.1, 0.07, 0.085][i], [CLAY, WARM, CLAY][i], 8)
	for i: int in 8:
		var x := -5.1 + i * 1.21
		var top := _ledge_top(x)
		k.box(Vector3(1.34, top + 0.1, 0.66 + 0.05 * sin(i * 2.6)), RUST.lerp(CLAY, 0.4 + 0.2 * sin(i * 1.9)), Vector3(x, top * 0.5 - 0.05, 0.35), lean, 0.2, minf(0.12, top * 0.4))
		k.box(Vector3(1.28, 0.07, 0.58), WARM.lerp(CLAY, 0.15 + 0.15 * sin(i * 2.9)), Vector3(x, top, 0.36), lean, 0.18, 0.033)
	# A rounded stone on the ledge, where a corner of the cave rock comes through the wall.
	var bulge: float = FIRST_X + 9.45 * Q.tune().apart_m
	k.ball(Vector3(0.9, 0.72, 0.56), DUSK.lerp(CLAY, 0.55), Vector3(bulge, _ledge_top(bulge) + 0.26, 0.28), lean, 16)
	k.ball(Vector3(0.5, 0.36, 0.42), DUSK.lerp(CLAY, 0.75), Vector3(bulge - 0.48, _ledge_top(bulge) + 0.13, 0.36), lean, 14)
	for i: int in 7:
		var x := -5.5 + i * 1.5
		k.ball(Vector3(0.34, 0.24, 0.28) * (0.8 + 0.3 * sin(i * 4.1)), DUSK.lerp(CLAY, 0.5), Vector3(x, 0.05, 0.72), Vector3(0, i * 40, 0), 10)


static func _rail(k: RoundKit) -> void:
	var long := _long()
	k.box(Vector3(long + 0.7, 0.2, 0.09), WOOD, Vector3(long * 0.5, 0, 0), Vector3.ZERO, 0.04, 0.035)
	k.box(Vector3(long + 0.5, 0.03, 0.02), WOOD_DARK, Vector3(long * 0.5, 0.055, 0.047), Vector3.ZERO, 0.009, 0.008)
	k.box(Vector3(long + 0.5, 0.03, 0.02), WOOD_DARK, Vector3(long * 0.5, -0.055, 0.047), Vector3.ZERO, 0.009, 0.008)
	for i: int in int(Q.tune().hooks):
		var at := Vector3(i * Q.tune().apart_m, 0, 0.05)
		k.can(0.085, 0.075, 0.035, BRASS, at, FACE, 18)
		k.box(Vector3(0.1, 0.018, 0.02), PAINT, at + Vector3(0, 0, 0.032), Vector3.ZERO, 0.008, 0.008)
		k.tube(RoundKit.curve([at + Vector3(0, -0.03, 0.03), at + Vector3(0, -0.06, 0.11), at + Vector3(0, -0.13, 0.15), at + Vector3(0, -0.13, 0.22), at + Vector3(0, -0.05, 0.25)] as Array[Vector3]), 0.021, BRASS, 8)
		k.ball(Vector3.ONE * 0.06, BRASS, at + Vector3(0, -0.04, 0.25), Vector3.ZERO, 10)


static func _lantern(k: RoundKit) -> void:
	k.rod(Vector3.ZERO, Vector3(0, -0.36, 0), 0.014, PAINT, 6)
	k.ball(Vector3.ONE * 0.08, BRASS, Vector3.ZERO)
	var at := Vector3(0, -0.66, 0)
	k.can(0.13, 0.12, 0.2, Color("#FFD97B"), at, Vector3.ZERO, 14, 0.05, RoundKit.GLOW)
	k.can(0.16, 0.15, 0.06, INK, at + Vector3.DOWN * 0.05)
	k.can(0.17, 0.06, 0.1, INK, at + Vector3.UP * 0.19)
	for i: int in 4:
		var side := Vector3(0.135, 0, 0).rotated(Vector3.UP, TAU * (i + 0.5) / 4)
		k.rod(at + side, at + side + Vector3.UP * 0.2, 0.012, INK, 6)


## Ilse's end beside her, the other one where the player stands, and the rest on the ground.
static func _hose_out(k: RoundKit) -> void:
	var path: Array[Vector3] = [Vector3(2.4, 1.5, 0.66), Vector3(2.36, 0.8, 0.72), Vector3(2.15, 0.12, 0.86), Vector3(1.0, 0.06, 1.0),
		Vector3(-0.8, 0.06, 0.84), Vector3(-2.6, 0.06, 1.05), Vector3(-4.2, 0.06, 1.0), Vector3(-5.2, 0.12, 0.9), Vector3(-5.4, 0.8, 0.76), Vector3(-5.42, 1.5, 0.7)]
	k.tube(RoundKit.curve(path, 7), 0.04, BRINE, 9)
	for end: Vector3 in [path[0], path[-1]]:
		k.rod(end, end + Vector3.UP * 0.22, 0.042, Color("#D8ECEA"), 9)
		k.ring(0.046, 0.016, PAINT, end + Vector3.UP * 0.22)


static func _coil(k: RoundKit) -> void:
	var peg := Vector3(-5.72, 1.35, 0.3)
	k.can(0.05, 0.06, 0.24, WOOD_DARK, peg, FACE)
	for i: int in 4:
		k.ring(0.24 + i * 0.012, 0.035, BRINE.lerp(Color("#BFF3EA"), i * 0.12), peg + Vector3(0.01 * i, -0.2, 0.06 + i * 0.055), Vector3(90, 0, i * 7.0), 24)
	k.rod(peg + Vector3(0.24, -0.24, 0.24), peg + Vector3(0.27, -0.62, 0.24), 0.035, BRINE)
	k.ring(0.04, 0.014, PAINT, peg + Vector3(0.27, -0.63, 0.24))


static func _mark_all(k: RoundKit, pick: String) -> void:
	for i: int in int(Q.tune().hooks):
		var at := Vector3(i * Q.tune().apart_m, 0.3, 0.0)
		k.box(Vector3(0.36, 0.25, 0.05), PAINT if pick != "rocks" else WOOD_DARK, at, Vector3(0, 0, sin(i * 2.7) * 3), 0.022, 0.02)
		at.z = 0.035
		var tint: Color = ROCKS[i]
		match pick:
			"names":  # A child's wavy letters, too small to read from here.
				for j: int in 2:
					var word: Array[Vector3] = []
					for n: int in 9:
						word.append(at + Vector3(-0.12 + n * (0.03 if j == 0 else 0.018), 0.045 - j * 0.09 + (0.03 if (n + i) % 2 else -0.02), 0))
					k.tube(word, 0.011, tint.darkened(0.25) if j == 0 else INK, 5)
			"rocks":
				k.ball(Vector3(0.2, 0.15, 0.12), tint, at + Vector3(0, 0, 0.03), Vector3(0, 0, i * 31), 7)
				k.ball(Vector3(0.07, 0.05, 0.04), tint.lightened(0.5), at + Vector3(-0.04, 0.035, 0.085), Vector3(0, 0, i * 31), 7)
			"animals":
				_animal(k, ANIMALS[i], tint, at)


## One of the ANIMALS, painted thick.
static func _animal(k: RoundKit, kind: int, tint: Color, at: Vector3) -> void:
	k.ball(Vector3(0.17, 0.12, 0.03), tint, at + Vector3(0, -0.015, 0), Vector3.ZERO, 14)
	var head := at + Vector3(0.085, 0.045, 0.004)
	if kind == 4:
		k.ball(Vector3(0.08, 0.11, 0.025), tint.darkened(0.15), at + Vector3(-0.1, -0.015, 0), Vector3(0, 0, 20), 8)
		head = at + Vector3(0.04, 0.005, 0.006)
	else:
		k.ball(Vector3(0.085, 0.085, 0.035), tint.lightened(0.15), head, Vector3.ZERO, 12)
	k.ball(Vector3(0.018, 0.022, 0.014), INK, head + Vector3(0.012, 0.01, 0.018), Vector3.ZERO, 8)
	match kind:
		0:
			k.ball(Vector3(0.04, 0.03, 0.02), Color("#F4564E"), head + Vector3(-0.005, 0.045, 0), Vector3.ZERO, 8)
			k.ball(Vector3(0.035, 0.02, 0.02), BRASS, head + Vector3(0.048, -0.004, 0), Vector3.ZERO, 8)
			k.ball(Vector3(0.09, 0.05, 0.025), tint.darkened(0.15), at + Vector3(-0.09, 0.025, 0), Vector3(0, 0, -35), 8)
		1:
			for side: int in [-1, 1]:
				k.ball(Vector3(0.03, 0.05, 0.02), tint, head + Vector3(side * 0.026, 0.042, 0), Vector3(0, 0, side * -18), 6)
			k.tube(RoundKit.curve([at + Vector3(-0.07, -0.02, 0), at + Vector3(-0.13, 0.0, 0), at + Vector3(-0.12, 0.07, 0)] as Array[Vector3]), 0.01, tint, 6)
		2:
			k.ball(Vector3(0.15, 0.11, 0.05), tint.darkened(0.25), at + Vector3(-0.01, 0.01, 0.006), Vector3.ZERO, 12)
			for i: int in 3:
				k.ball(Vector3(0.035, 0.035, 0.02), tint.lightened(0.35), at + Vector3(-0.045 + i * 0.037, 0.005 + (i % 2) * 0.022, 0.03), Vector3.ZERO, 8)
		3:
			for side: int in [-1, 1]:
				k.ball(Vector3(0.026, 0.085, 0.02), tint.lightened(0.15), head + Vector3(side * 0.018 - 0.01, 0.06, 0), Vector3(0, 0, side * -12), 8)
			k.ball(Vector3(0.045, 0.045, 0.03), PAINT, at + Vector3(-0.09, 0, 0.004), Vector3.ZERO, 8)
		5:
			for side: int in [-1, 1]:
				k.ball(Vector3(0.06, 0.06, 0.02), tint.darkened(0.15), head + Vector3(side * 0.036 - 0.008, 0.04, -0.002), Vector3.ZERO, 10)
			k.tube(RoundKit.curve([at + Vector3(-0.07, -0.05, 0), at + Vector3(-0.12, -0.07, 0), at + Vector3(-0.14, -0.02, 0), at + Vector3(-0.16, -0.04, 0)] as Array[Vector3]), 0.006, tint.darkened(0.15), 6)
		6:
			k.ball(Vector3(0.15, 0.15, 0.05), tint.darkened(0.25), at + Vector3(-0.04, 0.03, 0.006), Vector3.ZERO, 14)
			k.ring(0.035, 0.008, tint.lightened(0.4), at + Vector3(-0.04, 0.03, 0.032), Vector3(90, 0, 0), 14)
			for side: int in [-1, 1]:
				k.tube([head + Vector3(side * 0.015, 0.02, 0), head + Vector3(side * 0.03 + 0.005, 0.07, 0)] as Array[Vector3], 0.006, tint, 6)
		7:
			for i: int in 2:
				k.ball(Vector3(0.022, 0.108, 0.02), INK, at + Vector3(-0.045 + i * 0.045, -0.015, 0.012), Vector3.ZERO, 8)
			for side: int in [-1, 1]:
				k.ball(Vector3(0.045, 0.085, 0.02), Color("#A9DCEC"), at + Vector3(-0.025 + side * 0.024, 0.066, 0.002), Vector3(0, 0, side * -22), 8)
		8:
			k.ball(Vector3(0.075, 0.095, 0.02), tint.darkened(0.2), head + Vector3(-0.045, -0.002, 0.012), Vector3.ZERO, 10)
			k.tube(RoundKit.curve([head + Vector3(0.03, -0.01, 0), head + Vector3(0.06, -0.05, 0), head + Vector3(0.05, -0.1, 0), head + Vector3(0.075, -0.115, 0)] as Array[Vector3]), 0.012, tint.lightened(0.15), 6)
			for side: int in [-1, 1]:
				k.ball(Vector3(0.035, 0.06, 0.02), tint, at + Vector3(side * 0.045 - 0.01, -0.075, 0), Vector3.ZERO, 8)
		9:
			for i: int in 7:
				var way := Vector3(0, 1, 0).rotated(Vector3.BACK, -0.35 + i * 0.33)
				k.tube([at + Vector3(-0.02, -0.01, 0) + way * 0.03, at + Vector3(-0.02, -0.01, 0) + way * Vector3(0.12, 0.1, 0)] as Array[Vector3], 0.016, tint.darkened(0.3), 6, 0.2)


static func _coats(k: RoundKit) -> void:
	for i: int in int(Q.tune().hooks):
		_coat(k, Vector3(i * Q.tune().apart_m, -0.16, 0.2), COATS[i], i)


static func _coat(k: RoundKit, at: Vector3, tint: Color, i: int) -> void:
	var trim := PAINT if i % 3 else BRASS
	var long := 0.44 + 0.05 * sin(i * 2.2)
	k.ring(0.035, 0.009, INK, at + Vector3(0, 0.0, 0), FACE, 12)
	k.box(Vector3(0.36, long, 0.2), tint, at + Vector3(0, -0.06 - long * 0.5, 0), Vector3(0, sin(i * 1.3) * 8, 0), 0.095, 0.08)
	k.box(Vector3(0.38, 0.055, 0.22), trim, at + Vector3(0, -0.05 - long, 0), Vector3(0, sin(i * 1.3) * 8, 0), 0.1, 0.025)
	for side: int in [-1, 1]:
		var shoulder := at + Vector3(side * 0.14, -0.12, 0)
		var cuff := at + Vector3(side * (0.235 + 0.015 * sin(i * 3.7 + side)), -0.4, 0.03)
		k.tube(RoundKit.curve([shoulder, shoulder.lerp(cuff, 0.5) + Vector3(side * 0.04, 0.03, 0), cuff] as Array[Vector3]), 0.062, tint.darkened(0.08), 9)
		k.ball(Vector3(0.14, 0.05, 0.14), trim, cuff, Vector3(0, 0, side * 12), 10)
		k.box(Vector3(0.1, 0.09, 0.03), tint.darkened(0.15), at + Vector3(side * 0.095, -0.06 - long * 0.68, 0.1), Vector3.ZERO, 0.014, 0.013)
	if i % 2:  # A hood with a fluffy edge. The others have a collar.
		k.ball(Vector3(0.25, 0.2, 0.17), tint.darkened(0.08), at + Vector3(0, -0.07, -0.03), Vector3.ZERO, 12)
		k.ring(0.085, 0.032, PAINT, at + Vector3(0, -0.07, 0.065), Vector3(74, 0, 0), 16)
	else:
		k.ring(0.085, 0.036, tint.lightened(0.35), at + Vector3(0, -0.065, 0.01), Vector3(14, 0, 0), 16)
	for j: int in 3:
		k.ball(Vector3(0.034, 0.034, 0.02), trim, at + Vector3(0, -0.17 - j * 0.1, 0.103), Vector3.ZERO, 8)

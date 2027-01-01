class_name SquareUmbrellas
extends Node3D
## Dr. Tibby's three dust umbrellas at Station Square with a small table under each, and her dust meter
## (slice 1131). They open and shut by the clock and the strip, so everybody sees the same. Until they
## have two marks, lunch lies on the ground. Sizes and tints are [PLACEHOLDER].

const SIGN := "DUST METER"
const CLOTH: Array[Color] = [Color("#e0705f"), Color("#3f8f93"), Color("#8c6bb0")]
const TABLE_M: float = 0.62
const TABLE_TOP_M: float = 0.72
const CLOTH_M: float = 1.12
const CLOTH_UP_M: float = 2.02
## Width and height of a shut umbrella beside an open one.
const SHUT := Vector2(0.15, 1.9)
const OPENS_PER_S: float = 3.2
const LATER_S: float = 0.14
const DIAL_UP_M: float = 1.28
## The needle turns this far each way from the middle of the dial.
const DIAL_TURN: float = 1.9
const DARK_FROM_H: float = 18.5
const DARK_TO_H: float = 6.5
## Slice 1133: with the joint crossed they open and shut this often.
const WILD_S: float = 4.0

var umbrellas: Array[Node3D] = []
## How far each one is open, 0 to 1.
var open: Array[float] = []
var meter: Node3D
var _cloths: Array[Node3D] = []
var _lamps: Array[Node3D] = []
var _tidy: Array[Node3D] = []
var _spilled: Array[Node3D] = []
var _solids: Array[StaticBody3D] = []
var _needle: Node3D
var _strip: Node3D
var _pegs: Node3D
var _late: Array[float] = []
var _pending: bool = false
var _sign: Label3D


func _ready() -> void:
	name = "SquareUmbrellas"
	for nth: int in UmbrellaQuest.SPOTS.size():
		var stand: Node3D = ClaimPatch._piece(self, "Umbrella%d" % nth, UmbrellaQuest.SPOTS[nth], 20.0 + nth * 50.0)
		umbrellas.append(stand)
		RoundKit.node(stand, "Table", "umbrella_table", _draw_table)
		_cloths.append(RoundKit.node(stand, "Cloth", "umbrella_cloth_%d" % nth, _draw_cloth.bind(CLOTH[nth]), Vector3(0, CLOTH_UP_M, 0)))
		_tidy.append(RoundKit.node(stand, "Lunch", "umbrella_lunch", _draw_lunch.bind(false)))
		_spilled.append(RoundKit.node(stand, "SpilledLunch", "umbrella_spilled", _draw_lunch.bind(true)))
		_lamps.append(RoundKit.node(stand, "Lamp", "umbrella_lamp", _draw_lamp, Vector3(0.2, CLOTH_UP_M + 0.02, -0.2)))
		RoundKit.node(_lamps[nth], "Light", "umbrella_light", _draw_light)
		CuteLook.add_blob_shadow(stand, Vector2(0.7, 0.7))
		_solids.append(ClaimPatch.solid(stand, Vector3(TABLE_M * 1.5, 1.0, TABLE_M * 1.5)))
		open.append(0.0)
		_late.append(0.0)
	meter = ClaimPatch._piece(self, "DustMeter", UmbrellaQuest.METER, QuillShip.FACE_VIEW_DEG)
	RoundKit.node(meter, "Post", "dust_meter", _draw_meter)
	_needle = RoundKit.node(meter, "Needle", "dust_needle", _draw_needle, Vector3(0, DIAL_UP_M, -0.16))
	_strip = RoundKit.node(meter, "Strip", "dust_strip", _draw_strip)
	_pegs = RoundKit.node(meter, "Pegs", "dust_pegs", _draw_pegs)
	CuteLook.add_blob_shadow(meter, Vector2(0.35, 0.35))
	_solids.append(ClaimPatch.solid(meter, Vector3(0.5, 1.6, 0.4)))
	for solid: StaticBody3D in _solids:
		solid.collision_layer = 0
	_sign = ZoomLabel.new()
	_sign.font_size = 40
	_sign.pixel_size = 0.011
	ZoomLabel.dress(_sign, TryoutCornerProps.CREAM)
	_sign.add_to_group(ZoomLabel.GROUP)
	_sign.text = SIGN
	_sign.position = Vector3(0, 1.95, 0)
	meter.add_child(_sign)
	GameState.side_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()
	for nth: int in open.size():
		open[nth] = float(_should_open())
		_pose(nth)


func refresh() -> void:
	visible = UmbrellaQuest.are_up(GameState)
	set_process(visible)
	set_physics_process(true)
	var row: Dictionary = UmbrellaQuest.row_of(GameState)
	var calm: bool = UmbrellaQuest.is_calm(GameState)
	_strip.visible = row.stage not in ["shake", "marks", "fit"]
	_pegs.visible = calm
	for nth: int in umbrellas.size():
		var at: Vector3 = ClaimPatch.ground(UmbrellaQuest.spot(nth, row.pick))
		if not at.is_equal_approx(umbrellas[nth].position):
			umbrellas[nth].position = at
			_solids[nth].collision_layer = 0  # Somebody may be standing there.
		_tidy[nth].visible = calm
		_spilled[nth].visible = not calm
		_lamps[nth].visible = row.pick == "lamps"


## Nothing here is solid until the umbrellas are up, or while somebody stands in the place of one.
func _physics_process(_delta: float) -> void:
	var waiting: bool = false
	for solid: StaticBody3D in _solids:
		if not visible:
			solid.collision_layer = 0
		elif solid.collision_layer == 0:
			if QuillShip.is_clear(solid):
				solid.collision_layer = 1
			else:
				waiting = true
	set_physics_process(waiting)


func _should_open() -> bool:
	if ButtonQuest.all_on(GameState):
		return fmod(GameClock.elapsed_days * GameClock.DEFAULT_SECONDS_PER_DAY, WILD_S * 2.0) < WILD_S
	return UmbrellaQuest.is_open(UmbrellaQuest.marks_now(GameState), GameClock.get_hour())


func _process(delta: float) -> void:
	var should: bool = _should_open()
	for nth: int in open.size():
		if (open[nth] > 0.5) == should and open[nth] in [0.0, 1.0]:
			_late[nth] = nth * LATER_S
			continue
		_late[nth] -= delta
		if _late[nth] <= 0.0:
			open[nth] = move_toward(open[nth], float(should), OPENS_PER_S * delta)
			_pose(nth)
	var i: int = floori(GameClock.get_hour() / GameClock.HOURS_PER_DAY * UmbrellaQuest.READINGS) % UmbrellaQuest.READINGS
	var to: float = remap(UmbrellaQuest.strip()[i], 0, UmbrellaQuest.TOP, DIAL_TURN, -DIAL_TURN)
	_needle.rotation.z = lerpf(_needle.rotation.z, to, 1.0 - exp(-9.0 * delta))
	var dark: bool = GameClock.get_hour() >= DARK_FROM_H or GameClock.get_hour() < DARK_TO_H
	for lamp: Node3D in _lamps:
		lamp.get_child(0).visible = dark


## Shut, the cloth hangs down narrow and long. It swings a little past open.
func _pose(nth: int) -> void:
	var far: float = open[nth]
	var eased: float = far * far * (3.0 - 2.0 * far) + 0.12 * sin(far * PI)
	_cloths[nth].scale = Vector3(lerpf(SHUT.x, 1.0, eased), lerpf(SHUT.y, 1.0, eased), lerpf(SHUT.x, 1.0, eased))


# --- What E does here -------------------------------------------------------------

func target() -> Dictionary:
	if not visible or not CoopWalkers.on_foot() or not UmbrellaQuest.offered(GameState):
		return {}
	var stage: String = UmbrellaQuest.row_of(GameState).stage
	if stage not in UmbrellaQuest.AT_METER or ClaimCase.foot_of(GameState, GameState.local_player_id).distance_to(UmbrellaQuest.METER) > UmbrellaQuest.REACH_M:
		return {}
	return {"at": meter.position + Vector3.UP * 1.2, "verb": UmbrellaQuest.line("verb_" + stage), "action": &"interact", "tryout": -1, "meter": UmbrellaQuest.STEPS[stage][0]}


func use(aimed: Dictionary) -> String:
	if _pending:
		return ""
	_pending = true
	var reply: Variant = await FarmCommands.request(&"side_step", [UmbrellaQuest.ID, aimed.meter])
	_pending = false
	return WellUI.said_by(reply)


# --- How they look ------------------------------------------------------------------

## A heavy round foot, the pole, and a round table on it.
static func _draw_table(kit: RoundKit) -> void:
	kit.lathe([Vector2(0.34, 0), Vector2(0.35, 0.05), Vector2(0.3, 0.1), Vector2(0.1, 0.13), Vector2(0.06, 0.2), Vector2(0.0, 0.2)] as Array[Vector2],
		[TryoutCornerProps.STEEL.darkened(0.2), TryoutCornerProps.STEEL, TryoutCornerProps.STEEL, TryoutCornerProps.WOOD_DARK, TryoutCornerProps.WOOD_DARK] as Array[Color], Vector3.ZERO, Vector3.ZERO, 22)
	kit.rod(Vector3(0, 0.1, 0), Vector3(0, CLOTH_UP_M + 0.42, 0), 0.032, TryoutCornerProps.WOOD_LIT, 12)
	kit.lathe([Vector2(0.0, TABLE_TOP_M - 0.05), Vector2(TABLE_M - 0.05, TABLE_TOP_M - 0.05), Vector2(TABLE_M, TABLE_TOP_M - 0.03), Vector2(TABLE_M, TABLE_TOP_M - 0.01), Vector2(TABLE_M - 0.03, TABLE_TOP_M), Vector2(0.0, TABLE_TOP_M)] as Array[Vector2],
		[TryoutCornerProps.WOOD, TryoutCornerProps.WOOD, TryoutCornerProps.WOOD_LIT, TryoutCornerProps.WOOD_LIT, TryoutCornerProps.WOOD_LIT] as Array[Color], Vector3.ZERO, Vector3.ZERO, 30)
	kit.ring(TABLE_M - 0.1, 0.012, TryoutCornerProps.CREAM, Vector3(0, TABLE_TOP_M - 0.002, 0), Vector3.ZERO, 30)
	kit.ball(Vector3(0.1, 0.07, 0.1), TryoutCornerProps.GOLD, Vector3(0, TABLE_TOP_M + 0.02, 0), Vector3.ZERO, 14)
	# Tibby's box of springs under the cloth, with a small horn to smell the dust with.
	kit.can(0.07, 0.07, 0.16, TryoutCornerProps.TEAL, Vector3(0, CLOTH_UP_M - 0.3, 0), Vector3.ZERO, 16)
	kit.ring(0.075, 0.014, TryoutCornerProps.GOLD, Vector3(0, CLOTH_UP_M - 0.28, 0), Vector3.ZERO, 16)
	kit.lathe([Vector2(0.015, 0), Vector2(0.02, 0.05), Vector2(0.05, 0.1), Vector2(0.056, 0.105), Vector2(0.03, 0.06), Vector2(0.0, 0.05)] as Array[Vector2],
		[TryoutCornerProps.GOLD] as Array[Color], Vector3(0, CLOTH_UP_M - 0.2, -0.06), Vector3(-80, 0, 0), 14)
	kit.ball(Vector3.ONE * 0.075, TryoutCornerProps.GOLD, Vector3(0, CLOTH_UP_M + 0.44, 0), Vector3.ZERO, 14)


## Eight stripes of cloth that sag between the ribs, with a scalloped edge. It hangs from y 0.42 down to 0.
static func _draw_cloth(kit: RoundKit, tint: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for j: int in 9:
		var far: float = j / 8.0
		var row := PackedVector3Array()
		for i: int in 64:
			var turn: float = i * TAU / 64.0
			var sag: float = absf(sin(turn * 4.0))
			var out: float = CLOTH_M * far * (1.0 - 0.045 * sag * far)
			row.append(Vector3(cos(turn) * out, 0.42 - 0.34 * pow(far, 1.5) - 0.035 * sag * far, sin(turn) * out))
		rows.append(row)
	# A short hanging edge below the last row.
	var edge := PackedVector3Array()
	for i: int in 64:
		var turn: float = i * TAU / 64.0
		var sag: float = absf(sin(turn * 4.0))
		var out: float = CLOTH_M * (1.0 - 0.045 * sag)
		edge.append(Vector3(cos(turn) * out, 0.04 - 0.035 * sag - 0.05 - 0.05 * sag, sin(turn) * out))
	rows.append(edge)
	var tints: Array[Color] = []
	for i: int in 64:
		@warning_ignore("integer_division")
		tints.append(TryoutCornerProps.CREAM if (i / 8) % 2 else tint)
	kit.skin(rows, tints, true, RoundKit.MATTE, false, true, true)
	for i: int in 8:
		var turn: float = i * TAU / 8.0
		var way := Vector3(cos(turn), 0, sin(turn))
		kit.tube(RoundKit.curve([Vector3(0, 0.38, 0), way * CLOTH_M * 0.5 + Vector3(0, 0.27, 0), way * CLOTH_M * 0.98 + Vector3(0, 0.05, 0)] as Array[Vector3], 4), 0.011, TryoutCornerProps.WOOD_DARK, 6)
		kit.ball(Vector3.ONE * 0.05, TryoutCornerProps.GOLD, way * CLOTH_M + Vector3(0, 0.06, 0), Vector3.ZERO, 10)


## A plate, a sandwich and a cup, on the table or beside it.
static func _draw_lunch(kit: RoundKit, spilled: bool) -> void:
	var plate := Vector3(-0.28, TABLE_TOP_M, -0.26) if not spilled else Vector3(-0.72, 0.02, -0.5)
	kit.lathe([Vector2(0.0, 0.0), Vector2(0.09, 0.0), Vector2(0.15, 0.022), Vector2(0.155, 0.03), Vector2(0.09, 0.014), Vector2(0.0, 0.012)] as Array[Vector2],
		[TryoutCornerProps.CREAM, TryoutCornerProps.CREAM, TryoutCornerProps.TEAL, TryoutCornerProps.CREAM, TryoutCornerProps.CREAM] as Array[Color], plate, Vector3(14 if spilled else 0, 0, 0), 22)
	var bread := Color("#d9a05b")
	var crumb := Color("#f6e0b0")
	for half: int in 2:
		var at: Vector3 = plate + Vector3(0.0, 0.03 + half * 0.05, 0.0)
		if spilled:
			at = [Vector3(-0.5, 0.03, -0.82), Vector3(-0.2, 0.03, -0.9)][half]
		var turn := Vector3(180 if spilled and half else 0, 25 + half * 40 * int(spilled), 0)
		kit.box(Vector3(0.17, 0.035, 0.15), bread, at, turn, 0.05, 0.015)
		kit.box(Vector3(0.15, 0.012, 0.13), crumb, at + Vector3(0, 0.032 if not half or spilled else -0.004, 0), turn, 0.04, 0.005)
		if half == 0:
			kit.ball(Vector3(0.18, 0.02, 0.16), Color("#7fb04f"), at + Vector3(0, 0.045, 0), turn, 14)
	var slices: Array[Vector3] = [plate + Vector3(0.02, 0.058, 0.02)]
	if spilled:
		slices = [Vector3(-0.38, 0.012, -0.72), Vector3(-0.1, 0.012, -0.74)]
	for slice: Vector3 in slices:
		kit.can(0.05, 0.05, 0.014, Color("#e2533f"), slice, Vector3.ZERO, 14)
	var cup := Vector3(0.3, TABLE_TOP_M, -0.2)
	var tip := Vector3.ZERO
	if spilled:
		cup = Vector3(0.62, 0.055, -0.62)
		tip = Vector3(0, 35, 90)
		for pool: Array in [[Vector3(0.38, 0.008, -0.7), 0.17], [Vector3(0.25, 0.008, -0.62), 0.1]]:
			kit.ball(Vector3(pool[1] * 2.0, 0.014, pool[1] * 1.6), Color("#8a5a3c"), pool[0], Vector3.ZERO, 18)
	kit.frame = RoundKit.pose(cup, tip)
	kit.lathe([Vector2(0.04, 0), Vector2(0.055, 0.02), Vector2(0.06, 0.11), Vector2(0.052, 0.11), Vector2(0.046, 0.03), Vector2(0.0, 0.025)] as Array[Vector2],
		[TryoutCornerProps.CORAL, TryoutCornerProps.CORAL, TryoutCornerProps.CREAM, TryoutCornerProps.CREAM, Color("#8a5a3c")] as Array[Color], Vector3.ZERO, Vector3.ZERO, 18)
	kit.tube(RoundKit.curve([Vector3(0.056, 0.085, 0), Vector3(0.1, 0.075, 0), Vector3(0.095, 0.035, 0), Vector3(0.055, 0.03, 0)] as Array[Vector3], 4), 0.011, TryoutCornerProps.CORAL, 8)
	kit.frame = Transform3D.IDENTITY


## A little lantern on a hook. Its light is a child, so it can go out by day.
static func _draw_lamp(kit: RoundKit) -> void:
	kit.rod(Vector3(0, 0, 0), Vector3(0, -0.14, 0), 0.007, TryoutCornerProps.INK, 6)
	kit.can(0.06, 0.03, 0.05, TryoutCornerProps.GOLD, Vector3(0, -0.19, 0), Vector3.ZERO, 14)
	kit.ball(Vector3(0.12, 0.14, 0.12), Color("#fff1c2"), Vector3(0, -0.25, 0), Vector3.ZERO, 16)
	kit.can(0.04, 0.05, 0.03, TryoutCornerProps.GOLD, Vector3(0, -0.34, 0), Vector3.ZERO, 14)


static func _draw_light(kit: RoundKit) -> void:
	kit.ball(Vector3(0.135, 0.155, 0.135), Color("#ffd98a"), Vector3(0, -0.25, 0), Vector3.ZERO, 16, RoundKit.GLOW)


## A turned post with a big round dial, a roll of paper on one side and a dust horn on top.
static func _draw_meter(kit: RoundKit) -> void:
	kit.lathe([Vector2(0.2, 0), Vector2(0.21, 0.05), Vector2(0.13, 0.11), Vector2(0.06, 0.16), Vector2(0.055, 0.6), Vector2(0.08, 0.64), Vector2(0.055, 0.68), Vector2(0.055, 1.05), Vector2(0.0, 1.05)] as Array[Vector2],
		[TryoutCornerProps.WOOD_DARK, TryoutCornerProps.WOOD_DARK, TryoutCornerProps.WOOD, TryoutCornerProps.WOOD, TryoutCornerProps.GOLD, TryoutCornerProps.GOLD, TryoutCornerProps.WOOD, TryoutCornerProps.WOOD] as Array[Color], Vector3.ZERO, Vector3.ZERO, 18)
	var face := Vector3(0, DIAL_UP_M, 0)
	kit.can(0.29, 0.29, 0.2, TryoutCornerProps.TEAL, face + Vector3(0, 0, 0.09), Vector3(-90, 0, 0), 30)
	kit.can(0.25, 0.25, 0.02, TryoutCornerProps.PAPER, face + Vector3(0, 0, -0.1), Vector3(-90, 0, 0), 30)
	kit.ring(0.26, 0.026, TryoutCornerProps.GOLD, face + Vector3(0, 0, -0.115), Vector3(90, 0, 0), 30)
	# A scale from clean air, teal, to air full of dust, coral.
	for i: int in 17:
		var turn: float = lerpf(DIAL_TURN, -DIAL_TURN, i / 16.0)
		var way := Vector3(-sin(turn), cos(turn), 0)
		var tint: Color = TryoutCornerProps.TEAL_DARK.lerp(TryoutCornerProps.CORAL, i / 16.0)
		kit.rod(face + way * (0.16 if i % 4 == 0 else 0.185) + Vector3(0, 0, -0.125), face + way * 0.215 + Vector3(0, 0, -0.125), 0.008 if i % 4 == 0 else 0.005, tint, 6)
	kit.lathe([Vector2(0.03, 0), Vector2(0.035, 0.07), Vector2(0.1, 0.16), Vector2(0.11, 0.165), Vector2(0.05, 0.09), Vector2(0.0, 0.07)] as Array[Vector2],
		[TryoutCornerProps.GOLD] as Array[Color], face + Vector3(0, 0.27, 0), Vector3(-25, 0, 0), 18)
	# The box the paper comes out of.
	kit.box(Vector3(0.3, 0.16, 0.2), TryoutCornerProps.CORAL, Vector3(0, 0.84, -0.06), Vector3.ZERO, 0.05, 0.02)
	kit.box(Vector3(0.24, 0.02, 0.02), TryoutCornerProps.INK, Vector3(0, 0.87, -0.165), Vector3.ZERO, 0.01, 0.004)
	kit.rod(Vector3(-0.19, 0.93, -0.06), Vector3(0.19, 0.93, -0.06), 0.02, TryoutCornerProps.WOOD_LIT, 10)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3.ONE * 0.05, TryoutCornerProps.GOLD, Vector3(side * 0.19, 0.93, -0.06), Vector3.ZERO, 12)


static func _draw_needle(kit: RoundKit) -> void:
	kit.tube([Vector3(0, -0.05, 0), Vector3(0, 0.1, 0), Vector3(0, 0.19, 0)] as Array[Vector3], 0.014, TryoutCornerProps.INK, 8, 0.3)
	kit.ball(Vector3(0.06, 0.06, 0.04), TryoutCornerProps.GOLD, Vector3.ZERO, Vector3.ZERO, 14)


## The paper comes out in front, hangs down to the ground and curls up there.
static func _draw_strip(kit: RoundKit) -> void:
	var path: Array[Vector3] = RoundKit.curve([Vector3(0, 0.87, -0.17), Vector3(0, 0.8, -0.24), Vector3(0, 0.5, -0.27), Vector3(0, 0.2, -0.3), Vector3(0, 0.05, -0.38), Vector3(0, 0.05, -0.48), Vector3(0, 0.13, -0.5), Vector3(0, 0.15, -0.43), Vector3(0, 0.1, -0.41)] as Array[Vector3], 5)
	var rows: Array[PackedVector3Array] = []
	for at: Vector3 in path:
		rows.append(PackedVector3Array([at + Vector3(-0.1, 0, 0), at + Vector3(0.1, 0, 0)]))
	kit.skin(rows, [TryoutCornerProps.PAPER] as Array[Color], false, RoundKit.MATTE, false, true)
	var trace: Array[Vector3] = []
	for i: int in 31:
		var far: float = i / 30.0
		trace.append(Vector3(0.05 * sin(far * PI) - 0.03 + 0.016 * (1 if i % 2 else -1), lerpf(0.78, 0.22, far), lerpf(-0.255, -0.305, far)))
	kit.tube(trace, 0.005, TryoutCornerProps.INK, 5)


## The two pegs in the rim: coral to open, teal to shut.
static func _draw_pegs(kit: RoundKit) -> void:
	for peg: Array in [[-0.5, TryoutCornerProps.CORAL], [0.45, TryoutCornerProps.TEAL_DARK]]:
		var way := Vector3(-sin(peg[0]), cos(peg[0]), 0)
		var at: Vector3 = Vector3(0, DIAL_UP_M, -0.13) + way * 0.25
		kit.rod(at, at + Vector3(0, 0, -0.07), 0.016, TryoutCornerProps.WOOD_LIT, 10)
		kit.ball(Vector3.ONE * 0.06, peg[1], at + Vector3(0, 0, -0.08), Vector3.ZERO, 14)

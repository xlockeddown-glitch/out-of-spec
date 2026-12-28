extends StaticBody3D
## The Second Helping faces into Station Square. One cell, including Dot.

const CREAM := Color("#ffedbd")
const CREAM_DARK := Color("#dcc08c")
const BERRY := Color("#ba4160")
const BERRY_DARK := Color("#8c2f4e")
const INK := Color("#383240")
const IRON := Color("#4c4658")
const GOLD := Color("#ffb643")
const WOOD := Color("#935448")
const WOOD_LIT := Color("#b8745a")
const CHALK := Color("#29494a")
const ROPE := Color("#e2c48c")
const DOT: String = "dot"
const DOT_AT := Vector3(-0.04, 0.0, -0.17)
const DOT_SCALE: float = 1.12
## She stands a little turned to the side people see the counter from.
const DOT_TURN: float = -0.32
const TOP: float = 0.9
const LANTERN := Vector3(0.74, 2.0, 0.3)
const BOARD_LEAN: float = -0.1
const AWNING_BACK := Vector2(2.74, -0.7)
const AWNING_FRONT := Vector2(2.44, 0.32)
const STRIPES: int = 10
## Two seconds of waving in every eight, the elbow lifting and settling between.
const WAVE_EVERY_S: float = 8.0
const WAVE_S: float = 2.0
const WAVE_UP: float = 1.95
const WAVE_SWING: float = 0.3
const LIFT_PER_S: float = 7.0
const SWAY: float = 0.03

var _stall := Node3D.new()
var _dot := Node3D.new()
var _cast: Dictionary = {}
var _flame: MeshInstance3D
var _time: float = 0.0
var _lamp := OmniLight3D.new()
var _fish := Sprite3D.new()
var _number := Label3D.new()
var _day: int = -1


func _ready() -> void:
	name = "SecondHelping"
	collision_layer = 5
	collision_mask = 0
	var solid := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 1.6, 1.4)
	solid.shape = box
	solid.position.y = 0.8
	add_child(solid)
	_stall.name = "Stall"
	add_child(_stall)
	for part: Array in [["Body", _draw_body], ["Awning", _draw_awning], ["Kitchen", _draw_kitchen], ["Board", _draw_board], ["Lantern", _draw_lantern]]:
		RoundKit.node(_stall, part[0], "second_helping_" + String(part[0]).to_lower(), part[1])
	_flame = RoundKit.node(_stall, "Flame", "second_helping_flame", func(kit: RoundKit) -> void:
		kit.ball(Vector3(0.17, 0.19, 0.17), CREAM, LANTERN, Vector3.ZERO, 14, RoundKit.GLOW))
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dot.name = "Dot"
	_dot.position = DOT_AT
	_dot.scale = Vector3.ONE * DOT_SCALE
	_dot.rotation.y = PI + DOT_TURN
	_stall.add_child(_dot)
	_cast = CoffeeTruckQueue.dress(_dot, DOT)
	_cast["fore"] = _dot.find_child("ForeR", true, false) as Node3D
	CuteLook.add_blob_shadow(_dot, Vector2(0.42, 0.36))
	_fish.position = Vector3(-0.17, 0.44, 0.81)
	_number.position = Vector3(0.33, 0.44, 0.81)
	_number.pixel_size = 0.005
	for mark: GeometryInstance3D in [_fish, _number]:
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.rotation.x = BOARD_LEAN
		_stall.add_child(mark)
	_lamp.position = LANTERN + Vector3(0, -0.1, 0.15)
	_lamp.light_color = CREAM
	_lamp.omni_range = 4.0
	_stall.add_child(_lamp)
	for changed: Signal in [GameState.stone_changed, GameState.structures_changed, GameState.terrain_changed, GameState.farm_loaded]:
		changed.connect(_place)
	GameState.skill_xp_changed.connect(_skill)
	GameState.fish_market_changed.connect(_board)
	_place()


## A round-shouldered counter with turned ribs, a thick worktop, and four posts to hold the roof.
func _draw_body(kit: RoundKit) -> void:
	kit.box(Vector3(1.78, 0.13, 0.62), WOOD, Vector3(0, 0.065, 0.42), Vector3.ZERO, 0.12)
	kit.box(Vector3(1.72, 0.74, 0.54), BERRY, Vector3(0, 0.46, 0.42), Vector3.ZERO, 0.15, 0.05)
	for i: int in 11:
		var x: float = -0.75 + i * 0.15
		kit.tube([Vector3(x, 0.15, 0.69), Vector3(x, 0.45, 0.705), Vector3(x, 0.78, 0.69)], 0.034, BERRY if i % 2 else BERRY_DARK, 7)
	for side: float in [-1.0, 1.0]:
		for z: float in [0.27, 0.42, 0.57]:
			kit.tube([Vector3(side * 0.855, 0.15, z), Vector3(side * 0.87, 0.45, z), Vector3(side * 0.855, 0.78, z)], 0.034, BERRY_DARK, 7)
	kit.box(Vector3(2.0, 0.075, 0.74), WOOD, Vector3(0, TOP - 0.085, 0.42), Vector3.ZERO, 0.14)
	kit.box(Vector3(2.06, 0.085, 0.8), CREAM, Vector3(0, TOP - 0.04, 0.42), Vector3.ZERO, 0.16, 0.035)
	for side: float in [-1.0, 1.0]:
		# The back posts stand on the ground, the front ones on the worktop.
		_post(kit, Vector3(side * 0.87, 0.0, -0.56), AWNING_BACK.x - 0.11)
		_post(kit, Vector3(side * 0.9, TOP, 0.22), AWNING_FRONT.x - 0.04)
		kit.rod(Vector3(side * 0.87, 2.56, -0.56), Vector3(side * 0.9, 2.33, 0.22), 0.034, WOOD, 8)
	# A low rail at the back, with a cloth drying on it.
	kit.rod(Vector3(-0.87, 0.92, -0.56), Vector3(0.87, 0.92, -0.56), 0.032, WOOD_LIT, 8)
	var cloth: Array[PackedVector3Array] = []
	for row: Vector2 in [Vector2(0.62, -0.625), Vector2(0.78, -0.62), Vector2(0.93, -0.605), Vector2(0.965, -0.56), Vector2(0.93, -0.515), Vector2(0.72, -0.5)]:
		var across := PackedVector3Array()
		for j: int in 7:
			across.append(Vector3(0.42 + j * 0.05, row.x, row.y + 0.012 * sin(j * 1.9) * (1.0 if row.x < 0.9 else 0.2)))
		cloth.append(across)
	kit.skin(cloth, [CREAM, BERRY, CREAM, CREAM, BERRY], false, RoundKit.MATTE, false, true)


func _post(kit: RoundKit, foot: Vector3, top: float) -> void:
	var tall: float = top - foot.y
	var line: Array[Vector2] = [Vector2(0.062, 0.0), Vector2(0.07, 0.03), Vector2(0.066, 0.07), Vector2(0.042, 0.11), Vector2(0.05, tall * 0.4), Vector2(0.04, tall - 0.2),
			Vector2(0.06, tall - 0.16), Vector2(0.06, tall - 0.12), Vector2(0.042, tall - 0.08), Vector2(0.046, tall)]
	kit.lathe(line, [WOOD, WOOD, WOOD, WOOD_LIT, WOOD_LIT, WOOD, GOLD, WOOD, WOOD], foot, Vector3.ZERO, 10)


## Canvas in ten stripes, sagging a little between its poles, with a scallop on the end of every stripe.
func _draw_awning(kit: RoundKit) -> void:
	const FINE: int = 6
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	for j: int in STRIPES * FINE:
		tints.append(CREAM if (j / FINE) % 2 else BERRY)
	for i: int in 9:
		var row := PackedVector3Array()
		for j: int in STRIPES * FINE + 1:
			var u: float = float(j) / (STRIPES * FINE)
			var bump: float = absf(sin(PI * u * STRIPES))
			var x: float = (u - 0.5) * 2.16
			var puff: float = 0.022 * bump
			if i == 0:
				row.append(Vector3(x, AWNING_BACK.x - 0.10 - 0.05 * bump, AWNING_BACK.y - 0.03))
			elif i <= 6:
				var t: float = (i - 1) / 5.0
				var sag: float = 0.055 * sin(PI * t) + 0.03 * sin(PI * u) * t
				row.append(Vector3(x, lerpf(AWNING_BACK.x, AWNING_FRONT.x, t) - sag + puff, lerpf(AWNING_BACK.y, AWNING_FRONT.y, t)))
			else:
				var down: float = 0.07 if i == 7 else 0.10 + 0.075 * sqrt(bump)
				row.append(Vector3(x, AWNING_FRONT.x - 0.03 * sin(PI * u) - down, AWNING_FRONT.y + 0.045 + 0.012 * bump))
		rows.append(row)
	kit.skin(rows, tints, false, RoundKit.MATTE, false, true, true)
	var hem: Array[Vector3] = []
	for j: int in 21:
		var u: float = j / 20.0
		hem.append(Vector3((u - 0.5) * 2.2, AWNING_FRONT.x + 0.012 - 0.03 * sin(PI * u), AWNING_FRONT.y + 0.02))
	kit.tube(hem, 0.032, CREAM_DARK, 8)
	kit.rod(Vector3(-1.1, AWNING_BACK.x + 0.01, AWNING_BACK.y), Vector3(1.1, AWNING_BACK.x + 0.01, AWNING_BACK.y), 0.04, WOOD, 8)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.12, 0.12, 0.12), GOLD, Vector3(side * 1.12, AWNING_BACK.x + 0.01, AWNING_BACK.y), Vector3.ZERO, 10)
		kit.ball(Vector3(0.09, 0.09, 0.09), GOLD, Vector3(side * 1.11, AWNING_FRONT.x + 0.012, AWNING_FRONT.y + 0.02), Vector3.ZERO, 10)


## A fat little stove with a black pan and one fried egg, a bowl with its two spoons, and a stack of plates.
func _draw_kitchen(kit: RoundKit) -> void:
	var stove := Vector3(0.6, TOP, 0.4)
	for i: int in 4:
		kit.ball(Vector3(0.07, 0.06, 0.07), INK, stove + Vector3(0.15, 0.02, 0).rotated(Vector3.UP, PI / 4 + i * PI / 2), Vector3.ZERO, 8)
	kit.lathe([Vector2(0.0, 0.03), Vector2(0.19, 0.03), Vector2(0.225, 0.055), Vector2(0.23, 0.11), Vector2(0.21, 0.15), Vector2(0.15, 0.165), Vector2(0.0, 0.165)],
			[IRON, IRON, CREAM, CREAM, CREAM, IRON], stove, Vector3.ZERO, 20)
	kit.ring(0.155, 0.016, GOLD, stove + Vector3(0, 0.172, 0), Vector3.ZERO, 18)
	kit.can(0.036, 0.03, 0.03, BERRY, stove + Vector3(0, 0.095, 0.222), Vector3(PI / 2, 0, 0), 10)
	for i: int in 3:
		var arm := Vector3(0.17, 0, 0).rotated(Vector3.UP, i * TAU / 3.0)
		kit.rod(stove + arm + Vector3(0, 0.185, 0), stove + arm * 0.25 + Vector3(0, 0.185, 0), 0.013, INK, 6)
	var pan := stove + Vector3(0, 0.195, 0)
	kit.lathe([Vector2(0.0, 0.0), Vector2(0.155, 0.0), Vector2(0.18, 0.015), Vector2(0.222, 0.075), Vector2(0.232, 0.082), Vector2(0.23, 0.092), Vector2(0.214, 0.086), Vector2(0.17, 0.028), Vector2(0.0, 0.024)],
			[INK, INK, INK, IRON, IRON, IRON, INK, INK], pan, Vector3.ZERO, 24)
	kit.tube(RoundKit.curve([pan + Vector3(0.2, 0.065, -0.09), pan + Vector3(0.28, 0.095, -0.13), pan + Vector3(0.36, 0.12, -0.17)], 4), 0.022, INK, 8)
	kit.tube(RoundKit.curve([pan + Vector3(0.30, 0.103, -0.14), pan + Vector3(0.38, 0.13, -0.18), pan + Vector3(0.45, 0.135, -0.215)], 4), 0.032, WOOD, 8)
	var white: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(1.0, 0.026), Vector2(1.0, 0.036), Vector2(0.8, 0.046), Vector2(0.4, 0.05), Vector2(0.0, 0.05)]:
		var row := PackedVector3Array()
		for j: int in 20:
			var a: float = j * TAU / 20.0
			var r: float = ring.x * (0.112 + 0.016 * sin(a * 3.0 + 0.6) + 0.010 * sin(a * 5.0))
			row.append(pan + Vector3(cos(a) * r - 0.015, ring.y, sin(a) * r + 0.01))
		white.append(row)
	kit.skin(white, [CREAM_DARK, Color("#fff8e6"), Color("#fff8e6"), Color("#fff8e6")])
	kit.ball(Vector3(0.095, 0.062, 0.095), GOLD, pan + Vector3(-0.005, 0.055, 0.0), Vector3.ZERO, 12)
	# Two spoons per bowl.
	var bowl := Vector3(-0.72, TOP, 0.5)
	kit.lathe([Vector2(0.0, 0.0), Vector2(0.06, 0.0), Vector2(0.065, 0.018), Vector2(0.115, 0.05), Vector2(0.15, 0.115), Vector2(0.156, 0.125), Vector2(0.146, 0.128), Vector2(0.125, 0.092), Vector2(0.0, 0.088)],
			[CREAM_DARK, CREAM_DARK, CREAM, BERRY, CREAM, CREAM, CREAM, Color("#d98a5a")], bowl, Vector3.ZERO, 20)
	for lean: Vector3 in [Vector3(0.13, 0.17, -0.10), Vector3(0.17, 0.13, 0.02)]:
		kit.tube([bowl + Vector3(0.02, 0.08, 0), bowl + lean], 0.013, WOOD_LIT, 7)
		kit.ball(Vector3(0.062, 0.078, 0.03), WOOD_LIT, bowl + lean * 1.12, Vector3(0, 0.3, -0.7), 10)
	for i: int in 4:
		kit.lathe([Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.135, 0.02), Vector2(0.138, 0.028), Vector2(0.08, 0.014), Vector2(0.0, 0.014)],
				[CREAM, CREAM, BERRY if i % 2 else GOLD, CREAM, CREAM], Vector3(0.12 + 0.008 * sin(i * 2.3), TOP + 0.004 + i * 0.02, 0.6), Vector3.ZERO, 18)


## A chalk board in a round frame, slung from the worktop on two ropes.
func _draw_board(kit: RoundKit) -> void:
	kit.frame = Transform3D(Basis(Vector3.RIGHT, BOARD_LEAN), Vector3(0, 0.44, 0.77))
	var frame: Array[Vector3] = []
	for i: int in 33:
		var a: float = i * TAU / 32.0
		frame.append(Vector3(signf(cos(a)) * pow(absf(cos(a)), 0.4) * 0.61, signf(sin(a)) * pow(absf(sin(a)), 0.4) * 0.285, 0))
	kit.box(Vector3(1.2, 0.56, 0.045), CHALK, Vector3.ZERO, Vector3.ZERO, 0.02, 0.015)
	kit.tube(frame, 0.04, WOOD_LIT, 8)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.05, 0.05, 0.04), GOLD, Vector3(side * 0.44, 0.285, 0.035), Vector3.ZERO, 8)
		kit.tube(RoundKit.curve([Vector3(side * 0.44, 0.29, 0.03), Vector3(side * 0.45, 0.38, 0.035), Vector3(side * 0.44, 0.44, 0.02)], 3), 0.014, ROPE, 6)
	kit.can(0.022, 0.018, 0.11, CREAM, Vector3(-0.4, -0.262, 0.05), Vector3(0, 0, -PI / 2), 8)
	kit.frame = Transform3D.IDENTITY


func _draw_lantern(kit: RoundKit) -> void:
	kit.tube(RoundKit.curve([Vector3(LANTERN.x, AWNING_FRONT.x - 0.02, 0.29), LANTERN + Vector3(0, 0.26, 0.01), LANTERN + Vector3(0, 0.15, 0)], 3), 0.012, INK, 6)
	kit.ring(0.03, 0.01, GOLD, LANTERN + Vector3(0, 0.185, 0), Vector3(PI / 2, 0, 0), 10)
	kit.lathe([Vector2(0.0, 0.165), Vector2(0.03, 0.16), Vector2(0.05, 0.135), Vector2(0.115, 0.1), Vector2(0.122, 0.085), Vector2(0.09, 0.08)], [BERRY_DARK, BERRY, BERRY, BERRY_DARK, BERRY_DARK], LANTERN, Vector3.ZERO, 16)
	kit.ball(Vector3(0.23, 0.22, 0.23), Color(CREAM, 0.42), LANTERN, Vector3.ZERO, 16, RoundKit.GLASS)
	kit.lathe([Vector2(0.075, -0.085), Vector2(0.09, -0.095), Vector2(0.07, -0.125), Vector2(0.0, -0.13)], [BERRY, BERRY_DARK, BERRY_DARK], LANTERN, Vector3.ZERO, 14)
	for i: int in 4:
		var rib: Array[Vector3] = []
		for k: int in 7:
			var a: float = lerpf(-0.95, 0.95, k / 6.0)
			rib.append(LANTERN + Vector3(cos(a) * 0.122, sin(a) * 0.115, 0).rotated(Vector3.UP, PI / 4 + i * PI / 2))
		kit.tube(rib, 0.009, BERRY_DARK, 5)


func _place() -> void:
	var at := Fishing.counter(GameState)
	position = ClaimPatch.ground(at)
	rotation.y = -PI / 2 if at == Fishing.DINER else PI / 2
	# The solid is the same from both sides. The stall on it always opens to the east, where it is seen from.
	_stall.rotation.y = PI if at == Fishing.DINER else 0.0
	_board()


func _skill(player: String, skill: String) -> void:
	if player == GameState.local_player_id and skill == Fishing.SKILL:
		_board()


func _board() -> void:
	_day = GameClock.get_day_index()
	var order: Dictionary = Fishing.plate(GameState, GameState.local_player_id)
	_fish.texture = FishPictures.picture(order.get("kind", ""))
	_fish.pixel_size = minf(0.62 / _fish.texture.get_width(), 0.42 / _fish.texture.get_height())
	_number.font_size = 34 if order.get("done", false) else 52
	_number.text = "Done" if order.get("done", false) else "×%d" % order.get("count", 0)


func _process(delta: float) -> void:
	_lamp.visible = GameClock.get_hour() >= 18 or GameClock.get_hour() < 6
	_flame.visible = _lamp.visible
	_live(delta)
	if _day != GameClock.get_day_index():
		_board()


## She breathes, looks about, blinks, and lifts a hand to whoever is in the square.
func _live(delta: float) -> void:
	_time += delta
	if not GameSettings.reduced_effects():
		CastArt.blink(_cast["head"], _time)
	var upper: Node3D = _cast["upper"]
	var head: Node3D = _cast["head"]
	upper.position.y = float(_cast["hip"]) + CoffeeTruckQueue.BREATH_M * sin(_time * 2.2)
	head.rotation = Vector3(0.05 * sin(_time * 1.3) * maxf(0.0, sin(_time * 0.37)), 0.14 * sin(_time * 0.31), 0)
	_dot.rotation.y = PI + DOT_TURN + SWAY * sin(_time * 0.9)
	var fore: Node3D = _cast["fore"]
	if fore != null:
		var goal: float = WAVE_UP if fmod(_time, WAVE_EVERY_S) > WAVE_EVERY_S - WAVE_S else 0.0
		var up: float = move_toward(fore.rotation.x, goal, delta * LIFT_PER_S)
		fore.rotation = Vector3(up, 0, sin(_time * 8.0) * WAVE_SWING * up / WAVE_UP)


func target() -> Dictionary:
	var at := Vector2(position.x, position.z)
	if not CoopWalkers.on_foot() or ClaimCase.foot_of(GameState, GameState.local_player_id).distance_to(at) > Fishing.COUNTER_REACH:
		return {}
	return {"at": position + Vector3.UP, "verb": "Sell to Dot Pellow", "action": &"interact", "diner": true}

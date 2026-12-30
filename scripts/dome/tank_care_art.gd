class_name TankCareArt
extends RefCounted
## The scoop and bowls share a pale rolled lip.

const CREAM := Color("#fae7c6")
const SAGE := Color("#829867")
const PLUM := Color("#603f50")
const BRASS := Color("#ce945b")


## The cup hangs by its ear, just clear of the wooden rest.
static func scoop(k: RoundKit) -> void:
	k.lathe([Vector2(0, -0.042), Vector2(0.037, -0.042), Vector2(0.061, 0.044),
		Vector2(0.058, 0.064), Vector2(0.045, 0.06), Vector2(0.03, -0.021), Vector2(0, -0.021)],
		[PLUM, SAGE, CREAM, CREAM, SAGE.darkened(0.22), PLUM], Vector3.ZERO, Vector3.ZERO, 8, RoundKit.GLASS)
	k.tube([Vector3(0.047, 0.018, 0), Vector3(0.076, -0.018, 0), Vector3(0.075, -0.037, 0),
		Vector3(0.036, -0.026, 0)], 0.009, CREAM, 4)


## The tub, bran and egg carton come with the stand. The far half stays under its lid.
static func fittings(k: RoundKit) -> void:
	k.tube([Vector3(0.222, 0.791, 0.096), Vector3(0.21, 0.822, 0.084),
		Vector3(0.21, 0.82, 0.045), Vector3(0.21, 0.823, 0.034)], 0.0085, BRASS, 3)
	var rows: Array[PackedVector3Array] = []
	# How far out from the middle of the lid, and how high.
	for cut: Vector2 in [Vector2(0, 0.803), Vector2(1, 0.803), Vector2(1.04, 0.812), Vector2(0.84, 0.823), Vector2(0, 0.827)]:
		var row := PackedVector3Array()
		for corner: Vector2 in [Vector2(-0.232, -0.068), Vector2(-0.19, -0.09), Vector2(0.19, -0.09), Vector2(0.232, -0.068),
				Vector2(0.232, 0.05), Vector2(0.19, 0.078), Vector2(-0.19, 0.078), Vector2(-0.232, 0.05)]:
			row.append(Vector3(corner.x * cut.x, cut.y, corner.y * cut.x - 0.108))
		rows.append(row)
	k.skin(rows, [PLUM, BRASS, Color("#a65c40"), Color("#bd7350")])
	for side: int in [-1, 1]:
		k.lathe([Vector2(0, -0.022), Vector2(0.013, 0), Vector2(0, 0.022)], [BRASS, CREAM],
			Vector3(-0.067 + side * 0.017, 0.68, 0.089), Vector3(87, side * 23, 0), 4)


## In the tanks' own units. The inside slope meets the pool at every level.
static func bowl(k: RoundKit, glaze: Color) -> void:
	var foot := glaze.darkened(0.28)
	var lip := glaze.lerp(CREAM, 0.65)
	k.lathe([Vector2.ZERO, Vector2(0.91, 0), Vector2(1, 0.035), Vector2(1.02, 0.12),
		Vector2(1.28, 0.49), Vector2(1.37, 0.56), Vector2(SpiderDish.DISH_R, 0.63),
		Vector2(1.37, 0.71), Vector2(1.29, SpiderDish.DISH_H), Vector2(1.2, 0.72),
		Vector2(1.15, 0.65), Vector2(0.92, 0.24), Vector2(0.8, 0.14), Vector2(0, 0.14)],
		[foot, foot, foot, glaze, glaze, lip, CREAM, CREAM, lip, lip, glaze, glaze, foot],
		Vector3.ZERO, Vector3.ZERO, 16, RoundKit.GLASS)


static func pool(k: RoundKit, water: Color) -> void:
	k.lathe([Vector2(0, -0.01), Vector2(1, -0.01), Vector2(1, 0.015), Vector2(0.93, 0.01), Vector2(0, 0.01)],
		[water, water, water.lightened(0.32), water], Vector3.ZERO, Vector3.ZERO, 16, RoundKit.GLASS)


# --- Show tanks ---------------------------------------------------------------

## Keep the four solids separate for the close view.
static func show_tank(tank: ShowTank) -> void:
	var key := "show_tank_" + tank.id
	var size := tank.inside
	var out := tank.outside()
	var bed: Color = ShowTank.PAINT[tank.id]["bed"]
	_part(tank._frame, "Solid", key + "_frame", _frame.bind(out))
	_part(tank._floor, "Solid", key + "_floor", _floor.bind(tank, out, bed))
	_part(tank._home, "Solid", key + "_hide", _hide.bind(tank))
	var dish_at := tank._on_floor(0.4, -0.3)
	if tank.id == "gooty_sapphire":
		dish_at = tank._on_floor(0.3, 0.28)
	elif tank.id == "greenbottle_blue":
		dish_at = tank._on_floor(-0.34, 0.32)
	_part(tank.dish(), "Solid", "show_tank_dish", _dish).position = dish_at
	var high := size.y + ShowTank.BED_M
	var mid := Vector3.UP * (ShowTank.TRAY_M + high * 0.5)
	_part(tank, "Back", key + "_back", func(k: RoundKit) -> void:
		k.square_box(Vector3(size.x, high, 0.008), bed.darkened(0.45), mid + Vector3.FORWARD * (size.z * 0.5 + 0.004)))
	var glass := _part(tank, "Glass", key + "_glass", func(k: RoundKit) -> void:
		k.square_box(Vector3(size.x, high, 0.004), Color.WHITE, mid + Vector3.BACK * size.z * 0.5)
		for side: int in [-1, 1]:
			k.square_box(Vector3(0.004, high, size.z), Color.WHITE, mid + Vector3.RIGHT * side * size.x * 0.5))
	glass.material_override = _clear(ShowTank.GLASS)
	if tank.id != "goliath_birdeater":
		_part(tank, "Web", key + "_web", _web.bind(tank)).material_override = _clear(ShowTank.WEB)
		_part(tank, "Strands", key + "_strands", _strands.bind(tank)).material_override = _clear(ShowTank.STRAND)


static func _part(parent: Node3D, named: String, key: String, draw: Callable) -> MeshInstance3D:
	var part := RoundKit.node(parent, named, key, draw)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


static func _clear(color: Color) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.albedo_color = color
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	return made


static func _dish(k: RoundKit) -> void:
	k.frame = Transform3D(Basis.from_scale(Vector3.ONE * 0.031), Vector3.DOWN * 0.003)
	bowl(k, ScopeTheme.ENAMEL_LIP)
	k.frame *= Transform3D(Basis.from_scale(Vector3(1.16, 1, 1.16)), Vector3.UP * 0.62)
	pool(k, ShowTank.WATER)


## Sweep the molding continuously round all four bends.
static func _rail(k: RoundKit, out: Vector3, y: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var cut: Array[Vector2] = [Vector2(-0.018, -0.013), Vector2(-0.011, -0.021),
		Vector2(0.013, -0.021), Vector2(0.02, -0.012), Vector2(0.02, 0.006),
		Vector2(0.016, 0.016), Vector2(0.006, 0.021), Vector2(-0.017, 0.015)]
	for corner: int in 4:
		var center := Vector3((out.x * 0.5 - 0.057) * (1 if corner in [0, 3] else -1),
			y, (out.z * 0.5 - 0.057) * (1 if corner < 2 else -1))
		for i: int in 4:
			var angle := (corner + i / 3.0) * PI * 0.5
			var way := Vector3(cos(angle), 0, sin(angle))
			var row := PackedVector3Array()
			for p: Vector2 in cut:
				row.append(center + way * (0.037 + p.x) + Vector3.UP * p.y)
			rows.append(row)
	rows.append(rows[0])
	var wood := ShowTank.FRAME
	k.skin(rows, [wood, wood, wood, wood.lightened(0.09), ShowTank.WOOD, ShowTank.RIM,
		wood.lightened(0.18), wood], true, RoundKit.MATTE, false, false, true)


static func _frame(k: RoundKit, out: Vector3) -> void:
	var h := out.y - 0.022
	_rail(k, out, h)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			var p := Vector3(x * (out.x * 0.5 - 0.019), 0, z * (out.z * 0.5 - 0.019))
			k.lathe([Vector2(0, 0.052), Vector2(0.024, 0.061), Vector2(0.023, 0.095),
				Vector2(0.016, 0.105), Vector2(0.015, h - 0.055), Vector2(0.022, h - 0.047),
				Vector2(0.023, h), Vector2(0, h)], [ShowTank.FRAME, ShowTank.WOOD, ShowTank.RIM,
				ShowTank.FRAME, ShowTank.RIM, ShowTank.WOOD, ShowTank.FRAME], p, Vector3.ZERO, 8)
	# Two crossing runs of wire seated in the lip.
	for across: bool in [false, true]:
		var along := Vector3.RIGHT if across else Vector3.BACK
		var reach := (out.x if across else out.z) * 0.5 - 0.027
		var width := (out.z if across else out.x) - 0.1
		var count := ceili(width / 0.047)
		for i: int in count:
			var p := along.cross(Vector3.UP) * width * ((i + 0.5) / count - 0.5)
			p.y = h + (0.004 if across else 0.0)
			k.rod(p - along * reach, p + along * reach, 0.003, ShowTank.RIM, 4)
	k.lathe([Vector2(0, 0), Vector2(0.032, 0.011), Vector2(0.019, 0.024), Vector2(0.037, 0.034),
		Vector2(0.033, 0.044), Vector2(0, 0.049)], [ShowTank.FRAME, ShowTank.RIM, ShowTank.WOOD,
		ShowTank.WOOD.lightened(0.24), ShowTank.WOOD], Vector3(0, h, out.z * 0.5 - 0.023), Vector3.ZERO, 12)


static func _floor(k: RoundKit, tank: ShowTank, out: Vector3, bed: Color) -> void:
	var wood := ShowTank.FRAME
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			var p := Vector3(x * (out.x * 0.5 - 0.057), 0, z * (out.z * 0.5 - 0.057))
			k.lathe([Vector2.ZERO, Vector2(0.025, 0), Vector2(0.03, 0.009), Vector2(0.019, 0.02),
				Vector2(0.032, 0.03), Vector2(0, 0.044)], [wood, wood, ShowTank.WOOD, wood, wood], p, Vector3.ZERO, 8)
	k.box(Vector3(out.x - 0.016, 0.028, out.z - 0.016), wood, Vector3.UP * 0.04, Vector3.ZERO, 0.045)
	_rail(k, out, 0.062)
	var plate := Vector3(0, 0.058, out.z * 0.5 + 0.004)
	k.box(Vector3(0.164, 0.015, 0.049), ScopeTheme.ENAMEL_LIP, plate, Vector3(90, 0, 0), 0.023)
	for x: int in [-1, 1]:
		k.ball(Vector3(0.014, 0.014, 0.01), ShowTank.RIM, plate + Vector3(0.064 * x, 0, 0.009), Vector3.ZERO, 6)
	_soil(k, tank.inside, bed)
	if tank.id == "goliath_birdeater":
		# Fallen leaves lie flat on the bed, so the close view can keep them and still fade her burrow.
		_sprig(k, tank._on_floor(-0.42, 0.29), 0.1, 14, true)
		_sprig(k, tank._on_floor(0.4, 0.33), 0.12, 154, true)
		_sprig(k, tank._on_floor(0.1, -0.33), 0.11, -26, true)


## Bank loose soil against the sides. Keep the walking strip level under her feet.
static func _soil(k: RoundKit, size: Vector3, bed: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	var across := ceili(size.x / 0.054)
	for i: int in range(-1, 12):
		var row := PackedVector3Array()
		var v := clampf(i / 10.0, 0, 1) - 0.5
		for j: int in range(-1, across + 2):
			var u := clampf(float(j) / across, 0, 1) - 0.5
			var bank := smoothstep(0.19, 0.47, maxf(absf(u), absf(v)))
			var rise := bank * (0.004 + 0.004 * sin(i * 4.1 + j * 1.7) + 0.003 * cos(i + j * 4.2))
			var edge := i < 0 or i > 10 or j < 0 or j > across
			var y := ShowTank.TRAY_M if edge else ShowTank.TRAY_M + ShowTank.BED_M + rise
			row.append(Vector3(u * (size.x - 0.008), y, v * (size.z - 0.008)))
		rows.append(row)
	k.skin_from(rows, [bed.darkened(0.18), bed, bed, bed.lightened(0.035), bed, bed], Vector3.ZERO)


# --- Bark and leaves ----------------------------------------------------------

static func _hide(k: RoundKit, tank: ShowTank) -> void:
	match tank.id:
		"goliath_birdeater":
			_burrow(k, tank._on_floor(-0.27, -0.15))
			return
		"gooty_sapphire":
			var root := tank._on_floor(0, -0.08) + Vector3(0, -0.012, -0.064)
			k.frame = RoundKit.pose(root)
			_bark(k, tank.inside.y * 0.97, 0.136, 0.064)
			k.frame = Transform3D.IDENTITY
			_sprig(k, root + Vector3(-0.112, 0.53, 0), 0.098, 190)
			_sprig(k, root + Vector3(0.11, 0.14, 0), 0.094, 9)
		"greenbottle_blue":
			var root := tank._on_floor(-0.46, -0.22) + Vector3.UP * 0.074
			k.frame = RoundKit.pose(root, Vector3(0, 2.5, -91))
			_bark(k, tank.inside.x * 0.86, 0.083, 0.078)
			k.frame = Transform3D.IDENTITY
			var twig := _branch(tank)
			k.tube([tank._on_floor(0.09, -0.22) + Vector3.UP * 0.12, twig - Vector3(0.075, 0.2, 0.006),
				twig - Vector3(0.015, 0.105, -0.01), twig], 0.031, ShowTank.WOOD.darkened(0.12), 9, 0.55)
			_sprig(k, twig, 0.114, -16)
			_sprig(k, twig - Vector3(0.015, 0.105, -0.01), 0.09, 30)
	# A dark knot with one peeling lip.
	var hole := _hole(tank)
	var tall := 0.065 if tank.id == "gooty_sapphire" else 0.045
	k.ball(Vector3(0.1, tall * 2, 0.028), ShowTank.HOLE, hole)
	var curl: Array[Vector3] = []
	for i: int in 20:
		var a := 0.37 * i - 1.8
		curl.append(hole + Vector3(0.055 * cos(a), tall * 1.07 * sin(a), 0.00085 * i))
	k.tube(curl, 0.018, ShowTank.WOOD.lightened(0.13), 7, 0.4)


## One thick arch. The torn front edge rolls over a darker lining.
static func _burrow(k: RoundKit, at: Vector3) -> void:
	var wood := ShowTank.WOOD
	var rows: Array[PackedVector3Array] = []
	for i: int in 19:
		var a := lerpf(-0.09, PI + 0.09, i / 18.0)
		var way := Vector3(cos(a), sin(a), 0)
		var p := at + way * Vector3(0.175, 0.193, 0) * (1 + 0.035 * sin(5 * a))
		# Cut back the right side where she walks out.
		var lip := lerpf(0.103 + 0.012 * sin(3 * a) + 0.006 * cos(7 * a), -0.08, smoothstep(0.4, 0.77, way.x))
		var row := PackedVector3Array()
		for cut: Vector2 in [Vector2(-0.016, -0.108), Vector2(0.012, -0.12), Vector2(0.018, -0.099),
				Vector2(0.014, lerpf(-0.099, lip, 0.7)), Vector2(0.024, lip), Vector2(0.014, lip + 0.012),
				Vector2(-0.009, lip + 0.009), Vector2(-0.016, lip - 0.01)]:
			row.append(p + way * cut.x + Vector3.BACK * cut.y)
		rows.append(row)
		if i % 3 == 1:
			k.tube([row[1], row[2] + way * 0.003, row[3] + way * 0.005, row[4]], 0.01, wood.darkened(0.26), 6, 0.52)
	k.skin(rows, [wood, wood, wood, wood, wood.lightened(0.18), wood, wood.darkened(0.27),
		wood.darkened(0.52)], true, RoundKit.MATTE, false, false, true)
	k.ball(Vector3(0.32, 0.23, 0.036), ShowTank.HOLE, at + Vector3(0, 0.05, -0.106))


## Fluted cork, squared off on the face where the climber rests. Roll the cut end inward.
static func _bark(k: RoundKit, length: float, wide: float, deep: float) -> void:
	var wood := ShowTank.WOOD
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2.ZERO, Vector2(0.95, 0), Vector2(1.06, 0.08), Vector2(0.99, 0.38),
			Vector2(1, 0.74), Vector2(1.02, 0.94), Vector2(0.97, 1), Vector2(0.79, 0.986),
			Vector2(0.73, 0.93), Vector2(0, 0.91)]:
		var row := PackedVector3Array()
		for i: int in 24:
			var a := i * TAU / 24.0
			var b := a + 0.09 * sin(a * 3 + cut.y * 5)
			var r := cut.x * (1.0 + 0.047 * cos(a * 8))
			var chip := cut.x * smoothstep(0.8, 1, cut.y) * (0.013 * sin(3 * a) + 0.006 * cos(6 * a))
			row.append(Vector3(wide * r * signf(cos(b)) * sqrt(absf(cos(b))), length * cut.y + chip,
				deep * r * signf(sin(b)) * sqrt(absf(sin(b)))))
		rows.append(row)
	k.skin(rows, [wood.darkened(0.38), wood.darkened(0.2), wood, wood, wood, wood.lightened(0.09),
		wood.lightened(0.27), wood.darkened(0.32), ShowTank.HOLE])
	for i: int in range(0, 24, 3):
		k.tube([rows[1][i], rows[2][i], rows[3][i], rows[4][i], rows[5][i]], 0.009, wood.darkened(0.24), 5, 0.46)


## A folded blade with a thick midrib and a curled point.
static func _sprig(k: RoundKit, at: Vector3, length: float, turn: float, fallen: bool = false) -> void:
	for i: int in 3:
		var tilt := Vector3(i * 7 - 7, turn + (i - 1) * 34, 3 + i * 3) if fallen else Vector3(i * 14 - 10, turn + (i - 1) * 48, 19 + i * 20)
		k.frame = RoundKit.pose(at + Vector3.UP * (0.004 + i * 0.003 if fallen else -0.004), tilt)
		var dye := ShowTank.LEAF if i == 0 else ShowTank.LEAF_GREEN
		var rows: Array[PackedVector3Array] = []
		for j: int in 7:
			var t := j / 6.0
			var w := length * 0.24 * sin(PI * pow(t, 0.82))
			var p := Vector3(t, 0.15 * sin(PI * t) - 0.08 * t * t, 0.08 * t * t) * length
			rows.append(PackedVector3Array([p + Vector3(0, 0.28 * w, -w), p + Vector3.UP * w * 0.23,
				p + Vector3(0, 0.28 * w, w), p + Vector3(0, 0, w * 0.83), p - Vector3.UP * w * 0.15,
				p + Vector3(0, 0, -w * 0.83)]))
		k.skin(rows, [dye.lightened(0.16), dye, dye.darkened(0.25), dye.darkened(0.25),
			dye.darkened(0.25), dye], true, RoundKit.MATTE, false, false, true)
	k.frame = Transform3D.IDENTITY


static func _hole(tank: ShowTank) -> Vector3:
	if tank.id == "gooty_sapphire":
		return tank._on_floor(0.62 * 0.04, -0.08) + Vector3.UP * tank.inside.y * 0.78
	return tank._on_floor(-0.2, -0.22) + Vector3(0, 0.09, 0.07)


static func _branch(tank: ShowTank) -> Vector3:
	return tank._on_floor(0, -0.22) + Vector3(0.16, tank.inside.y * 0.72, -0.03)


## A silk curtain over the trunk hollow, a widening funnel on the fallen log.
static func _web(k: RoundKit, tank: ShowTank) -> void:
	k.frame = RoundKit.pose(_hole(tank), Vector3(90, 0, 0))
	if tank.id == "gooty_sapphire":
		k.frame.basis = k.frame.basis.scaled_local(Vector3(1, 1, 1.27))
		k.lathe([Vector2(0, 0.018), Vector2(0.037, 0.014), Vector2(0.053, 0.006)], [Color.WHITE])
	else:
		k.lathe([Vector2(0.036, 0.008), Vector2(0.041, 0.038), Vector2(0.046, 0.074),
			Vector2(0.059, 0.096)], [Color.WHITE])
		# Threads down the funnel and round its lip, so it reads as silk when the long strands fade.
		var lip: Array[Vector3] = []
		for i: int in 13:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0)
			lip.append(way * 0.0585 + Vector3.UP * 0.095)
			if i < 12:
				k.rod(way * 0.041 + Vector3.UP * 0.038, way * 0.0465 + Vector3.UP * 0.074, 0.0016, Color.WHITE, 3)
				k.rod(way * 0.0465 + Vector3.UP * 0.074, way * 0.0585 + Vector3.UP * 0.095, 0.0016, Color.WHITE, 3)
		k.tube(lip, 0.0024, Color.WHITE, 4)


static func _strands(k: RoundKit, tank: ShowTank) -> void:
	var hole := _hole(tank)
	if tank.id == "gooty_sapphire":
		for i: int in 14:
			var a := PI * i / 7.0 + 0.2
			var end := hole + Vector3(0.055 * cos(a), 0.071 * sin(a), 0.004)
			k.rod(hole + Vector3.BACK * 0.021, end, 0.0016, Color.WHITE, 4)
		return
	var tip := _branch(tank)
	var wall := Vector3(-tank.inside.x * 0.5, tip.y - 0.102, tip.z)
	var lines: Array[Vector3] = []
	for i: int in 9:
		var t := i / 8.0
		var low := tank._on_floor(-0.44 + 0.07 * i, -0.22) + Vector3.UP * 0.143
		var high := wall.lerp(tip, t) - Vector3.UP * sin(t * PI) * 0.045
		k.rod(low, high, 0.0016, Color.WHITE, 4)
		lines.append(high)
	k.tube(lines, 0.0016, Color.WHITE, 4)
	for i: int in 3:
		var a := 0.4 + 1.1 * i
		var edge := hole + Vector3(0.059 * cos(a), 0.059 * sin(a), 0.096)
		k.rod(edge, lines[6 - i * 3], 0.0016, Color.WHITE, 4)

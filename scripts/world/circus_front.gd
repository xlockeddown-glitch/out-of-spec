class_name CircusFront
extends Node3D
## The Tollivers' circus tank as it stands on the farm (slice 1030): an old propellant tank with a
## striped roof over it, east of the landing field. The inside is CircusTankRoom's.
## Its ground is kept with the house lots' (Structures.Lots), which every seed already leaves clear.

const CENTER := Vector2(45, 105)
const TANK_R: float = 4.5
const TANK_M: float = 3.6
const EAVES_R: float = 5.1
const ROOF_M: float = 7.0
## Where to stand to go in, and where a player comes out.
const FRONT := CENTER + Vector2(0, TANK_R + 1.7)
const SIDES: int = 48

const RED := CatchStage.RED
const TEAL := CatchStage.TEAL
const GOLD := CatchStage.GOLD
const WOOD := CatchStage.WOOD
const STEEL := CatchStage.STEEL
const CREAM := CatchStage.CANVAS
const RUST := Color("#a8765a")

static var _foot := Rect2(40, 100, 10, 12)
var _body := StaticBody3D.new()
var _waiting := PhysicsShapeQueryParameters3D.new()
var _settle: int = UmbraCamp.SETTLE_FRAMES


static func footprint() -> Rect2:
	return _foot


static func on_footprint(cell: Vector2i) -> bool:
	return footprint().has_point((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M)


static func covers(at: Vector2, extra: float) -> bool:
	return footprint().grow(extra).has_point(at)


static func plan() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 24:
		out.append(CENTER + Vector2.from_angle(i * TAU / 24.0) * (TANK_R + 0.15))
	return out


static func build() -> CircusFront:
	var front := CircusFront.new()
	front.name = "CircusTankFront"
	front.position = ClaimPatch.ground(CENTER)
	RoundKit.node(front, "Tank", "circus_front_tank", _tank)
	RoundKit.node(front, "Roof", "circus_front_roof", _roof)
	RoundKit.node(front, "Bunting", "circus_front_bunting", _bunting)
	RoundKit.node(front, "Doorway", "circus_front_door", CircusTankProps.door, Vector3(0, 0.02, TANK_R + 0.06))
	RoundKit.node(front, "Things", "circus_front_things", _things)
	OccluderFade.convert_tree(front)
	for part: Array in [["THE FLYING", 4.02, 0.0062], ["TOLLIVERS", 3.52, 0.0085]]:
		var words: Label3D = ClaimPatch.label(part[0], 64, part[2])
		words.modulate = CREAM
		words.outline_modulate = Color("#3b2a30")
		words.position = Vector3(0, part[1], TANK_R + 0.86)
		words.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		front.add_child(words)
	var shape := CylinderShape3D.new()
	shape.radius = TANK_R + 0.1
	shape.height = 6.0
	var solid := CollisionShape3D.new()
	solid.shape = shape
	solid.position.y = 2.6
	front._body.collision_layer = 0
	front._body.add_child(solid)
	front.add_child(front._body)
	front._waiting.shape = shape
	return front


static func _tank(kit: RoundKit) -> void:
	# Plates round the wall, a few of them patched from other tanks.
	for ring: int in 3:
		var low: float = -0.5 if ring == 0 else ring * TANK_M / 3.0
		var high: float = (ring + 1) * TANK_M / 3.0
		var tints: Array[Color] = []
		for i: int in SIDES:
			var plate: int = (i + ring * 2) / 4 % 12
			tints.append([STEEL, STEEL.lightened(0.09), STEEL.darkened(0.05), RUST.lerp(STEEL, 0.45), STEEL.lightened(0.04)][(plate * 7 + ring * 3) % 5])
		var rows: Array[PackedVector3Array] = []
		for y: float in [low, high]:
			var row := PackedVector3Array()
			for i: int in SIDES:
				var a: float = i * TAU / SIDES
				row.append(Vector3(cos(a) * TANK_R, y, sin(a) * TANK_R))
			rows.append(row)
		kit.skin(rows, tints, true, RoundKit.MATTE, false, false, true)
	for y: float in [0.10, TANK_M / 3.0, TANK_M * 2.0 / 3.0]:
		kit.ring(TANK_R + 0.02, 0.07, STEEL.darkened(0.20), Vector3(0, y, 0), Vector3.ZERO, SIDES)
		for i: int in 60:
			var a: float = i * TAU / 60.0
			kit.ball(Vector3.ONE * 0.10, STEEL.lightened(0.25), Vector3(cos(a) * (TANK_R + 0.03), y + 0.17, sin(a) * (TANK_R + 0.03)), Vector3.ZERO, 6)
	# The filling pipe from its first job, now painted, with a flower box on it.
	kit.tube(RoundKit.curve([Vector3(4.2, 2.6, 1.6), Vector3(5.0, 2.5, 1.9), Vector3(5.0, 1.4, 1.9), Vector3(5.0, -0.3, 1.9)] as Array[Vector3], 6), 0.17, TEAL, 12)
	for y: float in [0.5, 1.6]:
		kit.can(0.25, 0.25, 0.12, GOLD, Vector3(5.0, y, 1.9), Vector3.ZERO, 14)
	kit.ring(0.27, 0.045, RED, Vector3(5.0, 1.05, 2.18), Vector3(90, 0, 0), 18)
	kit.rod(Vector3(5.0, 1.05, 1.9), Vector3(5.0, 1.05, 2.2), 0.045, GOLD, 8)
	# A round window with a warm lamp behind it, either side of the door.
	for deg: float in [38.0, 142.0]:
		var at := Vector3(cos(deg_to_rad(deg)), 0, sin(deg_to_rad(deg))) * (TANK_R + 0.02) + Vector3.UP * 1.80
		var turn := Vector3(90, 90.0 - deg, 0)
		kit.can(0.42, 0.42, 0.05, Color("#ffdf9c"), at, turn, 24, -1.0, RoundKit.GLOW)
		kit.ring(0.45, 0.085, GOLD, at, turn, 24)
		var side := Vector3(-sin(deg_to_rad(deg)), 0, cos(deg_to_rad(deg)))
		kit.rod(at - side * 0.42, at + side * 0.42, 0.028, WOOD, 6)
		kit.rod(at - Vector3.UP * 0.42, at + Vector3.UP * 0.42, 0.028, WOOD, 6)


static func _roof(kit: RoundKit) -> void:
	# Canvas sags between twelve poles: the eaves dip, and the roof bellies in.
	var line: Array[Vector2] = [Vector2(EAVES_R, TANK_M + 0.42), Vector2(EAVES_R * 0.80, TANK_M + 1.02), Vector2(EAVES_R * 0.52, TANK_M + 1.86),
		Vector2(EAVES_R * 0.26, ROOF_M - 0.62), Vector2(0.42, ROOF_M)]
	var rows: Array[PackedVector3Array] = []
	var around: int = 72
	for level: int in line.size():
		var row := PackedVector3Array()
		for i: int in around:
			var a: float = i * TAU / around
			var sag: float = absf(sin(a * 6.0)) * [0.05, 0.13, 0.12, 0.05, 0.0][level]
			row.append(Vector3(cos(a) * line[level].x, line[level].y - sag, sin(a) * line[level].x))
		rows.append(row)
	var tints: Array[Color] = []
	for i: int in around:
		tints.append(RED if i / 3 % 2 == 0 else CREAM)
	kit.skin(rows, tints, true, RoundKit.MATTE, false, true, true)
	# The valance hangs in tongues, each with a bobble.
	for i: int in 24:
		var a: float = (i + 0.5) * TAU / 24.0
		var way := Vector3(cos(a), 0, sin(a))
		var tint: Color = GOLD if i % 2 == 0 else TEAL
		kit.ball(Vector3(1.32, 0.86, 0.13), tint, way * (EAVES_R - 0.02) + Vector3.UP * (TANK_M + 0.30), Vector3(0, 90.0 - rad_to_deg(a), 0), 12)
		kit.ball(Vector3.ONE * 0.15, CREAM, way * EAVES_R + Vector3.UP * (TANK_M - 0.16), Vector3.ZERO, 8)
	var hem: Array[Vector3] = []
	for i: int in around + 1:
		var a: float = i * TAU / around
		hem.append(Vector3(cos(a) * EAVES_R, line[0].y - absf(sin(a * 6.0)) * 0.05 + 0.02, sin(a) * EAVES_R))
	kit.tube(hem, 0.075, CREAM, 6)
	# The king pole, its crown and a long pennant.
	kit.can(0.50, 0.34, 0.26, GOLD, Vector3(0, ROOF_M - 0.08, 0), Vector3.ZERO, 18)
	kit.rod(Vector3(0, ROOF_M, 0), Vector3(0, ROOF_M + 1.75, 0), 0.06, WOOD, 10)
	kit.ball(Vector3.ONE * 0.30, GOLD, Vector3(0, ROOF_M + 1.85, 0), Vector3.ZERO, 12)
	var flag: Array[PackedVector3Array] = []
	for i: int in 9:
		var k: float = i / 8.0
		var wave: float = sin(k * 6.5) * 0.17 * k
		flag.append(PackedVector3Array([Vector3(0.05 + k * 1.7, ROOF_M + 1.62 - k * 0.24, wave), Vector3(0.05 + k * 1.7, ROOF_M + 0.86 + k * 0.40, wave)]))
	kit.cloth(flag, func(row: int, _column: int) -> Color: return TEAL if row % 4 < 2 else GOLD)


static func _bunting(kit: RoundKit) -> void:
	# From the crown to four posts, with little flags on the lines.
	var tints: Array[Color] = [RED, GOLD, TEAL, CREAM]
	for corner: int in 4:
		var foot := Vector3([-4.6, 4.6, 4.6, -4.6][corner], 0, [6.4, 6.4, -4.6, -4.6][corner])
		var top: Vector3 = foot + Vector3.UP * 3.0
		kit.rod(foot + Vector3.DOWN * 0.4, top, 0.075, WOOD, 10)
		kit.ball(Vector3.ONE * 0.26, GOLD, top + Vector3.UP * 0.08, Vector3.ZERO, 10)
		for n: int in 4:
			kit.can(0.082, 0.082, 0.24, RED if n % 2 == 0 else CREAM, foot + Vector3.UP * (0.5 + n * 0.58), Vector3.ZERO, 10)
		var from := Vector3(0, ROOF_M + 0.9, 0)
		var path: Array[Vector3] = []
		for i: int in 21:
			var k: float = i / 20.0
			path.append(from.lerp(top, k) + Vector3.DOWN * sin(k * PI) * 0.55)
		kit.tube(path, 0.022, CREAM, 5)
		for i: int in range(2, 19, 2):
			var a: Vector3 = path[i]
			var b: Vector3 = path[i + 1]
			var tint: Color = tints[(i / 2 + corner) % 4]
			var tip: Vector3 = (a + b) * 0.5 + Vector3.DOWN * 0.44
			kit.cloth([PackedVector3Array([a, b]), PackedVector3Array([a.lerp(tip, 0.6), b.lerp(tip, 0.6)]), PackedVector3Array([tip + (a - b) * 0.05, tip - (a - b) * 0.05])] as Array[PackedVector3Array],
				func(_row: int, _column: int) -> Color: return tint)


static func _things(kit: RoundKit) -> void:
	# A sign board over the door, and what did not fit inside.
	kit.box(Vector3(3.5, 1.30, 0.16), RED.darkened(0.12), Vector3(0, 3.76, TANK_R + 0.74), Vector3.ZERO, 0.06, 0.34)
	kit.box(Vector3(3.24, 1.06, 0.12), Color("#5a3550"), Vector3(0, 3.76, TANK_R + 0.78), Vector3.ZERO, 0.04, 0.28)
	for i: int in 13:
		for y: float in [3.19, 4.33]:
			kit.ball(Vector3.ONE * 0.12, Color("#ffe3a0"), Vector3(-1.5 + i * 0.25, y, TANK_R + 0.84), Vector3.ZERO, 8, RoundKit.GLOW)
	for x: float in [-1.45, 1.45]:
		kit.rod(Vector3(x, 3.6, TANK_R - 0.2), Vector3(x, 3.6, TANK_R + 0.7), 0.06, WOOD, 8)
	# Two tubs of desert flowers by the door.
	for x: float in [-2.45, 2.45]:
		kit.can(0.42, 0.52, 0.50, TEAL if x < 0 else RED, Vector3(x, -0.04, TANK_R + 0.75), Vector3.ZERO, 18)
		kit.ring(0.52, 0.055, GOLD, Vector3(x, 0.46, TANK_R + 0.75), Vector3.ZERO, 18)
		for i: int in 7:
			var a: float = i * TAU / 6.0
			var out: float = 0.0 if i == 6 else 0.30
			var head := Vector3(x + cos(a) * out, 0.86 + 0.12 * (i % 3), TANK_R + 0.75 + sin(a) * out)
			kit.rod(Vector3(x + cos(a) * out * 0.6, 0.42, TANK_R + 0.75 + sin(a) * out * 0.6), head, 0.022, Color("#5f9a55"), 6)
			kit.ball(Vector3(0.26, 0.17, 0.26), [GOLD, CREAM, Color("#e98aa8")][i % 3], head, Vector3.ZERO, 10)
			kit.ball(Vector3(0.10, 0.10, 0.10), WOOD, head + Vector3.UP * 0.07, Vector3.ZERO, 8)
			kit.leaf(0.26, 0.12, Color("#6fae62"), Vector3(x + cos(a) * 0.3, 0.46, TANK_R + 0.75 + sin(a) * 0.3), Vector3(0, -rad_to_deg(a), 0))
	# A drying line's worth of spare hoops against the wall.
	for i: int in 3:
		kit.ring(0.62 - i * 0.09, 0.045, [RED, GOLD, CREAM][i], Vector3(3.65 + i * 0.09, 0.62 - i * 0.09, 3.35 + i * 0.10), Vector3(78, 48, 0), 26)


## Solid once nobody stands where it goes: a save can have a player or a rover there.
func _physics_process(_delta: float) -> void:
	_settle -= 1
	if _settle > 0:
		return
	var plan_now: PackedVector2Array = plan()
	for pose: Array in CoopWalkers.out.values():
		if CoopWalkers.is_pose(pose) and RiverSave._touches(plan_now, Vector2(pose[0], pose[2]), 0.2, null):
			return
	_waiting.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 2.6)
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(_waiting):
		if not hit.collider is StaticBody3D:
			return
	_body.collision_layer = 1
	set_physics_process(false)

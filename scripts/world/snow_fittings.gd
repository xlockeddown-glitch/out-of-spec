extends AiringCupboardProps
## The lee of the rope. Sizes and offsets are [PLACEHOLDER].

const ICE := Color("#91b6da")
const SNOW := Color("#fffef5")


# Two rings and a rounded crown, cheaper than a full stone for little things.
static func puff(st: SurfaceTool, at: Vector3, size: Vector3, tint: Color, tilt := Basis.IDENTITY) -> void:
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	var half: Vector3 = size * 0.5
	var rise: Vector3 = tilt.y * half.y
	for i: int in 8:
		var a: float = i * PI / 4
		var edge: Vector3 = tilt * (Vector3(cos(a), 0, sin(a)) * half)
		low.append(at + edge - rise * 0.32)
		high.append(at + edge * 0.79 + rise * 0.61)
	for i: int in 8:
		var j: int = (i + 1) % 8
		UmbraCamp._tri(st, at - rise, low[j], low[i], tint.darkened(0.16))
		UmbraCamp._tri(st, low[i], low[j], high[j], tint)
		UmbraCamp._tri(st, low[i], high[j], high[i], tint)
		UmbraCamp._tri(st, high[i], high[j], at + rise, tint)


static func mitten(st: SurfaceTool, at: Vector3, side: int) -> void:
	var turn := Basis(Vector3.BACK, side * 0.65)
	puff(st, at, Vector3(0.235, 0.34, 0.17), SOCK, turn)
	puff(st, at + Vector3(0.105 * side, 0.04, 0.01), Vector3(0.118, 0.17, 0.113), SOCK, turn)
	puff(st, at - turn.y * 0.15, Vector3(0.255, 0.12, 0.19), PALE, turn)


static func stake(st: SurfaceTool, p: Vector3, leg: int, first: bool, last: bool) -> void:
	UmbraCamp._tube(st, p + Vector3.DOWN, p + Vector3.UP * (0.11 if last else 0.15), Vector2.ONE * 0.094, RUST)
	var cap: Vector3 = p + Vector3(0.014, 0.18, 0.044 if first else 0)
	if last:  # Tuck the snow away from the door.
		puff(st, p + Vector3(0.038, 0.146, 0.043), Vector3(0.23, 0.126, 0.228), SNOW)
	else:
		puff(st, cap, Vector3(0.29, 0.154, 0.27), SNOW)
	puff(st, p, Vector3(0.272, 0.194, 0.19 if first else 0.26), SOCK, Basis(Vector3.BACK, 0.22))
	puff(st, p + Vector3(0.075, -0.06, 0.082), Vector3(0.11, 0.24, 0.11), SOCK, Basis(Vector3.BACK, 0.43))
	# The west path is level. At the other two edges snow banks up beyond the last floor cell.
	if leg == 0:
		puff(st, Vector3(-15.31, 0, p.z + (0.49 if first else 0.13)), Vector3(0.61, 0.058, 1.13), SNOW)
	elif leg == 1:
		puff(st, Vector3(p.x, 0.08, 17.37), Vector3(1.57, 0.66, 0.73), SNOW)
	else:
		puff(st, Vector3(17.47, 0.15, p.z), Vector3(0.93, 0.84, 1.83), SNOW)


static func banks(st: SurfaceTool) -> void:
	for z: float in [-7.4, 1.7, 10.0]:
		puff(st, Vector3(-17.36, 0.52, z), Vector3(0.63, 0.91, 1.38), ROCK)
		puff(st, Vector3(-17.36, 0.83, z - 0.11), Vector3(0.61, 0.42, 1.2), SNOW)
		puff(st, Vector3(-17.29, 0.38, z + 0.83), Vector3(0.52, 0.51, 0.68), ROCK)
	for x: float in [-9.8, -1.2, 10.3]:
		for i: int in 3:
			var at := Vector3(x + 0.92 * i, 0.37, 17.85 + sin(i * 3.8) * 0.22)
			var turn := Basis(Vector3.BACK, 0.39 - 0.34 * i)
			UmbraCamp._panel(st, at, Vector2(1.43 - 0.18 * i, 1.11), 0.34, ICE, turn * Basis(Vector3.RIGHT, 1.37))
			puff(st, at + turn.y * 0.17, Vector3(1.32 - 0.18 * i, 0.16, 1.01), SNOW, turn)
	for z: float in [9.4, 0.4, -9.3]:
		puff(st, Vector3(18.42, 0.37, z), Vector3(2.42, 1.74, 4.6), SNOW)
		puff(st, Vector3(17.85, 0.34, z - 1.46), Vector3(1.56, 1.05, 3.7), SNOW)


# A continuous strand with a dip between each pair of knots.
static func strand(st: SurfaceTool, a: Vector3, b: Vector3, leg: int) -> void:
	var across: Vector3 = (b - a).cross(Vector3.UP).normalized()
	var rim := PackedVector3Array()
	for k: int in 6:
		var angle: float = TAU * (k + 0.25) / 6
		rim.append((across * cos(angle) + Vector3.UP * sin(angle)) * 0.055)
	var last: Vector3 = a
	for j: int in 19:
		var p: Vector3 = a.lerp(b, j / 18.0) - Vector3.UP * 0.16 * sin(PI * (j % 3) / 3)
		for k: int in 6:
			var u: Vector3 = rim[k]
			var v: Vector3 = rim[(k + 1) % 6]
			if j:
				UmbraCamp._tri(st, last + u, last + v, p + v, SOCK)
				UmbraCamp._tri(st, last + u, p + v, p + u, SOCK)
			else:
				UmbraCamp._tri(st, p, p + v, p + u, SOCK)
			if j == 18:
				UmbraCamp._tri(st, p, p + u, p + v, SOCK)
		if j % 3 == 0 and (j > 0 or leg == 0):
			stake(st, p, leg, leg == 0 and j == 0, leg == 2 and j == 18)
		last = p


# Keep the sill and mug off the table collider.
static func hut(kit: RoundKit, table: Vector3) -> void:
	var steel := Color("#aab6bd")
	var wood := Color("#9b7350")
	var wall := Color("#7d8f96")
	for i: int in 5:
		var x: float = (i - 2) * 2.08
		kit.box(Vector3(2.068, 0.4, 0.53), wall, Vector3(x, 0.08, 3.18), Vector3.ZERO, 0.13, 0.098)
		kit.box(Vector3(2.058, 0.137, 0.46), wood, Vector3(x, 0.25, 3.18), Vector3.ZERO, 0.1)
		for side: int in [-1, 1]:
			kit.ball(Vector3(0.088, 0.041, 0.088), steel, Vector3(x + side * 0.85, 0.318, 3.18), Vector3.ZERO, 8)
	kit.frame = RoundKit.pose(table + Vector3(-0.12, 0.965, -0.08))
	# A broad stain on the near plank, clear of both supper bowls.
	kit.ring(0.135, 0.028, RelayHutArt.WOOD_DARK, Vector3(0.14, 0.002, 0.48), Vector3.ZERO, 16, RoundKit.MATTE, 0.25)
	kit.lathe([Vector2.ZERO, Vector2(0.114, 0), Vector2(0.142, 0.042), Vector2(0.154, 0.26),
		Vector2(0.14, 0.277), Vector2(0.121, 0.26), Vector2(0.118, 0.21), Vector2(0, 0.21)],
		[SOCK, SOCK, SOCK, PALE, PALE, PALE, INK])
	# Face the loop toward the diagonal play camera so the cup leaves its hole open.
	kit.ring(0.105, 0.034, PALE, Vector3(0.14, 0.154, -0.14), Vector3(90, 45, 0), 12)

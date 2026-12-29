extends AiringCupboardProps
## The lee of the rope. Sizes and offsets are [PLACEHOLDER].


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

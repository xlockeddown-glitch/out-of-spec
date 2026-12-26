class_name WhiteWalkRoom
extends AiringCupboardProps

const Snow := preload("res://scripts/world/snow_fittings.gd")
# Detail sizes and wear are [PLACEHOLDER].
const ICE := Color("#91b6da")
const SNOW := Color("#fffef5")
const GOLD := Color("#ffbf46")


func build(area: WalkArea) -> void:
	name = "WhiteWalk"
	var snow: MeshInstance3D = made(self, "CrawlGroundSastrugi", _snow)
	if not snow.mesh.has_meta("support"):
		snow.mesh.set_meta("support", _support(snow.mesh))
	var ground := StaticBody3D.new()
	var surface := CollisionShape3D.new()
	surface.shape = snow.mesh.get_meta("support")
	ground.add_child(surface)
	add_child(ground)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -58, 0)
	sun.light_energy = 0.48
	add_child(sun)
	var path: Array[Vector3] = []
	for cell: Vector2i in WhiteWalk.ROUTE:
		path.append(area.cell_to_world(cell))
	for i: int in path.size():
		var light: Vector2 = WhiteWalk.lantern(i)
		var at := Vector3(light.x, 0, light.y)
		if i == 0:
			_solid(made(self, "CardPost", _post.bind(at)))
		elif i < 3:
			_solid(made(self, "Cairn%d" % i, _cairn.bind(at, i)))
		else:
			# The light hangs out in front, so a long count and a short one both end in its reach.
			_solid(made(self, "HutDoor", _door.bind(at + Vector3.FORWARD * 0.8)))
		var lantern: MeshInstance3D = made(self, "Lantern", _lantern)
		lantern.name = "Lantern%d" % i
		lantern.position = at + Vector3.UP * (1.34 if i < 3 else 2.35)
	_solid(made(self, "Snowman", _snowman.bind(area.cell_to_world(WhiteWalk.CELLS.snowman) + Vector3.FORWARD * 1.25)))
	_solid(made(self, "BankExit", _arch.bind(area.cell_to_world(WhiteWalk.EXIT) + Vector3.FORWARD * 1.28)))
	_rope(path)


# Short, steep lee faces split from the long backs where the wind changes direction.
## Solid ground from the drawn corners themselves. Asking the mesh for its shape sorts them all once more first.
static func _support(mesh: Mesh) -> ConcavePolygonShape3D:
	var drawn: Array = mesh.surface_get_arrays(0)
	var corners: PackedVector3Array = drawn[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = drawn[Mesh.ARRAY_INDEX]
	var faces := PackedVector3Array()
	faces.resize(order.size())
	for i: int in order.size():
		faces[i] = corners[order[i]]
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	return shape


static func _ridge(t: float) -> float:
	return maxf(0, 1.0 - absf(t) * (1.8 if t > 0 else 0.38))


static func _snow(st: SurfaceTool) -> void:
	var axis := PackedFloat32Array()
	for i: int in range(-44, 45):
		axis.append(i * 0.5 + signi(i) * pow(maxi(0, absi(i) - 36), 2) * 0.56)
	var n: int = (axis.size() + 1) >> 1
	# This room is built on the way in, so sums that would be multiplied by zero are left out.
	var nooks: Array[Vector2] = [Vector2(0, -12), Vector2(-9, -11)]
	for z: float in axis:
		for col: int in n:
			var x: float = axis[col * 2]
			var wind: float = z + 0.23 * x + sin(x * 0.41 + z * 0.27)
			var ripples: float = _ridge(fposmod(wind + 3, 4.8) - 3) * (0.48 + 0.18 * sin(0.7 * x + z))
			ripples += 0.32 * _ridge(fposmod(wind - 0.38 * x + 3, 6) - 3) * smoothstep(-1, 1, sin(x * 0.4))
			var drift: float = smoothstep(0, 3, minf(minf(x + 12.8, 14.9 - x), 14.8 - z))
			# A sheltered path inside the west ridge leads to the snowman.
			# The grid spans a meter in x. Give the capsule a flat face on either side.
			drift *= smoothstep(1.0, 2.0, absf(x + 10.0))
			drift *= 1.0 - smoothstep(13.0, 14.0, z)
			var y: float = 0.0
			if drift > 0.0:
				drift *= smoothstep(-11.3, -8.0, z + sin(x * 0.65) * 0.24)
				for nook: Vector2 in nooks:
					drift *= smoothstep(2, 4, Vector2(x, z).distance_to(nook))
				var island: float = 1.25 * (1 - smoothstep(1, 6, Vector2(x - 2, z * 1.4).length()))
				y = drift * (island + ripples + 0.09 * (1 + cos(wind * 3)))
			var far: float = maxf(-x, -z)
			if far > 16.5:
				y += (2.4 + 0.55 * sin(wind) + 0.52 * cos(x * 0.7)) * smoothstep(16.5, 19.6, far)
			if maxf(x, z) > 16.6:
				y += (0.57 + 0.23 * sin(wind)) * smoothstep(16.6, 18.4, maxf(x, z))
			# The steep faces run down to the two turns. Without them the doors
			# share one flat strip across the north edge.
			var side: float = absf(absf(x) - WhiteWalk.RIDGE_X)
			if side < 1.35 and z < WhiteWalk.RIDGE_END_Z:
				var bank: float = 1.0 - smoothstep(0.0, 1.35, side)
				bank *= 1.0 - smoothstep(WhiteWalk.TURN_Z, WhiteWalk.RIDGE_END_Z, z)
				y += (1.82 + 0.18 * sin(wind) + 0.15 * cos(z * 0.67 + x)) * bank
			st.set_color(ICE.lerp(SNOW, clampf(0.54 + ripples * 0.9 + sin(wind * 1.4) * 0.15, 0, 1)))
			st.add_vertex(Vector3(x, y, z))
	for row: int in axis.size() - 1:
		for col: int in n - 1:
			var k: int = n * row + col
			st.add_index(k)
			st.add_index(k + 1)
			st.add_index(k + n)
			st.add_index(k + n)
			st.add_index(k + 1)
			st.add_index(k + n + 1)


static func _post(st: SurfaceTool, at: Vector3) -> void:
	UmbraCamp._tube(st, at, at + Vector3.UP * 1.35, Vector2.ONE * 0.12, RUST)
	lump(st, at + Vector3(0, 1, 0.12), Vector3(0.64, 0.47, 0.09), PALE, 0.45)
	lump(st, at + Vector3(0.12, 1.06, 0.17), Vector3(0.13, 0.13, 0.03), SOCK)
	for side: int in [-1, 1]:
		Snow.puff(st, at + Vector3(side * 0.23, 1.13, 0.16), Vector3(0.066, 0.066, 0.034), GOLD)
	Snow.puff(st, at + Vector3(0, 1.23, 0.082), Vector3(0.57, 0.12, 0.16), SNOW)
	Snow.puff(st, at + Vector3(0, 0.25, 0.03), Vector3(0.27, 0.13, 0.25), SOCK)


static func _cairn(st: SurfaceTool, at: Vector3, count: int) -> void:
	var h: float = 1.35 / (3 + count)
	for j: int in 3 + count:
		var width: float = 0.95 - j * 0.12
		lump(st, at + Vector3(sin(j * 5.0) * 0.07, h * (j + 0.5), 0), Vector3(width, h * 1.13, width * 0.76), ROCK.lightened(0.1 * j), 0.84, Basis(Vector3.UP, j))
	var side: int = 1 if count == 1 else -1
	Snow.mitten(st, at + Vector3(0.14 * side, 1.15, 0.19), side)
	Snow.puff(st, at + Vector3(-0.12 * side, 0.32, 0.235), Vector3(0.46, 0.113, 0.19), SNOW)


static func _lantern(st: SurfaceTool) -> void:
	lump(st, Vector3.UP * 0.25, Vector3(0.42, 0.56, 0.42), GOLD)
	lump(st, Vector3.UP * 0.26, Vector3(0.35, 0.38, 0.46), SNOW)
	for y: float in [0.0, 0.55]:
		lump(st, Vector3.UP * y, Vector3(0.61, 0.17, 0.61), RUST)
	lump(st, Vector3.UP * 0.67, Vector3(0.52, 0.2, 0.55), SNOW)


static func _arch(st: SurfaceTool, at: Vector3) -> void:
	lump(st, at, Vector3(3.3, 4.8, 1.2), ICE, 0.83)
	lump(st, at + Vector3(0, 0, 0.34), Vector3(1.55, 3.85, 0.7), INK, 0.73)
	lump(st, at + Vector3.UP * 2.03, Vector3(2.8, 0.75, 1.28), SNOW, 0.8)
	for i: int in range(-3, 4):
		var a: float = i * 0.44
		var edge := Vector3(sin(a) * 0.98, 0.61 + cos(a) * 1.32, 0.454)
		Snow.puff(st, at + edge, Vector3(0.65, 0.44, 0.42), SNOW if abs(i) < 2 else ICE, Basis(Vector3.BACK, -a))


static func _door(st: SurfaceTool, at: Vector3) -> void:
	_arch(st, at)
	for i: int in range(-2, 3):
		lump(st, at + Vector3(i * 0.27, 0.86, 0.69), Vector3(0.31, 1.85 - 0.1 * abs(i), 0.14), RUST.lightened(0.06 * (i & 1)), 0.38)
	lump(st, at + Vector3(0.42, 0.88, 0.79), Vector3.ONE * 0.15, GOLD)
	for y: float in [0.39, 1.32]:
		UmbraCamp._panel(st, at + Vector3(-0.4, y, 0.768), Vector2(0.48, 0.124), 0.068, ROCK)
		Snow.puff(st, at + Vector3(-0.23, y, 0.803), Vector3.ONE * 0.082, GOLD)


static func _snowman(st: SurfaceTool, at: Vector3) -> void:
	for i: int in 3:
		lump(st, at + Vector3.UP * (0.39 + 0.63 * i), Vector3.ONE * (1.08 - 0.2 * i), SNOW, 1)
	for side: int in [-1, 1]:
		lump(st, at + Vector3(0.13 * side, 1.73, 0.28), Vector3.ONE * 0.09, INK)
		for j: int in 6:
			lump(st, at + Vector3(side * (0.36 + j * 0.09), 1 + j * j * 0.014, 0.13), Vector3(0.18, 0.39, 0.055), PALE, 0.55, Basis(Vector3.BACK, side * j * 0.1))
		lump(st, at + Vector3(side * 0.64, 1.12, 0.18), Vector3(0.18, 0.18, 0.07), SOCK)
	lump(st, at + Vector3(0, 1.61, 0.4), Vector3(0.14, 0.13, 0.37), SAND)
	Snow.puff(st, at + Vector3.UP * 1.34, Vector3(0.77, 0.22, 0.75), SOCK)
	Snow.puff(st, at + Vector3(0.25, 1.21, 0.303), Vector3(0.18, 0.47, 0.15), SOCK, Basis(Vector3.BACK, 0.27))
	for i: int in range(-2, 3):
		Snow.puff(st, at + Vector3(i * 0.056, 1.5 + i * i * 0.012, 0.283), Vector3.ONE * 0.056, INK)
	for y: float in [0.92, 1.13]:
		Snow.puff(st, at + Vector3(0, y, 0.421), Vector3.ONE * 0.105, INK)


func _rope(path: Array[Vector3]) -> void:
	path[0] += Vector3.BACK * 4
	var length_m: float = 0
	for i: int in 3:
		length_m += path[i].distance_to(path[i + 1])
	var rope: MeshInstance3D = made(self, "ReturnRope", func(st: SurfaceTool) -> void:
		for i: int in 4:
			path[i] += Vector3(-0.84 if i < 2 else 0.84, 0.86, 0.74 if i in [1, 2] else 0.0)
		for i: int in 3:
			Snow.strand(st, path[i], path[i + 1], i)
		Snow.banks(st)
		UmbraCamp._tube(st, path[3], path[3] + Vector3.FORWARD * 0.85, Vector2.ONE * 0.045, SOCK, 6))
	rope.set_meta("length_m", length_m)

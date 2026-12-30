class_name WhiteWalkRoom
extends AiringCupboardProps

const Snow := preload("res://scripts/world/snow_fittings.gd")
const Art := preload("res://scripts/world/white_walk_art.gd")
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
	var soft: float = sqrt(t * t + 0.03) - 0.1732
	return maxf(0.0, 1.0 - soft * (1.8 if t > 0 else 0.38))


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
			var shade: float = clampf(0.46 + ripples * 0.95 + y * 0.06 + sin(wind * 1.4) * 0.12, 0.0, 1.0)
			st.set_color(ICE.lerp(SNOW, shade))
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
	Art.draw_post(st, at)


static func _cairn(st: SurfaceTool, at: Vector3, count: int) -> void:
	Art.draw_cairn(st, at, count)


static func _lantern(st: SurfaceTool) -> void:
	Art.draw_lantern(st)


static func _arch(st: SurfaceTool, at: Vector3) -> void:
	Art.draw_arch(st, at, false)


static func _door(st: SurfaceTool, at: Vector3) -> void:
	Art.draw_arch(st, at, true)


static func _snowman(st: SurfaceTool, at: Vector3) -> void:
	Art.draw_snowman(st, at)


func _rope(path: Array[Vector3]) -> void:
	path[0] += Vector3.BACK * 4
	var length_m: float = 0
	for i: int in 3:
		length_m += path[i].distance_to(path[i + 1])
	var rope: MeshInstance3D = made(self, "ReturnRope", func(st: SurfaceTool) -> void:
		for i: int in 4:
			path[i] += Vector3(-0.84 if i < 2 else 0.84, 0.86, 0.74 if i in [1, 2] else 0.0)
		for i: int in 3:
			Art.draw_rope_strand(st, path[i], path[i + 1], i)
		Art.draw_rope_banks(st)
		UmbraCamp._tube(st, path[3], path[3] + Vector3.FORWARD * 0.85, Vector2.ONE * 0.045, SOCK, 6))
	rope.set_meta("length_m", length_m)

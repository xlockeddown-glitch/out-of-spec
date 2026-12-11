class_name VoxelRock
extends RefCounted
## Procedural voxel rocks and small props (slice 291). One merged ArrayMesh per piece, one colour
## per voxel face, only the exposed faces drawn. The piece's bounding box is exactly `size` (so
## a drawn rock matches the box that collides or is clicked), centred on its own origin.
## Deterministic: the same size, tones and seed always give the same voxels. Looks are [PLACEHOLDER].

enum Style { BLOCK, ASTEROID }

## Target voxel edge (m) for a rock; each axis rounds to a whole count so the box fits exactly.
const BLOCK_VOXEL_M: float = 0.5
const ASTEROID_VOXEL_M: float = 0.2

const _FACES: Array[Dictionary] = [
	{"n": Vector3i(1, 0, 0), "q": [Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(1, 0, 1)]},
	{"n": Vector3i(-1, 0, 0), "q": [Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(0, 1, 0), Vector3(0, 0, 0)]},
	{"n": Vector3i(0, 1, 0), "q": [Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 0)]},
	{"n": Vector3i(0, -1, 0), "q": [Vector3(0, 0, 1), Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)]},
	{"n": Vector3i(0, 0, 1), "q": [Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1), Vector3(0, 0, 1)]},
	{"n": Vector3i(0, 0, -1), "q": [Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0)]},
]

static var _material: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.95
		_material.metallic = 0.0
	return _material


static func hash_int(a: int, b: int, c: int, salt: int) -> int:
	var h: int = (a * 73856093) ^ (b * 19349663) ^ (c * 83492791) ^ (salt * 2654435761)
	h = (h ^ (h >> 13)) & 0x7fffffff
	return (h * 1274126177) & 0x7fffffff


static func counts(size: Vector3, voxel_m: float) -> Vector3i:
	return Vector3i(maxi(2, roundi(size.x / voxel_m)), maxi(2, roundi(size.y / voxel_m)), maxi(2, roundi(size.z / voxel_m)))


## A rock whose bounding box is `size`, drawn in `tones` (strata and speckle), as a MeshInstance3D.
static func rock(size: Vector3, tones: Array[Color], seed_value: int, style: Style = Style.BLOCK, voxel_m: float = -1.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "VoxelRock"
	node.mesh = rock_mesh(size, tones, seed_value, style, voxel_m)
	node.material_override = material()
	return node


static func rock_mesh(size: Vector3, tones: Array[Color], seed_value: int, style: Style = Style.BLOCK, voxel_m: float = -1.0) -> ArrayMesh:
	if voxel_m <= 0.0:
		voxel_m = BLOCK_VOXEL_M if style == Style.BLOCK else ASTEROID_VOXEL_M
	var n: Vector3i = counts(size, voxel_m)
	var voxels: Dictionary[Vector3i, Color] = {}
	for ix: int in n.x:
		for iz: int in n.z:
			var u: float = (float(ix) + 0.5) / float(n.x) * 2.0 - 1.0
			var v: float = (float(iz) + 0.5) / float(n.z) * 2.0 - 1.0
			var lo: int = 0
			var hi: int = n.y
			var h: int = hash_int(ix, iz, 7, seed_value)
			if style == Style.BLOCK:
				var edge: float = maxf(absf(u), absf(v))
				# Corner columns chip away and the top steps down toward the edge; the edge midpoints stay tall.
				if absf(u) > 0.78 and absf(v) > 0.78 and h % 3 != 0:
					hi = maxi(1, int(float(n.y) * (0.45 + 0.1 * float(h % 4))))
				elif edge > 0.6:
					hi = maxi(1, n.y - 1 - (h % 3))
				if absf(u) < 0.34 and absf(v) < 0.34:
					hi = n.y
			else:
				var r: float = sqrt(u * u + v * v)
				if r > 1.18:
					continue
				if r > 0.8:
					hi = n.y - 1
				if r > 0.95:
					hi = n.y - 2
				# The underside tapers like a tumbled asteroid.
				lo = int(float(n.y) * 0.55 * clampf((r - 0.25) / 0.75, 0.0, 1.0))
				if hi <= lo:
					hi = lo + 1
				# Pits in the top, one layer deep; the middle stays flat so props sit on it.
				if r > 0.55 and h % 11 == 0 and hi > lo + 1:
					hi -= 1
			if style == Style.BLOCK and (absf(u) > 0.96 or absf(v) > 0.96) and hi < 2:
				hi = 2
			for iy: int in range(lo, hi):
				voxels[Vector3i(ix, iy, iz)] = _tone(tones, ix, iy, iz, n.y, hi, seed_value)
	# The extents must reach `size` on every axis: pin the four edge midpoints and the top.
	for pin: Vector2i in [Vector2i(0, n.z / 2), Vector2i(n.x - 1, n.z / 2), Vector2i(n.x / 2, 0), Vector2i(n.x / 2, n.z - 1)]:
		if style == Style.ASTEROID:
			continue
		for iy: int in range(0, maxi(2, n.y / 2)):
			var key := Vector3i(pin.x, iy, pin.y)
			if not voxels.has(key):
				voxels[key] = _tone(tones, key.x, iy, key.z, n.y, n.y, seed_value)
	if style == Style.ASTEROID:
		_pin_asteroid(voxels, n, tones, seed_value)
	return mesh_from(voxels, size / Vector3(n))


static func _pin_asteroid(voxels: Dictionary[Vector3i, Color], n: Vector3i, tones: Array[Color], seed_value: int) -> void:
	# Edge midpoints and the top layer on the centre row, so the box is exactly filled at its extremes.
	var cx: int = n.x / 2
	var cz: int = n.z / 2
	for ix: int in [0, n.x - 1]:
		voxels[Vector3i(ix, n.y / 2, cz)] = _tone(tones, ix, n.y / 2, cz, n.y, n.y, seed_value)
	for iz: int in [0, n.z - 1]:
		voxels[Vector3i(cx, n.y / 2, iz)] = _tone(tones, cx, n.y / 2, iz, n.y, n.y, seed_value)
	voxels[Vector3i(cx, n.y - 1, cz)] = _tone(tones, cx, n.y - 1, cz, n.y, n.y, seed_value)
	voxels[Vector3i(cx, 0, cz)] = _tone(tones, cx, 0, cz, n.y, n.y, seed_value)


static func _tone(tones: Array[Color], ix: int, iy: int, iz: int, ny: int, top: int, seed_value: int) -> Color:
	var h: int = hash_int(ix, iy, iz, seed_value + 5)
	var strata: int = (iy / 2 + hash_int(0, iy / 2, 0, seed_value) % 2) % tones.size()
	var base: Color = tones[strata]
	if h % 5 == 0:
		base = tones[(strata + 1 + h % 2) % tones.size()]
	var shade: float = 0.9 + float(h % 21) * 0.01
	if iy >= top - 1:
		shade += 0.12
	elif iy < ny / 4:
		shade -= 0.1
	return Color(clampf(base.r * shade, 0.0, 1.0), clampf(base.g * shade, 0.0, 1.0), clampf(base.b * shade, 0.0, 1.0), 1.0)


## Merge the exposed faces of `voxels` (cell -> colour) into one mesh. `voxel` is the cell size on each
## axis. The mesh is centred on the box that spans the cells' extent, so its AABB centre is the origin.
static func mesh_from(voxels: Dictionary[Vector3i, Color], voxel: Vector3) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	var lo := Vector3i(1 << 20, 1 << 20, 1 << 20)
	var hi := Vector3i(-(1 << 20), -(1 << 20), -(1 << 20))
	for cell: Vector3i in voxels:
		lo = Vector3i(mini(lo.x, cell.x), mini(lo.y, cell.y), mini(lo.z, cell.z))
		hi = Vector3i(maxi(hi.x, cell.x), maxi(hi.y, cell.y), maxi(hi.z, cell.z))
	var mesh := ArrayMesh.new()
	if voxels.is_empty():
		return mesh
	var centre: Vector3 = Vector3(lo + hi + Vector3i.ONE) * 0.5 * voxel
	for cell: Vector3i in voxels:
		for face: Dictionary in _FACES:
			var dir: Vector3i = face["n"]
			if voxels.has(cell + dir):
				continue
			var base: int = verts.size()
			var shade: float = 1.0
			if dir.y > 0:
				shade = 1.0
			elif dir.y < 0:
				shade = 0.6
			elif dir.x != 0:
				shade = 0.82
			else:
				shade = 0.72
			var c: Color = voxels[cell]
			c = Color(c.r * shade, c.g * shade, c.b * shade, 1.0)
			for corner: Vector3 in face["q"]:
				verts.append((Vector3(cell) + corner) * voxel - centre)
				normals.append(Vector3(dir))
				colours.append(c)
			# Godot's front faces are clockwise, so the quad (counter-clockwise from outside) is wound backwards.
			indices.push_back(base)
			indices.push_back(base + 2)
			indices.push_back(base + 1)
			indices.push_back(base)
			indices.push_back(base + 3)
			indices.push_back(base + 2)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Fill the cells [from, to) with `colour` (speckled by `salt` when `speckle` > 0).
static func fill(voxels: Dictionary[Vector3i, Color], from: Vector3i, to: Vector3i, colour: Color, salt: int = 0, speckle: float = 0.0) -> void:
	for x: int in range(from.x, to.x):
		for y: int in range(from.y, to.y):
			for z: int in range(from.z, to.z):
				var c: Color = colour
				if speckle > 0.0:
					var f: float = 1.0 + (float(hash_int(x, y, z, salt) % 21) - 10.0) * 0.01 * speckle * 10.0
					c = Color(clampf(colour.r * f, 0.0, 1.0), clampf(colour.g * f, 0.0, 1.0), clampf(colour.b * f, 0.0, 1.0), 1.0)
				voxels[Vector3i(x, y, z)] = c


## A small prop: `kind` in grip, find, hatch, drop, station, gear. Its box is exactly `size`.
static func prop(kind: String, size: Vector3, colour: Color) -> MeshInstance3D:
	var n: Vector3i = counts(size, 0.1)
	var voxels: Dictionary[Vector3i, Color] = {}
	var dark: Color = colour.darkened(0.35)
	var light: Color = colour.lightened(0.35)
	match kind:
		"grip":
			# A handhold: a base plate with two posts and a bar across them.
			fill(voxels, Vector3i.ZERO, Vector3i(n.x, 1, n.z), dark, 1, 0.4)
			var post: int = maxi(1, n.x / 5)
			fill(voxels, Vector3i(post, 1, post), Vector3i(post * 2, n.y, post * 2), colour, 2, 0.4)
			fill(voxels, Vector3i(n.x - post * 2, 1, post), Vector3i(n.x - post, n.y, post * 2), colour, 3, 0.4)
			fill(voxels, Vector3i(post, n.y - 1, post), Vector3i(n.x - post, n.y, post * 2), light, 4, 0.4)
			fill(voxels, Vector3i(post, 1, n.z - post * 2), Vector3i(n.x - post, 2, n.z - post), colour, 5, 0.4)
		"find":
			# An amber ore find: a stepped crystal cluster, a tall point in the middle and short ones round it.
			fill(voxels, Vector3i.ZERO, Vector3i(n.x, 1, n.z), dark, 6, 0.4)
			for layer: int in range(1, n.y):
				var inset_x: int = maxi(0, mini(n.x / 2 - 1, (layer * (n.x / 2)) / n.y))
				var inset_z: int = maxi(0, mini(n.z / 2 - 1, (layer * (n.z / 2)) / n.y))
				fill(voxels, Vector3i(inset_x, layer, inset_z), Vector3i(n.x - inset_x, layer + 1, n.z - inset_z), colour if layer % 2 == 0 else light, layer + 7, 0.3)
			fill(voxels, Vector3i(0, 1, 0), Vector3i(mini(2, n.x), mini(2, n.y), mini(2, n.z)), light, 20, 0.2)
			fill(voxels, Vector3i(maxi(0, n.x - 2), 1, maxi(0, n.z - 2)), Vector3i(n.x, mini(3, n.y), n.z), colour, 21, 0.2)
		"hatch":
			# A hatch frame: a raised rim round a dark recess with a lighter lid strip.
			fill(voxels, Vector3i.ZERO, Vector3i(n.x, n.y, n.z), colour, 8, 0.4)
			fill(voxels, Vector3i(2, n.y - 2, 2), Vector3i(n.x - 2, n.y, n.z - 2), dark, 9, 0.2)
			fill(voxels, Vector3i(n.x / 2 - 1, maxi(0, n.y - 3), 2), Vector3i(n.x / 2 + 1, maxi(0, n.y - 2), n.z - 2), light, 10, 0.2)
			fill(voxels, Vector3i(0, 0, 0), Vector3i(n.x, 2, n.z), dark, 11, 0.3)
		"drop":
			# The ore bin: a tray with a lip.
			fill(voxels, Vector3i.ZERO, Vector3i(n.x, n.y, n.z), colour, 12, 0.4)
			fill(voxels, Vector3i(1, n.y - 1, 1), Vector3i(n.x - 1, n.y, n.z - 1), dark, 13, 0.2)
			fill(voxels, Vector3i(0, 0, 0), Vector3i(n.x, 1, n.z), dark, 14, 0.2)
		"station":
			# The tether station: a squat machine with a lit panel and a top post.
			fill(voxels, Vector3i.ZERO, Vector3i(n.x, n.y - 2, n.z), colour, 15, 0.4)
			fill(voxels, Vector3i(1, 2, n.z - 1), Vector3i(n.x - 1, n.y - 4, n.z), light, 16, 0.1)
			fill(voxels, Vector3i(n.x / 2 - 1, n.y - 2, n.z / 2 - 1), Vector3i(n.x / 2 + 1, n.y, n.z / 2 + 1), dark, 17, 0.2)
			fill(voxels, Vector3i(0, 0, 0), Vector3i(n.x, 2, n.z), dark, 18, 0.2)
		"gate":
			# The claim hatch: a frame with a dark recess and a lit lamp on the +Z face.
			fill(voxels, Vector3i.ZERO, Vector3i(n.x, n.y, n.z), colour, 24, 0.4)
			fill(voxels, Vector3i(2, 2, n.z - 1), Vector3i(n.x - 2, n.y - 2, n.z), dark, 25, 0.2)
			fill(voxels, Vector3i(n.x / 2 - 1, 2, n.z - 1), Vector3i(n.x / 2 + 1, n.y - 2, n.z), light, 26, 0.1)
			fill(voxels, Vector3i(1, n.y - 1, 1), Vector3i(n.x - 1, n.y, n.z - 1), dark, 27, 0.2)
			fill(voxels, Vector3i(0, 0, 0), Vector3i(n.x, 1, n.z), dark, 28, 0.2)
		"counter":
			# The shop counter: a long bench with a front panel, a lip on top and a back shelf.
			fill(voxels, Vector3i.ZERO, Vector3i(n.x, n.y - 1, n.z), colour, 29, 0.4)
			fill(voxels, Vector3i(0, n.y - 1, 0), Vector3i(n.x, n.y, n.z), light, 30, 0.2)
			for k: int in range(2, n.x - 1, 6):
				fill(voxels, Vector3i(k, 1, n.z - 1), Vector3i(mini(k + 4, n.x - 1), n.y - 2, n.z), dark, 31 + k, 0.2)
			fill(voxels, Vector3i(0, 0, 0), Vector3i(n.x, 1, n.z), dark, 32, 0.2)
		_:
			# A gear crate: banded.
			fill(voxels, Vector3i.ZERO, Vector3i(n.x, n.y, n.z), colour, 19, 0.5)
			fill(voxels, Vector3i(0, n.y / 2, 0), Vector3i(n.x, n.y / 2 + 1, n.z), dark, 22, 0.2)
			fill(voxels, Vector3i(n.x / 2, 0, 0), Vector3i(n.x / 2 + 1, n.y, n.z), dark, 23, 0.2)
	var node := MeshInstance3D.new()
	node.name = "VoxelProp"
	node.mesh = mesh_from(voxels, size / Vector3(n))
	node.material_override = material()
	return node

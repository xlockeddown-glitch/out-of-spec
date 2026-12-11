class_name VoxelLook
extends RefCounted
## Procedural voxel look for the plain boxes of the surface (slice 289): rock blocks built from
## small cubes, and a tiled pad texture. Pure functions of their inputs, so every PC draws the same.

## Metres per voxel of a rock block [PLACEHOLDER]; the rover's models use 1/16 m.
const BLOCK_VOXEL_M: float = 1.0 / 16.0
## Metres per texel of a pad [PLACEHOLDER].
const PAD_TEXEL_M: float = 1.0 / 8.0
const PAD_BASE := Color(0.60, 0.50, 0.42) # [PLACEHOLDER] Dusty tan, sits on rust ground.

const _FACES: Array = [
	[Vector3i(1, 0, 0), [Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(1, 0, 1)]],
	[Vector3i(-1, 0, 0), [Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(0, 1, 0)]],
	[Vector3i(0, 1, 0), [Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 0)]],
	[Vector3i(0, 0, 1), [Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1)]],
	[Vector3i(0, 0, -1), [Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0)]],
]


static func _hash(a: int, b: int, c: int, salt: int) -> int:
	var h: int = (a * 73856093) ^ (b * 19349663) ^ (c * 83492791) ^ (salt * 2654435761)
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff


## A voxel block exactly `size` metres (width, height, depth), centred on x/z with its base at y = 0.
## Heights droop near the rim and corners, but the bottom layer, the four side middles and the
## middle column stay whole, so the drawn bounds equal `size`. `kind` picks colour and layering.
static func block_mesh(size: Vector3, tint: Color, kind: StringName, capped: bool, voxel_m: float = BLOCK_VOXEL_M) -> ArrayMesh:
	var nx: int = maxi(2, roundi(size.x / voxel_m))
	var ny: int = maxi(2, roundi(size.y / voxel_m))
	var nz: int = maxi(2, roundi(size.z / voxel_m))
	var salt: int = hash(kind)
	# Column heights.
	var heights: Array[int] = []
	heights.resize(nx * nz)
	for z: int in nz:
		for x: int in nx:
			var edge: int = mini(mini(x, nx - 1 - x), mini(z, nz - 1 - z))
			var h: int = ny
			var on_cross: bool = x == nx / 2 or z == nz / 2 or x == (nx - 1) / 2 or z == (nz - 1) / 2
			if not on_cross and edge < 4:
				var drop: int = (_hash(x, z, 1, salt) % 3) + (3 - edge)
				h = maxi(2, ny - drop * maxi(1, ny / 14))
			elif on_cross and edge < 2 and _hash(x, z, 2, salt) % 4 == 0:
				h = maxi(2, ny - maxi(1, ny / 14))
			heights[z * nx + x] = h
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var origin := Vector3(-size.x * 0.5, 0.0, -size.z * 0.5)
	var cell := Vector3(size.x / nx, size.y / ny, size.z / nz)
	for z: int in nz:
		for x: int in nx:
			var h: int = heights[z * nx + x]
			for y: int in h:
				var col: Color = _voxel_color(tint, kind, capped, x, y, z, h, ny, salt)
				for face: Array in _FACES:
					var n: Vector3i = face[0]
					var ox: int = x + n.x
					var oy: int = y + n.y
					var oz: int = z + n.z
					if ox >= 0 and ox < nx and oz >= 0 and oz < nz and oy >= 0 and oy < heights[oz * nx + ox]:
						continue
					var base: int = verts.size()
					for corner: Vector3 in face[1]:
						verts.append(origin + (Vector3(x, y, z) + corner) * cell)
						norms.append(Vector3(n))
						cols.append(col)
					idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.95
	mesh.surface_set_material(0, material)
	return mesh


static func _voxel_color(tint: Color, kind: StringName, capped: bool, x: int, y: int, z: int, h: int, ny: int, salt: int) -> Color:
	var jitter: float = 0.86 + 0.28 * float(_hash(x, y, z, salt + 7) % 100) / 100.0
	var col := Color(tint.r * jitter, tint.g * jitter, tint.b * jitter)
	# Strata: slabs and ledges read as layers.
	if kind in [&"fallen_slab", &"broken_ledge", &"frost_slab", &"flow_ridge"] and (y / 4) % 2 == 1:
		col = col.darkened(0.12)
	if y >= h - 1 and y > 0:
		col = col.lightened(0.10) if not capped else Color(0.92, 0.94, 0.97).darkened(float(_hash(x, y, z, salt + 9) % 8) / 100.0)
	elif capped and y >= h - 2 and _hash(x, y, z, salt + 11) % 3 == 0:
		col = Color(0.88, 0.91, 0.95)
	return col


## A tiled pad texture: panels with seams, a darker edge border, and worn speckle. One texel per
## PAD_TEXEL_M; sample it with nearest filtering.
static func pad_texture(half_m: float, base: Color = PAD_BASE, salt: int = 0) -> ImageTexture:
	var n: int = maxi(8, roundi(half_m * 2.0 / PAD_TEXEL_M))
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var panel: int = roundi(1.0 / PAD_TEXEL_M) # One panel = 1 m.
	for y: int in n:
		for x: int in n:
			var jitter: float = 0.90 + 0.14 * float(_hash(x, y, 3, salt) % 100) / 100.0
			var col := Color(base.r * jitter, base.g * jitter, base.b * jitter)
			if x % panel == 0 or y % panel == 0:
				col = col.darkened(0.18)
			if x < 2 or y < 2 or x >= n - 2 or y >= n - 2:
				col = col.darkened(0.25) if (x + y) % 8 < 4 else col.lightened(0.05)
			if _hash(x, y, 5, salt) % 53 == 0:
				col = col.darkened(0.3)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func pad_material(half_m: float, salt: int = 0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = pad_texture(half_m, PAD_BASE, salt)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = 0.95
	pad_mapping(material, half_m)
	return material


## Maps the pad texture over a box centred on the origin by position (not BoxMesh's 3 by 2 face UVs),
## so one texture spans the top whatever the box's height.
static func pad_mapping(material: StandardMaterial3D, half_m: float) -> void:
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE / (half_m * 2.0)
	material.uv1_offset = Vector3(0.5, 0.5, 0.5)

class_name VallesLook
extends RefCounted
## Valles Marineris' look: named canyon-rock palette constants (one per wall band, bottom to
## top, in VallesDepth.BAND_NAMES order), a deterministic coordinate hash, and primitive-mesh
## builders for a layered canyon wall, talus heaps at a wall's foot, a banded post, and the
## notice board's trim. Primitives only, no art files; never mutates TunnelLook's cached
## materials. Every colour, size and hash choice is a [PLACEHOLDER].

## The wall bands, bottom to top: red clay, pale ash, rust shale, grey silt, ochre sand, white salt.
const CLAY_RED := Color(0.62, 0.30, 0.22)
const ASH_PALE := Color(0.80, 0.74, 0.68)
const SHALE_RUST := Color(0.55, 0.28, 0.16)
const SILT_GREY := Color(0.50, 0.48, 0.47)
const SAND_OCHRE := Color(0.78, 0.56, 0.28)
const SALT_WHITE := Color(0.90, 0.88, 0.84)
const BANDS: Array[Color] = [CLAY_RED, ASH_PALE, SHALE_RUST, SILT_GREY, SAND_OCHRE, SALT_WHITE]
const BAND_PALE: Color = ASH_PALE

const TALUS_DARK := Color(0.40, 0.26, 0.20)
const TALUS_LIGHT := Color(0.58, 0.40, 0.30)
## Fine scree first, then the boulders: the floor's brown, a paler bed and the canyon's rust.
const TALUS_TONES: Array[Color] = [Color(0.47, 0.33, 0.28), Color(0.60, 0.49, 0.42), Color(0.52, 0.30, 0.24), Color(0.68, 0.56, 0.45)]
## The dust on them, as the floor there looks under the canyon's light.
const TALUS_DUST := Color(0.53, 0.40, 0.34)
const FLOOR_DUST := Color(0.66, 0.46, 0.34)
const ROCK_ROUGHNESS: float = 0.92
const WALL_HEIGHT_M: float = 7.2
## The wall's voxel (x, y, z in m), three cells a band, and how far the old wall stood out of line.
const WALL_VOXEL_M := Vector3(0.4, 0.4, 0.3)
const WALL_BAND_CELLS: int = 3
const WALL_OFFSET_M: float = 0.3
## The wall's top and highest cells: a weathered rock tone, not salt white [PLACEHOLDER].
const WALL_CAP := Color(0.60, 0.44, 0.32)


## Deterministic integer hash from coordinates and salt (no global RNG) [PLACEHOLDER].
static func hash_int(x: int, y: int, salt: int = 0) -> int:
	var h: int = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	h = ((h >> 16) ^ h) * 0x45d9f3b
	return absi((h >> 16) ^ h)


## The colour of wall band `index` (clamped).
static func band_color(index: int) -> Color:
	return BANDS[clampi(index, 0, BANDS.size() - 1)]


## A fresh (uncached) matte rock material.
static func rock_mat(color: Color, roughness: float = ROCK_ROUGHNESS) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


## A canyon wall of voxel rock (slice 296): two or three offset runs along `size.x`, each a
## stepped face and top, the strata bands breaking where the steps do, a rock-toned top and a few
## fallen strata blocks at the foot. Visual only (no collision); the shape stays inside the old
## footprint (x by `size.x`, z from -size.y/2 to size.y/2 + WALL_OFFSET_M) and is built from the
## world seed alone (no global RNG), so host and guest draw the same wall. `floor_side` is +1 when
## the open floor is on the +z side and -1 on the other; `allow` (xz -> bool) may veto a fallen block.
## Direct children: "Run" meshes, then one "Fallen" node.
static func add_band_wall(parent: Node3D, at: Vector3, size: Vector2, height: float = WALL_HEIGHT_M, world_seed: int = 0, salt: int = 0, floor_side: float = 1.0, allow: Callable = Callable()) -> Node3D:
	var wall := Node3D.new()
	wall.name = "BandWall"
	wall.position = at
	parent.add_child(wall)
	var fallen_blocks: Array[Dictionary] = fallen_plan(at, size, world_seed, salt, floor_side, allow)
	if CuteLook.enabled():
		VallesStrata.build(wall, size, height, world_seed, salt, floor_side, fallen_blocks)
		return wall
	# Each fallen block sits in a notch cut into the wall's foot, so it shows (not buried in the rock).
	var carves: Array[Dictionary] = []
	for block: Dictionary in fallen_blocks:
		var dims: Vector3 = Vector3(block["cells"]) * WALL_VOXEL_M
		var centre: Vector3 = block["at"]
		# The notch runs from the block's inner edge out to the canyon face, so no curtain of rock stands in front.
		var z_in: float = centre.z + size.y * 0.5 - floor_side * (dims.z * 0.5 + 0.15)
		carves.append({
			"xlo": centre.x + size.x * 0.5 - dims.x * 0.5, "xhi": centre.x + size.x * 0.5 + dims.x * 0.5,
			"zlo": z_in if floor_side > 0.0 else -1.0, "zhi": z_in if floor_side < 0.0 else size.y + WALL_OFFSET_M + 1.0,
			"h": dims.y,
		})
	var run_index: int = 0
	for run: Dictionary in wall_plan(size, height, world_seed, salt, carves, floor_side):
		var voxels: Dictionary[Vector3i, Color] = run["voxels"]
		var lo := Vector3i(1 << 20, 1 << 20, 1 << 20)
		var hi := Vector3i(-(1 << 20), -(1 << 20), -(1 << 20))
		for cell: Vector3i in voxels:
			lo = Vector3i(mini(lo.x, cell.x), mini(lo.y, cell.y), mini(lo.z, cell.z))
			hi = Vector3i(maxi(hi.x, cell.x), maxi(hi.y, cell.y), maxi(hi.z, cell.z))
		var node := MeshInstance3D.new()
		node.name = "Run%d" % run_index
		run_index += 1
		node.mesh = VoxelRock.mesh_from(voxels, WALL_VOXEL_M)
		node.material_override = VoxelRock.material()
		# mesh_from centres the mesh on its own cells: put that centre back where the cells are.
		node.position = Vector3(lo + hi + Vector3i.ONE) * 0.5 * WALL_VOXEL_M + Vector3(-size.x * 0.5, 0.0, -size.y * 0.5)
		wall.add_child(node)
	var fallen := Node3D.new()
	fallen.name = "Fallen"
	wall.add_child(fallen)
	for block: Dictionary in fallen_blocks:
		var voxels: Dictionary[Vector3i, Color] = {}
		var n: Vector3i = block["cells"]
		VoxelRock.fill(voxels, Vector3i.ZERO, n, block["colour"], block["salt"], 0.5)
		var rock := MeshInstance3D.new()
		rock.name = "FallenBlock%d" % fallen.get_child_count()
		rock.mesh = VoxelRock.mesh_from(voxels, WALL_VOXEL_M)
		rock.material_override = VoxelRock.material()
		rock.position = block["at"]
		fallen.add_child(rock)
	return wall


## The band a wall voxel at height cell `y` takes, the boundary pushed up or down a cell by `jitter`.
static func wall_band(y: int, jitter: int) -> int:
	return clampi((y + jitter) / WALL_BAND_CELLS, 0, BANDS.size() - 1)


## The wall's runs as { "voxels": Dictionary[Vector3i, Color] } (cells counted from the wall's
## -x, -z, floor corner), a pure function of the arguments.
static func wall_plan(size: Vector2, height: float, world_seed: int, salt: int, carves: Array[Dictionary] = [], floor_side: float = 1.0) -> Array[Dictionary]:
	# floori, so the cells never pass the footprint (roundi could add half a cell).
	var nx: int = maxi(8, floori((size.x + 1e-4) / WALL_VOXEL_M.x))
	var nz: int = maxi(2, floori((size.y + 1e-4) / WALL_VOXEL_M.z))
	var ny: int = maxi(WALL_BAND_CELLS * 2, floori((height + 1e-4) / WALL_VOXEL_M.y))
	var s: int = world_seed * 31 + salt
	var runs: Array[Dictionary] = []
	var count: int = 2 + VoxelRock.hash_int(s, 1, 0, 296) % 2
	var jitter_max: int = maxi(1, nx / (count * 5))
	var cut: int = 0
	for r: int in count:
		var next_cut: int = nx
		if r < count - 1:
			next_cut = nx * (r + 1) / count + VoxelRock.hash_int(s, r, 2, 296) % (jitter_max * 2 + 1) - jitter_max
		# One cell of z shift, so the runs stand out of line (the old wall stepped out by up to 0.3 m).
		var z_shift: int = VoxelRock.hash_int(s, r, 3, 296) % 2
		var voxels: Dictionary[Vector3i, Color] = {}
		for x: int in range(cut, next_cut):
			var chunk: int = x / 4
			var top: int = ny - VoxelRock.hash_int(s, chunk, 4, 296) % 4
			if VoxelRock.hash_int(s, x, 5, 296) % 4 == 0:
				top -= 1
			for zl: int in nz:
				var column: int = maxi(WALL_BAND_CELLS, top)
				var face: bool = zl == 0 or zl == nz - 1
				if face:
					# The faces step in by up to two cells, and notch deeper now and then.
					column -= 1 + VoxelRock.hash_int(s, x / 2, zl + 6, 296) % 3
					if VoxelRock.hash_int(s, x, zl + 9, 296) % 9 == 0:
						column -= 2 + VoxelRock.hash_int(s, x, zl + 12, 296) % 2
				column = clampi(column, 2, ny)
				var jitter: int = VoxelRock.hash_int(s, x / 3, zl / 2 + 15, 296) % 3 - 1
				var cx: float = (float(x) + 0.5) * WALL_VOXEL_M.x
				var cz: float = (float(zl + z_shift) + 0.5) * WALL_VOXEL_M.z
				var floor_cut: float = 0.0
				# The run's rearmost layer (away from the open floor) is never carved: the wall never has a hole through it.
				var rearmost: bool = (zl == 0) if floor_side > 0.0 else (zl == nz - 1)
				for c: Dictionary in carves:
					if rearmost:
						break
					if cx > c["xlo"] and cx < c["xhi"] and cz > c["zlo"] and cz < c["zhi"]:
						floor_cut = maxf(floor_cut, c["h"])
				for y: int in column:
					if (float(y) + 0.5) * WALL_VOXEL_M.y < floor_cut:
						continue
					voxels[Vector3i(x, y, zl + z_shift)] = _wall_tone(y, jitter, y == column - 1, s, x, zl)
		runs.append({ "voxels": voxels })
		cut = next_cut
	return runs


## One wall voxel's colour: its band, speckled; the top band and the top cell in a rock tone, not salt white.
static func _wall_tone(y: int, jitter: int, is_top: bool, s: int, x: int, z: int) -> Color:
	var band: int = wall_band(y, jitter)
	var base: Color = BANDS[band]
	if band == BANDS.size() - 1 or is_top:
		base = WALL_CAP.lerp(BANDS[band], 0.25 if VoxelRock.hash_int(s, x, z, 17) % 10 == 0 else 0.0)
	var f: float = 0.92 + float(VoxelRock.hash_int(s, x * 7 + y, z, 18) % 17) * 0.01
	return Color(clampf(base.r * f, 0.0, 1.0), clampf(base.g * f, 0.0, 1.0), clampf(base.b * f, 0.0, 1.0), 1.0)


## The fallen strata blocks at the wall's foot as { "cells": Vector3i, "colour", "salt", "at" }
## (`at` in the wall's own space), left out where `allow` (given the world x, z of the block's
## middle) says no. Spaced along the wall by the seed.
static func fallen_plan(at: Vector3, size: Vector2, world_seed: int, salt: int, floor_side: float, allow: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s: int = world_seed * 31 + salt
	var step: float = 3.2
	var count: int = maxi(1, int(size.x / step))
	for i: int in count:
		var h: int = VoxelRock.hash_int(s, i, 7, 296)
		if h % 5 == 0:
			continue  # a gap now and then
		var cells := Vector3i(2 + h % 3, 1 + (h / 5) % 2, 2 + (h / 11) % 2)
		var dims: Vector3 = Vector3(cells) * WALL_VOXEL_M
		var lx: float = (float(i) + 0.15 + float((h / 3) % 70) / 100.0) * step - size.x * 0.5
		lx = clampf(lx, -size.x * 0.5 + dims.x * 0.5, size.x * 0.5 - dims.x * 0.5)  # never past the wall's ends
		# Hugging the wall's foot, inside the old footprint: the wall's nominal face is a map-cell edge, and the
		# block stays on the wall's side of it (the faces step in, so it shows in front of the notches).
		var outer: float = size.y * 0.5 - 0.1
		var lz: float = floor_side * (outer - dims.z * 0.5)
		var world := Vector2(at.x + lx, at.z + lz)
		# The whole block's footprint must be allowed, not just its middle.
		var ok: bool = true
		if allow.is_valid():
			for dx: float in [-0.55, 0.55]:
				for dz: float in [-0.55, 0.55]:
					if not bool(allow.call(world + Vector2(dx * dims.x, dz * dims.z))):
						ok = false
		if not ok:
			continue
		var band: int = VoxelRock.hash_int(s, i, 8, 296) % (BANDS.size() - 1)
		out.append({
			"cells": cells,
			"colour": BANDS[band].lerp(TALUS_DARK, 0.25),
			"salt": 40 + i,
			"at": Vector3(lx, dims.y * 0.5, lz),
		})
	return out


## A talus heap at a wall's foot, `width_m` across: scree that thins out over the floor, with a few
## boulders sunk in it (visual only; the rover's shelter is VallesDepth.sheltered, by the map).
## `wall_side` is the wall's side of `at`: -1 at a lower z, 1 at a higher one.
static func add_talus(parent: Node3D, at: Vector3, width_m: float = 4.0, salt: int = 0, wall_side: float = -1.0) -> Node3D:
	var heap := Node3D.new()
	heap.name = "Talus"
	heap.position = at
	parent.add_child(heap)
	var scree := MeshInstance3D.new()
	scree.name = "Scree"
	scree.mesh = CaveRocks.scree(hash_int(roundi(at.x * 2.0), salt, 31) % CaveRocks.HEAPS, TALUS_TONES, TALUS_DUST)
	scree.scale.x = width_m / CaveRocks.HEAP_WIDTH_M
	if wall_side > 0.0:
		scree.rotation.y = PI
	heap.add_child(scree)
	return heap


## A post of the canyon's banded rock, `height` tall: one short column per band.
static func add_banded_post(parent: Node3D, at: Vector3, height: float) -> Node3D:
	var post := Node3D.new()
	post.name = "BandedPost"
	post.position = at
	parent.add_child(post)
	if CuteNearLook.add_post(post, height):
		return post
	var band_h: float = height / float(BANDS.size())
	for index: int in BANDS.size():
		post.add_child(TunnelLook.part(
			TunnelLook.box(Vector3(0.5, band_h, 0.5)),
			Vector3(0.0, band_h * (float(index) + 0.5), 0.0),
			rock_mat(BANDS[index])
		))
	return post


## A layered core standing on end: one cylinder per band, bottom to top (visual only).
static func add_core(parent: Node3D, at: Vector3) -> Node3D:
	var core := Node3D.new()
	core.name = "CoreSample"
	core.position = at
	parent.add_child(core)
	for index: int in BANDS.size():
		core.add_child(TunnelLook.part(TunnelLook.cylinder(0.12, 0.2), Vector3(0.0, 0.1 + 0.2 * float(index), 0.0), rock_mat(BANDS[index], 0.6)))
	return core


## Adds a salt-white cap and band-coloured footplates to NoticeSign without altering its base
## structure, position or label.
static func add_sign_trim(board: Node3D) -> void:
	board.add_child(TunnelLook.part(TunnelLook.box(Vector3(2.14, 0.07, 0.26)), Vector3(0.0, 1.75, 0.0), rock_mat(SALT_WHITE, 0.7)))
	for x: float in [-0.82, 0.82]:
		board.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.36, 0.05, 0.36)), Vector3(x, 0.025, 0.0), rock_mat(SHALE_RUST, 0.8)))

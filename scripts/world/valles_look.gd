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
## The cell (x, y, z in m) that fallen blocks are measured in, three cells a band, and how far a
## shelf may stand out onto the floor.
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


## A canyon wall of layered rock (VallesStrata) along `size.x`, with a few fallen strata blocks at
## its foot. Visual only (no collision); the shape stays inside its footprint (x by `size.x`, z from
## -size.y/2 to size.y/2 + WALL_OFFSET_M) and is built from the world seed alone (no global RNG), so
## host and guest draw the same wall. `floor_side` is +1 when the open floor is on the +z side and
## -1 on the other; `allow` (xz -> bool) may veto a fallen block.
## Direct children: the "Run" meshes, then one "Fallen" node.
static func add_band_wall(parent: Node3D, at: Vector3, size: Vector2, height: float = WALL_HEIGHT_M, world_seed: int = 0, salt: int = 0, floor_side: float = 1.0, allow: Callable = Callable()) -> Node3D:
	var wall := Node3D.new()
	wall.name = "BandWall"
	wall.position = at
	parent.add_child(wall)
	var fallen_blocks: Array[Dictionary] = fallen_plan(at, size, world_seed, salt, floor_side, allow)
	VallesStrata.build(wall, size, height, world_seed, salt, floor_side, fallen_blocks)
	return wall


## The band at height cell `y`, the boundary pushed up or down a cell by `jitter`.
static func wall_band(y: int, jitter: int) -> int:
	return clampi((y + jitter) / WALL_BAND_CELLS, 0, BANDS.size() - 1)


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
	board.add_child(TunnelLook.part(FarCampArt.trim(Vector3(2.14, 0.07, 0.26)), Vector3(0.0, 1.75, 0.0), rock_mat(SALT_WHITE, 0.7)))
	for x: float in [-0.82, 0.82]:
		board.add_child(TunnelLook.part(FarCampArt.trim(Vector3(0.36, 0.05, 0.36)), Vector3(x, 0.025, 0.0), rock_mat(SHALE_RUST, 0.8)))

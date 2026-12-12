class_name PolarLook
extends RefCounted
## The Polar Caps' look: a whiter palette than the Ice Caves', layered ice and snow, and
## primitive-mesh builders for a stack of ice layers, a spire and the old-climate core rack at the
## spiral's centre. Primitives only, no art files; never mutates TunnelLook's cached materials.
## Every colour, size and hash choice is a [PLACEHOLDER].

const SNOW_WHITE := Color(0.96, 0.98, 1.0)
const ICE_WHITE := Color(0.86, 0.93, 0.97)
const ICE_PALE_BLUE := Color(0.70, 0.84, 0.93)
const ICE_DEEP_BLUE := Color(0.46, 0.62, 0.78)
const DUST_GREY := Color(0.62, 0.66, 0.70)
const CORE_AMBER := Color(0.98, 0.78, 0.42)
const FLOOR_SNOW := Color(0.84, 0.90, 0.95)
const LAYER_TONES: Array[Color] = [ICE_WHITE, ICE_PALE_BLUE, SNOW_WHITE, DUST_GREY, ICE_DEEP_BLUE]
const ROCK_ROUGHNESS: float = 0.35
const ICE_ALPHA: float = 0.86


## Deterministic integer hash from coordinates and salt (no global RNG) [PLACEHOLDER].
static func hash_int(x: int, y: int, salt: int = 0) -> int:
	return IceLook.hash_int(x, y, salt)


## A fresh (uncached) glossy ice material.
static func ice_mat(color: Color, alpha: float = 1.0, roughness: float = 0.25) -> StandardMaterial3D:
	return IceLook.ice_mat(color, roughness, alpha)


## A stack of ice layers `size` wide and deep, `height` tall, each layer a slab of a different tone
## and a little out of true with the one below it, like a cut face of the cap. Visual only; stand
## it off the walk, never on the stem or the troughs' middle.
static func add_ice_layers(parent: Node3D, at: Vector3, size: Vector2, height: float, salt: int = 0) -> Node3D:
	var stack := Node3D.new()
	stack.name = "IceLayers"
	stack.position = at
	parent.add_child(stack)
	var layers: int = 4
	var thick: float = height / float(layers)
	for i: int in layers:
		var h: int = hash_int(roundi(at.x * 2.0), roundi(at.z * 2.0), 61 + salt + i)
		var shrink: float = 1.0 - 0.07 * float(i) - float(h % 7) * 0.01
		stack.add_child(TunnelLook.part(
			TunnelLook.box(Vector3(size.x * shrink, thick * 0.94, size.y * shrink)),
			Vector3(float(h % 5 - 2) * 0.05, thick * (float(i) + 0.5), float((h / 5) % 5 - 2) * 0.05),
			ice_mat(LAYER_TONES[(h / 3) % LAYER_TONES.size()], ICE_ALPHA)
		))
	return stack


## A spire's snow base, and the floor footprint it takes (the base and a margin), which the trail
## (ZoneTrails) routes round [PLACEHOLDER].
const SPIRE_BASE_RADIUS_M := 0.7
const SPIRE_FOOTPRINT_M := Vector2(SPIRE_BASE_RADIUS_M * 2.0 + 0.2, SPIRE_BASE_RADIUS_M * 2.0 + 0.2)


## Metres per voxel of a spike [PLACEHOLDER].
const SPIKE_VOXEL_M: float = 0.15


## The voxels of an ice spike `height` tall: a stack of rings that narrow toward the tip, a little
## ragged at the rim, pale ice with the top few layers light blue. Only a function of the arguments
## (`seed_value` comes from the world seed and the spire's place), never the global RNG.
static func spike_voxels(height: float, base_radius: float, seed_value: int) -> Dictionary[Vector3i, Color]:
	var voxels: Dictionary[Vector3i, Color] = {}
	var layers: int = maxi(4, roundi(height / SPIKE_VOXEL_M))
	var reach: int = ceili(base_radius / SPIKE_VOXEL_M) + 1
	for y: int in layers:
		var t: float = float(y) / float(layers)
		var ring: float = base_radius * pow(1.0 - t, 1.25) + SPIKE_VOXEL_M * 0.4
		for x: int in range(-reach, reach + 1):
			for z: int in range(-reach, reach + 1):
				var h: int = VoxelRock.hash_int(x, y, z, seed_value)
				var d: float = Vector2(float(x), float(z)).length() * SPIKE_VOXEL_M
				var wobble: float = (float(h % 5) - 2.0) * 0.03
				if d > ring + wobble and not (x == 0 and z == 0):
					continue
				var tone: Color = ICE_WHITE.lerp(ICE_PALE_BLUE, 0.5 * t + float(h % 7) * 0.03)
				if y >= layers - 3:
					tone = ICE_PALE_BLUE.lerp(ICE_DEEP_BLUE, 0.25 + float(h % 4) * 0.1)
				elif y < 2:
					tone = SNOW_WHITE
				voxels[Vector3i(x, y, z)] = tone
	return voxels


## A tall ice spire as a voxel spike: a stack of narrowing rings on a snow base, a little
## light-blue at the tip. Its place (the cell) never moves; `world_seed` varies only its shape
## (width, ragged rim, turn). Visual only.
static func add_spire(parent: Node3D, at: Vector3, height: float, salt: int = 0, world_seed: int = 0) -> Node3D:
	var spire := Node3D.new()
	spire.name = "IceSpire"
	spire.position = at
	parent.add_child(spire)
	var h: int = hash_int(roundi(at.x * 2.0), roundi(at.z * 2.0), 67 + salt + world_seed * 31)
	var base_radius: float = 0.45 + float(h % 5) * 0.05
	var mesh: ArrayMesh = VoxelRock.mesh_from(spike_voxels(height, base_radius, h), Vector3.ONE * SPIKE_VOXEL_M)
	mesh.surface_set_material(0, VoxelRock.material())
	var spike := MeshInstance3D.new()
	spike.name = "Spike"
	spike.mesh = mesh
	# mesh_from centres the box on the origin: lift it onto the floor (its x/z centre stays on the cell).
	spike.position = Vector3(0.0, mesh.get_aabb().size.y * 0.5, 0.0)
	spike.rotation_degrees = Vector3(0.0, float((h / 5) % 90), 0.0)
	spire.add_child(spike)
	spire.add_child(TunnelLook.part(TunnelLook.cylinder(SPIRE_BASE_RADIUS_M, 0.12), Vector3(0.0, 0.06, 0.0), ice_mat(SNOW_WHITE, 0.95, 0.5)))
	return spire


## The core rack at the spiral's centre: a frame holding a row of old-climate ice cores, each a
## clear tube with an amber band for the year it records. Visual only [PLACEHOLDER].
static func add_core_rack(parent: Node3D, at: Vector3) -> Node3D:
	var rack := Node3D.new()
	rack.name = "CoreRack"
	rack.position = at
	parent.add_child(rack)
	var steel: StandardMaterial3D = IceLook.matte_mat(IceLook.DRILL_STEEL, 0.6)
	rack.add_child(TunnelLook.part(TunnelLook.box(Vector3(2.0, 0.08, 0.5)), Vector3(0.0, 0.04, 0.0), steel))
	rack.add_child(TunnelLook.part(TunnelLook.box(Vector3(2.0, 0.06, 0.5)), Vector3(0.0, 1.2, 0.0), steel))
	for i: int in 5:
		var x: float = -0.8 + 0.4 * float(i)
		rack.add_child(TunnelLook.part(TunnelLook.cylinder(0.09, 1.1), Vector3(x, 0.65, 0.0), ice_mat(ICE_WHITE, 0.7, 0.12)))
		rack.add_child(TunnelLook.part(TunnelLook.cylinder(0.095, 0.08), Vector3(x, 0.4 + 0.12 * float(i % 3), 0.0), IceLook.glow_mat(CORE_AMBER, 0.8)))
	return rack


## A drift of snow on the floor at `at`: three low, overlapping, uneven pale mounds (not one flat
## disc) [PLACEHOLDER]. Visual only.
static func add_snow_drift(parent: Node3D, at: Vector3, radius: float) -> Node3D:
	var drift := Node3D.new()
	drift.name = "SnowDrift"
	drift.position = at
	parent.add_child(drift)
	var mat: Material = ice_mat(SNOW_WHITE, 1.0, 0.7)
	for part: Array in [[Vector3(0.0, 0.0, 0.0), Vector3(1.5, 0.22, 1.0), 12.0], [Vector3(0.55, 0.0, -0.4), Vector3(0.9, 0.16, 0.7), -25.0], [Vector3(-0.5, 0.0, 0.45), Vector3(0.7, 0.12, 0.55), 40.0]]:
		var size: Vector3 = (part[1] as Vector3) * radius
		var mound: Node3D = TunnelLook.part(TunnelLook.box(size), Vector3((part[0] as Vector3) * radius) + Vector3(0.0, size.y * 0.5, 0.0), mat)
		mound.rotation_degrees.y = float(part[2])
		drift.add_child(mound)
	return drift


## Adds a snow cap and footplates to NoticeSign without altering its base structure, position or label.
static func add_sign_trim(board: Node3D) -> void:
	board.add_child(TunnelLook.part(TunnelLook.box(Vector3(2.14, 0.07, 0.26)), Vector3(0.0, 1.75, 0.0), ice_mat(SNOW_WHITE, 0.96, 0.6)))
	for x: float in [-0.82, 0.82]:
		board.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.36, 0.05, 0.36)), Vector3(x, 0.025, 0.0), ice_mat(ICE_PALE_BLUE, 0.9)))

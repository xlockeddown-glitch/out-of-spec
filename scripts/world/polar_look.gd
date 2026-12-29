class_name PolarLook
extends RefCounted
## The Polar Caps' ice, snow and old-climate core rack.
## Every colour, size and hash choice is a [PLACEHOLDER].

const Forms := preload("res://scripts/world/polar_forms.gd")
const SNOW_WHITE := Color(0.96, 0.98, 1.0)
const ICE_WHITE := Color(0.86, 0.93, 0.97)
const ICE_PALE_BLUE := Color(0.70, 0.84, 0.93)
const ICE_DEEP_BLUE := Color(0.46, 0.62, 0.78)
const DUST_GREY := Color(0.62, 0.66, 0.70)
const CORE_AMBER := Color(0.98, 0.78, 0.42)
const FLOOR_SNOW := Color(0.84, 0.90, 0.95)
const LAYER_TONES: Array[Color] = [ICE_WHITE, ICE_PALE_BLUE, SNOW_WHITE, DUST_GREY, ICE_DEEP_BLUE]
const ROCK_ROUGHNESS: float = 0.35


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
	var key: int = hash_int(roundi(at.x * 2.0), roundi(at.z * 2.0), 61 + salt)
	stack.add_child(Forms.layers(size, height, key))
	return stack


## A spire's snow base, and the floor footprint it takes (the base and a margin), which the trail
## (ZoneTrails) routes round [PLACEHOLDER].
const SPIRE_BASE_RADIUS_M := 0.7
const SPIRE_FOOTPRINT_M := Vector2(SPIRE_BASE_RADIUS_M * 2.0 + 0.2, SPIRE_BASE_RADIUS_M * 2.0 + 0.2)


## The cell stays fixed. Only the cluster varies with the seed.
static func add_spire(parent: Node3D, at: Vector3, height: float, salt: int = 0, world_seed: int = 0) -> Node3D:
	var spire := Node3D.new()
	spire.name = "IceSpire"
	spire.position = at
	parent.add_child(spire)
	var h: int = hash_int(roundi(at.x * 2.0), roundi(at.z * 2.0), 67 + salt + world_seed * 31)
	Forms.spire(spire, height, h)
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
	# A long mound and two small ones against it: where they stand, their size, and their turn.
	for part: Array in [[Vector3(0.0, 0.0, 0.0), 0.9, 12.0], [Vector3(0.6, 0.0, -0.42), 0.55, -25.0], [Vector3(-0.55, 0.0, 0.5), 0.45, 40.0]]:
		var mound: Node3D = TunnelLook.part(CaveHuts.drift(radius), (part[0] as Vector3) * radius, VoxelRock.material())
		mound.scale = Vector3.ONE * float(part[1])
		mound.rotation_degrees.y = float(part[2])
		drift.add_child(mound)
	return drift


## Adds a snow cap and footplates to NoticeSign without altering its base structure, position or label.
static func add_sign_trim(board: Node3D) -> void:
	board.add_child(TunnelLook.part(FarCampArt.trim(Vector3(2.14, 0.07, 0.26)), Vector3(0.0, 1.75, 0.0), ice_mat(SNOW_WHITE, 0.96, 0.6)))
	for x: float in [-0.82, 0.82]:
		board.add_child(TunnelLook.part(FarCampArt.trim(Vector3(0.36, 0.05, 0.36)), Vector3(x, 0.025, 0.0), ice_mat(ICE_PALE_BLUE, 0.9)))


## Use the same clear cells as the dressing and the dashes already laid by the scene.
static func add_floor(parent: Node3D, depth: int, layout: Dictionary, world_seed: int, day: int,
		dashes: Array[Transform3D]) -> void:
	var grid := ZoneTrails.grid_of(PolarDepth.ZONE, depth, layout, world_seed)
	var clear := ZoneScatter.zone_keep_clear(PolarDepth.ZONE, depth, layout, world_seed, day)
	if depth == 0:
		clear[PolarCrawl.HUB_HATCH_CELL] = true
	var trail: Array[Rect2] = []
	for dash: Transform3D in dashes:
		var box: AABB = dash * AABB(-Vector3.ONE * 0.5, Vector3.ONE)
		trail.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(0.14))
	var banks: Array[Transform3D] = []
	var ice: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash_int(world_seed, depth, 643)
	for cell: Vector2i in ZoneScatter.floor_cells(grid):
		if clear.has(cell):
			continue
		var at: Vector3 = TunnelRock.at_in(grid, cell)
		if TunnelRock.POOL.grow(TunnelRock.CELL_M).has_point(Vector2(at.x, at.z)):
			continue
		var wall := Vector3.ZERO
		for side: Vector2i in ZoneTrails.SIDES:
			if not ZoneTrails.is_floor(grid, cell + side):
				wall = Vector3(side.x, 0.0, side.y)
				break
		var bank: bool = wall != Vector3.ZERO and rng.randf() < 0.56
		if not bank and rng.randf() > 0.30:
			continue
		var places: Array[Transform3D] = banks if bank else ice
		# At most 120 patches of 96 triangles each.
		if places.size() >= (80 if bank else 40):
			continue
		var turn: float = atan2(wall.x, wall.z) if bank else rng.randf_range(-0.5, 0.5)
		var size := Vector3(rng.randf_range(1.18, 1.50), 0.08, rng.randf_range(0.64, 0.92))
		if bank:
			at += wall * 1.27
		else:
			size.y = 0.021
			size.z += 0.24
		at.y = -0.002
		var basis := Basis(Vector3.UP, turn) * Basis.from_scale(size)
		var half: Vector3 = basis.x.abs() + basis.z.abs()
		var area := Rect2(at.x - half.x, at.z - half.z, half.x * 2.0, half.z * 2.0)
		if not trail.any(func(dash: Rect2) -> bool: return dash.intersects(area)):
			places.append(Transform3D(basis, at))
	_draw_floor(parent, banks, true)
	_draw_floor(parent, ice, false)


static func _draw_floor(parent: Node3D, places: Array[Transform3D], bank: bool) -> void:
	if places.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = Forms.patch(bank)
	multi.instance_count = places.size()
	for i: int in places.size():
		multi.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.name = "SnowBanks" if bank else "IcePatches"
	node.multimesh = multi
	node.set_meta(&"places", places)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

class_name OlympusLook
extends RefCounted
## The Olympus Mons caves' look: named lava-tube palette constants, a deterministic coordinate
## hash, and primitive-mesh builders for a shaft of skylight, huge breakdown blocks, a basalt
## pillar and the notice board's trim. Primitives only, no art files; never mutates TunnelLook's
## cached materials. Every colour, size and hash choice is a [PLACEHOLDER].

const BASALT_BLACK := Color(0.12, 0.11, 0.12)
const BASALT_GREY := Color(0.30, 0.29, 0.30)
const CRUST_BROWN := Color(0.36, 0.26, 0.20)
const EMBER_ORANGE := Color(0.92, 0.46, 0.16)
const EMBER_PALE := Color(0.98, 0.78, 0.56)
const SKY_LIGHT := Color(0.96, 0.92, 0.80)
const SULFUR_YELLOW := Color(0.82, 0.72, 0.28)
const FLOOR_ASH := Color(0.22, 0.20, 0.20)
const BLOCK_TONES: Array[Color] = [BASALT_BLACK, BASALT_GREY, CRUST_BROWN]
## The rounded rock in the same order, light enough to show its faces against the orange floor.
const STONE_TONES: Array[Color] = [Color(0.27, 0.22, 0.24), Color(0.40, 0.33, 0.33), Color(0.47, 0.30, 0.23)]
const BLOCK_DUST := Color(0.72, 0.42, 0.31)
const ROCK_ROUGHNESS: float = 0.95
## The shaft's height and radius, in metres: a hole in a roof high above the hall.
const SHAFT_HEIGHT_M: float = 16.0
const SHAFT_RADIUS_M: float = 2.6
const SHAFT_ALPHA: float = 0.29
## The pool of light on the floor (kept faint so a find lying in it still reads).
const POOL_ALPHA: float = 0.22
const SHAFT_LIGHT_ENERGY: float = 3.0
const SHAFT_LIGHT_RANGE_M: float = 22.0


## Deterministic integer hash from coordinates and salt (no global RNG) [PLACEHOLDER].
static func hash_int(x: int, y: int, salt: int = 0) -> int:
	var h: int = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	h = ((h >> 16) ^ h) * 73244475  # the usual 0x45d9f3b integer-hash multiplier, as a decimal
	return absi((h >> 16) ^ h)


## A fresh (uncached) matte rock material.
static func rock_mat(color: Color, roughness: float = ROCK_ROUGHNESS) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


## A shaft of light standing on the floor at `at`: a pale, soft beam from the floor to the
## hole in the roof, a warm light at its foot and a pool of light on the floor. Visual only.
static func add_skylight(parent: Node3D, at: Vector3) -> Node3D:
	var shaft := Node3D.new()
	shaft.name = "Skylight"
	shaft.position = at
	parent.add_child(shaft)
	# Slice 297: the beam never writes depth, so it cannot hide a find or its label behind it.
	SkyShaft.add_to(shaft, SKY_LIGHT, SHAFT_RADIUS_M, SHAFT_HEIGHT_M, SHAFT_ALPHA, POOL_ALPHA, 18)
	var light := OmniLight3D.new()
	light.name = "SkylightLamp"
	light.light_color = SKY_LIGHT
	light.light_energy = SHAFT_LIGHT_ENERGY
	light.omni_range = SHAFT_LIGHT_RANGE_M
	light.position = Vector3(0.0, 4.0, 0.0)
	shaft.add_child(light)
	return shaft


## A huge breakdown block with a slab on its shoulder and small rubble round its foot. Grid-aligned blocks
## use the depth grid's colliders and stand square on its cells.
static func add_breakdown_block(parent: Node3D, at: Vector3, size: Vector3, salt: int = 0, grid_aligned: bool = false) -> Node3D:
	var block := Node3D.new()
	block.name = "BreakdownBlock"
	block.position = at
	parent.add_child(block, true)
	var h: int = hash_int(roundi(at.x * 2.0), roundi(at.z * 2.0), 71 + salt)
	var yaw: float = 0.0 if grid_aligned else block_yaw(at, salt)
	var main := MeshInstance3D.new()
	main.mesh = CaveRocks.block(size, _block_tones(h), BLOCK_DUST, h)
	main.name = "BlockRock"
	main.position = Vector3(0.0, size.y * 0.5, 0.0)
	main.rotation_degrees = Vector3(0.0, yaw, 0.0)
	block.add_child(main)
	if not grid_aligned:
		var body := StaticBody3D.new()
		body.name = "BlockBody"
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(0.0, size.y * 0.5, 0.0)
		body.rotation_degrees = Vector3(0.0, yaw, 0.0)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		block.add_child(body)
	var slab := MeshInstance3D.new()
	slab.name = "LeanRock"
	slab.mesh = CaveRocks.block_rubble(size, _block_tones(h), BLOCK_DUST, h)
	slab.rotation_degrees.y = yaw
	block.add_child(slab)
	return block


## How far a block that is off the grid is turned, in degrees.
static func block_yaw(at: Vector3, salt: int) -> float:
	return float(hash_int(roundi(at.x * 2.0), roundi(at.z * 2.0), 71 + salt) % 90)


## The hall's fallen blocks under `world_seed`, each { "at", "size", "salt" }: what is drawn,
## what stops a walker and what the host holds a guest to.
static func hub_blocks(world_seed: int) -> Array[Dictionary]:
	var grid: PackedStringArray = OlympusDepth.hub_grid_for(world_seed)
	var out: Array[Dictionary] = []
	for entry: Array in OlympusDepth.plan_for(world_seed)["blocks"]:
		out.append({ "at": TunnelRock.at_in(grid, entry[0]), "size": entry[1], "salt": out.size() * 5 })
	return out


## True if `at` is nearer than `clear_m` to the footprint of a hall block's collider. A negative
## `clear_m` asks for that far inside it.
static func in_hub_block(world_seed: int, at: Vector3, clear_m: float) -> bool:
	for block: Dictionary in hub_blocks(world_seed):
		var centre: Vector3 = block["at"]
		var size: Vector3 = block["size"]
		var local: Vector3 = (at - centre).rotated(Vector3.UP, -deg_to_rad(block_yaw(centre, block["salt"])))
		var past := Vector2(absf(local.x) - size.x * 0.5, absf(local.z) - size.z * 0.5)
		var apart: float = past.max(Vector2.ZERO).length() + minf(maxf(past.x, past.y), 0.0)
		if apart < clear_m:
			return true
	return false


## The block's strata: its own tone first, then the other two, so layers and speckle stay in the cave's palette.
static func _block_tones(h: int) -> Array[Color]:
	var out: Array[Color] = []
	for i: int in STONE_TONES.size():
		out.append(STONE_TONES[(h + i) % STONE_TONES.size()])
	return out


## A small beacon a player left on the floor at `at`: a dark post with an ember-lit cap and a pale
## foot ring. Visual only [PLACEHOLDER].
static func add_marker_beacon(parent: Node3D, at: Vector3) -> Node3D:
	var beacon := Node3D.new()
	beacon.name = "MarkerBeacon"
	beacon.position = at
	parent.add_child(beacon)
	beacon.add_child(TunnelLook.part(TunnelLook.cylinder(0.35, 0.06), Vector3(0.0, 0.03, 0.0), rock_mat(EMBER_PALE)))
	beacon.add_child(TunnelLook.part(TunnelLook.cylinder(0.08, 1.1), Vector3(0.0, 0.55, 0.0), rock_mat(BASALT_GREY)))
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = EMBER_ORANGE
	cap_mat.emission_enabled = true
	cap_mat.emission = EMBER_ORANGE
	cap_mat.emission_energy_multiplier = 1.5
	beacon.add_child(TunnelLook.part(TunnelLook.sphere(0.16), Vector3(0.0, 1.2, 0.0), cap_mat))
	return beacon


## A basalt pillar `height` tall, with an ember-lit band near its top (visual only).
static func add_pillar(parent: Node3D, at: Vector3, height: float) -> Node3D:
	var post := Node3D.new()
	post.name = "BasaltPillar"
	post.position = at
	parent.add_child(post)
	post.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.7, height, 0.7)), Vector3(0.0, height * 0.5, 0.0), rock_mat(BASALT_GREY)))
	post.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.76, 0.2, 0.76)), Vector3(0.0, height - 0.5, 0.0), rock_mat(EMBER_ORANGE, 0.6)))
	return post


## Adds a cap and footplates to NoticeSign without altering its base structure, position or label.
static func add_sign_trim(board: Node3D) -> void:
	board.add_child(TunnelLook.part(FarCampArt.trim(Vector3(2.14, 0.07, 0.26)), Vector3(0.0, 1.75, 0.0), rock_mat(EMBER_ORANGE, 0.7)))
	for x: float in [-0.82, 0.82]:
		board.add_child(TunnelLook.part(FarCampArt.trim(Vector3(0.36, 0.05, 0.36)), Vector3(x, 0.025, 0.0), rock_mat(CRUST_BROWN, 0.8)))

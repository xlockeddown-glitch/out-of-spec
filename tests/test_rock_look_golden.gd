extends RefCounted
## The rocks must look the same on every PC of a co-op farm: each PC builds them
## locally from the farm's seed, so the salt (hash of the kind), the placement and
## the voxel geometry are pinned to stored values. A change here changes every rock in
## every existing farm: change the golden values only on purpose.

## hash(kind) is VoxelLook's salt for the kind.
const SALTS: Dictionary = { "boulder": 2264506322, "fallen_slab": 3437880760, "broken_ledge": 413269638, "basalt_block": 62987846, "flow_ridge": 354759207, "frost_boulder": 1966453535, "frost_slab": 3419473364 }
## Digest of BigScatter.props(seed), as a farm on that seed has them (not round seed 0's rocks).
const PLACEMENT: Dictionary = { 1: "13b4f2ccd49a6f9e", 11: "2a1b7003b2dc238c", 2024: "4ed79271ecebd167" }  # slice 335: rocks keep off plaza paint and the revised lamp clearances; slice 381: seed 11's ledge on the Marmalade Patch went; slice 389: seed 2024's boulder at (-10, 26) gave way to RockC, which left the river pump's ground; slice 510: one rock each of seeds 11 and 2024 stood on Burrow End's site; slice 776: Bram's drive took a Badlands lamp's place, so the lamps, the wind sock and a beacon shifted along, and one seed 1 block went from (42, -6) to (42, -2)
## Digest of the block mesh of each recipe at its own size.
const MESHES: Dictionary = { "boulder": "1:31456789363bb66ebd4101", "fallen_slab": "1:cf2a105ce5e1809d1da6ea", "broken_ledge": "1:8f827a7471cdbe64d0faf3", "basalt_block": "1:9f0199d49f43669464209d", "flow_ridge": "1:1b89f674b2eabbe940613d", "frost_boulder": "1:ee69938102fabb2fa6b219", "frost_slab": "1:3083b42967d2ace2c6c92e" }
const SEEDS: Array[int] = [1, 11, 2024]


static func placement_digest(world_seed: int) -> String:
	var lines := PackedStringArray()
	for prop: Dictionary in BigScatter.props(world_seed):
		var at: Vector2 = prop["at"]
		var size: Vector3 = prop["size"]
		var cells: Array = []
		for cell: Vector2i in prop["cells"]:
			cells.append("%d,%d" % [cell.x, cell.y])
		lines.append("%s|%.3f,%.3f|%.3f,%.3f,%.3f|%s" % [prop["kind"], at.x, at.y, size.x, size.y, size.z, ";".join(cells)])
	return "\n".join(lines).sha256_text().left(16)


static func mesh_digest(kind: StringName) -> String:
	var size := Vector3(BigScatter.RECIPES[kind][0])
	var capped: bool = kind == &"frost_boulder" or kind == &"frost_slab"
	var mesh: ArrayMesh = VoxelLook.block_mesh(size, BigScatter.RECIPES[kind][1], kind, capped)
	var bytes := PackedByteArray()
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		bytes.append_array(PackedVector3Array(arrays[Mesh.ARRAY_VERTEX]).to_byte_array())
		var colors: Variant = arrays[Mesh.ARRAY_COLOR]
		if colors != null:
			bytes.append_array(PackedColorArray(colors).to_byte_array())
	return ("%d:" % mesh.get_surface_count() + Marshalls.raw_to_base64(bytes).sha256_text()).left(24)


func test_the_salt_is_the_same_for_a_string_and_a_string_name() -> String:
	for kind: StringName in BigScatter.RECIPES:
		var as_text: String = str(kind)
		if hash(as_text) != hash(kind):
			return "hash(String) %d differs from hash(StringName) %d for %s" % [hash(as_text), hash(kind), kind]
	return ""


func test_the_salts_are_pinned() -> String:
	for kind: StringName in BigScatter.RECIPES:
		if not SALTS.has(str(kind)):
			return "No golden salt for %s" % kind
		if hash(kind) != int(SALTS[str(kind)]):
			return "The salt of %s is %d, not %d: every rock of every farm would change" % [kind, hash(kind), SALTS[str(kind)]]
	return ""


func test_the_placement_is_pinned() -> String:
	for world_seed: int in SEEDS:
		var digest: String = placement_digest(world_seed)
		if digest != str(PLACEMENT.get(world_seed, "")):
			return "Seed %d places rocks as %s, not %s" % [world_seed, digest, PLACEMENT.get(world_seed, "none")]
	return ""


func test_the_rock_geometry_is_pinned() -> String:
	for kind: StringName in BigScatter.RECIPES:
		var digest: String = mesh_digest(kind)
		if digest != str(MESHES.get(str(kind), "")):
			return "The mesh of %s digests as %s, not %s" % [kind, digest, MESHES.get(str(kind), "none")]
	return ""


func test_a_mesh_is_the_same_built_twice() -> String:
	if mesh_digest(&"boulder") != mesh_digest(&"boulder") or placement_digest(11) != placement_digest(11):
		return "Building twice must give the same rocks"
	return ""


## hash() is Godot's fixed string hash, not a per-run or per-type one; this note stands
## in for a real two-computer run, which no test here can do.

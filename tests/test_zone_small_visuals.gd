extends RefCounted
## Slice 297, small zone visuals: Deimos dust and craters on separate heights and off the walked
## places, Polar Caps voxel ice spikes (seeded, cell unchanged), the Olympus beam that never hides a
## find, and the Olympus scatter block drawn as a voxel block. Display only.


func _winding_error(mesh: Mesh, label: String) -> String:
	if mesh == null or mesh.get_surface_count() == 0:
		return "%s has no mesh." % label
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		return "%s has no triangles." % label
	for t: int in indices.size() / 3:
		var a: int = indices[t * 3]
		var winding: Vector3 = (verts[indices[t * 3 + 1]] - verts[a]).cross(verts[indices[t * 3 + 2]] - verts[a])
		if winding.dot(normals[a]) >= 0.0:
			return "%s has a triangle wound counter-clockwise (drawn inside out)." % label
	return ""


func test_each_dust_disc_has_its_own_height_and_the_craters_sit_above_them_all() -> String:
	var tops: Array[float] = []
	for i: int in MoonPlans.dust(1210).size():
		tops.append(DeimosHub.DUST_BASE_M + DeimosHub.DUST_STEP_M * float(i))
	for i: int in tops.size():
		for j: int in range(i + 1, tops.size()):
			if absf(tops[i] - tops[j]) < 0.001:
				return "Dust discs %d and %d share a top height." % [i, j]
	var highest_dust: float = tops.max()
	for i: int in MoonPlans.craters("deimos", 1210).size():
		var pit_y: float = 0.03 + DeimosHub.CRATER_LIFT_M + DeimosHub.CRATER_STEP_M * float(i)
		if pit_y <= highest_dust + 0.001:
			return "Crater %d is not above the dust (it would shimmer against it)." % i
	return ""


## The lander pad is at (-14, 1), as DeimosHub calls MoonLook.add_lander_pad.
func test_dust_discs_keep_off_the_sites_the_pad_and_the_craters() -> String:
	for world_seed: int in range(0, 12):
		for dust: Vector3 in MoonPlans.dust(world_seed):
			var at := Vector2(dust.x, dust.y)
			for part: String in DeimosHub.DEIMOS_SPOTS:
				var spot: Vector3 = DeimosHub.DEIMOS_SPOTS[part]
				if at.distance_to(Vector2(spot.x, spot.z)) < dust.z + 1.5:
					return "Seed %d: a dust disc at %s covers the %s." % [world_seed, at, part]
			if at.distance_to(Vector2(-14.0, 1.0)) < dust.z + 4.5:
				return "Seed %d: a dust disc at %s covers the landing pad." % [world_seed, at]
			for crater: Vector3 in MoonPlans.craters("deimos", world_seed):
				if at.distance_to(Vector2(crater.x, crater.y)) < dust.z + crater.z:
					return "Seed %d: a dust disc at %s overlaps a crater." % [world_seed, at]
	return ""


func test_a_spike_is_the_same_for_the_same_seed_and_differs_for_another() -> String:
	var a: Dictionary[Vector3i, Color] = PolarLook.spike_voxels(3.0, 0.5, 1210)
	var b: Dictionary[Vector3i, Color] = PolarLook.spike_voxels(3.0, 0.5, 1210)
	if a.size() != b.size() or a.is_empty():
		return "The same seed gave different spikes (%d against %d voxels)." % [a.size(), b.size()]
	for key: Vector3i in a:
		if not b.has(key) or b[key] != a[key]:
			return "The same seed gave a different voxel at %s." % key
	var c: Dictionary[Vector3i, Color] = PolarLook.spike_voxels(3.0, 0.5, 77)
	var differs: bool = c.size() != a.size()
	for key: Vector3i in a:
		if not c.has(key) or c[key] != a[key]:
			differs = true
	return "" if differs else "Two seeds gave the identical spike."


func test_a_spike_stays_on_its_cell_and_is_wound_clockwise() -> String:
	var holder := Node3D.new()
	var at := Vector3(4.0, 0.0, -6.0)
	var spire: Node3D = PolarLook.add_spire(holder, at, 3.0, 5, 1210)
	var spike: MeshInstance3D = spire.get_node_or_null("Spike") as MeshInstance3D
	var err: String = ""
	if spike == null:
		err = "The spire has no voxel spike."
	elif spire.position != at:
		err = "The spire moved off its cell."
	elif spike.position.x != 0.0 or spike.position.z != 0.0:
		err = "The spike is off the spire's centre."
	else:
		err = _winding_error(spike.mesh, "The ice spike")
	if err == "":
		for node: Node in spire.find_children("*", "MeshInstance3D", true, false):
			var mesh_node := node as MeshInstance3D
			if mesh_node.mesh is CylinderMesh and (mesh_node.mesh as CylinderMesh).top_radius < 0.2:
				err = "A smooth cone is still in the spire."
	holder.free()
	return err


func test_the_spire_cells_and_blocked_cells_are_unchanged() -> String:
	# The spire is display only: building it adds no collision or cell data (the SPIRES list is the layout).
	var holder := Node3D.new()
	PolarLook.add_spire(holder, Vector3.ZERO, 3.0, 0, 1210)
	var bodies: int = holder.find_children("*", "CollisionObject3D", true, false).size()
	holder.free()
	return "" if bodies == 0 else "A spire added %d collision bodies." % bodies


func test_the_beam_and_pool_do_not_write_depth_and_stay_see_through() -> String:
	var holder := Node3D.new()
	OlympusLook.add_skylight(holder, Vector3.ZERO)
	var err: String = ""
	var count: int = 0
	for node: Node in holder.find_children("*", "MeshInstance3D", true, false):
		var mat := (node as MeshInstance3D).material_override as StandardMaterial3D
		count += 1
		if mat == null or mat.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_DISABLED or mat.render_priority >= 0:
			err = "The beam or its pool writes depth and can hide a find."
		elif mat.albedo_color.a > 0.3:
			err = "The beam or pool is too opaque (%s)." % mat.albedo_color.a
	holder.free()
	if count < 2:
		return "The skylight has no beam and pool."
	return err


func test_the_olympus_scatter_block_is_a_clockwise_voxel_block_not_a_smooth_box() -> String:
	if &"breakdown_block" not in ZoneScatter.VOXEL_KINDS:
		return "breakdown_block is not drawn as a voxel block."
	var mesh: Mesh = ZoneScatter.voxel_mesh(&"breakdown_block")
	if not (mesh is ArrayMesh):
		return "The block is not a voxel ArrayMesh."
	if mesh is BoxMesh:
		return "A smooth box is left in the Olympus scatter."
	var first: Mesh = ZoneScatter.voxel_mesh(&"breakdown_block")
	if first != mesh:
		return "The voxel block is rebuilt on every call."
	return _winding_error(mesh, "The Olympus scatter block")


func test_the_scatter_draws_the_block_with_the_voxel_mesh() -> String:
	var drawing: MultiMeshInstance3D = ZoneScatter._drawing(&"breakdown_block", [{"kind": &"breakdown_block", "at": Vector2(1.0, 1.0), "yaw": 0.0, "scale_parts": 16}], Vector2i(24, 22), 1.0, VoxelRock.material())
	var mesh: Mesh = drawing.multimesh.mesh if drawing != null and drawing.multimesh != null else null
	var is_box: bool = mesh is BoxMesh
	if drawing != null:
		drawing.free()
	if mesh == null:
		return "The scatter drew no mesh for the block."
	return "A smooth box is still drawn for the Olympus block." if is_box else ""


func _spike_signature(world_seed: int) -> PackedVector3Array:
	var holder := Node3D.new()
	var spire: Node3D = PolarLook.add_spire(holder, Vector3(4.0, 0.0, -6.0), 3.0, 5, world_seed)
	var spike := spire.get_node_or_null("Spike") as MeshInstance3D
	var out := PackedVector3Array()
	if spike != null:
		out = (spike.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		out.append(Vector3(spike.rotation_degrees.y, 0.0, 0.0))
	holder.free()
	return out


func test_the_world_seed_changes_the_spike_and_the_same_seed_repeats_it() -> String:
	var a: PackedVector3Array = _spike_signature(1210)
	if a.is_empty():
		return "The spire built no spike."
	if _spike_signature(1210) != a:
		return "The same world seed built two different spikes."
	if _spike_signature(77) == a:
		return "The world seed does not vary the spike."
	return ""


func test_a_lifted_crater_carries_its_rim_up_with_it() -> String:
	var holder := Node3D.new()
	var flat: MeshInstance3D = MoonLook.add_crater(holder, Vector3(0.0, 2.0, 0.0), 3.0, Color.BLACK, Color.GRAY, 201)
	var lifted: MeshInstance3D = MoonLook.add_crater(holder, Vector3(0.0, 2.0, 0.0), 3.0, Color.BLACK, Color.GRAY, 201, 0.05)
	var err: String = ""
	if flat.get_child_count() == 0 or flat.get_child_count() != lifted.get_child_count():
		err = "The craters have no matching rims."
	elif absf(lifted.position.y - flat.position.y - 0.05) > 0.0001:
		err = "The lift did not raise the crater pit."
	else:
		# The rim boxes are the pit's children, so the pit's lift carries every one of them.
		for i: int in lifted.get_child_count():
			if absf((lifted.get_child(i) as Node3D).position.y - (flat.get_child(i) as Node3D).position.y) > 0.0001:
				err = "A rim box uses the world height, so the lift would double up."
	holder.free()
	return err


func test_the_dust_discs_leave_the_scatter_keep_clear_mask_alone() -> String:
	for world_seed: int in range(0, 12):
		var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear("deimos", 0, {}, world_seed, 0)
		for dust: Vector3 in MoonPlans.dust(world_seed):
			if keep.has(ZoneScatter.moon_cell_of(Vector3(dust.x, 0.0, dust.y))):
				return "Seed %d: the dust disc at (%s, %s) is in the scatter keep-clear mask." % [world_seed, dust.x, dust.y]
	return ""

extends RefCounted
## Slice 291: zone blocks. The Olympus caves breakdown blocks, the belt outpost's drifters and shop
## and the belt claim's rocks and click targets are voxel models, not bare boxes. Collision boxes,
## click boxes and hold positions are unchanged. Every look value is a [PLACEHOLDER].


func _boxes(root: Node) -> Array[String]:
	var found: Array[String] = []
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).mesh is BoxMesh:
			found.append(String(node.name))
	return found


func _off(box: AABB, size: Vector3) -> float:
	return maxf(absf(box.size.x - size.x), maxf(absf(box.size.y - size.y), absf(box.size.z - size.z)))


func test_a_voxel_rock_fills_its_size_and_is_not_a_box() -> String:
	var size := Vector3(5.0, 4.5, 3.0)
	var tones: Array[Color] = [Color(0.2, 0.2, 0.22), Color(0.3, 0.25, 0.2)]
	for style: VoxelRock.Style in [VoxelRock.Style.BLOCK, VoxelRock.Style.ASTEROID]:
		var rock: MeshInstance3D = VoxelRock.rock(size, tones, 7, style)
		var box: AABB = rock.mesh.get_aabb()
		var drawn: bool = rock.mesh is ArrayMesh
		rock.free()
		if not drawn:
			return "A voxel rock is not an ArrayMesh."
		if _off(box, size) > 0.01 or not box.get_center().is_zero_approx():
			return "A voxel rock's drawn size is %s, not the %s asked for." % [box.size, size]
	return ""


func test_a_voxel_rock_is_deterministic_in_its_seed() -> String:
	var tones: Array[Color] = [Color(0.2, 0.2, 0.22), Color(0.3, 0.25, 0.2)]
	for style: VoxelRock.Style in [VoxelRock.Style.BLOCK, VoxelRock.Style.ASTEROID]:
		var x: MeshInstance3D = VoxelRock.rock(Vector3(4, 3, 4), tones, 5, style)
		var y: MeshInstance3D = VoxelRock.rock(Vector3(4, 3, 4), tones, 5, style)
		var ok: bool = x.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] == y.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		x.free()
		y.free()
		if not ok:
			return "The same seed gave different colours."
	var a: MeshInstance3D = VoxelRock.rock(Vector3(4, 3, 4), tones, 99, VoxelRock.Style.ASTEROID)
	var b: MeshInstance3D = VoxelRock.rock(Vector3(4, 3, 4), tones, 99, VoxelRock.Style.ASTEROID)
	var c: MeshInstance3D = VoxelRock.rock(Vector3(4, 3, 4), tones, 100, VoxelRock.Style.ASTEROID)
	var va: Variant = a.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var same: bool = va == b.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var differs: bool = va != c.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	a.free()
	b.free()
	c.free()
	if not same:
		return "The same seed gave two different rocks."
	if not differs:
		return "Two seeds gave the same rock."
	return ""


func test_an_olympus_breakdown_block_is_voxel_with_the_same_collider() -> String:
	var parent := Node3D.new()
	var again := Node3D.new()
	var size := Vector3(6.0, 4.5, 5.0)
	var block: Node3D = OlympusLook.add_breakdown_block(parent, Vector3(3, 0, 4), size, 2)
	var block2: Node3D = OlympusLook.add_breakdown_block(again, Vector3(3, 0, 4), size, 2)
	var result: String = ""
	if not _boxes(block).is_empty():
		result = "A breakdown block still draws a bare BoxMesh: %s." % [_boxes(block)]
	var body: StaticBody3D = block.get_node_or_null("BlockBody") as StaticBody3D
	if result == "" and (body == null or ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size != size):
		result = "The breakdown block's collision box changed."
	var rock: MeshInstance3D = block.get_node_or_null("BlockRock") as MeshInstance3D
	if result == "" and (rock == null or _off(rock.mesh.get_aabb(), size) > 0.01):
		result = "The block's drawn size does not match its collision box."
	if result == "" and block.get_node("BlockRock").rotation != block2.get_node("BlockRock").rotation:
		result = "Block placement is not deterministic."
	parent.free()
	again.free()
	return result


func test_claim_pits_are_shared_only_for_the_same_rock_and_turn() -> String:
	var seen: Array[Mesh] = []
	for pair: Array in [[0, 0], [2, 0], [0, 1], [0, 0]]:
		var at := Vector3(pair[0], 0, 0)
		var rock := BeltClaim.rock_for(at, pair[1])
		var pits := rock.get_node("Pits") as MeshInstance3D
		var plain := BeltLook.asteroid(roundi(at.x * 10.0) + pair[1] * 31, BeltClaim.ROCK_SIZE, BeltClaim.rock_tones())
		var expected := BeltClaim._pits(plain, rock.basis)
		var points: PackedVector3Array = pits.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		seen.append(pits.mesh)
		rock.free()
		if points != expected.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			return "Cached pits moved off the stone."
	if seen.count(seen[0]) != 2 or seen[0] != seen[3] or seen[1] == seen[2]:
		return "A return visit needs the same pits, a different stone or turn its own."
	return ""


func test_the_claim_rock_and_targets_are_voxel_and_fill_their_click_boxes() -> String:
	var rock: Node3D = BeltClaim.rock_for(Vector3(4, 0, 0), 1)
	var rock2: Node3D = BeltClaim.rock_for(Vector3(4, 0, 0), 1)
	var result: String = ""
	var mesh: Mesh = (rock as MeshInstance3D).mesh
	if mesh is BoxMesh:
		result = "The claim rock is still a box."
	elif _off(mesh.get_aabb(), BeltClaim.ROCK_SIZE) > 0.01:
		result = "The claim rock does not fill ROCK_SIZE."
	elif mesh.get_aabb() != (rock2 as MeshInstance3D).mesh.get_aabb():
		result = "The claim rock is not deterministic."
	rock.free()
	rock2.free()
	if result != "":
		return result
	for part: String in ["Grip", "Sample", "Hatch", "Drop", "Station", "Other"]:
		var size := Vector3(0.65, 0.5, 0.65) if part == "Sample" else Vector3(0.85, 0.35, 0.85)
		var model: MeshInstance3D = BeltClaim.target_model(part, size, BeltClaim.GRIP_COLOUR) as MeshInstance3D
		var bare: bool = model.mesh is BoxMesh
		var off: float = _off(model.mesh.get_aabb(), size)
		model.free()
		if bare:
			return "The %s is a bare box." % part
		if off > 0.1:
			return "The %s draws off its click size by %.2f m." % [part, off]
	return ""


func test_the_belt_hub_drifters_are_voxel_and_the_pad_box_is_gone() -> String:
	var hub: BeltHub = (load(SceneSwitcher.BELT_SCENE) as PackedScene).instantiate() as BeltHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	var result: String = ""
	var drifters: Array[Node] = hub.find_children("Drifter*", "MeshInstance3D", true, false)
	if drifters.is_empty():
		result = "The belt hub has no drifters."
	for node: Node in drifters:
		if (node as MeshInstance3D).mesh is BoxMesh:
			result = "A belt drifter is still a box."
	if result == "" and hub.find_child("DockPad", true, false) != null:
		result = "The grey DockPad box is still there."
	var dressing: Node = hub.find_child("DeckDressing", true, false)
	if result == "" and dressing == null:
		result = "The belt hub has no ground dressing."
	if result == "" and not dressing.find_children("*", "StaticBody3D", true, false).is_empty():
		result = "The ground dressing added collision."
	if result == "" and hub.find_children("*", "StaticBody3D", true, false).is_empty():
		result = "The belt hub lost its collision."
	(Engine.get_main_loop() as SceneTree).root.remove_child(hub)
	hub.free()
	return result


## Godot's front faces are clockwise: every triangle's winding normal must point against its stored normal.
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
		var b: int = indices[t * 3 + 1]
		var c: int = indices[t * 3 + 2]
		var winding: Vector3 = (verts[b] - verts[a]).cross(verts[c] - verts[a])
		if winding.dot(normals[a]) >= 0.0:
			return "%s has a triangle wound counter-clockwise (drawn inside out)." % label
	return ""


func test_every_voxel_triangle_is_wound_clockwise_against_its_normal() -> String:
	var tones: Array[Color] = [Color(0.2, 0.2, 0.22), Color(0.3, 0.25, 0.2)]
	for style: VoxelRock.Style in [VoxelRock.Style.BLOCK, VoxelRock.Style.ASTEROID]:
		var rock: MeshInstance3D = VoxelRock.rock(Vector3(4, 3, 4), tones, 3, style)
		var err: String = _winding_error(rock.mesh, "A rock (style %d)" % style)
		rock.free()
		if err != "":
			return err
	for kind: String in ["grip", "find", "hatch", "drop", "station", "gate", "counter", "gear"]:
		var prop: MeshInstance3D = VoxelRock.prop(kind, Vector3(1.0, 0.6, 0.8), Color(0.6, 0.5, 0.3))
		var err: String = _winding_error(prop.mesh, "The %s prop" % kind)
		prop.free()
		if err != "":
			return err
	return ""


func test_the_voxel_material_culls_back_faces_and_reads_colours_as_srgb() -> String:
	var mat: StandardMaterial3D = VoxelRock.material()
	if mat.cull_mode != BaseMaterial3D.CULL_BACK:
		return "The voxel material must keep back-face culling (the winding is what makes it solid)."
	if not mat.vertex_color_is_srgb:
		return "Voxel vertex colours must be read as sRGB or every model draws washed out."
	return ""


func test_a_single_voxel_has_every_triangle_facing_outward() -> String:
	var voxels: Dictionary[Vector3i, Color] = { Vector3i.ZERO: Color.WHITE }
	var mesh: ArrayMesh = VoxelRock.mesh_from(voxels, Vector3.ONE)
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.size() != 36:
		return "A lone voxel should have 12 triangles, got %d." % (indices.size() / 3)
	for t: int in indices.size() / 3:
		var a: Vector3 = verts[indices[t * 3]]
		var b: Vector3 = verts[indices[t * 3 + 1]]
		var c: Vector3 = verts[indices[t * 3 + 2]]
		# Clockwise from outside: the right-hand cross product points inward, at the box centre (origin).
		if (b - a).cross(c - a).dot(-(a + b + c) / 3.0) <= 0.0:
			return "A lone voxel's triangle %d faces inward." % t
	return ""

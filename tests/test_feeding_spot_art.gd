extends RefCounted

const HOMES: Array[String] = ["scrub", "gulch", "plateau_rim"]
const GROUPS: Array[String] = ["dome_hen", "dome_rabbit", "dome_goat"]


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child: Node in node.get_children():
		_collect_meshes(child, out)


func _world_transform_in(node: Node3D, root: Node3D) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			xform = (cur as Node3D).transform * xform
		cur = cur.get_parent()
	return xform


func _mesh_triangles(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var total: int = 0
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if not indices.is_empty():
			total += indices.size() / 3
		else:
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			total += verts.size() / 3
	return total


func _layout_signature(root: Node3D) -> String:
	var parts: Array[String] = []
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	for mi: MeshInstance3D in meshes:
		var xf := _world_transform_in(mi, root)
		parts.append("%s@%.3f,%.3f,%.3f|%.3f,%.3f,%.3f" % [
			mi.name,
			xf.origin.x, xf.origin.y, xf.origin.z,
			xf.basis.get_euler().x, xf.basis.get_euler().y, xf.basis.get_euler().z,
		])
	return ";".join(parts)


func test_visibility_and_node_contract() -> String:
	var maker := WildAnimals.new()
	var spot: Dictionary = maker._make_feeding_spot("scrub", Vector3(2.0, 0.0, -3.0))
	var root: Node3D = spot["root"]
	var feed: Node3D = spot["feed"]
	var gift: Node3D = spot["gift"]
	var marker: Node3D = maker._make_find_marker("scrub", Vector3(1.0, 0.0, 1.0))

	var problem: String = ""
	if not (root.get_node_or_null("Stone") is MeshInstance3D):
		problem = "Stone must remain a MeshInstance3D."
	elif not (feed is MeshInstance3D) or feed.name != "FeedPile":
		problem = "FeedPile must remain a MeshInstance3D."
	elif not (gift is MeshInstance3D) or gift.name != "GiftBundle":
		problem = "GiftBundle must remain a MeshInstance3D."
	elif not (marker.get_node_or_null("Crystal") is MeshInstance3D):
		problem = "Crystal must remain a MeshInstance3D."
	elif feed.visible or gift.visible or marker.visible:
		problem = "Feed, gift, and find marker must all start hidden."
	elif feed.get_parent() != root or gift.get_parent() != root:
		problem = "Feed and gift must both sit directly under the spot root."
	elif feed.is_ancestor_of(gift) or gift.is_ancestor_of(feed):
		problem = "Feed and gift must not be inside one another."
	else:
		feed.visible = true
		if not feed.visible or gift.visible:
			problem = "Showing feed must not show gift."
		feed.visible = false
		gift.visible = true
		if feed.visible or not gift.visible:
			problem = "Showing gift must not show feed."

	root.free()
	marker.free()
	maker.free()
	return problem


func test_size_grounding_and_triangle_budget() -> String:
	var maker := WildAnimals.new()
	var problem: String = ""
	for home: String in HOMES:
		var spot: Dictionary = maker._make_feeding_spot(home, Vector3.ZERO)
		var root: Node3D = spot["root"]
		var feed: Node3D = spot["feed"]
		var gift: Node3D = spot["gift"]
		feed.visible = true
		gift.visible = true

		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(root, meshes)
		var spot_tris: int = 0
		var min_y: float = INF
		var dish_max_y: float = -INF

		for mi: MeshInstance3D in meshes:
			spot_tris += _mesh_triangles(mi.mesh)
			var xf := _world_transform_in(mi, root)
			var node_min_y: float = INF
			var is_loose: bool = mi.name.begins_with("Soil_") or mi.name.begins_with("Pebble_")
			var max_r: float = 1.2 if is_loose else 0.95
			for s: int in mi.mesh.get_surface_count():
				var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				for v: Vector3 in verts:
					var p: Vector3 = xf * v
					var r: float = Vector2(p.x, p.z).length()
					if r > max_r:
						problem = "%s/%s vertex at radius %.3f exceeds %.2f m." % [home, mi.name, r, max_r]
						break
					min_y = minf(min_y, p.y)
					node_min_y = minf(node_min_y, p.y)
					if mi.name == "Stone":
						dish_max_y = maxf(dish_max_y, p.y)
				if problem != "":
					break
			if problem == "":
				if mi.name.begins_with("Soil_") and node_min_y > -0.02:
					problem = "%s/%s lowest point %.3f does not sink below the ground." % [home, mi.name, node_min_y]
				elif (mi.name.begins_with("Pebble_") or mi.name.begins_with("Tuft_")) and node_min_y > -0.005:
					problem = "%s/%s lowest point %.3f floats above the ground." % [home, mi.name, node_min_y]
				elif mi.name.begins_with("Paw_") and node_min_y > 0.003:
					problem = "%s/%s lowest point %.3f hovers above the ground." % [home, mi.name, node_min_y]
			if problem != "":
				break

		if problem == "" and spot_tris > 3000:
			problem = "%s spot+feed+gift uses %d triangles (limit 3000)." % [home, spot_tris]
		if problem == "" and dish_max_y > 0.2:
			problem = "%s stone dish height %.3f exceeds 0.2 m." % [home, dish_max_y]
		if problem == "" and min_y > -0.02:
			problem = "%s soil/base min_y %.3f does not reach below y = 0." % [home, min_y]

		root.free()
		if problem != "":
			break

		var marker: Node3D = maker._make_find_marker(home, Vector3.ZERO)
		var m_meshes: Array[MeshInstance3D] = []
		_collect_meshes(marker, m_meshes)
		var marker_tris: int = 0
		var marker_min_y: float = INF
		for mi: MeshInstance3D in m_meshes:
			marker_tris += _mesh_triangles(mi.mesh)
			var xf := _world_transform_in(mi, marker)
			for s: int in mi.mesh.get_surface_count():
				var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				for v: Vector3 in verts:
					marker_min_y = minf(marker_min_y, (xf * v).y)
		if marker_tris > 800:
			problem = "%s find marker uses %d triangles (limit 800)." % [home, marker_tris]
		elif marker_min_y > -0.02:
			problem = "%s find marker base min_y %.3f does not reach below y = 0." % [home, marker_min_y]
		marker.free()
		if problem != "":
			break

	maker.free()
	return problem


func test_per_home_variation_and_determinism() -> String:
	var maker := WildAnimals.new()
	var problem: String = ""
	var spot_sigs: Dictionary = {}
	var marker_sigs: Dictionary = {}

	for id_list: Array in [HOMES, GROUPS]:
		spot_sigs.clear()
		marker_sigs.clear()
		for gid: String in id_list:
			var a: Dictionary = maker._make_feeding_spot(gid, Vector3.ZERO)
			var b: Dictionary = maker._make_feeding_spot(gid, Vector3.ZERO)
			var sig_a := _layout_signature(a["root"])
			var sig_b := _layout_signature(b["root"])
			a["root"].free()
			b["root"].free()
			if sig_a != sig_b:
				problem = "Feeding spot for %s is not deterministic." % gid
				break
			spot_sigs[sig_a] = true

			var ma: Node3D = maker._make_find_marker(gid, Vector3.ZERO)
			var mb: Node3D = maker._make_find_marker(gid, Vector3.ZERO)
			var msig_a := _layout_signature(ma)
			var msig_b := _layout_signature(mb)
			ma.free()
			mb.free()
			if msig_a != msig_b:
				problem = "Find marker for %s is not deterministic." % gid
				break
			marker_sigs[msig_a] = true
		if problem != "":
			break
		if spot_sigs.size() != 3:
			problem = "Expected 3 distinct feeding spot variants, got %d." % spot_sigs.size()
			break
		if marker_sigs.size() != 3:
			problem = "Expected 3 distinct find marker variants, got %d." % marker_sigs.size()
			break

	maker.free()
	return problem


func test_shared_meshes_materials_and_no_physics() -> String:
	var maker := WildAnimals.new()
	var first_spot: Dictionary = maker._make_feeding_spot("scrub", Vector3.ZERO)
	var first_marker: Node3D = maker._make_find_marker("scrub", Vector3.ZERO)

	var seen_meshes: Dictionary = {}
	var seen_mats: Dictionary = {}
	var first_nodes: Array[MeshInstance3D] = []
	_collect_meshes(first_spot["root"], first_nodes)
	_collect_meshes(first_marker, first_nodes)
	for mi: MeshInstance3D in first_nodes:
		seen_meshes[mi.mesh.get_instance_id()] = true
		for s: int in mi.mesh.get_surface_count():
			var mat: Material = mi.mesh.surface_get_material(s)
			if mat != null:
				seen_mats[mat.get_instance_id()] = true

	var made_before: int = RoundKit._made.size()
	var mats_before: int = RoundKit._materials.size()

	var second_spot: Dictionary = maker._make_feeding_spot("gulch", Vector3(5.0, 0.0, 2.0))
	var second_marker: Node3D = maker._make_find_marker("plateau_rim", Vector3(-3.0, 0.0, 4.0))

	var problem: String = ""
	var override_nodes: Array[MeshInstance3D] = []
	_collect_meshes(first_spot["root"], override_nodes)
	_collect_meshes(first_marker, override_nodes)
	_collect_meshes(second_spot["root"], override_nodes)
	_collect_meshes(second_marker, override_nodes)
	for mi: MeshInstance3D in override_nodes:
		if mi.material_override != null:
			problem = "%s must not set material_override." % mi.name
			break
	if problem != "":
		pass
	elif RoundKit._made.size() != made_before or RoundKit._materials.size() != mats_before:
		problem = "Second spot or marker allocated new cached meshes or materials."
	else:
		var second_nodes: Array[MeshInstance3D] = []
		_collect_meshes(second_spot["root"], second_nodes)
		_collect_meshes(second_marker, second_nodes)
		for mi: MeshInstance3D in second_nodes:
			if not seen_meshes.has(mi.mesh.get_instance_id()):
				problem = "Second build created an unshared mesh on %s." % mi.name
				break
			for s: int in mi.mesh.get_surface_count():
				var mat: Material = mi.mesh.surface_get_material(s)
				if mat != null and not seen_mats.has(mat.get_instance_id()):
					problem = "Second build created an unshared material on %s." % mi.name
					break
			if problem != "":
				break

	if problem == "":
		for root: Node in [first_spot["root"], first_marker, second_spot["root"], second_marker]:
			var stack: Array[Node] = [root]
			while not stack.is_empty():
				var cur: Node = stack.pop_back()
				if cur is CollisionObject3D or cur is CollisionShape3D:
					problem = "Unexpected physics node %s." % cur.name
					break
				for child: Node in cur.get_children():
					stack.append(child)
			if problem != "":
				break

	first_spot["root"].free()
	first_marker.free()
	second_spot["root"].free()
	second_marker.free()
	maker.free()
	return problem


func test_small_shards_lean_outward_with_tips_showing() -> String:
	var maker := WildAnimals.new()
	var problem: String = ""
	for home: String in HOMES:
		var marker: Node3D = maker._make_find_marker(home, Vector3.ZERO)
		var crystal: Node3D = marker.get_node("Crystal")
		for i: int in 4:
			var shard: Node3D = crystal.get_node_or_null("Shard_%d" % i)
			if shard == null:
				problem = "%s is missing Shard_%d." % [home, i]
				break
			var foot: Vector3 = shard.position
			var tip: Vector3 = shard.transform * Vector3(0.0, 0.36, 0.0)
			var away: float = ((tip.x - foot.x) * foot.x + (tip.z - foot.z) * foot.z) / Vector2(foot.x, foot.z).length()
			if away <= 0.03:
				problem = "%s/Shard_%d does not lean away from the main gem (%.3f)." % [home, i, away]
			elif tip.y < 0.08:
				problem = "%s/Shard_%d tip is buried (y %.3f)." % [home, i, tip.y]
			if problem != "":
				break
		marker.free()
		if problem != "":
			break
	maker.free()
	return problem


func test_refresh_markers_shows_one_marker_per_state() -> String:
	var saved_groups: Dictionary = GameState.animal_groups.duplicate(true)
	var wa := WildAnimals.new()
	wa._build_groups()
	var g: Dictionary = wa._groups["dome_hen"]
	var problem: String = ""
	var cases: Array = [
		[{ "fed_today": true, "gifts": 0, "find_pending": false }, [true, false, false]],
		[{ "fed_today": false, "gifts": 2, "find_pending": false }, [false, true, false]],
		[{ "fed_today": false, "gifts": 0, "find_pending": true }, [false, false, true]],
		[{ "fed_today": false, "gifts": 0, "find_pending": false }, [false, false, false]],
	]
	for c: Array in cases:
		var state: Dictionary = { "trust": 0, "unfed_streak": 0 }
		state.merge(c[0] as Dictionary)
		GameState.animal_groups["dome_hen"] = state
		wa.refresh_markers(false)
		var shown: Array = [(g["feed_mesh"] as Node3D).visible, (g["gift_mesh"] as Node3D).visible, (g["find_marker"] as Node3D).visible]
		if shown != c[1]:
			problem = "State %s showed feed/gift/find %s, wanted %s." % [c[0], shown, c[1]]
			break
	wa.free()
	GameState.animal_groups = saved_groups
	return problem


func test_positions_and_dome_ids_match_their_homes() -> String:
	var maker := WildAnimals.new()
	var at := Vector3(3.5, 1.2, -2.0)
	var problem: String = ""
	for i: int in HOMES.size():
		var home_spot: Dictionary = maker._make_feeding_spot(HOMES[i], at)
		var dome_spot: Dictionary = maker._make_feeding_spot(GROUPS[i], at)
		var home_marker: Node3D = maker._make_find_marker(HOMES[i], at)
		var dome_marker: Node3D = maker._make_find_marker(GROUPS[i], at)
		if not (home_spot["root"] as Node3D).position.is_equal_approx(at) or not home_marker.position.is_equal_approx(at):
			problem = "%s spot or marker is not placed at the given position." % HOMES[i]
		elif not (dome_spot["root"] as Node3D).position.is_equal_approx(at) or not dome_marker.position.is_equal_approx(at):
			problem = "%s spot or marker is not placed at the given position." % GROUPS[i]
		elif _layout_signature(home_spot["root"]) != _layout_signature(dome_spot["root"]):
			problem = "%s spot does not look like the %s spot." % [GROUPS[i], HOMES[i]]
		elif _layout_signature(home_marker) != _layout_signature(dome_marker):
			problem = "%s find marker does not look like the %s one." % [GROUPS[i], HOMES[i]]
		(home_spot["root"] as Node3D).free()
		(dome_spot["root"] as Node3D).free()
		home_marker.free()
		dome_marker.free()
		if problem != "":
			break
	maker.free()
	return problem

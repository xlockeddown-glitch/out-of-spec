extends RefCounted
## The cap as drawn. Read the surfaces and the transforms sent to the renderer.


func test_spires_are_closed_outward_clusters_inside_the_trail_footprint() -> String:
	for world_seed: int in 60:
		var height: float = 2.0 + 2.0 * (world_seed % 11) / 10.0
		var holder := Node3D.new()
		var spire := PolarLook.add_spire(holder, Vector3.ZERO, height, world_seed * 3, world_seed)
		var error := _spire_problem(spire, height)
		holder.free()
		if error != "":
			return "Seed %d. %s" % [world_seed, error]
	return ""


func _spire_problem(spire: Node3D, height: float) -> String:
	var draws: int = 0
	var points: int = 0
	for node: MeshInstance3D in spire.find_children("*", "MeshInstance3D", true, false):
		draws += node.mesh.get_surface_count()
		var faces: PackedVector3Array = node.transform * node.mesh.get_faces()
		points += faces.size()
		for p: Vector3 in faces:
			if not p.is_finite() or absf(p.x) > 0.8 or absf(p.z) > 0.8 or p.y < 0.0 or p.y > height + 0.001:
				return "Spire point %s leaves its footprint or height." % p
	if draws > 2 or points > 900 * 3:
		return "Spire uses %d draws and %d triangle corners." % [draws, points]
	var spike := spire.get_node("Spike") as MeshInstance3D
	if not is_equal_approx(spike.mesh.get_aabb().end.y, height):
		return "The main crystal has the wrong height."
	var arrays: Array = spike.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Weld the split normals. Every directed edge needs exactly one opposite.
	var links: Dictionary[Vector3, Array] = {}
	var volumes: Dictionary[Vector3, float] = {}
	for i: int in range(0, indices.size(), 3):
		var a: Vector3 = vertices[indices[i]]
		var b: Vector3 = vertices[indices[i + 1]]
		var c: Vector3 = vertices[indices[i + 2]]
		var outward: Vector3 = (c - a).cross(b - a)
		volumes[a] = volumes.get(a, 0.0) + a.dot(outward)
		for j: int in 3:
			var p: Vector3 = vertices[indices[i + j]]
			var q: Vector3 = vertices[indices[i + (j + 1) % 3]]
			var normal: Vector3 = normals[indices[i + j]]
			if not normal.is_finite() or outward.dot(normal) <= 0.0:
				return "A crystal has a bad normal or winding."
			if not links.has(p):
				links[p] = []
			if links[p].has(q):
				return "Two crystal faces use the same directed edge."
			links[p].append(q)
	for p: Vector3 in links:
		for q: Vector3 in links[p]:
			if not links[q].has(p):
				return "A crystal has an open edge."
	var heights: Array[float] = []
	while not links.is_empty():
		var todo: Array[Vector3] = [links.keys()[0]]
		var top: float = 0.0
		var volume: float = 0.0
		while not todo.is_empty():
			var p: Vector3 = todo.pop_back()
			if not links.has(p):
				continue
			top = maxf(top, p.y)
			volume += volumes.get(p, 0.0)
			todo.append_array(links[p])
			links.erase(p)
		if volume <= 0.0 or heights.has(top):
			return "Crystals must face out and have distinct tips."
		heights.append(top)
	return "" if heights.size() in [3, 4, 5] else "Found %d crystals." % heights.size()


func test_cut_face_fits_and_has_four_distinct_tones() -> String:
	var holder := Node3D.new()
	var at := Vector3(4.0, 2.0, -5.0)
	var stack := PolarLook.add_ice_layers(holder, at, Vector2(2.6, 2.0), 1.8, 49)
	var face := stack.get_child(0) as MeshInstance3D
	var bounds: AABB = stack.transform * face.transform * face.mesh.get_aabb()
	var colors: PackedColorArray = face.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var mat := face.material_override as StandardMaterial3D
	holder.free()
	if not bounds.size.is_equal_approx(Vector3(2.6, 1.8, 2.0)) or not bounds.position.is_equal_approx(at - Vector3(1.3, 0.0, 1.0)):
		return "The ice beds miss the requested bounds at %s." % bounds
	if mat == null or not mat.vertex_color_use_as_albedo:
		return "The ice face does not show its vertex colours."
	var tones: Array[Vector3] = []
	for color: Color in colors:
		var rgb := Vector3(color.r, color.g, color.b)
		if tones.has(rgb):
			continue
		for tone: Vector3 in tones:
			if tone.distance_to(rgb) < 0.20:
				return "Two beds differ by less than 0.20 in Euclidean sRGB distance."
		tones.append(rgb)
	return "" if tones.size() == 4 else "Found %d ice bed tones." % tones.size()


func test_only_the_polar_drawn_rock_gets_blue_ice_and_settled_snow() -> String:
	var was := [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.arrive_pending]
	var previous_seed: int = GameState.world_seed
	# RockLook measured the hub outlines at this seed in test_zone_rock.
	GameState.world_seed = 424242
	var zones: Array[String] = [IceDepth.ZONE, ZoneDepth.ZONE, OlympusDepth.ZONE, PolarDepth.ZONE]
	var caves: Array[TunnelRock] = [IceRock.new(), TunnelRock.new(), OlympusRock.new(), PolarRock.new()]
	var meshes: Array[Mesh] = []
	var skins: Array[Material] = []
	for i: int in caves.size():
		ZoneDepth.follow(0, GameState.world_seed, 1, zones[i])
		caves[i]._ready()
		meshes.append((caves[i].get_node("Blocks") as MultiMeshInstance3D).multimesh.mesh)
		skins.append(RockLook.skin(caves[i]))
	var error: String = ""
	for i: int in caves.size():
		var blocks := caves[i].get_node("Blocks") as MultiMeshInstance3D
		var skin := RockLook.skin(caves[i])
		var box := blocks.multimesh.mesh as BoxMesh
		if box != meshes[i] or skin == null or skin != skins[i] or box.material != skin:
			error = "The drawn rock mesh or material changed in %s." % zones[i]
		elif zones[i] != PolarDepth.ZONE:
			if skin.get_shader_parameter("polar_ice") == true or box.subdivide_width != 3 or box.subdivide_depth != 3 or box.subdivide_height != 4:
				error = "Polar ice changed the rock in %s." % zones[i]
			elif RockLook.problem(caves[i], zones[i]) != "":
				error = RockLook.problem(caves[i], zones[i])
		elif ((blocks.get_node(CaveLedge.NODE) as MultiMeshInstance3D).multimesh.mesh as BoxMesh).material != skin:
			error = "The hanging edge lost the cap material."
		elif skin.get_shader_parameter("polar_ice") != true or skin.get_shader_parameter("cap_snow") != PolarLook.SNOW_WHITE or skin.get_shader_parameter("packed_snow") != PolarLook.FLOOR_SNOW:
			error = "The drawn cap has no snow on its upward faces."
		elif skin.get_shader_parameter("cap_blue") == null or skin.get_shader_parameter("cap_frost") != PolarLook.ICE_PALE_BLUE:
			error = "The polar walls lost their ice colours."
		else:
			var low: Color = skin.get_shader_parameter("cap_blue")
			if low.b - low.r < 0.35 or low.get_luminance() >= PolarLook.ICE_PALE_BLUE.get_luminance() - 0.2:
				error = "The lower wall must be a darker blue."
		caves[i].call_deferred("free")
	GameState.world_seed = previous_seed
	ZoneDepth.set_local(was[1], was[2], was[0])
	ZoneDepth.arrive_pending = was[3]
	return error


func test_snow_and_ice_repeat_and_leave_the_drive_clear() -> String:
	for world_seed: int in 20:
		for depth: int in 2:
			var layout: Dictionary = PolarDepth.layout(world_seed, depth, 1)
			var dashes := ZoneTrail.transforms(ZoneTrails.markers(PolarDepth.ZONE, depth, world_seed, 1))
			var first := Node3D.new()
			var second := Node3D.new()
			for holder: Node3D in [first, second]:
				PolarLook.add_floor(holder, depth, layout, world_seed, 1, dashes)
			var error := _floor_problem(first, second, world_seed, depth, layout, dashes)
			first.free()
			second.free()
			if error != "":
				return "Seed %d depth %d. %s" % [world_seed, depth, error]
	return ""


func _floor_problem(first: Node3D, second: Node3D, world_seed: int, depth: int, layout: Dictionary,
		dashes: Array[Transform3D]) -> String:
	var grid := ZoneTrails.grid_of(PolarDepth.ZONE, depth, layout, world_seed)
	var clear: Array[Rect2] = [Rect2(-3.5, 25.4, 4.0, 4.0)]
	var cells: Array[Vector2i] = [ZoneDepth.hatch_cell_for(depth, PolarDepth.ZONE, world_seed), ZoneDepth.UP_CELL]
	if depth == 0:
		cells.append(PolarCrawl.HUB_HATCH_CELL)
	for find: Dictionary in layout.get("finds", []):
		cells.append(find["cell"])
	for cell: Vector2i in cells:
		var at := TunnelRock.at_in(grid, cell)
		clear.append(Rect2(at.x - 1.5, at.z - 1.5, 3.0, 3.0))
	for dash: Transform3D in dashes:
		var box: AABB = dash * AABB(-Vector3.ONE * 0.5, Vector3.ONE)
		clear.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	var corners: int = 0
	var draws: int = 0
	if not first.has_node("SnowBanks") or not first.has_node("IcePatches"):
		return "The floor needs both snow banks and ice patches."
	for node: MultiMeshInstance3D in first.get_children():
		var places: Array[Transform3D] = node.get_meta(&"places")
		if places.is_empty() or places.size() != node.multimesh.instance_count or places != second.get_node(NodePath(node.name)).get_meta(&"places"):
			return "The floor places are missing or changed with the same seed."
		var mesh: Mesh = node.multimesh.mesh
		corners += mesh.get_faces().size() * places.size()
		draws += mesh.get_surface_count()
		for place: Transform3D in places:
			var box: AABB = node.transform * place * mesh.get_aabb()
			if box.position.y > 0.001 or box.end.y > 0.08 or box.end.y <= 0.0:
				return "A floor patch floats, sinks or stands above 8 cm."
			var area := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			for reserved: Rect2 in clear:
				if reserved.intersects(area):
					return "Patch %s covers a hatch, pad, find, ore or dash at %s." % [area, reserved]
	return "" if corners <= 12000 * 3 and draws <= 4 else "The floor exceeds its triangle or draw budget."


## The cap rolls cores, dust and bubbles. Put an ore find under a real patch too.
func test_an_ore_find_claims_its_cell_before_the_ice() -> String:
	var layout := PolarDepth.layout(1210, 1, 1)
	var dashes := ZoneTrail.transforms(ZoneTrails.markers(PolarDepth.ZONE, 1, 1210, 1))
	var floor_node := Node3D.new()
	PolarLook.add_floor(floor_node, 1, layout, 1210, 1, dashes)
	var places: Array[Transform3D] = floor_node.get_node("IcePatches").get_meta(&"places")
	var ore: Vector3 = places[0].origin
	floor_node.free()
	var cell := AquiferDepth.cell_in(layout["grid"], ore)
	layout["finds"].append({"cell": cell, "kind": "ore"})
	floor_node = Node3D.new()
	PolarLook.add_floor(floor_node, 1, layout, 1210, 1, dashes)
	var error := ""
	for batch: MultiMeshInstance3D in floor_node.get_children():
		for place: Transform3D in batch.get_meta(&"places"):
			var box: AABB = place * batch.multimesh.mesh.get_aabb()
			if Rect2(box.position.x, box.position.z, box.size.x, box.size.z).has_point(Vector2(ore.x, ore.z)):
				error = "The floor still covers the ore."
	floor_node.free()
	return error

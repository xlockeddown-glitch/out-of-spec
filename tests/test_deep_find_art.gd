extends RefCounted
## Draw the shared props without starting a trip or touching settings. Test the
## geometry in the same world coordinates used by the cave maps and exit pads.

const ZONES: Array[String] = [ZoneDepth.ZONE, MineDepth.ZONE, VallesDepth.ZONE, OlympusDepth.ZONE,
	PolarDepth.ZONE, AquiferDepth.ZONE, IceDepth.ZONE]
const SEED: int = 916
const DAY: int = 3
# These scenes use proximity verbs. Their fixed boxes are ExitPad/Shape
# (4 by 3 by 4) and Beacon/Body/Shape (0.8 by 3 by 0.8).
const EXIT := AABB(Vector3(-3.5, 0, 25.4), Vector3(4, 3, 4))
const MAST := AABB(Vector3(-5.4, 0, 24.2), Vector3(0.8, 3, 0.8))


func _props() -> ZoneDepthProps:
	var props := ZoneDepthProps.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(props)
	return props


func test_every_hub_and_depth_keeps_the_new_art_inside_its_own_space() -> String:
	var old_zone: String = ZoneDepth.local_zone
	var old_depth: int = ZoneDepth.local_depth
	var old_layout: Dictionary = ZoneDepth.local_layout
	for zone: String in ZONES:
		for depth: int in range(ZoneDepth.max_depth_of(zone) + 1):
			ZoneDepth.follow(depth, SEED, DAY, zone, {})
			var props: ZoneDepthProps = _props()
			var sites: Dictionary[String, Vector3] = _build(props, zone, depth)
			var problem: String = _room(props, sites, TunnelRock.grid())
			props.free()
			if problem != "":
				ZoneDepth.set_local(old_depth, old_layout, old_zone)
				return "%s depth %d. %s" % [zone, depth, problem]
	ZoneDepth.set_local(old_depth, old_layout, old_zone)
	return ""


## Expected mesh paths and the floor cells that own them, from the layout.
func _build(props: ZoneDepthProps, zone: String, depth: int) -> Dictionary[String, Vector3]:
	var sites: Dictionary[String, Vector3] = {}
	if depth < ZoneDepth.max_depth_of(zone):
		props.build_hatch(depth, zone)
		var at: Vector3 = ZoneDepth.descent_position(depth, zone)
		sites["Hatch/HatchCover"] = at
		sites["Hatch/SupportArch/FieldKit"] = at
	if depth == 0:
		return sites
	var data: Dictionary = ZoneDepth.local_layout
	var finds: Array = data["finds"].duplicate()
	if zone in [MineDepth.ZONE, ZoneDepth.ZONE]:
		finds.append_array(HandMining.zone_seams(zone, SEED, depth, DAY))
	props.build_finds({"finds": finds}, [])
	for find: Dictionary in finds:
		sites["Find_%s/Specimen" % find["id"]] = TunnelRock.at_in(data["grid"], find["cell"])
	if zone == ZoneDepth.ZONE:
		var vents: Array = ZoneHazards.vents_for(SEED, zone, depth, DAY)
		props.build_vents(vents)
		for vent: Dictionary in vents:
			for part: String in ["VentLip", "Grate"]:
				sites["Vent_%s/%s" % [vent["id"], part]] = TunnelRock.at_in(data["grid"], vent["cell"])
		props.show_heat(0.0)
		props.build_rockfall(data)
		if not data["fall"].is_empty():
			sites["Rockfall/Breakdown"] = TunnelRock.at_in(data["grid"], data["fall"]["beside"])
	return sites


func _room(props: ZoneDepthProps, sites: Dictionary[String, Vector3], grid: PackedStringArray) -> String:
	for type: String in ["CollisionObject3D", "CollisionShape3D", "Light3D"]:
		if not props.find_children("*", type, true, false).is_empty():
			return "The drawing added a %s." % type
	var triangles: int = 0
	var left: Dictionary[String, Vector3] = sites.duplicate()
	for part: MeshInstance3D in props.find_children("*", "MeshInstance3D", true, false):
		var path: String = str(props.get_path_to(part))
		if not part.mesh is ArrayMesh or part.mesh.get_surface_count() == 0:
			return "Missing or primitive mesh at " + path
		triangles += part.mesh.get_faces().size() / 3
		# Keep counting the unchanged timber frame, including its two old uprights.
		if path == "Hatch/SupportArch":
			continue
		if not left.has(path):
			return "Extra mesh at " + path
		var problem: String = _space(part, left[path], grid)
		if problem == "":
			problem = _faces(part.mesh)
		if problem != "":
			return path + " " + problem
		left.erase(path)
	if not left.is_empty() or sites.is_empty():
		return "Missing art %s." % [left.keys()]
	if triangles >= 40000:
		return "The room draws %d triangles." % triangles
	return ""


func _space(part: MeshInstance3D, at: Vector3, grid: PackedStringArray) -> String:
	var hanging: bool = part.name == &"FieldKit"
	var grate: bool = part.name == &"Grate"
	var flat: bool = part.name in [&"HatchCover", &"VentLip", &"Grate"]
	var limit: float = 0.46 if part.name == &"Specimen" else 1.25
	var low: float = INF
	var high: float = -INF
	for surface: int in part.mesh.get_surface_count():
		var vertices: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for p: Vector3 in part.global_transform * vertices:
			low = minf(low, p.y)
			high = maxf(high, p.y)
			if not p.is_finite() or not TunnelRock.holds_in(grid, p):
				return "reaches rock at %s." % p
			if EXIT.has_point(p) or MAST.has_point(p):
				return "covers a scene box at %s." % p
			# Even the widest piece leaves 0.25 m to the edge of a 3 m cell.
			if absf(p.x - at.x) > limit or absf(p.z - at.z) > limit:
				return "spills onto the walking floor at %s." % p
	if hanging:
		return "hangs at head height." if low < 1.8 else ""
	if high >= 1.0 or (flat and high > 0.1651):
		return "stands too high at %.3f." % high
	if grate:
		var lip := part.get_node("../VentLip") as MeshInstance3D
		var seat: PackedVector3Array = lip.global_transform * lip.mesh.get_faces()
		for p: Vector3 in seat:
			if Vector2(p.x - at.x, p.z - at.z).length() < 0.01 and low >= 0 and low < p.y and p.y < high:
				return ""
		return "the heated slots miss the grate seat."
	return "misses the floor by %.4f." % low if absf(low) > 0.0001 else ""


func _faces(mesh: Mesh) -> String:
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if points.is_empty() or index.is_empty() or normals.size() != points.size():
			return "has an empty surface or lost normals."
		for n: Vector3 in normals:
			if not n.is_finite() or absf(n.length() - 1.0) > 0.001:
				return "has a bad normal at %s." % n
		for i: int in range(0, index.size(), 3):
			var a: int = index[i]
			var b: int = index[i + 1]
			var c: int = index[i + 2]
			var face: Vector3 = (points[c] - points[a]).cross(points[b] - points[a])
			if face.dot(normals[a] + normals[b] + normals[c]) <= 0.0:
				return "has an inward or collapsed face at %s." % points[a]
	return ""


func test_both_sides_and_the_middle_of_the_field_kit_touch_the_beam() -> String:
	var props: ZoneDepthProps = _props()
	props.build_hatch()
	var arch := props.get_node("Hatch/SupportArch") as MeshInstance3D
	var kit := arch.get_node("FieldKit") as MeshInstance3D
	var wood: PackedVector3Array = arch.global_transform * arch.mesh.get_faces()
	var gear: PackedVector3Array = kit.global_transform * kit.mesh.get_faces()
	var attached: Dictionary[int, bool] = {}
	for i: int in range(0, gear.size(), 3):
		var x: float = gear[i].x - ZoneDepth.descent_position().x
		var group: int = signi(roundi(x / 0.75))
		if attached.has(group):
			continue
		for j: int in range(0, wood.size(), 3):
			if Geometry3D.segment_intersects_triangle(gear[i], gear[i + 1], wood[j], wood[j + 1], wood[j + 2]) != null:
				attached[group] = true
				break
	props.free()
	return "" if attached.size() == 3 else "A coil, marker or bag came loose. Attached %s." % [attached.keys()]


func test_clear_and_blocked_rocks_stand_on_the_free_side_in_every_direction() -> String:
	var grid := PackedStringArray(["#####", "#...#", "#...#", "#...#", "#####"])
	var beside := Vector2i(2, 2)
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var cell: Vector2i = beside + step
		var across := Vector2i(-step.y, step.x)
		var cells: Array[Vector2i] = [cell, cell + across]
		var blocked: PackedStringArray = grid.duplicate()
		for wall: Vector2i in cells:
			blocked[wall.y] = blocked[wall.y].erase(wall.x, 1).insert(wall.x, "#")
		var props: ZoneDepthProps = _props()
		for cleared: bool in [false, true]:
			var map: PackedStringArray = grid if cleared else blocked
			var data: Dictionary = {"grid": map, "fall": {"cells": cells, "beside": beside, "cleared": cleared}}
			props.build_rockfall(data)
			props.build_rockfall(data)
			var sites: Dictionary[String, Vector3] = {}
			for i: int in (3 if cleared else 1):
				sites["Rockfall/Chip%d" % i if cleared else "Rockfall/Breakdown"] = TunnelRock.at_in(map, beside)
			var problem: String = _room(props, sites, map)
			if problem != "":
				props.free()
				return problem
		props.free()
	return ""


func test_vents_change_shape_and_emission_independently_and_reuse_each_grate() -> String:
	var props: ZoneDepthProps = _props()
	var vents: Array[Dictionary] = [{"id": "a", "cell": Vector2i(11, 9), "phase": 0},
		{"id": "b", "cell": Vector2i(12, 11), "phase": 50}]
	props.build_vents(vents)
	var a := props.get_node("Vent_a/Grate") as MeshInstance3D
	var b := props.get_node("Vent_b/Grate") as MeshInstance3D
	var hot := a.material_override as StandardMaterial3D
	var cool := b.material_override as StandardMaterial3D
	var shapes: Array[Mesh] = []
	var problem: String = ""
	for minute: int in [50, 95, 100]:
		var days: float = minute / 1440.0
		props.show_heat(days)
		if hot == cool or not hot.emission_enabled or not is_equal_approx(hot.emission_energy_multiplier, ZoneHazards.glow(vents[0], days) * 3.0) \
				or not is_equal_approx(cool.emission_energy_multiplier, ZoneHazards.glow(vents[1], days) * 3.0):
			problem = "The two vents lost their individual clock readings."
		if not shapes.is_empty() and shapes[-1].get_faces().size() >= a.mesh.get_faces().size():
			problem = "Cool, warming and hot need one, two and three open slots."
		shapes.append(a.mesh)
		props.show_heat(days)
		if a.mesh != shapes[-1]:
			problem = "A heat update remade a grate."
	if b.mesh != shapes[0]:
		problem = "The second vent did not reuse the cool grate."
	props.free()
	return problem


func test_two_builds_share_the_drawings_and_each_find_has_its_own_outline() -> String:
	const KINDS: Array[String] = ["ore", "mineral", "seam", "core", "deep_core", "sediment", "sample", "water",
		"brine", "dust", "bubble", "case", "gear", "scrap", "probe"]
	var finds: Array[Dictionary] = []
	var sites: Dictionary[String, Vector3] = {}
	for i: int in KINDS.size():
		var cell := Vector2i(3 + i % 8, 3 + i / 8)
		finds.append({"id": KINDS[i], "kind": KINDS[i], "cell": cell})
		sites["Find_%s/Specimen" % KINDS[i]] = TunnelRock.at_in(TunnelRock.MAP, cell)
	sites["Hatch/HatchCover"] = ZoneDepth.descent_position()
	sites["Hatch/SupportArch/FieldKit"] = ZoneDepth.descent_position()
	var first: Dictionary[String, Mesh] = {}
	var outlines: Array[PackedVector3Array] = []
	for pass_at: int in 2:
		var props: ZoneDepthProps = _props()
		props.build_finds({"finds": finds}, [])
		props.build_hatch()
		var problem: String = _room(props, sites, TunnelRock.MAP)
		if problem == "":
			for path: String in sites:
				var part := props.get_node(path) as MeshInstance3D
				if pass_at == 0:
					first[path] = part.mesh
					var faces: PackedVector3Array = part.mesh.get_faces()
					if faces in outlines:
						problem = "Duplicated find shape at " + path
					outlines.append(faces)
				elif first[path] != part.mesh:
					problem = "Uncached drawing at " + path
		props.free()
		if problem != "":
			return problem
	return ""

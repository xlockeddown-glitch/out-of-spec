extends RefCounted
## Draw the shared props without starting a trip or touching settings. Test the
## geometry in the same world coordinates used by the cave maps and exit pads.

const CropModels = preload("res://tests/test_crop_models.gd")
const DeepFindArt = ZoneDepthProps.DeepFindArt
const ZONES: Array[String] = [ZoneDepth.ZONE, MineDepth.ZONE, VallesDepth.ZONE, OlympusDepth.ZONE,
	PolarDepth.ZONE, AquiferDepth.ZONE, IceDepth.ZONE]
const SEED: int = 916
const DAY: int = 3
# These scenes use proximity verbs. Their fixed boxes are ExitPad/Shape
# (4 by 3 by 4) and Beacon/Body/Shape (0.8 by 3 by 0.8).
const EXIT := AABB(Vector3(-3.5, 0, 25.4), Vector3(4, 3, 4))
const MAST := AABB(Vector3(-5.4, 0, 24.2), Vector3(0.8, 3, 0.8))


class Site:
	var at: Vector3
	var kind: String

	func _init(where: Vector3, what: String = "") -> void:
		at = where
		kind = what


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
			var sites: Dictionary[String, Site] = _build(props, zone, depth)
			var problem: String = _room(props, sites, TunnelRock.grid(), _clearance(zone, depth))
			if problem == "" and not _has_arch(zone, depth) and props.get_node_or_null("Hatch/SupportArch") != null:
				problem = "A wooden arch stands among the hub's stone posts."
			props.free()
			if problem != "":
				ZoneDepth.set_local(old_depth, old_layout, old_zone)
				return "%s depth %d. %s" % [zone, depth, problem]
	ZoneDepth.set_local(old_depth, old_layout, old_zone)
	return ""


func _find_site(sites: Dictionary[String, Site], find: Dictionary, at: Vector3) -> void:
	var path: String = "Find_%s/" % find.id
	var site := Site.new(at, find.kind)
	if find.kind == "robot_parts" and RobotArt.available(RobotArt.PARTS):
		sites[path + "Frame"] = site
		sites[path + "Eyes"] = site
	else:
		sites[path + "Specimen"] = site
		if find.kind == MineDepth.CASE:
			sites[path + "CaseLatch"] = site


## The Valles and Olympus hubs have their own stone posts over the hatch.
func _has_arch(zone: String, depth: int) -> bool:
	return depth > 0 or zone not in [VallesDepth.ZONE, OlympusDepth.ZONE]


## Expected mesh paths and the floor cells that own them, from the layout.
func _build(props: ZoneDepthProps, zone: String, depth: int) -> Dictionary[String, Site]:
	var sites: Dictionary[String, Site] = {}
	if depth < ZoneDepth.max_depth_of(zone):
		props.build_hatch(depth, zone)
		var at: Vector3 = ZoneDepth.descent_position(depth, zone)
		sites["Hatch/HatchCover"] = Site.new(at)
		if _has_arch(zone, depth):
			sites["Hatch/SupportArch/FieldKit"] = Site.new(at)
	if depth == 0:
		return sites
	var data: Dictionary = ZoneDepth.local_layout
	var finds: Array = data["finds"].duplicate()
	if zone in [MineDepth.ZONE, ZoneDepth.ZONE]:
		finds.append_array(HandMining.zone_seams(zone, SEED, depth, DAY))
	props.build_finds({"finds": finds}, [])
	for find: Dictionary in finds:
		var at: Vector3 = TunnelRock.at_in(data["grid"], find.cell)
		if zone == MineDepth.ZONE and find.kind == "seam":
			var marker: Node3D = props.find_node(find.id)
			ColonyMine._set_against_rock(marker, find.cell)
			at = marker.position
		_find_site(sites, find, at)
	if zone == ZoneDepth.ZONE:
		var vents: Array = ZoneHazards.vents_for(SEED, zone, depth, DAY)
		props.build_vents(vents)
		for vent: Dictionary in vents:
			for part: String in ["VentLip", "Grate"]:
				sites["Vent_%s/%s" % [vent["id"], part]] = Site.new(TunnelRock.at_in(data["grid"], vent["cell"]))
		props.show_heat(0.0)
		props.build_rockfall(data)
		if not data["fall"].is_empty():
			sites["Rockfall/Breakdown"] = Site.new(TunnelRock.at_in(data["grid"], data["fall"]["beside"]))
	return sites


## Sweep a walker from the landing to the exit and from each arrival point
## through the hatch or lift. The low tread itself is walking surface.
func _lane(a: Vector3, b: Vector3, floor_y: float = 0.0) -> AABB:
	var radius: float = Walker.RADIUS_M
	var start := Vector3(minf(a.x, b.x) - radius, floor_y, minf(a.z, b.z) - radius)
	return AABB(start, Vector3(absf(a.x - b.x) + 2 * radius, Walker.TALL_M, absf(a.z - b.z) + 2 * radius))


func _clearance(zone: String, depth: int) -> Array[AABB]:
	var boxes: Array[AABB] = [EXIT, MAST, _lane(ZoneDepth.start_transform().origin, EXIT.get_center())]
	if ZoneTrails.has_way_down(zone, depth):
		var hatch: Vector3 = ZoneDepth.descent_position(depth, zone)
		boxes.append(_lane(ZoneDepth.hatch_exit_transform(depth, zone).origin, hatch + Vector3.FORWARD * 1.5, 0.166))
	if ZoneTrails.has_lift(zone, depth):
		var lift: Vector3 = ZoneDepth.lift_position(depth)
		boxes.append(_lane(lift + Vector3.BACK * TunnelRock.CELL_M, lift))
		for post: Vector3 in [ZoneDepthProps.POST_LEFT, ZoneDepthProps.POST_RIGHT, ZoneDepthProps.POST_DOWN]:
			var size := Vector3(0.36, 2.8, 0.36) if post == ZoneDepthProps.POST_LEFT else Vector3(0.36, 2.6, 0.36)
			if post == ZoneDepthProps.POST_DOWN:
				size.x = 0.8
			boxes.append(AABB(lift + post - size * 0.5, size))
	return boxes


## Clip each triangle to all six faces. Even a box wholly inside the
## projected triangle, with none of the triangle's edges inside, counts.
func _crosses(faces: PackedVector3Array, box: AABB) -> bool:
	for i: int in range(0, faces.size(), 3):
		var triangle: PackedVector3Array = faces.slice(i, i + 3)
		for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			triangle = Geometry3D.clip_polygon(triangle, Plane(axis, axis.dot(box.end)))
			if triangle.is_empty():
				break
			triangle = Geometry3D.clip_polygon(triangle, Plane(-axis, -axis.dot(box.position)))
			if triangle.is_empty():
				break
		if not triangle.is_empty():
			return true
	return false


func test_clearance_catches_a_face_across_the_route_with_all_corners_outside() -> String:
	var face := PackedVector3Array([Vector3(-3, 0, -2), Vector3(3, 0, -2), Vector3(0, 0, 3)])
	var lane: AABB = _lane(Vector3.ZERO, Vector3.BACK)
	if not _crosses(Transform3D(Basis.IDENTITY, Vector3.UP) * face, lane):
		return "A broad face cuts across the walker's path."
	if _crosses(Transform3D(Basis.IDENTITY, Vector3.UP * 2) * face, lane):
		return "A face above the walker blocked the path."
	return ""


func test_a_sample_can_fit_the_cell_but_overhang_its_old_base() -> String:
	var props: ZoneDepthProps = _props()
	var cell := Vector2i(5, 5)
	props.build_finds({"finds": [{"id": "a", "kind": "sample", "cell": cell}]}, [])
	var part := props.get_node("Find_a/Specimen") as MeshInstance3D
	part.position.x += 0.06
	var problem: String = _space(part, Site.new(TunnelRock.at_in(TunnelRock.MAP, cell), "sample"), TunnelRock.MAP)
	props.free()
	return "" if "old footprint" in problem else "Missed a sample overhang."


func _room(props: ZoneDepthProps, sites: Dictionary[String, Site], grid: PackedStringArray, boxes: Array[AABB] = []) -> String:
	for type: String in ["CollisionObject3D", "CollisionShape3D", "Light3D"]:
		if not props.find_children("*", type, true, false).is_empty():
			return "The drawing added a %s." % type
	var triangles: int = 0
	var left: Dictionary[String, Site] = sites.duplicate()
	for part: MeshInstance3D in props.find_children("*", "MeshInstance3D", true, false):
		var path: String = str(props.get_path_to(part))
		if not part.mesh is ArrayMesh or part.mesh.get_surface_count() == 0:
			return "Missing or primitive mesh at " + path
		var faces: PackedVector3Array = part.global_transform * part.mesh.get_faces()
		var bounds: AABB = part.global_transform * part.get_aabb()
		for box: AABB in boxes:
			if bounds.intersects(box) and _crosses(faces, box):
				return "%s blocks %s." % [path, box]
		triangles += faces.size() / 3
		# Keep counting the unchanged timber frame, including its two old uprights.
		if path == "Hatch/SupportArch":
			continue
		if not left.has(path):
			return "Extra mesh at " + path
		var problem: String = _space(part, left[path], grid)
		# Only RoundKit meshes use the generated normals checked below.
		if problem == "" and part.name not in [&"Frame", &"Eyes"]:
			problem = _faces(part.mesh)
		if problem != "":
			return path + " " + problem
		left.erase(path)
	if not left.is_empty() or sites.is_empty():
		return "Missing art %s." % [left.keys()]
	if triangles >= 40000:
		return "The room draws %d triangles." % triangles
	return ""


## Half sizes of the old bases. The cylinder covers are checked by radius.
func _half_size(kind: String) -> Vector2:
	match kind:
		"ore":
			return Vector2(0.46, 0.42)
		"seam", "mineral":
			return Vector2(0.46, 0.39)
		MineDepth.CASE:
			return Vector2(0.42, 0.32)
		"lost_gear", "robot_parts":
			return Vector2(0.42, 0.35)
	return Vector2(0.38, 0.38)


func _space(part: MeshInstance3D, site: Site, grid: PackedStringArray) -> String:
	var at: Vector3 = site.at
	var hanging: bool = part.name == &"FieldKit"
	var grate: bool = part.name == &"Grate"
	var flat: bool = part.name in [&"HatchCover", &"VentLip", &"Grate"]
	# Only the finds were enlarged.
	var enlarged: bool = site.kind != "seam" and part.name in [&"Specimen", &"CaseLatch"]
	var half: Vector2 = _half_size(site.kind) * (DeepFindArt.FIND_SCALE if enlarged else 1.0)
	var radius: float = 1.42 if part.name == &"HatchCover" else (0.82 if grate else 1.22)
	var frame := Transform3D(Basis.IDENTITY, at)
	if site.kind == "seam":
		frame.basis = (part.get_parent() as Node3D).global_basis.orthonormalized()
	if part.name in [&"Frame", &"Eyes"]:
		half = Vector2(0.483, 0.387)  # robot_parts.glb, unchanged
	if String(part.name).begins_with("Chip"):
		const OFFSETS: Array[Vector3] = [Vector3(-0.45, 0, -0.35), Vector3(0.42, 0, 0.30), Vector3(-0.18, 0, 0.48)]
		var offset: Vector3 = OFFSETS[int(String(part.name).right(1))]
		frame = RoundKit.pose(at + offset, Vector3(0, 90.0 * offset.x + 22.0, 0))
		half = Vector2(0.17, 0.14)
	if part.name == &"Breakdown":
		# The pile moved off the blocked cells. Compare its span along and
		# across the rock with the old double-size rubble at its new seat.
		var tones: Array[Color] = TunnelLook.RUBBLE_TONES
		var old: AABB = CaveRocks.rubble(tones, tones[0].darkened(0.15), TunnelLook.PROP_WOOD).get_aabb()
		frame = part.global_transform.orthonormalized()
		half = Vector2(old.size.x, old.size.z)
	var inverse: Transform3D = frame.affine_inverse()
	var low: float = INF
	var high: float = -INF
	for surface: int in part.mesh.get_surface_count():
		var vertices: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for p: Vector3 in part.global_transform * vertices:
			low = minf(low, p.y)
			high = maxf(high, p.y)
			if not p.is_finite() or not TunnelRock.holds_in(grid, p):
				return "reaches rock at %s." % p
			var local: Vector3 = inverse * p
			if flat and Vector2(local.x, local.z).length() > radius + 0.0001:
				return "extends beyond the old rim at %s." % p
			if not flat and not hanging and (absf(local.x) > half.x or absf(local.z) > half.y):
				return "extends beyond the old footprint at %s." % p
			if absf(p.x - at.x) > 1.25 or absf(p.z - at.z) > 1.25:
				return "spills out of its site at %s." % p
	if hanging:
		return "hangs at head height." if low < 1.8 else ""
	if high >= 1.0 or (flat and high > 0.1651):
		return "stands too high at %.3f." % high
	if part.name in [&"CaseLatch", &"Eyes"]:
		return "" if low > 0.0 else "buried in the floor."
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


## Measure each piece in the shared mesh, allowing for 8-bit vertex colours.
func _paint_bounds(mesh: Mesh, tint: Color) -> AABB:
	var bounds := AABB()
	var found: bool = false
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i: int in points.size():
			var c: Color = colors[i]
			if absi(c.r8 - tint.r8) <= 1 and absi(c.g8 - tint.g8) <= 1 and absi(c.b8 - tint.b8) <= 1:
				bounds = bounds.expand(points[i]) if found else AABB(points[i], Vector3.ZERO)
				found = true
	return bounds


func test_case_lid_clears_the_trunk_on_all_four_sides() -> String:
	var marker := Node3D.new()
	DeepFindArt.find_art(marker, MineDepth.CASE, -1)
	var trunk_part := marker.get_node("Specimen") as MeshInstance3D
	var mesh: Mesh = trunk_part.mesh
	var latch := marker.get_node("CaseLatch") as MeshInstance3D
	var plate: AABB = trunk_part.transform.affine_inverse() * latch.transform * _paint_bounds(latch.mesh, DeepFindArt.BRASS)
	marker.free()
	var trunk: AABB = _paint_bounds(mesh, DeepFindArt.LEATHER)
	var lid: AABB = _paint_bounds(mesh, DeepFindArt.CLAY)
	var bands: AABB = _paint_bounds(mesh, DeepFindArt.IRON)
	if not trunk.has_volume() or not lid.has_volume():
		return "Missing trunk or lid."
	for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		if trunk.position[axis] - lid.position[axis] < 0.003 or lid.end[axis] - trunk.end[axis] < 0.003:
			return "The lid must clear both trunk faces by at least 0.003 m on axis %d." % axis
	if bands.end.z - lid.end.z < 0.003 or lid.position.z - bands.position.z < 0.003:
		return "The iron bands sank into the lid."
	if plate.position.z >= lid.end.z or plate.end.z - lid.end.z < 0.003:
		return "The latch must sit on the front of the lid."
	return ""


func test_stone_and_quartz_seams_show_their_deposits() -> String:
	var props: ZoneDepthProps = _props()
	var finds: Array[Dictionary] = [
		{"id": "stone", "kind": "seam", "cell": Vector2i(5, 5), "node": HandMining.NODES.mine_crawl[0]},
		{"id": "quartz", "kind": "seam", "cell": Vector2i(6, 5), "node": HandMining.NODES.mine_crawl[2]},
	]
	props.build_finds({"finds": finds}, [])
	var problem: String = _outlines(props, finds)
	for find: Dictionary in finds:
		var part := props.find_node(find.id).get_node("Specimen") as MeshInstance3D
		if not _paint_bounds(part.mesh, CrawlMarks.PAINT[find.node.kind]).has_volume():
			problem = "The %s vein lost its mining colour." % find.id
	props.free()
	return problem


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
			var sites: Dictionary[String, Site] = {}
			for i: int in (3 if cleared else 1):
				sites["Rockfall/Chip%d" % i if cleared else "Rockfall/Breakdown"] = Site.new(TunnelRock.at_in(map, beside))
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


## Use the crop tests' filled triangle masks at the cave camera's play scale.
## A seam on the next wall turns a quarter turn relative to the same camera.
func _outlines(props: ZoneDepthProps, finds: Array[Dictionary]) -> String:
	var camera := IsoCamera.new()
	var view := Basis.from_euler(Vector3(deg_to_rad(camera.pitch_deg), deg_to_rad(camera.yaw_deg), 0)).inverse()
	# The crop helper samples twice per unit.
	view = view.scaled(Vector3.ONE * (1080.0 / camera.ortho_size_m * 0.5))
	camera.free()
	var masks := CropModels.new()
	for angle: float in [0.0, PI * 0.5]:
		var seen: Dictionary = {}
		for find: Dictionary in finds:
			var marker: Node3D = props.find_node(find.id)
			var faces := PackedVector3Array()
			for part: MeshInstance3D in marker.find_children("*", "MeshInstance3D", true, false):
				var pose: Transform3D = part.global_transform
				pose.origin -= marker.global_position
				faces.append_array(pose * part.mesh.get_faces())
			var outline: Dictionary = masks._outline(faces, view * Basis(Vector3.UP, angle))
			if outline.is_empty():
				return "Empty silhouette for " + str(find.kind)
			for other: String in seen:
				if masks._difference(outline, seen[other]) < 0.01:
					return "%s and %s have the same outline at %s." % [find.id, other, angle]
			seen[find.id] = outline
	return ""


func test_reordering_triangles_cannot_make_a_second_silhouette() -> String:
	var props: ZoneDepthProps = _props()
	var finds: Array[Dictionary] = [{"id": "a", "kind": "ore", "cell": Vector2i(5, 5)},
		{"id": "b", "kind": "sample", "cell": Vector2i(6, 5)}]
	props.build_finds({"finds": finds}, [])
	var faces: PackedVector3Array = (props.get_node("Find_a/Specimen") as MeshInstance3D).mesh.get_faces()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces.slice(3) + faces.slice(0, 3)
	var copy := ArrayMesh.new()
	copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	(props.get_node("Find_b/Specimen") as MeshInstance3D).mesh = copy
	props.get_node("Find_b/Specimen").scale = props.get_node("Find_a/Specimen").scale
	var problem: String = _outlines(props, finds)
	props.free()
	return "" if "same outline" in problem else "Reordered triangles passed for a new shape."


func test_two_builds_share_the_drawings_and_each_find_has_its_own_outline() -> String:
	var kinds: Array[String] = ["seam"]
	for names: Dictionary in [ZoneDepth.NAMES, MineDepth.NAMES, VallesDepth.NAMES, OlympusDepth.NAMES,
			PolarDepth.NAMES, AquiferDepth.NAMES, IceDepth.NAMES]:
		for kind: String in names:
			if not kind in kinds:
				kinds.append(kind)
	var finds: Array[Dictionary] = []
	var sites: Dictionary[String, Site] = {}
	for i: int in kinds.size():
		var cell := Vector2i(3 + i % 7, 3 + i / 7)
		finds.append({"id": kinds[i], "kind": kinds[i], "cell": cell})
		_find_site(sites, finds[-1], TunnelRock.at_in(TunnelRock.MAP, cell))
	sites["Hatch/HatchCover"] = Site.new(ZoneDepth.descent_position())
	sites["Hatch/SupportArch/FieldKit"] = Site.new(ZoneDepth.descent_position())
	var first: Dictionary[String, Mesh] = {}
	for pass_at: int in 2:
		var props: ZoneDepthProps = _props()
		props.build_finds({"finds": finds}, [])
		props.build_hatch()
		var problem: String = _room(props, sites, TunnelRock.MAP)
		if problem == "" and pass_at == 0:
			problem = _outlines(props, finds)
		if problem == "":
			for path: String in sites:
				var part := props.get_node(path) as MeshInstance3D
				if pass_at == 0:
					first[path] = part.mesh
				elif first[path] != part.mesh:
					problem = "Uncached drawing at " + path
		props.free()
		if problem != "":
			return problem
	return ""

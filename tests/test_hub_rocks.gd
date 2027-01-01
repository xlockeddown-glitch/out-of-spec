extends RefCounted
## Slice 581. Compare the actual batches to the untouched integer roll. A scene
## survey must still see the cable, the separate stones and every painted dash.

const GRID := ZoneScatter.MOON_GRID_SIZE
const EPS := 0.001
const MOONS := [Shuttle.PHOBOS, Shuttle.DEIMOS]
const SEEDS := [0, 7, 99, 424242, 14]
const PLAIN := [&"service_crate", &"cable", &"regolith_pile", &"abandoned_kit", &"pod"]
const Geometry := preload("res://tests/test_moon_scatter_look.gd")
var _geometry := Geometry.new()
var _shared: Dictionary = {}


# Intercept the real build before trail clearance removes drifts and the rope
# hides stones. Only the host pass replays the original survey footprints.
class PhobosProbe extends PhobosHub:
	var measure: Callable

	func _add_scatter() -> void:
		measure.call(self)
		super._add_scatter()


class DeimosProbe extends DeimosHub:
	var measure: Callable

	func _add_scatter() -> void:
		measure.call(self)
		super._add_scatter()


func test_original_cells_and_offsets() -> String:
	# First two rolls in reading order, including a cluster and the narrow cylinder.
	for row: Array in [
			["phobos", 0, 1, 6, 0, "service_crate", 7, -1, 14, 16],
			["phobos", 7, 0, 4, 0, "cable", 7, -3, 34, 14],
			["phobos", 424242, 1, 3, 0, "regolith_pile", -2, -4, 15, 18],
			["deimos", 0, 0, 13, 0, "abandoned_kit", -7, -9, 33, 12],
			["deimos", 1, 1, 1, 0, "pod", -16, 7, 31, 16]]:
		var list := ZoneScatter.zone_props(row[0], 0, row[1], 0)
		if list.size() <= row[2]:
			return "Missing roll %s." % [row]
		var p: Dictionary = list[row[2]]
		if p.cell != Vector2i(row[3], row[4]) or p.kind != row[5] or p.offset != Vector2i(row[6], row[7]) or p.turn != row[8] or p.scale_parts != row[9]:
			return "Roll %s became %s." % [row, p]
	return ""


func _list(kinds: Array) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for kind: StringName in kinds:
		for parts: int in [12, 14, 16, 18]:
			list.append({"kind": kind, "scale_parts": parts, "at": Vector2(9, 8), "yaw": parts * PI / 32})
	return list


func _other_zones() -> String:
	for zone: String in ZoneScatter.ZONES:
		if zone in MOONS:
			continue
		var list := _list(ZoneScatter.RECIPES.keys())
		var a := ZoneScatter.build_scatter(null, list, GRID)
		var b := ZoneScatter.build_scatter(null, list, GRID, 3, zone)
		var error := ""
		for m: MultiMeshInstance3D in a.get_children():
			var other := b.get_node(NodePath(m.name)) as MultiMeshInstance3D
			var mesh := m.multimesh.mesh
			if other == null or other.multimesh.mesh.get_class() != mesh.get_class() or not other.multimesh.mesh.get_aabb().is_equal_approx(mesh.get_aabb()):
				error = "%s changed %s." % [zone, m.name]
			elif mesh is ArrayMesh and mesh != other.multimesh.mesh:
				error = "%s replaced shared %s." % [zone, m.name]
			elif m.name == &"cable" and not mesh is BoxMesh:
				error = "%s inherited the windrow." % zone
		a.free()
		b.free()
		if error != "":
			return error
	return ""


func test_cold_and_warm_batches() -> String:
	var source := (load("res://scripts/world/hub_rocks.gd") as GDScript).source_code
	for draw: String in ["randf", "randi", "randomize", "RandomNumberGenerator", "seed("]:
		if source.contains(draw):
			return "Unexpected random draw in hub art: " + draw
	ZoneScatter.reset()
	var error := _other_zones()
	if error != "":
		return error
	for moon: String in MOONS:
		var kinds: Array = ZoneEnvDressing.extra(moon).keys()
		kinds.append_array(PLAIN.slice(0, 3) if moon == Shuttle.PHOBOS else PLAIN.slice(3))
		var list := _list(kinds)
		for cold: bool in [true, false]:
			if cold:
				ZoneScatter.reset()
				HubRocks._made.clear()
				HubRocks._sources.clear()
				_shared.clear()
			seed(581)
			var expected := randi()
			seed(581)
			var root := ZoneScatter.build_scatter(null, list, GRID, 3, moon)
			if randi() != expected:
				error = "%s changed the global random stream, cold %s." % [moon, cold]
			if error == "":
				error = _batches(root, moon, list, null)
			root.free()
			if error != "":
				return error
		for kind: StringName in ZoneEnvDressing.extra(moon):
			var size := Vector3(ZoneScatter.RECIPES[kind][1]) / 16
			var mesh := HubRocks.scatter(moon, kind, size, null, Transform3D.IDENTITY)
			error = _geometry._geometry(mesh, 260, true)
			if error != "":
				return "%s missing %s: %s" % [moon, kind, error]
	return _other_zones()


func _batches(root: Node3D, moon: String, list: Array[Dictionary], relief: MoonProps.Relief) -> String:
	if not root.find_children("*", "CollisionObject3D", true, false).is_empty() or not root.find_children("*", "CollisionShape3D", true, false).is_empty():
		return "Collision under ZoneScatter."
	var index := 0
	var added := 0
	for kind: StringName in ZoneScatter.RECIPES:
		var group := list.filter(func(p: Dictionary) -> bool: return p.kind == kind)
		if group.is_empty():
			continue
		if index >= root.get_child_count():
			return "Missing batch %s." % kind
		var batch := root.get_child(index) as MultiMeshInstance3D
		index += 1
		if not batch or batch.name != kind or batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return "Wrong batch for %s." % kind
		var mm := batch.multimesh
		var placed: Array = batch.get_meta(ZoneTrail.PLACED_META, [])
		if not mm.use_colors or mm.instance_count != group.size() or placed.size() != group.size():
			return "Wrong instance count or colors for %s." % kind
		var key := moon + "/" + String(kind)
		if not mm.mesh is ArrayMesh or mm.mesh != _shared.get_or_add(key, mm.mesh):
			return "%s is a primitive or was rebuilt." % key
		var fit := ZoneScatter.model_fit(kind)
		var size := Vector3(ZoneScatter.RECIPES[kind][1]) / 16
		var bounds := fit * mm.mesh.get_aabb()
		if bounds.position.y > -size.y * 0.5 - 0.074 or absf(bounds.end.y - size.y * 0.5) > EPS:
			return "%s height %s." % [key, bounds]
		if kind in PLAIN:
			var old := 24 if kind == &"pod" else 12
			added += group.size() * (MoonKit.triangles(mm.mesh) - old)
			var err := _geometry._geometry(mm.mesh, 200 if kind in [&"cable", &"regolith_pile"] else 260, true)
			if err != "":
				return "%s %s" % [kind, err]
			var tones := {}
			for c: Color in mm.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
				tones[c] = true
			if tones.size() < 3 or mm.mesh.get_surface_count() != 1 or mm.mesh.surface_get_material(0) != MoonKit.paint():
				return "%s paint." % kind
		else:
			var original: Mesh = ZoneScatter._model_mesh(kind, ZoneScatter.RECIPES[kind][3])
			if original != null:
				if original == mm.mesh or original.get_surface_count() != mm.mesh.get_surface_count():
					return "%s reused the source or changed its surface count." % kind
				for surface: int in original.get_surface_count():
					var old_indices: PackedInt32Array = original.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
					var new_indices: PackedInt32Array = mm.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
					if original.surface_get_material(surface) != mm.mesh.surface_get_material(surface) or old_indices != new_indices:
						return "%s changed material or triangle count on surface %d." % [kind, surface]
					if _far(original, surface) != _far(mm.mesh, surface):
						return "%s lost the lighter far versions of surface %d." % [kind, surface]
		for i: int in group.size():
			var p: Dictionary = group[i]
			# Recover the recipe center independently of the drawing helper.
			var scale_m := float(p.scale_parts) / 16.0
			var cell: Vector2 = p.at - Vector2(10.5, 10.5)
			var center := Vector3(cell.x * 3, size.y * scale_m * 0.5, cell.y * 3)
			var turn := Basis(Vector3.UP, p.yaw) * Basis.from_scale(Vector3.ONE * scale_m)
			var expected := Transform3D(turn, center) * fit
			var actual: Transform3D = placed[i]
			if DisplayServer.get_name() != "headless":
				actual = mm.get_instance_transform(i)
			if actual.origin.distance_to(expected.origin) > EPS or not actual.basis.is_equal_approx(expected.basis):
				return "%s instance %d transform at %s, expected %s." % [kind, i, actual.origin, expected.origin]
			if relief != null:
				var why := _foot(mm.mesh, kind, size, fit, actual, relief)
				if why != "":
					return "%s instance %d %s" % [kind, i, why]
	if added > 15000:
		return "Scatter alone added %d triangles." % added
	return "" if index == root.get_child_count() else "Extra batch."


## The far versions of a surface, as [edge length, index bytes]. A run without a window may have none on both sides.
func _far(mesh: Mesh, surface: int) -> Array:
	var out := []
	for lod: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), surface).get("lods", []):
		out.append([snappedf(lod.edge_length, 0.00001), lod.index_data])
	return out


## How far the housing's front stands behind the back of the lit vent panel, at the panel's middle and edges.
func _vent_gap(mouth: Node3D) -> float:
	var panel: MeshInstance3D
	var housing: MeshInstance3D
	for m: Node in mouth.get_children():
		if m is MeshInstance3D and m.position.is_equal_approx(Vector3(1.85, 0.56, -0.84)):
			panel = m
		elif m is MeshInstance3D and m.position.is_equal_approx(Vector3(1.85, 0.46, -1.15)):
			housing = m
	if panel == null or housing == null:
		return INF
	var box := panel.transform * panel.mesh.get_aabb()
	var solid := housing.mesh.generate_triangle_mesh()
	var worst := -INF
	for x: float in [0.02, 0.5, 0.98]:
		for y: float in [0.02, 0.5, 0.98]:
			var at := box.position + Vector3(box.size.x * x, box.size.y * y, 0.0)
			var hit := solid.intersect_ray(housing.transform.affine_inverse() * (at + Vector3.BACK), Vector3.FORWARD)
			worst = maxf(worst, INF if hit.is_empty() else at.z - (housing.transform * (hit.position as Vector3)).z)
	return worst


func _foot(mesh: Mesh, kind: StringName, size: Vector3, fit: Transform3D, pose: Transform3D, ground: MoonProps.Relief) -> String:
	var high := -INF
	var buried := false
	for s: int in mesh.get_surface_count():
		var feet := {}
		var arrays := mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i: int in points.size():
			var p := fit * points[i]
			if absf(p.x) > size.x * 0.5 + EPS or absf(p.z) > size.z * 0.5 + EPS or (kind == &"pod" and Vector2(p.x, p.z).length() > 0.25 + EPS):
				return "outside recipe at %s." % p
			var at := pose * points[i]
			if p.y >= size.y * 0.5 - EPS:
				high = maxf(high, at.y - ground.height(at))
			if p.y < -size.y * 0.5 - 0.073:
				if at.y > ground.height(at) - 0.01:
					return "loose foot at %s." % at
				feet[i] = at
				buried = true
		for i: int in indices.size():
			var a := indices[i]
			var b := indices[i + 1 if i % 3 != 2 else i - 2]
			if feet.has(a) and feet.has(b):
				for t: float in [0.25, 0.5, 0.75]:
					var at: Vector3 = feet[a].lerp(feet[b], t)
					if at.y > ground.height(at) - 0.01:
						return "exposed skirt at %s." % at
	return "" if high > 0.035 and buried else "missing foot or crest."


func _survey(hub: PhobosHub, moon: String) -> String:
	var found := ZoneTrailsOpen.survey(hub, moon)
	if hub.find_children("ZoneScatter", "Node3D", true, false).size() != 1:
		return "Expected one scatter root."
	if moon == Shuttle.PHOBOS:
		var trunk := hub.get_node("UtilityProps").get_child(2).get_child(0) as MeshInstance3D
		var box := trunk.global_transform * trunk.mesh.get_aabb()
		var rect := Rect2(-9.61, -10.7, 0.22, 4.8)
		if box.position.distance_to(Vector3(-9.61, 0, -10.7)) > EPS or absf(box.end.y - 0.05) > EPS:
			return "West cable trunk moved from the ground, top %.3f m." % box.end.y
		var flat := false
		for f: Dictionary in found.flats:
			if rect.is_equal_approx(f.rect) and absf(f.top - 0.05) < EPS and is_zero_approx(f.radius):
				flat = true
		if not flat:
			return "West cable trunk missing from rectangular flats."
		var gap := _vent_gap(hub.get_node("TunnelMouthDetail"))
		if gap > EPS:
			return "The lit vent panel hangs %.3f m clear of its housing." % gap
	for m: Node in hub.get_node("RegolithScatter").get_children():
		if m is MeshInstance3D:
			var bounds: AABB = m.transform * m.mesh.get_aabb()
			if not found.blocks.has(Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)):
				return "Stone at %s no longer blocks." % m.position
	var panel := hub.get_node("BoardPanel") as MeshInstance3D
	if absf(panel.mesh.get_aabb().end.z - 0.06) > EPS:
		return "Moved notice board face."
	var paths := ["BoardPanel", "BoardTrim", "Starfield", "UtilityProps"]
	if moon == Shuttle.PHOBOS:
		paths.append_array(["HookTrim", "Grille", "GrilleTear", "ShedSkin", "TunnelMouthDetail"])
	else:
		paths.append("Camp/CampSpot")
	for path: String in paths:
		var node := hub.get_node(path)
		var pieces := node.find_children("*", "MeshInstance3D", true, false)
		if node is MeshInstance3D:
			pieces.append(node)
		for m: MeshInstance3D in pieces:
			if m.visible and (m.mesh is BoxMesh or m.mesh is PrismMesh):
				return "Bare %s in %s." % [m.name, path]
	return ""


func _before(hub: PhobosHub, moon: String, guest: bool, before: Array) -> void:
	if not guest:
		# The previous panels, ties and housing all had rectangular footprints.
		# Use their nominal dimensions here, without any fit or lathe math.
		var sizes := [Vector3(0.32, 0.12, 0.32), Vector3(0.14, 2.55, 0.14), Vector3(0.2, 0.16, 0.2)]
		var pieces := {"BoardPanel": Vector3(3, 1.8, 0.12)}
		var trim := hub.get_node("BoardTrim")
		for i: int in 6:
			(trim.get_child(i) as MeshInstance3D).mesh = CuteLook.box_mesh(sizes[i % 3])
		var runs := [8.2, 4.0, 4.8] if moon == Shuttle.PHOBOS else [3.4, 2.4]
		for i: int in runs.size():
			_cable_bounds(hub.get_node("UtilityProps").get_child(i), runs[i])
		if moon == Shuttle.PHOBOS:
			pieces["ShedSkin"] = Vector3(0.6, 0.18, 0.3)
			pieces["Grille"] = Vector3(1.6, 1, 0.1)
			pieces["GrilleTear"] = Vector3(0.7, 0.6, 0.05)
			var mouth := hub.get_node("TunnelMouthDetail")
			(mouth.get_child(6) as MeshInstance3D).mesh = CuteLook.box_mesh(Vector3(0.68, 0.92, 0.56))
			_cable_bounds(mouth.get_child(-1), 2.8)
		for path: String in pieces:
			(hub.get_node(path) as MeshInstance3D).mesh = CuteLook.box_mesh(pieces[path])
	before.append_array(_snapshot(hub, moon))


func _cable_bounds(run: Node, length_m: float) -> void:
	var sizes := [Vector3(length_m, 0.05, 0.22), Vector3(length_m - 0.16, 0.03, 0.07), Vector3(0.14, 0.065, 0.26)]
	for part: MeshInstance3D in run.get_children():
		part.mesh = CuteLook.box_mesh(sizes[mini(part.get_index(), 2)])


func _snapshot(hub: PhobosHub, moon: String) -> Array:
	var found := ZoneTrailsOpen.survey(hub, moon)
	var result := [found, ZoneTrailsOpen.blocked_cells(found), ZoneTrailsOpen.routes(found, moon),
		ZoneTrailsOpen.markers(found, moon, GameState.world_seed)]
	if hub.has_node("ZoneTrail"):
		result.append(hub.get_node("ZoneTrail").get_meta(ZoneTrail.PLACED_META))
	for m: MeshInstance3D in hub.get_node("RegolithScatter").find_children("*", "MeshInstance3D", true, false):
		result.append([m.transform, m.visible])
	return result


func _same(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	if a == b:
		return true
	if a is Array or a is Dictionary:
		if a.size() != b.size():
			return false
		for key: Variant in (a.keys() if a is Dictionary else range(a.size())):
			if (a is Dictionary and not b.has(key)) or not _same(a[key], b[key]):
				return false
		return true
	if a is Rect2:
		return a.position.distance_to(b.position) <= EPS and a.size.distance_to(b.size) <= EPS
	if a is Transform3D:
		return a.origin.distance_to(b.origin) <= EPS and a.basis.is_equal_approx(b.basis)
	if a is Vector3:
		return a.distance_to(b) <= EPS
	return a is float and absf(a - b) <= EPS


func _visit(moon: String, farm: int) -> String:
	GameState.world_seed = farm
	var raw := ZoneScatter.zone_props(moon, 0, farm, 0)
	var keep := ZoneScatter.zone_keep_clear(moon, 0, {}, farm, 0)
	# Slice 580 counts in SEEDS order, reconstructed from the parent integer roll.
	var slot := SEEDS.find(farm)
	var counts := [135, 87, 92, 103, 106] if moon == Shuttle.PHOBOS else [55, 35, 44, 36, 51]
	if slot < 0 or raw.size() != counts[slot]:
		return "Unexpected roll count %d." % raw.size()
	var list := raw.filter(UmbraLedge.clear_of_rope).filter(SlabProp.clear_of_slab) if moon == Shuttle.PHOBOS else raw.filter(StrayShelf.away).filter(DeimosJump.away)
	var path := SceneSwitcher.PHOBOS_SCENE if moon == Shuttle.PHOBOS else SceneSwitcher.DEIMOS_SCENE
	var first := []
	list = list.filter(PhobosHub.clear_of_animal.bind(moon))
	var baseline := []
	for guest: bool in [false, true]:
		FarmCommands.guest = guest
		GameClock.elapsed_days = 5.25 if guest else 0.25
		GameState.camps_open.clear()
		if guest:
			GameState.camps_open.append(Shuttle.DEIMOS)
		GameState.deimos_cache = {"day": GameClock.get_day_index(), "opened": guest, "fallback_paid": false}
		var hub := (load(path) as PackedScene).instantiate() as PhobosHub
		hub.set_script(PhobosProbe if moon == Shuttle.PHOBOS else DeimosProbe)
		var before := []
		hub.set("measure", _before.bind(moon, guest, before))
		(Engine.get_main_loop() as SceneTree).root.add_child(hub)
		var error := _survey(hub, moon)
		if error == "":
			error = _batches(hub.get_node("ZoneScatter"), moon, list, MoonProps.Relief.new(hub))
		if error == "" and moon == Shuttle.DEIMOS:
			var spot := hub.get_node("Camp/CampSpot") as Node3D
			var tent := spot.get_child(0) as MeshInstance3D
			var cost := 0
			for i: int in 3:
				var piece := spot.get_child(i) as MeshInstance3D
				if not piece.mesh is ArrayMesh:
					error = "Unformed camp piece %d." % i
					break
				cost += MoonKit.triangles(piece.mesh)
				var box := piece.transform * piece.mesh.get_aabb()
				if not AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 1.4, 3)).grow(EPS).encloses(box):
					error = "Tent assembly outside the camp."
			# 1,644 since the camp got the quilted bedroll of the other camps (slice 942).
			if cost > 1700 or tent.mesh.get_aabb().size.distance_to(Vector3(2, 1.4, 2.2)) > EPS:
				error = "Canopy size or cost %d." % cost
			# A pole that sticks out over the ridge squashes the cloth into the size of the old tent.
			for side: float in [-0.6, 0.6]:
				var cloth := _geometry._top(tent.mesh.get_faces(), Vector3(side, 0, 0.3)) + tent.position.y
				if cloth < 0.95:
					error = "Canopy only %.2f m high beside the ridge." % cloth
			if spot.visible != guest or (hub.get_node("CacheOpened") as Node3D).visible != guest:
				error = "Camp or cache state."
		if not guest:
			baseline = before
			first = _snapshot(hub, moon)
		elif baseline.is_empty() or not _same(baseline, before):
			error = "Survey or regolith changed before drift removal."
		elif not _same(first, _snapshot(hub, moon)) or raw != ZoneScatter.zone_props(moon, 0, farm, 6) or keep != ZoneScatter.zone_keep_clear(moon, 0, {}, farm, 6):
			error = "Guest day changed the roll, survey, routes, trail or regolith."
		hub.free()
		if error != "":
			return error
	return ""


func test_hub_placements_and_survey() -> String:
	_shared.clear()
	var farm := GameState.world_seed
	var day := GameClock.elapsed_days
	var role := FarmCommands.guest
	var camps := GameState.camps_open.duplicate()
	var cache := GameState.deimos_cache
	var problem := ""
	for moon: String in MOONS:
		var plans := {}
		for value: int in SEEDS:
			plans[MoonPlans.variant(moon, value)] = true
			var why := _visit(moon, value)
			if why != "":
				problem = "%s seed %d %s" % [moon, value, why]
				break
		if problem != "":
			break
		if plans.size() != 3:
			problem = "Missing plan on " + moon
	GameState.world_seed = farm
	GameClock.elapsed_days = day
	FarmCommands.guest = role
	GameState.camps_open.assign(camps)
	GameState.deimos_cache = cache
	return problem


func test_cute_hub_contracts() -> String:
	# Run the hub checks of the other suites, including both sides of
	# each site's clearance and the solids at the chair and console.
	var pins := preload("res://tests/test_moon_hubs_look2.gd").new()
	var props := preload("res://tests/test_moon_props.gd").new()
	var look := preload("res://tests/test_cute_look.gd").new()
	var hubs := preload("res://tests/test_moon_hubs_look.gd").new()
	var checks: Array[Callable] = [
			pins.test_pinned_collisions_areas_spots_arrive_and_click_targets_unchanged,
			pins.test_new_props_keep_clear_of_spots_and_camp_footprint,
			pins._second_pass_problem, pins._shadow_problem, pins._light_problem,
			pins.test_mars_halo_culls_front_faces_and_has_no_wide_box,
			hubs.test_phobos_and_deimos_hubs_build_deterministically,
			hubs.test_named_nodes_exist_on_both_hubs,
			hubs.test_the_cute_pad_is_flat_and_only_to_look_at,
			hubs.test_the_drift_lies_on_the_pads_rim_out_of_the_way,
			hubs.test_each_pad_has_its_own_paint_and_number,
			hubs.test_collision_counts_lights_and_spots_are_unchanged,
			hubs.test_phobos_and_deimos_differ_in_look_constants,
			props.test_the_cute_look_stands_each_prop_with_no_collision,
			props.test_the_hubs_share_one_mesh_and_one_painted_material,
			props.test_the_consoles_keep_their_solid_and_the_own_moon_keeps_its_console,
			props.test_the_pod_solid_grows_only_as_far_as_the_chair,
			props.test_a_prop_is_built_the_same_twice_and_stays_light,
			props.test_each_hub_gets_exactly_the_pieces_the_table_says,
			props.test_frostline_has_its_own_shop_and_keeps_its_sign,
			props.test_the_belt_shop_sign_stands_over_the_awning,
			props.test_every_new_prop_is_seen_grounded_in_place_and_not_oversized,
			props.test_no_part_of_a_prop_floats_clear_of_the_rest,
			props.test_the_checks_fail_with_the_old_numbers,
			props.test_doors_windows_glass_and_rims_stand_proud_of_what_they_sit_on,
			look.test_box_mesh,
			look.test_ground_shader,
			look.test_post_shader,
			look.test_cute_props_switch_on,
			look.test_cute_farm_names]
	for check: Callable in checks:
		var error: String = check.call()
		if error != "":
			return "%s %s" % [check.get_method(), error]
	return ""


func _lift(deck: PhobosDeep, mesh: Mesh) -> String:
	var root := deck._deck_root
	var prop := root.get_node("LiftDownProp") as Node3D
	var click := root.get_node("LiftDown") as Clickable
	var shape := click.get_child(0) as CollisionShape3D
	if PhobosDepth.LIFT_DOWN_CELL != Vector2i(7, 6) or PhobosDepth.REACH_M != 6.0:
		return "Changed the lift cell or reach."
	if prop.position.length() > EPS or click.position.distance_to(Vector3(0, 0.8, 0)) > EPS or click.collision_layer != 8 or click.collision_mask != 0:
		return "Moved lift or changed click layers."
	if not shape.shape is BoxShape3D or (shape.shape as BoxShape3D).size.distance_to(Vector3(2.2, 1.6, 2.2)) > EPS or not click.clicked.is_connected(deck._on_lift_down):
		return "Lift box or connection changed."
	var label := prop.get_child(1) as Label3D
	if not label or label.text != "DOWN TO DECK 2" or absf(label.position.y - 1.4) > EPS or click.hint != "Lift down to Station deck 2: the old crew's workrooms":
		return "Lift label or hint changed."
	var problem := _geometry._geometry(mesh, 1200)
	if problem != "":
		return problem
	var bounds := mesh.get_aabb()
	if bounds.end.y > 0.14 + EPS or absf(bounds.position.y + 0.07) > EPS:
		return "Pressure hatch outside plate seam or step height."
	if mesh.get_surface_count() != 1 or mesh.surface_get_material(0) != MoonKit.paint():
		return "Expected a single painted lift surface."
	var faces := mesh.get_faces()
	for p: Vector3 in faces:
		if Vector2(p.x, p.z).length() > 1.0 + EPS:
			return "Overhang at %s." % p
	for i: int in 48:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, (i + 0.25) * TAU / 48)
		var center := _geometry._top(faces, ray * 0.08)
		var rim := _geometry._top(faces, ray * 0.86)
		var low := _geometry._top(faces, ray * 0.62)
		if center < 0.02 - EPS or center > 0.04 + EPS or low < 0.02 - EPS or rim < 0.10 - EPS or rim > 0.13 + EPS or rim - maxf(low, center) < 0.06 - EPS:
			return "Lift rim sample %d: center %.3f, platform %.3f, rim %.3f m." % [i, center, low, rim]
	if not PhobosDeep.LIFT_ARRIVE_OFFSET.is_equal_approx(Vector3(0, 0, 2.2)):
		return "Changed the return from deck 2."
	var grid: PackedStringArray = deck.layout_data.grid
	for y: int in range(6, 10):
		if grid[y][7] != ".":
			return "Trunk blocked on row %d." % y
	for body: StaticBody3D in root.find_children("*", "StaticBody3D", true, false):
		for solid: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			var box := solid.shape as BoxShape3D
			if box == null:
				continue
			var wall := body.transform * solid.transform * AABB(-box.size * 0.5, box.size)
			if wall.intersects(AABB(Vector3(-0.4, 0.2, -0.4), Vector3(0.8, 1.2, 3))):
				return "Solid on the lift or return."
	return ""


func test_lift_rim_and_return() -> String:
	var deck := PhobosDeep.new()
	var problem := ""
	var first: Mesh
	for day: int in [1, 6]:
		deck._build_deck(day)
		var prop := deck._deck_root.get_node("LiftDownProp")
		var hatch := prop.get_child(0) as MeshInstance3D
		if prop.get_child_count() != 2 or not hatch or not hatch.transform.is_equal_approx(Transform3D.IDENTITY):
			problem = "Expected one pressure hatch at the lift."
		elif first != null and first != hatch.mesh:
			problem = "Rebuilt the pressure hatch."
		else:
			first = hatch.mesh
			problem = _lift(deck, first)
		if problem != "":
			break
	deck.free()
	return problem

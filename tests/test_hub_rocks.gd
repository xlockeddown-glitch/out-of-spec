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
	HubRocks._made.clear()
	_shared.clear()
	var error := _other_zones()
	for moon: String in MOONS:
		var kinds: Array = ZoneEnvDressing.extra(moon).keys()
		kinds.append_array(PLAIN.slice(0, 3) if moon == Shuttle.PHOBOS else PLAIN.slice(3))
		var list := _list(kinds)
		for cold: bool in [true, false]:
			if cold:
				ZoneScatter.reset()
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
			var err := _geometry._geometry(mm.mesh, 200 if kind in [&"cable", &"regolith_pile"] else 260, true)
			if err != "":
				return "%s %s" % [kind, err]
			var tones := {}
			for c: Color in mm.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
				tones[c] = true
			if tones.size() < 3 or mm.mesh.get_surface_count() != 1 or mm.mesh.surface_get_material(0) != MoonKit.paint():
				return "%s paint." % kind
		for i: int in group.size():
			var p: Dictionary = group[i]
			var pose := ZoneScatter.transform_of(p, GRID)
			var expected := pose * fit
			var actual: Transform3D = placed[i]
			if actual.origin.distance_to(expected.origin) > EPS or not actual.basis.is_equal_approx(expected.basis):
				return "%s instance %d transform at %s, expected %s." % [kind, i, actual.origin, expected.origin]
			if relief != null:
				var why := _foot(mm.mesh, kind, size, fit, actual, relief)
				if why != "":
					return "%s instance %d %s" % [kind, i, why]
	return "" if index == root.get_child_count() else "Extra batch."


func _foot(mesh: Mesh, kind: StringName, size: Vector3, fit: Transform3D, pose: Transform3D, ground: MoonProps.Relief) -> String:
	var high := -INF
	var feet := {}
	for s: int in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i: int in points.size():
			var p := fit * points[i]
			if absf(p.x) > size.x * 0.5 + EPS or absf(p.z) > size.z * 0.5 + EPS or (kind == &"pod" and Vector2(p.x, p.z).length() > 0.25 + EPS):
				return "outside recipe at %s." % p
			var at := pose * points[i]
			high = maxf(high, at.y - ground.height(at))
			if p.y < -size.y * 0.5 - 0.073:
				if at.y > ground.height(at) - 0.01:
					return "loose foot at %s." % at
				feet[Vector2i(s, i)] = at
		for i: int in indices.size():
			var a := Vector2i(s, indices[i])
			var b := Vector2i(s, indices[i + 1 if i % 3 != 2 else i - 2])
			if feet.has(a) and feet.has(b):
				for t: float in [0.25, 0.5, 0.75]:
					var at: Vector3 = feet[a].lerp(feet[b], t)
					if at.y > ground.height(at) - 0.01:
						return "exposed skirt at %s." % at
	return "" if high > 0.035 and not feet.is_empty() else "missing foot or crest."


func _survey(hub: PhobosHub, moon: String) -> String:
	var found := ZoneTrailsOpen.survey(hub, moon)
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
			if m.mesh is BoxMesh or m.mesh is PrismMesh:
				return "Bare %s in %s." % [m.name, path]
	return ""


func _snapshot(hub: PhobosHub, moon: String) -> Array:
	var found := ZoneTrailsOpen.survey(hub, moon)
	var result := [found, ZoneTrailsOpen.blocked_cells(found), ZoneTrailsOpen.routes(found, moon),
		hub.get_node("ZoneTrail").get_meta(ZoneTrail.PLACED_META)]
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
	var list := raw.filter(UmbraLedge.clear_of_rope) if moon == Shuttle.PHOBOS else raw
	var path := SceneSwitcher.PHOBOS_SCENE if moon == Shuttle.PHOBOS else SceneSwitcher.DEIMOS_SCENE
	var first := []
	for guest: bool in [false, true]:
		FarmCommands.guest = guest
		GameClock.elapsed_days = 5.25 if guest else 0.25
		GameState.camps_open.clear()
		if guest:
			GameState.camps_open.append(Shuttle.DEIMOS)
		GameState.deimos_cache = {"day": GameClock.get_day_index(), "opened": guest, "fallback_paid": false}
		var hub := (load(path) as PackedScene).instantiate() as PhobosHub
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
				cost += MoonKit.triangles(piece.mesh)
				var box := piece.transform * piece.mesh.get_aabb()
				if not AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 1.4, 3)).grow(EPS).encloses(box):
					error = "Tent assembly outside the camp."
			if cost > 1200 or tent.mesh.get_aabb().size.distance_to(Vector3(2, 1.4, 2.2)) > EPS:
				error = "Canopy size or cost %d." % cost
			if spot.visible != guest or (hub.get_node("CacheOpened") as Node3D).visible != guest:
				error = "Camp or cache state."
		if not guest:
			first = _snapshot(hub, moon)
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
	# Run just the cute cases of the mixed suites, including both sides of
	# each site's clearance and the solids at the chair and console.
	var pins := preload("res://tests/test_moon_hubs_look2.gd").new()
	var props := preload("res://tests/test_moon_props.gd").new()
	var look := preload("res://tests/test_cute_look.gd").new()
	var hubs := preload("res://tests/test_moon_hubs_look.gd").new()
	for check: Callable in [pins.test_pinned_collisions_areas_spots_arrive_and_click_targets_unchanged,
			pins.test_new_props_keep_clear_of_spots_and_camp_footprint, pins._second_pass_problem.bind(true),
			pins._shadow_problem.bind(true), pins._light_problem.bind(true),
			hubs.test_the_cute_pad_is_flat_and_only_to_look_at, hubs.test_the_drift_lies_on_the_pads_rim_out_of_the_way,
			hubs.test_each_pad_has_its_own_paint_and_number, props.test_the_pod_solid_grows_only_as_far_as_the_chair,
			props.test_the_consoles_keep_their_solid_and_the_own_moon_keeps_its_console,
			props.test_every_new_prop_is_seen_grounded_in_place_and_not_oversized,
			look.test_box_mesh]:
		var error: String = check.call()
		if error != "":
			return "%s %s" % [check.get_method(), error]
	return ""


func _lift(deck: PhobosDeep, mesh: Mesh) -> String:
	var root := deck._deck_root
	var prop := root.get_node("LiftDownProp") as Node3D
	var click := root.get_node("LiftDown") as Clickable
	var shape := click.get_child(0) as CollisionShape3D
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
	var faces := mesh.get_faces()
	for p: Vector3 in faces:
		if maxf(absf(p.x), absf(p.z)) > 1.0 + EPS:
			return "Overhang at %s." % p
	for i: int in 48:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, (i + 0.25) * TAU / 48)
		var center := _geometry._top(faces, ray * 0.08)
		var rim := _geometry._top(faces, ray * 0.86)
		var low := _geometry._top(faces, ray * 0.62)
		if center < 0.02 - EPS or center > 0.04 + EPS or low < 0.02 - EPS or rim < 0.10 - EPS or rim > 0.13 + EPS or rim - maxf(low, center) < 0.06 - EPS:
			return "Lift rim sample %d: center %.3f, platform %.3f, rim %.3f m." % [i, center, low, rim]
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

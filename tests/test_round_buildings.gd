extends RefCounted
## Inspect the imported triangles, including the transforms used on the farm.
const FRESH_MODELS_EACH_TEST := true


func _triangles(root: Node3D) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.is_visible_in_tree():
			faces.append_array((root.global_transform.affine_inverse() * part.global_transform) * part.mesh.get_faces())
	return faces


func test_receiver_meets_the_beam() -> String:
	GameState.new_farm()
	GameState.world_seed = 1234  # Same layout as the farm floor inventory.
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var tower := farm.get_node("WorldView/WorldViewport/World/SatelliteRelay") as SatelliteRelay
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	tower._apply_upgrade(true)
	var result: String = _tower_check(tower)
	if result == "":
		result = _tag_check(tower)
	var solids: int = 0
	for node: Node in farm.find_children("*", "", true, false):
		if node is CollisionObject3D or node is CollisionShape3D or (node is CSGShape3D and node.use_collision):
			solids += 1
	if solids != 1033:  # Includes the rod bench, slice 833's diner counter and its shape, and slice 1130's Try-Out Corner (four solids with their shapes) and slice 1131's three tables and dust meter there and slice 1235's breakfast table with its shape and slice 1132's two boot washers and slice 1181's basket for Dr. Lin and slice 1185's project board with its shape and slice 1268's seven shop fronts with their shapes, as in test_cute_floors.
		result = "Farm inventory has %d solid entries." % solids
	farm.free()
	GameState.new_farm()
	return result


func _tower_check(tower: SatelliteRelay) -> String:
	for part: Node in tower.find_children("*", "CSGShape3D", true, false):
		if (part as Node3D).is_visible_in_tree():
			return "Greybox still visible at " + str(part.name)
	var feed := tower.find_child("receiver", true, false) as MeshInstance3D
	var dish := tower.find_child("dish", true, false) as MeshInstance3D
	var beam: Vector3 = tower.get_uplink_point()
	if not feed or not dish or feed.to_global(feed.get_aabb().get_center()).distance_to(beam) > 0.01:
		return "Receiver missed the beam."
	if not dish.get_aabb().grow(0.01).has_point(dish.to_local(beam)):
		return "Dish missed the receiver."
	if tower.to_local(beam) != SatelliteRelay.DISH_AT or tower.position != Vector3(-70, 0, -70):
		return "The relay or its beam moved."
	if tower.beacon.visible != RoadLamps.glow_now() or tower._lamps.size() != 3:
		return "Relay lighting differs from the road."
	var faces: PackedVector3Array = _triangles(tower)
	var bottom: float = INF
	var top: float = -INF
	var shaft := AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 17.5, 3))
	for v: Vector3 in faces:
		bottom = minf(bottom, v.y)
		top = maxf(top, v.y)
		if not shaft.grow(0.002).has_point(v):
			var offset: Vector3 = (v - SatelliteRelay.DISH_AT).abs()
			if offset[offset.max_axis_index()] > SatelliteRelay.DISH_HALF_M + 0.002:
				return "Tower outside the hover boxes at %s." % v
	print("  Relay uses %d triangles." % (faces.size() / 3))
	if absf(bottom) > 0.002 or absf(top - SatelliteRelay.TOP_M) > 0.002 or faces.size() > 36000:
		return "Relay height, foot or cost changed."
	return ""


## The red tag rests on the front of a leg: no part of the mast comes through the card,
## and the string starts close to the leg.
func _tag_check(tower: SatelliteRelay) -> String:
	var tag := tower.get_node_or_null("RedTag") as RedTag
	if not tag:
		return "No red tag on the relay."
	tag.visible = false
	var into: Transform3D = tag.global_transform.affine_inverse() * tower.global_transform
	var mast: PackedVector3Array = into * _triangles(tower)
	var half: float = RedTag.CARD.x * 0.5
	var back: float = -RedTag.CARD.z * 0.5
	for i: int in range(0, mast.size(), 3):
		for step: int in 9:
			var y: float = -RedTag.STRING_M - RedTag.CARD.y * step / 8.0
			var x: float = lerpf(-half, half, step / 8.0)
			var across: Variant = Geometry3D.segment_intersects_triangle(Vector3(-half, y, back), Vector3(half, y, back), mast[i], mast[i + 1], mast[i + 2])
			var down: Variant = Geometry3D.segment_intersects_triangle(Vector3(x, -RedTag.STRING_M, back), Vector3(x, -RedTag.STRING_M - RedTag.CARD.y, back), mast[i], mast[i + 1], mast[i + 2])
			if across != null or down != null:
				return "The mast comes through the red tag."
	var gap: float = INF
	for i: int in range(0, mast.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(Vector3.ZERO, Vector3(0, 0, -1), mast[i], mast[i + 1], mast[i + 2])
		if hit != null:
			gap = minf(gap, -(hit as Vector3).z * tag.scale.z)
	if gap > 0.08:
		return "The red tag hangs %.2f m off the leg." % gap
	return ""


func _camera_back(root: Node3D) -> Vector3:
	var camera := IsoCamera.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(camera)
	var back: Vector3 = root.global_basis.inverse() * camera.global_basis.z
	camera.free()
	return back


func test_cute_shed_and_all_three_signs() -> String:
	var shed := MaybeShed.build_entrance()
	(Engine.get_main_loop() as SceneTree).root.add_child(shed)
	var old: String = GameState.maybe_state.sign
	var result: String = _shed_check(shed)
	GameState.maybe_state.sign = old
	GameState.maybe_changed.emit()
	shed.free()
	return result


func _shed_check(shed: Node3D) -> String:
	var shell := shed.get_child(1) as Node3D
	if not shell or shell.scene_file_path != "res://assets/voxels_cute/maybe_shed.glb" or not shell.is_visible_in_tree():
		return "Missing the rounded shed. Loaded " + shell.scene_file_path
	var shape := shed.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	if (shape.shape as BoxShape3D).size != Vector3(6.2, 3.2, 4.6) or shape.position != Vector3.UP * 1.6:
		return "Shed solid moved."
	var faces: PackedVector3Array = _triangles(shed)
	print("  Shed with base and smoke uses %d triangles." % (faces.size() / 3))
	if faces.size() > 30000:
		return "Shed over budget."
	var surface := TriangleMesh.new()
	surface.create_from_faces(faces)
	var sign := shed.get_node("DoorSign") as Label3D
	var back: Vector3 = _camera_back(shed)
	for word: String in ["maybe", "yes", "oops"]:
		GameState.maybe_state.sign = word
		GameState.maybe_changed.emit()
		if sign.text != word.to_upper() or not sign.is_visible_in_tree() or sign.basis.z.dot(back) < 0.5:
			return "Sign turned away or missing " + word
		var span: Vector2 = ThemeDB.fallback_font.get_string_size(sign.text, HORIZONTAL_ALIGNMENT_CENTER, -1, sign.font_size) * sign.pixel_size
		if span.x > 1.83 or span.y > 0.76 or span.x < 0.75:
			return "Sign lettering does not fit " + word
		for x: float in [-0.5, 0.0, 0.5]:
			for y: float in [-0.5, 0.0, 0.5]:
				if not surface.intersect_ray(sign.transform * Vector3(span.x * x, span.y * y, 0), back).is_empty():
					return "The shed covers " + word
	return ""


func test_chimneys_stand_under_the_smoke_and_rest_with_pause_and_reduced_effects() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var shed := MaybeShed.build_entrance()
	tree.root.add_child(shed)
	var smoke := shed.get_child(-1) as MaybeShed.Puffs
	var stacks := shed.find_child("stacks", true, false) as MeshInstance3D
	var why: String = ""
	if stacks == null or smoke.starts.size() != 3:
		why = "The shed has no chimneys or no smoke."
	else:
		# Every puff starts on the lip of its own stack, in the shed's own space.
		var faces: PackedVector3Array = (shed.global_transform.affine_inverse() * stacks.global_transform) * stacks.mesh.get_faces()
		for start: Vector3 in smoke.starts:
			var lip: float = -INF
			for v: Vector3 in faces:
				if Vector2(v.x - start.x, v.z - start.z).length() < 0.45:
					lip = maxf(lip, v.y)
			if absf(lip - start.y) > 0.12:
				why = "Smoke at %s is not on a chimney (lip %.2f)." % [start, lip]
	var paused: bool = tree.paused
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	tree.paused = true
	var held: bool = not smoke.can_process()
	tree.paused = false
	GameSettings.set_reduced_effects(true)
	held = held and not smoke.is_processing() and not smoke.visible
	tree.paused = paused
	GameSettings.set_reduced_effects(reduced)
	shed.free()
	if why != "":
		return why
	return "" if held else "Smoke kept moving."


## Puts the clock at an hour of a day with (or without) a storm. False if there is no such day.
func _set_clock(hour: float, storm: bool) -> bool:
	for day: int in range(1, 200):
		if Weather.storm_on(GameState.world_seed, day) == storm:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)
			return true
	return false


func _lamps_say(relay: SatelliteRelay, lit: bool, slotted: bool) -> String:
	relay._poll_s = 0.0
	relay._process(0.0)
	if relay.beacon.visible != lit:
		return "Beacon %s when lit is %s." % [relay.beacon.visible, lit]
	if relay.mast_model:
		if relay._lamps.size() != 3:
			return "Relay lost a lamp."
		for lamp: MeshInstance3D in relay._lamps:
			var mat := lamp.get_active_material(0) as BaseMaterial3D
			if mat.emission_enabled != lit or (mat.albedo_color == Color.BLACK) != lit:
				return "Lamp %s does not match lit %s." % [lamp.name, lit]
		var fiber := relay._lamps[2]
		if fiber.name != &"emit_fiber" or fiber.visible != slotted:
			return "The spool light does not follow the slot."
	var want: float = relay.beacon_energy_upgraded if slotted else relay.beacon_energy_base
	if not is_equal_approx(relay.beacon.light_energy, want):
		return "Beacon energy %.1f for slotted %s." % [relay.beacon.light_energy, slotted]
	return ""


func test_relay_lamps_follow_day_and_night_slotted_or_not() -> String:
	var clock: float = GameClock.elapsed_days
	var seed_was: int = GameState.world_seed
	GameState.new_farm()
	GameState.world_seed = 1234
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var tower := farm.get_node("WorldView/WorldViewport/World/SatelliteRelay") as SatelliteRelay
	var why: String = ""
	for case: Array in [[12.0, false, false], [12.0, false, true], [23.0, false, false], [23.0, false, true], [12.0, true, false]]:
		if not _set_clock(case[0], case[1]):
			why = "No day to test."
			break
		var lit: bool = case[0] > 19.5 or case[1]
		tower._apply_upgrade(case[2])
		why = _lamps_say(tower, lit, case[2])
		if why != "":
			why += " (hour %s storm %s)" % [case[0], case[1]]
			break
	farm.free()
	GameClock.elapsed_days = clock
	GameState.world_seed = seed_was
	GameState.new_farm()
	return why


func test_zone_beacons_stay_lit_by_day() -> String:
	var clock: float = GameClock.elapsed_days
	var why: String = ""
	if not _set_clock(12.0, false):
		return "No day to test."
	for zone: String in ["ice_caves", "basalt_tunnels", "colony_mine", "flooded_aquifer", "olympus_caves", "polar_caps", "valles_marineris"]:
		var scene := (load("res://scenes/%s.tscn" % zone) as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(scene)
		var relays: Array[Node] = scene.find_children("*", "SatelliteRelay", true, false)
		if relays.is_empty():
			why = "%s has no relay." % zone
		for node: Node in relays:
			var relay := node as SatelliteRelay
			if relay.mast_model == null and relay.beacon:
				relay._poll_s = 0.0
				relay._process(0.0)
				if not relay.beacon.visible:
					why = "%s beacon is dark by day." % zone
		scene.free()
		if why != "":
			break
	GameClock.elapsed_days = clock
	return why


func test_pottery_stands_at_every_site() -> String:
	var old: Vector2 = GameState.tray_site
	var view := CrockeryView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var result: String = _sites(view)
	GameState.tray_site = old
	view.free()
	return result


func _sites(view: CrockeryView) -> String:
	var boxes: Array[Node] = view.find_children("*", "CollisionShape3D", true, false)
	if boxes.size() != 2:
		return "Extra pottery solid."
	for i: int in 2:
		var part := boxes[i] as CollisionShape3D
		var box := part.shape as BoxShape3D
		var limit: AABB = [AABB(Vector3(-0.88, 0, -0.53), Vector3(1.76, 2.4, 0.36)),
			AABB(Vector3(-0.6, 0, 0.06), Vector3(1.2, 0.5, 0.68))][i]
		if not limit.grow(0.001).encloses(AABB(part.position - box.size / 2, box.size)):
			return "Pottery solid grew."
	for vertex: Vector3 in CrockeryView.build(Crockery.WARE.keys(), true).get_faces():
		var offset: Vector3 = view.basis * vertex
		if absf(offset.x) > 1.001 or absf(offset.z) > 1.001:
			return "Pottery reaches outside its reserved cell at %s." % vertex
	var shell: TriangleMesh = view.display.mesh.generate_triangle_mesh()
	for site: Vector2 in Crockery.SITES:
		GameState.tray_site = site
		view._place()
		if not view.visible or Vector2(view.position.x, view.position.z) != site:
			return "Pottery off site."
		for x: int in range(-3, 4):
			for z: int in range(-2, 4):
				var point := Vector3(x * 0.18, -1, z * 0.18)
				var foot: Dictionary = shell.intersect_ray(point, Vector3.UP)
				var world: Vector3 = view.to_global(point)
				var floor_y: float = Terrain.height(Vector2(world.x, world.z), GameState.dug)
				if foot.is_empty() or view.to_global(foot.position).y > floor_y + 0.01:
					return "Floating pottery base at %s under %s." % [site, point]
	return ""


func test_every_mend_faces_the_camera() -> String:
	var view := CrockeryView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var back: Vector3 = _camera_back(view)
	view.free()
	var ware: Array = Crockery.WARE.keys()
	for count: int in range(1, ware.size() + 1):
		var mesh: ArrayMesh = CrockeryView.build(ware.slice(0, count), count == ware.size())
		var faces: PackedVector3Array = mesh.get_faces()
		if faces.size() > 18000:
			return "Pottery corner over budget."
		if count == ware.size():
			print("  Pottery corner uses %d triangles." % (faces.size() / 3))
		var shell: TriangleMesh = mesh.generate_triangle_mesh()
		var arrays: Array = mesh.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var area := PackedFloat32Array()
		area.resize(count)
		# Count only painted faces that are first in the camera ray.
		for i: int in range(0, faces.size(), 3):
			var item: int = CrockeryView.PAINT.find(colors[indices[i]])
			if item < 0 or item >= count:
				continue
			var center: Vector3 = (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
			var hit: Dictionary = shell.intersect_ray(center + back * 6, -back)
			if not hit.is_empty() and center.distance_to(hit.position) < 0.001:
				area[item] += absf((faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).dot(back)) / 2
		for item: int in count:
			if area[item] < 0.008:
				return "%s hidden at stage %d (%f exposed)." % [ware[item], count, area[item]]
	return ""

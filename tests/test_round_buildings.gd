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
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var tower := farm.get_node("WorldView/WorldViewport/World/SatelliteRelay") as SatelliteRelay
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	tower._apply_upgrade(true)
	var result: String = _tower_check(tower)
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


func _camera_back(root: Node3D) -> Vector3:
	var camera := IsoCamera.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(camera)
	var back: Vector3 = root.global_basis.inverse() * camera.global_basis.z
	camera.free()
	return back


func _clear(faces: PackedVector3Array, start: Vector3, back: Vector3) -> bool:
	var eye: Vector3 = start + back * 40.0
	for i: int in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(start, eye, faces[i], faces[i + 1], faces[i + 2]) != null:
			return false
	return true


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
				if not _clear(faces, sign.transform * Vector3(span.x * x, span.y * y, 0), back):
					return "The shed covers " + word
	return ""


func test_chimneys_rest_with_pause_and_reduced_effects() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var shed := MaybeShed.build_entrance()
	tree.root.add_child(shed)
	var smoke := shed.get_child(-1) as MaybeShed.Puffs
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
	return "" if held else "Smoke kept moving."

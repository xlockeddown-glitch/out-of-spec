extends RefCounted
## Inspect the imported triangles, including the transforms used on the farm.
const FRESH_MODELS_EACH_TEST := true


func _triangles(root: Node3D) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.visible:
			faces.append_array((root.global_transform.affine_inverse() * part.global_transform) * part.mesh.get_faces())
	return faces


func test_receiver_meets_the_beam() -> String:
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var tower := farm.get_node("WorldView/WorldViewport/World/SatelliteRelay") as SatelliteRelay
	tower.get_parent().remove_child(tower)
	farm.free()
	(Engine.get_main_loop() as SceneTree).root.add_child(tower)
	tower._apply_upgrade(true)
	var result: String = _tower_check(tower)
	tower.free()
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

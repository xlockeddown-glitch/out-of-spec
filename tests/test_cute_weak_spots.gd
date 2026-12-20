extends RefCounted


func test_landing_and_flow_materials() -> String:
	var old_path := GameSettings.path
	var old_flag := CuteLook._command_line
	GameSettings.path = "user://test_cute_weak_spots_off.cfg"
	var problem := ""
	var hover_boxes: Array = []
	for cute: bool in [false, true, false]:
		CuteLook._command_line = cute
		var markers := BiomeMarkers.new()
		var landing := LandingDressing.new()
		var ridge := BasaltDressing.new()
		markers.build({})
		landing.build({})
		ridge.build({})
		var flow := ridge.get_node("Landmarks/CooledFlow")
		var pad := markers.get_node("Pad_landing_field") as MeshInstance3D
		var slab := landing.get_node("Slab") as MeshInstance3D
		var original: Array[ImageTexture] = [
			VoxelLook.pad_texture(LandingDressing.SLAB_HALF_M, Color(0.56, 0.52, 0.48), 1),
			VoxelLook.pad_texture(BiomeData.PAD_HALF_M),
			BasaltDressing._crust_texture(),
		]
		var expected := BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if cute else BaseMaterial3D.TEXTURE_FILTER_NEAREST
		var meshes: Array[MeshInstance3D] = [slab, pad, ridge._flow]
		for i: int in meshes.size():
			var mesh := meshes[i]
			var mat := mesh.get_active_material(0) as StandardMaterial3D
			var pixels := mat.albedo_texture.get_image()
			var unchanged := pixels.get_data() == original[i].get_image().get_data()
			if unchanged == cute or mat.texture_filter != expected:
				problem = "Unexpected material on %s with cute=%s" % [mesh.name, cute]
			if cute and mesh != ridge._flow and pixels.get_pixel(16, 16).to_html(false) != "ffe6b6":
				problem = "Missing cream tile on %s" % mesh.name
			if not mesh.find_children("*", "CollisionShape3D", true, false).is_empty():
				problem = "Decoration gained a collider on %s" % mesh.name
		if flow.find_children("*", "CollisionShape3D", true, false).size() != 1 or not flow.has_node("HoverHint"):
			problem = "The flow should have only its hover box"
		else:
			var shape := flow.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
			hover_boxes.append([shape.transform, (shape.shape as BoxShape3D).size])
		markers.free()
		landing.free()
		ridge.free()
	if problem == "" and (hover_boxes.size() != 3 or hover_boxes[0] != hover_boxes[1]):
		problem = "The flow hover box changed with the look: %s" % [hover_boxes]
	CuteLook._command_line = old_flag
	GameSettings.path = old_path
	GameSettings.reset()
	return problem

extends RefCounted
## Slice 295: see-through rocks. The rule (OccluderFade.amount, mirrored by the shader), the camera feeding it,
## and the shared materials.



func _axis() -> Vector3:
	return Vector3(1.0, 1.4142, 1.0).normalized()


func test_occluder_in_front_fades() -> String:
	var target := Vector3(0, 0.9, 0)
	var point: Vector3 = target + _axis() * 4.0
	if OccluderFade.amount(point, target, _axis()) < 0.5:
		return "a rock 4 m in front on the view line should be cut"
	return ""


func test_behind_beside_and_under_do_not_fade() -> String:
	var target := Vector3(0, 0.9, 0)
	var axis: Vector3 = _axis()
	if OccluderFade.amount(target - axis * 4.0, target, axis) != 0.0:
		return "a rock behind the target faded"
	var side: Vector3 = axis.cross(Vector3.UP).normalized()
	if OccluderFade.amount(target + axis * 4.0 + side * 6.0, target, axis) != 0.0:
		return "a rock well to the side faded"
	if OccluderFade.amount(target + side * 0.5, target, axis) != 0.0:
		return "the ground at the target's feet faded"
	if OccluderFade.amount(target + axis * 4.0, target, axis, 0.0) != 0.0:
		return "strength 0 should leave everything solid"
	return ""


func test_recovers_when_target_moves_off() -> String:
	var target := Vector3(0, 0.9, 0)
	var point: Vector3 = target + _axis() * 4.0
	var side: Vector3 = _axis().cross(Vector3.UP).normalized()
	var moved: Vector3 = target + side * 8.0
	if OccluderFade.amount(point, moved, _axis()) != 0.0:
		return "the rock stayed cut after the target moved clear of it"
	return ""


func test_camera_follows_its_own_target() -> String:
	var camera := IsoCamera.new()
	var rover := Node3D.new()
	var walker := Node3D.new()
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	root.add_child(camera)
	root.add_child(rover)
	root.add_child(walker)
	rover.position = Vector3(10, 0, 0)
	walker.position = Vector3(-7, 0, 3)
	camera.target = rover
	camera.update_fade(1.0)
	var first: Vector3 = OccluderFade.last_target
	camera.target = walker
	camera.update_fade(1.0)
	var second: Vector3 = OccluderFade.last_target
	var strength: float = OccluderFade.last_strength
	root.free()
	if not first.is_equal_approx(Vector3(10, OccluderFade.LIFT_M, 0)):
		return "rover target not fed: %s" % first
	if not second.is_equal_approx(Vector3(-7, OccluderFade.LIFT_M, 3)):
		return "walker target not fed: %s" % second
	if strength < 0.99:
		return "strength should be full with a target (%f)" % strength
	return ""


func test_lost_target_eases_out() -> String:
	var camera := IsoCamera.new()
	var rover := Node3D.new()
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	root.add_child(camera)
	root.add_child(rover)
	rover.position = Vector3(7, 0, -2)
	camera.target = rover
	camera.update_fade(1.0)
	camera.target = null
	camera.update_fade(OccluderFade.FADE_S * 0.5)
	var half: float = camera.fade_strength
	camera.update_fade(OccluderFade.FADE_S)
	var gone: float = camera.fade_strength
	var held: Vector3 = OccluderFade.last_target
	root.free()
	if not held.is_equal_approx(Vector3(7, OccluderFade.LIFT_M, -2)):
		return "should hold the lost target's last position, got %s" % held
	if half <= 0.0 or half >= 1.0:
		return "should be part way out after half the time (%f)" % half
	if gone != 0.0:
		return "should be fully out (%f)" % gone
	return ""


func test_fade_does_not_depend_on_host_or_network() -> String:
	# One camera per process: the fade follows that camera's own target (a guest's rover), whatever an earlier target did.
	var camera := IsoCamera.new()
	var host := Node3D.new()
	var guest := Node3D.new()
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	root.add_child(camera)
	root.add_child(host)
	root.add_child(guest)
	host.position = Vector3(-9, 0, -9)
	guest.position = Vector3(3, 0, 4)
	camera.target = host
	camera.update_fade(1.0)
	camera.target = guest
	camera.update_fade(1.0)
	var fed: Vector3 = OccluderFade.last_target
	root.free()
	if not fed.is_equal_approx(Vector3(3, OccluderFade.LIFT_M, 4)):
		return "guest camera fed %s" % fed
	return ""


func test_materials_are_shared() -> String:
	var a := StandardMaterial3D.new()
	a.vertex_color_use_as_albedo = true
	a.roughness = 0.95
	var b := StandardMaterial3D.new()
	b.vertex_color_use_as_albedo = true
	b.roughness = 0.95
	var shared_a: Material = OccluderFade.convert_material(a)
	if not shared_a is ShaderMaterial:
		return "plain material was not converted"
	if OccluderFade.convert_material(b) != shared_a:
		return "equal looks should share one material"
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	if OccluderFade.convert_material(glow) != glow:
		return "glowing material should be left alone"
	if OccluderFade.overlay_material(Color(1, 1, 1, 0.3)) != OccluderFade.overlay_material(Color(1, 1, 1, 0.3)):
		return "overlay per tint should be shared"
	return ""


func test_big_scatter_rocks_use_the_shared_material() -> String:
	var scatter := BigScatter.new()
	scatter.build(222)
	var materials: Dictionary = {}
	var drawn: int = 0
	for body: Node in scatter.get_children():
		for node: Node in body.get_children():
			var mesh_instance := node as MeshInstance3D
			if mesh_instance:
				drawn += 1
				materials[mesh_instance.mesh.surface_get_material(0)] = true
	scatter.free()
	if drawn == 0:
		return "no rocks drawn"
	for material: Variant in materials:
		if not material is ShaderMaterial:
			return "a rock mesh kept its plain material"
	# Irregular stones share a converted palette (one material per distinct glb colour).
	var palette_cap: int = 16
	if materials.size() > palette_cap:
		return "materials should be shared, got %d (cap %d)" % [materials.size(), palette_cap]
	return ""


func test_conversion_leaves_special_materials_and_skips_emit_parts() -> String:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if OccluderFade.convert_material(glass) != glass:
		return "transparent material should be left alone"
	var culled := StandardMaterial3D.new()
	culled.cull_mode = BaseMaterial3D.CULL_DISABLED
	if OccluderFade.convert_material(culled) != culled:
		return "non-back-cull material should be left alone"
	var plain := StandardMaterial3D.new()
	var mesh := BoxMesh.new()
	mesh.material = plain
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = mesh
	var lamp := MeshInstance3D.new()
	lamp.name = "emit_lamp"
	lamp.mesh = mesh
	root.add_child(body)
	root.add_child(lamp)
	OccluderFade.convert_tree(root)
	var body_ok: bool = body.get_surface_override_material(0) is ShaderMaterial or body.mesh.surface_get_material(0) is ShaderMaterial
	var lamp_untouched: bool = lamp.get_surface_override_material(0) == null and not (lamp.mesh.surface_get_material(0) is ShaderMaterial)
	root.free()
	if not body_ok:
		return "plain part was not converted"
	if not lamp_untouched:
		return "emit_ part should be skipped"
	return ""

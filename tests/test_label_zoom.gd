extends RefCounted

## [PLACEHOLDER] Sample camera distances in metres.
func test_factor_grows_from_one_to_the_cap() -> String:
	if LabelZoom.factor(0.0) != 1.0 or LabelZoom.factor(LabelZoom.REF_M) != 1.0:
		return "Close labels should keep their authored size"
	var previous: float = 1.0
	for distance: float in [12.0, 15.0, 20.0, 25.0, 30.0]:
		var value: float = LabelZoom.factor(distance)
		if value <= previous or value > LabelZoom.MAX_SCALE:
			return "Unexpected scale %s at %s m" % [value, distance]
		previous = value
	if LabelZoom.factor(1000.0) != LabelZoom.MAX_SCALE:
		return "A distant label should stop growing"
	return ""


func test_label_uses_its_viewport_camera() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	tree.root.add_child(viewport)
	var label := ZoomLabel.new()
	viewport.add_child(label)
	label.position = Vector3.ONE
	label.scale = Vector3.ONE * 2.0
	label._process(0.0)
	if label.scale != Vector3.ONE:
		viewport.free()
		return "Missing camera should restore unit scale"
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.make_current()
	for distance: float in [5.0, 15.0, 20.0, 80.0]:
		camera.position = label.position + Vector3.BACK * distance
		label._process(0.0)
		if not label.scale.is_equal_approx(Vector3.ONE * LabelZoom.factor(distance)):
			viewport.free()
			return "Wrong label scale at %s m" % distance
	label.hide()
	camera.position = label.position
	label._process(0.0)
	var unchanged: bool = label.scale == Vector3.ONE * LabelZoom.MAX_SCALE
	viewport.free()
	return "" if unchanged else "Hidden label changed scale"


func test_hub_label_factories() -> String:
	var hub := PhobosHub.new()
	var tunnel: Label3D = TunnelLook.label("Tunnel", Vector3.ZERO)
	var deck: Label3D = hub._label("Deck", Vector3.ZERO, Color.WHITE)
	var valid: bool = tunnel is ZoomLabel and tunnel.is_in_group(&"place_label") and deck is ZoomLabel
	tunnel.free()
	deck.free()
	hub.free()
	return "" if valid else "Expected zooming tunnel and deck labels and the place_label group"


func test_orthographic_camera_scales_by_view_size() -> String:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var result := ""
	for pair: Array in [[16.0, 1.0], [LabelZoom.REF_ORTHO_M, 1.0], [30.0, 1.5], [1000.0, LabelZoom.MAX_SCALE]]:
		camera.size = pair[0]
		if not is_equal_approx(LabelZoom.factor_for(camera, Vector3.ZERO), pair[1]):
			result = "Wrong ortho scale at size %s" % pair[0]
			break
	camera.free()
	return result


func test_authored_scale_is_kept_and_multiplied() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	tree.root.add_child(viewport)
	var label := ZoomLabel.new()
	label.scale = Vector3.ONE * 2.0
	viewport.add_child(label)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.make_current()
	camera.position = label.position + Vector3.BACK * 20.0
	label._process(0.0)
	var want: Vector3 = Vector3.ONE * 2.0 * LabelZoom.factor(20.0)
	var ok: bool = label.scale.is_equal_approx(want)
	viewport.free()
	return "" if ok else "Authored scale was lost"


func test_dome_name_holds_its_size_as_the_camera_follows() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var dome: Node = preload("res://scenes/dome_interior.tscn").instantiate()
	tree.root.add_child(dome)
	var walk: Node3D = dome.get_node("DomeWalk")
	var sign: ZoomLabel = walk.sign
	var height: float = 0.0
	var problem: String = ""
	# Stand past the fish tank so the walker stays still between samples.
	for z: float in [-2.75, 4.2]:
		walk.position.z = z
		walk.follow(0.0)
		Clickable.hovered = dome.get_node("%BenchClick")
		walk.mouse = true
		# The room may set the walker back onto free floor on the next step. The sign goes along until it is placed again.
		await tree.physics_frame
		for frame: int in 3:
			await tree.process_frame
		var now: float = sign.box_on(walk.camera).size.y
		if not sign.is_visible_in_tree() or not sign.shows() or now <= 0.0 or (height > 0.0 and absf(height - now) > 1.0):
			problem = "Bench name changed from %s to %s pixels." % [height, now]
		height = now
	Clickable.hovered = null
	dome.free()
	return problem

extends RefCounted
## World edge (slice 290): the ground goes on past the land, so no reachable rover position
## shows the empty background. And a place label hides while its own prompt covers it.


## The ground points a camera of `size` metres tall and `aspect` wide sees at ground
## height `y`, with the focus at `focus`: the four corners of the view on that plane.
func _footprint(focus: Vector3, y: float, aspect: float) -> Array[Vector2]:
	var cam := IsoCamera.new()
	var basis := Basis.from_euler(Vector3(deg_to_rad(cam.pitch_deg), deg_to_rad(cam.yaw_deg), 0.0), EULER_ORDER_YXZ)
	var half_h: float = cam.ortho_size_m * 0.5
	var out: Array[Vector2] = []
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			# A view corner is on the screen plane through the focus; slide it along the
			# view direction until it meets the ground plane.
			var corner: Vector3 = focus + basis.x * sx * half_h * aspect + basis.y * sy * half_h
			var dir: Vector3 = -basis.z
			var t: float = (y - corner.y) / dir.y
			var hit: Vector3 = corner + dir * t
			out.append(Vector2(hit.x, hit.z))
	cam.free()
	return out


func test_apron_covers_every_view_from_the_edge() -> String:
	var edge: float = float(Terrain.HALF_M)
	var reach: float = edge + TerrainGround.apron_reach_m()
	# The rover can stand anywhere up to the edge minus its wheelbase; check the whole rim.
	var spots: Array[Vector2] = []
	for t: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		spots.append(Vector2(t * edge, edge))
		spots.append(Vector2(t * edge, -edge))
		spots.append(Vector2(edge, t * edge))
		spots.append(Vector2(-edge, t * edge))
	for aspect: float in [16.0 / 9.0, 21.0 / 9.0, 32.0 / 9.0]:
		for spot: Vector2 in spots:
			# The rover may stand on a hill (focus up to 6 m) while the ground it looks at
			# past the edge is the apron, down to 3 m under the edge height.
			for plane: float in [-3.0, 0.0]:
				for hit: Vector2 in _footprint(Vector3(spot.x, 6.0, spot.y), plane, aspect):
					if absf(hit.x) > reach or absf(hit.y) > reach:
						return "View from %s at aspect %.2f reaches %s past the apron" % [spot, aspect, hit]
	return ""


func test_apron_mesh_is_built_faces_up_and_has_no_collision() -> String:
	var ground := TerrainGround.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ground)
	var problem: String = ""
	var apron := ground.get_node_or_null("Apron") as MeshInstance3D
	if apron == null:
		problem = "The ground built no apron"
	else:
		var box: AABB = apron.mesh.get_aabb()
		var reach: float = float(Terrain.HALF_M) + TerrainGround.apron_reach_m()
		if box.position.x > -reach + 0.5 or box.end.x < reach - 0.5 or box.position.z > -reach + 0.5 or box.end.z < reach - 0.5:
			problem = "Apron does not reach out to %s: %s" % [reach, box]
		var arrays: Array = apron.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for t: int in range(0, verts.size(), 3):
			if (verts[t + 1] - verts[t]).cross(verts[t + 2] - verts[t]).y > 0.0001:
				problem = "An apron triangle faces down"
				break
		for child: Node in apron.get_children():
			if child is CollisionObject3D:
				problem = "The apron has collision"
	ground.free()
	return problem


func test_apron_ring_is_closed_and_faces_outward() -> String:
	var ring: Array[Vector2i] = TerrainGround.apron_ring(4)
	if ring.size() != 32:
		return "Ring of half 4 should have 32 points, had %d" % ring.size()
	for i: int in ring.size():
		var step: Vector2i = ring[(i + 1) % ring.size()] - ring[i]
		if absi(step.x) + absi(step.y) != 1:
			return "Ring broke between %s and %s" % [ring[i], ring[(i + 1) % ring.size()]]
		if TerrainGround.apron_out(ring[i], 4) == Vector2i.ZERO:
			return "Edge point %s had no way out" % ring[i]
	if TerrainGround.apron_out(Vector2i(4, 4), 4) != Vector2i(1, 1) or TerrainGround.apron_out(Vector2i(-4, 0), 4) != Vector2i(-1, 0):
		return "Corner or side pointed the wrong way"
	return ""


func test_label_hides_under_its_prompt() -> String:
	var prompt := Rect2(Vector2(100, 100), Vector2(200, 40))
	if not VerbPrompt.label_under(prompt, Vector2(200, 120), Vector2(180, 30)):
		return "A label right under the prompt was not hidden"
	if not VerbPrompt.label_under(prompt, Vector2(200, 150), Vector2(180, 30)):
		return "A label just below the prompt (within the margin) was not hidden"
	if VerbPrompt.label_under(prompt, Vector2(200, 400), Vector2(180, 30)):
		return "A label far from the prompt was hidden"
	if VerbPrompt.label_under(prompt, Vector2(900, 120), Vector2(180, 30)):
		return "A label far to the side was hidden"
	return ""


func test_prompt_hides_and_restores_place_label() -> String:
	var holder := Node3D.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(holder)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 20.0
	holder.add_child(camera)
	camera.global_position = Vector3(0, 0, 10)
	var label := TunnelLook.label("VALLES MARINERIS", Vector3(0, 0, 0))
	holder.add_child(label)
	var ui := Control.new()
	ui.size = Vector2(1000, 600)
	holder.add_child(ui)
	var prompt := VerbPrompt.new()
	prompt.label_camera = camera
	prompt.limit = ui.size
	ui.add_child(prompt)
	var problem: String = ""
	# Point the prompt at the label's own spot: the label is under it.
	prompt.point_at(camera.unproject_position(Vector3.ZERO) + Vector2(0, VerbPrompt.LIFT_PX + 15.0), "Take the canyon road")
	if label.visible:
		problem = "The place label stayed visible under its prompt"
	prompt.clear()
	if problem.is_empty() and not label.visible:
		problem = "The place label did not come back when the prompt cleared"
	# A prompt somewhere else leaves the label alone.
	if problem.is_empty():
		prompt.point_at(Vector2(950, 100), "Use")
		if not label.visible:
			problem = "A prompt far from the label hid it"
	holder.free()
	return problem

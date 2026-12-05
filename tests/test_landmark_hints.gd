extends RefCounted


func test_landmark_hints_are_hover_only_and_follow_piece_visibility() -> String:
	var frost := FrostDressing.new()
	var landing := LandingDressing.new()
	var basalt := BasaltDressing.new()
	var empty: Dictionary[Vector2i, int] = {}
	frost.build(empty)
	landing.build(empty)
	basalt.build(empty)
	var result: String = _check_group(frost, {"ProbeMast": "Crashed probe mast"})
	if result.is_empty():
		result = _check_group(landing, {
			"ScrapHeap": "Scrapyard",
			"ScrapCargo": "Scrapyard",
			"ScrapTank": "Scrapyard",
		})
	if result.is_empty():
		var basalt_hints: Dictionary[String, String] = {"CooledFlow": "Cooled lava flow"}
		for label: String in BasaltDressing.landmark_footprints():
			if label.begins_with("LaneMarker_"):
				basalt_hints[label] = "Lane post: the rover lane to the Basalt field"
		if basalt_hints.size() <= 1:
			result = "Expected at least one lane marker"
		else:
			result = _check_group(basalt, basalt_hints)
	frost.free()
	landing.free()
	basalt.free()
	return result


func _check_group(dressing: Node3D, hints: Dictionary[String, String]) -> String:
	var group := dressing.get_node("Landmarks") as LandmarkDressing
	for label: String in hints:
		var piece := group.get_node_or_null(label) as Node3D
		if piece == null:
			return "%s is missing" % label
		var clicks: Array[Node] = piece.find_children("*", "Area3D", true, false)
		if clicks.size() != 1 or not clicks[0] is Clickable:
			return "%s should have exactly one Clickable" % label
		var click := clicks[0] as Clickable
		if click.hint != hints[label] or click.collision_layer != 8 or click.collision_mask != 0:
			return "%s has the wrong hint or collision settings" % label
		if click.get_child_count() != 1:
			return "%s should have exactly one collision child" % label
		var shape := click.get_child(0) as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D:
			return "%s should have one box shape" % label
		if label == "ProbeMast" and (shape.shape as BoxShape3D).size.y < 9.5:
			return "The probe mast box is shorter than 9.5 m"
		if not click.clicked.get_connections().is_empty() or not click.verb.is_empty():
			return "%s should only provide a hover hint" % label
		click.activate()
		if not piece.visible or not click.enabled or not click.input_ray_pickable:
			return "%s should stay visible and pickable after clicking" % label
		var cell: Vector2i = Terrain.cell_at(Vector2(piece.position.x, piece.position.z))
		var occupied: Dictionary[Vector2i, int] = {cell: 1}
		var empty: Dictionary[Vector2i, int] = {}
		for change: Callable in [group.settle, group.cover]:
			click.set_hover(true)
			var hovered_before: bool = Clickable.hovered == click
			change.call(occupied)
			var hidden: bool = not piece.visible and not click.enabled and not click.input_ray_pickable
			var cleared: bool = Clickable.hovered == null
			click.set_hover(false)
			change.call(empty)
			if not hovered_before or not hidden or not cleared:
				return "%s should stop hovering and picking while hidden" % label
			if not piece.visible or not click.enabled or not click.input_ray_pickable:
				return "%s should become visible and pickable again" % label
	return ""

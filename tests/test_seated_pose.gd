extends RefCounted


func test_seated_legs_and_clearance() -> String:
	var model := WalkerModel.new()
	model.set_coat_color("teal")
	model.set_seated(true)
	var problem: String = ""
	for leg: MeshInstance3D in model._legs:
		var boot: MeshInstance3D = leg.get_child(0) as MeshInstance3D
		var foot: Vector3 = leg.transform * boot.position
		var hip: Vector3 = leg.transform * Vector3(0.0, leg.get_aabb().size.y / 2.0, 0.0)
		if not (leg.basis * Vector3.DOWN).is_equal_approx(Vector3.FORWARD) or foot.z >= hip.z:
			problem = "The seated legs and boots must extend forward from the hips."
	var lowest: float = INF
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var bounds: AABB = _model_transform(model, mesh) * mesh.get_aabb()
		lowest = minf(lowest, bounds.position.y)
	if lowest < -0.15:
		problem = "The seated model sinks %.3f m below the seat." % -lowest
	model.free()
	return problem


func test_seated_pose_ignores_steps_and_restores_standing() -> String:
	var model := WalkerModel.new()
	model.set_coat_color("teal")
	model.set_name_tag("Passenger")
	var standing: Array[Transform3D] = _pose(model)
	# Sit down in the middle of a step.
	model.speed_mps = 5.0
	model._process(0.3)
	var problem: String = "" if _pose(model) != standing else "Walking must change the pose."
	model.set_seated(true)
	var seated: Array[Transform3D] = _pose(model)
	model._process(0.3)
	if _pose(model) != seated:
		problem = "Steps and speed must leave the seated pose fixed."
	model.set_seated(false)
	if model.is_seated() or _pose(model) != standing:
		problem = "Unseating must restore the exact standing transforms."
	model.free()
	return problem


func _pose(model: WalkerModel) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	for part: Node3D in model.find_children("*", "Node3D", true, false):
		transforms.append(_model_transform(model, part))
	return transforms


func _model_transform(model: WalkerModel, part: Node3D) -> Transform3D:
	var pose: Transform3D = part.transform
	var parent: Node3D = part.get_parent_node_3d()
	while parent != model:
		pose = parent.transform * pose
		parent = parent.get_parent_node_3d()
	return pose

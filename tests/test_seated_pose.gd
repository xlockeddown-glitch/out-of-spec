extends RefCounted

const Motion := preload("res://tests/test_walker_motion.gd")


func test_seated_legs_and_clearance() -> String:
	var problem: String = ""
	for id: String in HeroBody.ids():
		var model := WalkerModel.new("", id)
		model.set_coat_color("teal")
		model.set_seated(true)
		model._hero.settle()
		var lowest: float = INF
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var pose: Transform3D = _model_transform(model, mesh)
			for corner: Vector3 in Motion.new()._drawn(mesh, model):
				lowest = minf(lowest, (pose * corner).y)
		for side: int in 2:
			var hip: Vector3 = model._hero.thighs[side].position
			var ahead: Vector3 = (model._hero.feet[side].position - hip).normalized()
			if ahead.dot(Vector3.FORWARD) < 0.95 or model._hero.shins[side].position.z >= hip.z:
				problem = "The seated legs and boots of %s must extend forward from the hips." % id
		if lowest < -0.15:
			problem = "The seated %s sinks %.3f m below the seat." % [id, -lowest]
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
	var problem: String = "" if not _same(_pose(model), standing) else "Walking must change the pose."
	model.set_seated(true)
	var seated: Array[Transform3D] = _pose(model)
	model._process(0.3)
	if not _same(_pose(model), seated):
		problem = "Steps and speed must leave the seated pose fixed."
	model.set_seated(false)
	if model.is_seated() or not _same(_pose(model), standing):
		problem = "Unseating must restore the standing transforms."
	model.free()
	return problem


## The same pose, but for the last digit of a float: the limbs are aimed again each time.
func _same(one: Array[Transform3D], other: Array[Transform3D]) -> bool:
	for i: int in one.size():
		if not one[i].is_equal_approx(other[i]):
			return false
	return one.size() == other.size()


func _pose(model: WalkerModel) -> Array[Transform3D]:
	model._hero.settle()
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

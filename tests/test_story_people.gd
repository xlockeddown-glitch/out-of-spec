extends RefCounted
## Slice 419: the people of the story quests in their own shapes. Runs in both looks.


func _person(id: String) -> NpcFigure:
	var figure := NpcFigure.make(id)
	figure.set_process(false)
	return figure


## From `figure` down to `node`, without the tree.
func _placed(figure: Node3D, node: Node3D) -> Transform3D:
	var at: Transform3D = node.transform
	var parent := node.get_parent() as Node3D
	while parent != figure:
		at = parent.transform * at
		parent = parent.get_parent() as Node3D
	return at


func _bounds(figure: Node3D, from: Node = figure) -> AABB:
	var out := AABB()
	var first: bool = true
	for mesh: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = _placed(figure, mesh) * mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func test_everyone_is_there_with_the_right_thing_at_a_sane_height() -> String:
	if StoryPeople.SHAPE.keys().size() != 20 or not StoryPeople.SHAPE.has_all(NpcFigure.CAMPERS.keys()) or not StoryPeople.MARK.has_all(NpcFigure.CAMPERS.keys()):
		return "All story people need a shape and a mark."
	var seen: Dictionary = {}
	for id: String in NpcFigure.CAMPERS:
		var figure: NpcFigure = _person(id)
		figure.advance(0.01)
		var box: AABB = _bounds(figure)
		var mark: Node = figure.find_child(StoryPeople.MARK[id], true, false)
		# The box around Desmond's tilted head extends above his hair, and
		# Edda's dipstick is taller than she is.
		var height: Vector2 = Vector2(1.96, 2.08) if id in ["desmond", "edda"] else Vector2(1.1, 1.86)
		var problem: String = ""
		if mark == null or (not mark is MeshInstance3D and mark.find_children("*", "MeshInstance3D", true, false).is_empty()):
			problem = "%s lost the %s." % [id, StoryPeople.MARK[id]]
		elif box.end.y < height.x or box.end.y > height.y or box.position.y < -0.05 or box.position.y > 0.05:
			problem = "%s stands from %.2f to %.2f m." % [id, box.position.y, box.end.y]
		elif box.size.x > 1.2 or box.size.z > 1.2:
			problem = "%s takes too much room: %s" % [id, box.size]
		elif seen.has(StoryPeople.MARK[id]):
			problem = "Two people share a %s." % StoryPeople.MARK[id]
		elif (id in StoryPeople.B_SHIFT) != (figure.find_child("PocketB", true, false) != null):
			problem = "Only B Shift wears the B: %s" % id
		seen[StoryPeople.MARK[id]] = true
		figure.free()
		if problem != "":
			return problem
	return ""


func test_a_walk_moves_the_legs_and_leaves_what_they_hold() -> String:
	for id: String in NpcFigure.CAMPERS:
		var figure: NpcFigure = _person(id)
		figure.advance(0.01)
		var mark := figure.find_child(StoryPeople.MARK[id], true, false) as Node3D
		var held: Transform3D = _placed(figure, mark)
		var legs: Array[float] = []
		var feet: float = 0.0
		figure.speed_mps = 1.4
		for i: int in 12:
			figure.advance(0.08)
			legs.append((figure.find_child("LegL", true, false) as Node3D).position.z)
			feet = minf(feet, _bounds(figure).position.y)
		var problem: String = ""
		if legs.max() - legs.min() < 0.1:
			problem = "%s should walk." % id
		elif feet < -0.05:
			problem = "%s walks into the ground: %.2f" % [id, feet]
		elif id != "juniper" and _placed(figure, mark).origin.distance_to(held.origin) > 0.12:
			problem = "%s should keep hold of the %s." % [id, StoryPeople.MARK[id]]
		figure.free()
		if problem != "":
			return problem
	return ""


func test_juniper_points_then_rests() -> String:
	var reduced: bool = GameSettings.reduced_effects()
	var still: float = StoryPeople.lowered(1.0, 0.0)
	var resting: float = StoryPeople.lowered(StoryPeople.POINT_S + 2.0, 0.0)
	if not is_zero_approx(still) or not is_equal_approx(resting, 0.0 if reduced else 1.0) or StoryPeople.lowered(1.0, 0.4) != 1.0:
		return "She points while she stands, rests now and then, and walks with her arm down."
	var figure: NpcFigure = _person("juniper")
	figure.advance(0.01)
	var hand := figure.find_child("PointingHand", true, false) as Node3D
	var up: float = _bounds(figure, hand.get_parent()).end.y
	figure.speed_mps = 1.4
	figure.advance(0.1)
	var down: float = _bounds(figure, hand.get_parent()).end.y
	figure.free()
	return "" if up > down + 0.1 else "The hand should come down: %.2f to %.2f" % [up, down]


func test_a_second_one_costs_no_new_shapes() -> String:
	if not CuteLook.enabled():
		return ""
	for id: String in NpcFigure.CAMPERS:
		var one: NpcFigure = _person(id)
		var two: NpcFigure = _person(id)
		var first: Array = one.find_children("*", "MeshInstance3D", true, false).map(func(node: MeshInstance3D) -> Mesh: return node.mesh)
		var second: Array = two.find_children("*", "MeshInstance3D", true, false).map(func(node: MeshInstance3D) -> Mesh: return node.mesh)
		one.free()
		two.free()
		if first != second or first.size() > 12:
			return "%s: %d meshes, and both should share them." % [id, first.size()]
	return ""

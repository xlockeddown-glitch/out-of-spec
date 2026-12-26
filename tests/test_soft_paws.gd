extends RefCounted

const Paws := preload("res://scripts/world/soft_paws.gd")
const KINDS: Array[String] = ["hen", "goat", "rabbit"]


func test_parts_budget_and_family_resemblance() -> String:
	var stage := Node3D.new()
	var problem := _parts(stage)
	stage.free()
	return problem


func _parts(stage: Node3D) -> String:
	for kind: String in KINDS:
		var spec := GameState.animal_group("dome_" + kind)
		var first := Paws.new(kind, spec.model_scale)
		stage.add_child(first)
		if first.eyes.size() != 2 or first.ears.size() != (0 if kind == "hen" else 2):
			return kind + " is missing pieces of its face."
		if first.feet.size() != (2 if kind == "hen" else 4) or first.head.position.z >= 0:
			return kind + " needs feet or a head at the front."
		var triangles := 0
		for part: MeshInstance3D in first.find_children("*", "MeshInstance3D", true, false):
			triangles += part.mesh.get_faces().size() / 3
			if part.mesh.surface_get_material(0) != first.body.mesh.surface_get_material(0):
				return kind + " has an unshared coat."
		print(kind, " triangles ", triangles)
		if triangles > 2500 or triangles < 500:
			return "Unexpected triangle count for " + kind
		var sizes: Array[float] = []
		for i: int in int(spec.group_size):
			var one := Paws.new(kind, spec.model_scale, i)
			var two := Paws.new(kind, spec.model_scale, i)
			stage.add_child(one)
			stage.add_child(two)
			if one.scale != two.scale or one.scale.x in sizes or one.body.mesh != two.body.mesh:
				return kind + " has no stable differences."
			if one.head.mesh != first.head.mesh or one.feet[0].mesh != first.feet[0].mesh:
				return kind + " did not share its parts."
			sizes.append(one.scale.x)
	return ""

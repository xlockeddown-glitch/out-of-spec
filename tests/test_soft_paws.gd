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


func test_nose_leads_walk_turn_and_flight() -> String:
	var farm := WildAnimals.new()
	GameState.get_tree().root.add_child(farm)
	var problem := ""
	for kind: String in KINDS:
		var entry: Dictionary = farm._groups["dome_" + kind].animals[0]
		if problem.is_empty():
			problem = _path(farm, entry)
	farm.free()
	return problem


func _path(farm: WildAnimals, entry: Dictionary) -> String:
	var rig: Paws = entry.visual
	var node: Node3D = entry.node
	node.position = Vector3.ZERO
	node.rotation.y = 0
	for way: Vector2 in [Vector2.UP, Vector2(0.2, 1).normalized(), Vector2.DOWN.rotated(PI)]:
		var fleeing := way.y < -0.9 and node.position != Vector3.ZERO
		var start := node.position
		for frame: int in 240:
			var before := node.position
			var yaw := node.rotation.y
			farm._walk(entry, way * 5, fleeing, 1.0 / 60, Vector2.INF)
			var travel := node.position - before
			var turn := absf(angle_difference(yaw, node.rotation.y))
			if turn > (0.251 if fleeing else 0.101):
				return rig.kind + " skipped the turn."
			if travel.length() > 0.0001:
				var nose := -rig.head.global_basis.z
				if Vector2(nose.x, nose.z).normalized().dot(way) < 0.999 or travel.normalized().dot(-node.basis.z) < 0.999:
					return rig.kind + " went tail first on frame " + str(frame)
		if node.position.distance_to(start) < (5.0 if fleeing else 1.9):
			return rig.kind + " took too long to set off."
	return ""


func test_planted_feet_hold_the_ground() -> String:
	var farm := WildAnimals.new()
	GameState.get_tree().root.add_child(farm)
	var problem := ""
	for kind: String in KINDS:
		if problem.is_empty():
			problem = _feet(farm, farm._groups["dome_" + kind].animals[0])
	farm.free()
	return problem


func _feet(farm: WildAnimals, entry: Dictionary) -> String:
	var rig: Paws = entry.visual
	entry.node.position = Vector3.ZERO
	entry.node.rotation = Vector3.ZERO
	var previous: Array[Vector3] = []
	var raised: Dictionary = {}
	var rests := 0
	for frame: int in 360:
		farm._walk(entry, Vector2.UP * 10, frame >= 180, 1.0 / 90, Vector2.INF)
		var planted := 0
		for i: int in rig.feet.size():
			var foot := rig.feet[i]
			var sole := foot.global_transform * (Vector3.UP * foot.mesh.get_aabb().position.y)
			if sole.y < -0.0001:
				return rig.kind + " stepped through the ground."
			if sole.y <= 0.0001:
				planted += 1
				if frame > 0 and previous[i].y <= 0.0001 and previous[i].distance_to(sole) > 0.0001:
					return rig.kind + " slid a planted foot on frame " + str(frame)
			else:
				raised[i] = true
			if frame == 0:
				previous.append(sole)
			previous[i] = sole
		if planted == 0 and rig.kind != "rabbit":
			return rig.kind + " floated."
		if planted == 4:
			rests += 1
	if raised.size() != rig.feet.size() or (rig.kind == "rabbit" and rests < 20):
		return rig.kind + " missed a step or a rest."
	for frame: int in 60:
		farm._walk(entry, Vector2.ZERO, false, 0.016, Vector2.INF)
	for i: int in rig.feet.size():
		if rig.feet[i].position != rig.stance[i] or not is_zero_approx(rig.position.y):
			return rig.kind + " never settled."
	return ""


func test_attention_feed_pause_and_culling() -> String:
	var farm := WildAnimals.new()
	GameState.get_tree().root.add_child(farm)
	var problem := _attention(farm)
	farm.free()
	return problem


func _attention(farm: WildAnimals) -> String:
	var group: Dictionary = farm._groups.dome_hen
	var rig: Paws = group.animals[0].visual
	var old: Dictionary = GameState.animal_groups.duplicate(true)
	GameState.animal_groups.dome_hen = GameState._default_animal_state()
	farm.refresh_markers()
	GameState.animal_groups.dome_hen.fed_today = true
	GameState.animals_changed.emit()
	GameState.animal_groups = old
	rig.advance(0.19, 0, 0.5, true)
	if rig.position.y < 0.14 or rig.head.rotation.x < 0.25 or rig.head.rotation.y < 0.3:
		return "Missed the feed hop or the look up."
	var age := rig.age
	var held := GameClock.paused
	GameClock.paused = true
	farm._process(0.1)
	GameClock.paused = held
	if age != rig.age or rig.position.y < 0.14:
		return "The pause changed a pose."
	farm._reload()
	if rig.joy != 0 or rig.position.y != 0:
		return "A loaded farm remembered a hop."
	group.spot_pos = Vector3.ONE * 200
	farm._process(0.1)
	if age != rig.age:
		return "A distant group animated."
	group.spot_pos = Vector3.ZERO
	farm.hide()
	farm._process(0.1)
	if age != rig.age:
		return "A hidden group animated."
	farm.show()
	farm._process(0.1)
	return "" if rig.age > age else "The visible group never woke up."


func test_same_animal_on_walks_at_home_and_in_the_comic() -> String:
	var stage := Node3D.new()
	GameState.get_tree().root.add_child(stage)
	var problem := _places(stage)
	stage.free()
	return problem


func _places(stage: Node3D) -> String:
	var farm := WildAnimals.new()
	stage.add_child(farm)
	var bed := PetsAtHome.make("decor_pet_bed")
	stage.add_child(bed)
	for kind: String in KINDS:
		var group: Dictionary = farm._groups["dome_" + kind]
		var pet := PetFollower.model(kind)
		stage.add_child(pet)
		if not pet is Paws or pet.kind != kind:
			return "Old follower for " + kind
		for entry: Dictionary in group.animals:
			if not entry.node.get_child(0) is Paws or entry.visual.head.mesh != pet.head.mesh:
				return "Wrong farm drawing for " + kind
		bed._lay(kind, DecorLookFurniture.PET_SPOTS.decor_pet_bed[0])
		var lying := bed.get_child(-1).get_child(0)
		if not lying is Paws or lying.head.mesh != pet.head.mesh or lying.eyes[0].scale.y > 0.2:
			return "Wrong sleeper for " + kind
		var mesh: ArrayMesh = MeetingsView.Models.model(Callable(MeetingsView.Models, kind))
		var kit := RoundKit.new()
		Paws.Art.whole(kit, kind)
		if mesh.get_faces() != kit.mesh().get_faces():
			return "Wrong meeting drawing for " + kind
		for folder: String in ["voxels", "voxels_cute"]:
			if FileAccess.file_exists("res://assets/%s/dome_%s.glb" % [folder, kind]):
				return "Left the old drawing for " + kind
	var patch := ComicPatch.new()
	patch._stage = Node3D.new()
	patch.add_child(patch._stage)
	patch._add_things()
	var goat := patch._stage.get_node_or_null("Goat")
	var correct: bool = goat is Paws and goat.kind == "goat"
	patch.walker.free()
	patch._hud.free()
	patch.free()
	return "" if correct else "The comic goat was left behind."

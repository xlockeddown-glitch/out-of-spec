extends RefCounted
## Follow the animals out of their tanks. Measure the coat itself, without the fur shells.

const PETS: Array[String] = ["curlyhair", "cobalt_sentinel", "crystal_weaver"]
const MARKS: Dictionary[String, Array] = {
	"curlyhair": ["curls"],
	"cobalt_sentinel": ["blue legs"],
	"crystal_weaver": ["emerald bands", "gems"],
}


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _coat(node: Node3D, id: String) -> String:
	var spider := node as PlushSpider
	if spider == null or spider.species != id or spider.husk or spider.form != PlushLooks.Form.ADULT:
		return "%s needs her adult coat." % id
	var mesh: Mesh = (spider.get_node("Bones/Coat") as MeshInstance3D).mesh
	if mesh != PlushLooks.build(id, PlushLooks.Form.ADULT, PlushSpider.material()).mesh:
		return "%s is wearing another coat." % id
	if mesh.get_surface_count() != 1 or spider.build().triangles > 4000:
		return "%s exceeds her draw budget." % id
	for mark: String in MARKS[id]:
		if not spider.has_mark(mark):
			return "%s lost %s." % [id, mark]
	return ""


func test_pet_coats_feet_and_direction() -> String:
	for id: String in PETS:
		var follower := PetFollower.new()
		follower.species_id = id
		_root().add_child(follower)
		var pet: Node3D = follower._visual
		var why: String = _coat(pet, id)
		var box: AABB = PetsAtHome._box_of(follower, pet)
		if why == "" and (absf(box.position.y) > 0.01 or box.size.z < 0.5 or box.size.z > 0.6):
			why = "%s stands at %s." % [id, box]
		if why == "" and (not pet.basis.z.normalized().is_equal_approx(Vector3.BACK) or pet.scale.z <= 0.0):
			why = "%s should face -Z." % id
		if follower._bubble.position.y < box.end.y + 0.15:
			why = "%s is behind her speech." % id
		follower.free()
		if why != "":
			return why
	return ""


func _poses(spider: PlushSpider) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for bone: int in PlushLooks.BONES:
		poses.append(spider.bones().get_bone_pose(bone))
	return poses


func _still(spider: PlushSpider) -> bool:
	var before: Array[Transform3D] = _poses(spider)
	for tick: int in 8:
		spider._process(0.1)
		if _poses(spider) != before:
			return false
	return true


func test_legs_step_only_on_the_move() -> String:
	var stage := Node3D.new()
	_root().add_child(stage)
	var target := Node3D.new()
	stage.add_child(target)
	var why: String = ""
	for id: String in PETS:
		var follower := PetFollower.new()
		follower.species_id = id
		stage.add_child(follower)
		var spider := follower._visual as PlushSpider
		if spider == null:
			why = "%s has no plush legs." % id
			break
		follower.follow(target, null, 0.05)
		var rest: Array[Transform3D] = _poses(spider)
		target.position.z -= 1.0
		for tick: int in 6:
			follower.follow(target, null, 0.05)
			spider._process(0.05)
		if spider.pace <= 0.0 or spider.pace > 1.0 or not is_zero_approx(spider.position.y):
			why = "%s isn't walking on the ground." % id
		for leg: int in PlushLooks.LEGS:
			var shin: int = PlushLooks.LEG + 2 * leg + 1
			if rest[shin].is_equal_approx(spider.bones().get_bone_pose(shin)):
				why = "%s drags leg %d." % [id, leg]
		for tick: int in 60:
			follower.follow(target, null, 0.05)
			spider._process(0.05)
		if spider.pace != 0.0 or spider._walk != 0.0:
			why = "%s keeps walking." % id
		follower.free()
	stage.free()
	return why


func test_spiders_settle_in_every_bed_spot() -> String:
	var why: String = ""
	for key: String in DecorLookFurniture.PET_SPOTS:
		var bed := PetsAtHome.make(key)
		_root().add_child(bed)
		for spot: Array in DecorLookFurniture.PET_SPOTS[key]:
			for id: String in PETS:
				bed._lay(id, spot)
				var lying: Node3D = bed.get_child(-1)
				var pet := lying.get_child(0) as PlushSpider
				var box: AABB = PetsAtHome._box_of(lying, lying)
				var room: Vector3 = spot[2]
				if pet == null or pet.idles or pet.pace != 0.0 or not _still(pet):
					why = "%s stirs in %s." % [id, key]
				elif box.size.x > room.x + 0.001 or box.size.z > room.z + 0.001 or box.end.y < 0.05 or box.position.y > 0.0:
					why = "%s does not fit %s: %s." % [id, key, box]
				lying.free()
		bed.free()
	return why

extends RefCounted
## Follow the animals out of their tanks. Measure the coat itself, without the fur shells.

const PETS: Array[String] = ["curlyhair", "cobalt_sentinel", "crystal_weaver"]
const MARKS: Dictionary[String, Array] = {
	VentSpider.SPECIES: ["cracks", "slag"],
	RareSpiderLook.BANDED_ID: ["band", "collar", "leg bands"],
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


## Measure along her own axes, before she turns toward the grate or down the tunnel.
func _wild(node: Node3D, id: String, old: Vector2) -> String:
	var why: String = _coat(node, id)
	if why != "":
		return why
	var spider := node as PlushSpider
	var size: Vector3 = spider.build().mesh.get_aabb().size * spider.scale
	if size.x > old.x or size.z > old.y or size.z < old.y * 0.7:
		return "%s has grown or shrunk too much: %s." % [id, size]
	return ""


func test_vent_coat_clears_the_rim() -> String:
	var kept: Dictionary = SaveGame.snapshot()
	var reduced: bool = GameSettings.reduced_effects()
	GameState.new_farm()
	var setup: RefCounted = preload("res://tests/test_vent_spider.gd").new()
	setup._ready_farm(GameState)
	var vent := VentSpider.new()
	_root().add_child(vent)
	var spider: Node3D = vent.get_child(0)
	var why: String = _wild(spider, VentSpider.SPECIES, Vector2(0.46, 0.418) * 4.0)
	var rim: Vector3 = GameState.vent_spider_vent()["at"] + VentSpider.RIM
	if not vent.visible or not vent.position.is_equal_approx(rim):
		why = "She missed the rim."
	GameSettings.set_reduced_effects(false)
	GameState.vent_spider_lost_day = GameClock.get_day_index()
	vent._process(0.25)
	if not vent.visible or vent.position.y >= rim.y:
		why = "She should be part way down."
	vent._process(0.3)
	var top: float = PetsAtHome._box_of(vent, spider).end.y + PlushSpider.FUR_LONG * spider.scale.y
	if vent.visible or vent.position.y + top >= rim.y:
		why = "Her back is still above the vent."
	GameSettings.set_reduced_effects(true)
	GameState.vent_spider_lost_day = 0
	vent._process(0.001)
	if not vent.visible or not vent.position.is_equal_approx(rim):
		why = "With reduced effects she should be straight back up."
	vent.free()
	GameSettings.set_reduced_effects(reduced)
	var back: String = SaveGame.restore(kept)
	return why if why != "" else back


func test_every_stray_keeps_its_bands_and_sway() -> String:
	var tunnel := PhobosServiceTunnel.new()
	_root().add_child(tunnel)
	var why: String = ""
	if tunnel.stray_nodes.size() != PhobosServiceTunnel.STRAY_COUNT:
		why = "Missing strays."
	tunnel._process(0.25)
	for i: int in tunnel.stray_nodes.size():
		var stray: Node3D = tunnel.stray_nodes[i]
		why = _wild(stray, RareSpiderLook.BANDED_ID, Vector2(0.46, 0.415) * 1.85)
		if why != "":
			break
		if stray != tunnel.get_node_or_null("Strays/Stray_%d" % i) or not stray.has_meta(&"base_yaw"):
			why = "Stray %d lost its name or heading." % i
			break
		var yaw: float = stray.rotation.y
		tunnel._process(0.1)
		if is_equal_approx(yaw, stray.rotation.y):
			why = "Stray %d no longer sways." % i
			break
	tunnel.free()
	return why


func test_the_blue_sentinel_runs_for_cover() -> String:
	var out: bool = GameState.sentinel_out
	GameState.sentinel_out = true
	var sentinel := WildSentinel.new()
	_root().add_child(sentinel)
	var why: String = _wild(sentinel.get_child(0), "cobalt_sentinel", Vector2(0.329, 0.342) * 4.0)
	if why == "":
		var spider := sentinel.get_child(0) as PlushSpider
		var rest: Transform3D = spider.bones().get_bone_pose(PlushLooks.LEG)
		if not sentinel.visible or spider.pace != 0.0:
			why = "She should be waiting at the sump."
		GameState.sentinel_out = false
		sentinel._refresh()
		sentinel._process(0.2)
		spider._process(0.2)
		if not sentinel.visible or sentinel.position.z >= GameState.SENTINEL_AT.z or spider.pace <= 1.0 \
				or rest.is_equal_approx(spider.bones().get_bone_pose(PlushLooks.LEG)):
			why = "She did not run for cover."
		sentinel._process(WildSentinel.BOLT_S)
		if sentinel.visible:
			why = "She is still in sight."
	sentinel.free()
	GameState.sentinel_out = out
	return why


func test_reduced_effects_quiet_every_coat() -> String:
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(true)
	var camera := Camera3D.new()
	_root().add_child(camera)
	camera.make_current()
	var why: String = ""
	for id: String in MARKS:
		var spider := PlushSpider.make(id)
		_root().add_child(spider)
		if not _still(spider):
			why = "%s fidgets with reduced effects." % id
		spider.free()
	camera.free()
	GameSettings.set_reduced_effects(reduced)
	return why

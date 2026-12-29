extends RefCounted
## Slice 374: fuel props on the farm, walkers and borrowed tractors.

const FARM: PackedScene = preload("res://scenes/main_farm.tscn")
const GUEST: String = "player_2"


func test_fuel_models_load() -> String:
	for model: String in ["fuel_can", "bram_fuel_stand", "fuel_dipstick", "farm_fuel_tank", "farm_fuel_pump", "prover_can"]:
		var scene := load(CuteLook.model_path("res://assets/voxels/%s.glb" % model)) as PackedScene
		if scene == null:
			return "%s did not load." % model
		var root: Node = scene.instantiate()
		var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
		var ok: bool = not meshes.is_empty() and meshes[0].mesh != null
		root.free()
		if not ok:
			return "%s has no mesh." % model
	return ""


func _box(body: Node3D) -> AABB:
	var shape: CollisionShape3D = body.get_node("Shape")
	var size: Vector3 = (shape.shape as BoxShape3D).size
	return body.transform * shape.transform * AABB(-size * 0.5, size)


func test_stand_clear_of_bay_and_in_reach_on_foot() -> String:
	var scene: Node = FARM.instantiate()
	var world: Node = scene.get_node("WorldView/WorldViewport/World")
	var stand := world.get_node_or_null("BramFuelStand") as StaticBody3D
	var dryer: Node3D = world.get_node("AirDryerModel")
	var problem: String = ""
	if stand == null or stand.collision_layer != 5 or stand.get_node("Shape").disabled:
		problem = "The fuel stand needs a solid farm collider."
	elif stand.get_node("Model").model_path != "res://assets/voxels/bram_fuel_stand.glb":
		problem = "The fuel stand is missing its model."
	elif _box(stand).intersects(_box(world.get_node("BramBay"))):
		problem = "The fuel stand blocks the drive zone."
	elif _box(stand).position.x < BiomeData.PLOT_HALF_M:
		problem = "The fuel stand encroaches on tillable soil."
	elif _box(stand).intersects(dryer.transform * _box(dryer.get_node("Inspect"))):
		problem = "The fuel stand overlaps the air dryer."
	else:
		var front: Vector3 = stand.transform * Vector3.BACK
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		if Vector2(front.x - bay.x, front.z - bay.z).length() > RoverFuel.BAY_REACH_M:
			problem = "A walker at the counter is outside buying reach."
		elif BiomeData.road_gap(Vector2(stand.position.x, stand.position.z)) < BiomeData.ROAD_HALF_M + 0.8:
			problem = "The fuel stand crowds the road."
	scene.free()
	return problem


func _has_can(node: Node) -> bool:
	var can := node.find_child("FuelCan", true, false) as ModelSlot
	return can != null and can.visible and can.has_model()


func test_carried_and_stowed_cans_follow_their_owners_and_reload() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var opened: bool = SaveGame.farm_open
	SaveGame.farm_open = false
	var who: String = GameState.local_player_id
	var own_id: String = GameState.ensure_player_rover(who)
	var other_id: String = GameState.ensure_player_rover(GUEST)
	GameState.rover_cans = {own_id: 4.0, other_id: 0.0}
	GameState.fuel_in_hand = {GUEST: 3.0}
	var scene: Node = FARM.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var problem: String = _check_cans(scene, who, own_id, other_id)
	scene.free()
	var restored: String = SaveGame.restore(held)
	SaveGame.farm_open = opened
	CoopWalkers.forget()
	return problem if problem != "" else restored


func _check_cans(scene: Node, who: String, own_id: String, other_id: String) -> String:
	var own: RoverController = scene.rover_node_for_id(own_id)
	var other: RoverController = scene.rover_node_for_id(other_id)
	var walkers: FarmWalkers = scene._walkers
	var stand: Node3D = own.get_node("../BramFuelStand")
	CoopWalkers.stand(who, stand.global_transform * Vector3.BACK)
	walkers._physics_process(0.0)
	walkers._show_friend(GUEST, [3.0, 0.0, 2.0, 0.0, 0.0], 0.0)
	var local: WalkerModel = walkers._own.model
	var friend: WalkerModel = walkers._friends[GUEST]
	if not _has_can(own) or _has_can(other) or _has_can(local) or not _has_can(friend):
		return "Initial hand or rack copied another player's can."
	var saved: Dictionary = GameState.farm_to_dict()
	GameState.credits = RoverFuel.CAN_PRICE_CR
	if GameState.buy_fuel_can(-1, who) != "" or not _has_can(local):
		return "Buying on foot at the counter did not put a can in the walker's hand."
	GameState.fuel_in_hand.erase(GUEST)
	GameState.rover_cans = {own_id: 0.0, other_id: 3.0}
	GameState.fuel_changed.emit()
	if _has_can(own) or not _has_can(other) or not _has_can(local) or _has_can(friend):
		return "Changing hands and racks did not update both players."
	local.set_seated(true)
	if _has_can(local):
		return "The passenger is still holding a can."
	local.set_seated(false)
	if not _has_can(local):
		return "The can did not return on dismount."
	var problem: String = GameState.farm_from_dict(saved)
	if problem != "":
		return problem
	if not _has_can(own) or _has_can(other) or _has_can(local) or not _has_can(friend):
		return "Loading the farm did not restore the saved hands and racks."
	return ""


func test_zone_rack_follows_the_lent_rover_only() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var guest_id: String = GameState.ensure_player_rover(GUEST)
	GameState.rover_cans = {GameState.ROVER: 0.0, guest_id: 2.0}
	GameState.rover_zone = GameState.TUNNELS_ZONE
	GameState.rover_lent = true
	GameState.rover_lent_from = guest_id
	var scene: Node = (load("res://scenes/basalt_tunnels.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var rover: RoverController = scene.get_node("%Rover")
	var problem: String = ""
	if not _has_can(rover):
		problem = "The guest's spare did not travel with the lent tractor."
	GameState.rover_lent = false
	GameState.rover_place_changed.emit()
	if _has_can(rover):
		problem = "The shared field rover kept the guest's spare."
	scene.free()
	var restored: String = SaveGame.restore(held)
	return problem if problem != "" else restored

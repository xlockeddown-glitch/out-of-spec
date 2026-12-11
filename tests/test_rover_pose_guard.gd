extends RefCounted
## Slice 284: a save or sync while the farm rover is out of the tree must not park it at the
## origin, and nothing may trip over standing_at() being null while the rover is away.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")


func test_saving_with_the_rover_out_of_the_tree_keeps_its_parking() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var at := Transform3D(Basis(Vector3.UP, 0.5), Vector3(12.0, 0.05, 9.0))
	GameState.park_rover(GameState.ROVER, at)
	var rover := RoverController.new()
	rover.rover_id = GameState.ROVER
	tree.root.add_child(rover)
	rover.global_transform = Transform3D(Basis.IDENTITY, Vector3(30.0, 0.05, 30.0))
	tree.root.remove_child(rover)  # its exit parks it where it stood, as it should
	GameState.park_rover(GameState.ROVER, at)
	var live: Variant = rover.live_transform()
	SaveGame.saving.emit()
	var kept: Vector3 = GameState.parked_rover_transform(GameState.ROVER).origin
	rover.free()
	if live != null:
		return "live_transform must be null out of the tree, got %s" % [live]
	if not kept.is_equal_approx(at.origin):
		return "A save with the rover out of the tree moved its parking to %s, expected %s" % [kept, at.origin]
	return ""


func test_callers_cope_with_no_position_while_the_rover_is_away() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	GameState.park_rover(GameState.ROVER, Transform3D(Basis.IDENTITY, Vector3(-20.0, 0.05, 0.0)))
	var farm: Node = FarmScene.instantiate()
	tree.root.add_child(farm)
	var saved_zone: String = GameState.rover_zone
	GameState.rover_zone = GameState.TUNNELS_ZONE
	GameState.rover_lent = true
	var problem: String = ""
	if GameState.standing_at(GameState.local_player_id) != null:
		problem = "Test set-up: standing_at must be null while the rover is away."
	elif not (farm.call(&"_animal_in_reach") as Dictionary).is_empty():
		problem = "No position must mean no animal in reach."
	elif not (farm.call(&"_weigh_animal_in_reach") as Dictionary).is_empty():
		problem = "No position must mean no animal to weigh."
	else:
		var animals: Node = farm.get(&"_animals") as Node
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 0.5
		animals._process(0.016)
	GameState.rover_lent = false
	GameState.rover_zone = saved_zone
	farm.free()
	return problem

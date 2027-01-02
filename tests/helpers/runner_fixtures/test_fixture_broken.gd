extends RefCounted
## Fixture for test_runner_exit_code.gd: the first test breaks with a world open. The second must not meet it.


func test_a_breaks_with_a_world_open() -> String:
	var world := Node3D.new()
	world.name = "FixtureWorld"
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	WalkAreaScene.area_id = "fixture"
	CoopWalkers.out["player_1"] = []
	Input.action_press(&"ui_accept")
	var gone: Node = null
	gone.queue_free()
	return ""


func test_b_starts_clean() -> String:
	if (Engine.get_main_loop() as SceneTree).root.has_node(^"FixtureWorld"):
		return "the broken test's world is still there"
	if WalkAreaScene.area_id != "" or not CoopWalkers.out.is_empty():
		return "a player is still where the broken test left them"
	return "a button is still held" if Input.is_action_pressed(&"ui_accept") else ""

extends "res://tests/coop_net.gd"
## Slice 320: a friend in an on-foot area is shown there, not on the farm.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const GUEST_ID: String = "player_2"

var _made: Array[Node] = []


func _walkers(session: Node) -> Node:
	var state: Node = session.commands.state
	var rovers: Node = RoversScript.new()
	rovers.start(session, state)
	var walkers: Node = WalkersScript.new()
	walkers.start(session, state, rovers)
	_made.append_array([walkers, rovers])
	return walkers


func _end_with(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	CoopWalkers.forget()
	return _finish(problem)


func test_a_player_in_an_area_has_a_pose_there_only() -> String:
	var walkers: Node = _walkers(_session())
	walkers.enter_area(GUEST_ID, MineCrawl.ID, [3.0, 0.0, 4.0, 0.5, 2.0])
	if not walkers.is_in_area(GUEST_ID):
		return _end_with("enter_area must mark the player.")
	if not walkers.area_poses(MineCrawl.ID).has(GUEST_ID) or walkers.area_poses("elsewhere").has(GUEST_ID):
		return _end_with("The pose belongs to its own area.")
	walkers._on_rover_place()
	if not walkers.is_in_area(GUEST_ID):
		return _end_with("A rover move must not pull a friend out of an area.")
	walkers.leave_area(GUEST_ID)
	if walkers.is_in_area(GUEST_ID) or not walkers.area_poses(MineCrawl.ID).is_empty():
		return _end_with("leave_area must clear it.")
	return _end_with("")


func test_the_host_hears_a_guest_walking_in_an_area() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	var guest: Node = _guest(host)
	var theirs: Node = _walkers(guest)
	mine.enter_area(GUEST_ID, MineCrawl.ID)
	mine._on_walked(GUEST_ID, [5.0, 0.0, 6.0, 0.0, 3.0])
	var poses: Dictionary = mine.area_poses(MineCrawl.ID)
	if not poses.has(GUEST_ID) or absf(float(poses[GUEST_ID][0]) - 5.0) > 0.01:
		return _end_with("The host must keep the guest's area pose.")
	mine._on_walked(GUEST_ID, [NAN, 0.0, 0.0, 0.0, 0.0])
	if absf(float(mine.area_poses(MineCrawl.ID)[GUEST_ID][0]) - 5.0) > 0.01:
		return _end_with("A pose that is not sane must be ignored.")
	theirs.area_moved(MineCrawl.ID, Vector3(1.0, 0.0, 1.0), 0.0, 0.0)
	return _end_with("")


func test_the_scene_shows_a_friend_in_the_area() -> String:
	WalkAreaScene.begin(MineCrawl.ID, Transform3D.IDENTITY)
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	CoopWalkers.enter_area(GUEST_ID, MineCrawl.ID, [3.0, 0.0, 4.0, 0.0, 0.0])
	scene._show_friends(0.1)
	var problem: String = ""
	if not scene.friends.has(GUEST_ID):
		problem = "A friend in the area must be shown."
	elif (scene.friends[GUEST_ID] as Node3D).position.distance_to(Vector3(3.0, 0.0, 4.0)) > 0.1:
		problem = "The friend must stand at their pose."
	if problem == "":
		CoopWalkers.leave_area(GUEST_ID)
		scene._show_friends(0.1)
		if not scene.friends.is_empty():
			problem = "A friend who left must go."
	scene.free()
	CoopWalkers.forget()
	return problem

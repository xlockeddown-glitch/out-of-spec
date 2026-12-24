extends RefCounted

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const Vote: GDScript = preload("res://tests/test_vote_case.gd")
const Room: GDScript = preload("res://scripts/world/airing_cupboard.gd")
var net: Net = Net.new()

class Levered extends SideRules:
	func stages() -> Array[String]:
		return ["open"]

func _refused(farm: Node, who: String) -> String:
	var walkers: Node = farm._walkers()
	var before: Array = [farm.farm_to_dict(), walkers._side_passes.duplicate(true), walkers.out.duplicate(true), walkers.in_area.duplicate(true)]
	var reply: Dictionary = farm.cupboard_enter(who)
	if reply.ok or reply.line == "" or before != [farm.farm_to_dict(), walkers._side_passes, walkers.out, walkers.in_area]:
		return "Bad refusal for %s: %s" % [who, reply]
	return ""

func test_refusals() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		net._walk(who, CupboardCrack.FRONT)
		farm.side_state[Room.QUEST].stage = "open"
		var why: String = _refused(farm, who)
		farm.side_state = SideCase.clean()
		why += Vote.new()._settled(farm, farm._walkers(), "stay")
		why += _refused(farm, who)
		farm.side_state[Room.QUEST].stage = "open"
		farm.robots["test_bot"] = {}
		for id: String in [farm.MANAGER_ID, "absent", "test_bot"]:
			net._walk(id, CupboardCrack.FRONT)
			why += _refused(farm, id)
		farm.robots.erase("test_bot")
		net._walk(who, CupboardCrack.BACK)
		why += _refused(farm, who)
		var far: Variant = net._ask(guest, &"cupboard_enter")
		if not far is Dictionary or far.ok or far.line != Room.line("far"):
			why += " Guest walked in from the rope."
		net._park(who, CupboardCrack.FRONT)
		why += _refused(farm, who)
		farm._walkers().enter_area(who, BShift.ID)
		return why + _refused(farm, who))

func _say(w: Node, who: String, cell: Vector2i, later: int = 0) -> void:
	var at: Vector3 = WalkArea.get_area(Room.ID).cell_to_world(cell)
	w.area_walked(who, [at.x, at.y, at.z, 0.0, 0.0, Room.ID], Time.get_ticks_msec() + later)

func test_two_guests_both_exits_and_late_arrival() -> String:
	SideCase.test_rules[Room.QUEST] = Levered
	var result: String = net._play(func(farm: Node, guest: Node) -> String:
		var w: Node = farm._walkers()
		var why: String = Vote.new()._settled(farm, w, "down")
		if why != "":
			return why
		farm.side_state[Room.QUEST].stage = "open"
		farm.side_changed.emit()
		net._now += 1000000
		net._host_sync.tick(net._now)
		if not net._both(func() -> bool: return Room.is_open(guest.commands.state)):
			return "The guest missed the opening."
		var late: Node = net._join()
		if late == null or not Room.is_open(late.commands.state):
			return "The late join missed it."
		CoopSession.players.assign(net._host_end.players)
		var ids: Array[String] = [guest.commands.state.local_player_id, late.commands.state.local_player_id]
		var parked: Dictionary = farm.rover_transforms.duplicate(true)
		for who: String in ids:
			net._walk(who, CupboardCrack.FRONT)
		for answer: Variant in net._race(guest, late, &"cupboard_enter", []):
			if not answer is Dictionary or not answer.ok:
				return "Entry refused: %s" % [answer]
		for who: String in ids:
			_say(w, who, Room.SPAWN)
			if not w.is_in_area(who, Room.ID):
				return "Wrong landing for " + who
		for id: String in [Room.DOOR, Room.ROPE]:
			var who: String = ids.pop_front()
			_say(w, who, Room.HOLE if id == Room.ROPE else Room.EXIT, 5000)
			w.leave_area(who)
			if ClaimCase.foot_of(farm, who) != (CupboardCrack.FRONT if id == Room.DOOR else CupboardCrack.BACK):
				return "Wrong farm landing at " + id
		return "" if parked == farm.rover_transforms else "A rover followed.")
	SideCase.test_rules.erase(Room.QUEST)
	return result

func test_save_inside() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var opened: String = SaveGame.open_scene
	var tree: SceneTree = Engine.get_main_loop()
	var previous: Node = tree.current_scene
	var old_id: String = WalkAreaScene.area_id
	WalkAreaScene.area_id = Room.ID
	var scene: Node = load(WalkAreaScene.SCENE_PATH).instantiate()
	tree.root.add_child(scene)
	tree.current_scene = scene
	var saved: PackedByteArray = var_to_bytes(SaveGame.snapshot())
	tree.current_scene = previous
	scene.free()
	var why: String = SaveGame.restore(bytes_to_var(saved))
	if SaveGame.open_scene != SceneSwitcher.FARM_SCENE or CoopWalkers.is_in_area(GameState.local_player_id):
		why += "Stayed inside"
	WalkAreaScene.area_id = old_id
	SaveGame.open_scene = opened
	return why + SaveGame.restore(held)

extends RefCounted

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const Rules: GDScript = preload("res://tests/test_hut_case.gd")
const ENTER: StringName = &"white_walk_enter"
var net: Net = Net.new()


func _refused(farm: Node, who: String, key: String) -> String:
	var w: Node = farm._walkers()
	var before: Array = [GameClock.elapsed_days, farm.farm_to_dict(), w._side_passes, w.out, w.in_area].duplicate(true)
	var reply: Dictionary = farm.white_walk_enter(who)
	if reply != {"ok": false, "line": WhiteWalk.line(key)} or before != [GameClock.elapsed_days, farm.farm_to_dict(), w._side_passes, w.out, w.in_area]:
		return "Bad %s refusal for %s: %s" % [key, who, reply]
	return ""


func test_refusals_and_guest_alone() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var w: Node = farm._walkers()
		net._walk(who, SnowBank.FRONT)
		var why: String = _refused(farm, who, "closed")
		FarmCommands.guest = true
		why += _refused(farm, who, "host")
		FarmCommands.guest = false
		farm.hut_state.done = 0
		if not WhiteWalk.is_open(farm):
			return "Day zero rescue ignored"
		farm.hut_state.done = -1
		Rules.open_hut(farm)
		why += Rules.play_to(farm, "done")
		farm.player_places.clear()
		farm.robots["test_bot"] = {}
		for id: String in [farm.MANAGER_ID, "absent", "test_bot"]:
			why += _refused(farm, id, "player")
		farm.robots.erase("test_bot")
		farm.player_places[who] = [ZonePresence.DOME, 0]
		why += _refused(farm, who, "foot")
		farm.player_places.erase(who)
		farm.shuttle_trips[who] = {}
		why += _refused(farm, who, "foot")
		farm.shuttle_trips.erase(who)
		w.riding[who] = farm.ROVER
		why += _refused(farm, who, "foot")
		w.riding.erase(who)
		w.out[who][1] = INF
		why += _refused(farm, who, "foot")
		w.out[who] = []
		why += _refused(farm, who, "foot")
		w.out.erase(who)
		why += _refused(farm, who, "foot")
		net._park(who, SnowBank.FRONT)
		why += _refused(farm, who, "foot")
		net._walk(who, SnowBank.MOUTH + Vector2.DOWN * 2.61)
		why += _refused(farm, who, "far")
		if net._ask(guest, ENTER) != {"ok": false, "line": WhiteWalk.line("far")}:
			why += "Distant guest admitted."
		net._walk(who, SnowBank.MOUTH + Vector2.DOWN * 2.59)
		var answer: Variant = net._ask(guest, ENTER)
		if not answer is Dictionary or not answer.ok:
			return why + "Refused inside reach %s" % [answer]
		if net._ask(guest, ENTER) != answer or w._side_passes.get(who, []).size() != 1:
			return why + "Double press changed the landing"
		_say(w, who, RelayHut.ID, RelayHut.SPAWN)
		if w.is_in_area(who):
			return "Guest landed in the hut without the walk"
		_say(w, who, WhiteWalk.ID, WhiteWalk.ROUTE[2])
		if w.is_in_area(who):
			return why + "Wrong landing or skipped walk"
		_say(w, who, WhiteWalk.ID, WhiteWalk.ROUTE[0])
		if not w.is_in_area(who, WhiteWalk.ID) or w.is_in_area(farm.local_player_id):
			return why + "Wrong guest"
		why += _refused(farm, who, "foot")
		for skip: int in [2, 3]:
			_say(w, who, WhiteWalk.ID, WhiteWalk.ROUTE[skip])
			if w.spot(w.in_area[who].pose) != WalkArea.get_area(WhiteWalk.ID).cell_to_world(WhiteWalk.ROUTE[0]):
				return "Host accepted the shortcut across the ridges"
		var east := Vector2i(17, 15)
		var west := Vector2i(2, 15)
		var area: WalkArea = WalkArea.get_area(WhiteWalk.ID)
		for cell: Vector2i in [WhiteWalk.ROUTE[1], WhiteWalk.ROUTE[2], east]:
			_say(w, who, WhiteWalk.ID, cell)
		if w.spot(w.in_area[who].pose) != area.cell_to_world(east):
			return "Could not stand below the ridge end"
		_say(w, who, WhiteWalk.ID, west)
		if w.spot(w.in_area[who].pose) != area.cell_to_world(east):
			return "Host let a guest through the solid ridge"
		_say(w, who, RelayHut.ID, RelayHut.SPAWN)
		if not w.is_in_area(who, WhiteWalk.ID):
			return "Guest went straight from post to hut"
		w._on_player_left(who)
		if w.is_in_area(who) or w._side_passes.has(who) or w._side_left.has(who):
			return "The walk kept a departed guest"
		net._walk(who, SnowBank.FRONT)
		w.open_side_door(who, WhiteWalk.DOOR, Time.get_ticks_msec() - CoopWalkers.ARRIVAL_MS - 1)
		_say(w, who, WhiteWalk.ID, WhiteWalk.ROUTE[0])
		if w.is_in_area(who):
			return "Expired bank pass admitted the guest"
		return why)


func _say(w: Node, who: String, id: String, cell: Vector2i) -> void:
	var at: Vector3 = WalkArea.get_area(id).cell_to_world(cell)
	w._area_at[who] = Time.get_ticks_msec() - 30000
	w.area_walked(who, [at.x, at.y, at.z, 0.0, 0.0, id], Time.get_ticks_msec())


func test_rescue_two_guests_and_crossing() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var w: Node = farm._walkers()
		Rules.open_hut(farm)
		if Rules.play_to(farm, "done") != "":
			return "Radio rescue failed"
		farm.player_places.clear()
		net._now += 1000000
		net._host_sync.tick(net._now)
		if not net._both(func() -> bool: return WhiteWalk.is_open(guest.commands.state)):
			return "Guest missed rescue"
		var late: Node = net._join()
		if late == null or not WhiteWalk.is_open(late.commands.state):
			return "Late join missed rescue"
		CoopSession.players.assign(net._host_end.players)
		var a: String = guest.commands.state.local_player_id
		var b: String = late.commands.state.local_player_id
		var parked: Dictionary = farm.rover_transforms.duplicate(true)
		for who: String in [a, b]:
			net._walk(who, SnowBank.FRONT)
		for link: Dictionary in net._host_end._links.values():
			link.tokens = float(Net.SessionScript.BURST)
		var answers: Array = net._race(guest, late, ENTER, [])
		if answers.size() != 2 or not answers.all(func(answer: Variant) -> bool: return answer is Dictionary and answer.ok):
			return "Entry race failed %s" % [answers]
		for who: String in [a, b]:
			_say(w, who, WhiteWalk.ID, WhiteWalk.ROUTE[0])
			if not w.is_in_area(who, WhiteWalk.ID):
				return "Wrong landing"
			for cell: Vector2i in WhiteWalk.ROUTE:
				_say(w, who, WhiteWalk.ID, cell)
		# No leave, then a late one. Both must keep the player inside.
		_say(w, a, RelayHut.ID, RelayHut.SPAWN)
		w.area_walked(a, [0.0, 0.0, 0.0, 0.0, 0.0, CoopWalkers.SIDE_LEFT_TAG + WhiteWalk.ID], Time.get_ticks_msec())
		if not w.is_in_area(a, RelayHut.ID):
			return "Lost or late leave"
		farm.hut_state.done = -1
		for who: String in [a, b]:
			w.leave_area(who)
		_say(w, a, WhiteWalk.ID, Vector2i(17, 3))
		_say(w, b, RelayHut.ID, RelayHut.SPAWN)
		if not w.is_in_area(a, WhiteWalk.ID) or not w.is_in_area(b, RelayHut.ID):
			return "Crossing failed"
		w.leave_area(b)
		_say(w, b, WhiteWalk.ID, Vector2i(17, 3))
		for who: String in [a, b]:
			_say(w, who, WhiteWalk.ID, WhiteWalk.EXIT)
			if w.spot(w.in_area[who].pose) != WalkArea.get_area(WhiteWalk.ID).cell_to_world(Vector2i(17, 3)):
				return "Host accepted the shortcut back from the hut"
			for turn: int in [2, 1]:
				_say(w, who, WhiteWalk.ID, WhiteWalk.ROUTE[turn])
			_say(w, who, WhiteWalk.ID, WhiteWalk.EXIT)
			if w.spot(w.in_area[who].pose) != WalkArea.get_area(WhiteWalk.ID).cell_to_world(WhiteWalk.EXIT):
				return "Host refused the rope back"
			w.leave_area(who)
			if ClaimCase.foot_of(farm, who) != SnowBank.FRONT:
				return "Wrong return"
		return "" if parked == farm.rover_transforms else "A rover followed.")


func test_save_inside() -> String:
	return _restore(WhiteWalk.ID) + _restore(RelayHut.ID)

func _restore(id: String) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var opened: String = SaveGame.open_scene
	var tree: SceneTree = Engine.get_main_loop()
	var previous: Node = tree.current_scene
	var old_id: String = WalkAreaScene.area_id
	WalkAreaScene.area_id = id
	var scene: Node = load(WalkAreaScene.SCENE_PATH).instantiate()
	tree.root.add_child(scene)
	tree.current_scene = scene
	var saved: PackedByteArray = var_to_bytes(SaveGame.snapshot())
	tree.current_scene = previous
	scene.free()
	var why: String = SaveGame.restore(bytes_to_var(saved))
	if CoopWalkers._side_passes.has(GameState.local_player_id) or SaveGame.open_scene != SceneSwitcher.FARM_SCENE or CoopWalkers.is_in_area(GameState.local_player_id):
		why += "Stayed inside"
	WalkAreaScene.area_id = old_id
	SaveGame.open_scene = opened
	return why + SaveGame.restore(held)

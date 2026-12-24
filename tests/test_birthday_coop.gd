extends RefCounted

const Solo := preload("res://tests/test_birthday.gd")
const D := preload("res://scripts/world/deep_lockers.gd")
const ID: String = D.QUEST
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_opposite_directions_and_both_exits() -> String:
	var doors := preload("res://tests/test_side_rooms_coop.gd").new()
	doors._open(true)
	doors.Rooms.remove()
	var held: Dictionary = GameState.side_state
	GameState.side_state = doors._hw.farm.side_state
	GameState.side_state[ID].stage = "told"
	var result: String = _cross(doors)
	GameState.side_state = held
	return doors._done(result)

func _cross(doors: RefCounted) -> String:
	doors._hw.open_hatch(doors._gid)
	doors._walk(BShift.ID, BShift.DOWN)
	for exit: Vector2i in [D.UP, D.SHAFT]:
		doors._walk(BShift.ID, BShift.DOWN)
		doors._hw.area_moved(D.ID, WalkArea.get_area(D.ID).cell_to_world(exit), 0, 0)
		doors._gw.leave_area(doors._gid)
		doors._hw.leave_area(doors.HOST_ID)
		doors._deliver()
		var land := Vector2i(8, 4) if exit == D.UP else Vector2i(2, 3)
		doors._hw.area_moved(BShift.ID, WalkArea.get_area(BShift.ID).cell_to_world(land), 0, 0)
		doors._walk(D.ID, Vector2i(3, 7))
		doors._tell()
		if not doors._in(D.ID) or not doors._gw.is_in_area(doors.HOST_ID, BShift.ID):
			return "The players could not cross."
		doors._walk(D.ID, exit)
		doors._hw.area_moved(BShift.ID, WalkArea.get_area(BShift.ID).cell_to_world(BShift.DOWN), 0, 0)
		doors._hw.leave_area(doors.HOST_ID)
		doors._leave()
		doors._hw.area_moved(D.ID, WalkArea.get_area(D.ID).cell_to_world(Vector2i(3, 7)), 0, 0)
		doors._walk(BShift.ID, land)
		doors._tell()
		if not doors._in(BShift.ID) or doors._hw._side_refused.has(doors._gid) or not doors._gw.is_in_area(doors.HOST_ID, D.ID):
			return "Guest refused at %s." % exit
	return ""

func test_guest_alone_and_three_each() -> String:
	for share: bool in [false, true]:
		var issue: String = net._play(_play.bind(share))
		if issue != "":
			return issue
	return ""

func _play(farm: Node, guest: Node, share: bool) -> String:
	Solo.Offers._before_birthday(farm)
	farm.side_quests()
	var host: Node = net._host_end
	var walkers: Node = net._host_walkers()
	var who: String = net._id(guest)
	var xp: int = farm.lab_xp
	for job: Array in [["wendell", &"side_step", "talk"], ["cards", &"side_read", 1], ["cards", &"side_read", 0],
			["book", &"side_read", 2], ["book", &"side_answer", 241.0], ["book", &"side_step", "talk"]]:
		Solo.stand(walkers, job[0], who)
		var answer: Variant = net._ask(guest, job[1], [ID, job[2]])
		if not answer is Dictionary or not answer.ok:
			return "Guest %s: %s" % [job, answer]
	for i: int in range(3, 9, 2):
		Solo.stand(walkers, str(i), who)
		if share:
			Solo.stand(walkers, str(i + 1))
			FarmCommands.guest = true
			var a: Array = net._send(guest, &"side_read", [ID, i])
			FarmCommands.guest = false
			var b: Array = net._send(host, &"side_read", [ID, i + 1])
			if not net._both(func() -> bool: return a.size() == 1 and b.size() == 1) or not a[0].ok or not b[0].ok:
				return "Lost simultaneous parcels."
		else:
			for parcel: int in [i, i + 1]:
				Solo.stand(walkers, str(parcel), who)
				if not net._ask(guest, &"side_read", [ID, parcel]).ok:
					return "Missed parcel %d." % parcel
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state):
			return "Guest missed a parcel."
	Solo.stand(walkers, "juniper", who)
	if not net._ask(guest, &"side_step", [ID, "serve"]).ok or farm.lab_xp != xp + 90:
		return "No party."
	var late: Node = net._join()
	if late == null or late.commands.state.side_state != farm.side_state:
		return "Late guest missed the party."
	var held: Array = [GameState.side_state, GameState.quest_state, WalkAreaScene.area_id, WalkAreaScene.arrive_cell]
	GameState.side_state = late.commands.state.side_state
	GameState.quest_state = late.commands.state.quest_state
	var scene: WalkAreaScene = Solo.new().yard._scene(BShift.ID)
	var room := scene.find_child("BShiftRoom", true, false) as BShiftRoom
	var kept: bool = room._flags.visible and room._kept.visible and room._hands.size() == 4 and room._kept.has_node("Presents")
	scene.free()
	CoopWalkers.forget()
	GameState.side_state = held[0]
	GameState.quest_state = held[1]
	WalkAreaScene.area_id = held[2]
	WalkAreaScene.arrive_cell = held[3]
	if not kept:
		return "No decorations on the late screen."
	for i: int in 2:
		BirthdayQuest.dawn(farm, int(farm.side_state[ID].wait_until) + i)
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state[ID].stage == "rung"):
			return "Guest missed the call."
	return "" if farm.phone_log.count(D.line("call")) == 1 and guest.commands.state.phone_log.count(D.line("call")) == 1 else "Expected one call each."

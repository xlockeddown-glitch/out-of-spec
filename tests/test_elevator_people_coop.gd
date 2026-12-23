extends RefCounted
## Slice 539: the elevator's people with two players, over the claim tests' real sessions.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")

var _net: Net = Net.new()


func _start(farm: GameStateScript) -> void:
	farm.elevator_state = ElevatorCase.clean()
	farm.elevator_state.stage = "running"
	farm.elevator_state.weights = 1200
	farm.elevator_state.stops = ElevatorCase.STOPS.duplicate()
	for who: String in farm.players_present():
		farm._set_place(who, VallesDepth.ZONE, 0)
		farm._walkers().out.erase(who)


func _stand_by(walkers: Node, who: String, id: String, off: Vector3 = Vector3.ZERO) -> void:
	var at: Vector3 = ElevatorTalk.talk_spot(ElevatorTalk.PLACES[id]) + off
	walkers.enter_area(who, ElevatorTalk.PLACES[id]["area"], [at.x, at.y, at.z, 0.0, 0.0])


func _friendship(farm: GameStateScript, id: String, who: String) -> int:
	return int(NpcMoods.bond(farm, id, who)["friendship"])


## Whether the guest's farm has caught up with the host's.
func _same(farm: GameStateScript, copy: GameStateScript) -> bool:
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	return _net._both(func() -> bool:
		return copy.npc_moods == farm.npc_moods and copy.npc_bonds == farm.npc_bonds and copy.elevator_state == farm.elevator_state)


func test_a_guest_befriends_them_too() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_start(farm)
		var copy: GameStateScript = guest.commands.state
		var hid: String = farm.local_player_id
		var gid: String = copy.local_player_id
		var walkers: Node = farm._walkers()
		for id: String in ["merritt", "aurelia"]:
			_stand_by(walkers, gid, id, Vector3(0.0, 0.0, WalkArea.REACH_M + 0.2))
			if _net._does(guest, &"talk_to_npc", [id]) != ElevatorQuests.line("near") or _friendship(farm, id, gid) != 0:
				return "The host should go by its own pose of the guest at %s." % id
			_stand_by(walkers, gid, id)
			_stand_by(walkers, hid, id)
			farm.harvest_bin.assign([{"crop_id": "lensberry", "in_spec": true}])
			var why: String = _net._does(guest, &"talk_to_npc", [id])
			if why == "":
				why = _net._does(guest, &"npc_choose", [id, "ask_day"])
			if why == "":
				why = _net._does(guest, &"npc_gift", [id, "lensberry"])
			if why == "":
				why = farm.talk_to_npc(id, hid)
			if why != "":
				return "%s: %s" % [id, why]
			if not _same(farm, copy):
				return "The guest's farm never caught up on %s." % id
			var happy: String = "pleased" if id == "merritt" else "delighted"
			for end: GameStateScript in [farm, copy]:
				if NpcMoods.view(end, id)["mood"] != happy:
					return "%s should look %s to both." % [id, happy]
				if _friendship(end, id, gid) != 7 or _friendship(end, id, hid) != 2:
					return "%s: guest %d, host %d." % [id, _friendship(end, id, gid), _friendship(end, id, hid)]
		return ""
	)


func test_a_guest_who_is_behind_is_not_refused() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_start(farm)
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		copy.elevator_state = ElevatorCase.clean()
		for id: String in ["merritt", "aurelia"]:
			_stand_by(farm._walkers(), gid, id)
			var at: Vector3 = ElevatorTalk.talk_spot(ElevatorTalk.PLACES[id])
			guest.commands.walkers.in_area[gid] = {"area": ElevatorTalk.PLACES[id]["area"], "pose": [at.x, at.y, at.z, 0.0, 0.0]}
			FarmCommands.guest = true
			var own: String = ElevatorTalk.talk_problem(copy, gid, id)
			FarmCommands.guest = false
			if own != "":
				return "The guest behind the host was told: " + own
			var why: String = _net._does(guest, &"talk_to_npc", [id])
			if why != "" or _friendship(farm, id, gid) != 2:
				return "The host refused %s: %s" % [id, why]
			# The host still decides who is in.
			farm.elevator_state = ElevatorCase.clean()
			why = _net._does(guest, &"talk_to_npc", [id])
			_start(farm)
			if why != ElevatorTalk.line("nobody"):
				return "The host let a guest talk to nobody: " + why
			copy.elevator_state = ElevatorCase.clean()
		return ""
	)

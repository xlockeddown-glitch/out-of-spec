extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID


func _tell(guest: Node, who: String, action: StringName, args: Array) -> Variant:
	if who == HOST:
		return _host_end.commands.execute(who, action, args)
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(CoopSession.BURST)
	return _ask(guest, action, args)


func _meet(farm: GameStateScript, who: String, id: String, hour: float, foot: bool = true) -> Dictionary:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(10, hour)
	farm.npc_rounds.clear()
	var pose: Dictionary = farm.npc_pose(id)
	farm.player_places[who] = [pose.zone, 0]
	var at: Vector2 = pose.at + Vector2.RIGHT
	farm.walkers_node.out.clear()
	farm.rover_transforms.clear()
	if foot:
		_walk(who, at)
	else:
		farm.rover_transforms[farm.rover_for(who)] = Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.y))
	return pose


func test_two_minutes_in_each_room_on_foot_and_in_a_rover() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var token: int = 0
		for who: String in [HOST, guest.commands.state.local_player_id]:
			for foot: bool in [true, false]:
				for visit: Array in [["bram", 8.4, 9.0], ["lin", 10.4, 11.0], ["lin", 13.4, 14.0], ["kestrel", 21.4, 21.8]]:
					var id: String = visit[0]
					var before: Dictionary = _meet(farm, who, id, visit[1], foot)
					token += 1
					for pulse: int in 25:
						if _tell(guest, who, &"npc_conversation", [id, token, pulse]) != true:
							return "No hold for %s %s foot=%s pulse=%d" % [who, visit, foot, pulse]
						GameClock.elapsed_days = GameClock.elapsed_at_hour(10, visit[2])
						farm.tick_npc_rounds(5.0 if pulse < 24 else 0.01)
						var pose: Dictionary = farm.npc_pose(id)
						var face: Vector2 = Vector2(0, 6.5) - before.at if before.zone == "dome" else Vector2.RIGHT
						if pose.at != before.at or pose.walking or absf(angle_difference(pose.yaw, atan2(face.x, face.y))) > 0.001:
							return "%s did not stand facing %s at %s" % [id, who, before.at]
					if _tell(guest, who, &"npc_conversation", [id, token, -1]) != true:
						return "Could not close %s" % id
					farm.walkers_node.out.clear()
					farm.rover_transforms.clear()
					farm.tick_npc_rounds(0.1)
					var moved: float = before.at.distance_to(farm.npc_pose(id).at)
					if moved <= 0.0 or moved > NpcRounds.walk_speed() * 0.101:
						return "%s stuck or jumped after the talk: %s" % [id, moved]
		return "")


func test_disconnect_releases_the_last_listener() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		_host_end.player_left.connect(farm.forget_place)
		var pose: Dictionary = _meet(farm, gid, "bram", 8.4)
		_walk(HOST, pose.at + Vector2.LEFT)
		CoopBeds.in_bed.append(gid)
		for who: String in [HOST, gid]:
			if _tell(guest, who, &"npc_conversation", ["bram", 1, 0]) != true:
				return "Two people can talk together."
		if gid not in CoopBeds.in_bed or farm.talked_today("bram", gid):
			return "A hold woke the guest or recorded a greeting."
		farm.npc_conversation("bram", 1, -1, HOST)
		GameClock.elapsed_days += 0.05
		farm.tick_npc_rounds(15)
		if farm.npc_pose("bram").at != pose.at or farm._talks.size() != 1:
			return "The first close ended both conversations."
		var late: Node = _join()
		if late == null or not late.commands.state._talks.is_empty() or late.commands.state.npc_pose("bram").walking:
			return "A new guest should see a still figure and own no hold."
		guest.leave()
		_stopped.clear()
		if not _both(func() -> bool: return gid not in _host_end.players):
			return "The guest never left."
		return "" if farm._talks.is_empty() else "Disconnect left Bram pinned.")


func test_timeouts_movement_load_session_and_flare() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		for reason: String in ["lost close", "limit", "move", "place", "load", "session", "flare"]:
			var id: String = "kestrel" if reason == "flare" else "bram"
			var pose: Dictionary = _meet(farm, gid, id, 21.0 if id == "kestrel" else 8.0)
			var token: int = Time.get_ticks_usec()
			if not farm.npc_conversation(id, token, 0, gid) or farm.npc_conversation(id, token, 0, gid):
				return "Opening must work exactly once."
			match reason:
				"lost close": farm._talks[gid].expiry -= farm.TALK_TIMEOUT_MS
				"limit": farm._talks[gid].until -= farm.TALK_LIMIT_MS
				"move": _walk(gid, pose.at + Vector2.RIGHT * 5)
				"place": farm._set_place(gid, ZonePresence.DOME, 0)
				"load": farm.farm_loaded.emit()
				"session": farm.clear_other_places()
				"flare": GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 2.1)
			farm.tick_npc_rounds(0.1)
			if not farm._talks.is_empty() or farm.npc_conversation(id, token, 1, gid):
				return "Talk survived %s." % reason
			if reason == "flare" and not farm.npc_pose(id).is_empty():
				return "Kestrel missed her exit."
		return "")


func test_only_the_prompt_gets_the_outer_half_meter() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		var pose: Dictionary = _meet(farm, gid, "bram", 8.4)
		_walk(gid, pose.at + Vector2.RIGHT * 4)
		for args: Array in [["bram", 1, 0], ["missing", 1, 0], ["bram", "bad", 0]]:
			if _tell(guest, gid, &"npc_conversation", args) == true or not farm._talks.is_empty():
				return "Invalid or distant hold accepted."
		_walk(gid, pose.at + Vector2.RIGHT * 3)
		if not farm.npc_conversation("bram", 2, 0, gid):
			return "Missing slack for a guest's last step."
		farm.npc_conversation("bram", 2, -1, gid)
		_walk(gid, pose.at + Vector2.RIGHT * 2.4)
		if not farm.npc_prompt("bram", gid):
			return "The talk prompt was ignored."
		GameClock.elapsed_days += 0.05
		farm.tick_npc_rounds(9.9)
		if farm.npc_pose("bram").at != pose.at:
			return "Bram left the prompt early."
		farm.tick_npc_rounds(0.5)
		return "" if farm.npc_pose("bram").at != pose.at else "A prompt got longer than a bystander.")


func test_an_open_screen_survives_dawn_then_says_goodbye() -> String:
	var state := preload("res://tests/test_planboard_kestrel_ui.gd").new()
	return await state._with_state(func() -> String:
		var holder := Node.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(holder)
		var who: String = GameState.local_player_id
		GameState.player_places[who] = [ZonePresence.DOME, 0]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 5.9)
		GameState.npc_rounds.clear()
		var before: Dictionary = GameState.npc_pose("lin")
		var problem: String = ""
		if not ConversationUI.open_for(holder, "lin"):
			holder.free()
			return "Lin did not open."
		var screen := holder.get_tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 11.0)
		screen._opened -= GameState.TALK_REFRESH_MS
		screen._process(0.1)
		GameState.tick_npc_rounds(1)
		if GameState.npc_pose("lin").at != before.at or GameState._talks.get(who, {}).get("pulse") != 1:
			problem = "Dawn interrupted the screen or it never refreshed."
		screen._opened -= GameState.TALK_LIMIT_MS
		screen._process(0.1)
		if not GameState._talks.is_empty() or not screen._left_dome or screen._stops != [screen._close_button]:
			problem = "The time limit must leave only goodbye."
		screen.free()
		holder.free()
		return problem)

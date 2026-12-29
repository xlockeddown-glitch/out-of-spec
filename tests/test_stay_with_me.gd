extends "res://tests/coop_farm.gd"

const Paws := preload("res://scripts/world/soft_paws.gd")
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
		screen._said_at -= GameState.TALK_REFRESH_MS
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


func _at_hatch(farm: GameStateScript, gid: String) -> Vector2:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.0 - 2.0 / 60.0)
	farm.coffee_truck = CoffeeTruck.placed(GameClock.elapsed_days)
	var pose: Dictionary = farm.coffee_truck_pose()
	for who: String in [HOST, gid]:
		_walk(who, pose.hatch)
	return pose.at


func _customer(farm: GameStateScript, guest: Node, who: String, index: int) -> String:
	var ticket: Dictionary = _tell(guest, who, &"coffee_shift", [1, true]) if index == 0 else _tell(guest, who, &"coffee_take_order", [])
	if not ticket.ok:
		return "No ticket %d for %s: %s" % [index, who, ticket]
	farm._coffee_tickets[ticket.number].taken_ms -= 10000
	var order: Dictionary = CoffeeOrders.order(farm.world_seed, ticket.day, ticket.number)
	var pour: String = CoffeeOrders.pour_text(CoffeeOrders.seller_pour(order))
	var paid: Dictionary = _tell(guest, who, &"coffee_serve", [ticket.number, ticket.day, pour])
	return "" if paid.ok else "Unpaid: %s" % [paid]


func _drive(farm: GameStateScript, seconds: float) -> void:
	GameClock.elapsed_days += seconds / GameClock.seconds_per_day
	farm.tick_coffee_truck(seconds)


func test_truck_waits_between_customers_for_both_shifts() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		var parked: Vector2 = _at_hatch(farm, gid)
		for index: int in CoffeeOrders.shift_max():
			for who: String in [HOST, gid]:
				var problem: String = _customer(farm, guest, who, index)
				if problem != "":
					return problem
			if farm.coffee_order_open():
				return "No ticket should be open between customers."
			_drive(farm, CoffeeTruck.order_hold_s() + 10.0)
			if index + 1 < CoffeeOrders.shift_max():
				if farm.coffee_truck_pose().at != parked or farm._coffee_shifts.size() != 2:
					return "The truck drove away between customers."
				if farm.coffee_shift(2, true, gid).ok:
					return "Cannot restart a shift after closing."
		if not farm._coffee_shifts.is_empty() or farm.coffee_truck_pose().at == parked:
			return "The last customer should let the truck leave."
		return "")


func test_stop_one_shift_then_lose_the_guest() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		var parked: Vector2 = _at_hatch(farm, gid)
		_host_end.player_left.connect(farm.forget_place)
		for who: String in [HOST, gid]:
			var problem: String = _customer(farm, guest, who, 0)
			if problem != "":
				return problem
		var late: Node = _join()
		if late == null or not late.commands.state._coffee_shifts.is_empty() or late.commands.state.coffee_truck_pose().at != parked:
			return "A late join must see the truck without owning a shift."
		_tell(guest, HOST, &"coffee_shift", [1, false])
		_drive(farm, 55)
		if farm._coffee_shifts.keys() != [gid] or farm.coffee_truck_pose().at != parked or farm.coffee_shift(2, true, HOST).ok:
			return "The guest alone should have a shift, even with the host at the hatch."
		guest.leave()
		_stopped.clear()
		if not _both(func() -> bool: return farm._coffee_shifts.is_empty()):
			return "The guest took the truck keys."
		_drive(farm, 10)
		return "" if farm.coffee_truck_pose().at != parked else "The truck stayed after disconnect.")


func test_shift_save_clock_jump_and_timeout() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		for token: int in range(1, 6):
			var parked: Vector2 = _at_hatch(farm, gid)
			_walk(gid, parked + Vector2(12, 12))
			if farm.coffee_shift(token, true, gid).ok or farm.coffee_shift(token, false, gid).ok:
				return "Remote shift from a distance."
			_walk(gid, farm.coffee_truck_pose().hatch)
			if not farm.coffee_shift(token, true, gid).ok or farm.coffee_shift(token, true, gid).ok:
				return "Start must work once."
			_drive(farm, 55)
			if farm.coffee_truck_pose().at != parked:
				return "An open shift ticket should outlast a lone order."
			match token:
				1:
					var saved: Dictionary = farm.farm_to_dict()
					if saved.has("_coffee_shifts") or saved.coffee_truck != CoffeeTruck.placed(GameClock.elapsed_days) or farm.farm_from_dict(saved) != "":
						return "The saved truck should follow its timetable."
				2:
					GameClock.elapsed_days += 0.25
					_drive(farm, 0.1)
					if farm.coffee_truck_pose().at != CoffeeTruck.pose(CoffeeTruck.placed(GameClock.elapsed_days), GameClock.get_hour()).at:
						return "The clock jump lost the truck."
				3:
					farm._coffee_shifts[gid].until -= int(CoffeeOrders.shift_max() * CoffeeOrders.ticket_s() * 1000)
					_drive(farm, 0.1)
				4:
					_walk(gid, parked + Vector2(12, 12))
					_drive(farm, 0.1)
				5: farm.clear_other_places()
			if not farm._coffee_shifts.is_empty() or farm.coffee_order_open():
				return "Still held after case %d." % token
		return "")


func test_closing_the_hatch_screen_ends_the_shift() -> String:
	var state := preload("res://tests/test_planboard_kestrel_ui.gd").new()
	return await state._with_state(func() -> String:
		var before: Dictionary = CoopWalkers.out.duplicate(true)
		var who: String = GameState.local_player_id
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.99)
		GameState.coffee_truck = CoffeeTruck.placed(GameClock.elapsed_days)
		var at: Vector2 = GameState.coffee_truck_pose().hatch
		CoopWalkers.out[who] = [at.x, 0.0, at.y, 0.0, 0.0]
		var screen := CoffeeTruckUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(screen)
		screen._work_shift()
		var problem: String = ""
		if not GameState._coffee_shifts.has(who):
			problem = "The first pour had no shift."
		screen.close()
		screen.free()
		if GameState._coffee_shifts.has(who) or GameState.coffee_order_open():
			problem = "Close left a shift or ticket behind."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.1)
		screen = CoffeeTruckUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(screen)
		if screen.button_for("shift") != null or screen._buttons["shift"].text != CoffeeOrders.say("next_stop"):
			problem = "A late arrival should see the next stop message."
		screen.free()
		CoopWalkers.out.assign(before)
		GameState._last_shift.erase(who)
		return problem)


# The dark eye voxels are on the face of all three meshes. Read the actual
# vertices so a reversed import cannot agree with a hard-coded test axis.
func _eyes(node: Node3D, visual: Paws) -> Vector3:
	var middle := Vector3.ZERO
	for eye: MeshInstance3D in visual.eyes:
		middle += node.to_local(eye.global_position) / visual.eyes.size()
	# The face is normal to the row of its eyes.
	return Vector3(0, 0, middle.z).normalized()


func test_animals_walk_face_first_in_eight_directions() -> String:
	var old: Dictionary = CoopWalkers.out.duplicate(true)
	var days: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 10.0)
	CoopWalkers.out[GameState.local_player_id] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var wild := WildAnimals.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(wild)
	var problem: String = _walk_animals(wild)
	wild.free()
	CoopWalkers.out.assign(old)
	GameClock.elapsed_days = days
	return problem


func _walk_animals(wild: WildAnimals) -> String:
	for id: String in GameState.animal_group_ids():
		var many: int = wild._groups[id].animals.size()
		if many < 2:
			return "%s should be a group." % id
		for one: int in many:
			var problem: String = _walk_animal(wild, id, one)
			if problem != "":
				return "Animal %d: %s" % [one, problem]
	return ""


func _walk_animal(wild: WildAnimals, id: String, one: int) -> String:
	const DT: float = 1.0 / 480.0
	var group: Dictionary = wild._groups[id]
	var entry: Dictionary = group.animals[one]
	var node: Node3D = entry.node
	var face: Vector3 = _eyes(node, entry.visual)
	if face == Vector3.ZERO:
		return "Cannot locate the eyes of %s." % id
	for i: int in 8:
		var direction := Vector2.from_angle(i * TAU / 8)
		node.position = group.spot_pos
		var start: Vector3 = node.position
		entry.target = Vector2(start.x, start.z) + direction
		node.rotation.y = atan2(-direction.x, -direction.y)
		var yaw: float = node.rotation.y
		for frame: int in 150:
			wild._process(DT)
			if absf(angle_difference(yaw, node.rotation.y)) > 0.12:
				return "%s snapped on frame %d." % [id, frame]
			yaw = node.rotation.y
		var travel: Vector3 = node.position - start
		travel.y = 0
		if (node.basis * face).dot(travel.normalized()) < 0.999:
			return "%s faced %s moving %s in direction %d (eyes %s)." % [id, node.basis * face, travel, i, face]
		entry.target = Vector2(node.position.x, node.position.z)
		entry.pause_s = 1.0
		for frame: int in 10:
			wild._process(DT)
		if node.rotation.y != yaw:
			return "%s spun at rest." % id
	return ""


func test_a_rover_rolling_to_a_stop_keeps_the_talk() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		for who: String in [HOST, guest.commands.state.local_player_id]:
			var pose: Dictionary = _meet(farm, who, "bram", 8.4, false)
			var rover: String = farm.rover_for(who)
			if _tell(guest, who, &"npc_conversation", ["bram", 1, 0]) != true:
				return "No hold for %s in a rover." % who
			GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 9.0)
			var slack: float = 0.0 if who == HOST else CoopWalkers.AREA_SLACK_M
			var pulse: int = 0
			for way: Vector2 in [Vector2(1.3, 0.3), Vector2(1.7, 0.9), Vector2(NpcRounds.TALK_M + slack - 0.1, 0)]:
				farm.rover_transforms[rover].origin = Vector3(pose.at.x + way.x, 0, pose.at.y + way.y)
				farm.tick_npc_rounds(1.0)
				pulse += 1
				if _tell(guest, who, &"npc_conversation", ["bram", 1, pulse]) != true or farm.npc_pose("bram").at != pose.at:
					return "The rolling rover of %s lost the talk at %s." % [who, way]
				if absf(angle_difference(farm.npc_pose("bram").yaw, atan2(way.x, way.y))) > 0.001:
					return "Bram should look at the rover of %s." % who
			farm.rover_transforms[rover].origin.x = pose.at.x + NpcRounds.TALK_M + slack + 0.1
			farm.tick_npc_rounds(0.1)
			if not farm._talks.is_empty():
				return "%s drove away and kept Bram." % who
		return "")


# As if `ms` had gone by for every hold and limit.
func _pass_ms(farm: Node, ms: int) -> void:
	for talk: Dictionary in farm._talks.values():
		talk.until -= ms
		talk.expiry -= ms
	for time: Dictionary in farm._talk_times.values():
		time.until -= ms
		time.rest -= ms


func test_new_tokens_never_pin_a_person() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		for crowd: Array in [[gid], [HOST, gid]]:
			_meet(farm, gid, "bram", 8.4)
			farm._clear_visits()
			for who: String in crowd:
				_walk(who, farm.npc_pose("bram").at + Vector2.RIGHT)
			var limit: int = farm.TALK_LIMIT_MS if crowd.size() == 1 else farm.TALK_LIMIT_ALL_MS
			var held_ms: int = 0
			var free_ms: int = 0
			var rested: bool = false
			for step: int in 240:
				# A changed client asks with a new token each time. It leaves and joins, too.
				# Two of them take turns: the next starts as the first one's time runs out.
				var who: String = crowd[floori(step / 37.0) % crowd.size()]
				farm.npc_conversation("bram", step + 1, 0, who)
				if step % 7 == 0:
					farm._last_talk.erase(who)
				farm._talk_targets()
				if farm._talks.is_empty():
					free_ms += 5000
				else:
					# The short gap between two callers is no rest.
					if free_ms >= farm.TALK_REST_MS - 10000:
						rested = true
						held_ms = 0
					free_ms = 0
					held_ms += 5000
					if held_ms > limit + 5000:
						return "%d callers pinned Bram for %d ms." % [crowd.size(), held_ms]
				_pass_ms(farm, 5000)
			if not rested:
				return "%d callers never got him back." % crowd.size()
		return "")


func test_a_newer_screen_takes_over_but_not_the_limit() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		_meet(farm, gid, "bram", 8.4)
		if not farm.npc_conversation("bram", 5, 0, gid):
			return "No hold."
		var until: int = farm._talks[gid].until
		if not farm.npc_conversation("bram", 6, 0, gid) or farm._talks[gid].until != until:
			return "A new screen should go on with the same limit."
		if farm.npc_conversation("bram", 5, 1, gid) or farm.npc_conversation("bram", 5, -1, gid) or farm._talks[gid].token != 6:
			return "The old screen still had a say."
		return "")


func test_a_session_keeps_only_the_hosts_own_visit() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		_at_hatch(farm, gid)
		for who: String in [HOST, gid]:
			if not farm.coffee_shift(1, true, who).ok:
				return "No shift for %s." % who
		farm.clear_other_places()
		if farm._coffee_shifts.keys() != [HOST] or farm._coffee_tickets.size() != 1 or not farm.coffee_order_open():
			return "Only the host's shift and ticket should be left: %s" % [farm._coffee_shifts]
		_meet(farm, HOST, "bram", 8.4)
		var at: Vector2 = farm.npc_pose("bram").at
		farm.player_places[gid] = [ZonePresence.FARM, 0]
		_walk(gid, at + Vector2.LEFT)
		for who: String in [HOST, gid]:
			if not farm.npc_conversation("bram", 1, 0, who) or not farm.npc_prompt("bram", who):
				return "No hold for %s." % who
		farm.clear_other_places()
		if farm._talks.keys() != [HOST] or farm._prompts.keys() != [HOST] or not farm.npc_conversation("bram", 1, 1, HOST):
			return "Only the host's talk should be left: %s" % [farm._talks]
		farm.farm_loaded.emit()
		return "" if farm._talks.is_empty() and farm._talk_times.is_empty() else "A loaded farm kept a talk.")


func test_a_repeated_shift_is_not_the_next_stop() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		_at_hatch(farm, gid)
		if not farm.coffee_shift(3, true, gid).ok:
			return "No shift."
		for token: int in [3, 4]:
			if farm.coffee_shift(token, true, gid).reason != CoffeeOrders.say("busy"):
				return "Token %d with an open shift got the wrong words." % token
		farm.coffee_shift(3, false, gid)
		if farm.coffee_shift(3, true, gid).reason != CoffeeOrders.say("busy"):
			return "A repeated request got the wrong words."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.0 + 1.0 / 60.0)
		farm.coffee_truck.clock = GameClock.elapsed_days
		return "" if farm.coffee_shift(4, true, gid).reason == CoffeeOrders.say("next_stop") else "A late arrival should hear about the next stop.")


func test_guest_prompt_renewals_get_answers_without_farm_sends() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		_meet(farm, gid, "bram", 8.4)
		var number: int = _host_sync._sent[gid].number
		for i: int in 3:
			if _tell(guest, gid, &"npc_prompt", ["bram"]) != true or farm._prompts.get(gid) != "bram":
				return "The host must hear and answer each prompt."
		return "" if _host_sync._sent[gid].number == number else "Prompt renewals sent extra farm parts.")


func test_a_prompt_said_again_is_no_longer_wait() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		var pose: Dictionary = _meet(farm, gid, "bram", 8.4)
		_walk(gid, pose.at + Vector2.RIGHT * 2.4)
		farm.tick_npc_rounds(0.01)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 9.0)
		for step: int in 33:
			farm.npc_prompt("bram", gid)
			farm.tick_npc_rounds(0.3)
		if farm.npc_pose("bram").at != pose.at:
			return "Bram left the prompt early."
		for step: int in 3:
			farm.npc_prompt("bram", gid)
			farm.tick_npc_rounds(0.3)
		return "" if farm.npc_pose("bram").at != pose.at else "Repeating the prompt kept Bram longer.")


func test_the_prompt_is_sent_again_now_and_then() -> String:
	var main := preload("res://scripts/main_farm.gd").new()
	var held_guest: bool = FarmCommands.guest
	var held_remote: Callable = FarmCommands.remote
	var sent: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, args: Array) -> bool:
		sent.append(args[0])
		return false
	for ms: int in range(0, 9001, 20):
		main._say_prompt("bram", 5000 + ms)
	for ms: int in range(0, 9001, 20):
		main._say_prompt("", 15000 + ms)
	FarmCommands.guest = held_guest
	FarmCommands.remote = held_remote
	main.free()
	return "" if sent == ["bram", "bram", "bram", "bram", ""] else "Sent in 9 s and after: %s" % [sent]


# Opens a talk beside `id` and gives the screen to `body`, all put back after.
func _with_screen(id: String, body: Callable) -> String:
	var state := preload("res://tests/test_planboard_kestrel_ui.gd").new()
	return await state._with_state(func() -> String:
		var tree := Engine.get_main_loop() as SceneTree
		var who: String = GameState.local_player_id
		var before: Dictionary = CoopWalkers.out.duplicate(true)
		var remote: Callable = FarmCommands.remote
		GameState._clear_visits()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(10, {"lin": 5.9, "bram": 8.4, "kestrel": 21.4}[id])
		GameState.npc_rounds.clear()
		GameState.tick_npc_rounds(0.01)
		var pose: Dictionary = GameState.npc_pose(id)
		GameState.player_places[who] = [pose.zone, 0]
		CoopWalkers.out.erase(who)
		if pose.zone == ZonePresence.FARM:
			CoopWalkers.out[who] = [pose.at.x + 1.0, 0.0, pose.at.y, 0.0, 0.0]
		var holder := Node.new()
		tree.root.add_child(holder)
		var problem: String = await body.call(holder, pose)
		var screen: Node = tree.get_first_node_in_group(ConversationUI.GROUP)
		if screen != null:
			screen.free()
		holder.free()
		FarmCommands.guest = false
		FarmCommands.remote = remote
		CoopWalkers.out.assign(before)
		GameState._clear_visits()
		return problem)


func _open(holder: Node, id: String) -> ConversationUI:
	ConversationUI.open_for(holder, id)
	return holder.get_tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI


func _words(node: Node) -> String:
	var out: String = ""
	for label: Node in node.find_children("*", "Label", true, false):
		if not label.is_queued_for_deletion():
			out += (label as Label).text.replace("\u00a0", " ") + "\n"
	return out


# Moves the screen's own clocks on and lets it look at them.
func _screen_ms(screen: ConversationUI, ms: int) -> void:
	screen._said_at -= ms
	screen._opened -= ms
	if screen._again_at != 0:
		screen._again_at -= ms
	screen._process(0.01)


func _said_goodbye(screen: ConversationUI) -> bool:
	var words: String = _words(screen)
	return screen._left_dome and screen._stops == [screen._close_button] and words.contains(ConversationUI.TIME_UP_LINE) \
			and not words.contains("farm")


# A talk with no hold: no goodbye, nothing held, and nothing asked any more.
func _goes_on_without_hold(screen: ConversationUI) -> String:
	for go: int in 6:
		_screen_ms(screen, GameState.TALK_REFRESH_MS)
	if screen._left_dome or screen._over or screen._stops == [screen._close_button] or _words(screen).contains(ConversationUI.TIME_UP_LINE):
		return "The talk ended: %s" % _words(screen)
	if screen._token != 0 or screen._again_at != 0 or not GameState._talks.is_empty():
		return "A talk without a hold should hold and ask nothing."
	return ""


func test_the_host_screen_gets_a_dropped_hold_back() -> String:
	return await _with_screen("bram", func(holder: Node, pose: Dictionary) -> String:
		var who: String = GameState.local_player_id
		var screen: ConversationUI = _open(holder, "bram")
		if screen == null or not GameState._talks.has(who):
			return "No hold."
		var token: int = screen._token
		var until: int = GameState._talks[who].until
		GameState._talks.erase(who)
		_screen_ms(screen, GameState.TALK_REFRESH_MS)
		if GameState._talks.has(who) or screen._left_dome:
			return "A lost hold should wait a moment before the next try."
		_screen_ms(screen, ConversationUI.HOLD_RETRY_MS)
		if GameState._talks.get(who, {}).get("token", 0) <= token or GameState._talks[who].until != until:
			return "The screen should hold Bram again, with no new limit."
		# The time with him is spent: a few more tries, then the talk goes on without a hold.
		GameState._talks.erase(who)
		for time: Dictionary in GameState._talk_times.values():
			time.until = 0
		_screen_ms(screen, GameState.TALK_REFRESH_MS)
		for go: int in ConversationUI.HOLD_TRIES:
			if screen._left_dome:
				return "Gave up after %d tries." % go
			_screen_ms(screen, ConversationUI.HOLD_RETRY_MS)
		var problem: String = _goes_on_without_hold(screen)
		if problem != "":
			return "Tries spent: " + problem
		screen.free()
		# He is out of reach: no more tries, and the talk goes on.
		GameState._clear_visits()
		screen = _open(holder, "bram")
		CoopWalkers.out[who][0] = pose.at.x + 30.0
		_screen_ms(screen, GameState.TALK_REFRESH_MS)
		problem = _goes_on_without_hold(screen)
		if problem != "" or not GameState._talks.is_empty():
			return "Out of reach: " + problem
		screen.free()
		# On the phone nobody is held and nobody runs out of time.
		screen = _open(holder, "bram")
		_screen_ms(screen, GameState.TALK_LIMIT_MS)
		return "" if not screen._left_dome and GameState._talks.is_empty() else "A phone call ran out of time.")


func test_a_guest_screen_asks_again_but_not_for_ever() -> String:
	return await _with_screen("bram", func(holder: Node, _pose: Dictionary) -> String:
		var asked: Array = []
		var answers: Array = [false, true, false, true]
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			if action != &"npc_conversation":
				return ""
			asked.append(args)
			await holder.get_tree().process_frame
			return true if args[2] == -1 else answers.pop_front() if not answers.is_empty() else false
		var screen: ConversationUI = _open(holder, "bram")
		var tree: SceneTree = holder.get_tree()
		for wait: int in [0, ConversationUI.HOLD_RETRY_MS, GameState.TALK_REFRESH_MS, ConversationUI.HOLD_RETRY_MS]:
			_screen_ms(screen, wait)
			await tree.process_frame
			await tree.process_frame
		var pulses: Array = asked.map(func(args: Array) -> int: return args[2])
		if pulses != [0, 0, 1, 0] or not (asked[0][1] < asked[1][1] and asked[1][1] == asked[2][1] and asked[2][1] < asked[3][1]):
			return "Refused, held, dropped, held should be four questions: %s" % [asked]
		if screen._left_dome or screen._token == 0 or screen._again_at != 0:
			return "The guest's talk should go on."
		for go: int in 12:
			_screen_ms(screen, GameState.TALK_REFRESH_MS)
			await tree.process_frame
			await tree.process_frame
		pulses = asked.map(func(args: Array) -> int: return args[2])
		if pulses != [0, 0, 1, 0, 1, 0, 0, 0, -1]:
			return "Three tries and a close, then nothing more: %s" % [pulses]
		var problem: String = _goes_on_without_hold(screen)
		await tree.process_frame
		return problem if problem != "" else "" if asked.size() == pulses.size() else "A talk without a hold kept asking.")


func test_a_first_time_guest_keeps_the_talk_when_the_shared_time_is_spent() -> String:
	return await _with_screen("bram", func(holder: Node, _pose: Dictionary) -> String:
		var who: String = GameState.local_player_id
		GameState._talk_times[["bram", ""]] = {"until": 0, "rest": Time.get_ticks_msec() + GameState.TALK_REST_MS}
		var screen: ConversationUI = _open(holder, "bram")
		if screen == null:
			return "No screen."
		for go: int in ConversationUI.HOLD_TRIES + 2:
			_screen_ms(screen, ConversationUI.HOLD_RETRY_MS)
		if GameState._talks.has(who):
			return "Others used the time: nobody should be held."
		var problem: String = _goes_on_without_hold(screen)
		if problem != "":
			return problem
		if screen._rows.get_child_count() == 0 or screen._stops.is_empty():
			return "The talk should still offer its choices."
		screen.close()
		return "")


func test_the_limit_has_words_for_everybody() -> String:
	for id: String in ["bram", "kestrel", "lin"]:
		var problem: String = await _with_screen(id, func(holder: Node, _pose: Dictionary) -> String:
			var screen: ConversationUI = _open(holder, id)
			if screen == null or GameState._talks.is_empty():
				return "No hold on %s." % id
			if id == "bram":
				screen._reply = "A good day."
				screen._turn(ConversationUI.GIFT)
			screen._busy = true
			_screen_ms(screen, GameState.TALK_LIMIT_MS)
			if screen._left_dome or not GameState._talks.is_empty():
				return "The limit frees %s at once, but an answer on its way comes first." % id
			screen._busy = false
			screen._process(0.01)
			if not _said_goodbye(screen):
				return "%s: %s" % [id, _words(screen)]
			if _words(screen).contains(ConversationUI.GIFT_KEPT_LINE) != (id == "bram") or screen._picking_gift:
				return "Only an open gift list needs a word about the gift (%s)." % id
			return "")
		if problem != "":
			return problem
	return ""


func test_only_a_refused_gift_gets_reassurance_after_a_press() -> String:
	for answers: Array in [["Too far away."], [null], [null, "You have already given a gift today."], [null, ""], [""]]:
		var problem: String = await _with_screen("bram", func(holder: Node, _pose: Dictionary) -> String:
			GameState.npc_bonds.clear()
			GameState.harvest_bin.assign([{"crop_id": "biscuit_reed", "in_spec": true}])
			var gifts: Array = []
			FarmCommands.guest = true
			FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
				if action == &"npc_gift":
					gifts.append(args)
					return answers[gifts.size() - 1]
				if action == &"npc_conversation":
					return true
				return ""
			var screen: ConversationUI = _open(holder, "bram")
			if screen == null:
				return "Bram did not open."
			screen._turn(ConversationUI.GIFT)
			screen._refresh()
			if screen._choices.is_empty() or screen._choices[0].disabled:
				return "The gift was not available."
			for i: int in answers.size():
				screen._choices[0].pressed.emit()
				if gifts.size() != i + 1 or gifts.back() != ["bram", "biscuit_reed"] or screen._picking_gift != (answers[i] != ""):
					return "Only a successful gift should close the picker."
			_screen_ms(screen, GameState.TALK_LIMIT_MS)
			if not _said_goodbye(screen) or _words(screen).contains(ConversationUI.GIFT_KEPT_LINE) != (answers == ["Too far away."]):
				return "Wrong goodbye after gift answers %s: %s" % [answers, _words(screen)]
			return "")
		if problem != "":
			return problem
	return ""


func test_lin_still_walks_out_on_a_lost_talk() -> String:
	return await _with_screen("lin", func(holder: Node, _pose: Dictionary) -> String:
		var screen: ConversationUI = _open(holder, "lin")
		GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 11.0)
		GameState.tick_npc_rounds(5.0)
		if GameState.npc_pose("lin").zone != ZonePresence.DOME:
			return "Lin should stay for the talk."
		GameState._talks.clear()
		for second: int in 120:
			GameState.tick_npc_rounds(1.0)
			if GameState.npc_pose("lin").zone != ZonePresence.DOME:
				break
		if GameState.npc_pose("lin").zone != ZonePresence.DOME:
			screen._process(0.01)
			if screen._left_dome and _words(screen).contains(screen.leaving_line()) and not _words(screen).contains(ConversationUI.TIME_UP_LINE):
				return ""
			return "Lin left without her own words: %s" % _words(screen)
		return "The new hour never moved Lin.")

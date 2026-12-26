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
func _eyes(node: Node3D) -> Vector3:
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (child as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			var material := mesh.surface_get_material(i) as StandardMaterial3D
			if material == null or material.resource_name != "303447":
				continue
			var vertices: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			var bounds := AABB(vertices[0], Vector3.ZERO)
			for vertex: Vector3 in vertices:
				bounds = bounds.expand(vertex)
			# The eye pair can sit half a voxel off center. The face is normal to its row.
			var eyes: Vector3 = bounds.get_center()
			return Vector3(0, 0, eyes.z).normalized()
	return Vector3.ZERO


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
	const DT: float = 1.0 / 480.0
	for id: String in GameState.animal_group_ids():
		var group: Dictionary = wild._groups[id]
		var entry: Dictionary = group.animals[0]
		var node: Node3D = entry.node
		var face: Vector3 = _eyes(node)
		if face == Vector3.ZERO:
			return "Cannot locate the eyes of %s." % id
		for i: int in 8:
			var direction := Vector2.from_angle(i * TAU / 8)
			node.position = group.spot_pos
			var start: Vector3 = node.position
			entry.target = Vector2(start.x, start.z) + direction
			node.rotation.y = atan2(direction.x, direction.y)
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

extends "res://tests/coop_farm.gd"
## The same WALK stream goes both ways. A room pose is for the picture alone.

const HOST: String = "player_1"
const GUEST: String = "player_2"
const THIRD: String = "player_3"
const TAG: String = WalkersScript.DOME_TAG


func _said(x: float = 0.0, z: float = 0.0) -> Array:
	return [x, 0.0, z, 0.5, 4.0, TAG]


func _here(farm: GameStateScript, who: String) -> void:
	farm.player_places[who] = [ZonePresence.DOME, 0]


func test_each_hears_the_others_within_a_second() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var third: Node = _join()
		if third == null:
			return "No second guest."
		for who: String in [HOST, GUEST, THIRD]:
			_here(farm, who)
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool:
			return guest.commands.state.player_places == farm.player_places and third.commands.state.player_places == farm.player_places):
			return "The visits did not reach both guests."
		var start: int = Time.get_ticks_msec()
		for i: int in _walkers.size():
			_walkers[i].dome_moved(Vector3(i - 1, 0, 1), 0.5, 4.0)
		var arrived: bool = _both(func() -> bool:
			_walkers[0].tick(Time.get_ticks_msec())
			for walkers: Node in _walkers:
				for i: int in 3:
					var who: String = [HOST, GUEST, THIRD][i]
					if who == walkers.farm.local_player_id:
						continue
					var entry: Dictionary = walkers.in_dome.get(who, {})
					if entry.get("pose", []) != _said(i - 1, 1.0).slice(0, 5):
						return false
			return true)
		if not arrived or Time.get_ticks_msec() - start > 1000:
			return "Did not see all three in time: %s, %s, %s." % [_walkers[0].in_dome, _walkers[1].in_dome, _walkers[2].in_dome]
		for walkers: Node in _walkers:
			if not walkers.out.is_empty() or not walkers.in_area.is_empty() or not walkers.in_zone.is_empty():
				return "An indoor pose escaped."
		_walkers[1].dome_left(start + 100)
		if not _both(func() -> bool:
			_walkers[0].tick(Time.get_ticks_msec())
			return not _walkers[0].in_dome.has(GUEST) and not _walkers[2].in_dome.has(GUEST)):
			return "The house still has a figure in the dome."
		third.leave()
		if not _both(func() -> bool: return not _walkers[0].in_dome.has(THIRD)):
			return "A disconnected guest is still here."
		return "")


func test_only_in_the_dome_and_never_after_leaving() -> String:
	return _play(func(farm: GameStateScript, _guest_end: Node) -> String:
		var host: Node = _walkers[0]
		host._on_walked(GUEST, _said(), 1000)
		if host.in_dome.has(GUEST):
			return "A farm walker appeared in the dome."
		_here(farm, GUEST)
		host._on_walked(GUEST, _said(), 1010)
		if not host.in_dome.has(GUEST):
			return "The first pose was lost."
		farm._set_place(GUEST, ZonePresence.FARM, 0)
		if host.in_dome.has(GUEST):
			return "Still here after the airlock."
		host._on_walked(GUEST, _said(), 1020)
		return "" if host.in_dome.is_empty() and host.out.is_empty() else "A late pose brought a guest back.")


func test_refusal_keeps_the_last_pose_and_its_budget() -> String:
	return _play(func(farm: GameStateScript, _guest_end: Node) -> String:
		_here(farm, GUEST)
		var host: Node = _walkers[0]
		host._on_walked(GUEST, _said(), 1000)
		var old: Dictionary = host.in_dome.duplicate(true)
		for bad: Array in [_said(7.5), _said(-7.5), _said(0, -4.5), _said(0, 6.5), _said(NAN),
				[0.0, 1.0, 0.0, 0.0, 0.0, TAG], [0.0, 0.0, 0.0, INF, 0.0, TAG],
				[0.0, 0.0, 0.0, 0.0, 12.0, TAG], [0.0, 0.0, 0.0, 0.0, -1.0, TAG], _said(5.0)]:
			host._on_walked(GUEST, bad, 1010)
			if host.in_dome != old:
				return "Changed the pose or its clock for %s." % [bad]
		host._on_walked(GUEST, _said(5.0), 2000)
		if host.in_dome[GUEST].pose[0] != 5.0:
			return "Even after time to walk there."
		return "")


func test_hiding_in_the_house_wins_no_free_steps() -> String:
	return _play(func(farm: GameStateScript, _guest_end: Node) -> String:
		_here(farm, GUEST)
		var host: Node = _walkers[0]
		var house: Array = [0.0, 0.0, 0.0, 0.0, 0.0, WalkersScript.HOUSE_TAG]
		host._on_walked(GUEST, _said(), 1000)
		host._on_walked(GUEST, house, 1010)
		host._on_walked(GUEST, house, 1020)
		if host.in_dome.has(GUEST):
			return "The house still has a figure in the dome."
		host.tick(1025)
		host._on_walked(GUEST, _said(5.0), 1030)
		if host.in_dome.has(GUEST):
			return "Hiding won a free move across the room."
		host._on_walked(GUEST, _said(), 1040)
		if not host.in_dome.has(GUEST):
			return "Coming back to the same spot was refused."
		host._on_walked(GUEST, house, 1050)
		host._on_walked(GUEST, _said(5.0), 2000)
		if not host.in_dome.has(GUEST):
			return "Even after time to walk there."
		# Leaving the dome is a new start.
		host._on_walked(GUEST, house, 2010)
		farm._set_place(GUEST, ZonePresence.FARM, 0)
		host.tick(2020)
		_here(farm, GUEST)
		host._on_walked(GUEST, _said(-5.0), 2030)
		return "" if host.in_dome.has(GUEST) else "A new visit still counts from the last one.")


func test_room_steps_stay_out_of_the_book_and_off_the_farm() -> String:
	return _play(func(farm: GameStateScript, _guest_end: Node) -> String:
		_here(farm, HOST)
		_here(farm, GUEST)
		var host: Node = _walkers[0]
		var saved: Dictionary = farm.farm_to_dict().duplicate(true)
		var earned: Dictionary = farm._walk_m_left.duplicate()
		for i: int in 40:
			var x: float = float(i % 3)
			host.dome_moved(Vector3(x, 0, 1), 0.5, 4.0)
			host._on_walked(GUEST, _said(x, 1.0), 1000 + i * 500)
		if host.in_dome.size() != 2 or host.is_out(GUEST) or host.is_out(HOST) or not host.riding.is_empty():
			return "The visitors are in the wrong table."
		if earned != farm._walk_m_left or saved != farm.farm_to_dict():
			return "A dome step left a trace in the farm or earned distance."
		farm.farm_loaded.emit()
		return "" if host.in_dome.is_empty() else "A visitor came with the next farm.")


func test_sleep_travel_and_silence() -> String:
	return _play(func(farm: GameStateScript, _guest_end: Node) -> String:
		var host: Node = _walkers[0]
		_here(farm, GUEST)
		for why: String in ["sleep", "travel", "ride", "quiet"]:
			host._on_walked(GUEST, _said(), 1000)
			if not host.in_dome.has(GUEST):
				return "No visit before " + why
			match why:
				"sleep": CoopBeds.in_bed.append(GUEST)
				"travel": farm._in_transit[GUEST] = [ZonePresence.FARM, 0]
				"ride": host.riding[GUEST] = "rover_1"
			host.tick(5000 if why == "quiet" else 1100)
			if why != "quiet":
				host._on_walked(GUEST, _said(), 1200)
			if host.in_dome.has(GUEST):
				return "Still standing during " + why
			CoopBeds.in_bed.erase(GUEST)
			farm._in_transit.erase(GUEST)
			host.riding.erase(GUEST)
		return "")


func test_same_pace_as_the_moon_and_nothing_alone() -> String:
	return _play(func(_farm: GameStateScript, guest: Node) -> String:
		var visitor: Node = _walkers[1]
		_here(guest.commands.state, GUEST)
		visitor.dome_moved(Vector3.ZERO, 0.0, 0.0, 1000)
		for i: int in range(1, WalkersScript.STILL_MS):
			visitor.dome_moved(Vector3.ZERO, 0.0, 0.0, 1000 + i)
		if visitor._sent_at != 1000:
			return "Spoke again while still."
		visitor.dome_moved(Vector3.ZERO, 0.0, 0.0, 2000)
		visitor.dome_moved(Vector3.RIGHT, 0.0, 4.0, 2001)
		if visitor._sent_at != 2000:
			return "Wrong interval between steps."
		visitor.dome_moved(Vector3.RIGHT, 0.0, 4.0, 2050)
		if visitor._sent_at != 2050:
			return "Did not send the step."
		guest.players.erase(HOST)
		visitor.dome_moved(Vector3.ZERO, 0.0, 0.0, 4000)
		visitor.dome_left(5000)
		return "" if visitor._sent_at == 2050 else "Sent while alone.")


# --- The picture ---------------------------------------------------------------------------

const Room := preload("res://tests/test_dome_walk.gd")


func _visit(check: Callable) -> String:
	var room := Room.new()
	var people: Array[String] = CoopSession.players.duplicate()
	var problem: String = await room._in_dome(func() -> String:
		CoopSession.players.assign([HOST, GUEST])
		_here(GameState, GUEST)
		var why: String = await check.call(room)
		CoopWalkers.in_dome.clear()
		CoopWalkers.pet_poses.erase(GUEST)
		CoopWalkers.pet_poses.erase(THIRD)
		CoopPing.drop(GUEST)
		CoopSession.players.assign(people)
		return why)
	return problem


func _put(x: float, z: float) -> void:
	_here(GameState, GUEST)
	CoopWalkers.in_dome[GUEST] = {"pose": _said(x, z).slice(0, 5), "heard": Time.get_ticks_msec()}


func test_a_friend_walks_through_you_and_the_key_still_uses_the_bench() -> String:
	return await _visit(func(room: Room) -> String:
		var walk: DomeWalk = room.walk
		room._stand(2.35, -1.4, Vector2.DOWN)
		await room._frames()
		if not walk.friends.is_empty():
			return "Showed someone before their first step."
		var lens: Transform3D = walk.camera.transform
		var count: int = walk.stations.size()
		_put(2.35, -1.4)
		await room._frames()
		var actor: WalkerModel = walk.friends.get(GUEST)
		if actor == null or not actor.position.is_equal_approx(walk.position) or not actor.is_visible_in_tree():
			return "Could not share a spot."
		if actor._name_tag.words != Cosmetics.name_tag_text(GameState, GUEST) or actor.speed_mps != 4.0:
			return "Wrong name or pace."
		walk._measure()
		if not walk.clear_at(Vector2(2.35, -1.4)) or walk.stations.size() != count:
			return "The visitor became furniture."
		_put(2.35, -0.8)
		walk._show_friends(0.016)
		if actor.position.z <= -1.4 or actor.position.z >= -0.8:
			return "No step between poses."
		await room._frames()
		if not walk.camera.transform.is_equal_approx(lens) or walk.named != room.dome.get_node("%BenchClick"):
			return "The friend took the lens or the bench."
		return "" if walk.use_named() == walk.named else "The key lost the bench.")


func test_leaving_frees_both_the_figure_and_tag() -> String:
	return await _visit(func(room: Room) -> String:
		for why: String in ["airlock", "house", "disconnect", "load"]:
			_put(1.0, 1.0)
			await room._frames()
			var actor: WalkerModel = room.walk.friends.get(GUEST)
			if actor == null:
				return "No figure before " + why
			var tag: NameTag = actor._name_tag
			match why:
				"airlock": GameState.player_places[GUEST] = [ZonePresence.FARM, 0]
				"house": CoopWalkers._on_walked(GUEST, [0.0, 0.0, 0.0, 0.0, 0.0, WalkersScript.HOUSE_TAG])
				"disconnect": CoopWalkers._on_player_left(GUEST)
				"load": GameState.farm_loaded.emit()
			await room._frames()
			await room._tree().process_frame
			if is_instance_valid(actor) or is_instance_valid(tag) or not room.walk.friends.is_empty():
				return "Still in the scene after " + why
		return "")


func test_hatch_and_a_reload_with_input_held() -> String:
	return await _visit(func(room: Room) -> String:
		var wing: HouseWing = room.dome.get_node("HouseWing")
		_put(0.0, 1.0)
		await room._frames()
		if not CoopWalkers.in_dome.has(HOST):
			return "No host in the dome."
		wing.view_floor(0)
		await room._frames()
		var away: bool = not CoopWalkers.in_dome.has(HOST) and not room.walk.friends[GUEST].is_visible_in_tree()
		wing.restore_camera()
		await room._frames()
		if not away or not CoopWalkers.in_dome.has(HOST) or not room.walk.friends[GUEST].is_visible_in_tree():
			return "The picture did not follow the hatch."
		room._stand(2.35, -1.4, Vector2.DOWN)
		RoverController.input_blocked = true
		GameState.farm_loaded.emit()
		await room._frames()
		if not room.walk.friends.is_empty() or not room.walk.position.is_equal_approx(DomeWalk.ARRIVAL):
			return "An old position survived a blocked reload."
		return "" if RoverController.input_blocked else "The reload took input from the panel.")


func _figures(room: Room, who: String) -> Array[WalkerModel]:
	var seen: Array[WalkerModel] = []
	for node: Node in room.dome.find_children("*", "WalkerModel", true, false):
		var actor := node as WalkerModel
		if actor._carrier == who and actor.is_visible_in_tree() and not actor.is_queued_for_deletion():
			seen.append(actor)
	return seen


func test_a_visitor_without_a_step_still_gets_one_figure_and_the_scene() -> String:
	return await _visit(func(room: Room) -> String:
		CoopSession.players.append(THIRD)
		_here(GameState, THIRD)
		_put(0.0, 1.0)
		CoopWalkers.pet_pose(GUEST, "cobalt_sentinel", "home")
		CoopWalkers.pet_pose(THIRD, "cobalt_sentinel", "wait")
		await room._frames()
		var lead: Array[WalkerModel] = _figures(room, THIRD)
		if lead.size() != 1 or not room.dome._showing_pet or CoopWalkers.in_dome.has(THIRD):
			return "The lead visitor in the house: %d figures, scene %s." % [lead.size(), room.dome._showing_pet]
		var seat: Vector3 = lead[0].position
		if seat.distance_to(room.dome._sentinel_tank.position) > 1.5:
			return "The lead visitor is not at the tank but at %s." % seat
		var at: Vector3 = room.walk.friends[GUEST].position
		if at.distance_to(seat) < 1.0 or not room.walk.clear_at(Vector2(at.x, at.z)):
			return "The second visitor sat in a tank or in the first."
		# The first step comes in the middle of the visit: still the same one, on the same spot.
		CoopWalkers.in_dome[THIRD] = {"pose": _said(1.0, 1.0).slice(0, 5), "heard": Time.get_ticks_msec()}
		for i: int in 3:
			await room._tree().process_frame
			if _figures(room, THIRD) != lead or lead[0].position != seat:
				return "The first step made another figure or moved this one."
		CoopWalkers.in_dome.erase(THIRD)
		CoopWalkers.pet_pose(THIRD, "cobalt_sentinel", "")
		await room._frames()
		if not _figures(room, THIRD).is_empty() or room.walk.friends.has(THIRD):
			return "Someone in the house stayed in the room after the visit."
		CoopWalkers.pet_pose(GUEST, "cobalt_sentinel", "")
		return "")


func test_you_see_one_of_yourself_while_petting() -> String:
	return await _visit(func(room: Room) -> String:
		var walk: DomeWalk = room.walk
		if _figures(room, HOST) != [walk.model]:
			return "Not one of you before."
		for species: String in ["cobalt_sentinel", ""]:
			CoopWalkers.pet_pose(HOST, "cobalt_sentinel", "wait" if species != "" else "")
			for i: int in 4:
				await room._tree().process_frame
				var seen: Array[WalkerModel] = _figures(room, HOST)
				if seen.size() != 1 or (seen[0] == walk.model) != (species == ""):
					return "Frame %d %s: %d of you." % [i, "while petting" if species != "" else "afterwards", seen.size()]
		return "" if room.dome._pet_visitors.is_empty() else "The seated one was kept.")


## The game has no change of host in a running farm: a lost host ends the session, and the next
## host is joined anew. So these are the two moments at which everyone must be gone.
func test_a_lost_host_takes_figures_and_tags_along() -> String:
	return await _visit(func(room: Room) -> String:
		for why: String in ["lost", "next host"]:
			CoopSession.players.assign([HOST, GUEST, THIRD])
			_here(GameState, THIRD)
			_put(1.0, 1.0)
			CoopWalkers.pet_pose(THIRD, "cobalt_sentinel", "wait")  # no step, only the visit
			await room._frames()
			var gone: Array[Node] = []
			for who: String in [GUEST, THIRD]:
				if not room.walk.friends.has(who):
					return "No %s before: %s" % [who, why]
				gone.append(room.walk.friends[who])
				gone.append(room.walk.friends[who]._name_tag)
			if why == "lost":
				CoopSession._close()
			else:
				CoopWalkers.forget()  # what `joined` calls, see the next test
			await room._frames()
			await room._tree().process_frame
			for node: Variant in gone:
				if is_instance_valid(node):
					return "Still in the scene: " + why
			if not room.walk.friends.is_empty() or room.dome._showing_pet \
					or CoopWalkers.in_dome.has(GUEST) or CoopWalkers.in_dome.has(THIRD):
				return "Still known: " + why
			if _figures(room, HOST) != [room.walk.model]:
				return "You are gone too: " + why
		return "")


func test_the_next_host_starts_with_an_empty_dome() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var visitor: Node = _walkers[1]
		var theirs: GameStateScript = guest.commands.state
		_here(farm, HOST)
		_here(farm, GUEST)
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return theirs.player_places == farm.player_places):
			return "The visits did not arrive."
		var seen: Callable = func() -> bool:
			_walkers[0].dome_moved(Vector3(1, 0, 1), 0.5, 4.0)
			_walkers[0].tick(Time.get_ticks_msec())
			return visitor.in_dome.has(HOST)
		if not _both(seen):
			return "The guest never saw the host."
		_host_end.leave()
		if not _both(func() -> bool: return _got(guest, "lost")):
			return "The guest did not notice."
		visitor.tick(Time.get_ticks_msec())
		if not visitor.in_dome.is_empty():
			return "The lost host still stands in the dome."
		_stopped.clear()  # the loss was meant
		visitor.in_dome[HOST] = {"pose": _said().slice(0, 5), "heard": Time.get_ticks_msec()}
		guest.joined.emit(GUEST)
		return "" if visitor.in_dome.is_empty() else "Someone from the last farm waits at the next host.")


func test_one_figure_for_a_pet_and_a_short_step_back() -> String:
	return await _visit(func(room: Room) -> String:
		var walk: DomeWalk = room.walk
		_put(2.35, -1.4)
		await room._frames()
		var actor: WalkerModel = walk.friends[GUEST]
		CoopWalkers.pet_pose(GUEST, "cobalt_sentinel", "wait")
		await room._frames()
		var at: Vector3 = actor.position
		var count: int = 0
		for node: Node in room.dome.find_children("*", "WalkerModel", true, false):
			if (node as WalkerModel)._carrier == GUEST:
				count += 1
		if count != 1 or not room.dome._showing_pet or at.distance_to(walk.position) < 1.0:
			return "At the tank: %d figures at %s." % [count, at]
		if not walk.clear_at(Vector2(at.x, at.z)):
			return "The visitor sat inside furniture at %s." % at
		CoopWalkers.pet_pose(GUEST, "cobalt_sentinel", "")
		walk._show_friends(0.15)
		if actor.position == at or actor.position.distance_to(at) > Walker.RADIUS_M + 0.001:
			return "Jumped after petting."
		for i: int in 60:
			walk._show_friends(1.0 / 60.0)
		if actor.position.distance_to(Vector3(2.35, 0, -1.4)) > 0.02:
			return "Never returned to the walk."
		walk.closeup._away = true
		walk._process(0.016)
		var hidden: bool = not actor.is_visible_in_tree() and not walk.model.visible
		walk.closeup._away = false
		return "" if hidden else "A walker in a close-up.")


func test_a_station_wins_room_and_a_wave_follows_its_owner() -> String:
	return await _visit(func(room: Room) -> String:
		var walk: DomeWalk = room.walk
		room._stand(0.0, -2.75, Vector2.UP)
		var now: int = Time.get_ticks_msec()
		CoopPing._keep(GUEST, [CoopPing.WAVE, ZonePresence.DOME, 0, 0.0, 0.0], now)
		walk.waves.show_marks(now, true)
		var hand: Node3D = walk.waves._shown[GUEST]
		if not hand.global_position.is_equal_approx(Vector3(GameState.DOME_LISTENER.x, PingMarkers.HEAD_M, GameState.DOME_LISTENER.y)):
			return "A wave before the first step missed the listener."
		_put(1.0, 0.0)
		await room._frames()
		var actor: WalkerModel = walk.friends[GUEST]
		var tag: NameTag = actor._name_tag
		if not walk.sign.visible or not tag.visible:
			return "The airlock and a distant tag should both show."
		tag.global_position = walk.sign.global_position
		walk.clear_station_name(room.dome._verb_prompt)
		if tag.visible or not walk.sign.visible:
			return "The tag covered the airlock."
		tag.position = Vector3.UP * 2.2
		walk.clear_station_name(room.dome._verb_prompt)
		if not tag.visible:
			return "Lost the name after walking away."
		walk.waves.show_marks(now, true)
		if not hand.global_position.is_equal_approx(actor.global_position + Vector3.UP * PingMarkers.HEAD_M):
			return "A wave missed its owner."
		return "")

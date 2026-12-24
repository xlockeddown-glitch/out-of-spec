extends RefCounted
## Slice 516b. Use the same real room, books and network as the beds and paper.
## Fixed test dates, hours and tolerances are [PLACEHOLDER].

const Rooms = preload("res://tests/test_burrow_sounds.gd")
const Homes = preload("res://tests/test_burrow_homes.gd")
const Book = preload("res://tests/test_burrow_book.gd")
const Soil = preload("res://tests/test_burrow_soil.gd")
const Wire = preload("res://tests/test_burrow_coop.gd")
const HOST = GameState.HOST_PLAYER_ID


func _clock(day: int, hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)


func _signed() -> Dictionary:
	var book: Dictionary = Book.new()._book()
	book["signed"] = 4
	return book


func test_visit_hours_and_stages() -> String:
	return Homes.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		for stage: String in BurrowCase.ORDER:
			farm.burrow_end_state = Soil.new()._book(stage)
			var chair: String = ""
			if stage in ["probes", "beds", "settled"]:
				chair = "porch"
			elif stage in ["walkout", "counted"]:
				chair = "chair1"
			for dates: Array in [[0, 0], [4, 0], [4, 5]]:
				farm.burrow_end_state["signed"] = dates[0]
				farm.burrow_end_state["last"] = dates[1]
				for day: int in [10, 11, 12]:
					for minute: int in [1079, 1080, 1259, 1260]:
						_clock(day, minute / 60.0)
						var expect: String = ""
						if minute in [1080, 1259] and (day == 12 or dates == [4, 0]):
							expect = "chair2" if dates[0] else chair
						if BurrowVisits.lin(farm) != expect:
							return "Day %d minute %d %s %s expected %s." % [day, minute, stage, dates, expect]
		return "")


func test_one_lin_and_the_guide() -> String:
	return Rooms.new()._in_the_house("met", func(scene: WalkAreaScene, _sounds: BurrowSounds) -> String:
		GameState.npc_rounds.clear()
		var view := NpcView.make(NpcRounds.FARM)
		scene.add_child(view)
		_clock(21, 19.0)
		view.sync(0.0)
		if "lin" not in view.shown_ids():
			return "Expected her farm stop before the probes."
		GameState.burrow_end_state = Soil.new()._book("probes")
		scene.visit.refresh()
		view.sync(0.0)
		if not GameState.npc_present("lin") or GameState.npc_pose("lin") != {} or "lin" in view.shown_ids():
			return "The farm still has Dr. Lin on a visit."
		if not is_instance_valid(scene.visit.figure) or not HonestyTin.away({}):
			return "Missing visitor or empty pose mishandled."
		var where: Dictionary = QuestGuide.where_is("lin")
		GameState.player_places[HOST] = [ZonePresence.DOME, 0]
		if where.get("at") != BurrowCase.HATCH_AT or GameState.beside_in_dome("lin"):
			return "Her guide should point to the door, and the dome should be empty."
		_clock(21, 21.0)
		scene.visit.refresh()
		var dome := NpcView.make(NpcRounds.DOME)
		scene.add_child(dome)
		dome.sync(0.0)
		if is_instance_valid(scene.visit.figure) or GameState.npc_pose("lin").is_empty() or "lin" not in dome.shown_ids():
			return "At nine she should be back on her round."
		return "")


func test_lin_quest_checks_at_seven() -> String:
	return Homes.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		_clock(12, 19.0)
		walkers.in_area.clear()
		if BurrowVisits.lin(farm) != "porch" or farm.npc_reach_problem("lin", HOST) != "" or farm.talk_to_npc("lin", HOST) != "":
			return "Her ordinary phone conversation must work."
		farm.harvest_bin.append({ "crop_id": "dust_turnip" })
		if farm.npc_gift("lin", "dust_turnip", HOST) != "" or not NpcMoods.gifted_today(farm, "lin", HOST):
			return "Her gift and mood record should still work."
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		farm.hygro_state.opened = true
		if not farm.hygro_clue("lin", HOST).ok or not farm.hygro_state.lin:
			return "She must give the hygrometer clue."
		farm.hygro_state.filed = 12
		farm.owned_standards["gravimetric_kit"] = 1
		farm.cal_log.append({ "traceable": true, "instrument_id": "soil_probe", "performed_by": HOST })
		farm.crops_sold_in_spec = { "dust_turnip": 1, "biscuit_reed": 3 }
		# DataManager includes the quests from her character file here too.
		var checked: int = 0
		for quest: Dictionary in QuestEngine.quests():
			if quest.get("giver", "") != "lin":
				continue
			for step: Dictionary in quest["steps"]:
				var need: int = QuestEngine.step_need(step)
				if step["check"] == "counter":
					farm.action_counts.get_or_add(HOST, {})[step["counter"]] = { "count": need, "xp": 0 }
				var owner: String = HOST if quest.get("scope", "player") == "player" else ""
				if QuestEngine.step_count(farm, step, {}, farm.players_present(), owner) < need:
					return "Held up at %s/%s." % [quest.id, step.id]
				checked += 1
		return "" if checked >= 21 else "Only %d checks exercised." % checked)


func test_old_book_and_bad_days() -> String:
	return Homes.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		_clock(44, 19.0)
		var old: Dictionary = _signed()
		old.erase("last")
		var save: Dictionary = farm.farm_to_dict()
		save["burrow_end_state"] = old
		var why: String = farm.farm_from_dict(save)
		if why != "" or farm.burrow_end_state != _signed() or BurrowVisits.lin(farm) != "chair2":
			return "An agreement forty days old should bring her tonight. " + why
		for value: Variant in [true, "4", 4.0, null, 3, -1, BurrowCase.MAX_DAY + 1]:
			var bad: Dictionary = _signed()
			bad["last"] = value
			if BurrowCase.problem(bad) == "":
				return "Bad last day accepted %s." % [value]
		var partial: Dictionary = _signed()
		partial.erase("sign")
		if BurrowCase.problem(partial) == "":
			return "An incomplete book loaded."
		var early: Dictionary = Book.new()._book()
		early["last"] = 5
		if BurrowCase.problem(early) == "":
			return "An unsigned book has a last day."
		farm.burrow_end_state["last"] = 50
		BurrowCase.mend(farm)
		return "" if farm.burrow_end_state["last"] == 44 else "The clock did not mend last.")


func _stand(scene: WalkAreaScene, station: String) -> void:
	scene.walker.position = scene.area.cell_to_world(BurrowEnd.CELLS[station])
	CoopWalkers.area_moved(BurrowEnd.ID, scene.walker.position, 0.0, 0.0)


func test_chairs_porch_and_keys() -> String:
	return Rooms.new()._in_the_house("probes", func(scene: WalkAreaScene, _sounds: BurrowSounds) -> String:
		_clock(21, 19.0)
		var visit: BurrowEndVisit = scene.visit
		var reachable: Dictionary = scene.state.reachable(scene.area.spawn_cell)
		for chair: String in ["chair1", "chair2"]:
			if not reachable.has(BurrowVisits.PLACES[chair] + Vector2i.UP):
				return "Cannot walk up to " + chair
		for place: String in ["porch", "chair1", "chair2"]:
			if place == "chair1":
				GameState.burrow_end_state = Book.new()._book()
			if place == "chair2":
				GameState.burrow_end_state = _signed()
			visit.refresh()
			var lin: NpcFigure = visit.figure
			if lin == null or lin.name != &"Lin" or not lin.find_children("*", "CollisionObject3D", true, false).is_empty():
				return "Expected a single non-solid Lin."
			if place == "porch":
				if lin.position.y != 0.0 or lin.position.distance_to(scene.area.cell_to_world(scene.area.hatch_cell)) < 3.0:
					return "She is off the floor or in the doorway."
			else:
				var seat := visit._room.get_node("Chair1" if place == "chair1" else "Chair2") as Node3D
				if lin._poses.pose != FigurePoses.SIT or lin.position.distance_to(seat.position) > 0.35 or -lin.basis.z.x >= 0.0:
					return "She should sit facing the bays in " + place
				var bottom: float = INF
				for mesh: MeshInstance3D in lin._legs[0].find_children("*", "MeshInstance3D", true, false):
					bottom = minf(bottom, (mesh.global_transform * mesh.get_aabb()).position.y)
				if absf(bottom - float(BurrowEndVisit.SEATS[place])) > 0.025:
					return "Her seat misses the cushion at %s." % bottom
			for station: String in BurrowEnd.CELLS:
				_stand(scene, station)
				if not reachable.has(BurrowEnd.CELLS[station]) or scene.nearest_target().get("hint") != BurrowEndRoom.hint(station):
					return "Lost the key at " + station
				if lin.position.distance_to(scene.walker.position) < 1.4:
					return "Lin hides " + station
		if not scene.area.is_solid(BurrowEndKeeper.CELL):
			return "Walkers can still stand in Taddy."
		return "")


func test_taddy_counts_walkers_and_the_box_gives_nothing() -> String:
	return Rooms.new()._in_the_house("probes", func(scene: WalkAreaScene, _sounds: BurrowSounds) -> String:
		CoopWalkers.in_area.clear()
		for i: int in 4:
			Homes.new()._stand(CoopWalkers, "player_%d" % (i + 1), "taddy")
			var expected: String = "TADDY: %s of you. %s legs. Hardly a crowd." % [["One", "Two", "Three", "Four"][i], ["Two", "Four", "Six", "Eight"][i]]
			if BurrowVisits.taddy(GameState) != expected:
				return "Wanted " + expected
		GameState.robots["bot"] = {}
		Homes.new()._stand(CoopWalkers, "bot", "taddy")
		var counted: bool = BurrowVisits.taddy(GameState).contains("legs")
		GameState.robots.erase("bot")
		CoopWalkers.in_area.clear()
		_stand(scene, "sign")
		_clock(21, 19.0)
		GameState.burrow_end_state["sign"] = 21
		var before: Dictionary = GameState.farm_to_dict().duplicate(true)
		for text: String in [BurrowVisits.lin_line(GameState), BurrowCase.line("visit/box")]:
			scene.use_nearest()
			if scene._hint.text != BurrowCase.line("says/sign") or not is_instance_valid(scene.visit.box):
				return "The sign must speak first."
			scene._toast_left = 0.0
			scene.visit._process(0.0)
			if scene._hint.text != text:
				return "The next line should be " + text
		if counted or GameState.farm_to_dict() != before:
			return "Counted a machine or gave away turnips."
		GameState.burrow_end_state["sign"] = 0
		scene.visit.refresh()
		return "" if not is_instance_valid(scene.visit.box) else "Box stayed after the sign came down.")


func _camera(scene: WalkAreaScene) -> Array:
	var c: IsoCamera = scene.camera
	return [c.target, c.follow_smoothing, c.ortho_size_m, c.v_offset]


func _effects(still: bool, check: Callable) -> String:
	var config: ConfigFile = GameSettings._config()
	var held: bool = GameSettings.reduced_effects()
	config.set_value(GameSettings.SECTION, GameSettings.KEY_REDUCED_EFFECTS, still)
	var problem: String = check.call()
	config.set_value(GameSettings.SECTION, GameSettings.KEY_REDUCED_EFFECTS, held)
	return problem


func test_camera_back_after_every_stop() -> String:
	return _effects(false, func() -> String:
		return Rooms.new()._in_the_house("met", _tour))


func _tour(scene: WalkAreaScene, sounds: BurrowSounds) -> String:
	var visit: BurrowEndVisit = scene.visit
	scene.camera.follow_smoothing = 3.0
	var before: Array = _camera(scene)
	var heard: Array = []
	sounds.played.connect(func(sound: StringName) -> void: heard.append(sound))
	for how: String in ["end", "walk", "cancel", "page", "leave"]:
		_stand(scene, "chairs")
		scene.use_nearest()
		sounds._process(0.1)
		visit._process(2.0)
		if not visit.touring or _camera(scene) == before or heard.pop_back() != &"chair":
			return "No camera pass or chair sound."
		match how:
			"end":
				visit._process(18.0)
			"walk":
				scene.walker.position.x += 0.3
			"cancel":
				var cancel := InputEventAction.new()
				cancel.action = &"ui_cancel"
				cancel.pressed = true
				visit._unhandled_input(cancel)
			"page":
				scene.keypad_panel.show()
			"leave":
				scene._leaving = true
		visit._process(0.0)
		scene.keypad_panel.hide()
		if visit.touring or _camera(scene) != before:
			return "Camera left changed after " + how
	return ""


func test_loading_walking_in_replay_and_nine_oclock() -> String:
	return Rooms.new()._in_the_house("walkout", func(scene: WalkAreaScene, _sounds: BurrowSounds) -> String:
		_clock(21, 20.9)
		var visit: BurrowEndVisit = scene.visit
		GameState.burrow_end_state = _signed()
		GameState.burrow_end_state["last"] = 6
		GameState.farm_loaded.emit()
		GameState.burrow_end_changed.emit()
		_stand(scene, "chairs")
		visit._process(0.01)
		if is_instance_valid(visit.panel):
			return "A loaded last started the talk."
		var before: Array = _camera(scene)
		var light := visit._room.get_node("StoveLight") as OmniLight3D
		var energy: float = light.light_energy
		scene.use_nearest()
		_clock(21, 21.0)
		visit._process(2.0)
		if not is_instance_valid(visit.panel) or not is_instance_valid(visit.figure) or GameState.npc_pose("lin").is_empty():
			return "A reader lost her at nine or her round stopped."
		if not GameSettings.reduced_effects() and light.light_energy >= energy:
			return "The warm light stayed up."
		visit.panel.free()
		visit._process(0.0)
		if is_instance_valid(visit.figure) or _camera(scene) != before or light.light_energy != energy:
			return "Camera, light or visitor not restored."
		return "")


func test_reduced_effects_hold_still() -> String:
	return _effects(true, func() -> String:
		return Rooms.new()._in_the_house("met", func(scene: WalkAreaScene, _sounds: BurrowSounds) -> String:
			_stand(scene, "chairs")
			for talk: bool in [false, true]:
				if talk:
					GameState.burrow_end_state = _signed()
					GameState.burrow_end_state["last"] = 6
					_clock(21, 19.0)
				scene.use_nearest()
				var camera: Array = _camera(scene)
				var aim: Vector3 = scene.visit._aim.position
				scene.visit._process(5.0)
				if talk:
					scene.visit._rest("door")
				if camera != _camera(scene) or aim != scene.visit._aim.position or not scene.visit._warm.is_empty():
					return "The still view moved."
				if talk:
					scene.visit.panel.free()
				else:
					scene.visit.stop()
			return ""))


func test_the_first_sitting_over_the_wire() -> String:
	var wire := Wire.new()
	return wire._play(func(farm: Node, guest: Node) -> String:
		var other: Node = wire._join()
		var outside: Node = wire._join()
		if other == null or outside == null:
			return "Could not gather four people."
		CoopSession.players.assign(wire._host_end.players)
		_clock(12, 19.0)
		farm.burrow_end_state = Book.new()._book()
		if not wire._refused(wire._ask(guest, &"burrow_last"), "not_inside"):
			return "A friend outside sat down."
		for end: Node in [guest, other]:
			if not wire._enter(end):
				return "The guest could not enter."
			if not wire._refused(wire._ask(end, &"burrow_last"), "too_far_chairs"):
				return "A guest sat down from the porch."
			wire._go(end, "chairs")
		if not wire._refused(wire._ask(guest, &"burrow_last"), "visit/unsigned"):
			return "An unsigned guest sat."
		farm.burrow_end_state = _signed()
		_clock(12, 21.0)
		if not wire._refused(wire._ask(guest, &"burrow_last"), "visit/away"):
			return "A guest sat after nine."
		_clock(12, 19.0)
		farm.robots[wire._id(guest)] = { "frame": "trellis", "name": "TR", "state": "assembling", "done_day": 14, "ordered_by": HOST }
		var refused: bool = wire._refused(wire._ask(guest, &"burrow_last"), "players_only")
		farm.robots.erase(wire._id(guest))
		if not refused or farm.burrow_end_state != _signed():
			return "A robot sat or a refusal changed the book."
		Homes.new()._stand(wire._host_walkers(), HOST, "stove")
		var invited: Array = []
		var called: Array = []
		var writes: Array = []
		for end: Node in [wire._host_end, guest, other, outside]:
			end.commands.state.burrow_invited.connect(func() -> void: invited.append(wire._id(end)))
			end.commands.state.phone_message.connect(func(line: String) -> void:
				if line == BurrowCase.line("visit/phone"):
					called.append(wire._id(end)))
		farm.burrow_end_changed.connect(func() -> void: writes.append(1))
		var before: Dictionary = farm.farm_to_dict().duplicate(true)
		FarmCommands.guest = true
		var a: Array = wire._send(guest, &"burrow_last", [])
		var b: Array = wire._send(other, &"burrow_last", [])
		FarmCommands.guest = false
		if not wire._both(func() -> bool: return not a.is_empty() and not b.is_empty() and called.size() == 1):
			return "No answers or no phone call."
		if a[0].ok == b[0].ok or not (a[0].get("replay", false) or b[0].get("replay", false)) or writes.size() != 1:
			return "Two presses must write once."
		invited.sort()
		if invited != [HOST, wire._id(guest), wire._id(other)] or called != [wire._id(outside)]:
			return "Wrong audience %s, phone %s." % [invited, called]
		before["burrow_end_state"]["last"] = 12
		if farm.farm_to_dict() != before or not wire._sent(farm, guest.commands.state):
			return "Changed more than last, or the guest did not receive it."
		# A reader who was not the sitter is still there when the sitter leaves.
		var reader: Node = other if a[0].ok else guest
		var who: String = wire._id(reader)
		var pose: Array = wire._host_walkers().in_area[who].pose + [BurrowEnd.ID]
		for reading: bool in [true, false]:
			reader.burrow_reading = reading
			reader.walk(pose)
			if not wire._both(func() -> bool: return (who in wire._host_end.burrow_readers) == reading):
				return "The host lost the reader's place in the room."
			wire._host_end.tell_walkers({ who: pose })
			if not wire._both(func() -> bool: return outside.burrow_talk_on == reading and outside.burrow_talk_goes_on() == reading):
				return "A friend missed the reader starting or stopping."
		# Leaving in the middle: nobody waits for a player who is gone.
		reader.burrow_reading = true
		reader.walk(pose)
		if not wire._both(func() -> bool: return who in wire._host_end.burrow_readers):
			return "The host lost the reader."
		wire._host_end.tell_walkers({})
		if not wire._both(func() -> bool: return not outside.burrow_talk_on) or wire._host_end.burrow_talk_goes_on():
			return "The talk goes on for a player who left."
		return "")


## Only yes or no travels: a guest can't send a list as its reading mark, nor the host a list of names.
func test_only_yes_or_no_goes_over_the_wire() -> String:
	var wire := Wire.new()
	return wire._play(func(_farm: Node, guest: Node) -> String:
		var pose: Array = [0.0, 0.0, 0.0, 0.0, 0.0, BurrowEnd.ID]
		var link: Dictionary = wire._host_end._links.values()[0]
		for mark: Variant in [[true], { "a": 1 }, "yes", 1]:
			link["tokens"] = 40.0
			wire._host_end._host_read(wire._host_end._links.keys()[0], var_to_bytes([CoopSession.WALK, pose, mark]), Time.get_ticks_msec(), false)
			if not wire._host_end.burrow_readers.is_empty():
				return "Took %s for a reading mark." % [mark]
		for bad: Array in [[CoopSession.BURROW_SIT, ["player_1"]], [CoopSession.BURROW_SIT, 1], [CoopSession.WALKERS, {}, ["player_1"]]]:
			if guest._guest_read(var_to_bytes(bad)) or guest.burrow_talk_on:
				return "The guest took %s." % [bad]
		return "")


## Whatever ends the scene in the middle, this player gets everything back.
func test_the_talk_ends_cleanly_when_something_else_happens() -> String:
	for how: String in ["load", "leaving", "carried out", "scene gone"]:
		var blocked: bool = RoverController.input_blocked
		var why: String = Rooms.new()._in_the_house("walkout", func(scene: WalkAreaScene, _sounds: BurrowSounds) -> String:
			_clock(21, 20.9)
			GameState.burrow_end_state = _signed()
			GameState.burrow_end_state["last"] = 6
			_stand(scene, "chairs")
			var before: Array = _camera(scene)
			var light := scene.visit._room.get_node("StoveLight") as OmniLight3D
			var energy: float = light.light_energy
			scene.use_nearest()
			scene.visit._process(1.0)
			var panel: BurrowLastUi = scene.visit.panel
			if panel == null or not RoverController.input_blocked:
				return "No talk."
			scene._toast_left = 0.0
			scene._update_hint(0.1)
			scene.visit._process(0.0)
			if scene._hint.text != "":
				return "The room's keys are still on offer: " + scene._hint.text
			match how:
				"scene gone":
					return ""
				"load":
					GameState.farm_loaded.emit()
				"leaving":
					scene._leaving = true
				"carried out":
					CoopWalkers.leave_area(HOST)
			_clock(22, 6.0)
			scene.visit._process(0.1)
			if not panel._closing:
				return "The talk stayed."
			panel.free()
			scene.visit._process(0.0)
			scene._leaving = false
			if _camera(scene) != before or light.light_energy != energy or is_instance_valid(scene.visit.figure):
				return "Camera, light or Dr. Lin not put back."
			return "")
		if why != "":
			return how + ": " + why
		if RoverController.input_blocked != blocked or CoopSession.burrow_reading:
			return how + ": the player cannot move, or still counts as reading."
	return ""


## The player's body and hers, wherever the player walks on the porch and wherever they stood as she came.
func test_nobody_stands_inside_her_on_the_porch() -> String:
	return Rooms.new()._in_the_house("probes", func(scene: WalkAreaScene, _sounds: BurrowSounds) -> String:
		var spot: Vector3 = scene.area.cell_to_world(BurrowVisits.PLACES["porch"])
		for x: int in range(-9, 10):
			for z: int in range(-9, 10):
				var from: Vector3 = spot + Vector3(x, 0, z) * 0.1
				_clock(21, 17.9)
				scene.visit.refresh()
				scene.walker.position = from
				_clock(21, 18.0)
				scene.visit._process(0.01)
				var at: Vector3 = scene.walker.position
				if at.distance_to(spot) < BurrowEndVisit.CLEAR_M - 0.01 or scene.area.is_solid(scene.area.world_to_cell(at)):
					return "From %s to %s." % [from, at]
				if from.distance_to(spot) > BurrowEndVisit.CLEAR_M and at != from:
					return "Moved without need."
		return "")


func test_a_page_waits_only_while_somebody_reads() -> String:
	var was: Array[String] = CoopSession.players.duplicate()
	var readers: Array[String] = CoopSession.burrow_readers.duplicate()
	CoopSession.players.assign([HOST, "player_2"])
	var result: String = Rooms.new()._in_the_house("walkout", func(scene: WalkAreaScene, _sounds: BurrowSounds) -> String:
		_clock(21, 19.0)
		_stand(scene, "bench")
		GameState.burrow_end_state = _signed()
		for waiting: bool in [false, true]:
			scene.keypad_panel.show()
			CoopSession.burrow_readers.assign(["player_2"])
			CoopSession._burrow_notice(true)
			if is_instance_valid(scene.visit.panel):
				return "Opened over another page."
			if not waiting:
				CoopSession.burrow_readers.clear()
			scene.keypad_panel.hide()
			scene.visit._process(0.1)
			if is_instance_valid(scene.visit.panel) != waiting:
				return "Wrong decision when the page closed."
		if BurrowBedUI.open_for(scene, "bench"):
			return "The bench opened over the talk."
		scene.walker.position.x += 2.0
		scene.visit._process(0.1)
		var closed: bool = scene.visit.panel._closing
		scene.visit.panel.free()
		return "" if closed else "A forced move left the talk open.")
	CoopSession.players.assign(was)
	CoopSession.burrow_readers = readers
	return result


func test_late_join_and_entry_are_quiet_even_with_last() -> String:
	var wire := Wire.new()
	return wire._play(func(farm: Node, _guest: Node) -> String:
		_clock(12, 19.0)
		farm.burrow_end_state = _signed()
		farm.burrow_end_state["last"] = 8
		var late: Node = wire._session()
		var sync: Node = wire._watch(late)
		var invited: Array = []
		late.commands.state.burrow_invited.connect(func() -> void: invited.append(true))
		late.join(Wire.LOCAL, wire._host_end.port())
		if not wire._both(func() -> bool: return sync.has_farm()):
			return "The late player did not join."
		CoopSession.players.assign(wire._host_end.players)
		if not wire._enter(late) or late.commands.state.burrow_end_state["last"] != 8 or not invited.is_empty():
			return "Joining or entering replayed the invitation."
		return "" if BurrowVisits.lin(late.commands.state) == "chair2" else "The late guest cannot replay.")


func test_a_guest_replays_locally_even_without_a_camera_or_figure() -> String:
	return Rooms.new()._in_the_house("walkout", func(scene: WalkAreaScene, _sounds: BurrowSounds) -> String:
		_clock(21, 19.0)
		GameState.burrow_end_state = _signed()
		GameState.burrow_end_state["last"] = 9
		_stand(scene, "chairs")
		scene.visit.refresh()
		scene.visit.figure.free()
		var camera: IsoCamera = scene.camera
		scene.camera = null
		FarmCommands.guest = true
		scene.use_nearest()
		var panel: BurrowLastUi = scene.visit.panel
		var ok: bool = is_instance_valid(panel) and not panel._words.text.is_empty()
		if is_instance_valid(panel):
			panel.free()
		FarmCommands.guest = false
		scene.camera = camera
		return "" if ok else "Missing art stopped the guest's replay.")

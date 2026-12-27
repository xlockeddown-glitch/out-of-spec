extends RefCounted
## Slice 372: Bram, Dr. Lin and Kestrel drawn walking their rounds (NpcView) on the farm
## and in the dome, talking to them (NpcTalk), and the farm's E keeping every older use.
## Every global touched is saved first and put back.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const DomeScene: PackedScene = preload("res://scenes/dome_interior.tscn")
const DT: float = 1.0 / 30.0
## The physics layers figures must never be on: the ground, the rovers, the walkers.
const BLOCKING_LAYERS: int = 1 | 2 | 16


## A Wild Animals stand-in with one animal to feed at `at` (group "" does nothing when used).
class AnimalHere:
	extends WildAnimals
	var at: Vector3 = Vector3.ZERO

	func interact_target(_player_pos: Vector3) -> Dictionary:
		return {"kind": "feed", "group_id": "", "at": at, "verb": "Feed"}


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


func _press(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


func _saved() -> Dictionary:
	return {
		"held": SaveGame.snapshot(), "days": GameClock.elapsed_days, "rounds": GameState.npc_rounds.duplicate(true),
		"moods": GameState.npc_moods.duplicate(true), "lent": GameState.rover_lent, "lent_from": GameState.rover_lent_from, "places": GameState.player_places.duplicate(true),
		"talked": GameState._talked_on.duplicate(true), "guest": FarmCommands.guest, "local": GameState.local_player_id,
		"tractor_job": GameState.tractor_job, "out": CoopWalkers.out.duplicate(true), "riding": CoopWalkers.riding.duplicate(true),
		"in_area": CoopWalkers.in_area.duplicate(true), "device": Controls.last_device, "pad": Controls.pad_present_override,
	}


func _put_back(saved: Dictionary) -> void:
	_shut_conversations()
	SaveGame.restore(saved["held"])
	GameState.npc_moods = saved["moods"]
	GameState.rover_lent = saved["lent"]
	GameState.rover_lent_from = saved["lent_from"]
	GameState.player_places = saved["places"]
	GameClock.elapsed_days = saved["days"]
	GameState.npc_rounds = saved["rounds"]
	GameState._talked_on = saved["talked"]
	FarmCommands.guest = saved["guest"]
	GameState.local_player_id = saved["local"]
	GameState.tractor_job = saved["tractor_job"]
	CoopWalkers.out = saved["out"]
	CoopWalkers.riding = saved["riding"]
	CoopWalkers.in_area = saved["in_area"]
	Controls.last_device = saved["device"]
	Controls.pad_present_override = saved["pad"]
	Clickable.hovered = null


func _flare_day() -> int:
	return int(DataManager.get_number(&"sensor_drift_config", "flares/first_day", 0.0))


## A day with no flare, at `hour`, every figure at the hour's stop.
func _quiet_hour(hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(_flare_day() + 1, hour)
	GameState.npc_rounds.clear()
	GameState._talked_on.clear()


## The first flare night, at `hour` (Kestrel comes at 20:00).
func _flare_hour(hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(_flare_day(), hour)
	GameState.npc_rounds.clear()
	GameState._talked_on.clear()


func _view(zone: String) -> NpcView:
	var view: NpcView = NpcView.make(zone)
	_tree().root.add_child(view)
	view.sync(0.0)
	return view


func _drop(node: Node) -> void:
	if node.is_inside_tree():
		node.get_parent().remove_child(node)
	node.free()


## "" or how the figure for `id` is not drawn at the host's pose.
func _at_pose(view: NpcView, id: String) -> String:
	var pose: Dictionary = GameState.npc_pose(id)
	var shown: NpcFigure = view.figure(id)
	if pose.is_empty() or shown == null or not shown.visible:
		return "%s should show in the %s at %s." % [id, view.zone, pose]
	var at: Vector2 = pose["at"]
	var y: float = Terrain.height(at, GameState.dug) if view.zone == NpcRounds.FARM else 0.0
	if shown.global_position.distance_to(Vector3(at.x, y, at.y)) > 0.01:
		return "%s should stand at %s, got %s." % [id, Vector3(at.x, y, at.y), shown.global_position]
	return ""


# --- Where the figures are ------------------------------------------------------------

# A new day or a load can put a round a few metres back; a sleep emits no clock_ran.
func test_a_round_put_back_is_drawn_there_on_host_and_guest() -> String:
	var saved: Dictionary = _saved()
	var problem: String = ""
	for guest: bool in [false, true]:
		FarmCommands.guest = guest
		_quiet_hour(9.0)
		var length: float = NpcRounds.route_length("bram")
		var home: float = NpcRounds.target_distance("bram", 6.0)
		var day: int = GameClock.get_day_index()
		GameState.npc_rounds["bram"] = {"s": fposmod(home + 5.0, length), "side": 0.0, "held": 0.0, "yaw": 0.0, "day": day}
		var view: NpcView = _view(NpcRounds.FARM)
		view.set_process(false)
		view.sync(DT)
		GameState.npc_rounds["bram"] = {"s": home, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": day}
		view.sync(DT)
		var shown: float = view.shown_distance("bram")
		if problem == "" and absf(shown - home) > 0.01:
			problem = "Bram put back to %s should be drawn there (guest %s), got %s." % [home, guest, shown]
		_drop(view)
	_put_back(saved)
	return problem


# A wall goes up on Bram's way while a guest's screen still trails the host: the old path
# is gone, so he is drawn on the new one at once and not eased through the wall.
func test_a_new_detour_is_shown_at_once_on_a_guest() -> String:
	var saved: Dictionary = _saved()
	_quiet_hour(10.2)
	FarmCommands.guest = true
	var day: int = GameClock.get_day_index()
	var points: Array[Dictionary] = NpcRounds.route_points("bram")
	var s: float = float(points[0]["s"]) + 1.0
	GameState.npc_rounds["bram"] = {"s": s, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": day}
	var view: NpcView = _view(NpcRounds.FARM)
	view.set_process(false)
	view.sync(DT)
	# The host's next word: further on, and beside the line.
	GameState.npc_rounds["bram"] = {"s": s + 1.5, "side": 2.0, "held": 0.0, "yaw": 0.0, "day": day}
	view.sync(DT)
	var problem: String = ""
	if view.shown_distance("bram") > s + 1.0 or float(view._shown["bram"]["side"]) > 1.0:
		problem = "Setup: the guest's Bram should still trail the host."
	var revision: int = GameState.npc_detour_revision()
	var middle: Vector2 = (points[1]["at"] as Vector2).lerp(points[2]["at"], 0.5)
	GameState.stone_pieces[Terrain.cell_at(middle)] = StonePieces.WALL
	GameState.stone_changed.emit()
	view.sync(DT)
	if problem == "" and GameState.npc_detour_revision() == revision:
		problem = "Setup: the wall must make a new detour."
	if problem == "" and (absf(view.shown_distance("bram") - s - 1.5) > 0.1 or absf(float(view._shown["bram"]["side"]) - 2.0) > 0.01):
		problem = "Bram must be where the host has him, got %s and %s." % [view.shown_distance("bram") - s, view._shown["bram"]["side"]]
	_drop(view)
	_put_back(saved)
	return problem


## True when the figure is drawn in (or too near for its body to) something built.
func _in_a_wall(view: NpcView, id: String) -> bool:
	var at: Vector3 = view.figure(id).position
	for rect: Rect2 in NpcDetours.built_rects(GameState.structures, GameState.stone_pieces):
		if rect.grow(NpcDetours.BODY_M - 0.01).has_point(Vector2(at.x, at.z)):
			return true
	return false


## A wall goes up where the host last had him stepped aside: the guest draws him clear of it.
func test_a_guest_never_draws_a_side_step_in_a_new_wall() -> String:
	var saved: Dictionary = _saved()
	_quiet_hour(10.2)
	FarmCommands.guest = true
	var points: Array[Dictionary] = NpcRounds.route_points("bram")
	var s: float = float(points[0]["s"]) + 4.0
	GameState.npc_rounds["bram"] = {"s": s, "side": 2.5, "held": 0.0, "yaw": 0.0, "day": GameClock.get_day_index()}
	var view: NpcView = _view(NpcRounds.FARM)
	view.set_process(false)
	view.sync(DT)
	var at: Vector3 = view.figure("bram").position
	GameState.stone_pieces[Terrain.cell_at(Vector2(at.x, at.z))] = StonePieces.WALL
	GameState.stone_changed.emit()
	var problem: String = "" if _in_a_wall(view, "bram") else "Setup: the wall must be where he stood."
	for i: int in 10:
		view.sync(DT)
		if problem == "" and _in_a_wall(view, "bram"):
			problem = "Bram is drawn in the new wall at %s." % view.figure("bram").position
	_drop(view)
	_put_back(saved)
	return problem


## The host's word comes once a second, now and then an old one: running on between them,
## the guest's figure still never steps aside into a wall.
func test_a_guest_running_on_beside_walls_stays_out_of_them() -> String:
	var saved: Dictionary = _saved()
	_quiet_hour(10.2)
	FarmCommands.guest = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var day: int = GameClock.get_day_index()
	var hour: float = GameClock.get_hour()
	var length: float = NpcRounds.route_length("bram")
	var problem: String = ""
	var aside: int = 0
	for trial: int in 12:
		GameState.stone_pieces.clear()
		var rovers: Array[Vector2] = []
		for i: int in 14:
			var spot: Dictionary = NpcRounds.point_at("bram", rng.randf() * length)
			var by := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
			if i % 2 == 0:
				GameState.stone_pieces[Terrain.cell_at(spot["at"] + by)] = StonePieces.WALL
			else:
				rovers.append(spot["at"] + by)
		GameState.stone_changed.emit()
		var detour: Dictionary = GameState.npc_detour("bram")
		var goal: float = NpcRounds.target_distance("bram", hour)
		var state: Dictionary = {"s": fposmod(goal + 1.0, length), "side": 0.0, "held": 0.0, "yaw": 0.0, "day": day}
		var heard: Dictionary = state
		GameState.npc_rounds["bram"] = state
		var view: NpcView = _view(NpcRounds.FARM)
		view.set_process(false)
		for tick: int in 900:
			state = NpcRounds.step(state, "bram", hour, day, 0.1, rovers, [], detour)
			if tick % 10 == 0:
				GameState.npc_rounds["bram"] = heard if tick % 70 == 0 else state
				heard = state
			view.sync(0.1)
			aside += 1 if absf(float(view._shown["bram"]["side"])) > 0.5 else 0
			if problem == "" and _in_a_wall(view, "bram"):
				problem = "Trial %d: Bram is drawn in a wall at %s." % [trial, view.figure("bram").position]
		_drop(view)
	if problem == "" and aside < 100:
		problem = "Setup: he should step aside for the rovers, did %d times." % aside
	_put_back(saved)
	return problem


func test_figures_appear_in_their_zone_at_the_pose() -> String:
	var saved: Dictionary = _saved()
	FarmCommands.guest = false
	_quiet_hour(7.0)  # Bram at the bay, Dr. Lin at her dome bench.
	var farm: NpcView = _view(NpcRounds.FARM)
	var dome: NpcView = _view(NpcRounds.DOME)
	var problem: String = _at_pose(farm, "bram")
	if problem == "":
		problem = _at_pose(dome, "lin")
	if problem == "" and (farm.shown_ids() != ["bram"] or dome.shown_ids() != ["lin"]):
		problem = "At 07:00 the farm should show only Bram and the dome only Dr. Lin, got %s and %s." % [farm.shown_ids(), dome.shown_ids()]
	if problem == "":
		# Standing at a stop: facing the stored yaw (the figure's front is -Z).
		var want: float = wrapf(float(GameState.npc_pose("bram")["yaw"]) + PI, -PI, PI)
		if absf(angle_difference(farm.figure("bram").rotation.y, want)) > 0.01:
			problem = "Stopped Bram should face his stored yaw."
		elif farm.figure("bram").speed_mps != 0.0 or farm.figure("bram").mood() != NpcTalk.mood_of("bram"):
			problem = "Stopped Bram should stand still with NpcTalk's mood."
	if problem == "":
		_quiet_hour(11.0)  # Dr. Lin on the farm now.
		farm.sync(DT)
		dome.sync(DT)
		problem = _at_pose(farm, "lin")
		if problem == "" and dome.shown_ids() != []:
			problem = "With Dr. Lin out on the farm the dome should be empty, got %s." % [dome.shown_ids()]
	_drop(farm)
	_drop(dome)
	_put_back(saved)
	return problem


func test_only_one_bram_shows_on_the_farm() -> String:
	var saved: Dictionary = _saved()
	var made: Array = await _open_farm(7.0)
	var farm: Node = made[0]
	var bay: Node = farm.find_child("BramBay", true, false)
	var problem: String = ""
	var model: ModelSlot = bay.get_node(^"Visual") as ModelSlot
	var standing: Node3D = model.find_child("bram", true, false) as Node3D if model.has_model() else null
	if model.has_model() and (standing == null or standing.visible):
		problem = "The bay model's own Bram should be hidden, got %s." % standing
	for stand_in: String in ["BramBody", "BramHead"]:
		if problem == "" and (model.get_node(stand_in) as Node3D).visible:
			problem = "The greybox %s should stay hidden." % stand_in
	var brams: int = 0
	for node: Node in farm.find_children("*", "NpcFigure", true, false):
		# His portrait on the stall's own sheet is a figure in a small view of its own.
		if node.get_viewport() != farm.get(&"_world_view").get_node(^"WorldViewport"):
			continue
		if (node as NpcFigure).npc_id == "bram" and (node as NpcFigure).is_visible_in_tree():
			brams += 1
	if problem == "" and brams != 1:
		problem = "Exactly one Bram should show on the farm, got %d." % brams
	_end_farm(made)
	_put_back(saved)
	return problem


# --- The farm's E -----------------------------------------------------------------------

## The farm, in the tree, this screen the host in its own rover, at `hour` on a quiet day.
func _open_farm(hour: float) -> Array:
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.ensure_player_rover("player_1")
	CoopWalkers.out.clear()
	CoopWalkers.riding.clear()
	CoopWalkers.in_area.clear()
	Controls.last_device = Controls.Device.KEY
	Controls.pad_present_override = false
	_quiet_hour(hour)
	var farm: Node = FarmScene.instantiate()
	_tree().root.add_child(farm)
	_tree().root.gui_release_focus()
	await _frames()
	return [farm]


func _end_farm(made: Array) -> void:
	_drop(made[0])


func _bram_at(farm: Node) -> Vector3:
	return (farm.get(&"_npc_view") as NpcView).figure("bram").global_position


func _verb(farm: Node) -> String:
	return str(farm.verb_target().get("verb", ""))


## Closes and frees every conversation screen open now; returns whom they were with.
func _shut_conversations() -> Array[String]:
	var ids: Array[String] = []
	for node: Node in _tree().get_nodes_in_group(ConversationUI.GROUP):
		ids.append((node as ConversationUI).npc_id)
		node.get_parent().remove_child(node)
		node.free()
	return ids


## Presses E; true when that opened Bram's conversation.
func _e_talks(_farm: Node) -> bool:
	_tree().root.push_input(_press(KEY_E))
	await _frames(3)
	return "bram" in _shut_conversations()


func test_e_talks_from_the_own_rover_near_a_figure() -> String:
	var saved: Dictionary = _saved()
	var made: Array = await _open_farm(7.0)
	var farm: Node = made[0]
	var rover: RoverController = farm.get(&"_rover")
	var bram: Vector3 = _bram_at(farm)
	var problem: String = ""
	rover.global_position = Vector3(bram.x - 4.0, rover.global_position.y, bram.z)
	await _frames()
	if _verb(farm) == NpcTalk.verb("bram"):
		problem = "4 m from Bram is out of reach: no talk prompt."
	rover.global_position = Vector3(bram.x - 1.8, rover.global_position.y, bram.z)
	await _frames()
	if problem == "" and _verb(farm) != NpcTalk.verb("bram"):
		problem = "In the rover 1.8 m from Bram the prompt should be %s, got %s." % [NpcTalk.verb("bram"), farm.verb_target()]
	if problem == "" and not await _e_talks(farm):
		problem = "E beside Bram should talk to him."
	if problem == "" and not GameState.talked_today("bram", "player_1"):
		problem = "Opening Bram's conversation should count the day's talk."
	_end_farm(made)
	_put_back(saved)
	return problem


func test_e_talks_on_foot() -> String:
	var saved: Dictionary = _saved()
	var made: Array = await _open_farm(7.0)
	var farm: Node = made[0]
	var rover: RoverController = farm.get(&"_rover")
	var bram: Vector3 = _bram_at(farm)
	var problem: String = ""
	var foot: Vector3 = bram + Vector3(0.0, 0.0, 1.5)
	if rover.global_position.distance_to(foot) < 6.0:
		rover.global_position = foot + Vector3(-12.0, 0.0, 6.0)
	CoopWalkers.out["player_1"] = [foot.x, foot.y, foot.z, 0.0, 0.0]
	await _frames()
	if _verb(farm) != NpcTalk.verb("bram"):
		problem = "On foot beside Bram the prompt should be %s, got %s." % [NpcTalk.verb("bram"), farm.verb_target()]
	if problem == "" and not await _e_talks(farm):
		problem = "On foot, E beside Bram should talk, not say it can't be done on foot."
	if problem == "" and Array((farm.get(&"_hud") as FieldPhoneHUD)._log_lines).has(CoopWalkers.REFUSAL):
		problem = "Talking on foot must not also give the on-foot refusal."
	CoopWalkers.out.erase("player_1")
	_end_farm(made)
	_put_back(saved)
	return problem


func test_e_again_while_the_conversation_is_open_opens_no_second() -> String:
	var saved: Dictionary = _saved()
	var made: Array = await _open_farm(7.0)
	var farm: Node = made[0]
	var rover: RoverController = farm.get(&"_rover")
	var bram: Vector3 = _bram_at(farm)
	rover.global_position = Vector3(bram.x - 1.8, rover.global_position.y, bram.z)
	await _frames()
	# Count the talks sent, on a guest's wire.
	FarmCommands.guest = true
	var remote_before: Callable = FarmCommands.remote
	var calls: Array = []
	FarmCommands.remote = func(action: StringName, _arguments: Array) -> String:
		calls.append(action)
		return ""
	var problem: String = ""
	_tree().root.push_input(_press(KEY_E))
	await _frames(3)
	var screens: Array[Node] = _tree().get_nodes_in_group(ConversationUI.GROUP)
	if screens.size() != 1:
		problem = "E beside Bram must open one conversation, got %d." % screens.size()
	var talks: int = calls.count(&"talk_to_npc")
	_tree().root.push_input(_press(KEY_E))
	await _frames(3)
	screens = _tree().get_nodes_in_group(ConversationUI.GROUP)
	if problem == "" and (screens.size() != 1 or calls.count(&"talk_to_npc") != talks):
		problem = "E again with the conversation open must open no second screen and send no second talk, got %d screens and %s." % [screens.size(), calls]
	_shut_conversations()
	FarmCommands.remote = remote_before
	_end_farm(made)
	_put_back(saved)
	return problem


func test_lin_in_the_dome_with_the_rover_away_opens_the_real_screen() -> String:
	var saved: Dictionary = _saved()
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.ensure_player_rover("player_1")
	_quiet_hour(7.0)  # Dr. Lin at her dome bench.
	GameState.rover_zone = GameState.TUNNELS_ZONE
	GameState.rover_lent = true
	GameState.rover_lent_from = GameState.rover_for("player_1")
	GameState.player_places["player_1"] = [ZonePresence.DOME, 0]
	var dome: Node = await _open_dome()
	var view: NpcView = dome.get(&"_npc_view")
	var click: Clickable = view.click_of("lin")
	var problem: String = ""
	if click == null or not click.enabled:
		problem = "Setup: Dr. Lin's figure should be clickable in the dome."
	if problem == "":
		click.activate()
		await _frames(3)
		var screens: Array[Node] = _tree().get_nodes_in_group(ConversationUI.GROUP)
		if screens.size() != 1 or (screens[0] as ConversationUI).npc_id != "lin":
			problem = "With the rover away, the real screen must open in the dome, got %s." % screens
		elif not GameState.talked_today("lin", "player_1"):
			problem = "The dome talk must record the day's talk."
		else:
			var screen := screens[0] as ConversationUI
			if screen._choices.is_empty():
				problem = "The dome talk must offer choices."
			else:
				var question: String = NpcMoods.available_choices(GameState, "lin", "player_1")[0].text
				preload("res://tests/test_planboard_kestrel_ui.gd").new()._find_button(screen, question).pressed.emit()
				await _frames(3)
				if screen._reply == "":
					problem = "A choice in the dome talk must go through."
		_shut_conversations()
	# She is not in the dome at midday: refused.
	_quiet_hour(11.0)
	if problem == "" and GameState.npc_reach_problem("lin", "player_1") == "":
		problem = "With Dr. Lin out of the dome the talk must be refused."
	if problem == "" and ConversationUI.open_for(dome, "lin"):
		problem = "Opening Lin's screen with her out of the dome must be refused."
		_shut_conversations()
	_drop(dome)
	_put_back(saved)
	return problem


func test_a_pad_bram_trade_or_animal_keeps_e() -> String:
	var saved: Dictionary = _saved()
	var made: Array = await _open_farm(7.0)
	var farm: Node = made[0]
	var rover: RoverController = farm.get(&"_rover")
	var bram: Vector3 = _bram_at(farm)
	rover.global_position = Vector3(bram.x - 1.8, rover.global_position.y, bram.z)
	await _frames()
	var problem: String = ""
	if _verb(farm) != NpcTalk.verb("bram"):
		problem = "Test setup: beside Bram the prompt should be his, got %s." % [farm.verb_target()]
	# The notice board: its verb, before Bram's.
	var notice: ParkingPad = farm.get(&"_notice_pad")
	notice.rover_inside = true
	if problem == "" and _verb(farm) != VerbPrompt.verb_of(notice):
		problem = "On the notice pad its verb should win, got %s." % [farm.verb_target()]
	notice.rover_inside = false
	# The cal pad with nothing to calibrate: its press refuses, and still no talk.
	var cal: ParkingPad = farm.get(&"_cal_pad")
	var owned: Dictionary = GameState.owned_standards.duplicate()
	GameState.owned_standards.clear()
	cal.rover_inside = true
	if problem == "" and _verb(farm) == NpcTalk.verb("bram"):
		problem = "On the cal pad the prompt must not offer Bram."
	if problem == "" and await _e_talks(farm):
		problem = "E on the cal pad must stay the cal pad's, not talk."
	cal.rover_inside = false
	GameState.owned_standards = owned
	# Bram's bay: the trade.
	var bay: ParkingPad = farm.get(&"_bram_bay")
	bay.rover_inside = true
	# He sells to a rover that really stands there, not to the pad's own flag.
	rover.global_position = RoverAutopilot.stop_position("bram_bay")
	await _frames()
	if problem == "" and _verb(farm) != VerbPrompt.verb_of(bay):
		problem = "In Bram's bay the trade should win, got %s." % [farm.verb_target()]
	if problem == "" and await _e_talks(farm):
		problem = "E in Bram's bay must trade, not talk."
	var stall: CanvasItem = farm.get(&"_stall")
	if problem == "" and not stall.visible:
		problem = "E in Bram's bay should open his stall."
	stall.hide()
	bay.rover_inside = false
	bram = _bram_at(farm)
	rover.global_position = Vector3(bram.x - 1.8, rover.global_position.y, bram.z)
	await _frames()
	# An animal to feed beside Bram.
	var animals: WildAnimals = farm.get(&"_animals")
	var stand_in := AnimalHere.new()
	stand_in.at = bram
	farm.set(&"_animals", stand_in)
	if problem == "" and _verb(farm) != "Feed":
		problem = "An animal in reach should win over Bram, got %s." % [farm.verb_target()]
	if problem == "" and await _e_talks(farm):
		problem = "E by an animal must stay the animal's, not talk."
	farm.set(&"_animals", animals)
	stand_in.free()
	# Nothing else in reach: Bram again, and the key talks.
	# He has been stepping aside for the rover all this time, further on a slow machine.
	for attempt: int in 10:
		bram = _bram_at(farm)
		rover.global_position = Vector3(bram.x - 1.8, rover.global_position.y, bram.z)
		await _frames()
		if _verb(farm) == NpcTalk.verb("bram"):
			break
	if problem == "" and _verb(farm) != NpcTalk.verb("bram"):
		problem = "With the pads, bay and animal gone the prompt should be Bram's, got %s." % [farm.verb_target()]
	if problem == "" and not await _e_talks(farm):
		problem = "With the pads, bay and animal gone, E should talk to Bram."
	_end_farm(made)
	_put_back(saved)
	return problem


func test_riding_or_kestrel_never_on_the_farm() -> String:
	var saved: Dictionary = _saved()
	var made: Array = await _open_farm(7.0)
	var farm: Node = made[0]
	var view: NpcView = farm.get(&"_npc_view")
	var problem: String = ""
	CoopWalkers.riding["player_1"] = GameState.ROVER
	var rover: RoverController = farm.get(&"_rover")
	rover.global_position = Vector3(_bram_at(farm).x - 1.8, rover.global_position.y, _bram_at(farm).z)
	await _frames()
	if _verb(farm) == NpcTalk.verb("bram"):
		problem = "A passenger hops off first: no talk prompt while riding."
	CoopWalkers.riding.erase("player_1")
	_flare_hour(21.0)
	view.sync(DT)
	if problem == "" and "kestrel" in view.shown_ids():
		problem = "Kestrel is never on the farm."
	_end_farm(made)
	_put_back(saved)
	return problem


# --- A guest's screen, late joins and loads ---------------------------------------------

func test_guest_view_follows_the_host_smoothly() -> String:
	var saved: Dictionary = _saved()
	FarmCommands.guest = true
	_quiet_hour(9.0)  # Bram walking out to his 08:30 stop.
	var length: float = NpcRounds.route_length("bram")
	var goal: float = NpcRounds.target_distance("bram", 9.0)
	var host_s: float = fposmod(goal - 20.0, length)
	var day: int = GameClock.get_day_index()
	GameState.npc_rounds["bram"] = {"s": host_s, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": day}
	var view: NpcView = _view(NpcRounds.FARM)
	view.set_process(false)
	var problem: String = ""
	var shown: float = view.shown_distance("bram")
	var still: int = 0
	var most: float = 0.0
	for frame: int in 120:  # 4 s, the host's state heard once a second.
		if frame > 0 and frame % 30 == 0:
			host_s = fposmod(host_s + NpcRounds.walk_speed(), length)
			GameState.npc_rounds["bram"] = {"s": host_s, "side": 0.6 if frame >= 60 else 0.0, "held": 0.0, "yaw": 0.0, "day": day}
		view.sync(DT)
		var now: float = view.shown_distance("bram")
		var step: float = fposmod(now - shown, length)
		if step > length / 2.0:
			problem = "The guest's Bram stepped back at frame %d (%s to %s)." % [frame, shown, now]
			break
		most = maxf(most, step)
		if step < 1.0e-5:
			still += 1
		shown = now
	if problem == "" and most > 2.0 * NpcRounds.walk_speed() * DT + 1.0e-4:
		problem = "The guest's Bram jumped %.3f m in a frame." % most
	if problem == "" and still > 12:
		problem = "The guest's Bram should keep walking between updates, stood still %d frames of 120." % still
	if problem == "" and absf(fposmod(shown - host_s + length / 2.0, length) - length / 2.0) > 1.6:
		problem = "The guest's Bram should keep up with the host: shown %s, host %s." % [shown, host_s]
	var side_now: float = float(view._shown["bram"]["side"])
	if problem == "" and (side_now <= 0.0 or side_now > 0.6 + 1.0e-6):
		problem = "The side step should ease toward the host's 0.6 m, got %s." % side_now
	if problem == "" and view.figure("bram").speed_mps <= 0.0:
		problem = "A walking Bram should run his walk cycle."
	_drop(view)
	_put_back(saved)
	return problem


func test_late_join_or_load_shows_the_hosts_places() -> String:
	var saved: Dictionary = _saved()
	var problem: String = ""
	for guest: bool in [true, false]:
		FarmCommands.guest = guest
		_quiet_hour(9.0)
		var length: float = NpcRounds.route_length("bram")
		var host_s: float = fposmod(NpcRounds.target_distance("bram", 9.0) - 15.0, length)
		GameState.npc_rounds["bram"] = {"s": host_s, "side": 0.4, "held": 0.0, "yaw": 0.0, "day": GameClock.get_day_index()}
		var view: NpcView = _view(NpcRounds.FARM)
		problem = _at_pose(view, "bram")
		if problem == "" and absf(view.shown_distance("bram") - host_s) > 1.0e-4:
			problem = "Joining mid-walk should start Bram at the host's distance, not slide in."
		_drop(view)
		if problem != "":
			problem = ("Guest: " if guest else "Loaded host: ") + problem
			break
	_put_back(saved)
	return problem


# --- The dome --------------------------------------------------------------------------

func _open_dome() -> Node:
	var dome: Node = DomeScene.instantiate()
	_tree().root.add_child(dome)
	await _frames()
	var view: NpcView = dome.get(&"_npc_view")
	view.refresh_clicks()
	return dome


func test_kestrel_figure_only_on_flare_nights_and_opens_her_panel() -> String:
	var saved: Dictionary = _saved()
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	_quiet_hour(21.0)
	var dome: Node = await _open_dome()
	var view: NpcView = dome.get(&"_npc_view")
	var problem: String = ""
	if "kestrel" in view.shown_ids():
		problem = "Kestrel's figure must not show off a flare night."
	_drop(dome)
	if problem == "":
		_flare_hour(21.0)
		dome = await _open_dome()
		view = dome.get(&"_npc_view")
		var click: Clickable = view.click_of("kestrel")
		problem = _at_pose(view, "kestrel")
		if problem == "" and (click == null or not click.enabled):
			problem = "Kestrel's figure should be clickable at her stop."
		if problem == "" and not click in (dome.get_node("DomePadPointer") as DomePadPointer).usable_clickables():
			problem = "The pad pointer should be able to pick Kestrel's figure."
		if problem == "":
			click.activate()
			await _frames(3)
			if not (dome.get_node("%KestrelUI") as Control).visible:
				problem = "Clicking Kestrel's figure should open her panel."
			elif not GameState.talked_today("kestrel", "player_1"):
				problem = "Clicking Kestrel's figure should talk to her."
		_drop(dome)
	_put_back(saved)
	return problem


func test_dome_figure_talks_through_its_click() -> String:
	var saved: Dictionary = _saved()
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	_quiet_hour(7.0)
	var dome: Node = await _open_dome()
	var view: NpcView = dome.get(&"_npc_view")
	var click: Clickable = view.click_of("lin")
	var problem: String = _at_pose(view, "lin")
	if problem == "" and (click == null or not click.enabled or click.verb != NpcTalk.verb("lin")):
		problem = "Dr. Lin's figure should be clickable with %s." % NpcTalk.verb("lin")
	if problem == "":
		click.activate()
		await _frames(3)
		if _shut_conversations() != ["lin"] or not GameState.talked_today("lin", "player_1"):
			problem = "Clicking Dr. Lin should open her conversation."
	_drop(dome)
	_put_back(saved)
	return problem


func test_a_figure_in_front_of_a_console_gives_up_its_click() -> String:
	var eye := Vector3(0.0, 6.0, 8.0)
	var console := AABB(Vector3(-0.3, 0.5, -3.3), Vector3(0.6, 0.6, 0.6))
	if NpcView.hidden_share(eye, console, Vector3(0.0, 0.0, -1.5)) <= 0.0:
		return "A figure between the camera and a console should hide some of it."
	if NpcView.hidden_share(eye, console, Vector3(3.0, 0.0, -1.5)) > 0.0:
		return "A figure off to the side should hide none of it."
	return ""


# --- Moods and the conversation rules (slice 371) ---------------------------------------

func test_every_mood_has_a_pose_and_the_figure_takes_it() -> String:
	for id: String in NpcMoods.IDS:
		for mood: String in NpcMoods.definition(id)["moods"]:
			if not NpcTalk.FIGURE_MOODS.has(mood) or not NpcFigure.SYMBOLS.has(NpcTalk.FIGURE_MOODS[mood]):
				return "%s's mood %s has no pose on a figure." % [id, mood]
	var saved: Dictionary = _saved()
	FarmCommands.guest = false
	_quiet_hour(7.0)
	GameState.npc_moods["bram"] = {"mood": "grumpy", "strength": 30, "reason": "Test", "fired": {}}
	var view: NpcView = _view(NpcRounds.FARM)
	var problem: String = ""
	if view.figure("bram").mood() != "grumpy" or view.figure("bram").icon_mood() != "grumpy":
		problem = "A grumpy Bram should look it, got %s." % view.figure("bram").mood()
	GameState.npc_moods["bram"]["mood"] = "cheerful"
	view.sync(DT)
	if problem == "" and view.figure("bram").mood() != "happy":
		problem = "A cheerful Bram should look happy, got %s." % view.figure("bram").mood()
	_drop(view)
	_put_back(saved)
	return problem


func test_dr_lin_in_the_dome_talks_while_the_rover_is_away() -> String:
	var saved: Dictionary = _saved()
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.ensure_player_rover("player_1")
	_quiet_hour(7.0)  # Dr. Lin at her dome bench.
	GameState.rover_zone = GameState.TUNNELS_ZONE  # lent means out in a zone
	GameState.rover_lent = true
	GameState.rover_lent_from = GameState.rover_for("player_1")
	var problem: String = ""
	if not GameState.rover_is_away(GameState.rover_for("player_1")):
		problem = "Test setup: the rover should be away."
	GameState.player_places["player_1"] = [ZonePresence.DOME, 0]
	if problem == "" and GameState.npc_reach_problem("lin", "player_1") != "":
		problem = "In the dome with Dr. Lin, the rover away: she should talk, got %s." % GameState.npc_reach_problem("lin", "player_1")
	if problem == "" and GameState.npc_reach_problem("bram", "player_1") == "":
		problem = "Bram is not in the dome: the rover rule still holds for him."
	GameState.player_places["player_1"] = [ZonePresence.FARM, 0]
	if problem == "" and GameState.npc_reach_problem("lin", "player_1") == "":
		problem = "From the farm (the phone) the rover rule still holds for Dr. Lin."
	_quiet_hour(11.0)  # Out on the farm.
	GameState.player_places["player_1"] = [ZonePresence.DOME, 0]
	if problem == "" and GameState.npc_reach_problem("lin", "player_1") == "":
		problem = "With Dr. Lin out of the dome the rover rule still holds."
	_put_back(saved)
	return problem


# --- No bodies ---------------------------------------------------------------------------

func test_figures_carry_nothing_on_the_blocking_layers() -> String:
	var saved: Dictionary = _saved()
	FarmCommands.guest = false
	_quiet_hour(11.0)
	var problem: String = ""
	var farm_view: NpcView = _view(NpcRounds.FARM)
	if farm_view.shown_ids().is_empty():
		problem = "Test setup: someone should be on the farm at 11:00."
	elif not farm_view.find_children("*", "CollisionObject3D", true, false).is_empty():
		problem = "Farm figures must carry no collision objects at all."
	_drop(farm_view)
	if problem == "":
		_flare_hour(21.0)
		var dome: Node = await _open_dome()
		var view: NpcView = dome.get(&"_npc_view")
		var found: Array[Node] = view.find_children("*", "CollisionObject3D", true, false)
		if found.size() != view.shown_ids().size() or found.is_empty():
			problem = "Each dome figure should carry one click area, got %d for %s." % [found.size(), view.shown_ids()]
		for node: Node in found:
			var body: CollisionObject3D = node as CollisionObject3D
			if problem == "" and (not body is Clickable or body.collision_layer != NpcView.CLICK_LAYER or body.collision_mask != 0 \
					or body.collision_layer & BLOCKING_LAYERS != 0):
				problem = "%s must be a Clickable on layer value 8 only, mask 0, got %d / %d." % [body.get_path(), body.collision_layer, body.collision_mask]
		_drop(dome)
	_put_back(saved)
	return problem

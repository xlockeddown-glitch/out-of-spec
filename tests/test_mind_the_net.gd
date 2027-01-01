extends RefCounted
## "Mind the Net" (slice 1030): the act's own physics, the quest alone and with a guest, saves, and
## the room that shows each try.

const Q := preload("res://scripts/quest/mind_the_net_quest.gd")
const ID: String = "mind_the_net"
const HOST: String = GameState.HOST_PLAYER_ID
const First := preload("res://tests/test_barrel_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const DEEDS: Array = [["step", "talk", "asked"], ["step", "play", "dropped"], ["answer", 112.0, "safe"], ["read", 2, "safe"],
	["read", 0, "safe"], ["read", 1, "safe"], ["read", 3, "seen"], ["answer", Q.ELSEWHERE, "told"], ["step", "serve", "done"]]
var net := preload("res://tests/test_claim_coop.gd").new()


static func stand(farm: Node, who: String, cell: Vector2i = CircusTank.CELLS.zaza + Vector2i.DOWN) -> void:
	var at: Vector3 = WalkArea.get_area(CircusTank.ID).cell_to_world(cell)
	farm._walkers().out.erase(who)
	farm._walkers().enter_area(who, CircusTank.ID, [at.x, at.y, at.z, 0.0, 0.0])


# --- The act -------------------------------------------------------------------

## T = 2 pi sqrt(L / g): 6 m takes 8.0 s on Mars and 4.9 s on Earth. A wide swing takes a little longer.
func test_a_swing_takes_as_long_as_it_would() -> String:
	if absf(CatchAct.period_s(6.0) - 7.99) > 0.01 or absf(TAU * sqrt(6.0 / 9.81) - 4.91) > 0.01:
		return "Wrong time for a small swing: %.3f" % CatchAct.period_s(6.0)
	# The exact time for 35 degrees each way is 1.0237 times the small one.
	if absf(CatchAct.act_period_s() / CatchAct.period_s(6.0) - 1.0237) > 0.001:
		return "Wrong time for the act's swing: %.4f" % (CatchAct.act_period_s() / CatchAct.period_s(6.0))
	return ""


## Letting go keeps the speed of the swing, and what follows is a free fall with the pull of Mars.
func test_letting_go_changes_no_speed_and_falls_with_mars() -> String:
	for attempt: int in Q.TRIES:
		var gone: float = CatchAct.tune().wait_s + CatchAct.swing_s(attempt)
		var step: float = 0.001
		var at: Array[Vector3] = []
		for i: int in range(-2, 3):
			at.append(CatchAct.at(attempt, gone + i * step).at)
		if ((at[1] - at[0]) - (at[4] - at[3])).length() / step > 0.03:
			return "Try %d jerks at letting go." % attempt
		var a: Vector3 = CatchAct.fall(attempt, 0.2) + CatchAct.fall(attempt, 0.4) - CatchAct.fall(attempt, 0.3) * 2.0
		if not is_equal_approx(snappedf(a.y / 0.01, 0.001), -3.71) or absf(a.x) > 1e-4:
			return "Try %d falls at %s." % [attempt, a / 0.01]
	return ""


## Every try misses by more than an arm, and one that leaves on the beat would not. Zaza comes
## closer than the twins, near enough to take his hat.
func test_only_the_timing_is_wrong() -> String:
	for attempt: int in Q.TRIES:
		var nearest: float = INF
		var on_beat: float = INF
		var gone: float = CatchAct.tune().wait_s + CatchAct.swing_s(attempt)
		for i: int in int(CatchAct.air_s(attempt) * 100.0):
			var now: Dictionary = CatchAct.at(attempt, gone + i * 0.01)
			nearest = minf(nearest, now.gap)
			var beat: float = i * 0.01 - CatchAct.meet_s()
			on_beat = minf(on_beat, now.at.distance_to(CatchAct.bruno_palms(CatchAct.bruno_angle(beat))))
		if nearest < (0.8 if attempt == 2 else 1.1) or on_beat > 0.95:
			return "Try %d comes within %.2f m, and on the beat within %.2f m." % [attempt, nearest, on_beat]
		var lands: Vector3 = CatchAct.at(attempt, CatchAct.length_s(attempt)).at
		if absf(lands.x) > CatchAct.tune().net_x_m - 1.0 or absf(lands.z - CatchAct.tune().row_z_m) > CatchAct.tune().net_z_m:
			return "Try %d lands outside the net, at %s." % [attempt, lands]
	return ""


func test_the_bag_stops_where_the_pole_says() -> String:
	var lowest: float = INF
	for i: int in 500:
		lowest = minf(lowest, CatchAct.bag(i * 0.01))
	if absf(lowest - 0.88) > 0.001 or absf(CatchAct.bag(CatchAct.lowest_s()) - 0.88) > 0.0005:
		return "The bag's lowest point is %.4f m." % lowest
	return "" if is_equal_approx(Q.sag_cm(), 112.0) else "Wrong sag."


## Hands stay on the bar all the way over, and Bruno's palms are where the act says.
## His arms reach a little toward the flyer, across his ropes.
func test_hands_hold_the_bar() -> String:
	var stage := CatchStage.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	stage.cast()
	var why: String = ""
	for attempt: int in Q.TRIES:
		for part: float in [0.05, 0.3, 0.6, 0.95]:
			var t: float = CatchAct.tune().wait_s + CatchAct.swing_s(attempt) * part
			stage.show_try(attempt, t)
			var now: Dictionary = CatchAct.at(attempt, t)
			var bar: Vector3 = CatchAct.down_rope(-1.0, now.bar, CatchAct.tune().bar_m)
			for who: String in CatchAct.tune().tries[attempt].who:
				var palms: Vector3 = stage.people[who].transform * stage._poses[who].palms()
				if Vector2(palms.x, palms.y).distance_to(Vector2(bar.x, bar.y)) > 0.12:
					why = "%s holds air at %.2f of try %d, %.2f m off." % [who, part, attempt, palms.distance_to(bar)]
			var hands: Vector3 = stage.people.bruno.transform * stage._poses.bruno.palms()
			if hands.distance_to(CatchAct.bruno_palms(now.bruno)) > 0.3:
				why = "Bruno's hands are %s off at %.2f." % [hands - CatchAct.bruno_palms(now.bruno), now.bruno]
	stage.free()
	return why


# --- The quest -----------------------------------------------------------------

func test_alone_from_the_call_to_the_end() -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before lab 10."
		Offers._before_circus(farm)
		farm.side_quests()
		if not Q.offered(farm):
			return "Not offered at lab 10."
		var xp: int = farm.lab_xp
		var start: float = GameClock.elapsed_days
		for deed: Array in DEEDS:
			for other: Array in DEEDS:
				if other[2] != deed[2] and other[0] != "answer" and other[0] + str(other[1]) != deed[0] + str(deed[1]) and not (other[0] == "read" and deed[0] == "read"):
					stand(farm, HOST)
					if farm.call("side_" + other[0], ID, other[1]).ok:
						return "%s worked at %s." % [other, farm.side_state[ID].stage]
			w.in_area.erase(HOST)
			w.stand(HOST, ClaimPatch.ground(CircusFront.FRONT))
			if farm.call("side_" + deed[0], ID, deed[1]).ok:
				return "%s worked from outside." % [deed]
			stand(farm, HOST, CircusTank.IN + Vector2i.UP)
			if farm.call("side_" + deed[0], ID, deed[1]).ok:
				return "%s worked from across the ring." % [deed]
			stand(farm, HOST)
			var reply: Dictionary = farm.call("side_" + deed[0], ID, deed[1])
			if not reply.ok or farm.side_state[ID].stage != deed[2]:
				return "%s got %s at %s." % [deed, reply, farm.side_state[ID].stage]
			var why: String = _reload(farm)
			if why != "":
				return "%s: %s" % [deed, why]
		if GameClock.elapsed_days != start:
			return "Right answers cost time."
		return "" if QuestEngine.is_done(farm, ID) and farm.lab_xp == xp + 80 else "Wrong pay.")


func _reload(farm: Node) -> String:
	var copy: Node = Offers.new()._farm()
	var why: String = copy.farm_from_dict(Offers.new()._saved(farm))
	if copy.side_state[ID] != farm.side_state[ID] or Q.card(copy.side_state[ID]) != Q.card(farm.side_state[ID]):
		why += " Lost progress."
	copy.free()
	return why


func test_wrong_answers_cost_an_hour_once_and_say_why() -> String:
	return First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		Offers._before_circus(farm)
		farm.side_quests()
		stand(farm, HOST)
		for group: Array in [["dropped", {88.0: "floor", 288.0: "added", 100.0: "subtract", 111.4: "subtract"}],
				["seen", {Q.SLOW: "slow", Q.LOW: "low"}]]:
			for value: float in group[1]:
				farm.side_state[ID].merge({"stage": group[0], "found": 15 if group[0] == "seen" else 0, "value": 0.0}, true)
				var before: float = GameClock.elapsed_days
				var said: String = Q.line(group[1][value])
				for press: int in 2:
					var reply: Dictionary = farm.side_answer(ID, value)
					if reply.ok or said not in reply.line:
						return "%s at %s said %s." % [value, group[0], reply]
				if absf((GameClock.elapsed_days - before) * 24.0 - 1.0) > 1e-6:
					return "%s cost %.2f hours." % [value, (GameClock.elapsed_days - before) * 24.0]
				if said not in Q.card(farm.side_state[ID]).lines:
					return "The page forgot why %s is wrong." % value
		for value: float in [111.5, 112.5]:
			if not Q.new().judge(farm, {"stage": "dropped"}, value).right:
				return "%s should do." % value
		farm.side_state[ID].merge({"stage": "dropped", "found": 0}, true)
		var clock: float = GameClock.elapsed_days
		if farm.side_answer(ID, -5.0).line != Q.line("negative") or GameClock.elapsed_days != clock:
			return "A length below zero cost time."
		return "")


func test_a_guest_plays_it_through_the_host() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_circus(farm)
		farm.side_quests()
		net._host_sync.send_farm()
		var copy: Node = guest.commands.state
		var who: String = copy.local_player_id
		if not net._both(func() -> bool: return copy.quest_state.has(ID)):
			return "The guest never heard of it."
		net._walk(who, CircusFront.CENTER + Vector2(0, 30))
		if net._ask(guest, &"circus_enter").ok:
			return "Went in from far away."
		net._walk(who, CircusFront.FRONT)
		if not net._ask(guest, &"circus_enter").ok:
			return "The door stayed shut."
		for deed: Array in DEEDS:
			farm._walkers().in_area.erase(who)
			net._park(who, CircusFront.FRONT)
			if net._ask(guest, StringName("side_" + deed[0]), [ID, deed[1]]).ok:
				return "%s worked from a rover." % [deed]
			stand(farm, who)
			var reply: Variant = net._ask(guest, StringName("side_" + deed[0]), [ID, deed[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != deed[2]:
				return "%s got %s." % [deed, reply]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return copy.side_state == farm.side_state):
				return "The guest's book differs after %s." % [deed]
		var late: Node = net._join()
		if late == null or late.commands.state.side_state[ID].stage != "done":
			return "A late guest missed the end."
		return "" if QuestEngine.is_done(copy, ID) else "Not done for the guest.")


func test_people_who_are_away_cannot_act() -> String:
	return First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		Offers._before_circus(farm)
		farm.side_quests()
		stand(farm, HOST)
		farm._in_transit[HOST] = true
		if farm.side_step(ID, "talk").ok:
			return "Acted between places."
		farm._in_transit.erase(HOST)
		return "" if farm.side_step(ID, "talk").ok else "Could not act after arriving.")


# --- The room ------------------------------------------------------------------

func _in_room(body: Callable) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var held: Array = [CoopWalkers.out.duplicate(true), CoopWalkers.riding.duplicate(true), CoopWalkers.in_area.duplicate(true), CoopWalkers._was_guest]
	var blocked: bool = RoverController.input_blocked
	var guest: bool = FarmCommands.guest
	CoopWalkers._was_guest = false
	var why: String = await StateHelper.new()._with_state(func() -> String:
		FarmCommands.guest = false
		RoverController.input_blocked = false
		Offers._before_circus(GameState)
		GameState.side_quests()
		GameState.side_state[ID].stage = "safe"
		GameState.side_state[ID].found = 0
		CoopWalkers.leave_area(GameState.local_player_id)
		WalkAreaScene.begin(CircusTank.ID, Transform3D.IDENTITY)
		var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		tree.root.add_child(scene)
		await _frames(3)
		var room: CircusTankRoom = scene._root.get_node("CircusTank")
		var out: String = await body.call(scene, room)
		scene.free()
		await _frames(1)
		return out if out != "" or not RoverController.input_blocked else "The walker is left standing still.")
	CoopWalkers.out = held[0]
	CoopWalkers.riding = held[1]
	CoopWalkers.in_area = held[2]
	CoopWalkers._was_guest = held[3]
	RoverController.input_blocked = blocked
	FarmCommands.guest = guest
	return why


func _frames(count: int) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _card(scene: WalkAreaScene) -> SideCardUI:
	for page: Node in scene.find_children("*", "SideCardUI", false, false):
		if not page.is_queued_for_deletion():
			return page as SideCardUI
	return null


func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		(Engine.get_main_loop() as SceneTree).root.push_input(event, true)


func _try(attempt: int, by: String) -> void:
	GameState.side_state[ID].found |= 1 << attempt
	GameState.side_state[ID].by = by
	if GameState.side_state[ID].found & Q.SEEN == Q.SEEN:
		GameState.side_state[ID].stage = "seen"
	GameState.side_changed.emit()


func test_each_new_try_is_shown_once_to_everybody() -> String:
	return await _in_room(func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		room.open()
		await _frames(2)
		_try(0, GameState.local_player_id)
		await _frames(3)
		if room.act == null or room.act.shows != [0] or _card(scene) != null or not RoverController.input_blocked:
			return "The try is not on, or the page is still over it."
		if scene.camera.current or room._zaza.visible:
			return "Still the room's view."
		GameState.side_changed.emit()
		await _frames(2)
		if room.act == null or room.act.shows != [0]:
			return "Other news stops or repeats the try."
		_press(&"ui_accept")
		if room.act == null:
			return "The press that chose the try skipped it."
		room.act._held_until = 0
		_press(&"ui_accept")
		await _frames(3)
		var page: SideCardUI = _card(scene)
		if room.act != null or page == null or not scene.camera.current or not room._zaza.visible:
			return "Skipping does not bring the page back."
		if Q.line("try_0") != room.page(GameState.side_state[ID], 0).lines[0]:
			return "The page does not start with what Flip says."
		page.queue_free()
		await _frames(2)
		_try(1, "somebody else")
		await _frames(3)
		if room.act == null or room.act.shows != [1]:
			return "A friend's try is not shown."
		room.act.skip.pressed.emit()
		await _frames(3)
		return "" if room.act == null and _card(scene) == null else "A friend's try opens a page here.")


func test_a_try_ends_by_itself_and_can_be_seen_again() -> String:
	return await _in_room(func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for attempt: int in Q.TRIES:
			_try(attempt, GameState.local_player_id)
			await _frames(2)
			room.act.t = CatchAct.length_s(attempt) + CircusTankRoom.AFTER_S
			await _frames(3)
			if room.act != null:
				return "Try %d never ends." % attempt
			_card(scene).queue_free()
			await _frames(2)
		var row: Dictionary = GameState.side_state[ID]
		if CircusTankRoom.watched(row) != [0, 1, 2, 3]:
			return "Not all tries can be seen again."
		room.open()
		await _frames(2)
		room.page(row).extra.values()[0].call(_card(scene))
		await _frames(3)
		for left: int in [4, 3, 2, 1]:
			if room.act == null or room.act.shows.size() != left:
				return "Watching again stops with %d left." % left
			room.act.next()
		await _frames(3)
		return "" if room.act == null and _card(scene) != null else "Watching again does not come back to the page.")


func test_the_bag_is_shown_when_it_drops() -> String:
	return await _in_room(func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		GameState.side_state[ID].stage = "asked"
		room._forget()
		GameState.side_state[ID].stage = "dropped"
		GameState.side_state[ID].by = GameState.local_player_id
		GameState.side_changed.emit()
		await _frames(3)
		if room.act == null or room.act.shows != [CircusTankRoom.BAG_TRY]:
			return "The bag falls unseen."
		GameState.farm_loaded.emit()
		await _frames(2)
		return "" if room.act == null and scene.camera.current else "A new farm leaves the act running.")


## Runs something the moment a real press comes in: before the frame's first signal, with nothing yet
## cleared away that it lets go.
class Presser extends Node:
	var what := Callable()

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.keycode == KEY_F20 and event.pressed:
			get_viewport().set_input_as_handled()
			what.call()


func _at_a_press(what: Callable) -> void:
	var presser := Presser.new()
	presser.what = what
	(Engine.get_main_loop() as SceneTree).root.add_child(presser)
	var event := InputEventKey.new()
	event.keycode = KEY_F20
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(3)
	# Let go, or the key counts as held for every file after this one (Input.is_anything_pressed).
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	presser.free()


## On a fast screen most frames have no physics step, which would clear away a closed page early.
func test_a_press_on_a_fast_screen_leaves_the_walker_free() -> String:
	var steps: int = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 1
	var why: String = await _in_room(func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		for attempt: int in Q.TRIES:
			room.open()
			await _frames(2)
			await _at_a_press(func() -> void: _try(attempt, GameState.local_player_id))
			if room.act == null:
				return "Try %d is not shown." % attempt
			await _at_a_press(room.act.skip.pressed.emit)
			if _card(scene) == null:
				return "No page after try %d." % attempt
			await _at_a_press(room._watch_again.bind(_card(scene)))
			for left: int in attempt + 1:
				if room.act == null:
					return "Watching again stops after %d." % left
				await _at_a_press(room.act.skip.pressed.emit)
			if _card(scene) == null:
				return "No page after watching %d again." % (attempt + 1)
			await _at_a_press(_card(scene).queue_free)
			if RoverController.input_blocked:
				return "The walker stands still for good after try %d." % attempt
		return "")
	Engine.physics_ticks_per_second = steps
	return why


func test_a_friend_finishes_before_the_next_try() -> String:
	return await _in_room(func(scene: WalkAreaScene, room: CircusTankRoom) -> String:
		_try(0, "somebody else")
		await _frames(3)
		_try(1, "somebody else")
		await _frames(3)
		if room.act == null or room.act.shows != [0]:
			return "A new try cuts off the one being watched."
		room.act.next()
		await _frames(3)
		if room.act != null or scene._hint.text != Q.line("try_0") or not scene._hint.visible:
			return "No time to read what Flip says."
		room._reading_s = 0.0
		await _frames(2)
		if room.act == null or room.act.shows != [1]:
			return "The second try is never shown."
		room.act.next()
		await _frames(3)
		_try(2, GameState.local_player_id)
		await _frames(3)
		if room.act == null or room.act.shows != [2]:
			return "One's own try has to wait."
		room.act.next()
		await _frames(3)
		var page: SideCardUI = _card(scene)
		_try(3, "somebody else")
		await _frames(3)
		if page == null or _card(scene) != page or room.act != null or room.page(GameState.side_state[ID], 2).lines[0] != Q.line("try_2"):
			return "A friend's try takes the page away."
		page.queue_free()
		await _frames(3)
		if room.act == null or room.act.shows != [3]:
			return "The friend's try is not shown after reading."
		_try(3, "somebody else")
		room._forget()
		await _frames(3)
		return "" if room.act == null and room._waiting.is_empty() else "A new farm keeps the old one's tries.")


## Zaza takes Bruno's hat in the third try. In the fourth he has it again.
func test_bruno_has_his_hat_back_for_the_next_try() -> String:
	var stage := CatchStage.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	stage.cast()
	var worn: Node3D = stage.people.bruno._head.get_node("RoundHat")
	stage.show_try(2, CatchAct.length_s(2))
	var stolen: bool = not worn.visible and stage._hat != null
	stage.show_try(3, 0.1)
	var back: bool = worn.visible and stage._hat == null
	stage.free()
	return "" if stolen and back else "Stolen %s, back %s." % [stolen, back]

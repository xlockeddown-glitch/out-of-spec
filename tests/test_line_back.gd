extends "res://tests/coop_net.gd"
## A poor line shows on both screens, and a press that a gap holds up brings the friend back in by the
## title menu's own way.

const ScenesScript: GDScript = preload("res://scripts/autoload/CoopScenes.gd")
const TitleScript: GDScript = preload("res://scripts/ui/title_menu.gd")


## Real time, in which only the guest's game runs, as on a line that is gone.
func _alone(guest: Node, ms: int, each: Callable = Callable()) -> void:
	var until: int = Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		guest.poll()
		if each.is_valid():
			each.call()
		OS.delay_msec(5)


## The line was quiet for `ms`, as the guest's game counts it, and the host is heard again.
func _after_a_gap(guest: Node, ms: int) -> bool:
	guest._host_link["quiet"] = ms
	return _until(func() -> bool: return guest.host_quiet_for() < 100)


func test_the_sign_comes_after_two_seconds_and_goes_with_the_first_word() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	var shown: Dictionary = {}
	for session: Node in [guest, host, _session()]:  # the last one plays alone
		var made := HostWaitSign.new(session)
		(Engine.get_main_loop() as SceneTree).root.add_child(made)
		shown[session] = made
	var sign: HostWaitSign = shown[guest]
	var first_at: Array[int] = [0]
	var problem: String = "No sign on a good line" if sign.words() != "" else ""
	_alone(guest, HostWaitSign.AFTER_MS + 700, func() -> void:
		sign.look()
		if sign.words() != "" and first_at[0] == 0:
			first_at[0] = guest.host_quiet_for())
	if problem == "" and (sign.words() != HostWaitSign.WAITING or first_at[0] < HostWaitSign.AFTER_MS or first_at[0] > HostWaitSign.AFTER_MS + 200):
		problem = "It comes at %d ms of quiet, came at %d: '%s'" % [HostWaitSign.AFTER_MS, first_at[0], sign.words()]
	if problem == "" and not _until(func() -> bool:
			sign.look()
			return sign.words() == ""):
		problem = "It must go once the host is heard"
	if problem == "" and not guest.is_guest():
		problem = "And the guest is still in"
	for session: Node in shown:
		(shown[session] as HostWaitSign).look()
		if problem == "" and session != guest and (shown[session] as HostWaitSign).visible:
			problem = "Only a guest waits for a host"
	for control: Node in sign.find_children("*", "Control", true, false):
		if problem == "" and (control as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			problem = "%s must let the mouse through" % control
	if problem == "" and (sign.layer <= 90 or sign.layer >= SceneSwitcher.layer):
		problem = "Over the panels and under the fade, not on layer %d" % sign.layer
	for made: Node in shown.values():
		made.free()
	return _finish(problem)


## CoopScenes keeps the sign, so it is there in every scene.
func test_the_game_has_the_sign() -> String:
	var found: Array[Node] = CoopScenes.find_children("*", "CanvasLayer", false, false)
	return "" if found.size() == 1 and found[0] is HostWaitSign and (found[0] as HostWaitSign).session == CoopSession else "CoopScenes must hold it: %s" % [found]


func test_the_hosts_screen_marks_the_friends_name() -> String:
	var links: Dictionary = CoopSession._links
	CoopSession._links = { 7: { "player": "player_2", "quiet": 0 } }
	var place := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(place)
	var walker := WalkerModel.new("player_2")
	var rider := WalkerModel.new()
	var other := WalkerModel.new("player_3")
	for model: WalkerModel in [walker, rider, other]:
		place.add_child(model)
		model.set_name_tag("Pat 100 %", false, "player_2" if model == rider else "")
	var driver: NameTag = NameTag.make("Pat")
	driver.player_id = "player_2"
	place.add_child(driver)
	var npc: NameTag = NameTag.make("Bram")
	place.add_child(npc)
	var words: Callable = func() -> Array:
		for tag: NameTag in [walker._name_tag, rider._name_tag, driver, other._name_tag, npc]:
			tag._process(0.02)
		return [walker.name_tag_text(), rider.name_tag_text(), driver.text, other.name_tag_text(), npc.text]
	var plain: Array = ["Pat 100 %", "Pat 100 %", "Pat", "Pat 100 %", "Bram"]
	var problem: String = "" if words.call() == plain else "No mark on a good line: %s" % [words.call()]
	CoopSession._links[7]["quiet"] = HostWaitSign.AFTER_MS
	var poor: Array = words.call()
	if problem == "" and poor != ["Pat 100 % · poor line", "Pat 100 % · poor line", "Pat · poor line", "Pat 100 %", "Bram"]:
		problem = "The friend on foot, as a passenger and at the wheel has the mark, and nobody else: %s" % [poor]
	# The farm sets the name again each frame.
	walker.set_name_tag("Pat 100 %")
	if problem == "" and walker.name_tag_text() != "Pat 100 % · poor line":
		problem = "The mark must stay: %s" % walker.name_tag_text()
	CoopSession._links[7]["quiet"] = 0
	if problem == "" and words.call() != plain:
		problem = "It goes with the first answer: %s" % [words.call()]
	place.free()
	CoopSession._links = links
	return problem


func test_a_press_that_went_into_a_gap_is_stuck_and_nothing_else_is() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	if not _after_a_gap(guest, 6000) or not guest.is_guest():
		return _finish("A gap of 6 s doesn't end it")
	var back_at: int = guest._host_link["back_at"]
	if guest.is_press_stuck(back_at + 60000):
		return _finish("Nothing was pressed, so nothing is stuck")
	if back_at - guest._host_link["went_at"] < 6000:
		return _finish("The gap began when the line went quiet: %s" % [guest._host_link])
	guest._host_link["went_at"] = back_at - 6000  # a slow computer adds a moment
	# One made in the gap, and no answer to it.
	guest._pressed = 5
	guest._pressed_at = back_at - 3000
	host.send_state({ "clock": {} })
	_until(func() -> bool: return guest._host_link["word"])
	if guest.is_press_stuck(back_at + 1900) or not guest.is_press_stuck(back_at + 2100):
		return _finish("Stuck %d ms after the line went quiet, which was 6000 ms before it was back" % SessionScript.STUCK_MS)
	guest._host_link["went_at"] = back_at - 9000
	if guest.is_press_stuck(back_at + 900) or not guest.is_press_stuck(back_at + 1100):
		return _finish("But with the line back it is given %d ms" % SessionScript.STUCK_WAIT_MS)
	guest._host_link["quiet"] = 1000
	if guest.is_press_stuck(back_at + 5000):
		return _finish("Not while the line is quiet again")
	guest._host_link["quiet"] = 0
	# One made after it, on a link that brings the host's word: it only takes its time.
	guest._pressed_at = back_at + 100
	if guest.is_press_stuck(back_at + 9000):
		return _finish("A slow press with no gap in its way isn't stuck")
	guest._host_link["word"] = false
	if not guest.is_press_stuck(back_at + 9000):
		return _finish("But it is while the host's own word is held up")
	return _finish("" if not host.is_press_stuck(back_at + 9000) else "A host waits for nobody")


func test_a_gap_is_over_once_all_is_answered() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	_after_a_gap(guest, SessionScript.GAP_MS - 1000)
	if guest._host_link.has("back_at"):
		return _finish("A short gap is none")
	guest._host_link["quiet"] = 5000
	var got: Array = _request(guest, &"accept_job", [99, "gone"])
	if not _until(func() -> bool: return not got.is_empty()) or guest.is_press_stuck(Time.get_ticks_msec() + 60000):
		return _finish("An answered press isn't stuck: %s" % [got])
	return _finish("" if _until(func() -> bool: return not guest._host_link.has("back_at")) else "And the gap is forgotten: %s" % [guest._host_link])


## The whole way: a gap, a stuck press, and in again as the same player with what they had.
func test_a_stuck_press_brings_the_friend_back_in_as_the_same_player() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	var farm: Node = host.commands.state
	farm.credits = 4321
	farm.player_skill_xp["player_2"] = { "calibration": 120 }
	var quests: Dictionary = farm.quests.duplicate(true) if "quests" in farm else {}
	var scenes: Node = ScenesScript.new()
	scenes.start(guest, guest.commands.state)
	scenes.joined_at(LOCAL)
	guest.lost.connect(scenes._note_lost)
	var got: Array = []
	var ask: Callable = func() -> void: got.append(await guest.commands.request(&"accept_job", [99, "gone"]))
	ask.call()
	scenes.go_back_in()
	var problem: String = ""
	if not _got(guest, "lost") or guest.is_guest():
		problem = "The old connection must be ended"
	elif got.size() != 1:
		problem = "The press that waited must be let go, with no answer: %s" % [got]
	elif not _until(func() -> bool: return host.players == (["player_1"] as Array[String])):
		problem = "The host must hear of it, and not keep the old place: %s" % [host.players]
	elif scenes.take_note() != ScenesScript.GOING_BACK_IN or scenes.take_way_back() != LOCAL:
		problem = "The title menu must say why and know the way back"
	# Which it asks for by itself: test_coop_ui.gd.
	guest.leave()
	_log.clear()
	guest.join(LOCAL, host.port())
	if problem == "" and not _until(func() -> bool: return _got(guest, "joined", "player_2")):
		problem = "In at the first try, as the same player: %s" % [_log]
	if problem == "" and (farm.credits != 4321 or farm.player_skill_xp["player_2"] != { "calibration": 120 } or ("quests" in farm and farm.quests != quests)):
		problem = "With the same credits, skills and quests"
	scenes.free()
	return _finish(problem)


## A session of which only the one question matters.
class _Stuck extends Node:
	signal player_joined(player_id: String)
	signal player_left(player_id: String)
	signal recalled(step: String)
	var hung_up: int = 0

	func is_press_stuck() -> bool:
		return true

	func hang_up() -> void:
		hung_up += 1


## Where leaving would cost the friend something, they stay and wait.
func test_nobody_is_taken_from_a_trip_their_bed_or_a_haul() -> String:
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.local_player_id = "player_2"
	var session := _Stuck.new()
	var scenes: Node = ScenesScript.new()
	scenes.start(session, farm)
	var at: Array[String] = [SceneSwitcher.FARM_SCENE]
	scenes.scene_at = func() -> String: return at[0]
	var beds: Array[String] = CoopBeds.in_bed.duplicate()
	var riding: Dictionary = CoopWalkers.riding.duplicate()
	var goes: Callable = func() -> bool:
		session.hung_up = 0
		scenes._process(0.0)
		return session.hung_up == 1
	farm.player_places["player_2"] = [ZonePresence.FARM, 0]
	var problem: String = "" if not goes.call() else "With no farm to go back to nobody leaves"
	scenes.joined_at(LOCAL)
	if problem == "" and not goes.call():
		problem = "From the farm"
	var rover: String = farm.rover_for("player_2")
	var cases: Dictionary = {
		"asleep": [func() -> void: CoopBeds.in_bed.append("player_2"), func() -> void: CoopBeds.in_bed.assign(beds)],
		"with a passenger": [func() -> void: CoopWalkers.riding["player_1"] = rover, func() -> void: CoopWalkers.riding.erase("player_1")],
		"in a friend's seat": [func() -> void: CoopWalkers.riding["player_2"] = farm.rover_for("player_1"), func() -> void: CoopWalkers.riding.erase("player_2")],
		"with the drum aboard": [func() -> void: farm.marmalade_state["drum_at"] = rover, func() -> void: farm.marmalade_state.erase("drum_at")],
		"on a shuttle trip": [func() -> void: farm.shuttle_trips["player_2"] = {}, func() -> void: farm.shuttle_trips.erase("player_2")],
		"in a cave": [func() -> void: at[0] = SceneSwitcher.TUNNELS_SCENE, func() -> void: at[0] = SceneSwitcher.FARM_SCENE],
		"while the host has them elsewhere": [func() -> void: farm.player_places["player_2"] = [ZoneDepth.ZONE, 0], func() -> void: farm.player_places["player_2"] = [ZonePresence.FARM, 0]],
		"on the way out": [func() -> void: scenes._leaving = true, func() -> void: scenes._leaving = false],
	}
	for what: String in cases:
		(cases[what][0] as Callable).call()
		if problem == "" and goes.call():
			problem = "Nobody is taken back in %s" % what
		(cases[what][1] as Callable).call()
		if problem == "" and not goes.call():
			problem = "After '%s' it is as before" % what
	at[0] = SceneSwitcher.DOME_SCENE
	farm.player_places["player_2"] = [ZonePresence.DOME, 0]
	if problem == "" and not goes.call():
		problem = "From the dome"
	farm.rover_zone = ZoneDepth.ZONE
	if problem == "" and goes.call():
		problem = "In the dome with the rover on a trip they may be on it"
	CoopBeds.in_bed.assign(beds)
	CoopWalkers.riding = riding
	scenes.free()
	session.free()
	farm.free()
	return problem


## The picker is for a friend who comes for the first time, not over the farm in the middle of a day.
func test_the_way_back_in_does_not_open_the_picker() -> String:
	var held: Array = [FarmCommands.guest, GameState.local_player_id, GameState.player_loadouts, PickerUI.offer_next, CoopScenes._note, CoopScenes._way_back,
		CoopScenes._leaving, CoopScenes._farm_address, GameClock.paused, GameClock.seconds_per_day]
	var title: Control = TitleScript.new()
	title.ask = func(_address: String) -> String: return ""
	(Engine.get_main_loop() as SceneTree).root.add_child(title)
	title.set_process(false)
	FarmCommands.guest = true
	GameState.local_player_id = "player_2"
	GameState.player_loadouts = {}
	var offered: Array[bool] = []
	for tries: int in [0, 1]:
		title._tries = tries
		title._on_farm_ready()
		offered.append(PickerUI.offer_next)
	title.free()
	FarmCommands.guest = held[0]
	GameState.local_player_id = held[1]
	GameState.player_loadouts = held[2]
	PickerUI.offer_next = held[3]
	CoopScenes._note = held[4]
	CoopScenes._way_back = held[5]
	CoopScenes._leaving = held[6]
	CoopScenes._farm_address = held[7]
	GameClock.paused = held[8]
	GameClock.seconds_per_day = held[9]
	return "" if offered == ([true, false] as Array[bool]) else "Offered when joining, not on the way back: %s" % [offered]

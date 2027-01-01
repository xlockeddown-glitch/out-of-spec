extends RefCounted
## What the co-op screens say, and the title menu ending a guest's session.

const TitleScript: GDScript = preload("res://scripts/ui/title_menu.gd")


## clear_other_places is a no-op, but guest and the local id still follow the real farm.
class _QuietFarm extends Node:
	var local_player_id: String:
		get:
			return GameState.local_player_id
		set(value):
			GameState.local_player_id = value

	func clear_other_places() -> void:
		pass


class _QuietCommands extends Node:
	var _farm_node: Node
	var guest: bool:
		get:
			return FarmCommands.guest
		set(value):
			FarmCommands.guest = value
	var remote: Callable:
		get:
			return FarmCommands.remote
		set(value):
			FarmCommands.remote = value

	func _farm() -> Node:
		return _farm_node


## Host and leave forget every other player on the autoload farm. Point them at a
## stand-in so places, transit and shuttle trips stay, then put back what leave() clears anyway.
func _hold_coop() -> Dictionary:
	var farm := _QuietFarm.new()
	var commands := _QuietCommands.new()
	commands._farm_node = farm
	var held := {
		"farm": farm,
		"commands": commands,
		"old_commands": CoopSession.commands,
		"players": CoopSession.players.duplicate(),
		"places": GameState.player_places.duplicate(true),
		"transit": GameState._in_transit.duplicate(true),
		"trips": GameState.shuttle_trips.duplicate(true),
		"own_id": CoopSession._own_id,
		"guest": FarmCommands.guest,
		"local": GameState.local_player_id,
		"ack": ZonePresence._acknowledged.duplicate(true),
		"latest": ZonePresence._latest.duplicate(true),
		"sending": ZonePresence._sending,
		"session": ZonePresence._session,
	}
	CoopSession.commands = commands
	return held


func _release_coop(held: Dictionary) -> void:
	CoopSession.leave()
	CoopSession.commands = held["old_commands"]
	(held["commands"] as Node).free()
	(held["farm"] as Node).free()
	CoopSession.players.assign(held["players"])
	GameState.player_places = held["places"]
	GameState._in_transit = held["transit"]
	GameState.shuttle_trips = held["trips"]
	CoopSession._own_id = str(held["own_id"])
	FarmCommands.guest = bool(held["guest"])
	GameState.local_player_id = str(held["local"])
	ZonePresence._acknowledged = held["ack"]
	ZonePresence._latest = held["latest"]
	ZonePresence._sending = bool(held["sending"])
	ZonePresence._session = int(held["session"])


func test_the_strip_says_who_is_in() -> String:
	var nobody: Array[String] = []
	var alone: Array[String] = ["player_1"]
	var both: Array[String] = ["player_1", "player_2"]
	var got: Array[String] = [CoopUI.strip_text(nobody, "player_1", false, false),
		CoopUI.strip_text(alone, "player_1", true, false), CoopUI.strip_text(both, "player_2", false, false)]
	if got[0] != "" or not "WAITING" in got[1] or not "2 PLAYERS, YOU ARE PLAYER 2" in got[2]:
		return "Got %s" % [got]
	if not "TOO BIG" in CoopUI.strip_text(both, "player_1", true, true):
		return "The host must hear that the farm is not shared any more"
	var none_in_bed: Array[String] = []
	if not "PLAYER 1 IS DRIVING" in CoopUI.strip_text(both, "player_2", false, false, none_in_bed, "player_1") \
			or "DRIVING" in CoopUI.strip_text(both, "player_1", true, false, none_in_bed, "player_1"):
		return "The strip must say who else drives"
	var who: String = CoopUI.players_text(both, "player_2")
	return "" if who == "PLAYER 1  HOST\nPLAYER 2  YOU" else "Got %s" % who


func test_the_host_is_told_its_addresses() -> String:
	var two: String = CoopUI.host_text(24711, ["172.17.0.1", "192.168.1.5"])
	var none: String = CoopUI.host_text(24711, [])
	if not "port 24711" in two or not "no network" in none:
		return "Got %s and %s" % [two, none]
	if " or " in two.split("\n")[1] or two.find("192.168.1.5") > two.find("172.17.0.1"):
		return "Addresses must be labelled, LAN first, not joined with 'or': %s" % two
	for address: String in CoopUI.local_addresses():
		if not address.is_valid_ip_address() or address.begins_with("127."):
			return "Not an address to share: %s" % address
	return ""


func test_addresses_are_labelled_by_kind() -> String:
	var want: Dictionary = {"192.168.1.5": "local network", "10.0.0.2": "local network", "100.101.2.3": "VPN", "172.20.0.1": "virtual", "192.168.56.1": "virtual"}
	for address: String in want:
		if not str(want[address]) in CoopUI.address_label(address):
			return "%s is %s, not %s" % [address, CoopUI.address_label(address), want[address]]
	return ""


func test_the_public_address_is_shown_or_explained() -> String:
	var found: String = CoopUI.host_text(24711, ["192.168.1.5"], "203.0.113.9")
	var missing: String = CoopUI.host_text(24711, ["192.168.1.5"])
	if not "203.0.113.9" in found or "what is my IP" in found:
		return "Found address text wrong: %s" % found
	if not "what is my IP" in missing:
		return "Fallback how-to missing: %s" % missing
	if CoopUI.parse_public_ip("93.184.216.34\n") != "93.184.216.34" or CoopUI.parse_public_ip("<html>") != "" or CoopUI.parse_public_ip("::1") != "":
		return "The lookup answer is not checked"
	return ""


func test_the_lookup_answer_is_checked_strictly() -> String:
	for bad: String in ["", "<html>", "::1", "10.0.0.2", "192.168.1.5", "127.0.0.1", "0.0.0.0", "1.2.3", "1.2.3.4.5", "a.b.c.d", "1.2.3.-4", "255.255.255.255", "203.0.113.9 x", "203.0.113.9", "169.254.1.2", "198.18.0.1", "+1.2.3.4", "1.2.3.4444", "224.0.0.1"]:
		if CoopUI.parse_public_ip(bad) != "":
			return "Accepted %s" % bad
	if CoopUI.address_label("172.15.0.1") != "other" or CoopUI.address_label("172.32.0.1") != "other":
		return "Only 172.16 to 172.31 are private"
	return ""


func test_the_public_address_is_kept_only_while_hosting_and_current() -> String:
	var ui := CoopUI.new()
	var first: bool = ui._accept_public_ip("93.184.216.34", ui._lookup_id, false)
	var empty_ok: bool = ui._public_ip == ""
	var stale: bool = ui._accept_public_ip("93.184.216.34", ui._lookup_id - 1, true)
	var blank: bool = ui._accept_public_ip("", ui._lookup_id, true)
	var good: bool = ui._accept_public_ip("93.184.216.34", ui._lookup_id, true)
	var kept: String = ui._public_ip
	ui.free()
	if first or stale or blank or not empty_ok:
		return "An address was kept when not hosting, stale or blank"
	return "" if good and kept == "93.184.216.34" else "The current answer while hosting was dropped"


func test_the_address_list_is_capped_and_says_so() -> String:
	var many: PackedStringArray = ["192.168.1.2", "10.0.0.2", "10.0.0.3", "10.0.0.4", "172.20.0.1"]
	var text: String = CoopUI.host_text(24711, many)
	if not "and 1 more" in text:
		return "Hidden addresses not mentioned: %s" % text
	if CoopUI.address_rank("172.20.0.1") != 2 or CoopUI.address_rank("100.100.0.1") != 1 or CoopUI.address_rank("10.0.0.2") != 0:
		return "Ranking wrong"
	return ""


func test_the_bed_line_says_what_happens_once_friends_join() -> String:
	var waiting: String = CoopUI.bed_text(false, true)
	var together: String = CoopUI.bed_text(true, true)
	if not "Once friends join" in waiting or not "now" in waiting:
		return "Waiting-for-friends bed text: %s" % waiting
	if "Once friends join" in together or not "everyone is in bed" in together:
		return "Together bed text: %s" % together
	return ""


func test_the_solo_roster_names_the_rover() -> String:
	var line: String = CoopUI.players_text(["player_1"], "player_1", {}, false, null, "rover_1")
	return "" if line == "PLAYER 1  HOST  YOU  ROVER 1" else "Got %s" % line


func test_the_title_menu_ends_a_guest_s_session() -> String:
	var paused: bool = GameClock.paused
	var speed: float = GameClock.seconds_per_day
	var held: Dictionary = _hold_coop()
	var own_id: String = GameState.local_player_id
	CoopSession._own_id = own_id
	GameState.local_player_id = "player_2"
	FarmCommands.guest = true
	GameClock.seconds_per_day = 5.0
	CoopScenes._note = "Why."
	var title: Control = TitleScript.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(title)
	var problem: String = ""
	if FarmCommands.guest or GameState.local_player_id != own_id or not GameClock.paused or GameClock.seconds_per_day != GameClock.DEFAULT_SECONDS_PER_DAY:
		problem = "Still a guest, or the host's clock"
	elif title._note.text != "Why." or CoopScenes.take_note() != "":
		problem = "It must say why, once: %s" % title._note.text
	else:
		title._show_join()
		title._address.text = "not an address"
		title._on_join()
		if title._join_button.disabled or title._note.text == "":
			problem = "A bad address must be refused, and another tried"
	title.free()
	GameClock.paused = paused
	GameClock.seconds_per_day = speed
	_release_coop(held)
	return problem


## The panel's text, its height, why host() failed, and the other player shown while hosting.
## The globals are put back on every return.
func _panel_about(hosting: bool, guest: bool, problem: String) -> Array:
	var held: Dictionary = _hold_coop()
	var ui := CoopUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	var host_problem: String = ""
	var other: String = ""
	if hosting:
		# Port 0 is the free port the other co-op tests bind, so a taken default port is not a failure.
		CoopSession.leave()
		host_problem = CoopSession.host(0, "127.0.0.1")
		if host_problem == "":
			other = "player_8" if GameState.local_player_id == "player_9" else "player_9"
			CoopSession.players.append(other)
	FarmCommands.guest = guest
	ui.open()
	ui._problem = problem
	ui._refresh()
	var parts: Array[Label] = [ui._about, ui._night]
	if ui._who.is_visible_in_tree():
		parts.append(ui._who)
	var text: String = "\n".join(parts.map(func(part: Label) -> String: return part.text))
	var font: Font = ui._about.get_theme_font(&"font")
	var size: int = ui._about.get_theme_font_size(&"font_size")
	var height: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, CoopUI.PANEL_WIDTH - 120.0, size).y
	ui.get_parent().remove_child(ui)
	ui.free()
	_release_coop(held)
	return [text, height, host_problem, other]


func test_the_panel_says_where_to_join_unless_a_guest() -> String:
	var join: String = CoopUI.JOIN_LINE % CoopUI.JOIN_BUTTON
	var cases: Dictionary = {
		"not hosting": [false, false, ""], "hosting": [true, false, ""],
		"a problem": [false, false, "The port is taken."],
	}
	for label: String in cases:
		var args: Array = cases[label]
		var got: Array = _panel_about(args[0], args[1], args[2])
		var text: String = got[0]
		if label == "hosting":
			if str(got[2]) != "":
				return "Hosting failed, so this would be the solo panel: %s" % got[2]
			var who: String = str(got[3]).replace("_", " ").to_upper()
			if not "Hosting on UDP port" in text or not who in text:
				return "The host panel does not name the port and the other player: %s" % text
		if not join in text:
			return "%s: the join line is missing: %s" % [label, text]
		if label == "a problem" and not "The port is taken." in text:
			return "The problem was lost: %s" % text
		# The title and the buttons take about 250 px of the 720 the screen has.
		if float(got[1]) > 720.0 - 250.0:
			return "%s: the text is %s px tall and will not fit 1280x720." % [label, got[1]]
	var guest: Array = _panel_about(false, true, "")
	if "title screen" in str(guest[0]):
		return "A guest must not be told to join from the title screen: %s" % guest[0]
	return ""


func test_the_join_words_are_the_title_menu_s_button() -> String:
	var held: Dictionary = _hold_coop()
	var paused: bool = GameClock.paused
	var speed: float = GameClock.seconds_per_day
	var offer_next: bool = PickerUI.offer_next
	var note: String = CoopScenes._note
	var leaving: bool = CoopScenes._leaving
	var title: Control = TitleScript.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(title)
	var words: Array[String] = []
	for button: Node in title.find_children("*", "Button", true, false):
		words.append((button as Button).text)
	title.free()
	GameClock.paused = paused
	GameClock.seconds_per_day = speed
	PickerUI.offer_next = offer_next
	CoopScenes._note = note
	CoopScenes._leaving = leaving
	_release_coop(held)
	if not CoopUI.JOIN_BUTTON in words:
		return "The title menu has no button called '%s': %s" % [CoopUI.JOIN_BUTTON, words]
	return ""


## The title menu as after a cut connection to `address`, with every ask counted.
func _cut_off_title(address: String, asked: Array[String]) -> Control:
	CoopScenes._note = ""
	CoopScenes._leaving = false
	CoopScenes.joined_at(address)
	CoopScenes._note_lost()
	var title: Control = TitleScript.new()
	title.ask = func(to: String) -> String:
		asked.append(to)
		return ""
	(Engine.get_main_loop() as SceneTree).root.add_child(title)
	title.set_process(false)
	return title


## Runs `check` with the co-op globals, the clock and the menu's note put back after.
func _with_title(check: Callable) -> String:
	var held: Dictionary = _hold_coop()
	var paused: bool = GameClock.paused
	var speed: float = GameClock.seconds_per_day
	var offer_next: bool = PickerUI.offer_next
	var note: String = CoopScenes._note
	var leaving: bool = CoopScenes._leaving
	var problem: String = check.call()
	GameClock.paused = paused
	GameClock.seconds_per_day = speed
	PickerUI.offer_next = offer_next
	CoopScenes.take_way_back()
	CoopScenes._note = note
	CoopScenes._leaving = leaving
	DirAccess.remove_absolute(CoopAddresses.path)
	_release_coop(held)
	return problem


func test_a_cut_off_guest_is_asked_back_three_times() -> String:
	return _with_title(func() -> String:
		var asked: Array[String] = []
		var title: Control = _cut_off_title("203.0.113.7", asked)
		var problem: String = ""
		if asked != (["203.0.113.7"] as Array[String]) or not title._rejoin_buttons.visible or title._main_buttons.visible:
			problem = "The first try is at once: %s" % [asked]
		for reason: String in ["here", "", "here"]:
			title._on_refused(CoopSession.REASONS.get(reason, CoopSession.NO_HOST))
			title._process(TitleScript.REJOIN_WAIT_S - 0.5)
			if problem == "" and asked.size() < TitleScript.REJOIN_TRIES and not "Trying again in 1 s" in title._note.text:
				problem = "It must say when it tries again: %s" % title._note.text
			title._process(0.6)
		title._process(60.0)
		if problem == "" and (asked.size() != TitleScript.REJOIN_TRIES or not "Tried 3 times" in title._note.text or not title._main_buttons.visible or title._rejoin_buttons.visible):
			problem = "It must stop after %d and say so: %s, %s" % [TitleScript.REJOIN_TRIES, asked, title._note.text]
		var again: Button = title._main_buttons.get_child(0)
		if problem == "" and again.text != TitleScript.BACK_BUTTON:
			problem = "The way back must stay on the menu"
		again.pressed.emit()
		if problem == "" and asked.size() != TitleScript.REJOIN_TRIES + 1:
			problem = "And ask again"
		title.free()
		return problem)


func test_the_reason_stays_while_the_way_back_is_tried() -> String:
	return _with_title(func() -> String:
		var asked: Array[String] = []
		var title: Control = _cut_off_title("203.0.113.7", asked)
		var problem: String = ""
		if not CoopScenes.ENDED in title._note.text or not "try 1 of" in title._note.text:
			problem = "The first try must still say why: %s" % title._note.text
		title._on_refused(CoopSession.REASONS["here"])
		if problem == "" and not CoopScenes.ENDED in title._note.text:
			problem = "The wait must still say why: %s" % title._note.text
		title._process(TitleScript.REJOIN_WAIT_S + 0.1)
		if problem == "" and (asked.size() != 2 or not CoopScenes.ENDED in title._note.text):
			problem = "The next try must still say why: %s" % title._note.text
		title.free()
		return problem)


func test_the_way_back_can_be_stopped() -> String:
	return _with_title(func() -> String:
		var asked: Array[String] = []
		var title: Control = _cut_off_title("203.0.113.7", asked)
		title._on_refused(CoopSession.NO_HOST)
		(title._rejoin_buttons.get_child(0) as Button).pressed.emit()
		title._process(60.0)
		var problem: String = "" if asked.size() == 1 and title._main_buttons.visible else "Nothing is asked after STOP: %s" % [asked]
		for reason: String in ["full", "version"]:
			asked.clear()
			title._start_rejoin()
			title._on_refused(CoopSession.REASONS[reason])
			title._process(60.0)
			if problem == "" and (asked.size() != 1 or title._note.text != CoopSession.REASONS[reason]):
				problem = "'%s' won't change by asking again: %s" % [reason, asked]
		title.free()
		return problem)


func test_cancel_stops_rejoining_and_backs_out_of_new_and_join() -> String:
	return _with_title(func() -> String:
		var asked: Array[String] = []
		var title: Control = _cut_off_title("203.0.113.7", asked)
		var back := InputEventJoypadButton.new()
		back.button_index = JOY_BUTTON_B
		back.pressed = true
		title._on_refused(CoopSession.NO_HOST)
		title._unhandled_input(back)
		title._process(60.0)
		var stopped: bool = asked.size() == 1 and title._main_buttons.visible and title._tries == 0
		# Show the confirmation without starting a farm when the test has no save.
		title._main_buttons.hide()
		title._confirm_buttons.show()
		title._unhandled_input(back)
		var backed: bool = title._main_buttons.visible and not title._confirm_buttons.visible
		title._show_join()
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.pressed = true
		title.get_viewport().push_input(esc)
		var left: bool = title._main_buttons.visible and not title._join_buttons.visible
		title.free()
		return "" if stopped and backed and left else "Cancel failed on reconnect, new or join: %s." % [[stopped, backed, left]])


func test_leaving_on_purpose_is_not_undone() -> String:
	return _with_title(func() -> String:
		for left: String in ["left", "stopped"]:
			CoopScenes.joined_at("203.0.113.7")
			CoopScenes._leaving = left == "left"
			CoopScenes._note = "" if left == "left" else "The host's farm is too big to share."
			CoopScenes._note_lost()
			var way: String = CoopScenes.take_way_back()
			if way != "":
				return "A guest who %s must not be taken back" % left
		CoopScenes._leaving = false
		CoopScenes._note = ""
		var title: Control = TitleScript.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(title)
		var problem: String = "" if title._tries == 0 and title._main_buttons.visible else "Nothing to go back to"
		title.free()
		return problem)


func test_the_join_box_starts_with_the_last_farm() -> String:
	return _with_title(func() -> String:
		var title: Control = TitleScript.new()
		title.ask = func(_to: String) -> String: return ""
		(Engine.get_main_loop() as SceneTree).root.add_child(title)
		title._show_join()
		var empty: String = title._address.text
		title._address.text = " 203.0.113.8 "
		title._on_join()
		var typed: PackedStringArray = CoopAddresses.recent()
		title._on_joined()
		title._address.text = "203.0.113.9"
		title._set_joining(false)
		title._on_join()
		title._on_joined()
		title.free()
		title = TitleScript.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(title)
		title._show_join()
		var first: String = title._address.text
		var picks: Array[Node] = title._recent.get_children()
		(picks[-1] as Button).pressed.emit()
		var picked: String = title._address.text
		title.free()
		if empty != "" or not typed.is_empty():
			return "Only an address that let the player in is kept: %s" % [typed]
		return "" if first == "203.0.113.9" and picks.size() == 2 and picked == "203.0.113.8" else "Got %s, %d, %s" % [first, picks.size(), picked])


## A pad player with no keyboard: A on the address box, digits and dots, DONE, then A joins.
func test_a_controller_types_the_address() -> String:
	return _with_title(func() -> String:
		var asked: Array[String] = []
		var title: Control = TitleScript.new()
		title.ask = func(to: String) -> String:
			asked.append(to)
			return ""
		(Engine.get_main_loop() as SceneTree).root.add_child(title)
		title._show_join()
		var pad := func(index: JoyButton) -> void:
			for pressed: bool in [true, false]:
				var event := InputEventJoypadButton.new()
				event.button_index = index
				event.pressed = pressed
				Input.parse_input_event(event)
				Input.flush_buffered_events()
		pad.call(JOY_BUTTON_A)
		var keys := title.get_node_or_null(^"PadKeyboard") as PadKeyboard
		if keys == null or not keys.visible:
			title.free()
			return "A on the address box must put keys on screen"
		var problem: String = "" if keys.current_token() == "1" else "The keys start at 1, not '%s'" % keys.current_token()
		pad.call(JOY_BUTTON_A)  # 1
		pad.call(JOY_BUTTON_DPAD_RIGHT)
		pad.call(JOY_BUTTON_A)  # 2
		pad.call(JOY_BUTTON_B)  # takes the 2 back
		pad.call(JOY_BUTTON_DPAD_DOWN)
		pad.call(JOY_BUTTON_DPAD_DOWN)
		pad.call(JOY_BUTTON_DPAD_DOWN)
		pad.call(JOY_BUTTON_DPAD_LEFT)
		pad.call(JOY_BUTTON_A)  # .
		pad.call(JOY_BUTTON_DPAD_RIGHT)
		pad.call(JOY_BUTTON_A)  # 0
		var typed: String = keys.text()
		pad.call(JOY_BUTTON_START)  # done
		var focus: Control = title.get_viewport().gui_get_focus_owner()
		var box: String = title._address.text
		var shut: bool = not keys.visible
		var on_join: bool = focus == title._join_button
		pad.call(JOY_BUTTON_A)
		title.free()
		if problem != "":
			return problem
		if typed != "1.0" or box != "1.0" or not shut or not on_join:
			return "Typed '%s', box '%s', closed %s, focus on JOIN %s" % [typed, box, shut, on_join]
		return "" if asked.size() == 1 and asked[0] == "1.0" else "A on JOIN asked %s" % [asked])

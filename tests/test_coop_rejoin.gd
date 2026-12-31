extends "res://tests/coop_net.gd"
## Coming back to a friend's farm after the connection was cut, and never by
## pushing out a guest whose game still answers.


## Its game stops dead: nothing is sent, not even a goodbye.
func _cut(guest: Node) -> void:
	_sessions.erase(guest)


func _end(cut: Array[Node], problem: String) -> String:
	_sessions.append_array(cut)
	return _finish(problem)


## Another game with the same player's file.
func _same_player(guest: Node) -> Node:
	var session: Node = _session()
	session.profile._key = guest.profile.card()["key"]
	return session


## Asks once, and waits for the answer.
func _ask_in(session: Node, host: Node) -> bool:
	_log = _log.filter(func(entry: Array) -> bool: return entry[0] != session.get_instance_id())
	session.join(LOCAL, host.port())
	_until(func() -> bool: return _got(session, "joined") or _got(session, "refused"))
	if not session.is_guest():
		session.leave()
	return session.is_guest()


func _let_quiet(host: Node, player_id: String) -> bool:
	return _until(func() -> bool:
		for id: int in host._links:
			if host._links[id]["player"] == player_id:
				return host._links[id]["quiet"] >= host.quiet_ms
		return false)


func test_a_cut_off_guest_is_let_back_in_as_the_same_player() -> String:
	var host: Node = _host()
	host.quiet_ms = 400
	var farm: Node = host.commands.state
	var first: Node = _guest(host)
	var other: Node = _guest(host)
	farm.player_skill_xp["player_2"] = { "calibration": 120 }
	var rover: String = farm.rover_for("player_2")
	var known: Dictionary = farm.guest_ids.duplicate()
	_cut(first)
	var cut: Array[Node] = [first]
	var back: Node = _same_player(first)
	if not _let_quiet(host, "player_2") or not _ask_in(back, host):
		return _end(cut, "A quiet link must make way: %s" % [_log])
	if not _got(back, "joined", "player_2") or host.players.count("player_2") != 1 or host.players.size() != 3:
		return _end(cut, "The same player, in once: %s" % [host.players])
	if farm.player_skill_xp["player_2"] != { "calibration": 120 } or farm.rover_for("player_2") != rover or farm.guest_ids != known:
		return _end(cut, "The same skills, rover and place in the farm's list")
	if not _until(func() -> bool: return _got(other, "player_left", "player_2") and _got(other, "player_joined", "player_2")) or not other.is_guest():
		return _end(cut, "The others hear it, and stay: %s" % [_log])
	farm.player_places["player_2"] = [ZonePresence.DOME, 0]
	var got: Array = _request(back, &"calibrate_at_bench", [GameStateScript.HYGROMETER_ID])
	var days: float = GameClock.elapsed_days
	_until(func() -> bool: return not got.is_empty())
	GameClock.elapsed_days = days
	if got.is_empty() or got[0].get("performed_by", "") != "player_2":
		return _end(cut, "And play goes on, got %s" % [got])
	# The old game wakes up. It is out, and it can't take the place back.
	_sessions.append(first)
	if not _until(func() -> bool: return _got(first, "lost")):
		return _finish("The old game must hear that it is out")
	first.leave()
	return _finish("" if not _ask_in(first, host) and back.is_guest() and host.players.count("player_2") == 1 else "Two games must not push each other out")


func test_a_cut_off_guest_comes_back_to_a_full_farm() -> String:
	var host: Node = _host()
	host.quiet_ms = 400
	var first: Node = _guest(host)
	_guest(host)
	_guest(host)
	var back: Node = _same_player(first)
	var stranger: Node = _session()
	if _ask_in(back, host) or not _got(back, "refused", SessionScript.REASONS["here"]):
		return _finish("Before the link is quiet it is 'here', which is worth asking again, not 'full': %s" % [_log])
	_cut(first)
	var cut: Array[Node] = [first]
	_let_quiet(host, "player_2")
	if _ask_in(stranger, host) or not _got(stranger, "refused", SessionScript.REASONS["full"]) or host.players.size() != 4:
		return _end(cut, "Someone else must not get a cut-off guest's place")
	return _end(cut, "" if _ask_in(back, host) and _got(back, "joined", "player_2") and host.players.size() == 4 else "Their own place is kept for them: %s" % [_log])


## The real limits and the real transport, for longer than QUIET_MS: a guest who
## does nothing at all, while a second game with the same key asks over and over.
func test_an_idle_guest_is_never_pushed_out() -> String:
	var host: Node = _host()
	var idle: Node = _guest(host)
	var twin: Node = _same_player(idle)
	var end: int = Time.get_ticks_msec() + SessionScript.QUIET_MS + 1500
	var longest: int = 0
	var asked: int = 0
	while Time.get_ticks_msec() < end:
		if _ask_in(twin, host):
			return _finish("An idle guest was pushed out")
		asked += 1
		var next: int = Time.get_ticks_msec() + 100
		_until(func() -> bool: return Time.get_ticks_msec() >= next)
		for id: int in host._links:
			if host._links[id]["player"] == "player_2":
				longest = maxi(longest, host._links[id]["quiet"])
		longest = maxi(longest, idle._host_link["quiet"])
	if not idle.is_guest() or _got(idle, "lost") or host.players != ["player_1", "player_2"] or _got(host, "player_left") or asked < 10:
		return _finish("The idle guest must notice nothing, after %d asks: %s" % [asked, host.players])
	return _finish("" if longest <= SessionScript.PULSE_MS + 500 else "A good link stood still for %d ms, too near QUIET_MS" % longest)


func test_a_host_that_stood_still_blames_no_guest() -> String:
	var host: Node = _host()
	host.quiet_ms = 1000
	var idle: Node = _guest(host)
	var twin: ENetMultiplayerPeer = _stranger(host, false)
	_until(func() -> bool: return host._links.size() == 2)
	twin.put_packet(var_to_bytes([SessionScript.HELLO, SessionScript.PROTOCOL, idle.profile.card()["key"], {}, ProfileScript.no_record()]))
	twin.poll()
	OS.delay_msec(1500)
	host.poll()
	var answered: bool = _until(func() -> bool: return twin.get_available_packet_count() > 0)
	var answer: Variant = bytes_to_var(twin.get_packet()) if answered else null
	return _finish("" if answer == [SessionScript.REFUSED, "here"] and idle.is_guest() and host.players == ["player_1", "player_2"] else "Got %s, %s" % [answer, host.players])


## The guest's own side: it hears nothing from the host any more.
func test_a_guest_notices_a_host_gone_quiet() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	guest.host_quiet_ms = 1000
	# Its own game stood still: that is no word on the host.
	OS.delay_msec(1500)
	guest.poll()
	if not guest.is_guest():
		return _finish("A guest that stood still itself must not blame the host")
	var started: int = Time.get_ticks_msec()
	_cut(host)
	var noticed: bool = _until(func() -> bool: return _got(guest, "lost"))
	var took: int = Time.get_ticks_msec() - started
	_sessions.append(host)
	return _finish("" if noticed and guest.commands.guest and took >= 900 else "It must be lost once the host is quiet, took %d ms: %s" % [took, _log])


func test_any_word_from_a_guest_ends_the_quiet() -> String:
	var host: Node = _host()
	_guest(host)
	var id: int = host._links.keys()[0]
	host._links[id]["quiet"] = SessionScript.QUIET_MS * 2
	host._host_read(id, var_to_bytes([SessionScript.COMMAND, 1, "no_such_action", []]), Time.get_ticks_msec(), true)
	return _finish("" if host._links[id]["quiet"] == 0 else "It was heard")


func test_the_waits_outlast_the_quiet() -> String:
	var title: GDScript = load("res://scripts/ui/title_menu.gd")
	if (title.REJOIN_TRIES - 1) * title.REJOIN_WAIT_S * 1000.0 <= SessionScript.QUIET_MS:
		return "The last try must come after the host can have given the old link up"
	if SessionScript.HOST_QUIET_MS <= SessionScript.QUIET_MS:
		return "The host must have given the link up when its guest asks to come back"
	return "" if SessionScript.QUIET_MS >= SessionScript.PULSE_MS + 2000 else "QUIET_MS is too near what a good link does"


func test_the_last_addresses_are_kept_on_this_pc_only() -> String:
	var held: String = CoopAddresses.path
	CoopAddresses.path = "user://test_coop_addresses.cfg"
	DirAccess.remove_absolute(CoopAddresses.path)
	var none: String = CoopAddresses.latest()
	for address: String in ["203.0.113.1", "203.0.113.2", "not an address", "", "203.0.113.3", "203.0.113.4", "203.0.113.3"]:
		CoopAddresses.remember(address)
	var kept: PackedStringArray = CoopAddresses.recent()
	var file := ConfigFile.new()
	file.set_value(CoopAddresses.SECTION, CoopAddresses.KEY, ["x", 5, "::1", "[b]", "::1"])
	file.save(CoopAddresses.path)
	var edited: PackedStringArray = CoopAddresses.recent()
	file.set_value(CoopAddresses.SECTION, CoopAddresses.KEY, "203.0.113.1")
	file.save(CoopAddresses.path)
	var broken: PackedStringArray = CoopAddresses.recent()
	DirAccess.remove_absolute(CoopAddresses.path)
	CoopAddresses.path = held
	if none != "" or kept != PackedStringArray(["203.0.113.3", "203.0.113.4", "203.0.113.2"]):
		return "The last few, the latest first, each once: got %s" % [kept]
	return "" if edited == PackedStringArray(["::1"]) and broken.is_empty() else "Only real addresses are taken from the file: %s, %s" % [edited, broken]


func test_everyone_hears_who_comes_and_goes() -> String:
	var host: Node = _host()
	var scenes: Node = load("res://scripts/autoload/CoopScenes.gd").new()
	scenes.start(host, host.commands.state)
	var said: Array[String] = []
	host.commands.state.phone_message.connect(func(text: String) -> void: said.append(text))
	var guest: Node = _guest(host)
	guest.leave()
	_until(func() -> bool: return host.players.size() == 1)
	scenes.free()
	return _finish("" if said == (["PLAYER 2 joined.", "PLAYER 2 left."] as Array[String]) else "Got %s" % [said])

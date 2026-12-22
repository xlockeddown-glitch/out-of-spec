extends "res://tests/coop_net.gd"
## Watching a mini-game: the entry, what the host takes, the grade and its clearing,
## nothing sent alone, a leaver dropped and the label's words. Display only: no
## score or save is touched.

const WatchScript: GDScript = preload("res://scripts/autoload/CoopWatch.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const ENTRY: Array = ["set_the_zero", "cal_bench", 0.5, "", false]

var _made: Array[Node] = []


## The parts of CoopSession that CoopWatch uses, counting what it sends.
class FakeSession:
	extends Node
	signal watched(player_id: String, entry: Array)
	signal watchers_told(entries: Dictionary)
	signal player_left(player_id: String)
	signal joined(player_id: String)
	var players: Array[String] = ["player_1"]
	var guest: bool = false
	var hosting: bool = false
	var told: Array = []
	var said: Array = []
	var refused: Array = []

	func is_hosting() -> bool:
		return hosting

	func _farm_commands() -> Node:
		return self

	func watch(entry: Array, reliable: bool = false) -> void:
		said.append([entry.duplicate(), reliable])

	func tell_watchers(entries: Dictionary, reliable: bool = false) -> void:
		told.append([entries.duplicate(true), reliable])

	func note_refusal(player_id: String, _what: String, _now: int = 0) -> void:
		refused.append(player_id)


## What a game gives CoopWatch.
class FakeGame:
	extends Node
	signal finished(score: int)
	var practice: bool = false
	var meter: float = 0.0

	func watch_meter() -> float:
		return meter


func _fake(players: Array[String], hosting: bool, guest: bool) -> FakeSession:
	var session := FakeSession.new()
	session.players = players
	session.hosting = hosting
	session.guest = guest
	_made.append(session)
	return session


func _watch(session: Node, state: Node = null) -> Node:
	var watch: Node = WatchScript.new()
	if state == null:
		state = GameStateScript.new()
		_made.append(state)
	watch.start(session, state)
	_made.append(watch)
	return watch


func _game(practice: bool = false) -> FakeGame:
	var game := FakeGame.new()
	game.practice = practice
	_made.append(game)
	return game


func _end_with(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	return _finish(problem)


func test_a_guests_report_reaches_the_host_and_the_others() -> String:
	var host: Node = _host()
	var first: Node = _guest(host)
	var second: Node = _guest(host)
	var mine: Node = _watch(host, host.commands.state)
	var one: Node = _watch(first, first.commands.state)
	var two: Node = _watch(second, second.commands.state)
	if not host.players.has("player_3"):
		return _end_with("Two guests must be in")
	mine.entries["player_1"] = ENTRY.duplicate()
	first.watch(["set_the_zero", "cal_bench", 7.5, "", false])
	if not _until(func() -> bool: return mine.entries.has("player_2")):
		return _end_with("The host must keep the guest's entry")
	if mine.entries["player_2"][2] != 1.0:
		return _end_with("The meter must be clamped to 0..1, got %s" % [mine.entries["player_2"]])
	mine.tick(Time.get_ticks_msec())
	if not _until(func() -> bool: return two.entries.has("player_2") and two.entries.has("player_1")):
		return _end_with("The other guest must be told who plays what, got %s" % [two.entries])
	if not _until(func() -> bool: return one.entries.has("player_1")):
		return _end_with("The first guest must be told too")
	if two.entries["player_2"][2] != 1.0 or one.entries.has("player_3") or one.entries.has("player_2") and one.entries["player_2"][2] != 1.0:
		return _end_with("The told entry carries the clamped meter, and nobody plays at the third's seat")
	first.watch(["set_the_zero", "cal_bench", 0.25, "FINE", false], true)
	if not _until(func() -> bool: return mine.entries["player_2"][3] == "FINE"):
		return _end_with("A grade may go reliably")
	return _end_with("")


func test_the_host_refuses_what_is_not_a_watch_entry() -> String:
	var session: FakeSession = _fake(["player_1", "player_2"], true, false)
	var watch: Node = _watch(session)
	var bad: Array = [
		["no_such_game", "cal_bench", 0.5, "", false],
		["set_the_zero", "the_moon", 0.5, "", false],
		["set_the_zero", "cal_bench", NAN, "", false],
		["set_the_zero", "cal_bench", 0.5, "G".repeat(CoopSession.MAX_TEXT + 1), false],
		["set_the_zero", "cal_bench", 0.5, "PAINT", false],
		["set_the_zero", "cal_bench", 0.5, "FINE", true],
		["set_the_zero", "relay", 0.5, "", false],
		["", "relay", 0.5, "", false],
		["", "", 0.5, "", false],
	]
	for entry: Array in bad:
		watch._on_watched("player_2", entry, 1000)
	if not watch.entries.is_empty():
		return _end_with("None of those may be kept, got %s" % [watch.entries])
	watch._on_watched("player_9", ENTRY, 1000)
	if watch.entries.has("player_9") or not watch.entries.is_empty():
		return _end_with("A player the host does not have is refused")
	watch._on_watched("player_1", ENTRY, 1000)
	if watch.entries.has("player_1"):
		return _end_with("Nobody may speak for the host")
	if session.refused.size() != bad.size() + 2:
		return _end_with("Each refusal is noted, got %d" % session.refused.size())
	watch._on_watched("player_2", ["set_the_zero", "cal_bench", -3.0, "", true], 1000)
	if watch.entries["player_2"] != ["set_the_zero", "cal_bench", 0.0, "", true]:
		return _end_with("A low meter is clamped to 0, got %s" % [watch.entries["player_2"]])
	if WatchScript.is_shape(["set_the_zero", "cal_bench", 1, "", false]) or WatchScript.is_shape(["a"]) or WatchScript.is_shape("x"):
		return _end_with("An int meter or a short entry is the wrong shape")
	return _end_with("")


func test_a_finished_game_becomes_a_grade_that_clears() -> String:
	var session: FakeSession = _fake(["player_1"], false, false)
	var watch: Node = _watch(session)
	var game: FakeGame = _game()
	watch.begin(game, "hold_the_reading")
	if watch.entries["player_1"] != ["hold_the_reading", "cal_bench", 0.0, "", false]:
		return _end_with("The entry starts at the bench, got %s" % [watch.entries["player_1"]])
	game.meter = 0.52
	watch.tick(Time.get_ticks_msec())
	if absf(watch.entries["player_1"][2] - 0.5) > 0.001:
		return _end_with("The meter follows the game in steps, got %s" % [watch.entries["player_1"][2]])
	game.finished.emit(97)
	if watch.entries["player_1"][3] != "REFERENCE" or watch.entries["player_1"][2] != 1.0:
		return _end_with("A grade lands, got %s" % [watch.entries["player_1"]])
	watch.tick(Time.get_ticks_msec())
	if not watch.entries.has("player_1"):
		return _end_with("The grade stays a while")
	watch.tick(Time.get_ticks_msec() + WatchScript.CLEAR_MS + 50)
	if not watch.entries.is_empty():
		return _end_with("The grade must clear after CLEAR_MS")
	var skipped: FakeGame = _game()
	watch.begin(skipped, "thread_the_spool")
	if watch.entries["player_1"][1] != "relay":
		return _end_with("The spool is at the relay")
	skipped.finished.emit(MinigameScore.SKIPPED)
	if watch.entries["player_1"][3] != "skipped":
		return _end_with("A skip shows skipped")
	var practice: FakeGame = _game(true)
	watch.begin(practice, "torque_to_spec")
	if watch.entries["player_1"] != ["torque_to_spec", "bram_bay", 0.0, "", true]:
		return _end_with("A practice round is shown, marked as practice")
	practice.finished.emit(80)
	return _end_with("" if watch.entries.is_empty() else "A practice round has no grade and just goes")


func test_the_host_clears_a_guests_grade_and_a_silent_guest() -> String:
	var session: FakeSession = _fake(["player_1", "player_2"], true, false)
	var watch: Node = _watch(session)
	watch._on_watched("player_2", ["set_the_zero", "cal_bench", 1.0, "GOOD", false], 1000)
	watch.tick(1000 + WatchScript.CLEAR_MS - 1)
	if not watch.entries.has("player_2"):
		return _end_with("The grade is kept until CLEAR_MS")
	watch.tick(1000 + WatchScript.CLEAR_MS + 1)
	if watch.entries.has("player_2"):
		return _end_with("The host clears the grade")
	watch._on_watched("player_2", ENTRY, 2000)
	watch.tick(2000 + WatchScript.SILENT_MS + 1)
	return _end_with("" if not watch.entries.has("player_2") else "A guest silent too long is dropped")


func test_alone_nothing_is_sent() -> String:
	var session: FakeSession = _fake(["player_1"], false, false)
	var watch: Node = _watch(session)
	var game: FakeGame = _game()
	watch.begin(game, "set_the_zero")
	for ms: int in [0, 100, 2000, 4000]:
		game.meter = ms / 4000.0
		watch.tick(ms)
	game.finished.emit(90)
	watch.tick(5000)
	var hosting: FakeSession = _fake(["player_1"], true, false)
	var host_watch: Node = _watch(hosting)
	host_watch.begin(_game(), "set_the_zero")
	host_watch.tick(0)
	host_watch.tick(3000)
	if not session.said.is_empty() or not session.told.is_empty() or not hosting.told.is_empty() or not hosting.said.is_empty():
		return _end_with("Alone, or a host with nobody else, sends nothing")
	return _end_with("")


func test_the_host_tells_at_the_rates_and_a_grade_goes_reliably() -> String:
	var session: FakeSession = _fake(["player_1", "player_2"], true, false)
	var watch: Node = _watch(session)
	var game: FakeGame = _game()
	watch.begin(game, "set_the_zero")
	watch.tick(0)
	game.meter = 0.5
	watch.tick(50)
	watch.tick(100)
	if session.told.size() != 2:
		return _end_with("A moving meter is told every 100 ms, not faster, got %d" % session.told.size())
	watch.tick(600)
	watch.tick(900)
	if session.told.size() != 2:
		return _end_with("A still meter is told once a second")
	watch.tick(1100)
	if session.told.size() != 3:
		return _end_with("A still meter is told after a second, got %d" % session.told.size())
	if session.told[2][1]:
		return _end_with("A meter goes unreliably")
	game.finished.emit(70)
	watch.tick(1110)
	if session.told.size() != 4 or not session.told[3][1] or session.told[3][0]["player_1"][3] != "GOOD":
		return _end_with("A grade is told at once, reliably")
	return _end_with("")


func test_a_guest_tells_its_own_entry_and_clears_once() -> String:
	var session: FakeSession = _fake(["player_1", "player_2"], false, true)
	var state: Node = GameStateScript.new()
	state.local_player_id = "player_2"
	_made.append(state)
	var watch: Node = _watch(session, state)
	var base: int = Time.get_ticks_msec()
	watch.tick(base)
	if not session.said.is_empty():
		return _end_with("A guest with nothing to say says nothing")
	var game: FakeGame = _game()
	watch.begin(game, "fixed_points")
	watch.tick(base)
	game.meter = 0.25
	watch.tick(base + 100)
	game.finished.emit(100)
	watch.tick(base + 110)
	var last: Array = session.said.back()
	if session.said.size() != 3 or not last[1] or last[0][3] != "REFERENCE":
		return _end_with("A guest says its meter and then its grade reliably, got %s" % [session.said])
	watch.tick(base + 110 + WatchScript.CLEAR_MS + 1000)
	watch.tick(base + 110 + WatchScript.CLEAR_MS + 9000)
	if session.said.size() != 4 or session.said.back()[0][0] != "" or not session.said.back()[1]:
		return _end_with("A clear goes once, reliably, got %d messages" % session.said.size())
	session.watchers_told.emit({"player_1": ENTRY.duplicate()})
	return _end_with("" if watch.entries.has("player_1") else "A guest keeps what the host tells")


func test_a_leaving_player_is_dropped() -> String:
	var session: FakeSession = _fake(["player_1", "player_2", "player_3"], true, false)
	var watch: Node = _watch(session)
	watch._on_watched("player_2", ENTRY, 1000)
	watch._on_watched("player_3", ENTRY, 1000)
	session.player_left.emit("player_2")
	if watch.entries.has("player_2") or not watch.entries.has("player_3"):
		return _end_with("Only the one who left is dropped, got %s" % [watch.entries.keys()])
	session.players.erase("player_3")
	watch.tick(1500)
	return _end_with("" if watch.entries.is_empty() else "A player not in the session is dropped on the next tick")


func test_a_late_copy_of_a_cleared_grade_is_not_taken_again() -> String:
	var session: FakeSession = _fake(["player_1", "player_2"], true, false)
	var watch: Node = _watch(session)
	var graded: Array = ["set_the_zero", "cal_bench", 1.0, "FINE", false]
	watch._on_watched("player_2", graded, 1000)
	watch._on_watched("player_2", WatchScript.clear_entry(), 1500)
	watch._on_watched("player_2", graded, 1600)
	if watch.entries.has("player_2"):
		return _end_with("A grade that came after its clear must not come back")
	watch._on_watched("player_2", ENTRY, 2000)
	watch._on_watched("player_2", graded, 2100)
	if watch.entries["player_2"][3] != "FINE":
		return _end_with("A new round's grade is taken")
	watch.tick(2100 + WatchScript.CLEAR_MS + 1)
	watch._on_watched("player_2", graded, 2100 + WatchScript.CLEAR_MS + 100)
	if watch.entries.has("player_2"):
		return _end_with("A late copy after the host's own clear is not taken either")
	# The guest does not say a grade again once it said it reliably.
	var guest: FakeSession = _fake(["player_1", "player_2"], false, true)
	var state: Node = GameStateScript.new()
	state.local_player_id = "player_2"
	_made.append(state)
	var mine: Node = _watch(guest, state)
	var base: int = Time.get_ticks_msec()
	var game: FakeGame = _game()
	mine.begin(game, "set_the_zero")
	mine.tick(base)
	game.finished.emit(90)
	for i: int in 5:
		mine.tick(base + 1000 * (i + 1))
	var grades: int = 0
	for said: Array in guest.said:
		if said[0][3] != "":
			grades += 1
			if not said[1]:
				return _end_with("The grade goes reliably")
	return _end_with("" if grades == 1 else "The grade is said once, got %d" % grades)


func test_the_session_refuses_a_bad_watch_and_a_bad_watchers() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	var link: int = host._links.keys()[0]
	var now: int = Time.get_ticks_msec() + 100000
	var good: PackedByteArray = var_to_bytes([SessionScript.WATCH, ENTRY.duplicate()])
	if not host._host_read(link, good, now, false):
		return _end_with("A good WATCH is taken")
	for bad: Array in [["x"], ["", "cal_bench", 0.5, "", false, 1], ["set_the_zero", "cal_bench", 1, "", false]]:
		if host._host_read(link, var_to_bytes([SessionScript.WATCH, bad]), now, false):
			return _end_with("A WATCH of the wrong shape drops the peer: %s" % [bad])
	var told: Array = [
		{"player_1": WatchScript.clear_entry()},
		{"player_1": ["set_the_zero", "cal_bench", 5.0, "", false]},
		{"player_1": ["set_the_zero", "cal_bench", 1.0, "PAINT", false]},
		{"player_1": ["set_the_zero", "relay", 0.5, "", false]},
		{"player_1": ["nope", "cal_bench", 0.5, "", false]},
		{"player_1": ["set_the_zero", "cal_bench", NAN, "", false]},
	]
	for entries: Dictionary in told:
		if guest._guest_read(var_to_bytes([SessionScript.WATCHERS, entries])):
			return _end_with("A bad WATCHERS is rejected: %s" % [entries])
	var fine: Dictionary = {"player_1": ["set_the_zero", "cal_bench", 1.0, "FINE", false]}
	return _end_with("" if guest._guest_read(var_to_bytes([SessionScript.WATCHERS, fine])) else "A good WATCHERS is taken")


func test_a_freed_game_clears_the_own_entry() -> String:
	var session: FakeSession = _fake(["player_1"], false, false)
	var watch: Node = _watch(session)
	var game := FakeGame.new()
	watch.begin(game, "set_the_zero")
	game.free()
	watch.tick(Time.get_ticks_msec())
	return _end_with("" if watch.entries.is_empty() else "A game that is gone leaves no entry")


func test_the_protocol_is_56() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "The protocol is %d, not %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]


func test_the_label_words() -> String:
	var playing: String = WatchScript.label_text("SAM", ["set_the_zero", "cal_bench", 0.5, "", false])
	if playing != "SAM  [####----]":
		return "The bar is %s" % playing
	if WatchScript.label_text("SAM", ["set_the_zero", "cal_bench", 0.0, "", false]) != "SAM  [--------]":
		return "An empty bar"
	if WatchScript.label_text("SAM", ["set_the_zero", "cal_bench", 3.0, "", false]) != "SAM  [########]":
		return "A full bar, however high"
	if WatchScript.label_text("SAM", ["set_the_zero", "cal_bench", 0.25, "", true]) != "SAM  [##------] practice":
		return "A practice round says so"
	if WatchScript.label_text("SAM", ["set_the_zero", "cal_bench", 1.0, "FINE", false]) != "SAM  FINE":
		return "The grade line"
	if WatchScript.grade_text(96) != "REFERENCE" or WatchScript.grade_text(10) != "STANDARD" or WatchScript.grade_text(MinigameScore.SKIPPED) != "skipped":
		return "The grade text is the result line's"
	for id: String in WatchScript.GAMES:
		if not WatchScript.place_for(id) in WatchScript.PLACES:
			return "%s has no place" % id
	return ""

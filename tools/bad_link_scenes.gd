extends Node
## What two players do over a poor connection, in the game's real farm screen. The host's game leads and
## tells the friend's what to do next over a second line that is only the tool's and is never poor.
## What comes out is numbers and lines to read, not a pass or a fail.

const WAIT_MS: int = 60000
## A step this much longer than the speed explains is a jump on the screen.
const JUMP_M: float = 1.0

var options: Dictionary
var line: StreamPeerTCP
var relay := PacketPeerUDP.new()
var friend: String = ""

## What this screen shows moving, looked at each physics tick: name -> { node, at, metres, jumps, longest, far }.
var _watched: Dictionary = {}
var _lost_at: int = 0
var _least_room: float = 32.0
## The friend's own: the longest that nothing came from the host, and how long the sign for it was up, in ms.
var _longest_quiet: int = 0
var _signed_ms: float = 0.0
var _phone: Array[String] = []


func play(with_options: Dictionary) -> int:
	options = with_options
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_physics_process(true)
	CoopSession.lost.connect(func() -> void: _lost_at = Time.get_ticks_msec())
	GameState.phone_message.connect(func(text: String) -> void: _phone.append(text))
	CoopSession.player_left.connect(func(player: String) -> void: say("  (%s left at ms" % player, "%d)" % Time.get_ticks_msec()))
	return await _host() if options.has("host") else await _friend()


func _physics_process(delta: float) -> void:
	if options.has("rtt") and Engine.get_physics_frames() % 60 == 0:
		var links: Array = CoopSession._links.values().map(func(row: Dictionary) -> int: return row["quiet"])
		say("  %d quiet ms, trip" % Time.get_ticks_msec(), [links, CoopSession._host_link.get("quiet"), trip()])
	_longest_quiet = maxi(_longest_quiet, CoopSession.host_quiet_for())
	if CoopSession.host_quiet_for() >= HostWaitSign.AFTER_MS:
		_signed_ms += delta * 1000.0
	var end: ENetPacketPeer = _other_end()
	if end != null:
		_least_room = minf(_least_room, end.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE))
	for name: String in _watched:
		var row: Dictionary = _watched[name]
		var node: Variant = row["find"].call()
		if not is_instance_valid(node):
			row["at"] = null
			continue
		var at: Vector3 = node.global_position
		if row["at"] != null:
			var step: float = (at - (row["at"] as Vector3)).length()
			row["metres"] += step
			if step > JUMP_M + 10.0 * delta:
				row["jumps"] += 1
				row["longest"] = maxf(row["longest"], step)
			row["still_ms"] = 0 if step > 0.005 else row["still_ms"] + int(delta * 1000.0)
			row["longest_still_ms"] = maxi(row["longest_still_ms"], row["still_ms"])
		row["at"] = at


## ENet's own link to the other game, or null.
func _other_end() -> ENetPacketPeer:
	var enet := CoopSession._peer as ENetMultiplayerPeer
	if enet == null or enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return null
	if CoopSession.is_guest():
		return enet.get_peer(1)
	for id: int in CoopSession._links:
		if CoopSession._links[id]["player"] != "" and not CoopSession._links[id].get("gone", false):
			return enet.get_peer(id)
	return null


## How far ENet has closed the link down since the last look: 32 is open, 0 lets no pose through and one
## packet of the rest at a time.
func least_room() -> float:
	var out: float = _least_room
	_least_room = 32.0
	return out


## [longest quiet, how long the sign was up] on this screen since the last look, in ms.
func waited() -> Array:
	var out: Array = [_longest_quiet, int(_signed_ms)]
	_longest_quiet = 0
	_signed_ms = 0.0
	return out


## What ENet takes a trip there and back for, and how much it varies: a lost packet is sent again after the
## first and four of the second.
func trip() -> Array:
	var end: ENetPacketPeer = _other_end()
	return [] if end == null else [int(end.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)), int(end.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE))]


func watch(name: String, find: Callable) -> void:
	_watched[name] = { "find": find, "at": null, "metres": 0.0, "jumps": 0, "longest": 0.0, "still_ms": 0, "longest_still_ms": 0 }


func seen(name: String) -> String:
	var row: Dictionary = _watched[name]
	_watched.erase(name)
	return "%.0f m, %d jumps (longest %.1f m), stood still for %d ms at most" % [row["metres"], row["jumps"], row["longest"], row["longest_still_ms"]]


# --- What either game can be told -------------------------------------------------

func rover_of(player: String) -> Node3D:
	var farm: Node = get_tree().current_scene
	return farm.rover_node_for_id(GameState.rover_for(player)) if farm != null and farm.has_method(&"rover_node_for_id") else null


func body_of(player: String) -> Node3D:
	var farm: Node = get_tree().current_scene
	if farm == null or farm.get("_walkers") == null:
		return null
	return farm._walkers._own if player == GameState.local_player_id else farm._walkers._friends.get(player)


func start_watch(kind: String, player: String) -> bool:
	watch(kind, { "rover": rover_of, "body": body_of, "cave": cave_rover }[kind].bind(player))
	return true


## Holds keys for a while, turning now and then so that nobody drives into a wall for the whole time.
func hold(keys: Array, seconds: float) -> bool:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	for key: String in keys:
		Input.action_press(key)
	var from: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() < until:
		Input.action_release(&"rover_steer_left")
		if (Time.get_ticks_msec() - from) % 3000 > 1500:
			Input.action_press(&"rover_steer_left")
		await get_tree().process_frame
	for key: String in keys + ["rover_steer_left"]:
		Input.action_release(key)
	return true


func press(key: String) -> bool:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = key
		event.pressed = down
		Input.parse_input_event(event)
		await wait(0.1)
	return true


## Asks as a screen does. [answer, ms it took].
func ask(action: String, arguments: Array = []) -> Array:
	var from: int = Time.get_ticks_msec()
	var got: Variant = await FarmCommands.request(StringName(action), arguments)
	return [got, Time.get_ticks_msec() - from]


func wait(seconds: float) -> bool:
	await get_tree().create_timer(seconds).timeout
	return true


## Where this screen is and what it believes.
func state() -> Dictionary:
	var me: String = GameState.local_player_id
	var scene: Node = get_tree().current_scene
	return { "scene": scene.scene_file_path.get_file() if scene != null else "", "me": me, "in": CoopSession.is_guest() or CoopSession.is_hosting(),
		"on_foot": CoopWalkers.is_out(me), "riding": CoopWalkers.is_riding(me), "place": GameState.place_of(me), "day": GameClock.get_day_index(),
		"in_bed": CoopBeds.in_bed.duplicate(), "lost_at": _lost_at, "now": Time.get_ticks_msec(), "phone": _phone.slice(-3) }


func far_apart(player: String, at: Array) -> float:
	var node: Node3D = rover_of(player)
	return -1.0 if node == null else node.global_position.distance_to(Vector3(at[0], at[1], at[2]))


func rover_at(player: String) -> Array:
	var node: Node3D = rover_of(player)
	return [node.global_position.x, node.global_position.y, node.global_position.z] if node != null else [0.0, 0.0, 0.0]


func stock(piece: String) -> int:
	return GameState.decor_stock(piece)


func wait_until_in(seconds: float) -> bool:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		if CoopSync.has_farm() and CoopSession.is_guest() and not SceneSwitcher.is_busy() and get_tree().current_scene != null \
				and get_tree().current_scene.scene_file_path == SceneSwitcher.FARM_SCENE:
			return true
		await get_tree().process_frame
	return false


## Joins as the title menu does. "" or why not, and how long it took: the farm on the screen.
func join(port: int) -> Array:
	var from: int = Time.get_ticks_msec()
	SaveGame.farm_open = false
	GameClock.paused = false
	var refused: Array = []
	var note: Callable = func(why: String) -> void: refused.append(why)
	CoopSession.refused.connect(note)
	var why: String = CoopSession.join("127.0.0.1", port)
	while why == "" and refused.is_empty() and Time.get_ticks_msec() - from < 30000 and not CoopSync.has_farm():
		await get_tree().process_frame
	CoopSession.refused.disconnect(note)
	CoopScenes.joined_at("127.0.0.1")
	if why == "" and not refused.is_empty():
		why = refused[0]
	if why == "" and not await wait_until_in(20.0):
		why = "not in"
	return [why, Time.get_ticks_msec() - from]


# --- The friend's game ------------------------------------------------------------

func _friend() -> int:
	var ports: PackedStringArray = (await _read("ports")).split(" ")
	line = StreamPeerTCP.new()
	line.connect_to_host("127.0.0.1", int(ports[1]))
	line.set_no_delay(true)
	while true:
		await get_tree().process_frame
		line.poll()
		if line.get_status() in [StreamPeerTCP.STATUS_ERROR, StreamPeerTCP.STATUS_NONE]:
			return 0
		while line.get_status() == StreamPeerTCP.STATUS_CONNECTED and line.get_available_bytes() > 0:
			_do(line.get_var())  # several may be under way
	return 0


func _do(message: Array) -> void:
	var got: Variant = await callv(message[1], message[2])
	line.put_var([message[0], got])


func _read(name: String) -> String:
	var path: String = str(options["mail"]).path_join(name)
	while not FileAccess.file_exists(path):
		await get_tree().process_frame
	return FileAccess.get_file_as_string(path)


# --- The host's game --------------------------------------------------------------

var _number: int = 0
var _back: Dictionary = {}
var _port: int = 0


func _host() -> int:
	var problem: String = "no save"
	if DirAccess.copy_absolute(str(options["load"]), ProjectSettings.globalize_path(SaveGame.DEFAULT_PATH)) == OK:
		problem = SaveGame.continue_farm()
	if problem == "":
		GameClock.paused = false
		get_tree().change_scene_to_file(SceneSwitcher.FARM_SCENE)
		problem = CoopSession.host(0, "127.0.0.1")
	var server := TCPServer.new()
	if problem != "" or server.listen(0, "127.0.0.1") != OK:
		print("BAD LINK: could not host: ", problem)
		return 1
	var path: String = str(options["mail"]).path_join("ports")
	var note: FileAccess = FileAccess.open(path + ".part", FileAccess.WRITE)
	note.store_string("%d %d" % [CoopSession.port(), server.get_local_port()])
	note.close()
	DirAccess.rename_absolute(path + ".part", path)
	while not server.is_connection_available():
		await get_tree().process_frame
	line = server.take_connection()
	line.set_no_delay(true)
	var said: PackedStringArray = (await _read("link")).split(" ")
	_port = int(said[0])
	relay.connect_to_host("127.0.0.1", int(said[1]))
	say("friend in after", await there("join", [_port]))
	friend = CoopSession.players[1] if CoopSession.players.size() > 1 else ""
	await wait(4.0)  # the first seconds build the screen, also with no relay
	for scene: String in str(options.get("scenes", "drive")).split(","):
		if friend == "" or not CoopSession.players.has(friend):
			say("the friend is gone, back", await _come_back())
		await callv("scene_" + scene.get_slice(":", 0), [int(scene.get_slice(":", 1))] if ":" in scene else [])
		say("least room (0 to 32), host and friend", [least_room(), await there("least_room")])
		say("%s: longest quiet on the friend's screen and how long the sign was up, ms" % scene, await there("waited"))
	print("BAD LINK DONE")
	return 0


func _process(_delta: float) -> void:
	if line == null or not options.has("host"):
		return
	line.poll()
	while line.get_status() == StreamPeerTCP.STATUS_CONNECTED and line.get_available_bytes() > 0:
		var got: Array = line.get_var()
		_back[got[0]] = got[1]


func say(what: String, value: Variant = "") -> void:
	print("PLAY %s: %s" % [what, value])


func send(what: String, arguments: Array = []) -> int:
	_number += 1
	line.put_var([_number, what, arguments])
	return _number


func answer(number: int) -> Variant:
	var by: int = Time.get_ticks_msec() + WAIT_MS
	while not _back.has(number) and Time.get_ticks_msec() < by:
		await get_tree().process_frame
	var got: Variant = _back.get(number, "nothing came back")
	_back.erase(number)
	return got


func there(what: String, arguments: Array = []) -> Variant:
	return await answer(send(what, arguments))


func link(words: String) -> void:
	relay.put_packet(words.to_utf8_buffer())


func _come_back() -> Variant:
	for i: int in 6:
		var got: Array = await there("join", [_port])
		if got[0] == "":
			friend = CoopSession.players[-1]
			await wait(4.0)
			return "try %d, %d ms" % [i + 1, got[1]]
		say("  refused", got)
		await there("leave_first")
		await wait(2.0)
	return "never"


func leave_first() -> bool:
	CoopSession.leave()
	return true


# --- The scenes -------------------------------------------------------------------

## Each drives its own rover while the other looks on.
func scene_drive() -> void:
	var me: String = GameState.local_player_id
	for player: String in [friend, me]:
		start_watch("rover", player)
		await there("start_watch", ["rover", player])
		if player == friend:
			var held: int = send("hold", [["rover_forward"], 12.0])
			var apart: Array[float] = []
			for i: int in 11:
				await wait(1.0)
				apart.append(snappedf(far_apart(friend, await there("rover_at", [friend])), 0.1))
			await answer(held)
			say("friend drives, metres behind on the host's screen each second", apart)
		else:
			await hold(["rover_forward"], 12.0)
		await wait(2.0)
		say("%s drives, host's screen" % player, seen("rover"))
		say("%s drives, friend's screen" % player, await there("seen", ["rover"]))
		say("  apart in the end", snappedf(far_apart(player, await there("rover_at", [player])), 0.1))


## How long the friend waits for an answer: a press a second that changes nothing, and one that does.
func scene_answers() -> void:
	in_the_dome([friend])
	GameState.credits = 1000000
	var piece: String = _piece()
	var times: Array[int] = []
	var none: int = 0
	for i: int in 30:
		var got: Array = await there("ask", ["buy_decor", [piece]] if i % 2 == 0 else ["accept_job", [99, "gone"]])
		times.append(got[1])
		if options.has("rtt"):
			say("  %d ms; ENet's trip and spread, host and friend" % got[1], [trip(), await there("trip")])
		none += int("no answer" in str(got[0]))
		await wait(0.3)
	say("each", times)
	times.sort()
	say("answers", "%d, %d without one; middle %d ms, slowest tenth from %d ms, slowest %d ms" % [times.size(), none, times[times.size() / 2], times[int(times.size() * 0.9)], times[-1]])


## The friend gets out, walks and gets back in, with the keys.
func scene_walk() -> void:
	await there("press", ["get_out_in"])
	var from: int = Time.get_ticks_msec()
	while not CoopWalkers.is_out(friend) and Time.get_ticks_msec() - from < 12000:
		await get_tree().process_frame
	say("out on the host's side after ms", Time.get_ticks_msec() - from)
	await wait(1.0)
	start_watch("body", friend)
	await there("start_watch", ["body", friend])
	await there("hold", [["rover_forward"], 10.0])
	await wait(1.0)
	say("friend walks, host's screen", seen("body"))
	say("friend walks, friend's screen", await there("seen", ["body"]))
	say("  the friend says", await there("state"))
	say("  the host has the friend on foot", CoopWalkers.is_out(friend))


## Both to bed, and the friend is up again in the same second.
func scene_bed() -> void:
	var day: int = GameClock.get_day_index()
	for up: String in ["friend", "host"]:
		var first: int = send("ask", ["go_to_bed"])
		var mine: Array = await ask("go_to_bed")
		say("to bed: host", mine)
		var second: int = -1
		if up == "friend":
			say("to bed: friend", await answer(first))
			second = send("ask", ["get_up"])
		else:
			say("up: host", await ask("get_up"))
			say("to bed: friend", await answer(first))
		if second != -1:
			say("up: friend", await answer(second))
		await wait(2.0)
		say("%s got up: days gone by" % up, [GameClock.get_day_index() - day, "in bed", CoopBeds.in_bed, "friend's", await there("state")])
		if GameClock.get_day_index() == day:
			await ask("go_to_bed")
			await there("ask", ["go_to_bed"])
			await wait(2.0)
			say("both again: days gone by", [GameClock.get_day_index() - day, CoopBeds.in_bed])
		day = GameClock.get_day_index()


## The same thing at the same moment: a calibration, and the last of something.
func scene_same() -> void:
	in_the_dome([friend])
	in_the_dome([GameState.local_player_id])
	var before: int = GameState.cal_log.size()
	var id: String = str(GameState.sensors.keys()[0])
	var there_too: int = send("ask", ["calibrate_at_bench", [id]])
	var mine: Array = await ask("calibrate_at_bench", [id])
	var theirs: Array = await answer(there_too)
	say("same calibration: host", str(mine).left(200))
	say("same calibration: friend", str(theirs).left(200))
	say("  rows more in the log", GameState.cal_log.size() - before)
	var piece: String = _piece()
	GameState.decor_found[piece] = 1
	GameState.credits = int(House.piece(piece)["price"])  # enough for one
	there_too = send("ask", ["buy_decor", [piece]])
	mine = await ask("buy_decor", [piece])
	say("the last one, host and friend", [mine, await answer(there_too), "stock", GameState.decor_stock(piece), "credits", GameState.credits])


## Only the host's word on where they are: the screens stay on the farm.
func in_the_dome(who: Array) -> void:
	for player: String in who:
		GameState._set_place(player, ZonePresence.DOME, 0)


func _piece() -> String:
	for id: String in House.piece_ids():
		if str(House.piece(id).get("source", "")) == "shop":
			return id
	return ""


## The friend buys, the answer comes too late and the friend presses the same again.
func scene_twice() -> void:
	in_the_dome([friend])
	var piece: String = _piece()
	GameState.credits = 100000
	var had: int = GameState.decor_stock(piece)
	link("loss-down 100")  # the host hears it, and the answer doesn't get through
	var asked: int = send("ask", ["buy_decor", [piece]])
	await wait(8.5)
	link("loss-down 3")  # back, but ENet sends the answer again only a few seconds later
	say("first press", await answer(asked))
	var second: Array = await there("ask", ["buy_decor", [piece]])
	say("pressed again", second)
	await wait(3.0)
	say("bought", [GameState.decor_stock(piece) - had, "friend is in", CoopSession.players.has(friend), "friend sees", await there("stock", [piece])])


## Both in the lava tubes on its one rover, a floor down and up again. The friend drives, then the host.
func scene_cave() -> void:
	in_the_dome([GameState.local_player_id, friend])
	GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.4  # mid-morning: the caves are open
	await wait(1.0)
	var zone: String = GameState.TUNNELS_ZONE
	say("in: host, friend", [await ask("fast_travel", [zone]), await there("ask", ["fast_travel", [zone]])])
	var path: String = SceneSwitcher.scene_for_zone(zone)
	SceneSwitcher.go_to(path)
	await there("open", [path])
	await wait(5.0)
	for driver: String in [friend, GameState.local_player_id]:
		say("%s drives below" % driver, "")
		for down: bool in [true, false]:
			var depth: int = GameState.rover_depth + (1 if down else -1)
			await wait(1.0)
			await _park_below(ZoneDepth.descent_position(GameState.rover_depth, zone) if down else ZoneDepth.ascent_position())
			var from: int = Time.get_ticks_msec()
			var got: Array = await there("ask", ["change_depth", [depth]]) if driver == friend else await ask("change_depth", [depth])
			while (await there("cave_floor"))[0] != GameState.rover_depth and Time.get_ticks_msec() - from < 20000:
				await get_tree().process_frame
			say("  to floor %d" % depth, [got, "both screens there after ms", Time.get_ticks_msec() - from, "host", cave_floor(), "friend", await there("cave_floor")])
			await wait(2.0)
			start_watch("cave", "")
			await there("start_watch", ["cave", ""])
			if driver == friend:
				await there("hold", [["rover_forward"], 4.0])
			else:
				await hold(["rover_forward"], 4.0)
			await wait(1.5)
			say("  driving on floor %d, host's screen" % depth, seen("cave"))
			say("  driving on floor %d, friend's screen" % depth, await there("seen", ["cave"]))
	await wait(1.0)
	await _park_below(GameState.TUNNEL_EXIT)
	say("out: friend, host", [await there("ask", ["leave_zone"]), await ask("leave_zone")])
	say("  where they are", [GameState.place_of(friend), GameState.place_of(GameState.local_player_id), "rover's zone", GameState.rover_zone])
	SceneSwitcher.go_to(SceneSwitcher.FARM_SCENE)
	await there("open", [SceneSwitcher.FARM_SCENE])
	await wait(4.0)
	var day: int = GameClock.get_day_index()
	say("to bed", [await ask("go_to_bed"), await there("ask", ["go_to_bed"])])
	await wait(2.0)
	say("days gone by", [GameClock.get_day_index() - day, CoopBeds.in_bed])


## The host's screen moves a rover nobody drives, and says where it is.
func _park_below(at: Vector3) -> void:
	(cave_rover("") as Node3D).global_position = at
	await wait(1.0)


func open(path: String) -> bool:
	SceneSwitcher.go_to(path)
	while SceneSwitcher.is_busy() or get_tree().current_scene == null:
		await get_tree().process_frame
	return true


## [the floor this screen shows, the floor its farm says].
func cave_floor() -> Array:
	var scene: Node = get_tree().current_scene
	return [scene.get("_built_depth") if scene != null else null, GameState.rover_depth]


func cave_rover(_player: String) -> Node3D:
	var scene: Node = get_tree().current_scene
	return scene.get("_rover") if scene != null else null


## The link is gone for some seconds while the friend drives: "cut:4".
func scene_cut(seconds: int) -> void:
	if CoopWalkers.is_out(friend):
		await there("press", ["get_out_in"])
		await wait(2.0)
	start_watch("rover", friend)
	await there("start_watch", ["rover", friend])
	var driving: int = send("hold", [["rover_forward"], seconds + 5.0])
	await wait(2.0)
	link("gone %d" % seconds)
	await answer(driving)
	await wait(3.0)
	say("friend drives, gone for %d s, host's screen" % seconds, seen("rover"))
	say("friend drives, gone for %d s, friend's screen" % seconds, await there("seen", ["rover"]))
	say("  apart in the end", snappedf(far_apart(friend, await there("rover_at", [friend])), 0.1))


## What a gap costs the friend: "back:8". One press falls into it, and then come ten more, each as soon as
## the one before is answered. If the friend's game goes back in, or has to, that is by the real title menu.
## "stay:8" is the same with a friend who never goes back in by themselves.
func scene_back(seconds: int) -> void:
	await there("go_back", [true])
	await _gap_and_ten(seconds, "back")


func scene_stay(seconds: int) -> void:
	await there("go_back", [false])
	await _gap_and_ten(seconds, "stay")


func _gap_and_ten(seconds: int, word: String) -> void:
	await wait(3.0)
	link("gone %d" % seconds)
	var ends: int = Time.get_ticks_msec() + seconds * 1000
	await wait(1.0)
	send("ask", ["accept_job", [98, "gone"]])
	while Time.get_ticks_msec() < ends:
		await get_tree().process_frame
	var got: Variant = await there("ten")
	friend = CoopSession.players[1] if CoopSession.players.size() > 1 else ""
	say("%s, gone for %d s" % [word, seconds], got)


## Ten answered presses from now on. Ms from now to each answer, and what the way back did.
func ten() -> Dictionary:
	var from: int = Time.get_ticks_msec()
	var at: Array[int] = []
	var said: String = ""
	var refused: Array[String] = []
	var ways: Array[int] = [0]
	var note: Callable = func(why: String) -> void: refused.append("%s at %d" % [why, Time.get_ticks_msec() - from])
	var out: Callable = func() -> void: ways[0] += 1
	CoopSession.refused.connect(note)
	CoopSession.lost.connect(out)
	while at.size() < 10 and Time.get_ticks_msec() - from < 50000:
		if not await wait_until_in(1.0):
			continue
		var got: Array = await ask("accept_job", [100 + at.size(), "gone"])
		if "nswer" in str(got[0]) or "Still waiting" in str(got[0]) or "Not connected" in str(got[0]):
			await wait(0.1)  # not from the host: pressed again
		else:
			said = str(got[0])
			at.append(Time.get_ticks_msec() - from)
	CoopSession.refused.disconnect(note)
	CoopSession.lost.disconnect(out)
	return { "at": at, "times lost": ways[0], "refused": refused, "said": said, "place": state()["place"], "on foot": state()["on_foot"] }


## The way back in, over and over: "again:20". How long each took, and how often the host still held the
## old place because the goodbye was lost on the way.
func scene_again(times: int) -> void:
	var took: Array[int] = []
	var held: int = 0
	for i: int in times:
		var got: Array = await there("again")
		took.append(got[0])
		held += got[1]
		await wait(1.0)
	friend = CoopSession.players[1] if CoopSession.players.size() > 1 else ""
	say("back in, ms", took)
	say("the old place was still held", "%d times in %d" % [held, times])


## [ms until this screen is in the farm again, how often it was refused].
func again() -> Array:
	var refused: Array[int] = [0]
	var note: Callable = func(_why: String) -> void: refused[0] += 1
	CoopSession.refused.connect(note)
	var from: int = Time.get_ticks_msec()
	CoopScenes.go_back_in()
	await wait_until_in(40.0)
	CoopSession.refused.disconnect(note)
	return [Time.get_ticks_msec() - from, refused[0]]


func go_back(may: bool) -> bool:
	CoopScenes.set_process(may)
	return true


## The link is gone for some seconds while the friend walks: "gone:9".
func scene_gone(seconds: int) -> void:
	if not CoopWalkers.is_out(friend):
		await there("press", ["get_out_in"])
		await wait(3.0)
	say("--- gone for s", seconds)
	var from: int = Time.get_ticks_msec()
	start_watch("body", friend)
	await there("start_watch", ["body", friend])
	var walking: int = send("hold", [["rover_forward"], 3.0])
	link("gone %d" % seconds)
	var gone: Array = []
	var note: Callable = func(player: String) -> void: gone.append([player, Time.get_ticks_msec() - from])
	CoopSession.player_left.connect(note)
	await answer(walking)
	var asked: int = send("ask", ["accept_job", [99, "gone"]])  # nothing happens, but an answer comes
	await wait(float(seconds) - 3.0)
	say("host at the end of the gap", ["players", CoopSession.players, "on foot", CoopWalkers.is_out(friend)])
	say("a press during it", await answer(asked))
	await wait(5.0)
	CoopSession.player_left.disconnect(note)
	var now: Dictionary = await there("state")
	say("friend 5 s later", now)
	say("host 5 s later", ["players", CoopSession.players, "left at ms", gone, "on foot", CoopWalkers.is_out(friend), "drive", CoopRovers.driver(GameState.rover_for(friend))])
	say("friend's screen", await there("seen", ["body"]))
	seen("body")
	if not now["in"]:
		await wait(1.0)
		say("way back", await _come_back())

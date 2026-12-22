extends RefCounted
## The same farm with a guest: two games on one computer, joined over 127.0.0.1 as friends are.
## The guest's game asks, gets its answers and its copy of the farm the real way. What the guest does is
## decided in the host's game (it can read the farm and put the guest somewhere) and sent over a second
## line that is only the tool's. Each morning the guest's copy is held against the host's, field by field.

const WAIT_MS: int = 20000
const REJOIN_EVERY: int = 6
## The guest's copy may take this long to be right again. Over a poor connection it takes longer, and how
## long is in the report ("landed_ms").
const LAND_MS: int = 3000
const LAND_LINK_MS: int = 15000
## The guest's own, or never sent (FarmSync.OWN and what FarmSync.capture leaves out).
const NOT_COMPARED: Array[String] = ["seed_crop_id", "planting_offset_steps"]

var run: RefCounted
var tree: SceneTree
var line: StreamPeerTCP
var guest: RefCounted
var hands: Node

var compared: int = 0
var rejoined: int = 0
## How long each answer took to come back to the guest, and each morning's farm to be the host's again.
var answer_ms: Array[int] = []
var landed_ms: Array[int] = []


## The host's own commands take a moment each, so the two farmers' days run side by side.
class HostHands extends "res://tools/soak_commands.gd":
	func request(action: StringName, arguments: Array = []) -> Variant:
		await get_tree().process_frame
		return await super(action, arguments)


## Asks through the guest's game.
class GuestHands extends "res://tools/soak_commands.gd":
	var ask_there: Callable
	var scene: String = SceneSwitcher.FARM_SCENE
	func request(action: StringName, arguments: Array = []) -> Variant:
		var got: Variant = await ask_there.call({ "ask": action, "with": arguments, "scene": scene })
		return got["answer"] if got is Dictionary else "The guest's game gave no answer."


func play(with_run: RefCounted, kind: String) -> int:
	run = with_run
	tree = run.tree
	if run.options.has("host"):
		return await host(kind)
	return await join()


# --- The host ---------------------------------------------------------------------

func host(kind: String) -> int:
	var problem: String = run.open_farm()
	if problem != "":
		run.fault("farm did not open", problem)
		run.report()
		return 1
	run.commands = HostHands.new()
	tree.root.add_child(run.commands)
	run.farmer = run.make_farmer(GameState.local_player_id, kind)
	run.farmer.down_there = Callable()  # a host doesn't open a file with a friend in the farm
	CoopSession.commands = run.commands
	problem = CoopSession.host(0, "127.0.0.1")
	var server: TCPServer = TCPServer.new()
	if problem != "" or server.listen(0, "127.0.0.1") != OK:
		run.fault("could not host", problem)
		run.report()
		return 1
	var mail: String = str(run.options["mail"])
	var note: FileAccess = FileAccess.open(mail.path_join("ports.part"), FileAccess.WRITE)
	note.store_string("%d %d" % [CoopSession.port(), server.get_local_port()])
	note.close()
	DirAccess.rename_absolute(mail.path_join("ports.part"), mail.path_join("ports"))
	var by: int = Time.get_ticks_msec() + 60000
	while (not server.is_connection_available() or CoopSession.players.size() < 2) and Time.get_ticks_msec() < by:
		_keep_alive()
		await tree.process_frame
	if CoopSession.players.size() < 2:
		run.fault("the guest never got in", "%s" % [CoopSession.players])
		run.report()
		return 1
	line = server.take_connection()
	line.set_no_delay(true)
	hands = GuestHands.new()
	hands.ask_there = there
	tree.root.add_child(hands)
	guest = run.Farmer.new()
	guest.start(CoopSession.players[1], str(run.options.get("guest", kind)), hands, run.words, run.world_seed)
	guest.after = func(action: StringName, arguments: Array, _answer: Variant) -> void:
		run._doing = "the guest's %s%s" % [action, var_to_str(arguments).replace("\n", " ")]
		run.look_for_errors()
	guest.stand_at = run.farmer.stand_at
	guest.set_scene = func(path: String) -> void: hands.scene = path
	if run.options.has("late"):
		run.extra["lifted for the guest"] = run.Late.dress_player(guest.who)
	print("SOAK: %s is in." % guest.who)
	var last_day: int = GameClock.get_day_index() + run.days
	while GameClock.get_day_index() < last_day and CoopSession.players.size() > 1:
		await one_day(GameClock.get_day_index())
	if CoopSession.players.size() < 2:
		run.fault("the guest was cut off", "on day %d" % GameClock.get_day_index())
	await there({ "stop": true })
	run.extra["guest"] = { "farmer": guest.kind, "tally": guest.tally, "been": guest.been.keys(), "mornings_compared": compared, "came_back": rejoined,
		"link": str(run.options.get("link", "none")), "answer_ms": spread(answer_ms), "landed_ms": spread(landed_ms) }
	print("SOAK: answers %s; mornings landed %s" % [run.extra["guest"]["answer_ms"], run.extra["guest"]["landed_ms"]])
	run.report()
	return 0


## How many, the middle one, the slowest tenth and the slowest.
static func spread(times: Array[int]) -> Dictionary:
	if times.is_empty():
		return { "n": 0 }
	var sorted: Array[int] = times.duplicate()
	sorted.sort()
	return { "n": sorted.size(), "middle": sorted[sorted.size() / 2], "slow_tenth": sorted[int((sorted.size() - 1) * 0.9)], "slowest": sorted[-1] }


## Keeps the guest from running out of what only holds back real players: its ten commands a second
## and the five silent seconds after which a walker is back in the rover.
func _keep_alive() -> void:
	for id: int in CoopSession._links:
		CoopSession._links[id]["tokens"] = float(CoopSession.BURST)
	for player: String in CoopWalkers.out.keys() + CoopWalkers.in_area.keys():
		CoopWalkers._heard_at[player] = Time.get_ticks_msec()


## Sends `message` to the guest's game and waits for what comes back.
func there(message: Dictionary) -> Variant:
	line.put_var(message)
	var by: int = Time.get_ticks_msec() + WAIT_MS
	while Time.get_ticks_msec() < by:
		_keep_alive()
		await tree.process_frame
		line.poll()
		if line.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		if line.get_available_bytes() > 0:
			var got: Variant = line.get_var()
			for row: Dictionary in got.get("errors", []):
				run.fault("guest's " + str(row["kind"]), str(row["text"]), str(row["trace"]))
			if got.has("ms"):
				answer_ms.append(int(got["ms"]))
			if got.get("cut_off", false):
				run.fault("the guest's connection ended by itself", str(message).left(120))
			return got
	run.fault("the guest's game stopped answering", str(message).left(120))
	return null


func one_day(day: int) -> void:
	run.set_scene(SceneSwitcher.FARM_SCENE)
	run.farmer.trail.append("--- day %d" % day)
	guest.trail.append("--- day %d" % day)
	var busy: Array = [2]
	var live: Callable = func(who: RefCounted) -> void:
		await who.play_day(day)
		if GameClock.get_day_index() == day and not await who.to_bed():
			run.fault("could not go to bed", "%s: %s; at %s" % [who.who, who.tally.get(&"go_to_bed", [0, 0, "?"])[2], who.place()])
		busy[0] -= 1
	live.call(run.farmer)
	live.call(guest)
	while busy[0] > 0:
		await tree.process_frame
	var by: int = Time.get_ticks_msec() + 3000
	while GameClock.get_day_index() == day and Time.get_ticks_msec() < by:
		_keep_alive()
		await tree.process_frame
	if GameClock.get_day_index() == day:
		run.fault("both in bed and no morning", "in bed: %s, players: %s" % [CoopBeds.in_bed, CoopSession.players])
		GameClock.skip_to_next_morning()
	run._doing = "the morning"
	run.look_for_errors()
	run.morning(GameClock.get_day_index())
	await compare("the morning")
	if day % int(run.options.get("rejoin", REJOIN_EVERY)) == 0:
		if (await there({ "again": true })) is Dictionary:
			rejoined += 1
		await compare("the guest left and came back")


## The guest's farm against the host's. A copy on its way is given LAND_MS to land.
func compare(when: String) -> void:
	var rows: Array[String] = []
	var from: int = Time.get_ticks_msec()
	var by: int = from + (LAND_LINK_MS if run.options.has("link") else LAND_MS)
	while true:
		CoopSync.send_farm()
		var got: Variant = await there({ "farm": true })
		if not got is Dictionary:
			return
		rows = unlike(GameState.farm_to_dict(), got["farm"])
		if rows.is_empty() or Time.get_ticks_msec() > by:
			break
	compared += 1
	landed_ms.append(Time.get_ticks_msec() - from)
	for row: String in rows:
		run.fault("the guest sees another farm", "%s (after %s)" % [row, when])


## Where a guest's farm is not the host's, but for what is never sent or is the guest's own.
static func unlike(hosts: Dictionary, guests: Dictionary) -> Array[String]:
	var a: Dictionary = hosts.duplicate()
	var b: Dictionary = guests.duplicate()
	for field: String in NOT_COMPARED + a.keys().filter(func(key: String) -> bool: return key.ends_with("_secret")):
		a.erase(field)
		b.erase(field)
	return (load("res://tools/soak_checks.gd") as GDScript).differences(a, b, "", 12)


# --- The guest --------------------------------------------------------------------

var _cut_off: bool = false



func join() -> int:
	var ports: String = str(run.options["mail"]).path_join("ports")
	while not FileAccess.file_exists(ports):
		await tree.process_frame
	var said: PackedStringArray = FileAccess.get_file_as_string(ports).split(" ")
	if run.options.has("link"):  # in through tools/bad_link.py, which soak.sh has started
		ports = ports.get_base_dir().path_join("link")
		while not FileAccess.file_exists(ports):
			await tree.process_frame
		said[0] = FileAccess.get_file_as_string(ports).get_slice(" ", 0)
	CoopSession.lost.connect(func() -> void: _cut_off = true)
	SaveGame.farm_open = false
	GameClock.set_process(true)
	if not await _get_in(int(said[0])):
		print("SOAK: the guest never got in.")
		return 1
	line = StreamPeerTCP.new()
	line.connect_to_host("127.0.0.1", int(said[1]))
	line.set_no_delay(true)
	while true:
		await tree.process_frame
		line.poll()
		if line.get_status() in [StreamPeerTCP.STATUS_ERROR, StreamPeerTCP.STATUS_NONE]:
			return 0
		if line.get_status() != StreamPeerTCP.STATUS_CONNECTED or line.get_available_bytes() == 0:
			continue
		var message: Dictionary = line.get_var()
		var out: Dictionary = {}
		if message.has("ask"):
			run.set_scene(message["scene"])
			var from: int = Time.get_ticks_msec()
			out["answer"] = await _ask(StringName(message["ask"]), message["with"])
			out["ms"] = Time.get_ticks_msec() - from
		elif message.has("farm"):
			out["farm"] = GameState.farm_to_dict()
		elif message.has("again"):
			CoopSession.leave()
			for i: int in 30:
				await tree.process_frame
			out["in"] = await _get_in(int(said[0]))
		out["errors"] = _errors()
		out["cut_off"] = _cut_off
		_cut_off = false
		line.put_var(out)
		if message.has("stop"):
			for i: int in 30:
				await tree.process_frame
			print("SOAK GUEST DONE")
			return 0
	return 0


## Joins, lets the game open the real farm screen as it does for a friend, then goes back to the bare one.
func _get_in(port: int) -> bool:
	run.set_scene("")
	if CoopSession.join("127.0.0.1", port) != "":
		return false
	var by: int = Time.get_ticks_msec() + 30000
	while not CoopSync.has_farm() or SceneSwitcher.is_busy() or tree.current_scene == run.stage:
		if Time.get_ticks_msec() > by:
			return false
		await tree.process_frame
	for i: int in 40:
		await tree.process_frame
	run.set_scene(SceneSwitcher.FARM_SCENE)
	return true


func _ask(action: StringName, arguments: Array) -> Variant:
	var answer: Variant = await FarmCommands.request(action, arguments)
	if run.Farmer.did(answer):  # what the screen does next
		match action:
			&"get_out_of_rover":
				CoopWalkers.went_out(arguments[0], arguments[1])
			&"get_into_rover":
				CoopWalkers.went_in()
	return answer


func _errors() -> Array:
	return run.errors.take().map(func(row: Dictionary) -> Dictionary:
		return { "kind": "script error" if row["script"] else ("game warning" if row["warning"] else "engine error"),
			"text": "%s (%s)" % [row["text"], row["at"]], "trace": "; ".join(row["trace"]) })

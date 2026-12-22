extends "res://tests/coop_net.gd"
## Friends on a moon's deck: who is told where a moon walker stands, what the host takes,
## when one goes, and what each of the four hubs draws. The autoloads are put back.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"
const THIRD: String = "player_3"
const HUBS: Dictionary[String, String] = {
	Shuttle.PHOBOS: "res://scenes/phobos_hub.tscn", Shuttle.DEIMOS: "res://scenes/deimos_hub.tscn",
	Shuttle.BELT: "res://scenes/belt_hub.tscn", Shuttle.OUTER_MOONS: "res://scenes/moon_hub.tscn" }

var _made: Array[Node] = []


func _walkers(session: Node) -> Node:
	var state: Node = session.commands.state
	var rovers: Node = RoversScript.new()
	rovers.start(session, state)
	for i: int in 3:
		var rover_id: String = "rover_1" if i == 0 else "rover_player_%d" % (i + 1)
		state.rover_transforms[rover_id] = Transform3D.IDENTITY
		state.rover_owners[rover_id] = "player_%d" % (i + 1)
	var walkers: Node = WalkersScript.new()
	walkers.start(session, state, rovers)
	_made.append_array([walkers, rovers])
	return walkers


func _end_with(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	return _finish(problem)


## The walkers of a host and two guests, everyone on `moon`.
func _three(moon: String) -> Array[Node]:
	var host: Node = _host()
	var all: Array[Node] = [_walkers(host)]
	for i: int in 2:
		all.append(_walkers(_guest(host)))
	for player_id: String in [HOST, GUEST, THIRD]:
		all[0].farm.player_places[player_id] = [moon, 0]
	return all


func _said(x: float, z: float, moon: String, y: float = 0.0, speed: float = 4.0) -> Array:
	return [x, y, z, 0.0, speed, WalkersScript.moon_tag(moon)]


func _pose(walkers: Node, player_id: String) -> Array:
	return walkers.on_moon[player_id]["pose"] if walkers.on_moon.has(player_id) else []


## True once `walkers` hears of `player_id` at `x`, with the host's word going out.
func _hears(host: Node, walkers: Node, player_id: String, x: float) -> bool:
	return _until(func() -> bool:
		host.tick(Time.get_ticks_msec())
		var pose: Array = _pose(walkers, player_id)
		return not pose.is_empty() and is_equal_approx(pose[0], x))


func _hears_no(host: Node, walkers: Node, player_id: String) -> bool:
	return _until(func() -> bool:
		host.tick(Time.get_ticks_msec())
		return not walkers.on_moon.has(player_id))


func test_each_hears_the_others_on_all_four_moons() -> String:
	for moon: String in HUBS:
		var all: Array[Node] = _three(moon)
		all[1].moon_moved(moon, Vector3(3.0, 1.2, -4.0), 0.5, 4.0)
		if not _hears(all[0], all[0], GUEST, 3.0) or not _hears(all[0], all[2], GUEST, 3.0):
			return _end_with("%s: a guest is heard by the host and by a third player" % moon)
		if _pose(all[2], GUEST) != _pose(all[0], GUEST) or not is_equal_approx(_pose(all[2], GUEST)[1], 1.2) or not all[2].moon_poses(moon).has(GUEST):
			return _end_with("%s: as they stand, off the ground too, on that moon: %s" % [moon, all[2].on_moon])
		all[0].moon_moved(moon, Vector3(-2.0, 0.0, 5.0), 0.0, 0.0)
		all[2].moon_moved(moon, Vector3(7.0, 0.0, 5.0), 0.0, 0.0)
		if not _hears(all[0], all[1], HOST, -2.0) or not _hears(all[0], all[1], THIRD, 7.0) or not _hears(all[0], all[2], HOST, -2.0):
			return _end_with("%s: and back, from the host and from the third" % moon)
		if all[1].on_moon.has(GUEST) or all[2].on_moon.has(THIRD):
			return _end_with("%s: nobody hears of themselves" % moon)
		for walkers: Node in all:
			if not walkers.out.is_empty() or not walkers.in_zone.is_empty() or not walkers.in_area.is_empty():
				return _end_with("%s: a moon walker is in no other table" % moon)
		_end_with("")
	return ""


func test_the_farm_and_the_moons_do_not_see_each_other() -> String:
	var all: Array[Node] = _three(Shuttle.PHOBOS)
	all[0].farm.player_places[THIRD] = [ZonePresence.FARM, 0]
	all[0].farm.player_places[HOST] = [Shuttle.DEIMOS, 0]
	all[0].stand(THIRD, Vector3(3.0, 0.0, -4.0))
	all[0].moon_moved(Shuttle.DEIMOS, Vector3(1.0, 0.0, 1.0), 0.0, 0.0)
	all[1].moon_moved(Shuttle.PHOBOS, Vector3(3.0, 0.0, -4.0), 0.0, 0.0)
	if not _hears(all[0], all[2], GUEST, 3.0) or not _hears(all[0], all[1], HOST, 1.0):
		return _end_with("Both are heard first")
	for walkers: Node in all:
		if walkers.out.has(GUEST) or walkers.out.has(HOST) or walkers.on_moon.has(THIRD):
			return _end_with("The farm's walkers and the moons' are apart")
		if walkers.moon_poses(Shuttle.PHOBOS).has(HOST) or walkers.moon_poses(Shuttle.DEIMOS).has(GUEST):
			return _end_with("So are two moons")
	return _end_with("" if all[1].out.has(THIRD) else "The farm's walker is still told")


func test_who_flies_home_goes_below_or_drops_is_gone() -> String:
	var all: Array[Node] = _three(Shuttle.BELT)
	var host: Node = all[0]
	var start: Callable = func() -> bool:
		host.farm.player_places[GUEST] = [Shuttle.BELT, 0]
		for walkers: Node in all:
			walkers._sent_at = -WalkersScript.STILL_MS
		all[1].moon_moved(Shuttle.BELT, Vector3(3.0, 0.0, 4.0), 0.0, 0.0)
		return _hears(host, all[2], GUEST, 3.0)
	# The console and the 02:00 clock both put the player's place back to the farm.
	if not start.call():
		return _end_with("Seen first")
	host.farm.player_places[GUEST] = [ZonePresence.FARM, 0]
	if not _hears_no(host, all[2], GUEST):
		return _end_with("Home is off the deck")
	host._on_walked(GUEST, _said(3.0, 4.0, Shuttle.BELT))
	if host.on_moon.has(GUEST):
		return _end_with("A late pose does not put them back")
	# A hatch the host moves them through.
	if not start.call():
		return _end_with("Seen again")
	host.farm.player_places[GUEST] = [Shuttle.BELT, 1]
	if not _hears_no(host, all[2], GUEST):
		return _end_with("Below the hatch is off the deck")
	host._on_walked(GUEST, _said(3.0, 4.0, Shuttle.BELT))
	if host.on_moon.has(GUEST):
		return _end_with("Nor does one from the hatch")
	# A hatch the host does not hear of (the Phobos tunnel): silence, in a few seconds.
	if not start.call():
		return _end_with("Seen a third time")
	var now: int = host.on_moon[GUEST]["heard"]
	host.tick(now + WalkersScript.STILL_MS * 2)
	if not host.on_moon.has(GUEST):
		return _end_with("Two late words are not silence")
	host.tick(now + WalkersScript.MOON_SILENT_MS + 1)
	if host.on_moon.has(GUEST) or WalkersScript.MOON_SILENT_MS > 5000:
		return _end_with("Silence takes them off")
	# The host's own way below, then the dropped link.
	host.moon_moved(Shuttle.BELT, Vector3(1.0, 0.0, 1.0), 0.0, 0.0)
	host.moon_left()
	if host.on_moon.has(HOST) or not start.call():
		return _end_with("The host's own leaves at once")
	all[1].session.leave()
	return _end_with("" if _hears_no(host, all[2], GUEST) and not host.on_moon.has(GUEST) else "A dropped link takes them off")


func test_the_host_s_own_trip_home_takes_it_off() -> String:
	var all: Array[Node] = _three(Shuttle.PHOBOS)
	all[0].moon_moved(Shuttle.PHOBOS, Vector3(1.0, 0.0, 1.0), 0.0, 0.0)
	if not _hears(all[0], all[1], HOST, 1.0):
		return _end_with("Seen first")
	all[0].farm.player_places[HOST] = [ZonePresence.FARM, 0]
	if not _hears_no(all[0], all[1], HOST):
		return _end_with("Home is off the deck")
	all[0].moon_moved(Shuttle.PHOBOS, Vector3(1.0, 0.0, 1.0), 0.0, 0.0)
	if all[0].on_moon.has(HOST):
		return _end_with("The hub's last ticks do not put it back")
	all[0].on_moon[GUEST] = { "moon": Shuttle.PHOBOS, "pose": [0.0, 0.0, 0.0, 0.0, 0.0], "heard": 0 }
	all[0].forget()
	return _end_with("" if all[0].on_moon.is_empty() else "A load forgets the moons too")


func test_a_bad_pose_is_refused_and_the_guest_stays() -> String:
	var all: Array[Node] = _three(Shuttle.PHOBOS)
	var host: Node = all[0]
	var phobos: String = Shuttle.PHOBOS
	var edge: float = PhobosWalker.EDGE_M
	host._on_walked(GUEST, _said(edge + 1.0, 0.0, phobos), 1000)
	if host.on_moon.has(GUEST):
		return _end_with("The first pose is on the deck too")
	host._on_walked(GUEST, _said(0.0, 0.0, phobos), 1000)
	var bad: Dictionary = {
		"another moon": _said(0.5, 0.0, Shuttle.DEIMOS), "NaN": _said(NAN, 0.0, phobos), "infinite": _said(0.5, INF, phobos),
		"NaN height": _said(0.5, 0.0, phobos, NAN), "too fast": _said(0.5, 0.0, phobos, 0.0, WalkersScript.MOON_MPS + 0.5),
		"under the deck": _said(0.5, 0.0, phobos, -1.0), "over the station": _said(0.5, 0.0, phobos, 20.0),
	}
	for what: String in bad:
		host.session._noted_at.erase(GUEST)
		host._on_walked(GUEST, bad[what], 100000)
		if _pose(host, GUEST) != [0.0, 0.0, 0.0, 0.0, 4.0]:
			return _end_with("Refused: %s, got %s" % [what, _pose(host, GUEST)])
		if not host.session._noted_at.has(GUEST):
			return _end_with("And noted: %s" % what)
	host._on_walked(GUEST, _said(edge + 1.0, 0.0, phobos), 100000)
	for tag: Variant in ["zone:phobos:1", "zone:phobos", "zone:phobos:0:0", "zone:phobos:0 ", "zone:nowhere:0", "zone::0", "phobos", ""]:
		if host.moon_of_tag(tag) != "":
			return _end_with("Junk: '%s'" % tag)
		host._on_walked(GUEST, [0.5, 0.0, 0.0, 0.0, 4.0, tag], 100000)
	if _pose(host, GUEST)[0] != 0.0 or not host.in_area.is_empty() or not host.in_zone.is_empty() or not host.out.is_empty():
		return _end_with("Off the edge and junk tags change nothing anywhere")
	# Over the link nobody is dropped for any of them.
	for what: String in bad:
		all[1].session.walk(bad[what])
	all[1].session.walk(_said(0.25, 0.0, phobos))
	if not _until(func() -> bool: return _pose(host, GUEST)[0] == 0.25):
		return _end_with("A good one after them is taken")
	return _end_with("" if host.session.players.size() == 3 and all[1].session.is_guest() else "Nobody is dropped")


func test_no_farther_than_a_walk_and_a_refused_walker_is_taken_again() -> String:
	var all: Array[Node] = _three(Shuttle.PHOBOS)
	var host: Node = all[0]
	host._on_walked(GUEST, _said(0.0, 0.0, Shuttle.PHOBOS), 1000)
	host._on_walked(GUEST, _said(20.0, 0.0, Shuttle.PHOBOS), 1100)
	if _pose(host, GUEST)[0] != 0.0:
		return _end_with("20 m in 0.1 s is refused")
	# Late words that come all at once are taken: the burst, spent once.
	for step: int in 5:
		host._on_walked(GUEST, _said(0.25 * (step + 1), 0.0, Shuttle.PHOBOS), 1100)
	if _pose(host, GUEST)[0] != 1.25:
		return _end_with("Five late steps at once are taken, got %s" % [_pose(host, GUEST)])
	host._on_walked(GUEST, _said(5.0, 0.0, Shuttle.PHOBOS), 1100)
	if _pose(host, GUEST)[0] != 1.25:
		return _end_with("The burst is spent once")
	# The host never moves a moon walker, so standing where it was refused must heal.
	var now: int = 1100
	while now < 6000 and _pose(host, GUEST)[0] != 20.0:
		now += WalkersScript.STILL_MS
		host._on_walked(GUEST, _said(20.0, 0.0, Shuttle.PHOBOS, 0.0, 0.0), now)
	return _end_with("" if _pose(host, GUEST)[0] == 20.0 else "Taken once it could have walked there")


## A jump at a full run with the best meal, tick by tick, as the walker does it.
func test_an_honest_jump_is_taken_on_each_moon() -> String:
	for moon: String in HUBS:
		var all: Array[Node] = _three(moon)
		var pace: float = MoonGravity.speed_mps(moon) * 1.15
		var rise: float = MoonGravity.jump_mps(moon)
		var at := Vector3(-30.0, 0.0, 0.0)
		for step: int in 200:
			var now: int = 1000 + step * WalkersScript.MOVING_MS
			at.x += pace * 0.05
			at.y = maxf(at.y + rise * 0.05, 0.0)
			rise = MoonGravity.jump_mps(moon) if at.y == 0.0 else rise - MoonGravity.fall_mps2(moon) * 0.05
			all[0]._on_walked(GUEST, _said(at.x, at.z, moon, at.y, pace), now)
			if not is_equal_approx(_pose(all[0], GUEST)[0], at.x):
				return _end_with("%s: refused at %s after %d steps" % [moon, at, step])
		_end_with("")
	return ""


func test_a_moon_walker_still_uses_the_console_the_camp_and_the_shop() -> String:
	var asks: Dictionary = {
		Shuttle.PHOBOS: [[&"read_station_log", []], [&"shuttle_home", []]],
		Shuttle.DEIMOS: [[&"open_cache", []], [&"go_to_bed", []], [&"shuttle_home", []]],
		Shuttle.BELT: [[&"buy_zone_gear", [BeltHazards.SHIELDED_BAG]], [&"go_to_bed", []], [&"call_recovery_flight", []]],
		Shuttle.OUTER_MOONS: [[&"buy_heater", []], [&"log_dose_badge", []], [&"call_recovery_flight", []]],
	}
	for moon: String in asks:
		var all: Array[Node] = _three(moon)
		var host: Node = all[0]
		var commands: Node = host.session.commands
		commands.walkers = host
		host.farm.walkers_node = host
		for ask: Array in asks[moon]:
			host.farm.player_places[GUEST] = [moon, 0]
			host.farm.shuttle_trips[GUEST] = { "moon": moon, "ends_at": GameClock.elapsed_days + 5.0 }
			host._on_walked(GUEST, _said(1.0, 1.0, moon))
			if not host.on_moon.has(GUEST) or host.is_out(GUEST):
				return _end_with("%s: on the deck, and not `out`" % moon)
			var answer: String = str(commands.execute(GUEST, ask[0], ask[1]))
			if answer.contains(WalkersScript.REFUSAL):
				return _end_with("%s: %s is refused as if by a rover: %s" % [moon, ask[0], answer])
		_end_with("")
	return ""


func test_alone_nothing_is_sent_and_a_still_walker_speaks_now_and_then() -> String:
	var host: Node = _walkers(_host())
	host.farm.player_places[HOST] = [Shuttle.PHOBOS, 0]
	host.moon_moved(Shuttle.PHOBOS, Vector3.ZERO, 0.0, 0.0, 50000)
	host.tick(50000)
	if host._sent_at == 50000 or not host.on_moon.has(HOST):
		return _end_with("Alone, the host sends nothing")
	var guest: Node = _walkers(_guest(host.session))
	guest._sent_at = -WalkersScript.STILL_MS
	var sent: Array[int] = []
	for now: int in range(60000, 63000, 10):
		guest.moon_moved(Shuttle.PHOBOS, Vector3.ZERO, 0.0, 0.0, now)
		if guest._sent_at == now:
			sent.append(now)
	if sent != [60000, 61000, 62000]:
		return _end_with("A still one speaks once a second: %s" % [sent])
	sent.clear()
	for now: int in range(70000, 70200, 10):
		guest.moon_moved(Shuttle.PHOBOS, Vector3(now * 0.0001, 0.0, 0.0), 0.0, 4.0, now)
		if guest._sent_at == now:
			sent.append(now)
	return _end_with("" if sent == [70000, 70050, 70100, 70150] else "A moving one, every 50 ms: %s" % [sent])


## The rules of a build from before are still here for the zones: zone_of_tag and
## _zone_walked on the host, zone_of_tag and is_zone_tag on a guest.
func test_a_build_from_before_drops_the_tag_and_the_protocol_is_the_same() -> String:
	if SessionScript.PROTOCOL != ProtocolPin.EXPECTED:
		return "The tag rides in a pose's sixth place: no new protocol"
	var all: Array[Node] = _three(Shuttle.PHOBOS)
	for moon: String in HUBS:
		var pose: Array = _said(1.0, 1.0, moon)
		var tag: String = pose[5]
		if all[0].moon_of_tag(tag) != moon or tag.length() > SessionScript.MAX_TEXT or not all[0].is_pose(pose):
			return _end_with("%s: the tag is read, and fits a pose" % moon)
		if not all[0].is_zone_tag(tag) or not all[0].zone_of_tag(tag).is_empty() or WalkArea.get_area(tag) != null or moon in WalkersScript.WALK_ZONES:
			return _end_with("%s: before, it is a zone tag that names no walkable zone, and no area" % moon)
		all[0].session._noted_at.erase(GUEST)
		all[0]._zone_walked(GUEST, pose, 1000)
		if not (all[0].out.is_empty() and all[0].in_zone.is_empty() and all[0].in_area.is_empty()) or all[0].session._noted_at.has(GUEST):
			return _end_with("%s: a host from before does nothing with it, and notes no fault" % moon)
	return _end_with("")


# --- The hubs ---------------------------------------------------------------------------

## Runs `body(hub)` on the hub of `moon`, hosted by player 1 with players 2 and 3 in.
func _on_hub(moon: String, body: Callable) -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var players: Array[String] = CoopSession.players.duplicate()
	var places: Dictionary = GameState.player_places.duplicate(true)
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var clothes: Dictionary = GameState.player_loadouts.duplicate(true)
	CoopSession.players.assign([HOST, GUEST, THIRD])
	GameState.player_places[HOST] = [moon, 0]
	GameState.shuttle_trips[HOST] = { "moon": moon, "ends_at": GameClock.elapsed_days + 5.0 }
	GameState.player_loadouts[GUEST] = { "name": "Sam" }
	CoopWalkers.set_process(false)
	var hub: PhobosHub = (load(HUBS[moon]) as PackedScene).instantiate() as PhobosHub
	hub.change_scene = func(_path: String) -> void: pass
	tree.root.add_child(hub)
	var problem: String = await body.call(hub)
	tree.root.remove_child(hub)
	hub.free()
	if problem == "" and CoopWalkers.on_moon.has(HOST):
		problem = "The hub's walker leaves with it"
	CoopWalkers.on_moon.clear()
	CoopWalkers.set_process(true)
	CoopPing.forget()
	CoopSession.players.assign(players)
	GameState.player_places = places
	GameState.shuttle_trips = trips
	GameState.player_loadouts = clothes
	return "" if problem == "" else "%s: %s" % [moon, problem]


func _friend_at(moon: String, player_id: String, at: Vector3) -> void:
	CoopWalkers.on_moon[player_id] = { "moon": moon, "pose": [at.x, at.y, at.z, 0.5, 0.0], "heard": Time.get_ticks_msec() }


func test_every_hub_draws_its_friends_says_so_once_and_shows_their_signals() -> String:
	for moon: String in HUBS:
		var problem: String = await _on_hub(moon, func(hub: PhobosHub) -> String:
			var friends: MoonWalkers = hub.get_node_or_null(^"MoonWalkers")
			var markers: PingMarkers = hub.get_node_or_null(^"PingMarkers")
			if friends == null or markers == null:
				return "The hub has its friends and their signals"
			friends._physics_process(0.02)
			if not CoopWalkers.moon_poses(moon).has(HOST) or not CoopWalkers.spot(CoopWalkers.moon_poses(moon)[HOST]).is_equal_approx(hub.walker.global_position):
				return "The hub's walker says where it stands"
			_friend_at(moon, GUEST, Vector3(4.0, 0.0, 3.0))
			_friend_at(Shuttle.DEIMOS if moon == Shuttle.PHOBOS else Shuttle.PHOBOS, THIRD, Vector3(1.0, 0.0, 3.0))
			hub._toast("A line that is up")
			friends._process(0.02)
			var model: WalkerModel = friends.shown_as(GUEST) as WalkerModel
			if model == null or not model.position.is_equal_approx(Vector3(4.0, 0.0, 3.0)) or not model.is_visible_in_tree():
				return "The friend stands where they are"
			if friends._name_tag_of(GUEST) != Cosmetics.name_tag_text(GameState, GUEST) or not friends._name_tag_of(GUEST).contains("Sam"):
				return "With their name"
			var tag: Label3D = model.find_child("NameTag", true, false) as Label3D
			var view_px: float = tag.font_size * tag.pixel_size / hub.camera.size * 720.0
			if not tag.is_visible_in_tree() or not tag.text.contains("Sam") or view_px < 9.0:
				return "Big enough to read at 720 lines, got %.1f px" % view_px
			if friends.shown_as(THIRD) != null or friends.shown_as(HOST) != hub.walker:
				return "One on another moon is not here, and this screen's own is the walker"
			if not model.find_children("*", "CollisionObject3D", true, false).is_empty():
				return "Friends do not collide"
			if hub._hint.text != "A line that is up":
				return "A line that is up is not cut short"
			hub._toast_left = 0.0
			friends._process(0.02)
			if hub._hint.text != MoonWalkers.HERE_TEXT % "Sam":
				return "Then the hint names the friend, got '%s'" % hub._hint.text
			hub._hint.text = ""
			hub._toast_left = 0.0
			CoopWalkers.on_moon.erase(GUEST)
			friends._process(0.02)
			if friends.shown_as(GUEST) != null:
				return "Gone from the deck is gone from the view"
			_friend_at(moon, GUEST, Vector3(4.0, 0.0, 3.0))
			friends._process(0.02)
			if hub._hint.text != "":
				return "It is said once"
			var now: int = Time.get_ticks_msec()
			CoopPing._keep(GUEST, [CoopPing.HELP, moon, 0, 0.0, 0.0], now)
			CoopPing._keep(HOST, [CoopPing.WAVE, moon, 0, 0.0, 0.0], now)
			markers.show_marks(now, true)
			for player_id: String in [GUEST, HOST]:
				var mark: Node3D = markers._shown.get(player_id)
				if mark == null or not mark.visible or not mark.global_position.is_equal_approx(friends.shown_as(player_id).global_position + Vector3.UP * PingMarkers.HEAD_M):
					return "A signal shows over %s" % player_id
			return "")
		if problem != "":
			return problem
	return ""


func test_two_off_one_flight_do_not_stand_in_each_other() -> String:
	var own: String = GameState.local_player_id
	for moon: String in HUBS:
		var problem: String = await _on_hub(moon, func(hub: PhobosHub) -> String:
			var tree: SceneTree = Engine.get_main_loop() as SceneTree
			var friends: MoonWalkers = hub.get_node(^"MoonWalkers")
			friends.set_physics_process(false)
			var spot: Vector3 = hub.walker.position
			var stood: Array[Vector3] = []
			for i: int in 3:
				await tree.physics_frame
			hub.walker.set_physics_process(false)
			for player_id: String in [HOST, GUEST, THIRD]:
				hub.walker.global_position = spot
				GameState.local_player_id = player_id
				friends._stand_apart()
				stood.append(hub.walker.global_position)
			GameState.local_player_id = own
			if stood[0] != spot:
				return "The first keeps the landing spot"
			for pair: Array in [[0, 1], [0, 2], [1, 2]]:
				if stood[pair[0]].distance_to(stood[pair[1]]) < 2.0 * Walker.RADIUS_M:
					return "Apart, got %s" % [stood]
			return "")
		GameState.local_player_id = own
		if problem != "":
			return problem
	return ""


func test_a_cave_is_not_the_deck() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var cave: PhobosHub = (load(MoonCave.SCENE_PATH) as PackedScene).instantiate() as PhobosHub
	cave.change_scene = func(_path: String) -> void: pass
	tree.root.add_child(cave)
	var found: bool = cave.has_node(^"MoonWalkers") or cave.has_node(^"PingMarkers")
	tree.root.remove_child(cave)
	cave.free()
	return "" if not found else "Whoever is in the outer moon's cave is not shown on its deck"

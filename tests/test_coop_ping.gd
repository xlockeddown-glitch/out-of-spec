extends "res://tests/coop_net.gd"
## Co-op signals (CoopPing): what the host takes, who is told, how long one shows, that
## alone nothing goes out, the actions menu's rows, and the markers on the farm.

const PingScript: GDScript = preload("res://scripts/autoload/CoopPing.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const FARM: String = "res://scenes/main_farm.tscn"
const TWO: Array[String] = ["player_1", "player_2"]

var _made: Array[Node] = []


## A session's own CoopPing, with walkers who are nowhere yet.
func _pings(session: Node) -> Node:
	var walkers: Node = WalkersScript.new()
	var pings: Node = PingScript.new()
	pings.start(session, session.commands.state, walkers)
	_made.append_array([walkers, pings])
	return pings


func _end_with(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	return _finish(problem)


func test_a_guests_signal_reaches_the_host_and_every_guest() -> String:
	var host: Node = _host()
	var first: Node = _guest(host)
	var second: Node = _guest(host)
	var all: Array[Node] = [_pings(host), _pings(first), _pings(second)]
	if second.players.size() != 3:
		return _end_with("Two guests must be in")
	if not all[1].ping(PingScript.HERE, Vector2(12.5, -30.0)):
		return _end_with("A guest with friends may signal")
	if not all[1].marks.is_empty():
		return _end_with("A guest shows its own signal only once the host has taken it")
	if not _until(func() -> bool: return all.all(func(pings: Node) -> bool: return pings.marks.has("player_2"))):
		return _end_with("The host and both guests must have it")
	for pings: Node in all:
		var mark: Dictionary = pings.marks["player_2"]
		if [mark["kind"], mark["place"], mark["depth"], mark["x"], mark["z"]] != [PingScript.HERE, "farm", 0, 12.5, -30.0]:
			return _end_with("Everyone must have the same spot, got %s" % [mark])
	if not all[0].ping(PingScript.WAVE):
		return _end_with("The host may signal")
	if not _until(func() -> bool: return all.all(func(pings: Node) -> bool: return pings.marks.has("player_1"))):
		return _end_with("The guests must have the host's wave")
	return _end_with("" if all[2].marks["player_1"]["kind"] == PingScript.WAVE else "It must be a wave")


func test_a_bad_signal_is_dropped_and_the_guest_stays() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	var pings: Node = _pings(host)
	_pings(guest)
	var far: float = Terrain.HALF_M + 1.0
	for bad: Array in [["look", 0.0, 0.0], ["", 0.0, 0.0], ["here", NAN, 0.0], ["here", 0.0, INF], ["here", far, 0.0], ["here", 0.0, -far], ["help", 5.0, 0.0], ["wave", 0.0, NAN]]:
		guest.ping(bad)
	# Taken after all of those, as they come in order.
	guest.ping(["help", 0.0, 0.0])
	if not _until(func() -> bool: return pings.marks.has("player_2")):
		return _end_with("A good signal after bad ones must be taken: a bad one holds up nothing")
	if pings.marks["player_2"]["kind"] != "help" or host.players.size() != 2 or not guest.is_guest():
		return _end_with("Only the good one is kept and the guest stays, got %s" % [pings.marks])
	return _end_with("")


func test_the_host_holds_a_guest_to_the_rate_and_to_where_it_is() -> String:
	var host: Node = _host()
	_guest(host)
	var pings: Node = _pings(host)
	var farm: Node = host.commands.state
	pings._on_pinged("player_2", ["wave", 0.0, 0.0], 10000)
	pings._on_pinged("player_2", ["help", 0.0, 0.0], 10000 + PingScript.HOST_GAP_MS - 1)
	if pings.marks["player_2"]["kind"] != "wave":
		return _end_with("A second signal too soon must be dropped")
	pings._on_pinged("player_2", ["help", 0.0, 0.0], 10000 + PingScript.HOST_GAP_MS)
	if pings.marks.size() != 1 or pings.marks["player_2"]["kind"] != "help":
		return _end_with("The next one takes the first one's place, got %s" % [pings.marks])
	pings.forget()
	farm.player_places["player_2"] = ["dome", 0]
	pings._on_pinged("player_2", ["here", 1.0, 1.0], 20000)
	if not pings.marks.is_empty():
		return _end_with("Nobody marks the farm's ground from the dome")
	farm.player_places["player_2"] = ["lava_tubes", 1]
	pings._on_pinged("player_2", ["wait", 0.0, 0.0], 30000)
	if pings.marks["player_2"]["place"] != "lava_tubes" or pings.marks["player_2"]["depth"] != 1:
		return _end_with("The host says where the player is, got %s" % [pings.marks])
	pings.forget()
	farm.player_places.erase("player_2")
	pings.walkers.in_area["player_2"] = { "area": "mine_crawl", "pose": [] }
	pings._on_pinged("player_2", ["here", 1.0, 1.0], 40000)
	pings.walkers.in_area.clear()
	pings._on_pinged("player_9", ["wave", 0.0, 0.0], 50000)
	pings._on_pinged("player_1", ["wave", 0.0, 0.0], 60000)
	return _end_with("" if pings.marks.is_empty() else "Not from an on-foot area, a stranger, or in the host's name: %s" % [pings.marks])


func test_the_wrong_types_end_the_link() -> String:
	var host: Node = _host()
	var guest: Node = _guest(host)
	var link: int = host._links.keys()[0]
	var now: int = Time.get_ticks_msec() + 100000
	if not host._host_read(link, var_to_bytes([SessionScript.PING, ["wave", 0.0, 0.0]]), now, true):
		return _end_with("A good PING is taken")
	for bad: Array in [[], ["wave"], ["wave", 0, 0], [1, 0.0, 0.0], ["wave", 0.0, 0.0, 0.0]]:
		if host._host_read(link, var_to_bytes([SessionScript.PING, bad]), now, true):
			return _end_with("A PING of the wrong shape drops the peer, as for WATCH: %s" % [bad])
	for bad: Array in [["wave", 0.0, 0.0], ["nope", "farm", 0, 0.0, 0.0], ["here", "dome", 0, 1.0, 1.0], ["here", "farm", 0, NAN, 1.0],
			["here", "farm", 0, 999.0, 1.0], ["wave", "nowhere", 0, 0.0, 0.0], ["wave", "farm", 3, 0.0, 0.0], ["wave", "farm", 0, 1.0, 0.0]]:
		if guest._guest_read(var_to_bytes([SessionScript.PING_TOLD, "player_1", bad])):
			return _end_with("A guest takes no such word from the host: %s" % [bad])
	return _end_with("" if guest._guest_read(var_to_bytes([SessionScript.PING_TOLD, "player_1", ["here", "farm", 0, 1.0, 1.0]])) else "A good PING_TOLD is taken")


func test_a_leaver_takes_their_marker_along() -> String:
	var host: Node = _host()
	var first: Node = _guest(host)
	var second: Node = _guest(host)
	var mine: Node = _pings(host)
	var other: Node = _pings(second)
	first.ping(["here", 3.0, 3.0])
	if not _until(func() -> bool: return mine.marks.has("player_2") and other.marks.has("player_2")):
		return _end_with("Everyone must have the marker first")
	first.leave()
	if not _until(func() -> bool: return mine.marks.is_empty() and other.marks.is_empty()):
		return _end_with("It must go with the player, got %s and %s" % [mine.marks, other.marks])
	mine._keep("player_3", ["wave", "farm", 0, 0.0, 0.0], 0)
	host.leave()
	mine.tick(1)
	return _end_with("" if mine.marks.is_empty() else "The end of the session clears the rest")


func test_a_marker_fades_and_goes_after_its_time() -> String:
	var host: Node = _host()
	_guest(host)
	var pings: Node = _pings(host)
	if not pings.ping("wait", Vector2.ZERO, 5000) or pings.ping("help", Vector2.ZERO, 5000 + PingScript.GAP_MS - 1):
		return _end_with("One signal, then none for GAP_MS")
	var mark: Dictionary = pings.marks["player_1"]
	var ends: int = 5000 + PingScript.SHOW_MS
	if PingScript.strength(mark, 5000) != 1.0 or PingScript.strength(mark, ends - PingScript.FADE_MS) != 1.0:
		return _end_with("It shows in full until the fade")
	if absf(PingScript.strength(mark, ends - PingScript.FADE_MS / 2) - 0.5) > 0.01 or PingScript.strength(mark, ends) != 0.0:
		return _end_with("It fades over FADE_MS")
	pings.tick(ends - 1)
	if pings.marks.is_empty():
		return _end_with("It stays its whole time")
	pings.tick(ends)
	return _end_with("" if pings.marks.is_empty() else "It goes after SHOW_MS")


func test_alone_nothing_goes_out() -> String:
	var solo: Node = _session()
	var pings: Node = _pings(solo)
	var hosting: Node = _host()
	var waiting: Node = _pings(hosting)
	for one: Node in [pings, waiting]:
		if one.together() or one.ping("here", Vector2.ONE) or not one.ping("wave") or one.marks.size() != 1 or one.marks.player_1.kind != "wave":
			return _end_with("Alone, or hosting with nobody in, only a local wave shows")
	return _end_with("")


func test_signals_never_reach_a_save_or_the_farm_that_is_sent() -> String:
	var host: Node = _host()
	_guest(host)
	var pings: Node = _pings(host)
	var farm: Node = host.commands.state
	var saved: PackedByteArray = var_to_bytes(farm.farm_to_dict())
	var sent: PackedByteArray = FarmSync.capture(farm)
	if not pings.ping("here", Vector2(7.0, 7.0)):
		return _end_with("Setup: the signal must go")
	if var_to_bytes(farm.farm_to_dict()) != saved or FarmSync.capture(farm) != sent:
		return _end_with("A signal must change nothing that is saved or sent as the farm")
	return _end_with("")


func test_the_label_names_the_player_and_nothing_else() -> String:
	var want: Dictionary = { "here": "Sam 100%s: look here", "help": "Sam 100%s: help!", "wait": "Sam 100%s: wait", "wave": "Sam 100%s waves" }
	for kind: String in PingScript.KINDS:
		if PingScript.text(kind, "Sam 100%s") != want[kind]:
			return "%s reads '%s'" % [kind, PingScript.text(kind, "Sam 100%s")]
	return "" if PingScript.ACTIONS.values() == PingScript.KINDS else "Each kind has its action"


## The signals the menu lists, by action.
func _signals_in(actions: Array[StringName]) -> Array[StringName]:
	var menu := ActionsMenuUI.new(actions)
	var found: Array[StringName] = []
	for row: Dictionary in menu.rows():
		if CoopPing.ACTIONS.has(row["action"]):
			found.append(row["action"])
	menu.free()
	return found


func test_the_menu_has_the_rows_only_with_a_friend_in() -> String:
	var held: Array[String] = CoopSession.players.duplicate()
	var here: Array[StringName] = [&"ping_here"]
	var problem: String = ""
	CoopSession.players.clear()
	if _signals_in(ActionsMenuUI.farm_actions()) != [&"ping_wave"]:
		problem = "Alone only Wave shows"
	var menu := ActionsMenuUI.new()
	menu.offered = ActionsMenuUI.farm_actions()
	if _wave_heading(menu) != ActionsMenuUI.DAY_HEADING:
		problem = "Alone there are no friends to wave to, got %s" % _wave_heading(menu)
	CoopSession.players.assign(TWO)
	if _wave_heading(menu) != ActionsMenuUI.FRIENDS_HEADING:
		problem = "With a friend in, Wave is under the friends' heading"
	menu.free()
	if _signals_in(ActionsMenuUI.farm_actions()) != here + ActionsMenuUI.SIGNAL_ACTIONS:
		problem = "The farm has all four, got %s" % [_signals_in(ActionsMenuUI.farm_actions())]
	elif _signals_in(ActionsMenuUI.tunnel_actions()) != ActionsMenuUI.SIGNAL_ACTIONS:
		problem = "The zones have the three over the player"
	elif not _signals_in(ActionsMenuUI.PANEL_ACTIONS).is_empty():
		problem = "The dome shows no other players, so its panels alone have none"
	CoopSession.players.assign(held)
	return problem


func _wave_heading(menu: ActionsMenuUI) -> String:
	for row: Dictionary in menu.rows():
		if row.action == &"ping_wave":
			return row.heading
	return ""


func test_an_arrow_stays_inside_the_view() -> String:
	var view := Rect2(0, 0, 1400, 1080)
	var inner := Rect2(view.position + PingMarkers.EDGE_NEAR, view.size - PingMarkers.EDGE_NEAR - PingMarkers.EDGE_FAR).grow(0.01)
	for to: Vector2 in [Vector2(5000, 540), Vector2(-5000, 540), Vector2(700, -900), Vector2(700, 9000), Vector2(-3000, -4000), Vector2(2000, 1500)]:
		var edge: Vector2 = PingMarkers.edge_point(view, to)
		if not inner.has_point(edge):
			return "The arrow for %s is at %s, outside" % [to, edge]
		if absf(angle_difference((edge - view.get_center()).angle(), (to - view.get_center()).angle())) > 0.001:
			return "The arrow for %s must point its way" % to
	return ""


## Runs `body(farm scene, its PingMarkers)` on a farm hosted with player 2 beside the relay.
func _on_farm(body: Callable) -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var held: Array[String] = CoopSession.players.duplicate()
	var block: bool = RoverController.input_blocked
	var out: Dictionary = CoopWalkers.out.duplicate(true)
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.local_player_id = "player_1"
		GameState.player_places.clear()
		CoopSession.players.assign(TWO)
		CoopPing.forget()
		RoverController.input_blocked = false
		var farm: Node = (load(FARM) as PackedScene).instantiate()
		tree.root.add_child(farm)
		await tree.process_frame
		await tree.process_frame
		var markers: PingMarkers = farm.get_node("WorldView/WorldViewport/World/PingMarkers")
		var found: Variant = await body.call(farm, markers)
		farm.free()
		return found if found is String else "The body stopped early")
	CoopPing.forget()
	CoopWalkers.out = out
	RoverController.input_blocked = block
	CoopSession.players.assign(held)
	return problem


func _middle(at: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_MIDDLE
	event.pressed = true
	event.position = at
	event.global_position = at
	return event


func test_middle_mouse_marks_the_spot_under_the_pointer() -> String:
	return await _on_farm(func(farm: Node, markers: PingMarkers) -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var camera: Camera3D = markers.camera
		var rover: Node3D = farm.get(&"_rover")
		var want := Vector2(rover.global_position.x + 3.0, rover.global_position.z - 2.0)
		var screen: Vector2 = camera.unproject_position(Vector3(want.x, Terrain.height(want, GameState.dug), want.y))
		root.push_input(_middle(screen), true)
		if not CoopPing.marks.has("player_1"):
			return "The press must reach the marker through the world view"
		var mark: Dictionary = CoopPing.marks["player_1"]
		var got := Vector2(mark["x"], mark["z"])
		if got.distance_to(want) > 0.3:
			return "It must mark the ground under the pointer: %s, not %s" % [got, want]
		CoopPing.forget()
		var panel := Control.new()
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.add_to_group(QuestsUI.MODAL_GROUP)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(panel)
		root.push_input(_middle(screen), true)
		panel.free()
		if not CoopPing.marks.is_empty():
			return "With a panel open middle mouse does nothing"
		var phone: Control = farm.get(&"_hud")
		var away: bool = GameSettings.put_away()
		if away: GameSettings.toggle_phone()
		root.push_input(_middle(phone.get_global_rect().get_center()), true)
		if away: GameSettings.toggle_phone()
		if not CoopPing.marks.is_empty():
			return "Middle mouse over the phone does nothing"
		CoopSession.players.clear()
		root.push_input(_middle(screen), true)
		return "" if CoopPing.marks.is_empty() else "Alone it does nothing")


func test_a_menu_row_marks_the_spot_in_front_of_the_player() -> String:
	return await _on_farm(func(farm: Node, markers: PingMarkers) -> String:
		var rover: Node3D = farm.get(&"_rover")
		var row := InputEventAction.new()
		row.action = &"ping_here"
		row.pressed = true
		(Engine.get_main_loop() as SceneTree).root.push_input(row)
		if not CoopPing.marks.has("player_1"):
			return "The row's action must reach the marker"
		var ahead: Vector3 = rover.global_transform * Vector3(0.0, 0.0, -PingMarkers.AHEAD_M)
		var mark: Dictionary = CoopPing.marks["player_1"]
		if Vector2(mark["x"], mark["z"]).distance_to(Vector2(ahead.x, ahead.z)) > 0.1:
			return "It must be %.1f m in front of the rover, got %s" % [PingMarkers.AHEAD_M, mark]
		CoopPing.forget()
		row = row.duplicate()
		row.action = &"ping_wave"
		(Engine.get_main_loop() as SceneTree).root.push_input(row)
		if CoopPing.marks.get("player_1", {}).get("kind", "") != "wave":
			return "The wave's row must wave"
		markers.show_marks(Time.get_ticks_msec(), false)
		var over: Vector3 = markers._shown["player_1"].global_position - rover.global_position
		return "" if over.is_equal_approx(Vector3.UP * PingMarkers.ROVER_M) else "The wave is over the player's own rover, got %s" % over)


func test_alone_the_row_waves_and_an_answer_moves_the_hand_aside() -> String:
	return await _on_farm(func(farm: Node, markers: PingMarkers) -> String:
		CoopSession.players.clear()
		GameState.npc_rounds.clear()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 11.0)
		var bram: Vector2 = GameState.npc_pose("bram").at
		var sideways: Vector3 = markers.camera.global_basis.x
		CoopWalkers.out["player_1"] = [bram.x, 0.0, bram.y + 1.5, 0.0, 0.0]
		var body := Node3D.new()
		farm.add_child(body)
		markers.node_of = func(_player_id: String) -> Node3D: return body
		var row := InputEventAction.new()
		row.action = &"ping_wave"
		row.pressed = true
		(Engine.get_main_loop() as SceneTree).root.push_input(row)
		if CoopPing.marks.get("player_1", {}).get("answer", "") != "bram":
			return "Alone, the row's wave must reach Bram, got %s" % [CoopPing.marks]
		var now: int = Time.get_ticks_msec()
		# In line with him it goes right; else away from him. It keeps its side for as long as it shows.
		for case: Array in [[0.0, 1.0], [2.0, 1.0], [-2.0, -1.0]]:
			markers._drop("player_1")
			var spot: Vector3 = Vector3(bram.x, 0.0, bram.y) + sideways * case[0]
			body.global_position = spot
			markers.show_marks(now, true)
			var shown: PingMarkers.Mark = markers._shown["player_1"]
			var aside: float = (shown.global_position - body.global_position).dot(sideways)
			if aside * case[1] < 1.0 or shown.label.visible:  # Less than a metre still covers his face.
				return "At %.0f m beside him the hand is %.2f m aside" % [case[0], aside]
			body.global_position -= sideways * case[0] * 2.0
			markers.show_marks(now + 10, true)
			if (shown.global_position - body.global_position).dot(sideways) * case[1] < 0.0:
				return "The hand jumped to the other side"
		CoopPing.forget()
		CoopPing._keep("player_1", ["wave", "farm", 0, 0.0, 0.0], now)
		markers.show_marks(now, true)
		var over: Vector3 = markers._shown["player_1"].global_position - body.global_position
		return "" if over.is_equal_approx(Vector3.UP * PingMarkers.HEAD_M) else "With no answer it stays over the player, got %s" % over)


func test_the_markers_show_who_and_an_arrow_when_out_of_view() -> String:
	return await _on_farm(func(farm: Node, markers: PingMarkers) -> String:
		var rover: Node3D = farm.get(&"_rover")
		var at: Vector3 = rover.global_position
		GameState.player_loadouts["player_2"] = { "name": "Sam" }
		CoopPing._keep("player_2", ["here", "farm", 0, at.x + 2.0, at.z], 1000)
		markers.show_marks(1250, false)
		var shown: PingMarkers.Mark = markers._shown.get("player_2")
		if shown == null or shown.label.text != "Sam: look here":
			return "It must say who points"
		if shown.materials[0].albedo_color.is_equal_approx(WalkerModel.SUIT) or shown.arrow.visible:
			return "It has the guest's suit color, and in view there is no arrow"
		if is_zero_approx(shown.moving.position.y):
			return "The pointer bobs"
		markers.show_marks(1250, true)
		if not is_zero_approx(shown.moving.position.y):
			return "With reduced effects it holds still"
		var far := Vector2(-signf(at.x + 0.1), -signf(at.z + 0.1)) * 100.0
		CoopPing._keep("player_2", ["here", "farm", 0, far.x, far.y], 2000)
		markers.show_marks(2000, false)
		if markers._shown.size() != 1 or markers._shown["player_2"] == shown:
			return "A new marker takes the old one's place"
		shown = markers._shown["player_2"]
		if not shown.arrow.visible or shown.arrow_label.text != "Sam: look here" or not markers.view_rect().has_point(shown.arrow.position):
			return "Out of view it has an arrow at the edge, with the name"
		CoopPing._keep("player_2", ["wave", "dome", 0, 0.0, 0.0], 3000)
		markers.show_marks(3000, false)
		if not markers._shown.is_empty():
			return "A signal from the dome is not shown on the farm"
		CoopPing._keep("player_2", ["help", "farm", 0, 0.0, 0.0], 4000)
		CoopWalkers.out["player_2"] = [at.x + 3.0, at.y, at.z, 0.0, 0.0]
		(farm.get(&"_walkers") as FarmWalkers)._process(0.1)
		markers.show_marks(4000, false)
		shown = markers._shown.get("player_2")
		if shown == null or not shown.visible or shown.global_position.distance_to(Vector3(at.x + 3.0, at.y + PingMarkers.HEAD_M, at.z)) > 0.1:
			return "Help is over the friend on foot"
		markers.node_of = func(_player_id: String) -> Node3D: return null
		markers.show_marks(4001, false)
		if shown.visible or shown.arrow.visible:
			return "A friend this scene no longer shows has no signal here"
		CoopPing.drop("player_2")
		markers.show_marks(4002, false)
		return "" if markers._shown.is_empty() else "A leaver's marker goes")


func test_in_the_caves_a_signal_is_over_the_walker_or_the_trip_rover() -> String:
	var held: Array[String] = CoopSession.players.duplicate()
	var caves: Object = (load("res://tests/test_tunnel_walk_scene.gd") as GDScript).new()
	var problem: String = ""
	for zone: String in [ZoneDepth.ZONE, VallesDepth.ZONE]:
		var scene: Node = await caves._open(0, zone)
		CoopSession.players.assign(TWO)
		CoopPing.forget()
		var markers: PingMarkers = caves._rover().get_parent().get_node_or_null("PingMarkers")
		if markers == null or markers.place != zone:
			problem = "%s must show signals" % zone
		else:
			CoopPing.ping("here", Vector2.ONE)
			CoopPing.ping("wait", Vector2.ZERO, Time.get_ticks_msec() + CoopPing.GAP_MS)
			markers.show_marks(Time.get_ticks_msec(), false)
			var shown: PingMarkers.Mark = markers._shown.get("player_1")
			if shown == null or shown.kind != "wait" or shown.global_position.distance_to(caves._rover().global_position + Vector3.UP * PingMarkers.ROVER_M) > 0.1:
				problem = "In the rover in %s, Wait is over the rover and there is no Here" % zone
			elif not &"ping_help" in scene.call("_menu_actions") or &"ping_here" in scene.call("_menu_actions"):
				problem = "The menu in %s has the three signals over the player" % zone
			elif zone == ZoneDepth.ZONE:
				caves._key(KEY_F)
				await caves._settle()
				markers.show_marks(Time.get_ticks_msec(), false)
				var own: Walker = caves._walkers()._own
				if own == null or shown.global_position.distance_to(own.global_position + Vector3.UP * PingMarkers.HEAD_M) > 0.1:
					problem = "On foot it is over the walker"
		caves._finish("")
		if problem != "":
			break
	CoopPing.forget()
	CoopSession.players.assign(held)
	return problem

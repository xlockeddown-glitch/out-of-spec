extends RefCounted
## The rooms under Phobos and Deimos with the interact key or button alone (NearUse): walk up to a
## thing, use it, and leave. On a pad and on the keyboard, as the host and as a guest.

var _asked: Array = []
var _seen: Array[String] = []


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## Runs `body` on a day trip to `moon` with the way down open, then puts everything back.
func _on_trip(moon: String, body: Callable) -> String:
	var farm: Dictionary = GameState.farm_to_dict()
	var world_seed: int = GameState.world_seed
	var clock: float = GameClock.elapsed_days
	var decks: Array = [GameState._on_phobos_deck.duplicate(true), GameState._phobos_wiped.duplicate(true),
		GameState._on_deimos_deck.duplicate(true), GameState._deimos_wiped.duplicate(true)]
	var on_moon: Dictionary = CoopWalkers.on_moon.duplicate(true)
	var link: Array = [FarmCommands.guest, FarmCommands.remote]
	var device: Variant = Controls.last_device
	var pad: bool = Controls.pad_present_override
	var me: String = GameState.local_player_id
	GameClock.elapsed_days = 6.25
	GameState.set_world_seed(717171)
	GameState.shuttle_trips[me] = { "moon": moon, "ends_at": 1.0e9 }
	GameState.player_places[me] = [moon, 0]
	CoopWalkers.out.erase(me)
	GameState.phobos_finds_taken = {}
	GameState.deimos_crates_opened = {}
	GameState.strays_caught = {}
	for deck: Dictionary in [GameState._on_phobos_deck, GameState._phobos_wiped, GameState._on_deimos_deck, GameState._deimos_wiped]:
		deck.clear()
	var gates: Array[String] = [PhobosDepth.DEEP_GATE, DeimosDepth.DEEP_GATE]
	GameState.lab_gates_kept = gates
	FarmCommands.guest = false
	_asked.clear()
	_seen.clear()
	var said: Variant = await body.call()
	FarmCommands.guest = link[0]
	FarmCommands.remote = link[1]
	Controls.last_device = device
	Controls.pad_present_override = pad
	CoopWalkers.on_moon = on_moon
	PhobosServiceTunnel.arrive_at_deep_hatch = false
	PhobosDeep.arrive_at_lift = false
	PhobosHub.arrive_at_hatch = false
	DeimosHub.arrive_at_deep_hatch = false
	GameState.farm_from_dict(farm)
	GameState.set_world_seed(world_seed)
	GameState._on_phobos_deck = decks[0]
	GameState._phobos_wiped = decks[1]
	GameState._on_deimos_deck = decks[2]
	GameState._deimos_wiped = decks[3]
	GameClock.elapsed_days = clock
	return said if said is String else "The test stopped early."


func _open(path: String) -> Node:
	var room: Node = (load(path) as PackedScene).instantiate()
	room.set("change_scene", func(to: String) -> void: _seen.append(to))
	_root().add_child(room)
	return room


func _drop(room: Node) -> void:
	room.get_parent().remove_child(room)
	room.free()


## From here on a command goes to a host that says yes, and is noted.
func _be_a_guest() -> void:
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> String:
		_asked.append([action, args])
		return ""


func _use_pad(on: bool) -> void:
	Controls.pad_present_override = on
	Controls.last_device = Controls.Device.PAD if on else Controls.Device.KEY


## Stands the player by `click`, sees that the prompt and the line name it, and presses interact.
func _walk_and_press(room: Node, click: Clickable, zone: String, pad: bool) -> String:
	_use_pad(pad)
	var walker: PhobosWalker = room.get("walker")
	walker.global_position = Vector3(click.global_position.x, 0.0, click.global_position.z)
	CoopWalkers.moon_moved(zone, walker.global_position, 0.0, 0.0)
	var use: NearUse = room.get("_near_use")
	if use.pick() != click:
		return "Standing at %s, interact would use %s." % [click.name, use.pick()]
	use._process(0.0)
	var key: String = "A" if pad else "E"
	if not use._prompt.visible or use._prompt.text != "[%s] %s" % [key, click.verb] or click.verb == "":
		return "The prompt at %s is '%s'." % [click.name, use._prompt.text]
	room.call("_process", 0.0)  # stepping into the Larder wing shows its own warning first
	room.set("_toast_left", 0.0)
	room.call("_process", 0.0)
	var line: String = (room.get("_hint") as Label).text
	if not line.begins_with("Press %s to " % key) or "click" in line.to_lower():
		return "The line at %s is '%s'." % [click.name, line]
	_press(pad)
	await (Engine.get_main_loop() as SceneTree).process_frame
	return ""


func _press(pad: bool) -> void:
	var event: InputEvent
	if pad:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_A
		event = button
	else:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		event = key
	for down: bool in [true, false]:
		var half: InputEvent = event.duplicate()
		half.set("pressed", down)
		_root().push_input(half)


func test_the_tunnel_with_interact_alone() -> String:
	return await _on_trip(Shuttle.PHOBOS, func() -> String:
		var room := _open(PhobosServiceTunnel.SCENE_PATH) as PhobosServiceTunnel
		var first: int = room.stray_indices[0]
		var why: String = await _walk_and_press(room, room.stray_clicks[0], CoopWalkers.MOON_TUNNEL, true)
		if why == "" and not first in GameState.strays_caught_today():
			why = "Button A at a stray must catch it."
		if why == "":
			why = await _walk_and_press(room, room.ladder_click, CoopWalkers.MOON_TUNNEL, true)
		if why == "" and _seen != [SceneSwitcher.PHOBOS_SCENE]:
			why = "Button A at the ladder must lead up to the hub: %s" % [_seen]
		_drop(room)
		if why != "":
			return why
		_seen.clear()
		room = _open(PhobosServiceTunnel.SCENE_PATH) as PhobosServiceTunnel
		why = await _walk_and_press(room, room.deep_hatch_click, CoopWalkers.MOON_TUNNEL, false)
		_drop(room)
		return why if why != "" or _seen == [PhobosDeep.SCENE_PATH] else "E at the hatch must lead down to deck 1: %s" % [_seen])


func test_deck_1_with_interact_alone() -> String:
	return await _on_trip(Shuttle.PHOBOS, func() -> String:
		GameState.enter_phobos_deep()
		var room := _open(PhobosDeep.SCENE_PATH) as PhobosDeep
		var why: String = await _walk_and_press(room, room.wipe_click, CoopWalkers.MOON_DECK_1, true)
		if why == "" and GameState.is_phobos_dusty(GameState.local_player_id):
			why = "Button A at the wipe stop must wipe the dust off."
		if why == "":
			why = await _walk_and_press(room, room.find_clicks[0], CoopWalkers.MOON_DECK_1, true)
		if why == "" and not room.find_ids[0] in GameState.phobos_finds_taken_today():
			why = "Button A at a find must take it: '%s'" % room._hint.text
		if why == "":
			why = await _walk_and_press(room, room.lift_down_click, CoopWalkers.MOON_DECK_1, false)
		if why == "" and _seen != [PhobosDeep2.SCENE_PATH]:
			why = "E at the lift must lead down to deck 2: %s" % [_seen]
		_drop(room)
		if why != "":
			return why
		_seen.clear()
		room = _open(PhobosDeep.SCENE_PATH) as PhobosDeep
		why = await _walk_and_press(room, room.hatch_up_click, CoopWalkers.MOON_DECK_1, true)
		_drop(room)
		return why if why != "" or _seen == [PhobosServiceTunnel.SCENE_PATH] else "Button A at the hatch must lead up to the tunnel: %s" % [_seen])


func test_deck_2_with_interact_alone() -> String:
	return await _on_trip(Shuttle.PHOBOS, func() -> String:
		GameState.enter_phobos_deep()
		var room := _open(PhobosDeep2.SCENE_PATH) as PhobosDeep2
		var why: String = await _walk_and_press(room, room.find_clicks[0], CoopWalkers.MOON_DECK_2, true)
		if why == "" and not room.find_ids[0] in GameState.phobos_finds_taken_today():
			why = "Button A at a find must take it: '%s'" % room._hint.text
		if why == "":
			why = await _walk_and_press(room, room.lift_up_click, CoopWalkers.MOON_DECK_2, false)
		_drop(room)
		return why if why != "" or _seen == [PhobosDeep.SCENE_PATH] else "E at the lift must lead up to deck 1: %s" % [_seen])


func test_the_deimos_stores_with_interact_alone() -> String:
	return await _on_trip(Shuttle.DEIMOS, func() -> String:
		GameState.enter_deimos_deep()
		var room := _open(DeimosDeep.SCENE_PATH) as DeimosDeep
		var open: int = room.crate_locked.find(false)
		var why: String = await _walk_and_press(room, room.wipe_click, CoopWalkers.MOON_STORES, false)
		if why == "" and GameState.is_deimos_dusty(GameState.local_player_id):
			why = "E at the wipe stop must wipe the dust off."
		if why == "":
			why = await _walk_and_press(room, room.crate_clicks[open], CoopWalkers.MOON_STORES, true)
		if why == "" and not room.crate_ids[open] in GameState.deimos_crates_opened_today():
			why = "Button A at a crate must open it: '%s'" % room._hint.text
		if why == "":
			why = await _walk_and_press(room, room.hatch_up_click, CoopWalkers.MOON_STORES, true)
		_drop(room)
		return why if why != "" or _seen == [SceneSwitcher.DEIMOS_SCENE] else "Button A at the hatch must lead up to the hub: %s" % [_seen])


## The Larder: the door while it is shut, then the dock, a bed and the release. The beds are not
## offered through the wall.
func test_the_larder_with_interact_alone_as_a_guest() -> String:
	return await _on_trip(Shuttle.PHOBOS, func() -> String:
		GameState.quest_state = {}
		GameState.larder_state = { "stage": 0, "crate": "none", "crate_count": 0, "calibrated": [], "released_day": -1, "harvests_taken": 0 }
		GameState.enter_phobos_deep()
		var room := _open(PhobosDeep.SCENE_PATH) as PhobosDeep
		_be_a_guest()
		var why: String = await _walk_and_press(room, room._larder_door_click, CoopWalkers.MOON_DECK_1, true)
		if why == "" and not LarderWing.SEALED in room._hint.text:
			why = "The shut door must say why: '%s'" % room._hint.text
		GameState.quest_state[GameState.QUEST_LARDER] = {}
		GameState.larder_state["crate"] = "sealed"
		GameState.larder_changed.emit()
		room.walker.position = PhobosDepth.cell_to_world(LarderWing.BULKHEAD + Vector2i.RIGHT)
		for id: String in ["release", "gauge", "thermometer", "scale"]:
			if why == "" and room._near_use.pick() == room._larder_controls[id]:
				why = "From outside the wing interact must not pick the %s." % id
		for id: String in ["dock", "gauge", "release"]:
			if why == "":
				why = await _walk_and_press(room, room._larder_controls[id], CoopWalkers.MOON_DECK_1, true)
		GameState.larder_state["crate"] = "consumed"
		GameState.larder_changed.emit()
		for id: String in ["dock", "release"]:
			if why == "" and (room._larder_controls[id] as Clickable).verb != "Look":
				why = "Once it is done, the %s can only be looked at." % id
		_drop(room)
		var asked: Array = _asked.map(func(ask: Array) -> StringName: return ask[0])
		for action: StringName in [&"larder_dock", &"larder_wing_presence", &"larder_calibrate", &"larder_release"]:
			if why == "" and not action in asked:
				why = "The guest never asked the host for %s: %s" % [action, asked]
		return why)


## A guest's press asks the host, and changes nothing here.
func test_a_guests_press_asks_the_host() -> String:
	var why: String = await _on_trip(Shuttle.PHOBOS, func() -> String:
		GameState.enter_phobos_deep()
		_be_a_guest()
		var tunnel := _open(PhobosServiceTunnel.SCENE_PATH) as PhobosServiceTunnel
		var said: String = await _walk_and_press(tunnel, tunnel.stray_clicks[0], CoopWalkers.MOON_TUNNEL, true)
		if said == "":
			said = await _walk_and_press(tunnel, tunnel.deep_hatch_click, CoopWalkers.MOON_TUNNEL, true)
		_drop(tunnel)
		var deck := _open(PhobosDeep.SCENE_PATH) as PhobosDeep
		for click: Clickable in [deck.wipe_click, deck.find_clicks[0], deck.hatch_up_click]:
			if said == "":
				said = await _walk_and_press(deck, click, CoopWalkers.MOON_DECK_1, true)
		_drop(deck)
		var below := _open(PhobosDeep2.SCENE_PATH) as PhobosDeep2
		for click: Clickable in [below.find_clicks[0], below.lift_up_click]:
			if said == "":
				said = await _walk_and_press(below, click, CoopWalkers.MOON_DECK_2, true)
		_drop(below)
		var day: int = GameClock.get_day_index()
		for ask: Array in [[&"catch_stray", [PhobosServiceTunnel.stray_indices_for_day(day)[0], day]], [&"enter_phobos_deep", []], [&"wipe_phobos_dust", []], [&"leave_phobos_deep", []]]:
			if said == "" and not ask in _asked:
				said = "The guest never asked for %s: %s" % [ask, _asked]
		var takes: int = _asked.filter(func(ask: Array) -> bool: return ask[0] == &"take_phobos_find").size()
		if said == "" and (takes != 2 or not GameState.phobos_finds_taken_today().is_empty() or not GameState.strays_caught_today().is_empty()):
			said = "Only the host may take and catch: %d asks, %s" % [takes, _asked]
		return said if said != "" or _seen == [PhobosDeep.SCENE_PATH, PhobosServiceTunnel.SCENE_PATH, PhobosDeep.SCENE_PATH] else "The guest's ways out led to %s." % [_seen])
	if why != "":
		return why
	return await _on_trip(Shuttle.DEIMOS, func() -> String:
		GameState.enter_deimos_deep()
		_be_a_guest()
		var stores := _open(DeimosDeep.SCENE_PATH) as DeimosDeep
		var said: String = ""
		for click: Clickable in [stores.wipe_click, stores.crate_clicks[0], stores.hatch_up_click]:
			if said == "":
				said = await _walk_and_press(stores, click, CoopWalkers.MOON_STORES, true)
		_drop(stores)
		var asked: Array = _asked.map(func(ask: Array) -> StringName: return ask[0])
		for action: StringName in [&"wipe_deimos_dust", &"open_deimos_crate", &"leave_deimos_deep"]:
			if said == "" and not action in asked:
				said = "The guest never asked for %s: %s" % [action, asked]
		return said if said != "" or _seen == [SceneSwitcher.DEIMOS_SCENE] else "The guest's way out led to %s." % [_seen])


## Everything on every day's deck can be picked by standing at it, and nothing through a wall.
func test_every_thing_has_a_place_where_interact_picks_it() -> String:
	return await _on_trip(Shuttle.PHOBOS, func() -> String:
		var rooms: Array = [[PhobosServiceTunnel.SCENE_PATH, CoopWalkers.MOON_TUNNEL], [PhobosDeep.SCENE_PATH, CoopWalkers.MOON_DECK_1],
			[PhobosDeep2.SCENE_PATH, CoopWalkers.MOON_DECK_2], [DeimosDeep.SCENE_PATH, CoopWalkers.MOON_STORES]]
		for day: int in range(6, 12):
			GameClock.elapsed_days = day + 0.25
			for entry: Array in rooms:
				var room: Node = _open(entry[0])
				var use: NearUse = room.get("_near_use")
				var why: String = ""
				var count: int = 0
				for node: Node in room.find_children("*", "Clickable", true, false):
					var click := node as Clickable
					if not click.is_in_group(NearUse.GROUP):
						why = "%s in %s is not offered to interact." % [click.name, room.name]
						break
					if not click.enabled:
						continue
					count += 1
					(room.get("walker") as Node3D).global_position = click.global_position
					if use.pick() != click:
						why = "Day %d, %s: at %s interact picks %s." % [day, room.name, click.name, use.pick()]
						break
				_drop(room)
				if why != "" or count < 2:
					return why if why != "" else "%s offers only %d things." % [entry[0], count]
		return "")


## The mouse keeps its own hint and its click; interact still uses what is nearest.
func test_the_mouse_stays_as_it_was_and_far_away_nothing_is_offered() -> String:
	return await _on_trip(Shuttle.PHOBOS, func() -> String:
		var room := _open(PhobosServiceTunnel.SCENE_PATH) as PhobosServiceTunnel
		_use_pad(false)
		room._toast_left = 0.0
		room.walker.position = PhobosServiceTunnel.LADDER_AT
		room.deep_hatch_click.set_hover(true)
		room._process(0.0)
		var why: String = "" if room._hint.text == PhobosServiceTunnel.DEEP_HATCH_HINT else "The mouse's hint is '%s'." % room._hint.text
		if why == "" and room._near_use.pick() != room.ladder_click:
			why = "A mouse left on something far off must not take interact away from the ladder."
		room.deep_hatch_click.set_hover(false)
		room.walker.position = Vector3(0.0, 0.0, 60.0)
		room._process(0.0)
		room._near_use._process(0.0)
		if why == "" and (room._near_use.pick() != null or room._near_use._prompt.visible or not "press E, or click it." in room._hint.text):
			why = "With nothing in reach there is no prompt, and the line says how: '%s'" % room._hint.text
		_use_pad(true)
		for words: String in [PhobosServiceTunnel.AMBIENT_HINT, PhobosDepth.AMBIENT_HINT, PhobosDepth2.AMBIENT_HINT, DeimosDepth.AMBIENT_HINT]:
			var line: String = room._near_use.line(words)
			if why == "" and (not "press A." in line or "click" in line.to_lower()):
				why = "On a controller the line names the button: '%s'" % line
		_use_pad(false)
		var held: bool = RoverController.input_blocked
		RoverController.input_blocked = true
		room.walker.position = PhobosServiceTunnel.LADDER_AT
		_press(false)
		RoverController.input_blocked = held
		if why == "" and not _seen.is_empty():
			why = "While a page has the keys, interact must do nothing."
		_drop(room)
		return why)

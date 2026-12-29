extends RefCounted
## The sounds of the caves, the moons and the crawlspaces, on the real scenes. Each place has
## one background and no more, each event is heard once, a load not at all, and nothing sounds
## different for what the player is not told. Frames are stepped by hand, so no test waits for
## a sound to end or needs a sound card.

const PhobosTests := preload("res://tests/test_phobos_deep.gd")

const HUB: String = SceneSwitcher.PHOBOS_SCENE
const FAR_OFF: float = 1.0e9
const LOOPS: Array[StringName] = [&"rumble", &"timber", &"ice", &"wind", &"draught", &"snow", &"suit", &"hum"]
const ONE_SHOTS: Array[StringName] = [&"thump", &"take", &"shuttle", &"lever", &"door"]
const SHARED: Array[StringName] = [&"no", &"phone", &"spool", &"stamp"]
## Each rover zone's scene, and its background.
const ZONES: Dictionary[String, StringName] = {
	SceneSwitcher.TUNNELS_SCENE: &"rumble", SceneSwitcher.MINE_SCENE: &"timber", SceneSwitcher.ICE_SCENE: &"ice",
	SceneSwitcher.VALLES_SCENE: &"wind", SceneSwitcher.OLYMPUS_SCENE: &"draught", SceneSwitcher.POLAR_SCENE: &"snow",
	SceneSwitcher.AQUIFER_SCENE: &"",
}
## Each scene of the moons: its background, and the moon.
const MOONS: Dictionary[String, Array] = {
	SceneSwitcher.PHOBOS_SCENE: [&"suit", Shuttle.PHOBOS], SceneSwitcher.DEIMOS_SCENE: [&"suit", Shuttle.DEIMOS],
	SceneSwitcher.BELT_SCENE: [&"suit", BeltDepth.ZONE], SceneSwitcher.MOON_HUB_SCENE: [&"suit", MoonDepth.ZONE],
	SceneSwitcher.OWN_MOON_SCENE: [&"suit", Shuttle.OWN], SceneSwitcher.HULLABALOO_SCENE: [&"hum", Shuttle.HULLABALOO],
	BeltClaim.SCENE_PATH: [&"suit", BeltDepth.ZONE], MoonCave.SCENE_PATH: [&"suit", MoonDepth.ZONE],
	PhobosServiceTunnel.SCENE_PATH: [&"hum", Shuttle.PHOBOS], PhobosDeep.SCENE_PATH: [&"hum", Shuttle.PHOBOS],
	PhobosDeep2.SCENE_PATH: [&"hum", Shuttle.PHOBOS], DeimosDeep.SCENE_PATH: [&"hum", Shuttle.DEIMOS],
}
## The places with something of their own to discover.
const STORY_AREAS: Array[String] = [MaybeShed.ID, BShift.ID, QuietHouse.ID, SingingCave.ID, BurrowEnd.ID]
## The generator's PEAK, and room for rounding.
const PEAK_LIMIT: float = 0.71

var _heard: Array[StringName] = []


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## Opens the scene at `path` past its first hush, runs `check(scene, sounds)`, and puts everything
## back. `sounds` is null in the rover zones, whose one-shots are FarmSounds'. `area` is a crawlspace.
func _in(path: String, check: Callable, area: String = "") -> String:
	var kept: Dictionary = SaveGame.snapshot()
	var held: Array = [FarmCommands.guest, GameState.local_player_id, RoverController.input_blocked, WalkAreaScene.area_id,
		WalkAreaScene.arrive_cell, BeltClaim.local_depth, MoonCave.local_depth, GameState._on_phobos_deck.duplicate(),
		GameState._on_deimos_deck.duplicate(), ZoneDepth.local_depth, ZoneDepth.local_layout, SceneSwitcher._flight_inbound,
		ZoneDepth.local_zone, ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from]
	FarmCommands.guest = false
	GameState.local_player_id = "player_1"
	SceneSwitcher._flight_inbound = false
	WalkAreaScene.area_id = area
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	if MOONS.has(path):
		var moon: String = MOONS[path][1]
		GameState.shuttle_trips["player_1"] = { "moon": moon, "ends_at": FAR_OFF }
		GameState.player_places["player_1"] = [moon, 1 if path in [BeltClaim.SCENE_PATH, MoonCave.SCENE_PATH] else 0]
		BeltClaim.local_depth = 1
		MoonCave.local_depth = 1
	elif ZONES.has(path):
		GameState.rover_zone = str(ZonePresence.DEFAULT_PLACE)
	var made: Node = (load(path) as PackedScene).instantiate()
	_root().add_child(made)
	if "change_scene" in made:
		made.set("change_scene", func(_to: String) -> void: pass)
	var found: Array[Node] = made.find_children("*", "PlaceSounds", true, false)
	var sounds: PlaceSounds = found[0] as PlaceSounds if found.size() == 1 else null
	var problem: Variant = "%s should have one set of sounds, not %d." % [path, found.size()]
	if ZONES.has(path) == found.is_empty():
		if sounds != null:
			sounds.played.connect(func(sound: StringName) -> void: _heard.append(sound))
			_step(sounds, 6.0)
			_heard.clear()
		problem = check.call(made, sounds)
	made.free()
	FarmCommands.guest = held[0]
	GameState.local_player_id = held[1]
	RoverController.input_blocked = held[2]
	WalkAreaScene.area_id = held[3]
	WalkAreaScene.arrive_cell = held[4]
	BeltClaim.local_depth = held[5]
	MoonCave.local_depth = held[6]
	GameState._on_phobos_deck = held[7]
	GameState._on_deimos_deck = held[8]
	ZoneDepth.local_depth = held[9]
	ZoneDepth.local_layout = held[10]
	SceneSwitcher._flight_inbound = held[11]
	ZoneDepth.local_zone = held[12]
	ZoneDepth.arrive_at = held[13]
	ZoneDepth.arrive_pending = held[14]
	ZoneDepth.arrive_from = held[15]
	var back: String = SaveGame.restore(kept)
	if not problem is String:
		return "The check did not finish in %s." % path
	return problem if problem != "" else back


## Steps the sounds, and the place's own line with them, as the frames would.
func _step(sounds: PlaceSounds, seconds: float) -> void:
	for i: int in roundi(seconds / 0.05):
		if "_toast_left" in sounds._place:
			sounds._place.set("_toast_left", maxf(float(sounds._place.get("_toast_left")) - 0.05, 0.0))
		for air: Node in sounds.find_children("PlaceAir", "", true, false):
			air._process(0.05)
		sounds._process(0.05)


## What is heard after `act`, over the next frames.
func _hear(sounds: PlaceSounds, act: Callable) -> Array[StringName]:
	_step(sounds, 5.0)
	_heard.clear()
	act.call()
	_step(sounds, 1.0)
	return _heard.duplicate()


## "" if each act is heard as its row says: name -> [what is heard, the act].
func _hear_all(sounds: PlaceSounds, acts: Dictionary[String, Array]) -> String:
	for act: String in acts:
		var heard: Array[StringName] = _hear(sounds, acts[act][1])
		if heard != Array(acts[act][0], TYPE_STRING_NAME, &"", null):
			return "%s should be heard as %s, got %s" % [act, acts[act][0], heard]
	return ""


## The sound that played last: its stream, loudness and pitch.
func _last(sounds: PlaceSounds) -> Array:
	var voice: AudioStreamPlayer = sounds._voices[posmod(sounds._voice - 1, SceneSounds.VOICES)]
	return [voice.stream, voice.volume_db, voice.pitch_scale]


## Every looping sound of a scene that plays or is about to.
func _backgrounds(scene: Node) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	for node: Node in scene.find_children("*", "AudioStreamPlayer", true, false):
		var player := node as AudioStreamPlayer
		if player.name == &"PlaceAir" or (player.stream is AudioStreamWAV and player.playing \
				and (player.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED):
			out.append(player.stream)
	return out


func _put(scene: Node, at: Vector3) -> void:
	(scene.get("walker") as Node3D).global_position = Vector3(at.x, 0.0, at.z)


# --- The backgrounds ----------------------------------------------------------------

func test_every_zone_has_its_one_background() -> String:
	for path: String in ZONES:
		var problem: String = _in(path, func(zone: Node, _sounds: PlaceSounds) -> String:
			var expected: Array[AudioStream] = []
			if ZONES[path] != &"":
				expected.append(PlaceSounds.AIRS[ZONES[path]])
			var got: Array[AudioStream] = _backgrounds(zone)
			return "" if got == expected else "%s has the backgrounds %s" % [path, got])
		if problem != "":
			return problem
	return ""


func test_every_moon_scene_has_its_one_background() -> String:
	for path: String in MOONS:
		var problem: String = _in(path, func(place: Node, _sounds: PlaceSounds) -> String:
			var got: Array[AudioStream] = _backgrounds(place)
			return "" if got == [PlaceSounds.AIRS[MOONS[path][0]]] else "%s has the backgrounds %s" % [path, got])
		if problem != "":
			return problem
	return ""


func test_every_crawlspace_has_one_background_and_story_places_keep_their_own() -> String:
	for area: String in WalkArea.ids():
		if area.begins_with("test"):
			continue  # test_walk_area.gd leaves its own area in the list
		if PlaceSounds.AREA_AIRS.has(area) == (area in STORY_AREAS):
			return "%s should have a background here, or sounds of its own, and not both." % area
		var problem: String = _in(WalkAreaScene.SCENE_PATH, func(scene: Node, sounds: PlaceSounds) -> String:
			var airs: Array[Node] = scene.find_children("PlaceAir", "", true, false)
			if area in STORY_AREAS:
				var expected: Array[StringName] = []
				if area == SingingCave.ID:
					expected.append_array([&"chip", &"chirp"])
				if area == QuietHouse.ID:
					expected.append_array([&"right", &"wrong"])
				return "" if airs.is_empty() and sounds._table.keys() == expected else "%s expected %s, got %s" % [area, expected, sounds._table.keys()]
			return "" if _backgrounds(scene) == [PlaceSounds.AIRS[PlaceSounds.AREA_AIRS[area]]] else "%s has the backgrounds %s" % [area, _backgrounds(scene)],
			area)
		if problem != "":
			return problem
	return ""


func test_a_background_fades_in_to_its_loudness_and_swells_with_depth() -> String:
	var parent := Node.new()
	_root().add_child(parent)
	var last: float = 0.0
	var problem: String = ""
	for depth: int in [0, 1, 3, PlaceSounds.DEEPEST, 40]:
		PlaceSounds.add_zone_air(parent, MineDepth.ZONE, depth)
		var air := parent.get_child(0) as PlaceSounds.Air
		if air.volume_linear > 0.0001:
			problem = "It should start from nothing."
		for i: int in 40:
			air._process(0.05)
		var full: float = db_to_linear(PlaceSounds.DB[&"timber"])
		if not air.playing or air.volume_linear > full * 1.001 or (depth <= PlaceSounds.DEEPEST and air.volume_linear <= last):
			problem = "At depth %d it plays at %.4f, after %.4f, of %.4f" % [depth, air.volume_linear, last, full]
		last = air.volume_linear
		air.free()
	parent.free()
	return problem


func test_leaving_a_place_leaves_no_sound_behind() -> String:
	var before: int = _root().find_children("*", "AudioStreamPlayer", true, false).size()
	for path: String in [HUB, PhobosDeep2.SCENE_PATH, SceneSwitcher.MINE_SCENE]:
		var problem: String = _in(path, func(place: Node, sounds: PlaceSounds) -> String:
			var air := place.find_children("PlaceAir", "", true, false)[0] as PlaceSounds.Air
			air._process(0.05)
			if not air.playing:
				return "%s should have its background playing." % path
			if sounds != null:
				sounds.ask(&"phone")
				sounds._process(0.05)
			var up: Node = air.get_parent()
			up.remove_child(air)
			var went_on: bool = air.playing
			up.add_child(air)
			return "It went on after leaving %s." % path if went_on else "")
		if problem != "":
			return problem
	var after: int = _root().find_children("*", "AudioStreamPlayer", true, false).size()
	return "" if after == before else "Three visits left %d players, from %d." % [after, before]


# --- The moons ----------------------------------------------------------------------

func test_the_hub_is_heard_once_for_each_event() -> String:
	return _in(HUB, func(hub: Node, sounds: PlaceSounds) -> String:
		var phobos := hub as PhobosHub
		_put(hub, Vector3(30.0, 0.0, 30.0))
		return _hear_all(sounds, {
			"a message": [[&"phone"], func() -> void: GameState.post_phone("Test line.")],
			"the recall": [[&"shuttle"], func() -> void: GameState.post_phone(Shuttle.text("expedition_warn_text"))],
			"a shut airlock": [[&"no"], func() -> void: GameState.phone_message.emit(DomeSounds.AIRLOCK_REFUSED + "Not yet.")],
			"a spool": [[&"spool"], func() -> void:
				GameState.optical_silk_spools += 1
				GameState.silk_changed.emit(GameState.optical_silk_spools)],
			"the console from too far": [[&"no"], func() -> void: phobos.console_click.activate()],
			"the same press again": [[&"no"], func() -> void: phobos.console_click.activate()],
			"the shuttle leaving the pad": [[], func() -> void:
				phobos.shuttle.take_off()
				phobos.shuttle.finish()],
			"the shuttle on the pad": [[&"thump"], func() -> void:
				phobos.shuttle.land()
				phobos.shuttle.finish()],
			"a friend's trip": [[], func() -> void:
				GameState.shuttle_trips["player_2"] = { "moon": Shuttle.PHOBOS, "ends_at": FAR_OFF }
				GameState.shuttle_trips_changed.emit()],
			"the trip's end": [[&"shuttle"], func() -> void:
				GameState.shuttle_trips.erase("player_1")
				GameState.shuttle_trips_changed.emit()],
		}))


func test_reading_a_board_or_a_hint_is_silent() -> String:
	return _in(HUB, func(hub: Node, sounds: PlaceSounds) -> String:
		var phobos := hub as PhobosHub
		_put(hub, PhobosHub.SPOTS["Board"])
		return _hear_all(sounds, {
			"the board": [[], func() -> void: phobos.board_click.activate()],
			"a tip": [[], func() -> void: phobos._toast("The dust gets into everything.")],
		}))


func test_the_landing_is_heard_when_the_ground_comes() -> String:
	return _in(HUB, func(hub: Node, sounds: PlaceSounds) -> String:
		var walker := hub.get("walker") as PhobosWalker
		walker.moon = Shuttle.PHOBOS
		for case: Array in [[0.1, false], [1.0, true]]:
			walker.global_position = Vector3(0.0, 0.0, 5.0)
			_hear(sounds, func() -> void: pass)
			walker.global_position.y = 0.5
			_heard.clear()
			walker.velocity = Vector3.ZERO
			for i: int in 2:
				walker.walk(Vector3.ZERO, 0.01)
			sounds._in_air_s = 0.0
			sounds._listen_for_landings(case[0])
			walker.global_position.y = 0.0
			walker.velocity = Vector3.DOWN
			for i: int in 3:
				walker.walk(Vector3.ZERO, 0.05)
			if not walker.is_on_floor():
				return "The walker should stand on the deck."
			_step(sounds, 0.2)
			if _heard != Array([&"land"] if case[1] else [], TYPE_STRING_NAME, &"", null):
				return "%.1f s in the air was heard as %s" % [case[0], _heard]
		return "")


## A crate with a wrong label sounds like any other, and its lock says no more than its line.
func test_every_crate_sounds_the_same() -> String:
	return _in(DeimosDeep.SCENE_PATH, func(scene: Node, sounds: PlaceSounds) -> String:
		var deck := scene as DeimosDeep
		GameState._on_deimos_deck["player_1"] = DeimosDepth.DEPTH
		var kinds: Dictionary = {}
		var first: Array = []
		for i: int in deck.crate_ids.size():
			_put(scene, deck.crate_nodes[i].global_position)
			deck.crate_mislabeled[i] = i % 2 == 0
			var heard: Array[StringName] = _hear(sounds, func() -> void: deck.crate_clicks[i].activate())
			var locked: bool = deck.crate_locked[i] and not GameState.has_kestrel_proof("player_1")
			if heard != ([&"no"] if locked else [&"take"]):
				return "Crate %s (locked %s) was heard as %s" % [deck.crate_ids[i], locked, heard]
			if not locked:
				first = first if not first.is_empty() else _last(sounds)
				kinds[deck.crate_kinds[i]] = true
				if _last(sounds) != first:
					return "Crate %s did not sound like the first." % deck.crate_ids[i]
		return "" if not kinds.is_empty() else "No crate was opened.")


func test_a_find_is_heard_on_its_own_deck_only() -> String:
	return _in(PhobosDeep2.SCENE_PATH, func(scene: Node, sounds: PlaceSounds) -> String:
		var deck := scene as PhobosDeep2
		GameState._on_phobos_deck["player_1"] = PhobosDepth.DEPTH
		var day: int = GameClock.get_day_index()
		var above: Array = PhobosDepth.layout(GameState.world_seed, day)["finds"]
		_put(scene, deck.find_nodes[0].global_position)
		CoopWalkers.moon_moved(CoopWalkers.MOON_DECK_2, deck.walker.position, 0.0, 0.0)
		return _hear_all(sounds, {
			"a friend's find on deck 1": [[], func() -> void: PhobosTests.take_at_case(GameState, str(above[0]["id"]), day)],
			"a find here": [[&"take"], func() -> void: deck.find_clicks[0].activate()],
			"the same find again": [[], func() -> void: GameState.phobos_finds_changed.emit()],
			"a find from too far": [[&"no"], func() -> void:
				_put(scene, Vector3(500.0, 0.0, 500.0))
				deck.find_clicks[1].activate()],
		}))


func test_the_finds_of_the_tunnel_the_cave_the_cache_and_the_can_are_heard() -> String:
	var day: int = GameClock.get_day_index()
	var problem: String = _in(PhobosServiceTunnel.SCENE_PATH, func(scene: Node, sounds: PlaceSounds) -> String:
		var tunnel := scene as PhobosServiceTunnel
		_put(scene, tunnel.stray_nodes[0].global_position)
		return _hear_all(sounds, { "a new kind of stray, and the word of it": [[&"take", &"phone"], func() -> void: tunnel.stray_clicks[0].activate()] }))
	if problem == "":
		problem = _in(MoonCave.SCENE_PATH, func(_scene: Node, sounds: PlaceSounds) -> String:
			var ids: Array = (sounds._place as MoonCave)._finds.keys()
			return _hear_all(sounds, {
				"a find in the ice": [[&"take"], func() -> void:
					GameState.moon_finds_taken = PhobosDepth.with_taken(GameState.moon_finds_taken, day, str(ids[0]))
					GameState.moon_finds_changed.emit()],
				"a find of another depth": [[], func() -> void:
					GameState.moon_finds_taken = PhobosDepth.with_taken(GameState.moon_finds_taken, day, "elsewhere")
					GameState.moon_finds_changed.emit()],
			}))
	if problem == "":
		problem = _in(SceneSwitcher.DEIMOS_SCENE, func(_scene: Node, sounds: PlaceSounds) -> String:
			return _hear_all(sounds, {
				"the cache": [[&"take"], func() -> void:
					GameState.deimos_cache = { "day": day, "opened": true }
					GameState.deimos_cache_changed.emit()],
				"the cache with no proof, on a wrong-label day": [[&"no"], func() -> void:
					(sounds._place as DeimosHub)._toast("Wrong label (marked 'DRILL SPARES'). " + GameState.DEIMOS_CACHE_LOCKED_LINE)],
			}))
	if problem == "":
		problem = _in(SceneSwitcher.BELT_SCENE, func(_scene: Node, sounds: PlaceSounds) -> String:
			return _hear_all(sounds, { "the can": [[&"take"], func() -> void: GameState.catch_belt_spider()] }))
	return problem


## The walker goes down a claim or a cave without a new scene, to finds with other names.
func test_a_find_after_going_deeper_is_still_heard() -> String:
	return _in(BeltClaim.SCENE_PATH, func(scene: Node, sounds: PlaceSounds) -> String:
		var claim := scene as BeltClaim
		var day: int = GameClock.get_day_index()
		var take: Callable = func(index: int) -> void: GameState.take_belt_find(str(claim._samples.keys()[index]), day)
		if _hear(sounds, take.bind(0)) != [&"take"]:
			return "The first sample was heard as %s" % [_heard]
		GameState.player_places["player_1"] = [BeltDepth.ZONE, 2]
		BeltClaim.local_depth = 2
		claim._build_claim(false)
		return "" if _hear(sounds, take.bind(0)) == [&"take"] else "One claim down it was heard as %s" % [_heard])


func test_what_is_let_go_in_this_claim_thumps() -> String:
	return _in(BeltClaim.SCENE_PATH, func(_scene: Node, sounds: PlaceSounds) -> String:
		GameState.crystal_ore = 9
		return _hear_all(sounds, {
			"a dropped crate": [[&"thump"], func() -> void: GameState.drop_item("crystal_ore")],
			"one fetched back": [[], func() -> void: GameState.fetch_floater(str(GameState.floaters_now()[0]["id"]))],
			"one a friend drops a claim deeper": [[], func() -> void:
				GameState.player_places["player_2"] = [BeltDepth.ZONE, 2]
				GameState.shuttle_trips["player_2"] = { "moon": BeltDepth.ZONE, "ends_at": FAR_OFF }
				GameState.drop_item("crystal_ore", "player_2")],
		}))


## The balance takes the wrong instrument without a sound, as it does the right one.
func test_a_wrong_instrument_makes_no_sound_of_its_own() -> String:
	return _in(SceneSwitcher.BELT_SCENE, func(scene: Node, sounds: PlaceSounds) -> String:
		var belt := scene as BeltHub
		_put(scene, Vector3.ZERO)
		for line: String in ["belt_weigh_wrong", "belt_weigh_ok", "moon_badge_wrong", "moon_badge_ok"]:
			if Shuttle.text(line) == "":
				return "There is no line %s any more." % line
			var heard: Array[StringName] = _hear(sounds, func() -> void: belt._toast(Shuttle.text(line)))
			if not heard.is_empty():
				return "%s was heard as %s" % [line, heard]
		return "")


func test_a_pass_and_a_fail_play_the_same_stream() -> String:
	return _in(HUB, func(_hub: Node, sounds: PlaceSounds) -> String:
		var first: Array = []
		for result: String in [CalUncertainty.PASS, CalUncertainty.FAIL]:
			for in_tolerance: bool in [true, false]:
				var heard: Array[StringName] = _hear(sounds, func() -> void: GameState.calibration_recorded.emit({
					"performed_by": GameState.local_player_id, "result": result, "as_found_in_tolerance": in_tolerance }))
				first = first if not first.is_empty() else _last(sounds)
				if heard != [&"stamp"] or _last(sounds) != first:
					return "%s, in tolerance %s, was heard as %s" % [result, in_tolerance, heard]
		return "")


func test_every_refusal_line_still_exists() -> String:
	for key: String in PlaceSounds.REFUSALS:
		if Shuttle.text(key).get_slice("%", 0).length() < 10 or not PlaceSounds.is_refusal(Shuttle.text(key)):
			return "The line %s is gone, or starts with a number." % key
	for line: String in [PhobosDepth.TOO_FAR_TEXT, PhobosDepth2.TOO_FAR_TEXT, DeimosDepth.TOO_FAR_TEXT,
			PhobosServiceTunnel.TOO_FAR_TEXT, DeimosDepth.LOCKED_REFUSAL_TEXT, "WAY DOWN: The lab is not ready."]:
		if not PlaceSounds.is_refusal(line):
			return "\"%s\" should be a refusal." % line
	return "" if not PlaceSounds.is_refusal("") and not PlaceSounds.is_refusal("WAY DOWN") else "An empty line is no refusal."


func test_opening_a_moon_and_a_load_are_silent() -> String:
	return _in(HUB, func(_hub: Node, sounds: PlaceSounds) -> String:
		sounds._hush()
		_heard.clear()
		GameState.post_phone("Morning lines.")
		GameState.phone_message.emit(DomeSounds.AIRLOCK_REFUSED + "Not yet.")
		sounds._process(2.0)  # one long first frame
		if not _heard.is_empty():
			return "Opening it was heard as %s" % [_heard]
		var here: PackedByteArray = SaveGame.to_bytes(SaveGame.snapshot())
		var problems: Array[String] = []
		var heard: Array[StringName] = _hear(sounds, func() -> void:
			GameState.post_phone("A line from inside the load.")
			var loaded: Dictionary = SaveGame.from_bytes(here, "Test")
			problems.append(loaded["problem"] if loaded.has("problem") else SaveGame.restore(loaded["data"])))
		return "" if problems == [""] and heard.is_empty() else "A load was heard as %s (%s)" % [heard, problems])


# --- The crawlspaces ----------------------------------------------------------------

func test_a_lever_is_heard_whatever_it_does_and_a_door_when_it_opens() -> String:
	return _in(WalkAreaScene.SCENE_PATH, func(scene: Node, sounds: PlaceSounds) -> String:
		var mine := scene as WalkAreaScene
		GameState.player_places["player_1"] = [mine.area.id, 0]
		var at: Vector3 = mine.area.cell_to_world(mine.area.levers[0]["cell"])
		_put(scene, at)
		var lever := mine.lever_clicks["l0"] as Clickable
		return _hear_all(sounds, {
			"the lever": [[&"lever", &"door"], func() -> void:
				lever.activate()
				var state: WalkAreaState = GameState.walk_area_state(mine.area.id)
				if state.pull_lever("l0") == "":
					GameState.save_walk_area(mine.area.id, state)],
			"a lever that is down already": [[&"lever"], func() -> void: lever.activate()],
			"the same with the key": [[&"lever"], func() -> void: mine._interactions["lever:l0"][0].call()],
			"a lever from too far": [[], func() -> void:
				_put(scene, Vector3(500.0, 0.0, 500.0))
				lever.activate()],
			"a message nobody can read here": [[], func() -> void: GameState.post_phone("Test line.")],
		}), MineCrawl.ID)


func test_reading_a_note_and_typing_a_code_are_no_levers() -> String:
	var act: Callable = func() -> void: pass
	return _in(WalkAreaScene.SCENE_PATH, func(scene: Node, _sounds: PlaceSounds) -> String:
		var area: WalkArea = (scene as WalkAreaScene).area
		var click := Clickable.new()
		var problem: String = ""
		for piece: Dictionary in area.pieces:
			var wraps: bool = PlaceSounds.with_lever(scene as WalkAreaScene, "piece:" + str(piece["id"]), click, act) != act
			if wraps != (str(piece["kind"]) in ["valve", "socket", "block"]):
				problem = "A %s should %s a lever's sound." % [piece["kind"], "not have" if wraps else "have"]
		for key: String in ["log:x", "keypad:x", "cache:x", "hatch", "stairs:x", "fish:x", "quiet_house:x", ""]:
			if PlaceSounds.with_lever(scene as WalkAreaScene, key, click, act) != act:
				problem = "%s is no lever." % key
		click.free()
		return problem, AquiferCrawl.ID)


func test_ones_own_steps_keep_time_with_the_walk() -> String:
	return _in(WalkAreaScene.SCENE_PATH, func(scene: Node, sounds: PlaceSounds) -> String:
		var model: WalkerModel = (scene as WalkAreaScene).walker.model
		var counts: Array[int] = []
		for speed: float in [0.0, Walker.SPEED_MPS * 0.5, Walker.SPEED_MPS]:
			_step(sounds, 1.0)
			model._motion.reset()
			_heard.clear()
			model.speed_mps = speed
			for i: int in 200:  # 5 s
				model._motion.advance(model, 0.025)
				sounds._process(0.025)
			model.speed_mps = 0.0
			if _heard.any(func(sound: StringName) -> bool: return sound != &"step"):
				return "Walking was heard as %s" % [_heard]
			counts.append(_heard.size())
		if counts[0] != 0 or counts[1] < 2 or counts[2] <= counts[1] or counts[2] > 5.0 * WalkerMotion.MAX_STEPS_PER_S / 2.0 + 1.0:
			return "Standing, slow and at full pace, 5 s had %s steps" % [counts]
		return "", QuietHouse.ID)


func test_no_steps_while_climbing_asleep_or_in_the_air() -> String:
	return _in(WalkAreaScene.SCENE_PATH, func(scene: Node, sounds: PlaceSounds) -> String:
		var walker: PhobosWalker = (scene as WalkAreaScene).walker
		walker.model.speed_mps = 3.0
		walker.velocity.y = 0.0
		for why: String in ["", "climbing", "asleep", "airborne", "landed"]:
			walker.climbing = why == "climbing"
			walker.asleep = why == "asleep"
			walker.global_position.y = 1.0 if why == "airborne" else 0.0
			_heard.clear()
			for phase: float in [0.0, PI]:
				walker.model._motion._phase = phase
				sounds._process(0.6)
			var want: int = 1 if why in ["", "landed"] else 0
			if _heard.count(&"step") != want:
				return "%s: %s steps, not %d" % ["Walking" if why == "" else why, _heard.count(&"step"), want]
			if why == "airborne":  # The foot comes down in the air; touching the ground is not a step.
				walker.global_position.y = 0.0
				sounds._process(0.1)
				if _heard.count(&"step") != 0:
					return "Landing was heard as a step."
		return "", QuietHouse.ID)


# --- The files and the table --------------------------------------------------------

func test_a_loop_has_no_click_where_it_starts_again() -> String:
	for sound: StringName in LOOPS:
		var data: PackedByteArray = AudioStreamWAV.load_from_file("res://assets/sounds/place_%s.wav" % sound).data
		var count: int = data.size() / 2
		var sum: float = 0.0
		for i: int in range(1, count):
			sum += float(data.decode_s16(i * 2) - data.decode_s16(i * 2 - 2)) ** 2
		var usual: float = sqrt(sum / (count - 1))
		var seam: int = absi(data.decode_s16(0) - data.decode_s16(count * 2 - 2))
		if seam > 3.5 * usual:
			return "%s jumps by %d at its seam, and by %.0f from one sample to the next." % [sound, seam, usual]
	return ""


func test_every_wav_is_mono_under_the_peak_and_the_piece_is_small() -> String:
	var bytes: int = 0
	for sound: StringName in LOOPS + ONE_SHOTS:
		var path: String = "res://assets/sounds/place_%s.wav" % sound
		var made: AudioStreamWAV = load(path) as AudioStreamWAV
		if made == null or made.stereo or made.mix_rate != 32000:
			return "%s should load as mono at 32 kHz" % path
		if (made.loop_mode == AudioStreamWAV.LOOP_FORWARD) != (sound in LOOPS):
			return "%s has loop mode %d" % [path, made.loop_mode]
		if sound in LOOPS and (made.get_length() < 7.99 or made.get_length() > 12.01):
			return "%s lasts %.1f s" % [path, made.get_length()]
		var raw: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
		var peak: int = 0
		for i: int in range(0, raw.data.size() - 1, 2):
			peak = maxi(peak, absi(raw.data.decode_s16(i)))
		if peak / 32768.0 > PEAK_LIMIT or peak / 32768.0 < 0.5:
			return "%s peaks at %.3f" % [path, peak / 32768.0]
		bytes += raw.data.size()
	return "" if bytes < 5000000 else "The sounds take %d bytes" % bytes


## The root mean square of a file, dB.
func _rms_db(path: String) -> float:
	var data: PackedByteArray = AudioStreamWAV.load_from_file(path).data
	var sum: float = 0.0
	for i: int in range(0, data.size() - 1, 2):
		sum += (data.decode_s16(i) / 32768.0) ** 2
	return 10.0 * log(sum / (data.size() / 2)) / log(10.0)


func test_everything_is_quieter_than_in_the_dome_and_in_one_table() -> String:
	for sound: StringName in SHARED:
		if PlaceSounds.MOONS[sound][0] != DomeSounds.SOUNDS[sound][0] or PlaceSounds.MOONS[sound][1] >= DomeSounds.SOUNDS[sound][1]:
			return "%s should be the dome's own sound, and quieter." % sound
	for table: Dictionary in [PlaceSounds.CRAWL, PlaceSounds.MOONS]:
		for sound: StringName in table:
			if table[sound][1] != PlaceSounds.DB[sound]:
				return "%s takes its loudness from somewhere else than the table." % sound
	# As it comes out: what the file holds and what the table adds.
	var dome: float = _rms_db("res://assets/sounds/dome_air.wav") + DomeSounds.AIR_DB
	for air: StringName in PlaceSounds.AIRS:
		var loud: float = _rms_db(PlaceSounds.AIRS[air].resource_path) + PlaceSounds.DB[air]
		if loud >= dome - 1.0:
			return "%s comes out at %.1f dB, and the dome's air at %.1f dB." % [air, loud, dome]
	return ""


func test_sounds_are_on_the_slider_and_add_nothing_to_the_save() -> String:
	return _in(HUB, func(hub: Node, sounds: PlaceSounds) -> String:
		for player: Node in hub.find_children("*", "AudioStreamPlayer", true, false):
			if (player as AudioStreamPlayer).bus != &"Master":
				return "%s is not on the bus that the volume slider sets." % player.name
		var before: Dictionary = GameState.farm_to_dict()
		for sound: StringName in PlaceSounds.MOONS:
			sounds.ask(sound)
		_step(sounds, 1.0)
		return "" if GameState.farm_to_dict() == before else "Playing sounds changed the farm.")

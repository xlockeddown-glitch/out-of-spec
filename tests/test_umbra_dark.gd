extends RefCounted

const D := preload("res://scripts/quest/umbra_dark.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const HOUR := 1.0 / 24.0
var _wide := preload("res://tests/test_umbra_widest.gd").new()
var _coop := _wide._coop
var _net := _wide._net


func _start(farm: Node) -> void:
	Offers._before_dark(farm)
	_coop._story._offer(farm, UmbraQuests.DARK)
	farm.umbra_changed.emit()


func test_only_free_walkers_on_the_ledge_after_the_staff() -> String:
	return _wide._meters._alone(func(farm: Node, w: Node, _heard: Array[int]) -> String:
		var me: String = farm.local_player_id
		Offers._before_dark(farm)
		farm.quest_state.erase(UmbraQuests.WIDEST)
		_coop._story._offer(farm, UmbraQuests.DARK)
		_wide._trip(farm, me)
		if farm.quest_state.has("dark") or farm.umbra_dark(0, 0.0).ok:
			return "Offered before quest five."
		_start(farm)
		if farm.umbra_dark(D.CAP_ON, 0.0).ok or farm.umbra_dark(D.END - 1, 0.0).ok:
			return "Read in daylight or skipped the scene."
		GameClock.elapsed_days += 3 * HOUR
		farm.robots["robot_9"] = {}
		for who: String in [farm.MANAGER_ID, "robot_9", "absent"]:
			if farm.umbra_dark(0, 0.0, who).said != UmbraMeters.line("players_only"):
				return "Admitted " + who
		for args: Array in [[], [1], [0, 0], [0, 0.0, me]]:
			if FarmCommands.problem(&"umbra_dark", args) == "":
				return "Bad arguments passed."
		for at: int in [0, D.CAP_ON]:
			w.on_moon[me].moon = Shuttle.PHOBOS
			if farm.umbra_dark(at, 0.0).ok:
				return "Read from the hub."
			w.on_moon[me].moon = UmbraLedge.ROOM
			w.lines[me] = {}
			if farm.umbra_dark(at, 0.0).ok:
				return "Hands busy."
			w.lines.erase(me)
			w.riding[me] = "rover_1"
			if farm.umbra_dark(at, 0.0).ok:
				return "Riding."
			w.riding.erase(me)
			if farm.umbra_dark(at, NAN).ok or not farm.umbra_dark(at, 0.0).ok:
				return "Bad refusal on the ledge."
		return "")


func _save(farm: Node) -> String:
	var until: float = farm.shuttle_trips[farm.local_player_id].ends_at
	var why: String = _wide._reload(farm)
	if why == "":
		_wide._trip(farm, farm.local_player_id)
		farm.shuttle_trips[farm.local_player_id].ends_at = until
	return why


func test_solo_recall_then_meter_and_evening() -> String:
	for choice: float in [1.0, 2.0]:
		var why: String = _wide._meters._alone(func(farm: Node, _w: Node, _heard: Array[int]) -> String:
			_start(farm)
			var xp: int = farm.lab_xp
			_wide._trip(farm, farm.local_player_id)
			for at: int in D.END:
				if at == D.BITE:
					GameClock.elapsed_days += 2 * HOUR
				if at == D.BEAD:
					GameClock.elapsed_days += 3 * HOUR
				var result: Dictionary = farm.umbra_dark(at, choice if at == D.OFFER else 0.0)
				if not result.ok or farm.umbra_dark(at, 0.0).ok:
					return "Line %d: %s" % [at, result]
				if at == D.OFFER and (farm.umbra_dark(at, 3.0 - choice).ok or farm.umbra_state.lamp != choice):
					return "Changed an answer."
				if at in [D.QUIET, D.OFFER, D.END - 1] and _save(farm) != "":
					return "Lost the scene at %d." % at
			GameClock.elapsed_days = 11.5
			if farm.umbra_dark(D.CAP_ON, 0.0).ok or farm.lab_xp != xp:
				return "The end of the trip counted as a reading."
			GameClock.elapsed_days = 12.25
			_wide._trip(farm, farm.local_player_id)
			GameClock.elapsed_days += 3 * HOUR
			for at: int in [D.CAP_ON, D.CAP_OFF, D.LUX]:
				var raw: Dictionary = farm.umbra_dark(D.LUX, 4.1)
				if raw.ok or raw.said != UmbraCase.hint("cap_forgotten") or "3" in raw.said:
					return "Wrong hint."
				if not farm.umbra_dark(at, 3.0 if at == D.LUX else 0.0).ok or _save(farm) != "":
					return "Lost meter step %d." % at
			if farm.umbra_stage != "dark" or farm.lab_xp != xp + 110 or farm.umbra_dark(D.LUX, 3.0).ok:
				return "Wrong completion."
			var said := D.line("evening")
			if _coop._story._called(farm, said):
				return "Lin called before evening."
			GameClock.elapsed_days = 12.5
			farm._on_time_advanced(0.001)
			farm._post_bedtime_forecast(GameClock.get_day_index())
			return "" if _coop._story._senders(farm, said) == ["Lin"] else "Expected one call from Lin.")
		if why != "":
			return why
	return ""


func test_guest_leaves_mid_scene_and_another_finishes() -> String:
	return _net._play(func(farm: Node, guest: Node) -> String:
		_start(farm)
		var xp: int = farm.lab_xp
		var who: String = guest.commands.state.local_player_id
		_wide._trip(farm, who)
		GameClock.elapsed_days += 3 * HOUR
		for at: int in [0, D.CAP_ON, D.CAP_OFF, D.LUX]:
			var got: Variant = _net._ask(guest, &"umbra_dark", [at, 3.0 if at == D.LUX else 0.0])
			if not got.ok:
				return "Guest step %d: %s." % [at, got]
		var other: Node = _coop._join()
		if other == null or other.commands.state.umbra_state != farm.umbra_state:
			return "Missing late join progress."
		guest.leave()
		if not _net._both(func() -> bool: return _net._host_end.players.size() == 2):
			return "No departure."
		_net._stopped.clear()
		CoopSession.players.assign(_net._host_end.players)
		var reader: String = other.commands.state.local_player_id
		_wide._trip(farm, reader)
		_wide._trip(farm, farm.local_player_id)
		GameClock.elapsed_days += 2 * HOUR
		for at: int in D.END:
			if at == D.BEAD:
				GameClock.elapsed_days += 3 * HOUR
			if not _net._ask(other, &"umbra_dark", [at, 2.0 if at == D.OFFER else 0.0]).ok:
				return "Guest stopped at %d." % at
			if at == D.OFFER and farm.umbra_dark(at, 1.0).ok:
				return "Overwrote the guest's choice."
			if not farm.umbra_dark(at, 0.0).ok:
				return "Host missed the shared answer at %d." % at
		farm.update_quests([] as Array[String], false)
		if not _coop._shared(farm, [other]) or farm.umbra_state.audience[who] != 1 or farm.umbra_state.lamp != 2:
			return "Guest's place or answer lost."
		if farm.lab_xp != xp + 110 or other.commands.state.lab_xp != farm.lab_xp:
			return "Wrong shared pay."
		# A later trip starts the part-way reader over; a finished one keeps the end.
		farm._fly_party([who, reader] as Array[String], Shuttle.PHOBOS, Shuttle.trip_end(GameClock.elapsed_days), false)
		if farm.umbra_state.audience.has(who) or farm.umbra_state.audience.get(reader) != D.END:
			return "Wrong places on the later trip: %s." % farm.umbra_state.audience
		return "" if D.valid(farm.umbra_state) and _coop._shared(farm, [other]) else "Copies differ.")


func test_early_lines_wait_once_the_light_is_back() -> String:
	return _wide._meters._alone(func(farm: Node, _w: Node, _heard: Array[int]) -> String:
		_start(farm)
		_wide._trip(farm, farm.local_player_id)
		GameClock.elapsed_days += 5.5 * HOUR
		for at: int in [0, D.BITE - 1]:
			farm.umbra_state.audience = {farm.local_player_id: at} if at > 0 else {}
			if farm.umbra_dark(at, 0.0).ok:
				return "Line %d played in the returned light." % at
		return "")


func test_old_and_invalid_saves() -> String:
	return _wide._meters._alone(func(farm: Node, _w: Node, _heard: Array[int]) -> String:
		_start(farm)
		var saved: Dictionary = farm.farm_to_dict()
		for key: String in ["audience", "watched", "lamp", "lux_step", "lin_due"]:
			saved.umbra_state.erase(key)
		if farm.farm_from_dict(saved) != "" or not farm.umbra_state.audience.is_empty():
			return "An old book couldn't start."
		var old: Dictionary = saved.umbra_state
		var who: String = farm.HOST_PLAYER_ID
		for bad: Dictionary in [{"lamp": 3}, {"lux_step": 1.5}, {"lin_due": true}, {"lin_due": 1}, {"audience": []},
				{"audience": {who: 0}}, {"audience": {who: D.END}}, {"lamp": 1, "audience": {who: D.END + 1}}]:
			saved.umbra_state = old.merged(bad, true)
			if farm.farm_dict_problem(saved) == "":
				return "Loaded %s." % bad
		return "")


func test_benches_and_phone() -> String:
	var pages := _wide._pages
	var trip := preload("res://tests/test_umbra_ledge.gd").new()
	return await pages._play(false, "sided", UmbraQuests.spot(0), func() -> String:
		pages._root().content_scale_size = Vector2i(844, 390)
		return await trip._visit(_show.bind(trip)))


# Places the trip so the dark begins `seconds` from now. Negative is after it began.
func _dark_in(trip: RefCounted, seconds: float) -> void:
	var offset := UmbraRing.num("offset_h") * HOUR
	var departure := GameClock.elapsed_days + seconds / GameClock.DEFAULT_SECONDS_PER_DAY - offset
	GameState.shuttle_trips[trip.HOST] = {"moon": Shuttle.PHOBOS, "ends_at": Shuttle.trip_end(departure)}


# Down and up, since a focused button would answer on the release.
func _tap(event: InputEvent) -> void:
	for down: bool in [true, false]:
		var copy := event.duplicate() as InputEvent
		copy.set(&"pressed", down)
		_wide._pages._root().push_input(copy)


func _key(code: Key) -> void:
	_tap(_wide._pages._world._press(code))


func _pad(button: JoyButton) -> void:
	_tap(preload("res://tests/test_pad_keyboard.gd").new()._pad(button))


func test_scene_controls_and_view() -> String:
	var pages := _wide._pages
	var trip := preload("res://tests/test_umbra_ledge.gd").new()
	return await pages._play(false, "sided", UmbraQuests.spot(0), func() -> String:
		return await trip._visit(_controls.bind(trip)))


func _controls(trip: RefCounted) -> String:
	var pages := _wide._pages
	_start(GameState)
	GameClock.elapsed_days = 10.0
	_dark_in(trip, 50.0)
	var room: WalkAreaScene = trip._ledge()
	await pages._world._frames(3)
	room.walker.position.x += 0.6
	room._process(0.01)
	_dark_in(trip, 8.0)
	room._process(5.0)
	if room.camera.rotation_degrees.x < -20:
		return "A step before the dark lost the view."
	room.walker.position = Vector3(3.35, room.walker.position.y, 2.8)
	room._process(0.01)
	if not is_equal_approx(room.camera.rotation_degrees.x, -30.0):
		return "Walking during the bite kept the camera."
	_dark_in(trip, -30.0)
	GameState.umbra_state.audience.clear()
	room._process(0.01)
	var ui := room.ledge.performance.panel
	for i: int in D.OFFER + 8:
		_key(KEY_E)
		room._process(0.01)
	if GameState.umbra_state.audience.get(trip.HOST) != D.OFFER or GameState.umbra_state.lamp != 0 or not ui.keys.take.is_visible_in_tree():
		return "Mashing E: %s." % GameState.umbra_state.audience
	_key(KEY_RIGHT)
	_key(KEY_E)
	if GameState.umbra_state.lamp != 0:
		return "Answered before the offer settled."
	room._process(0.7)
	_key(KEY_SPACE)
	_pad(JOY_BUTTON_RIGHT_STICK)
	if GameState.umbra_state.lamp != 0:
		return "The hop answered."
	_key(KEY_E)
	if GameState.umbra_state.lamp != 1:
		return "Left or right then E didn't take it."
	for how: String in ["unpicked", "pad"]:
		room._process(0.01)
		GameState.umbra_state.lamp = 0
		GameState.umbra_state.audience[trip.HOST] = D.OFFER
		room._process(0.01)
		room._process(0.7)
		if how == "unpicked":
			ui.keys.keep.grab_focus()
			_key(KEY_ENTER)
			_pad(JOY_BUTTON_A)
			if GameState.umbra_state.lamp != 0:
				return "Answered without choosing."
			GameState.umbra_state.audience[trip.HOST] = D.OFFER - 1
			room._process(0.01)
			continue
		_pad(JOY_BUTTON_DPAD_RIGHT)
		_pad(JOY_BUTTON_DPAD_RIGHT)
		_pad(JOY_BUTTON_A)
		if GameState.umbra_state.lamp != 2:
			return "The pad couldn't keep it."
	room.free()
	GameState.umbra_state.audience[trip.HOST] = D.END
	GameState.umbra_state.watched = true
	room = trip._ledge()
	room._process(5.0)
	var show := room.ledge.performance
	if show.people.size() != 11 or show.panel.keys.next.is_visible_in_tree() or not is_equal_approx(room.camera.rotation_degrees.x, -30.0):
		return "Only the meter is left: the Society should just sit."
	GameState.umbra_state.audience.clear()
	_dark_in(trip, -100.0)
	room.walker.position = room.area.cell_to_world(UmbraLedge.LAND)
	room._process(0.01)
	if not show.panel.meter.is_visible_in_tree() or show.panel.readings.text != D.line("light"):
		return "No word about a later trip."
	_key(KEY_E)
	return "" if trip._swaps == [SceneSwitcher.PHOBOS_SCENE] else "E at the arrival spot didn't follow the rope: %s." % [trip._swaps]


func _show(trip: RefCounted) -> String:
	var pages := _wide._pages
	_start(GameState)
	var room: WalkAreaScene = trip._ledge()
	var show := room.ledge.performance
	if show == null or show.people.size() != 11 or RoverController.input_blocked:
		return "Missing seats or movement locked."
	var boxes: Array[AABB] = []
	for person: NpcFigure in show.people:
		var box := AABB(person.position + Vector3.UP * 0.3, Vector3.ZERO)
		for part: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
			if part.is_visible_in_tree():
				for p: Vector3 in part.mesh.get_faces():
					box = box.expand(part.global_transform * p)
		if box.position.y < 0.94 or box.end.y < 1.8 or box.end.z > 2.5 or person.basis.z.normalized() != Vector3.BACK:
			return "Seat off the bench at %s: %s" % [person.position, box]
		for other: AABB in boxes:
			if other.intersects(box):
				return "Overlapping seats %s and %s" % [other, box]
		boxes.append(box)
	await pages._world._frames(5)
	var ui := show.panel
	var book: Dictionary = GameState.umbra_state
	room._process(5.0)
	if GameState.umbra_state.audience.get(trip.HOST) != 1 or room.camera.rotation_degrees.x < -20:
		return "Automatic line or tilt failed."
	room.walker.position.x += 0.6
	room._process(0.01)
	if not is_equal_approx(room.camera.rotation_degrees.x, -30.0):
		return "Walking didn't release the camera."
	for how: String in ["key", "pad", "mouse"]:
		pages._root().content_scale_factor = {"key": 1.0, "pad": 1.15, "mouse": 1.25}[how]
		book = GameState.umbra_state
		book.lamp = 0
		book.lux_step = D.OPEN
		for at: int in [11, D.GLOW, D.COVER, D.OFFER]:
			book.audience[trip.HOST] = at
			await pages._world._frames(5)
			var screen: Rect2 = ui.get_viewport_rect()
			var words: Rect2 = ui.story.get_parent().get_global_rect()
			var meter: Rect2 = ui.meter.get_parent().get_global_rect()
			if not screen.encloses(words) or not screen.encloses(meter) or words.intersects(meter):
				return "%s at %d: %s and %s in %s." % [how, at, words, meter, screen]
			if show.lamp.visible != (at >= D.GLOW) or (at == D.COVER and show.lamp.light_energy >= 1.0):
				return "Wrong lamp at %d." % at
		# Pad A leaves from the rope, so press the panel from over by the benches.
		room.walker.position.x = 3.35
		room.walker.position.z = 2.8
		room._process(0.7)
		var key: Button = ui.keys.keep
		if ui.speech.get_global_rect().intersects(key.get_global_rect()) or not key.is_visible_in_tree():
			return "No room for the choice."
		if how != "mouse":
			for i: int in 8:
				if not key.has_focus():
					_key(KEY_RIGHT)
		pages._press(how, key.get_global_rect().get_center())
		await pages._world._frames(4)
		if GameState.umbra_state.lamp != 2 or ui.speech.text != D.line("lines/25/Desmond/1"):
			return "No reply by %s: %s." % [how, ui.speech.text]
	return ""


# The offer is up and settled, with the walker over by the benches.
func _at_offer(check: Callable) -> String:
	var pages := _wide._pages
	var trip := preload("res://tests/test_umbra_ledge.gd").new()
	return await pages._play(false, "sided", UmbraQuests.spot(0), func() -> String:
		return await trip._visit(func() -> String:
			_start(GameState)
			GameClock.elapsed_days = 10.0
			_dark_in(trip, -30.0)
			var room: WalkAreaScene = trip._ledge()
			await pages._world._frames(3)
			GameState.umbra_state.audience[trip.HOST] = D.OFFER
			room.walker.position = Vector3(3.35, room.walker.position.y, 2.8)
			room._process(0.01)
			room._process(0.7)
			return await check.call(room)))


func test_a_small_window_gets_readable_words_and_finger_keys() -> String:
	return await _at_offer(func(room: WalkAreaScene) -> String:
		var root := (Engine.get_main_loop() as SceneTree).root
		var kept: Array = [root.size, root.content_scale_size, CoopSession.players.duplicate()]
		var why := _sizes(root, room)
		CoopSession.players.assign(kept[2])
		root.size = kept[0]
		root.content_scale_size = kept[1]
		return why)


func _sizes(root: Window, room: WalkAreaScene) -> String:
	var ui := room.ledge.performance.panel
	var coop := room.ledge.coop
	CoopSession.players.assign(["player_1", "player_2"])
	for dim: Vector2i in [Vector2i(844, 390), Vector2i(1920, 1080)]:
		root.size = dim
		root.content_scale_size = GameSettings.units_for(dim)
		coop._process(0.0)
		room._process(0.01)
		var px := PhoneZoom.pixels()
		var small := PhoneZoom.is_small()
		if small != (dim.x < 1000):
			return "The window did not take the size %s." % dim
		var banner: float = coop._strip.get_theme_font_size(&"font_size") * px
		var said: float = ui.speech.get_theme_font_size(&"font_size") * px
		var key: float = ui.keys.take.custom_minimum_size.y * px
		if small and (banner < 12.0 or said < 12.0 or key < 48.0):
			return "Too small: banner %.1f, words %.1f, key %.1f pixels." % [banner, said, key]
		if not small and (coop._strip.get_theme_font_size(&"font_size") != CoopUI.STRIP_WORDS or ui.keys.take.custom_minimum_size.y != 40.0):
			return "A larger window changed too."
		var top: float = (ui.story.get_parent() as Control).offset_top
		if small and top < coop.strip_bottom() or not small and top != 8.0:
			return "The panel starts at %.0f under a banner ending at %.0f." % [top, coop.strip_bottom()]
	return ""


func test_pad_tether_passes_the_panel() -> String:
	return await _at_offer(func(room: WalkAreaScene) -> String:
		var ui := room.ledge.performance.panel
		var was := PhobosWalker.tethered
		ui.keys.take.grab_focus()
		for focused: Button in [ui.keys.keep, ui.keys.take]:
			focused.grab_focus()
			var before := PhobosWalker.tethered
			_pad(JOY_BUTTON_X)
			if PhobosWalker.tethered == before or not focused.has_focus() or ui._picked:
				PhobosWalker.tethered = was
				return "X didn't just toggle the tether."
		PhobosWalker.tethered = was
		for button: JoyButton in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
			var held: Control = ui.get_viewport().gui_get_focus_owner()
			_pad(button)
			if ui.get_viewport().gui_get_focus_owner() == held:
				return "D-pad %d didn't move." % button
		var last: Control = ui.get_viewport().gui_get_focus_owner()
		_key(KEY_LEFT)
		if ui.get_viewport().gui_get_focus_owner() == last or PhobosWalker.tethered != was:
			return "The left arrow stopped moving focus."
		return "")


func test_walking_away_drops_the_pick() -> String:
	return await _at_offer(func(room: WalkAreaScene) -> String:
		var ui := room.ledge.performance.panel
		_key(KEY_RIGHT)
		room.walker.position.x -= 1.0
		room._process(0.01)
		if not ui._picked:
			return "The picking tap's own steps dropped the pick."
		room.walker.position.x -= 1.0
		room._process(0.01)
		if ui.keys.take.has_focus() or ui.keys.keep.has_focus():
			return "A choice kept focus after walking."
		_key(KEY_E)
		if GameState.umbra_state.lamp != 0:
			return "E answered after walking away."
		_key(KEY_RIGHT)
		_key(KEY_E)
		return "" if GameState.umbra_state.lamp != 0 else "Couldn't pick again.")


func test_unread_meter_still_restarts_a_part_way_reader() -> String:
	return _wide._meters._alone(func(farm: Node, _w: Node, _heard: Array[int]) -> String:
		_start(farm)
		var who: String = farm.local_player_id
		farm.umbra_state.audience = {who: D.BITE}
		_wide._trip(farm, who)
		D.new_trip(farm, who)
		if farm.umbra_state.audience.get(who) != D.BITE:
			return "Lost a place nobody had passed."
		farm.umbra_state.lamp = 1
		farm.umbra_state.watched = true
		D.new_trip(farm, who)
		return "" if farm.umbra_stage == "sided" and not farm.umbra_state.audience.has(who) else "Kept a part-way place.")


func test_the_ledge_shows_what_this_player_knows_of_the_lamp() -> String:
	return await _at_offer(func(room: WalkAreaScene) -> String:
		var me: String = GameState.local_player_id
		var ui := room.ledge.performance.panel
		for asked: bool in [false, true]:
			NpcMoods.bond(GameState, "desmond", me, true).fired["umbra:lamp"] = 1 if asked else 2
			for at: int in [16, 18, 24]:
				# Off the line and back, so the panel draws it again.
				for step: int in [at - 1, at]:
					GameState.umbra_state.audience[me] = step
					room._process(0.01)
				var wanted: String = D.line("knew/%d" % at) if asked else D.line("lines/%d/Desmond" % at)
				if wanted == "" or ui.speech.text != wanted:
					return "Line %d, asked %s: '%s'." % [at, asked, ui.speech.text]
		return "")


func test_the_ledge_shows_the_words_at_each_sound() -> String:
	return await _at_offer(func(room: WalkAreaScene) -> String:
		var me: String = GameState.local_player_id
		var trip := preload("res://tests/test_umbra_ledge.gd").new()
		var show := room.ledge.performance
		var sounds := show.sounds
		var heard: Array[StringName] = []
		NpcMoods.bond(GameState, "desmond", me, true).fired["umbra:lamp"] = 2
		# Back before the dark, with the hush over.
		_dark_in(trip, 5.0)
		GameState.umbra_state.audience[me] = D.VIEWERS_OFF
		room._process(0.01)
		for i: int in 8:
			sounds._process(0.1)
		if sounds.want.get(&"hold", 0.0) != 0.0 or show.panel.speech.is_visible_in_tree():
			return "The held note or the words came before the dark."
		sounds.played.connect(func(sound: StringName) -> void: heard.append(sound))
		for row: Array in [[&"breath", D.VIEWERS_OFF, -5.0], [&"lamp", D.GLOW, -5.0], [&"clap", D.BEAD, -95.0]]:
			_dark_in(trip, row[2])
			if row[0] != &"breath":
				# The line before is up and silent.
				GameState.umbra_state.audience[me] = int(row[1]) - 1
				room._process(0.01)
				sounds._process(0.1)
			heard.clear()
			GameState.umbra_state.audience[me] = row[1]
			for i: int in 12:
				room._process(0.1)
				sounds._process(0.1)
				if row[0] in heard:
					break
			if heard != [row[0]]:
				return "At line %d heard %s, not %s." % [row[1], heard, row[0]]
			if not show.panel.speech.is_visible_in_tree() or show.panel.speech.text != D.line(UmbraSounds.HEARD[row[0]].trim_prefix("dark/")):
				return "At %s the ledge shows '%s'." % [row[0], show.panel.speech.text]
			var held: float = sounds.want.get(&"hold", 0.0)
			if held != (0.0 if row[0] == &"clap" else 1.0) or show.lamp.visible != (row[0] == &"lamp"):
				return "Wrong held note or lamp at %s." % row[0]
		room._process(0.1)
		return "" if show.people[UmbraQuests.DESMOND]._arms[0].rotation.x == 1.25 else "Nobody claps with the clap.")

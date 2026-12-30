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
		return "" if farm.lab_xp == xp + 110 and other.commands.state.lab_xp == farm.lab_xp else "Wrong shared pay.")


func test_old_and_invalid_saves() -> String:
	return _wide._meters._alone(func(farm: Node, _w: Node, _heard: Array[int]) -> String:
		_start(farm)
		var saved: Dictionary = farm.farm_to_dict()
		for key: String in ["audience", "watched", "lamp", "lux_step", "lin_due"]:
			saved.umbra_state.erase(key)
		if farm.farm_from_dict(saved) != "" or not farm.umbra_state.audience.is_empty():
			return "An old book couldn't start."
		var old: Dictionary = saved.umbra_state
		for bad: Dictionary in [{"lamp": 3}, {"lux_step": 1.5}, {"lin_due": true}, {"lin_due": 1}, {"audience": []},
				{"audience": {"": 4}}, {"audience": {"a": D.END}}, {"lamp": 1, "audience": {"a": D.END + 1}}]:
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
		var key: Button = ui.keys.keep
		if ui.speech.get_global_rect().intersects(key.get_global_rect()) or not key.is_visible_in_tree():
			return "No room for the choice."
		key.grab_focus()
		pages._press(how, key.get_global_rect().get_center())
		await pages._world._frames(4)
		if GameState.umbra_state.lamp != 2 or ui.speech.text != D.line("lines/25/Desmond/1"):
			return "No reply by %s: %s." % [how, ui.speech.text]
	return ""

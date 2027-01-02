extends RefCounted
## Slice 1276: a place with nothing left to do steps back on the farm map and on the phone map.
## A shop, a repeat job, a daily find, an open step or a waiting person keeps its full mark.

const Lead: GDScript = preload("res://tests/test_quest_lead.gd")
const Phones: GDScript = preload("res://tests/test_phone_readable.gd")
const PhoneKeys: GDScript = preload("res://tests/test_phone_keys.gd")
const PLACE: String = "buying_meter"
const PLACE_NAME: String = "Buying meter"
const QUEST: String = "short_measure"
const SHOP: String = "bram_bay"
const OWN_PLACE: String = "burrow_end_door"
const OWN_QUEST: String = "daily_orin_doors"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for i: int in count:
		await _tree().process_frame


func _steps(quest_id: String) -> Array:
	return DataManager.get_record(&"quests", quest_id, "quests").steps.map(func(step: Dictionary) -> String: return step.id)


func _done(quest_id: String, day: int) -> Dictionary:
	return Lead.new()._entry(day, _steps(quest_id)).merged({"done": day}, true)


func _row(id: String) -> Dictionary:
	for row: Dictionary in FarmMapUI.resolved_places({"rows": [], "finished": false}):
		if str(row.get("id", "")) == id:
			return row
	return {}


func _with_map(body: Callable) -> String:
	var host := Control.new()
	_tree().root.add_child(host)
	var ui: FarmMapUI = FarmMapUI.open_for(host)
	await _frames(4)
	var problem: String = "Could not open FarmMapUI." if ui == null else await body.call(ui)
	if is_instance_valid(ui):
		ui.free()
	host.free()
	return problem


func _finish_shared() -> void:
	var day: int = GameClock.get_day_index()
	GameState.quest_state = {QUEST: _done(QUEST, day)}
	GameState.player_quest_state = {Lead.HOST: {}, Lead.GUEST: {}}


## A one-time place stays on the map as a small mark with no name until you point at it.
func test_a_finished_place_steps_back() -> String:
	return await Lead.new()._farm(func() -> String:
		_finish_shared()
		var row: Dictionary = _row(PLACE)
		if not row.get("quiet", false):
			return "The buying meter should stay as a faint mark. Got %s." % row
		return await _with_map(func(ui: FarmMapUI) -> String:
			await _frames(2)
			if not ui._canvas.last_quiet.has(PLACE) or PLACE_NAME in ui._canvas.last_label_texts:
				return "The finished place still has its full mark: quiet %s labels %s" % [ui._canvas.last_quiet, ui._canvas.last_label_texts]
			var rect: Rect2 = FarmMapGround.land_rect(ui._canvas.size)
			var at: Vector2 = FarmMapUI.world_to_map(row.at, rect)
			ui._canvas._gui_input(_motion(at))
			await _frames(2)
			if PLACE_NAME not in ui._canvas.last_label_texts or ui._canvas.last_quiet.has(PLACE):
				return "Hover should show the buying meter's name. Got %s." % ui._canvas.last_label_texts
			ui._canvas.mouse_exited.emit()
			await _frames(2)
			if PLACE_NAME in ui._canvas.last_label_texts:
				return "The name stayed after the pointer left."
			for button: Button in ui._row_buttons:
				if button.get_meta(&"place_id") == PLACE:
					button.grab_focus()
					break
			await _frames(2)
			if PLACE_NAME not in ui._canvas.last_label_texts or ui.selected_id != PLACE:
				return "Focus should show the buying meter's name."
			return ""))


## The full mark comes back when a step at that place is open again.
func test_a_reopened_place_returns() -> String:
	return await Lead.new()._farm(func() -> String:
		_finish_shared()
		GameSettings.set_show_the_way(false)
		return await _with_map(func(ui: FarmMapUI) -> String:
			if PLACE not in ui._canvas.last_quiet:
				return "A finished place should step back first."
			GameState.quest_state = {QUEST: Lead.new()._entry(GameClock.get_day_index())}
			GameState.quests_changed.emit()
			await _frames()
			if ui._rows.find_custom(func(row: Dictionary) -> bool: return row.id == PLACE and not row.quiet) == -1:
				return "An open step should bring back the full mark while the map is open."
			return "" if PLACE not in ui._canvas.last_quiet else "The reopened place still has a faint mark."))


## Bram's bay sells every day, so an empty quest list does not shrink it.
func test_a_shop_never_steps_back() -> String:
	return await Lead.new()._farm(func() -> String:
		GameState.quest_state = {}
		GameState.player_quest_state = {Lead.HOST: {}, Lead.GUEST: {}}
		var row: Dictionary = _row(SHOP)
		if row.is_empty() or row.get("quiet", false):
			return "Bram's bay should keep its full mark: %s" % row
		return await _with_map(func(ui: FarmMapUI) -> String:
			await _frames(2)
			return "" if not ui._canvas.last_quiet.has(SHOP) else "The shop was drawn stepped back."))


func test_repeat_work_keeps_its_mark_after_the_story() -> String:
	return await Lead.new()._farm(func() -> String:
		var day: int = GameClock.get_day_index()
		GameState.quest_state = {"soup_for_two": _done("soup_for_two", day), "two_gauges_one_pipe": _done("two_gauges_one_pipe", day)}
		for id: String in ["frost_flats", "river_pump"]:
			var row: Dictionary = _row(id)
			if row.is_empty() or row.get("quiet", false):
				return "The repeat activity at %s should keep a full mark." % id
		return "")


## A person who stays, a boat, the water plant and the like keep their mark after the story.
func test_places_that_stay_open_keep_their_mark() -> String:
	return await Lead.new()._farm(func() -> String:
		_finish_shared()
		var stays: Array = ["hill_crack", "river_landing", "plant_panel", "plant_tank", "quill_ship", "the_maybe", "umbra_camp"]
		for entry: Dictionary in FarmMapUI.known_entries(stays.reduce(func(all: Dictionary, id: String) -> Dictionary:
				all[id] = true
				return all, {})):
			if entry.id in stays and not FarmMapUI._has_ongoing_work(entry):
				return "%s should never step back." % entry.id
		return "")


## The host's finished shared place and the guest's own open job do not trade marks.
func test_two_players_keep_their_own_progress() -> String:
	return await Lead.new()._farm(func() -> String:
		var day: int = GameClock.get_day_index()
		GameState.quest_state = {QUEST: _done(QUEST, day)}
		GameState.player_quest_state = {Lead.HOST: {}, Lead.GUEST: {OWN_QUEST: Lead.new()._entry(day)}}
		if not bool(_row(PLACE).get("quiet", false)) or not _row(OWN_PLACE).is_empty():
			return "The host should see the faint buying meter and only their own destinations."
		var held: String = GameState.local_player_id
		GameState.local_player_id = Lead.GUEST
		var guest_place: Dictionary = _row(PLACE)
		var guest_door: Dictionary = _row(OWN_PLACE)
		GameState.local_player_id = held
		if not bool(guest_place.get("quiet", false)):
			return "The shared finish should step back for the guest too."
		if guest_door.is_empty() or guest_door.get("quiet", false):
			return "The guest's open job should keep a full mark: %s" % guest_door
		return "")


## On a phone the stepped-back name is readable once that place is picked.
func test_a_finished_place_on_a_phone() -> String:
	return await Lead.new()._farm(func() -> String:
		_finish_shared()
		var root: Window = _tree().root
		var size: Vector2i = root.size
		var units: Vector2i = root.content_scale_size
		var aspect := root.content_scale_aspect
		root.size = Phones.PHONE
		root.content_scale_size = GameSettings.units_for(Phones.PHONE)
		var keys: RefCounted = PhoneKeys.new()
		var hud: FieldPhoneHUD = keys._hud()
		hud._map_key.pressed.emit()
		var ui: FarmMapUI = _tree().get_first_node_in_group(FarmMapUI.GROUP) as FarmMapUI
		var check := func() -> String:
			if root.size != Phones.PHONE:
				return "The phone window is %s." % root.size
			if ui == null or PLACE not in ui._canvas.last_quiet or PLACE_NAME in ui._canvas.last_label_texts:
				return "The finished place should start as an unlabeled mark on the phone map."
			var rect: Rect2 = FarmMapGround.land_rect(ui._canvas.size)
			# The engine hands a tap to the map as a left press.
			var tap := InputEventMouseButton.new()
			tap.button_index = MOUSE_BUTTON_LEFT
			tap.position = FarmMapUI.world_to_map(_row(PLACE).at, rect)
			tap.pressed = true
			ui._canvas._gui_input(tap)
			await _frames(2)
			var screen_px: float = float(ui._canvas.last_label_px) * PhoneZoom.pixels()
			var at: int = ui._canvas.last_label_texts.find(PLACE_NAME)
			if ui.selected_id != PLACE or at < 0:
				return "Tapping the phone map did not show the buying meter's name."
			if screen_px + 0.1 < PhoneZoom.WORDS:
				return "The name is %s px on the phone." % screen_px
			var box: Rect2 = ui._canvas.last_label_rects[at]
			if not box.has_area() or not Rect2(Vector2.ZERO, ui._canvas.size).grow(1).encloses(box):
				return "The name sits off the phone map: %s" % box
			return ""
		var problem: String = "The map did not open." if ui == null else await Phones._until_the_phone_looks([ui])
		if problem == "":
			problem = await check.call()
		if is_instance_valid(ui):
			ui.free()
		keys._free(hud)
		root.size = size
		root.content_scale_size = units
		root.content_scale_aspect = aspect
		return problem)


func _motion(at: Vector2) -> InputEventMouseMotion:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	return motion

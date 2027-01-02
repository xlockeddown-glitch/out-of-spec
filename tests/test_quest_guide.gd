extends RefCounted
## Which Way: the pinned quest's arrow on the farm (scripts/ui/quest_guide.gd) and the places
## it points to (data/quest_places.json). Every global touched is saved first and put back.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const HOST: String = "player_1"
const PIN_PATH: String = "user://test_quest_guide_pin.cfg"
const SETTINGS_PATH: String = "user://test_quest_guide_settings.cfg"
## Where finding it is the puzzle: no arrow, ever. Take one off only when the puzzle is gone.
const FINDS: Dictionary = {
	"soup_for_two": ["first", "second", "arrived", "home"],
	"the_hill_breathes": ["found", "measured"],
	"twelve_hundred_tall": ["found"],
	"the_tray_that_stood_still": ["named", "braked"],
	"a_small_cloud": ["baked"],
	"seven_watches": ["spoken"],
	"the_honest_dipstick": ["asked", "looked", "caught", "given"],
	"the_well_that_wandered": ["asked", "summed", "unsure", "measured", "told", "settled"],
	"masa_sticky_catch": ["catch"],
	"masa_below_the_shelf": ["mine", "dig", "block"],
	"missing_blocks": ["find"],
	"daily_bram_ore": ["mine"],
	"brams_ore_run": ["mine"],
	"strays": ["catch"],
	"everybodys_map_is_wrong": ["sight", "mark", "dig"],
	"two_lines_and_a_stake": ["stake"],
	"something_knocks_back": ["knock"],
	"first_barrel": ["setup", "sell"],
}
const EIGHT: Array[Vector2] = [Vector2(0, -10), Vector2(10, -10), Vector2(10, 0), Vector2(10, 10),
	Vector2(0, 10), Vector2(-10, 10), Vector2(-10, 0), Vector2(-10, -10)]


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


func _entry(steps_done: Array = []) -> Dictionary:
	return {"accepted": 1, "steps_done": steps_done, "base": {}, "shown": {}, "players": [], "done": -1}


func _table() -> Dictionary:
	return DataManager.get_raw(QuestGuide.TABLE)


## Runs `body` with this file's own pin and settings files and nothing open or pinned.
func _apart(body: Callable) -> String:
	var held: Dictionary = {
		"pin": QuestPin.path, "settings": GameSettings.path, "farm": GameState.quest_state, "own": GameState.player_quest_state,
		"job": GameState.tractor_job, "local": GameState.local_player_id, "days": GameClock.elapsed_days, "rounds": GameState.npc_rounds,
		"table": _table(), "out": CoopWalkers.out.duplicate(true), "riding": CoopWalkers.riding.duplicate(true),
	}
	for file: String in [PIN_PATH, SETTINGS_PATH]:
		DirAccess.remove_absolute(file)
	QuestPin.path = PIN_PATH
	QuestPin.reset()
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	GameSettings._config().set_value("phone", "put_away", false)
	GameState.quest_state = {}
	GameState.player_quest_state = {}
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.local_player_id = HOST
	GameState.npc_rounds = {}
	GameState._idea_choice = {}
	GameState._tank_refused = 0
	var out: Variant = await body.call()
	GameState._idea_choice = {}
	GameState._tank_refused = 0
	for file: String in [PIN_PATH, SETTINGS_PATH]:
		DirAccess.remove_absolute(file)
	QuestPin.path = held["pin"]
	GameSettings.path = held["settings"]
	GameSettings.reset()
	GameState.quest_state = held["farm"]
	GameState.player_quest_state = held["own"]
	GameState.tractor_job = held["job"]
	GameState.local_player_id = held["local"]
	GameState.npc_rounds = held["rounds"]
	GameClock.elapsed_days = held["days"]
	CoopWalkers.out = held["out"]
	CoopWalkers.riding = held["riding"]
	DataManager._raw[QuestGuide.TABLE] = held["table"]
	QuestPin.reset()
	return out if out is String else "The test stopped early or did not return a String."


## Runs `body` on the farm scene with its guide, the host on foot at (0, 40) on day 1 at 11:00.
func _on_farm(body: Callable) -> String:
	return await _apart(func() -> Variant:
		var held: Dictionary = SaveGame.snapshot()
		var before: Dictionary = {"guest": FarmCommands.guest, "paused": GameClock.paused, "in_area": CoopWalkers.in_area.duplicate(true)}
		FarmCommands.guest = false
		GameClock.paused = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 11.0)
		GameState.ensure_player_rover(HOST)
		CoopWalkers.out.clear()
		CoopWalkers.riding.clear()
		CoopWalkers.in_area.clear()
		_stand(Vector2(0.0, 40.0))
		var farm: Node = FarmScene.instantiate()
		_tree().root.add_child(farm)
		await _tree().physics_frame
		await _settle()
		var guide: QuestGuide = farm.find_child("QuestGuide", true, false) as QuestGuide
		var out: Variant = "The farm has no guide." if guide == null else await body.call(farm, guide)
		farm.get_parent().remove_child(farm)
		farm.free()
		SaveGame.restore(held)
		FarmCommands.guest = before["guest"]
		GameClock.paused = before["paused"]
		CoopWalkers.in_area = before["in_area"]
		Clickable.hovered = null
		return out)


func _stand(at: Vector2) -> void:
	CoopWalkers.out[HOST] = [at.x, Terrain.height(at, GameState.dug), at.y, 0.0, 0.0]


func _settle() -> void:
	await _tree().physics_frame
	await _tree().physics_frame
	await _frames()


## Puts the walker's figure itself at `at` and lets the guide see it.
func _walk_to(farm: Node, at: Vector2) -> void:
	_stand(at)
	var walkers: FarmWalkers = farm.get(&"_walkers")
	(walkers.get(&"_own") as Node3D).global_position = Vector3(at.x, Terrain.height(at, GameState.dug), at.y)
	await _frames()


func _pin(id: String, steps_done: Array = []) -> void:
	GameState.quest_state[id] = _entry(steps_done)
	QuestPin.pin(id)
	GameState.quests_changed.emit()


func _text(guide: QuestGuide) -> String:
	return (guide.get(&"_label") as Label).text


# --- The data ----------------------------------------------------------------------

func test_every_place_is_a_real_spot_and_every_step_a_real_step() -> String:
	var found: Array[String] = QuestGuide.problems(_table())
	if not found.is_empty():
		return "; ".join(found)
	for id: String in _table()["places"]:
		var where: Dictionary = QuestGuide.where_is(id)
		if where.is_empty():
			return "%s is not found." % id
		if where.has("at") and (absf(where["at"].x) > Terrain.HALF_M or absf(where["at"].y) > Terrain.HALF_M or Terrain.is_deep(where["at"])):
			return "%s is off the map or in deep water: %s." % [id, where["at"]]
	return ""


func test_a_wrong_table_is_refused() -> String:
	var good: Dictionary = {"places": {"cal_lab": {"name": "Dome"}}, "steps": {"door_grease": {"before": "cal_lab"}}, "finds": {}}
	if not QuestGuide.problems(good).is_empty():
		return "A right table is refused: %s." % [QuestGuide.problems(good)]
	var wrong: Dictionary = {
		"an unknown quest": ["steps", {"no_such_quest": {"before": "cal_lab"}}],
		"an unknown step": ["steps", {"door_grease": {"no_such_step": "cal_lab"}}],
		"an unknown place": ["steps", {"door_grease": {"before": "no_such_place"}}],
		"a place that is nowhere": ["places", {"cal_lab": {"name": "Dome"}, "no_such_site": {"name": "Nowhere"}}],
		"an unknown person": ["places", {"cal_lab": {"name": "Dome"}, "x": {"name": "X", "person": "nobody"}}],
		"a place with no name": ["places", {"cal_lab": {}}],
		"a find that has a place": ["finds", {"door_grease": {"before": "It is a hunt."}}],
		"an unknown find": ["finds", {"door_grease": {"no_such_step": "It is a hunt."}}],
	}
	for what: String in wrong:
		var table: Dictionary = good.duplicate(true)
		table[wrong[what][0]] = wrong[what][1]
		if QuestGuide.problems(table).size() != 1:
			return "%s should give one problem: %s." % [what, QuestGuide.problems(table)]
	return ""


func test_a_step_that_is_a_hunt_never_gets_an_arrow() -> String:
	return await _apart(func() -> String:
		var listed: Dictionary = {}
		for quest_id: String in _table()["finds"]:
			listed[quest_id] = (_table()["finds"][quest_id] as Dictionary).keys()
		if listed != FINDS:
			return "The finds list changed: %s." % [listed]
		# Even with a place put in for every one of them.
		var table: Dictionary = _table().duplicate(true)
		for quest_id: String in FINDS:
			for step_id: String in FINDS[quest_id]:
				(table["steps"].get_or_add(quest_id, {}) as Dictionary)[step_id] = "cal_lab"
		DataManager._raw[QuestGuide.TABLE] = table
		for quest_id: String in FINDS:
			for step_id: String in FINDS[quest_id]:
				if QuestGuide.place_of(quest_id, step_id) != "":
					return "%s/%s points somewhere." % [quest_id, step_id]
		return "" if QuestGuide.place_of("door_grease", "before") == "cal_lab" else "Other steps lost their place.")


func test_geralds_thirty_leads_from_the_camp_to_the_crack() -> String:
	for step: String in ["heard", "soaking", "sprouted", "counted", "sure", "sown"]:
		if QuestGuide.place_of("geralds_thirty", step) != ("hill_crack" if step == "sown" else "laundry_pod"):
			return "Lost the tin at " + step
	return ""


func test_nana_sends_us_from_the_ship_to_the_cave() -> String:
	for step: String in ["heard", "apart", "one", "two", "three", "played"]:
		if QuestGuide.place_of("nana_says_its_in_tune", step) != ("nana_home" if step == "heard" else "nana_cave"):
			return "Lost Nana's tubes at " + step
	for step: String in ["asked", "hung", "why", "worked", "tied"]:
		if QuestGuide.place_of("a_hands_width", step) != ("nana_home" if step == "asked" else "polar_pad"):
			return "Lost Nana's rope at " + step
	return ""


func test_every_goat_step_leads_back_to_the_shuttle() -> String:
	for step: String in ["loose", "closer", "turning", "home", "first_back", "second_back", "mended"]:
		if QuestGuide.place_of("the_goat_ate_the_small_print", step) != "shuttle_terminal":
			return "Missing the way back to Hullabaloo for " + step
	return ""


func test_every_weighing_step_leads_back_to_the_shuttle() -> String:
	for step: String in WeighGoatQuest.STAGES:
		if QuestGuide.place_of(WeighGoatQuest.ID, step) != "shuttle_terminal":
			return "Missing the way back to Asterisk for " + step
	return ""


func test_every_survey_step_leads_back_to_the_shuttle() -> String:
	for step: String in ["asked", "seen", "shuffled", "tasted", "judged", "chosen"]:
		if QuestGuide.place_of("nine_out_of_ten", step) != "shuttle_terminal":
			return "Missing the way back to Ta-Dah for " + step
	return ""


func test_frostline_sends_us_from_b_shift_to_the_shuttle() -> String:
	if QuestGuide.place_of(FrostlineClockQuest.ID, "asked") != "b_shift_hatch":
		return "Wendell should be in B Shift."
	for step: String in ["read", "trip", "offset", "set"]:
		if QuestGuide.place_of(FrostlineClockQuest.ID, step) != "shuttle_terminal":
			return "The trip should start at the shuttle."
	return ""


func test_new_spots_are_where_the_things_are() -> String:
	var farm: Node = FarmScene.instantiate()
	var probe: Vector3 = (farm.get_node("WorldView/WorldViewport/World/SoilProbeModel") as Node3D).position
	farm.free()
	if not StationLayout.SOIL_PROBE_AT.is_equal_approx(Vector2(probe.x, probe.z)):
		return "The soil probe stands at %s." % probe
	if StationLayout.site_at("cal_lab").distance_to(DoorGrease.spot()) > 1.0:
		return "The dome's door is not at the airlock."
	for id: String in ["river_bank", "lake_shore"]:
		var at: Vector2 = StationLayout.site_at(id)
		if not Fishing.by_river(at) or WestRiver.shore_m(at) < 0.0 or WestRiver.is_lake(at) != (id == "lake_shore"):
			return "Nobody can fish from %s." % id
	return ""


# --- The arrow's way ---------------------------------------------------------------

func test_the_arrow_points_as_the_camera_sees_it() -> String:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	var camera := IsoCamera.new()
	view.add_child(camera)
	_tree().root.add_child(view)
	await _frames(1)
	var problem: String = ""
	for yaw: float in [45.0, 0.0, 100.0, 225.0]:
		camera.rotation_degrees = Vector3(camera.pitch_deg, yaw, 0.0)
		camera.global_position = camera.global_basis.z * 40.0
		for way: Vector2 in EIGHT:
			var from := Vector2(3.0, -4.0)
			var to: Vector2 = from + way
			var seen: Vector2 = camera.unproject_position(Vector3(to.x, 0.0, to.y)) - camera.unproject_position(Vector3(from.x, 0.0, from.y))
			var got: Vector2 = QuestGuide.screen_way(camera.global_basis, from, to)
			if got.distance_to(seen.normalized()) > 0.01:
				problem = "Yaw %s, way %s: the arrow points %s, the place is %s." % [yaw, way, got, seen.normalized()]
	# By hand: north (-z) is straight up for a camera facing north, and up-right on the farm.
	camera.rotation_degrees = Vector3(camera.pitch_deg, 0.0, 0.0)
	if QuestGuide.screen_way(camera.global_basis, Vector2.ZERO, Vector2(0, -5)).distance_to(Vector2.UP) > 0.001:
		problem = "North is not up for a camera facing north."
	camera.rotation_degrees = Vector3(camera.pitch_deg, 45.0, 0.0)
	var north: Vector2 = QuestGuide.screen_way(camera.global_basis, Vector2.ZERO, Vector2(0, -5))
	if north.x < 0.5 or north.y > -0.3:
		problem = "North is not up-right on the farm: %s." % north
	_tree().root.remove_child(view)
	view.free()
	return problem


# --- Whose step, and where ---------------------------------------------------------

func test_the_place_follows_the_pin_and_the_step() -> String:
	return await _apart(func() -> String:
		if QuestGuide.pinned_place(GameState, HOST) != "":
			return "Nothing is pinned, and there is a place."
		_pin("masa_public_lease")
		if QuestGuide.pinned_place(GameState, HOST) != "farm":
			return "The first step is on the plot."
		_pin("masa_public_lease", ["till"])
		if QuestGuide.pinned_place(GameState, HOST) != "soil_probe":
			return "The second step is at the probe."
		GameState.quest_state["masa_public_lease"]["done"] = 2
		if QuestGuide.pinned_place(GameState, HOST) != "":
			return "A done quest has no place."
		QuestPin.pin("first_calibration")
		if QuestGuide.pinned_place(GameState, HOST) != "":
			return "A pinned quest that isn't open has no place."
		# A player's own quest is read from that player's entries.
		QuestPin.pin("two_sunsets")
		GameState.player_quest_state = {"player_2": {"two_sunsets": _entry()}}
		if QuestGuide.pinned_place(GameState, "player_2") != "tunnel_pad" or QuestGuide.pinned_place(GameState, HOST) != "":
			return "Only player 2 has that quest."
		return "")


func test_a_person_is_where_they_stand_now() -> String:
	return await _apart(func() -> String:
		var table: Dictionary = _table().duplicate(true)
		table["places"]["lin"] = {"name": "Dr. Lin", "person": "lin"}
		DataManager._raw[QuestGuide.TABLE] = table
		var spots: Array[Vector2] = []
		for hour: float in [11.0, 18.5]:
			GameState.npc_rounds = {}
			GameClock.elapsed_days = GameClock.elapsed_at_hour(1, hour)
			var where: Dictionary = QuestGuide.where_is("lin")
			if GameState.npc_pose("lin")["zone"] != "farm" or where.get("at") != GameState.npc_pose("lin")["at"] or where["name"] != "Dr. Lin":
				return "At %s h Dr. Lin is on the farm at %s, the guide says %s." % [hour, GameState.npc_pose("lin"), where]
			spots.append(where["at"])
		if spots[0].distance_to(spots[1]) < 5.0:
			return "Dr. Lin did not move."
		GameState.npc_rounds = {}
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 7.0)
		var inside: Dictionary = QuestGuide.where_is("lin")
		if inside.get("at") != StationLayout.site_at("cal_lab") or inside["name"] != "Dr. Lin, in the dome":
			return "In the dome, Dr. Lin is shown by the airlock: %s." % inside
		if GameState.kestrel_present():
			return "Kestrel should be away on day 1 in the morning."
		var gone: Dictionary = QuestGuide.showing("kestrel", Vector2.ZERO)
		if gone.has("at") or gone.get("text") != "Kestrel isn’t here now":
			return "Kestrel is away: %s." % gone
		for id: String in ["roz", "rick"]:
			if not QuestGuide.where_is(id).has("at"):
				return "%s always stands there." % id
		return "")


# --- On the farm -------------------------------------------------------------------

func test_it_shows_on_the_farm_and_hides_when_it_should() -> String:
	return await _on_farm(func(farm: Node, guide: QuestGuide) -> String:
		# Through day 40 the top idea leads when nothing else does (slices 1070 and 1141).
		GameClock.elapsed_days = GameClock.elapsed_at_hour(41, 11.0)
		(farm.get(&"_hud") as FieldPhoneHUD)._refresh_ideas()
		await _walk_to(farm, Vector2(0.0, 40.0))
		if guide.visible:
			return "Nothing is pinned, and it shows."
		_pin("masa_public_lease", ["till"])
		await _walk_to(farm, Vector2(0.0, 40.0))
		var arrow: QuestGuide.Arrow = guide.get(&"_arrow")
		var camera: Camera3D = farm.get(&"_world_camera")
		var probe: Vector2 = StationLayout.SOIL_PROBE_AT
		var far_m: int = roundi(probe.distance_to(Vector2(0.0, 40.0)))
		if not guide.visible or not arrow.visible or _text(guide) != "Soil probe  %d m" % far_m:
			return "It should show the probe at %d m: '%s'." % [far_m, _text(guide)]
		if arrow.way.distance_to(QuestGuide.screen_way(camera.global_basis, Vector2(0.0, 40.0), probe)) > 0.05:
			return "The arrow points %s." % arrow.way
		var phone: Control = farm.get(&"_hud")
		if guide.get_global_rect().end.x > phone.global_position.x or guide.global_position.x < 0.0:
			return "It should stand left of the phone: %s, phone at %s." % [guide.get_global_rect(), phone.global_position]
		await _walk_to(farm, probe + Vector2(6.5, 0.0))
		if not guide.visible:
			return "6.5 m off it still shows."
		await _walk_to(farm, probe + Vector2(5.5, 0.0))
		if guide.visible:
			return "5.5 m off it hides."
		await _walk_to(farm, Vector2(0.0, 40.0))
		if not guide.visible:
			return "It comes back further off."
		QuestPin.unpin()
		await _frames()
		if guide.visible:
			return "Unpinned, it still shows."
		# masa_sticky_catch: the bench first, then the hunt.
		_pin("masa_sticky_catch")
		await _frames()
		if not guide.visible or not _text(guide).begins_with("Dome airlock  "):
			return "The Sticky Catch starts at the bench: '%s'." % _text(guide)
		_pin("masa_sticky_catch", ["calibrate"])
		await _frames()
		if guide.visible:
			return "It points at the Sentinel: '%s'." % _text(guide)
		return "")


func test_it_hides_behind_panels_when_off_and_for_the_tractor_errand() -> String:
	return await _on_farm(func(farm: Node, guide: QuestGuide) -> String:
		_pin("first_calibration")
		await _walk_to(farm, Vector2(0.0, 40.0))
		if not guide.visible:
			return "It should show first."
		var quests: QuestsUI = farm.find_children("*", "QuestsUI", true, false)[0]
		quests.open()
		await _frames()
		if guide.visible:
			return "It shows behind the quests view."
		var way: Button = quests.find_child("ShowTheWay", true, false)
		if way.text != QuestsUI.WAY_ON:
			return "It is on at first: '%s'." % way.text
		way.pressed.emit()
		quests.close()
		await _frames()
		if guide.visible or way.text != QuestsUI.WAY_OFF:
			return "Switched off, it still shows."
		GameSettings.reset()
		if GameSettings.show_the_way():
			return "The choice was not kept on this PC."
		way.pressed.emit()
		await _frames()
		if not guide.visible:
			return "Switched on again, it stays away."
		# Until the tractor runs the arrow is the errand's own (slice 443): never two distances.
		GameState.tractor_job = GameState.TRACTOR_JOB_RUN
		await _frames()
		var said: String = str(QuestGuide.showing("cal_lab", guide.call(&"_me")).get("text", ""))
		if not guide.visible or not said.begins_with("Field cal pad  ") or (farm.get(&"_hover_hint") as Label).text.contains(" m"):
			return "On the errand's run the arrow alone gives its distance: '%s'." % said
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		# The rover it follows is out in a zone: no way from here.
		var rover: RoverController = farm.get(&"_rover")
		(farm.get(&"_world_camera") as IsoCamera).target = rover
		if not (guide.call(&"_me") as Vector2).is_finite():
			return "In a rover on the farm it knows where it is."
		GameState.rover_in_tunnels = true
		var away: bool = GameState.rover_is_away(rover.rover_id)
		var me: Vector2 = guide.call(&"_me")
		GameState.rover_in_tunnels = false
		if not away or me.is_finite():
			return "Its rover is in a zone (%s), and it still gives a way from %s." % [away, me]
		return "")


func test_only_the_farm_makes_one() -> String:
	var makers: Array[String] = []
	var todo: Array[String] = ["res://scripts"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for sub: String in DirAccess.get_directories_at(dir):
			todo.append(dir.path_join(sub))
		for file: String in DirAccess.get_files_at(dir):
			if file.ends_with(".gd") and FileAccess.get_file_as_string(dir.path_join(file)).contains("QuestGuide.make("):
				makers.append(file)
	return "" if makers == ["main_farm.gd"] else "Made by %s." % [makers]


func test_the_switch_is_reached_with_a_pad() -> String:
	return await _apart(func() -> String:
		GameState.quest_state = {"first_calibration": _entry()}
		var ui := QuestsUI.new()
		_tree().root.add_child(ui)
		ui.open()
		await _frames()
		var way: Button = ui.find_child("ShowTheWay", true, false)
		var close: Button = ui.get(&"_close_button")
		var problem: String = ""
		if close.find_valid_focus_neighbor(SIDE_LEFT) != way or way.find_valid_focus_neighbor(SIDE_RIGHT) != close:
			problem = "CLOSE and the switch are not beside each other for a pad: %s, %s." % [close.find_valid_focus_neighbor(SIDE_LEFT), way.find_valid_focus_neighbor(SIDE_RIGHT)]
		elif way.find_valid_focus_neighbor(SIDE_TOP) != close.find_valid_focus_neighbor(SIDE_TOP):
			problem = "Up from the switch does not go to the list."
		_tree().root.remove_child(ui)
		ui.free()
		return problem)


# --- The first days: guided with nothing pinned ------------------------------------------

func test_the_opening_quests_are_guided_in_order_with_nothing_pinned() -> String:
	return await _apart(func() -> String:
		var opening: Array = DataManager.get_value(QuestGuide.TABLE, "opening", [])
		if opening.slice(0, 3) != ["first_water", "read_the_probe", "first_calibration"]:
			return "The opening quests are %s." % [opening]
		for who: String in [HOST, "player_2"]:
			GameState.local_player_id = who
			GameState.quest_state = {"masa_public_lease": _entry()}
			if QuestGuide.guided(GameState, who) != "":
				return "A later quest is guided only when pinned."
			for id: Variant in opening:
				GameState.quest_state[id] = _entry()
			for id: Variant in opening:
				if QuestGuide.guided(GameState, who) != id:
					return "%s: %s is next, not '%s'." % [who, id, QuestGuide.guided(GameState, who)]
				GameState.quest_state[id]["done"] = 1
			if QuestGuide.guided(GameState, who) != "":
				return "With the opening done, '%s' is guided." % QuestGuide.guided(GameState, who)
			GameState.quest_state["read_the_probe"]["done"] = -1
			if QuestGuide.pinned_place(GameState, who) != "soil_probe":
				return "%s: Read the Probe leads to '%s'." % [who, QuestGuide.pinned_place(GameState, who)]
		return "")


func test_a_pin_wins_and_an_unpinned_quest_is_not_brought_up_again() -> String:
	return await _apart(func() -> String:
		GameState.quest_state = {"first_water": _entry(), "read_the_probe": _entry(), "masa_public_lease": _entry()}
		QuestPin.pin("masa_public_lease")
		if QuestGuide.guided(GameState, HOST) != "masa_public_lease":
			return "The pin must win."
		QuestPin.pin("first_water")
		if QuestPin.declined("masa_public_lease"):
			return "Pinning another quest is not unpinning this one."
		QuestPin.unpin()
		QuestPin.reset()  # read back from the file, as on another day
		if not QuestPin.declined("first_water") or QuestGuide.guided(GameState, HOST) != "read_the_probe":
			return "First Water was unpinned, and '%s' is guided." % QuestGuide.guided(GameState, HOST)
		QuestPin.pin("first_water")
		if QuestPin.declined("first_water") or QuestGuide.guided(GameState, HOST) != "first_water":
			return "Pinned again, it is guided again."
		QuestPin.unpin()
		GameState.world_seed += 1
		var other: bool = QuestPin.declined("first_water")
		GameState.world_seed -= 1
		return "Another farm has its own list." if other else "")


func test_nothing_is_suggested_with_show_the_way_off_or_before_the_tractor_runs() -> String:
	return await _apart(func() -> String:
		GameState.quest_state = {"first_water": _entry()}
		GameState.tractor_job = GameState.TRACTOR_JOB_WALK
		if QuestGuide.guided(GameState, HOST) != "" or QuestGuide.guided(GameState, "player_2") != "first_water":
			return "The tractor errand is the host's, and only the host's."
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		if QuestGuide.guided(GameState, HOST) != "first_water":
			return "With the tractor running, First Water is next."
		GameSettings.set_show_the_way(false)
		return "" if QuestGuide.guided(GameState, HOST) == "" else "Show the way is off.")


func test_the_arrow_shows_for_an_opening_quest_with_nothing_pinned() -> String:
	return await _on_farm(func(farm: Node, guide: QuestGuide) -> String:
		GameState.quest_state = {"read_the_probe": _entry()}
		GameState.quests_changed.emit()
		await _walk_to(farm, Vector2(0.0, 40.0))
		return "" if guide.visible and _text(guide) != "" else "No arrow to the soil probe.")


## The play test: the phone was open and the arrow went unseen, so the row says it too.
func test_the_chosen_task_says_where_and_which_way() -> String:
	return await _on_farm(func(farm: Node, guide: QuestGuide) -> String:
		var hud: FieldPhoneHUD = farm.get(&"_hud") as FieldPhoneHUD
		var ideas: Array[Dictionary] = [{"id": "probe", "kind": "Goal", "text": "Calibrate the soil probe.", "why": "The Thirsty Probe", "place": "cal_lab"}]
		hud.set(&"_ideas", ideas)
		await _walk_to(farm, Vector2(0.0, 40.0))
		hud.call(&"_choose", 0)
		var said: String = (hud.get(&"_idea_buttons") as Array)[0].text
		var where: Dictionary = QuestGuide.where_is("cal_lab")
		var away: int = roundi(Vector2(0.0, 40.0).distance_to(where["at"]))
		var expected: String = "Dome airlock, %d m %s. An arrow now points the way." % [away, PlaceBearing.long_word(Vector2(0.0, 40.0), where["at"])]
		if not said.ends_with("\n" + expected):
			return "The chosen row read: %s" % said.c_escape()
		await _frames(1)
		if not guide.visible or not _text(guide).begins_with("Dome airlock"):
			return "The arrow did not show once the task was chosen."
		hud.call(&"_choose", 0)
		said = (hud.get(&"_idea_buttons") as Array)[0].text
		return "" if "Dome airlock" not in said else "A row that was let go still says where.")


## Play test: a pinned quest had no line saying where and how far, and it stays true while walking.
func test_a_pinned_quest_says_where_and_which_way() -> String:
	return await _on_farm(func(farm: Node, _guide: QuestGuide) -> String:
		var hud: FieldPhoneHUD = farm.get(&"_hud") as FieldPhoneHUD
		var label: Label = hud.get(&"_tasks_pinned_label")
		var where: Dictionary = QuestGuide.where_is("soil_probe")
		await _walk_to(farm, Vector2(0.0, 40.0))
		_pin("masa_public_lease", ["till"])
		for at: Vector2 in [Vector2(0.0, 40.0), Vector2(0.0, 60.0)]:
			await _walk_to(farm, at)
			hud.call(&"_refresh_ideas")
			var expected: String = "%s, %d m %s. An arrow now points the way." % [where["name"], roundi(at.distance_to(where["at"])), PlaceBearing.long_word(at, where["at"])]
			if not label.text.begins_with("PINNED: ") or not label.text.ends_with("\n" + expected):
				return "The pinned line read: %s" % label.text.c_escape()
		QuestPin.unpin()
		GameState.quests_changed.emit()
		return "" if not label.text.contains("PINNED") else "Nothing is pinned, and the line still says so.")


func test_the_probe_quest_says_where_the_probe_stands() -> String:
	if Rect2(GameState.PLOT).has_point(StationLayout.SOIL_PROBE_AT):
		return "The probe is in the plot now: the words may say so."
	var said: String = JSON.stringify(DataManager.get_raw(&"quests")) + JSON.stringify(DataManager.get_raw(&"dialogue_dispatches"))
	return "The words still put the probe in the plot." if "probe in the plot" in said else ""


## The quest log's own button on the quest the phone brought up: no pin and unpin needed.
func test_not_now_puts_a_suggested_quest_off() -> String:
	return await _apart(func() -> String:
		GameState.quest_state = {"first_water": _entry(), "read_the_probe": _entry(), "masa_public_lease": _entry()}
		var ui := QuestsUI.new()
		_tree().root.add_child(ui)
		ui.open()
		await _frames()
		var problem: String = await _not_now(ui)
		ui.close()
		_tree().root.remove_child(ui)
		ui.free()
		return problem)


func _card(ui: QuestsUI, id: String) -> Control:
	for node: Node in ui._rows.get_children():
		if str(node.get_meta(&"quest_id", "")) == id:
			return node as Control
	return null


## The quests with the button, in the list's order.
func _with_button(ui: QuestsUI) -> Array:
	return ui._rows.get_children().filter(func(node: Node) -> bool: return node.find_child("NotNow", true, false) != null) \
		.map(func(node: Node) -> String: return str(node.get_meta(&"quest_id")))


func _press(index: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = index
		event.pressed = down
		_tree().root.push_input(event)
		await _tree().process_frame


func _not_now(ui: QuestsUI) -> String:
	if _with_button(ui) != ["first_water"]:
		return "Only the suggested quest has the button: %s." % [_with_button(ui)]
	var view: Viewport = _tree().root
	var card: Control = _card(ui, "first_water")
	card.grab_focus()
	await _press(JOY_BUTTON_DPAD_RIGHT)
	var button: Button = card.find_child("NotNow", true, false)
	if view.gui_get_focus_owner() != button or button.text != QuestsUI.NOT_NOW:
		return "Right from the card must reach the button, not %s." % view.gui_get_focus_owner()
	# A partner's step redraws the list: the pad stays on the button.
	GameState.quests_changed.emit()
	await _frames()
	card = _card(ui, "first_water")
	if view.gui_get_focus_owner() != card.find_child("NotNow", true, false):
		return "A redraw took the pad off the button."
	await _press(JOY_BUTTON_DPAD_LEFT)
	if view.gui_get_focus_owner() != card:
		return "Left must come back to the card."
	var stops: Array = ui._rows.get_children().filter(func(node: Node) -> bool: return node is Control and (node as Control).focus_mode == Control.FOCUS_ALL)
	var below: int = stops.find(card) + 1
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_DPAD_DOWN)
	if view.gui_get_focus_owner() != (stops[below] if below < stops.size() else ui._close_button):
		return "Down from the button must go to the next quest, not %s." % view.gui_get_focus_owner()
	card.grab_focus()
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_A)
	await _frames()
	if QuestPin.pinned() != "" or not QuestPin.declined("first_water"):
		return "Not now pins nothing and is remembered: '%s', %s." % [QuestPin.pinned(), QuestPin.declined("first_water")]
	if QuestGuide.guided(GameState, HOST) != "read_the_probe" or _with_button(ui) != ["read_the_probe"]:
		return "The next opening quest comes up: %s." % [_with_button(ui)]
	if view.gui_get_focus_owner() != _card(ui, "first_water"):
		return "The pad must stay on the quest, not go to %s." % view.gui_get_focus_owner()
	QuestPin.reset()  # read back from the file, as on another day
	if not QuestPin.declined("first_water"):
		return "It must be kept for another day."
	QuestPin.pin("masa_public_lease")
	if not _with_button(ui).is_empty():
		return "With a pin nothing is suggested: %s." % [_with_button(ui)]
	QuestPin.decline("masa_public_lease")
	if QuestPin.pinned() != "masa_public_lease" or QuestPin.declined("masa_public_lease"):
		return "A pin wins."
	QuestPin.pin("first_water")
	if QuestPin.declined("first_water"):
		return "Pinned, it is wanted again."
	QuestPin.reset()
	DirAccess.remove_absolute(PIN_PATH)
	QuestPin.reset()
	GameSettings.set_show_the_way(false)
	QuestPin.refresh()
	return "" if _with_button(ui).is_empty() else "With Show the way off nothing is suggested."


func test_pims_map_stays_in_olympus_after_the_ship() -> String:
	for step: String in PimMapQuest.STAGES:
		if QuestGuide.place_of(PimMapQuest.ID, step) != ("quill_ship" if step == "asked" else "olympus_pad"):
			return "Lost the way at " + step
	return ""


func test_glow_uses_the_shuttle_for_both_moons() -> String:
	for step: String in GlowQuest.STAGES:
		if QuestGuide.place_of(GlowQuest.ID, step) != "shuttle_terminal":
			return "Missing shuttle directions for " + step
	return ""


func test_gerald_stays_in_the_tunnel_after_posy() -> String:
	for step: String in GeraldQuest.STAGES:
		if QuestGuide.place_of(GeraldQuest.ID, step) != ("laundry_pod" if step == "asked" else "olympus_pad"):
			return "Missing directions for " + step
	return ""


func test_ferro_sends_us_to_the_olympus_entrance() -> String:
	for step: String in SorryBoltQuest.new().stages():
		if QuestGuide.place_of("sorry_bolt", step) != ("laundry_pod" if step == "asked" else "olympus_pad"):
			return "Lost the swing at " + step
	return ""


func test_philippas_mailbag() -> String:
	for step: String in ["asked", "counted", "checked", "why", "dated", "opened"]:
		if QuestGuide.place_of("which_winter", step) != ("quiet_house_door" if step == "asked" else "polar_pad"):
			return "Lost the mailbag at " + step
	return ""


func test_warmer_goes_from_ta_dah_to_the_ice() -> String:
	for step: String in WarmerQuest.STAGES:
		if QuestGuide.place_of(WarmerQuest.ID, step) != ("shuttle_terminal" if step == "asked" else "polar_pad"):
			return "Missing hand warmer directions for " + step
	return ""


func test_ice_map_leads_to_the_ship_then_frostline() -> String:
	for step: String in IceEchoQuest.STAGES:
		if QuestGuide.place_of(IceEchoQuest.ID, step) != ("quill_ship" if step == "asked" else "shuttle_terminal"):
			return "Wrong directions for " + step
	return ""


func test_plant_lamps_use_the_shuttle() -> String:
	for step: String in PeaLampQuest.STAGES:
		if QuestGuide.place_of(PeaLampQuest.ID, step) != ("laundry_pod" if step == "asked" else "shuttle_terminal"):
			return "Wrong place for the pea at " + step
	return ""


func test_nanas_ticket_stays_at_the_ship() -> String:
	for step: String in ["asked", "read", "rolled", "turn", "speed", "cleared"]:
		if QuestGuide.place_of("nana_was_not_speeding", step) != "nana_home":
			return "Lost Nana's ticket at " + step
	return ""


func test_camp_quests_stay_at_camp() -> String:
	for quest: SideRules in [Bed114Quest.new(), BeanbagQuest.new(), CloudQuest.new(), BlanketQuest.new(),
			RopeScaleQuest.new(), SlideQuest.new(), SnailTrailQuest.new(), CatchStickQuest.new()]:
		for step: String in quest.stages():
			if QuestGuide.place_of(quest.ID, step) != "laundry_pod":
				return "Lost the camp at %s, %s" % [quest.ID, step]
	return ""


func test_the_green_hats_stay_at_the_polar_caps() -> String:
	for step: String in GreenHatsQuest.new().stages():
		if QuestGuide.place_of(GreenHatsQuest.ID, step) != "polar_pad":
			return "Lost the hats at " + step
	return ""


func test_the_coat_hooks_stay_in_the_lava_tubes() -> String:
	for step: String in ["asked", "slid", "middle", "level", "hung"]:
		if QuestGuide.place_of(ElevenHooksQuest.ID, step) != "tunnel_pad":
			return "Lost the hooks at " + step
	return ""


func test_the_tank_stays_at_camp() -> String:
	for step: String in ["asked", "dry", "dipped", "mean", "why", "jacked", "chosen"]:
		if QuestGuide.place_of("the_tank_that_wasnt_leaking", step) != "laundry_pod":
			return "Lost the camp at " + step
	return ""


func test_every_mail_step_leads_to_philippa() -> String:
	for step: String in MailDropQuest.STAGES:
		if QuestGuide.place_of(MailDropQuest.ID, step) != "quiet_house_door":
			return "Missing the way to Philippa for " + step
	return ""


func test_the_soup_stays_in_the_lounge() -> String:
	for step: String in SilverBowlQuest.STAGES:
		if QuestGuide.place_of(SilverBowlQuest.ID, step) != "quiet_house_door":
			return "Left the lounge at " + step
	return ""


func test_the_umbrella_steps_lead_to_nettie_or_the_meter() -> String:
	for step: String in DataManager.get_value(QuestGuide.TABLE, "steps/" + UmbrellaQuest.ID):
		if QuestGuide.place_of(UmbrellaQuest.ID, step) != {"shake": "dust_meter", "home": "dust_meter"}.get(step, "tryout_corner"):
			return "The wrong place at " + step
	return ""


func test_the_washer_steps_lead_to_the_washer() -> String:
	for step: String in DataManager.get_value(QuestGuide.TABLE, "steps/" + WasherQuest.ID):
		if QuestGuide.place_of(WasherQuest.ID, step) != {"plug": "tryout_corner"}.get(step, "boot_washer"):
			return "The wrong place at " + step
	return ""


func test_the_button_steps_lead_to_nettie_or_the_line() -> String:
	for step: String in DataManager.get_value(QuestGuide.TABLE, "steps/" + ButtonQuest.ID):
		if QuestGuide.place_of(ButtonQuest.ID, step) != {"fix": "helper_line", "count": "helper_line"}.get(step, "tryout_corner"):
			return "The wrong place at " + step
	return ""


func test_the_beetles_stay_at_the_tryout_corner() -> String:
	for step: String in DataManager.get_value(QuestGuide.TABLE, "steps/" + BeetleQuest.ID):
		if QuestGuide.place_of(BeetleQuest.ID, step) != "tryout_corner":
			return "Left the Try-Out Corner at " + step
	return ""


func test_every_bird_step_leads_to_b_shift() -> String:
	for step: String in BirdWallQuest.STAGES:
		if QuestGuide.place_of(BirdWallQuest.ID, step) != "b_shift_hatch":
			return "Missing the way to Juniper for " + step
	return ""


func test_ruler_stays_in_b_shift() -> String:
	for step: String in RulerQuest.STAGES:
		if QuestGuide.place_of(RulerQuest.ID, step) != "b_shift_hatch":
			return "Lost the way to the birthday marks at " + step
	return ""


func test_the_hotel_jobs_start_at_the_valles_pad() -> String:
	for id: String in [PenhallowDoubleNine.ID, PenhallowWindowJam.ID, UpshawStoolMark.ID]:
		for step: String in SideCase.rules(id).stages():
			if QuestGuide.place_of(id, step) != "valles_pad":
				return "Lost the way to the hotel at %s/%s" % [id, step]
	return ""


func test_nearly_is_behind_the_canyon_crawlspace() -> String:
	for id: String in [SunshineQuest.ID, TrolleyQuest.ID, TeacupsQuest.ID, NightVisitorQuest.ID]:
		for step: String in SideCase.rules(id).stages():
			if QuestGuide.place_of(id, step) != "valles_pad":
				return "Lost the way to Nearly at %s/%s" % [id, step]
	return ""


func test_twenty_bricks_stays_in_the_brick_town() -> String:
	for step: String in BrickRowQuest.STAGES:
		if QuestGuide.place_of(BrickRowQuest.ID, step) != "aquifer_pad":
			return "Lost the way to the brick town at " + step
	for step: String in PictureWallQuest.STAGES:
		if QuestGuide.place_of(PictureWallQuest.ID, step) != "aquifer_pad":
			return "Lost the way to the picture wall at " + step
	return ""


func test_lake_jobs_point_to_their_givers_on_the_farm() -> String:
	for pair: Array in [[LakeOverflowQuest.ID, "odile"], [UmbraBlanketQuest.ID, "umbra_camp"],
			[UmbraCrescentQuest.ID, "umbra_paint_sheet"]]:
		for stage: String in SideCase.rules(pair[0]).stages():
			if QuestGuide.place_of(pair[0], stage) != pair[1]:
				return "%s/%s points away from the farm job." % [pair[0], stage]
	return "" if QuestGuide._site_at("umbra_paint_sheet") == UmbraCrescentQuest.spot() else "The arrow misses Imogen."

extends RefCounted
## Every hazard the game can hurt or stop a player with has a first-contact hint (HazardHints),
## or a written reason why it needs none. A new hazard in data/zones.json, on the exposure clock
## (ZoneExposure) or in a walk area fails here until it is given one or the other. Below that,
## the real scenes: each hint shows on first contact, once.

const SEEN_PATH: String = "user://test_hazard_hint_cover_seen.cfg"
const DAY: float = 5.25
const WORLD: String = "res://scripts/world/"

## Zone -> hazard word (data/zones.json) -> [hint kind, the scene script that tells it], or the
## reason it needs no hint.
const ZONES: Dictionary = {
	"lava_tubes": {
		"heat": [&"heat", "res://scripts/basalt_tunnels.gd"],
		"loose_basalt": [&"basalt", "res://scripts/basalt_tunnels.gd"],
		"dark": "Costs nothing: only the light changes.",
	},
	"flooded_aquifer": {
		"water_depth": [&"water", WORLD + "flooded_aquifer.gd"],
		"pressure_drop": [&"seal", WORLD + "flooded_aquifer.gd"],
		"slow_wading": [&"water", WORLD + "flooded_aquifer.gd"],
	},
	"colony_mine": {
		"collapse": [&"rockfall", WORLD + "colony_mine.gd"],
		"bad_air": [&"bad_air", WORLD + "colony_mine.gd"],
		"old_charges": [&"charge", WORLD + "colony_mine.gd"],
	},
	"ice_caves": {
		"cold": [&"cold", WORLD + "ice_caves.gd"],
		"slick_ice": [&"slick", WORLD + "ice_caves.gd"],
		"white_out": [&"whiteout", WORLD + "ice_caves.gd"],
	},
	"phobos": {
		"low_gravity": "Costs nothing: the hint line always names the jump and tether keys.",
		"dust": [&"dust", WORLD + "phobos_deep.gd"],
		"launch_window": "The shuttle board gives the window and the way home before the trip.",
	},
	"deimos": {
		"low_gravity": "Costs nothing: the hint line always names the jump and tether keys.",
		"dust": [&"dust", WORLD + "deimos_deep.gd"],
		"launch_window": "The shuttle board gives the window and the way home before the trip.",
		"locked_crates": "Not a danger: the crate itself says what it needs.",
	},
	"own_moon": {
		"low_gravity": "Costs nothing: the hint line always names the jump and tether keys.",
	},
	"hullabaloo": {
		"low_gravity": "Costs nothing: the hint line always names the jump and tether keys.",
		"launch_window": "The shuttle board gives the window and the way home before the trip.",
	},
	"valles_marineris": {
		"wind": "VallesDepth.wind_text names the cost and the shelter each time it gusts.",
		"long_drives": "VallesDepth's drive lines give the hours, and only the first drive costs any.",
		"thin_air": [&"thin_air", WORLD + "valles_hub.gd"],
	},
	"olympus_caves": {
		"heat": [&"suit_heat", WORLD + "olympus_hub.gd"],
		"scale": "Costs nothing: see getting_lost.",
		"getting_lost": "The way-up line below names the marker key each time.",
	},
	"polar_caps": {
		"cold": [&"polar_cold", WORLD + "polar_hub.gd"],
		"white_out": [&"whiteout", WORLD + "polar_hub.gd"],
	},
	"asteroid_belt": {
		"vacuum": [&"belt_air", WORLD + "belt_claim.gd"],
		"drift": [&"drift", WORLD + "belt_claim.gd"],
		"debris": [&"debris", WORLD + "belt_claim.gd"],
	},
	"outer_moons": {
		"radiation": [&"dose", WORLD + "moon_cave.gd"],
		"cold": [&"moon_cold", WORLD + "moon_cave.gd"],
		"long_trip": "The shuttle board gives the days before the trip.",
	},
}
## The suit clock of each place on it (ZoneExposure.PLACES).
const EXPOSURE: Dictionary = {
	"ice_caves": &"cold", "valles_marineris": &"thin_air", "olympus_caves": &"suit_heat",
	"polar_caps": &"polar_cold", "asteroid_belt": &"belt_air", "outer_moons": &"moon_cold",
}
## A walk area's hazards (WalkArea.hazards, and its vent blast).
const WALK_AREAS: Dictionary = {
	"air": &"crawl_air", "cold": &"crawl_cold", "falls": &"crawl_fall", "blast": &"crawl_blast",
	"dark": "Costs nothing: only the torch is shorter.",
}
const FARM_TIPS: Array[StringName] = [&"glow_gnats"]
## Said by the menu: the script that says it.
const MENU_TIPS: Dictionary = { &"hero": "res://scripts/ui/picker_ui.gd" }


func _hooked(script: String, kind: StringName) -> bool:
	var rx: RegEx = RegEx.new()
	rx.compile("(?:_tell_tip|_meet|HazardHints\\.tell)\\(&\"%s\"" % kind)
	return rx.search(FileAccess.get_file_as_string(script)) != null


## "" or what is wrong with one row's entry: a kind with words and a hook, or a reason.
func _entry_problem(what: String, entry: Variant, script: String) -> String:
	if entry is String:
		return "" if (entry as String).length() > 10 else "%s needs a hint or a reason it has none." % what
	if not HazardHints.WORDS.has(entry):
		return "%s has no hint '%s' in HazardHints.WORDS." % [what, entry]
	return "" if _hooked(script, entry) else "%s: %s never tells '%s'." % [what, script, entry]


func test_every_hazard_of_every_zone_has_a_hint_or_a_reason() -> String:
	var rows: Array[Dictionary] = ZoneData.rows()
	if rows.is_empty():
		return "There are no zones to check."
	for row: Dictionary in rows:
		var zone: String = str(row["id"])
		var known: Dictionary = ZONES.get(zone, {})
		for hazard: Variant in row["hazards"]:
			var what: String = "%s / %s" % [zone, hazard]
			if not known.has(hazard):
				return "%s is a hazard with no hint: add one to HazardHints and here, or say here why it needs none." % what
			var entry: Variant = known[hazard]
			var problem: String = _entry_problem(what, entry[0] if entry is Array else entry, entry[1] if entry is Array else "")
			if problem != "":
				return problem
		for hazard: String in known:
			if not hazard in row["hazards"]:
				return "%s / %s is listed here but not in data/zones.json." % [zone, hazard]
	return ""


func test_every_suit_clock_has_a_hint() -> String:
	for place: String in ZoneExposure.PLACES:
		if not EXPOSURE.has(place):
			return "%s runs on the suit clock but has no hint here." % place
		var told: bool = false
		for entry: Variant in ZONES[place].values():
			told = told or (entry is Array and entry[0] == EXPOSURE[place])
		if not told:
			return "%s's suit clock hint '%s' is told by none of its hazards." % [place, EXPOSURE[place]]
	return ""


func test_every_walk_area_hazard_has_a_hint_or_a_reason() -> String:
	var hazards: Array = WalkArea.new().hazards.keys()
	hazards.append("blast")
	for area_id: String in WalkArea.ids():
		for hazard: Variant in WalkArea.get_area(area_id).hazards:
			if not hazard in hazards:
				hazards.append(hazard)
	for hazard: Variant in hazards:
		if not WALK_AREAS.has(hazard):
			return "Walk area hazard '%s' has no hint: add one to HazardHints and here, or say here why it needs none." % hazard
		var problem: String = _entry_problem("Walk area %s" % hazard, WALK_AREAS[hazard], WORLD + "walk_area_scene.gd")
		if problem != "":
			return problem
	return ""


func test_no_hint_is_left_without_a_hazard() -> String:
	var used: Dictionary = {}
	for zone: String in ZONES:
		for entry: Variant in ZONES[zone].values():
			if entry is Array:
				used[entry[0]] = true
	for entry: Variant in WALK_AREAS.values():
		used[entry] = true
	for tip: StringName in FARM_TIPS:
		used[tip] = true
	for tip: StringName in MENU_TIPS:
		if not _hooked(MENU_TIPS[tip], tip):
			return "%s never says the tip '%s'." % [MENU_TIPS[tip], tip]
		used[tip] = true
	for kind: StringName in HazardHints.WORDS:
		if not used.has(kind):
			return "Hint '%s' belongs to no hazard in this file." % kind
	return ""


# --- The real scenes ----------------------------------------------------------------

func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `body` (returns "" or a problem) as the host in `place` at `depth`, an hour in, with no hint
## told yet. Every global it touches is put back.
func _in_place(place: String, depth: int, body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var held_path: String = HazardHints.path
	var held_local: String = GameState.local_player_id
	var held_guest: bool = FarmCommands.guest
	var held_days: float = GameClock.elapsed_days
	var held_zone: Array = [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.arrive_at, ZoneDepth.arrive_pending,
		ZoneDepth.arrive_from, BeltClaim.local_depth, MoonCave.local_depth, WalkAreaScene.area_id]
	HazardHints.path = SEEN_PATH
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.reset()
	FarmCommands.guest = false
	GameState.local_player_id = GameState.HOST_PLAYER_ID
	GameClock.elapsed_days = DAY
	var me: String = GameState.local_player_id
	GameState.player_places[me] = [place, depth]
	GameState.cold_since[me] = DAY - 1.0 / 24.0
	GameState.rover_zone = place
	GameState.rover_depth = 0
	GameState.rover_lent = true
	ZoneDepth.local_depth = 0
	ZoneDepth.local_layout = {}
	var problem: String = body.call()
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.path = held_path
	HazardHints.reset()
	ZoneDepth.local_zone = held_zone[0]
	ZoneDepth.local_depth = held_zone[1]
	ZoneDepth.local_layout = held_zone[2]
	ZoneDepth.arrive_at = held_zone[3]
	ZoneDepth.arrive_pending = held_zone[4]
	ZoneDepth.arrive_from = held_zone[5]
	BeltClaim.local_depth = held_zone[6]
	MoonCave.local_depth = held_zone[7]
	WalkAreaScene.area_id = held_zone[8]
	GameState.local_player_id = held_local
	FarmCommands.guest = held_guest
	SaveGame.restore(held)
	GameClock.elapsed_days = held_days
	return problem


func _open(path: String) -> Node:
	var scene: Node = (load(path) as PackedScene).instantiate()
	_tree().root.add_child(scene)
	return scene


func _drop(scene: Node) -> void:
	scene.get_parent().remove_child(scene)
	scene.free()


## How often the phone log of `scene` holds the hint of `kind`.
func _logged(scene: Node, kind: StringName) -> int:
	return (scene.get("_hud").get("_log_lines") as PackedStringArray).count(str(HazardHints.WORDS.get(kind, "no hint")))


## Meets a hazard twice in a rover zone's scene through `meet(scene)`: the hint must log once.
func _rover_zone_problem(path: String, place: String, kind: StringName, meet: Callable) -> String:
	return _in_place(place, 0, func() -> String:
		var scene: Node = _open(path)
		scene.get("_hud").set("_log_lines", PackedStringArray())
		HazardHints.reset()
		DirAccess.remove_absolute(SEEN_PATH)  # whatever the scene told while it was built
		meet.call(scene)
		var first: int = _logged(scene, kind)
		meet.call(scene)
		var second: int = _logged(scene, kind)
		_drop(scene)
		if first != 1:
			return "First contact should log the '%s' hint once, got %d." % [kind, first]
		return "" if second == 1 else "A second contact should not log '%s' again." % kind)


## Comes into reach of a prompt of the scene's hub or depth, as _process does.
func _near(scene: Node, near_kind: String) -> void:
	scene.set("_told_hub", "")
	scene.set("_hub_near", { "kind": near_kind, "id": "x" })
	scene.call(&"_tell_hub")


func test_the_mine_tells_bad_air_and_old_charges_once() -> String:
	var air: String = _rover_zone_problem(SceneSwitcher.MINE_SCENE, MineDepth.ZONE, &"bad_air", func(scene: Node) -> void: _near(scene, ColonyMine.BAD_AIR))
	if air != "":
		return air
	return _rover_zone_problem(SceneSwitcher.MINE_SCENE, MineDepth.ZONE, &"charge", func(scene: Node) -> void: _near(scene, ColonyMine.CHARGE))


func test_the_lava_tubes_tell_loose_basalt_once() -> String:
	return _rover_zone_problem("res://scenes/basalt_tunnels.tscn", ZoneDepth.ZONE, &"basalt", func(scene: Node) -> void: _near(scene, "basalt"))


func test_the_far_sites_tell_their_suit_clock_once() -> String:
	var heat: String = _rover_zone_problem(SceneSwitcher.OLYMPUS_SCENE, OlympusDepth.ZONE, &"suit_heat", func(scene: Node) -> void:
		scene.set("_told_heat_step", -1)
		scene.call(&"_process", 0.0))
	if heat != "":
		return heat
	var air: String = _rover_zone_problem(SceneSwitcher.VALLES_SCENE, VallesDepth.ZONE, &"thin_air", func(scene: Node) -> void:
		scene.set("_told_air_step", -1)
		scene.call(&"_process", 0.0))
	if air != "":
		return air
	return _rover_zone_problem(SceneSwitcher.POLAR_SCENE, PolarDepth.ZONE, &"polar_cold", func(scene: Node) -> void:
		scene.set("_told_cold_step", -1)
		scene.call(&"_process", 0.0))


func test_a_fresh_suit_is_told_nothing() -> String:
	return _in_place(OlympusDepth.ZONE, 0, func() -> String:
		GameState.cold_since[GameState.local_player_id] = GameClock.elapsed_days
		var scene: Node = _open(SceneSwitcher.OLYMPUS_SCENE)
		scene.call(&"_process", 0.0)
		var told: int = _logged(scene, &"suit_heat")
		_drop(scene)
		return "" if told == 0 else "No cooling is used yet, so there is nothing to tell.")


func test_a_polar_white_out_is_told_when_it_comes_down() -> String:
	var spell: float = -1.0
	for step: int in 24 * 12:
		var at: float = 1.0 + step / 24.0
		if PolarDepth.whiteout_active(GameState.world_seed, at) and not PolarDepth.whiteout_active(GameState.world_seed, at - 1.0 / 24.0):
			spell = at
			break
	if spell < 0.0:
		return "No white-out came down in 12 days."
	return _rover_zone_problem(SceneSwitcher.POLAR_SCENE, PolarDepth.ZONE, &"whiteout", func(scene: Node) -> void:
		GameClock.elapsed_days = spell - 1.0 / 24.0
		scene.call(&"_watch_whiteout")
		GameClock.elapsed_days = spell
		scene.call(&"_watch_whiteout"))


## Lets a moon or belt scene run until its toasts are over, and returns the tips it showed, in order.
func _toasts_of(scene: Node) -> Array[String]:
	var out: Array[String] = []
	for step: int in 60:
		scene.call(&"_process", 0.5)
		var text: String = (scene.get("_hint") as Label).text
		if text.begins_with("TIP: ") and (out.is_empty() or out[-1] != text):
			out.append(text)
	return out


func _trip_problem(path: String, place: String, days: float, want: Array[StringName]) -> String:
	return _in_place(place, 1, func() -> String:
		var me: String = GameState.local_player_id
		GameClock.elapsed_days = days
		GameState.shuttle_trips[me] = { "moon": place, "ends_at": days + 3.0, "expedition": true }
		GameState.cold_since[me] = days - 1.0 / 24.0
		GameState.dose_state[me] = [5.0, days]
		BeltClaim.local_depth = 1
		MoonCave.local_depth = 1
		var scene: Node = _open(path)
		var first: Array[String] = _toasts_of(scene)
		var again: Array[String] = _toasts_of(scene)
		_drop(scene)
		var lines: Array[String] = []
		for kind: StringName in want:
			lines.append(str(HazardHints.WORDS.get(kind, "no hint")))
		if first != lines:
			return "%s should show %s one after the other, got %s." % [place, want, first]
		return "" if again.is_empty() else "%s should tell each hint once, got %s." % [place, again])


func test_a_belt_claim_tells_suit_air_and_a_debris_pass() -> String:
	var calm: float = 5.0 + (BeltHazards.LENGTH_MIN + 60.0) / 1440.0
	var hit: float = 5.0 + 5.0 / 1440.0
	if BeltHazards.in_pass(1, calm) or not BeltHazards.in_pass(1, hit):
		return "The two times should be outside and inside a debris pass."
	var air_only: String = _trip_problem(BeltClaim.SCENE_PATH, BeltDepth.ZONE, calm, [&"belt_air"])
	if air_only != "":
		return air_only
	return _trip_problem(BeltClaim.SCENE_PATH, BeltDepth.ZONE, hit, [&"belt_air", &"debris"])


func test_a_moon_cave_tells_dose_and_cold() -> String:
	return _trip_problem(MoonCave.SCENE_PATH, MoonDepth.ZONE, DAY, [&"dose", &"moon_cold"])


## The tips a walk area shows in its first half minute.
func _walk_tips(area_id: String, before: Callable = Callable()) -> Array[String]:
	WalkAreaScene.area_id = area_id
	var scene: Node = _open(WalkAreaScene.SCENE_PATH)
	if before.is_valid():
		before.call(scene)
	var out: Array[String] = []
	for step: int in 60:
		scene.call(&"_update_hint", 0.5)
		scene.call(&"tick_hazards", 0.01)
		var text: String = (scene.get("_hint") as Label).text
		if text.begins_with("TIP: ") and (out.is_empty() or out[-1] != text):
			out.append(text)
	_drop(scene)
	return out


## A tip that another toast lands on comes back once the toast is over, then not again.
func test_a_hub_tip_cut_short_by_a_toast_comes_back_once() -> String:
	return _in_place(MoonDepth.ZONE, 1, func() -> String:
		var me: String = GameState.local_player_id
		GameState.shuttle_trips[me] = { "moon": MoonDepth.ZONE, "ends_at": DAY + 3.0, "expedition": true }
		GameState.dose_state[me] = [5.0, DAY]
		MoonCave.local_depth = 1
		var scene: Node = _open(MoonCave.SCENE_PATH)
		var dose: String = str(HazardHints.WORDS[&"dose"])
		var label: Label = scene.get("_hint") as Label
		for step: int in 20:
			if label.text == dose:
				break
			scene.call(&"_process", 0.5)
		if label.text != dose:
			_drop(scene)
			return "The dose hint never showed."
		GameState.phone_message.emit("Phone: a message.")
		var cut: String = label.text
		var back: Array[String] = _toasts_of(scene)
		var again: Array[String] = _toasts_of(scene)
		_drop(scene)
		if cut != "Phone: a message.":
			return "The message should replace the hint, got '%s'." % cut
		if back != [dose, str(HazardHints.WORDS[&"moon_cold"])]:
			return "The cut hint should come back once, then the next one, got %s." % [back]
		return "" if again.is_empty() else "A hint that came back should not repeat, got %s." % [again])


func test_a_walk_area_tip_cut_short_by_a_toast_comes_back_once() -> String:
	return _in_place(MineDepth.ZONE, 0, func() -> String:
		WalkAreaScene.area_id = OlympusCrawl.ID
		var scene: Node = _open(WalkAreaScene.SCENE_PATH)
		var label: Label = scene.get("_hint") as Label
		var tip: String = str(HazardHints.WORDS[&"crawl_air"])
		for step: int in 20:
			if label.text == tip:
				break
			scene.call(&"_update_hint", 0.5)
			scene.call(&"tick_hazards", 0.01)
		if label.text != tip:
			_drop(scene)
			return "The air hint never showed."
		scene.call(&"_toast", "Fan shut off.")
		var cut: String = label.text
		var back: Array[String] = []
		for step: int in 60:
			scene.call(&"_update_hint", 0.5)
			scene.call(&"tick_hazards", 0.01)
			if label.text.begins_with("TIP: ") and (back.is_empty() or back[-1] != label.text):
				back.append(label.text)
		_drop(scene)
		if cut != "Fan shut off.":
			return "The toast should replace the hint, got '%s'." % cut
		return "" if back == [tip] else "The cut hint should come back once and stay done, got %s." % [back])


func test_walk_areas_tell_their_hazards_once() -> String:
	return _in_place(MineDepth.ZONE, 0, func() -> String:
		for entry: Array in [[OlympusCrawl.ID, &"crawl_air"], [IceCrawl.ID, &"crawl_cold"], [VallesCrawl.ID, &"crawl_fall"]]:
			var tips: Array[String] = _walk_tips(entry[0])
			if tips.size() != 1 or tips[0] != str(HazardHints.WORDS.get(entry[1], "no hint")):
				return "%s should show the '%s' hint once, got %s." % [entry[0], entry[1], tips]
			var again: Array[String] = _walk_tips(entry[0])
			if not again.is_empty():
				return "%s should not tell its hint on a second visit, got %s." % [entry[0], again]
		if not _walk_tips(MineCrawl.ID).is_empty():
			return "The Mine crawl has only the dark, which costs nothing."
		return "")


func test_the_vent_maze_tells_air_in_a_patch_and_the_blast_when_it_hits() -> String:
	return _in_place(MineDepth.ZONE, 0, func() -> String:
		var at_door: Array[String] = _walk_tips(VentMaze.ID)
		if not at_door.is_empty():
			return "The vent maze's entrance has good air: nothing to tell yet, got %s." % [at_door]
		var in_patch: Array[String] = _walk_tips(VentMaze.ID, func(scene: Node) -> void:
			var area: WalkArea = scene.get("area")
			(scene.get("walker") as Node3D).global_position = area.cell_to_world(area.thin_air.keys()[0]))
		if in_patch != [str(HazardHints.WORDS.get(&"crawl_air", "no hint"))]:
			return "Thin air in the vent maze should tell the air hint, got %s." % [in_patch]
		var blown: Array[String] = _walk_tips(VentMaze.ID, func(scene: Node) -> void:
			var area: WalkArea = scene.get("area")
			(scene.get("state") as WalkAreaState).clock_s = area.blast.period_s - 0.5
			(scene.get("walker") as Node3D).global_position = area.cell_to_world(area.blast.cells[0]))
		return "" if blown == [str(HazardHints.WORDS.get(&"crawl_blast", "no hint"))] else "A blast should tell the blast hint, got %s." % [blown])

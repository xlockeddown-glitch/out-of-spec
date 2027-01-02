extends RefCounted
## Hazard first-contact hints (slice 173): HazardHints tells this PC's player each hazard
## kind once, names what helps, never marks another player's contact, and keeps what was
## told in a local file (like QuestSeen), not in the farm save.

const SEEN_PATH: String = "user://test_hazard_hints_seen.cfg"
const GUEST: String = "guest_other"
const ZONE_SCRIPTS: Array[String] = [
	"res://scripts/basalt_tunnels.gd", "res://scripts/world/belt_claim.gd", "res://scripts/world/colony_mine.gd",
	"res://scripts/world/deimos_deep.gd", "res://scripts/world/flooded_aquifer.gd",
	"res://scripts/world/ice_caves.gd", "res://scripts/world/phobos_deep.gd", "res://scripts/world/olympus_hub.gd",
	"res://scripts/world/valles_hub.gd", "res://scripts/world/polar_hub.gd", "res://scripts/world/moon_cave.gd",
	"res://scripts/world/walk_area_scene.gd", "res://scripts/world/gnat_view.gd", "res://scripts/ui/picker_ui.gd",
]


func _snapshot() -> Dictionary:
	return {
		"path": HazardHints.path, "local": GameState.local_player_id, "seed": GameState.world_seed,
		"guest": FarmCommands.guest, "rover_zone": GameState.rover_zone, "zone": ZoneDepth.local_zone, "depth": ZoneDepth.local_depth,
		"layout": ZoneDepth.local_layout, "arrive_at": ZoneDepth.arrive_at, "arrive_pending": ZoneDepth.arrive_pending, "trips": GameState.shuttle_trips.duplicate(true),
	}


func _restore(snap: Dictionary) -> void:
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.path = snap["path"]
	HazardHints.reset()
	GameState.local_player_id = snap["local"]
	GameState.world_seed = snap["seed"]
	FarmCommands.guest = snap["guest"]
	GameState.rover_zone = snap["rover_zone"]
	ZoneDepth.local_zone = snap["zone"]
	ZoneDepth.local_depth = snap["depth"]
	ZoneDepth.local_layout = snap["layout"]
	ZoneDepth.arrive_at = snap["arrive_at"]
	ZoneDepth.arrive_pending = snap["arrive_pending"]
	GameState.shuttle_trips = snap["trips"]


func _clean() -> void:
	HazardHints.path = SEEN_PATH
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.reset()


func test_first_contact_tells_once() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var me: String = GameState.local_player_id
	var first: String = HazardHints.tell(&"cold", me)
	var second: String = HazardHints.tell(&"cold", me)
	_restore(snap)
	if first != HazardHints.WORDS[&"cold"]:
		return "First cold contact should show the cold hint, got '%s'." % first
	return "" if second == "" else "A second cold contact should show nothing."


func test_each_kind_has_its_own_hint() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var me: String = GameState.local_player_id
	HazardHints.tell(&"cold", me)
	var heat: String = HazardHints.tell(&"heat", me)
	var problem: String = ""
	if heat != HazardHints.WORDS[&"heat"]:
		problem = "Heat should show its own hint after cold was told."
	for kind: StringName in HazardHints.WORDS:
		var line: String = str(HazardHints.WORDS[kind])
		if not line.begins_with("TIP: ") or line.contains("\n"):
			problem = "Hint for %s should be one TIP: line." % kind
	_restore(snap)
	return problem


func test_unknown_kind_tells_nothing() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var line: String = HazardHints.tell(&"no_such_hazard", GameState.local_player_id)
	_restore(snap)
	return "" if line == "" else "An unknown hazard kind should show nothing."


func test_another_players_contact_does_not_mark_mine() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var me: String = GameState.local_player_id
	var guest_line: String = HazardHints.tell(&"dust", "guest_other")
	var guest_seen: bool = HazardHints.is_seen(&"dust", "guest_other")
	var mine: String = HazardHints.tell(&"dust", me)
	_restore(snap)
	if guest_line != "" or guest_seen:
		return "Another player's contact should show nothing on this PC and mark nothing."
	return "" if mine == HazardHints.WORDS[&"dust"] else "This player's own dust hint should still show."


func test_told_survives_a_reload_and_is_per_farm() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var me: String = GameState.local_player_id
	HazardHints.tell(&"rockfall", me)
	HazardHints.reset()  # as a new session: read the file again
	var kept: bool = HazardHints.is_seen(&"rockfall", me)
	var again: String = HazardHints.tell(&"rockfall", me)
	GameState.world_seed = int(snap["seed"]) + 1  # another farm
	var other_farm: String = HazardHints.tell(&"rockfall", me)
	_restore(snap)
	if not kept or again != "":
		return "A told hint should stay told after the file is read again."
	return "" if other_farm == HazardHints.WORDS[&"rockfall"] else "Another farm should tell the hint again."


func test_empty_player_is_refused_and_the_path_is_restored() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var line: String = HazardHints.tell(&"cold", "")
	var marked: bool = HazardHints.is_seen(&"cold", "")
	var ours: String = HazardHints.path
	_restore(snap)
	if line != "" or marked:
		return "An empty player id should be told nothing and mark nothing."
	if ours != SEEN_PATH or HazardHints.path != snap["path"]:
		return "The test path should be set while testing and put back after."
	return ""


func test_the_kinds_are_the_known_set() -> String:
	var want: Array = [&"heat", &"cold", &"slick", &"whiteout", &"water", &"seal", &"rockfall", &"dust", &"drift",
		&"basalt", &"bad_air", &"charge", &"suit_heat", &"thin_air", &"polar_cold", &"belt_air", &"debris", &"moon_cold", &"dose",
		&"crawl_air", &"crawl_cold", &"crawl_fall", &"crawl_blast", &"glow_gnats", &"hero"]
	var have: Array = HazardHints.WORDS.keys()
	have.sort()
	want.sort()
	return "" if have == want else "HazardHints.WORDS should hold exactly %s, got %s." % [want, have]


func test_changing_the_path_reads_the_other_file_without_reset() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var other: String = "user://test_hazard_hints_other.cfg"
	DirAccess.remove_absolute(other)
	var me: String = GameState.local_player_id
	HazardHints.tell(&"heat", me)
	HazardHints.path = other  # no reset(): the cache must follow the path
	var fresh: bool = not HazardHints.is_seen(&"heat", me)
	HazardHints.tell(&"cold", me)
	HazardHints.path = SEEN_PATH
	var back: bool = HazardHints.is_seen(&"heat", me) and not HazardHints.is_seen(&"cold", me)
	DirAccess.remove_absolute(other)
	_restore(snap)
	if not fresh:
		return "A different path should not read the first file's marks."
	return "" if back else "Going back to the first path should read its marks again."


func test_host_and_guest_are_kept_apart_in_one_file() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var host: String = GameState.local_player_id
	var host_line: String = HazardHints.tell(&"slick", host)
	# This PC is now the guest's: it is told on its own screen, and the host's mark is not its own.
	GameState.local_player_id = GUEST
	var guest_seen_before: bool = HazardHints.is_seen(&"slick", GUEST)
	var guest_line: String = HazardHints.tell(&"slick", GUEST)
	var guest_again: String = HazardHints.tell(&"slick", GUEST)
	var host_line_here: String = HazardHints.tell(&"slick", host)
	var host_seen: bool = HazardHints.is_seen(&"slick", host)
	_restore(snap)
	if host_line != HazardHints.WORDS[&"slick"]:
		return "The host should be told slick on its first contact."
	if guest_seen_before or guest_line != HazardHints.WORDS[&"slick"] or guest_again != "":
		return "The guest should be told slick once, whatever the host was told."
	if host_line_here != "" or not host_seen:
		return "The host's own mark should stay, and be refused as another player's on the guest's PC."
	return ""


func test_every_zone_hook_names_a_known_kind_and_every_kind_has_a_hook() -> String:
	var used: Dictionary = {}
	var rx: RegEx = RegEx.new()
	rx.compile("(?:_tell_tip|_meet|HazardHints\\.tell)\\(&\"(\\w+)\"")
	for path: String in ZONE_SCRIPTS:
		var text: String = FileAccess.get_file_as_string(path)
		var hooks: int = 0
		for found: RegExMatch in rx.search_all(text):
			hooks += 1
			var kind: StringName = StringName(found.get_string(1))
			if not HazardHints.WORDS.has(kind):
				return "%s hooks an unknown hazard kind '%s'." % [path, kind]
			used[kind] = true
		if hooks == 0:
			return "%s should have at least one hazard hint hook." % path
	for kind: StringName in HazardHints.WORDS:
		if not used.has(kind):
			return "No zone script tells the '%s' hint." % kind
	return ""


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _drop(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _tips_in(hud: Node) -> int:
	var count: int = 0
	for line: String in hud.get("_log_lines"):
		if line.begins_with("TIP: "):
			count += 1
	return count


func test_a_tunnel_scene_logs_a_hint_once_per_kind() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var scene: Node = (load("res://scenes/basalt_tunnels.tscn") as PackedScene).instantiate()
	_root().add_child(scene)
	scene.call(&"_tell_tip", &"heat")
	scene.call(&"_tell_tip", &"heat")
	var after_heat: int = _tips_in(scene.get("_hud"))
	scene.call(&"_tell_tip", &"rockfall")
	var after_rock: int = _tips_in(scene.get("_hud"))
	_drop(scene)
	_restore(snap)
	if after_heat != 1:
		return "Meeting a hot vent twice should log one hint, got %d." % after_heat
	return "" if after_rock == 2 else "A second kind should log its own hint, got %d lines." % after_rock


func _open_ice(guest: bool) -> Node:
	FarmCommands.guest = guest
	GameState.rover_zone = IceDepth.ZONE  # the rover is here, not away
	var scene: Node = (load(SceneSwitcher.ICE_SCENE) as PackedScene).instantiate()
	_root().add_child(scene)
	return scene


## Puts a built Ice Caves scene's rover on `cell` with `slick` as the day's slick cells.
func _drive_onto(scene: Node, cell: Vector2i, slick: Array[Vector2i]) -> void:
	scene.set(&"_below", true)
	scene.set(&"_slick", slick)
	(scene.get("_rover") as Node3D).global_position = Vector3((cell.x - (ZoneDepth.WIDTH - 1) * 0.5) * TunnelRock.CELL_M, 0.0, (cell.y - (ZoneDepth.HEIGHT - 1) * 0.5) * TunnelRock.CELL_M)
	scene.call(&"_watch_ice")


func test_a_guest_driving_onto_slick_ice_is_told_on_its_own_screen() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	GameState.local_player_id = GUEST
	var scene: Node = _open_ice(true)
	var plain: Array[Vector2i] = [Vector2i(3, 3)]
	_drive_onto(scene, Vector2i(5, 5), plain)  # a cell that is not slick
	var off_ice: int = _tips_in(scene.get("_hud"))
	_drive_onto(scene, Vector2i(3, 3), plain)
	var on_ice: int = _tips_in(scene.get("_hud"))
	scene.set(&"_slick_last", Vector2i(-1, -1))
	_drive_onto(scene, Vector2i(3, 3), plain)
	var again: int = _tips_in(scene.get("_hud"))
	var marked: bool = HazardHints.is_seen(&"slick", GUEST)
	var host_marked: bool = HazardHints.is_seen(&"slick", snap["local"])
	_drop(scene)
	_restore(snap)
	if off_ice != 0:
		return "A guest off the slick ice should be told nothing."
	if on_ice != 1 or not marked:
		return "A guest on slick ice should be told once on its own screen (%d lines)." % on_ice
	if again != 1:
		return "A guest meeting slick ice again should not be told again."
	return "" if not host_marked else "A guest's contact should not mark the host."


func test_the_host_is_told_slick_only_when_its_own_roll_skids() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var scene: Node = _open_ice(false)
	var plain: Array[Vector2i] = [Vector2i(3, 3)]
	_drive_onto(scene, Vector2i(3, 3), plain)  # no rover place on the farm: no skid is rolled
	var told: int = _tips_in(scene.get("_hud"))
	_drop(scene)
	_restore(snap)
	return "" if told == 0 else "The host should not be told slick when no skid happened."


func _dust_hint_check(scene_path: String, moon: String) -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	var me: String = GameState.local_player_id
	var problem: String = ""
	GameState.shuttle_trips.erase(me)
	var bare: Node = (load(scene_path) as PackedScene).instantiate()
	_root().add_child(bare)
	var bare_text: String = (bare.get("_hint") as Label).text
	var bare_seen: bool = HazardHints.is_seen(&"dust", me)
	_drop(bare)
	GameState.shuttle_trips[me] = { "moon": moon, "ends_at": 1.0e9 }
	var trip: Node = (load(scene_path) as PackedScene).instantiate()
	_root().add_child(trip)
	var first_text: String = (trip.get("_hint") as Label).text
	var trip_seen: bool = HazardHints.is_seen(&"dust", me)
	_drop(trip)
	var again: Node = (load(scene_path) as PackedScene).instantiate()
	_root().add_child(again)
	var again_text: String = (again.get("_hint") as Label).text
	_drop(again)
	_restore(snap)
	if "TIP: " in bare_text or bare_seen:
		problem = "%s: a scene load with no trip is not a first contact with dust." % moon
	elif not trip_seen or not str(HazardHints.WORDS[&"dust"]) in first_text:
		problem = "%s: the first trip should show the dust hint and mark it." % moon
	elif str(HazardHints.WORDS[&"dust"]) in again_text:
		problem = "%s: the dust hint should show once." % moon
	return problem


func test_phobos_tells_dust_only_on_a_real_trip_and_once() -> String:
	return _dust_hint_check(PhobosDeep.SCENE_PATH, Shuttle.PHOBOS)


func test_deimos_tells_dust_only_on_a_real_trip_and_once() -> String:
	return _dust_hint_check(DeimosDeep.SCENE_PATH, Shuttle.DEIMOS)


func test_a_guest_parked_on_slick_ice_is_not_told_until_it_drives_onto_it() -> String:
	var snap: Dictionary = _snapshot()
	_clean()
	GameState.local_player_id = GUEST
	var scene: Node = _open_ice(true)
	var slick: Array[Vector2i] = [Vector2i(3, 3)]
	_drive_onto(scene, Vector2i(3, 3), slick)  # first look: the rover is just parked there
	var parked: int = _tips_in(scene.get("_hud"))
	_drive_onto(scene, Vector2i(5, 5), slick)
	_drive_onto(scene, Vector2i(3, 3), slick)  # now driven onto it
	var driven: int = _tips_in(scene.get("_hud"))
	_drop(scene)
	_restore(snap)
	if parked != 0:
		return "A rover parked on slick ice should not tell the guest."
	return "" if driven == 1 else "Driving onto slick ice should tell the guest once, got %d." % driven

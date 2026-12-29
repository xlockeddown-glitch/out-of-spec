extends RefCounted
## Slice 172: pins what Phobos has against docs/design/zones.md (section 5 table, the
## section 5 "Phobos and Deimos as distinct places" table and section 10.3): a playable
## hub, native Runner strays, daily station finds, and the strays and larder quests.
## Open gaps against the doc are listed in docs/decisions.md (slice 172), not built here.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const RUNNER: String = "banded_regolith_runner"


func _add(node: Node) -> void:
	(Engine.get_main_loop() as SceneTree).root.add_child(node)


func _drop(node: Node) -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(node)
	node.free()


func _scene(path: String) -> Node:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var node: Node = scene.instantiate()
	_add(node)
	return node


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(606060)
	gs.local_player_id = HOST
	return gs


func test_phobos_zone_row_is_playable_and_lists_the_doc_finds() -> String:
	if not ZoneData.has_zone(&"phobos"):
		return "data/zones.json is missing the phobos row."
	if not ZoneData.is_playable(&"phobos"):
		return "Phobos must remain playable with a valid hub_scene."
	var finds: Variant = ZoneData.zone(&"phobos").get("finds", [])
	if not finds is Array:
		return "Phobos finds must be a list."
	for want: String in ["station_data", "robot_parts", "tarantulas"]:
		if not want in (finds as Array):
			return "Phobos zone row must list %s in finds." % want
	return ""


func test_runner_is_native_and_the_tunnel_is_tied_to_it() -> String:
	var native: Array[String] = []
	for row: Dictionary in DataManager.get_records(&"tarantula_species"):
		if str(row.get("found_in", "")) == Shuttle.PHOBOS:
			native.append(str(row.get("id", "")))
	if not RUNNER in native:
		return "banded_regolith_runner must be in Phobos's native list, got %s." % [native]
	if str(GameStateScript.RUNNER) != RUNNER:
		return "GameState.RUNNER (what a stray catch adds) must be %s." % RUNNER
	var species: Dictionary = DataManager.get_record(&"tarantula_species", &"banded_regolith_runner")
	var shown: String = str(species.get("common_name", ""))
	if shown == "" or not PhobosServiceTunnel.STRAY_HINT.contains(shown):
		return "The tunnel's stray hint must name '%s': %s" % [shown, PhobosServiceTunnel.STRAY_HINT]
	if not PhobosServiceTunnel.STRAY_CAUGHT_TEXT.contains(shown):
		return "The tunnel's caught line must name '%s'." % shown
	return ""


func test_documented_numbers_are_pinned() -> String:
	var problems: Array[String] = []
	if PhobosServiceTunnel.STRAY_COUNT != 3:
		problems.append("Three strays a day are documented, got %d." % PhobosServiceTunnel.STRAY_COUNT)
	if PhobosServiceTunnel.STRAY_SPOTS.size() <= 3:
		problems.append("There must be more stray spots than the three picked a day.")
	if PhobosDepth.MIN_FINDS != 3 or PhobosDepth.MAX_FINDS != 5:
		problems.append("3-5 finds a day are documented, got %d-%d." % [PhobosDepth.MIN_FINDS, PhobosDepth.MAX_FINDS])
	if PhobosDepth.MAX_DEPTH != 1 or PhobosDepth.ZONE != Shuttle.PHOBOS:
		problems.append("Phobos is depth 1 only (documented).")
	return "\n".join(problems)


func test_daily_strays_are_unique_in_range_and_deterministic() -> String:
	for day: int in [1, 2, 7, 40]:
		var picked: Array[int] = PhobosServiceTunnel.stray_indices_for_day(day)
		if picked.size() != 3:
			return "Day %d: expected 3 strays, got %d." % [day, picked.size()]
		var seen: Dictionary = {}
		for i: int in picked:
			if i < 0 or i >= PhobosServiceTunnel.STRAY_SPOTS.size():
				return "Day %d: stray index %d is out of range." % [day, i]
			if seen.has(i):
				return "Day %d: stray index %d repeats." % [day, i]
			seen[i] = true
		if picked != PhobosServiceTunnel.stray_indices_for_day(day):
			return "Day %d: the strays are not deterministic." % day
	return ""


func test_depth_finds_use_known_kinds_and_rewards_and_are_deterministic() -> String:
	for kind: String in PhobosDepth.KINDS:
		if not PhobosDepth.REWARDS.has(kind) or not PhobosDepth.NAMES.has(kind):
			return "PhobosDepth.REWARDS/NAMES is missing kind '%s'." % kind
	# Rewards are credits only (no robot-part item exists); every reward key must be a
	# known paying key or a real item record.
	for kind: String in PhobosDepth.REWARDS:
		var reward: Dictionary = PhobosDepth.REWARDS[kind]
		if reward.is_empty():
			return "Reward for '%s' is empty." % kind
		for key: String in reward:
			if key == "credits":
				if int(reward[key]) <= 0:
					return "Reward credits for '%s' must be positive." % kind
			elif not DataManager.has_record(&"items", StringName(key)):
				return "Reward '%s' of '%s' is not credits or an item record." % [key, kind]
	for seed_value: int in [424242, 987654]:
		for day: int in [1, 2, 3]:
			var layout: Dictionary = PhobosDepth.layout(seed_value, day)
			var finds: Array = layout.get("finds", [])
			if finds.size() < 3 or finds.size() > 5:
				return "Seed %d day %d: %d finds, documented 3-5." % [seed_value, day, finds.size()]
			for find: Variant in finds:
				var row: Dictionary = find as Dictionary
				if not str(row.get("kind", "")) in PhobosDepth.KINDS:
					return "Seed %d day %d: find kind '%s' is not in KINDS." % [seed_value, day, row.get("kind", "")]
				if not PhobosDepth.is_valid_find_id(str(row.get("id", ""))):
					return "Seed %d day %d: find id '%s' is not valid." % [seed_value, day, row.get("id", "")]
			if layout != PhobosDepth.layout(seed_value, day):
				return "Seed %d day %d: the layout is not deterministic." % [seed_value, day]
	if PhobosDepth.layout(424242, 1) == PhobosDepth.layout(987654, 1):
		return "Two seeds produced the same layout."
	return ""


func test_both_quests_pass_data_problem_and_resolve_givers_and_rewards() -> String:
	var phone: Array[String] = []
	for id: String in ["strays", "larder"]:
		if not DataManager.has_record(&"quests", StringName(id), "quests"):
			return "data/quests.json is missing '%s'." % id
		var quest: Dictionary = DataManager.get_record(&"quests", StringName(id), "quests")
		var problem: String = QuestEngine.data_problem(quest)
		if problem != "":
			return "Quest '%s' has a data problem: %s" % [id, problem]
		if str(quest.get("giver", "")) != "odalys":
			return "Quest '%s' must come from Odalys (zones.md section 5)." % id
		phone.append(str(quest.get("offer_line", "")))
		phone.append(str((quest.get("rewards", {}) as Dictionary).get("phone", "")))
	for line: String in phone:
		if line == "":
			return "A Phobos quest has no offer or done line."
	return ""


func test_strays_quest_shape() -> String:
	var strays: Dictionary = DataManager.get_record(&"quests", &"strays", "quests")
	var offer: Dictionary = strays.get("offer", {})
	if str(offer.get("counter", "")) != "reached_phobos":
		return "Quest 'strays' must be offered on reached_phobos."
	var steps: Array = strays.get("steps", [])
	var catch_step: Dictionary = steps[0] if steps.size() == 1 else {}
	if str(catch_step.get("check", "")) != "find_in_zone" or str(catch_step.get("zone", "")) != "phobos" or str(catch_step.get("species", "")) != "banded_regolith_runner":
		return "Quest 'strays' must be one find_in_zone step for the runner on Phobos."
	if int((strays.get("rewards", {}) as Dictionary).get("xp_husbandry", 0)) <= 0:
		return "Quest 'strays' must pay Husbandry XP (zones.md section 10.3)."
	return ""


func test_larder_quest_has_the_documented_steps_in_order() -> String:
	var larder: Dictionary = DataManager.get_record(&"quests", &"larder", "quests")
	var ids: Array[String] = []
	var fly: Dictionary = {}
	var checks: Dictionary = {}
	for step: Variant in larder.get("steps", []):
		var row: Dictionary = step as Dictionary
		ids.append(str(row.get("id", "")))
		checks[str(row.get("id", ""))] = str(row.get("check", ""))
		if str(row.get("id", "")) == "fly":
			fly = row
	var want: Array[String] = ["colony", "tolerance", "crate", "fly", "dock", "calibrate", "release"]
	if ids != want:
		return "Larder steps are %s, expected %s." % [ids, want]
	# Not an old zone visit: somebody is on Phobos now, or the crate is already there.
	if str(fly.get("check", "")) != "larder_arrival":
		return "Larder 'fly' must wait for an arrival on Phobos."
	var gs: GameStateScript = _farm()
	var before: int = QuestEngine.check_value(gs, fly, [HOST])
	gs.player_places[HOST] = [Shuttle.HULLABALOO, 0]
	var elsewhere: int = QuestEngine.check_value(gs, fly, [HOST])
	gs.player_places[HOST] = [Shuttle.PHOBOS, 0]
	var there: int = QuestEngine.check_value(gs, fly, [HOST])
	gs.player_places.clear()
	gs.larder_state["crate"] = "at_dock"
	var docked: int = QuestEngine.check_value(gs, fly, [HOST])
	gs.free()
	if [before, elsewhere, there, docked] != [0, 0, 1, 1]:
		return "Larder 'fly' reads %s before, elsewhere, on Phobos and docked." % [[before, elsewhere, there, docked]]
	if checks["dock"] != "larder_crate" or checks["release"] != "larder_crate" or checks["calibrate"] != "larder_calibrated":
		return "Larder dock/calibrate/release checks changed: %s" % [checks]
	return ""


func test_booking_phobos_counts_reached_phobos() -> String:
	var held: float = GameClock.elapsed_days
	var gs: GameStateScript = _farm()
	gs.credits = 500
	gs.shuttle_licensed = true
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
	var opened: bool = false
	for hour: int in 48:
		GameClock.elapsed_days = float(hour) / 24.0
		if Shuttle.is_open(Shuttle.PHOBOS, GameClock.elapsed_days):
			opened = true
			break
	var problem: String = ""
	if not opened:
		problem = "No open Phobos window found in the first two days."
	elif gs.action_count("reached_phobos", HOST) != 0:
		problem = "reached_phobos must start at 0."
	else:
		var answer: String = gs.book_shuttle(Shuttle.PHOBOS, [HOST])
		if answer != "":
			problem = "Booking Phobos was refused: '%s'" % answer
		elif gs.action_count("reached_phobos", HOST) != 1:
			problem = "Booking Phobos must count reached_phobos once, got %d." % gs.action_count("reached_phobos", HOST)
	GameClock.elapsed_days = held
	CoopWalkers.out.erase(HOST)
	gs.free()
	return problem


func test_catching_a_stray_counts_catch_stray() -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 4.2
	var gs: GameStateScript = _farm()
	gs.player_places[HOST] = [Shuttle.PHOBOS, 0]
	var day: int = GameClock.get_day_index()
	var problem: String = ""
	if gs.action_count("catch_stray", HOST) != 0:
		problem = "catch_stray must start at 0."
	else:
		var why: String = gs.catch_stray(PhobosServiceTunnel.stray_indices_for_day(day)[0], day)
		if why != "":
			problem = "A stray catch was refused: '%s'" % why
		elif gs.action_count("catch_stray", HOST) != 1 or not gs.is_caught(RUNNER):
			problem = "A catch must count catch_stray and give the Runner."
	GameClock.elapsed_days = held
	gs.free()
	return problem


func test_hub_scene_has_hatch_to_the_tunnel_and_the_other_exits() -> String:
	var hub: PhobosHub = _scene(SceneSwitcher.PHOBOS_SCENE) as PhobosHub
	if hub == null:
		return "The Phobos hub scene does not load as a PhobosHub."
	var problems: Array[String] = []
	for part: String in ["console_click", "board_click", "hatch_click", "hook_click"]:
		if hub.get(part) == null:
			problems.append("The hub has no %s." % part)
	if hub.walker == null or hub.camera == null:
		problems.append("The hub has a walker and a camera.")
	if hub.hook_click != null and Inspectable.inspect_text(hub.hook_click.prop_id) == "":
		problems.append("The shed-skin hook sign has no inspect text.")
	if hub.get_node_or_null("ShedSkin") == null or hub.get_node_or_null("Grille") == null:
		problems.append("The shed skin and torn grille are no longer in the hub.")
	var changed: Array[String] = []
	hub.change_scene = func(path: String) -> void: changed.append(path)
	hub.walker.position = PhobosHub.SPOTS["Hatch"]
	if hub.hatch_click != null:
		hub.hatch_click.clicked.emit()
	if changed != [PhobosServiceTunnel.SCENE_PATH]:
		problems.append("The hub hatch must lead to the service tunnel, got %s." % [changed])
	_drop(hub)
	return "\n".join(problems)


func test_service_tunnel_scene_has_ladder_deep_hatch_and_three_strays() -> String:
	var tunnel: PhobosServiceTunnel = _scene(PhobosServiceTunnel.SCENE_PATH) as PhobosServiceTunnel
	if tunnel == null:
		return "The service tunnel scene does not load as a PhobosServiceTunnel."
	var problems: Array[String] = []
	if tunnel.ladder_click == null or tunnel.deep_hatch_click == null:
		problems.append("The tunnel needs its ladder up and its hatch down.")
	if tunnel.stray_clicks.size() != 3:
		problems.append("The tunnel shows %d strays, documented 3." % tunnel.stray_clicks.size())
	_drop(tunnel)
	return "\n".join(problems)


func test_deep_scene_has_hatch_up_wipe_stop_and_daily_finds() -> String:
	var deep: PhobosDeep = _scene(PhobosDeep.SCENE_PATH) as PhobosDeep
	if deep == null:
		return "The deep scene does not load as a PhobosDeep."
	var problems: Array[String] = []
	if deep.hatch_up_click == null or deep.wipe_click == null:
		problems.append("The deck needs its hatch up and its wipe stop.")
	if deep.find_clicks.size() < 3 or deep.find_clicks.size() > 5:
		problems.append("The deck shows %d finds, documented 3-5." % deep.find_clicks.size())
	_drop(deep)
	return "\n".join(problems)

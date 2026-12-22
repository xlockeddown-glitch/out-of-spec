extends RefCounted
## Tests for the Rime Carapace Spinner's dome tank (docs/decisions.md, 2026-11-28).

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const SPINNER: String = "rime_carapace_spinner"
const SPINNER_NAME: StringName = &"rime_carapace_spinner"


func _make_state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(123456)
	gs.local_player_id = "player_1"
	gs.hygrometer.error = 0.0
	return gs


func test_no_dome_tank_drops_spinner_and_keeps_the_other_three() -> String:
	if SPINNER_NAME in GameStateScript.NO_DOME_TANK:
		return "NO_DOME_TANK must no longer include rime_carapace_spinner."
	for expected: StringName in [&"banded_regolith_runner", &"brass_glint_reticle", &"low_g_titan_carapace"]:
		if not expected in GameStateScript.NO_DOME_TANK:
			return "NO_DOME_TANK must still include %s." % expected
	if GameStateScript.NO_DOME_TANK.size() != 3:
		return "NO_DOME_TANK should have 3 entries, got %d." % GameStateScript.NO_DOME_TANK.size()
	return ""


func test_caught_spinner_molts_and_spool_can_be_collected_by_pickup_and_sitter() -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 4.2
	var gs: GameStateScript = _make_state()
	var problem: String = ""
	if not gs.catch_species(SPINNER):
		problem = "Could not catch Spinner."
	if problem == "" and gs.enclosure_pause_reason(SPINNER) != "":
		problem = "Spinner with calibrated hygrometer must not be paused: '%s'" % gs.enclosure_pause_reason(SPINNER)
	if problem == "":
		gs._tick_enclosures(gs.molt_days() * 0.5)
		if gs.is_enclosure_spool_ready(SPINNER):
			problem = "Spinner must not finish molting at half molt_days."
	if problem == "":
		gs._tick_enclosures(gs.molt_days() * 0.5 + 0.001)
		if not gs.is_enclosure_spool_ready(SPINNER):
			problem = "Spinner must finish molting after molt_days of good conditions."
	if problem == "":
		var spools_before: int = gs.optical_silk_spools
		if not gs.collect_enclosure_spool(SPINNER, "player_1") or gs.optical_silk_spools != spools_before + 1:
			problem = "collect_enclosure_spool must collect the Spinner's spool."
		elif gs.is_enclosure_spool_ready(SPINNER):
			problem = "Spinner spool must reset after collection."
	if problem == "":
		gs._tick_enclosures(gs.molt_days() + 0.001)
		var spools_before_sitter: int = gs.optical_silk_spools
		gs.lab_sitter = LabSitter.new_booking(GameClock.get_day_index())
		gs._sitter_tend()
		if gs.optical_silk_spools != spools_before_sitter + 1 or int(gs.lab_sitter.get("spools", 0)) != 1:
			problem = "Lab sitter must collect the Spinner's ready spool."
	gs.free()
	GameClock.elapsed_days = held
	return problem


func test_dome_scene_has_spinner_tank_hidden_empty_when_not_caught() -> String:
	var packed: PackedScene = load("res://scenes/dome_interior.tscn") as PackedScene
	if packed == null:
		return "Could not load scenes/dome_interior.tscn."
	var dome: Node3D = packed.instantiate() as Node3D
	if dome == null:
		return "Could not instantiate dome_interior.tscn."
	# Let the tank build its bed slot and the dome attach its controls.
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var problem: String = ""
	var stand: Node = dome.get_node_or_null("SpinnerStand")
	var tank: Terrarium = dome.get_node_or_null("%SpinnerTank") as Terrarium
	if stand == null or tank == null:
		problem = "Dome scene must have SpinnerStand and unique-name %SpinnerTank."
	elif tank.species_id != SPINNER:
		problem = "SpinnerTank species_id must be '%s', got '%s'." % [SPINNER, tank.species_id]
	else:
		var inspect: Inspectable = tank.get_node_or_null("Inspect") as Inspectable
		if inspect == null or inspect.prop_id != "spinner_tank":
			problem = "SpinnerTank must have an Inspect Area3D with prop_id 'spinner_tank'."
		elif Inspectable.inspect_text("spinner_tank") == "spinner_tank":
			problem = "data/props.json must have inspect text for 'spinner_tank'."
		elif tank.spool_pickup == null:
			problem = "SpinnerTank must have spool_pickup wired."
	if problem == "" and not GameState.is_caught(SPINNER):
		var bed := tank.get_node_or_null("SubstrateModel") as ModelSlot
		if bed == null or bed.visible:
			problem = "An empty Spinner tank needs a hidden bed slot."
		elif not tank._is_empty():
			problem = "SpinnerTank must report _is_empty() when Spinner is not caught."
		elif tank.status_led.visible or tank.heat_lamp.visible or tank.tarantula.visible:
			problem = "SpinnerTank LED, heat lamp, and tarantula must be hidden when not caught."
	dome.free()
	return problem


func test_old_save_with_spinner_loads_without_instant_molt() -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 10.2
	var source: GameStateScript = _make_state()
	var old_save: Dictionary = source.farm_to_dict()
	source.free()
	(old_save["enclosures"] as Dictionary)[SPINNER] = {
		"molt_progress": 0.0,
		"molt_stage": int(GameStateScript.MoltStage.ACTIVE),
		"exuvia_until_day": 0,
	}
	(old_save["enclosure_origins"] as Dictionary)[SPINNER] = GameStateScript.TEST_POD_ORIGIN
	var loaded: GameStateScript = _make_state()
	var err: String = loaded.farm_from_dict(old_save)
	var problem: String = ""
	if err != "":
		problem = "Old save with Spinner must load cleanly: %s" % err
	elif not loaded.is_caught(SPINNER):
		problem = "Loaded farm must keep the caught Spinner."
	elif float(loaded.enclosures[SPINNER]["molt_progress"]) != 0.0 or loaded.is_enclosure_spool_ready(SPINNER):
		problem = "Old save Spinner must start molt clock at 0.0, not owe an instant molt."
	else:
		loaded._tick_enclosures(loaded.molt_days() * 0.25)
		var p: float = float(loaded.enclosures[SPINNER]["molt_progress"])
		if p <= 0.0 or loaded.is_enclosure_spool_ready(SPINNER):
			problem = "First day after load must progress normally, got progress=%s." % p
	if CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		problem = "Expected protocol %d, got %d." % [ProtocolPin.EXPECTED, CoopSession.PROTOCOL]
	loaded.free()
	GameClock.elapsed_days = held
	return problem

extends RefCounted
## Slice 257: the field phone's battery and fuel rows across the Mars zone scenes.

const BasaltScript: GDScript = preload("res://scripts/basalt_tunnels.gd")


func _zone_scenes() -> Array[String]:
	return [
		SceneSwitcher.TUNNELS_SCENE,
		SceneSwitcher.AQUIFER_SCENE,
		SceneSwitcher.MINE_SCENE,
		SceneSwitcher.ICE_SCENE,
		SceneSwitcher.VALLES_SCENE,
		SceneSwitcher.OLYMPUS_SCENE,
		SceneSwitcher.POLAR_SCENE,
	]


func test_zone_scenes_show_battery_at_ready_and_update_on_low_charge() -> String:
	var held_fuel: Dictionary = GameState.rover_fuel.duplicate()
	var held_bat: Dictionary = GameState.rover_battery.duplicate()
	var held_transforms: Dictionary = GameState.rover_transforms.duplicate()
	var held_zone: String = GameState.rover_zone
	var held_places: Dictionary = GameState.player_places.duplicate(true)
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	GameState.rover_zone = GameState.TUNNELS_ZONE
	GameState._set_place(GameState.local_player_id, GameState.TUNNELS_ZONE, 0)
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var expected_mid: String = "BATTERY  " + RoverBattery.text(RoverBattery.shown_voltage(0.5))
	var expected_low: String = "BATTERY  " + RoverBattery.text(RoverBattery.shown_voltage(0.05))
	var problem: String = ""
	for scene_path: String in _zone_scenes():
		GameState.rover_fuel[GameState.TUNNEL_ROVER] = 12.6
		GameState.rover_battery[GameState.TUNNEL_ROVER] = 0.5
		var packed: PackedScene = load(scene_path) as PackedScene
		var zone: Node = packed.instantiate()
		# The rover reads as away in any zone but the one it is in (B4).
		GameState.rover_zone = zone._zone_id()
		GameState._set_place(GameState.local_player_id, GameState.rover_zone, 0)
		root.add_child(zone)
		zone.set_process(false)
		var label: Label = zone._hud.get_node("%SpeedLabel").get_parent().get_node("BatteryLabel") as Label
		var fuel: Label = label.get_parent().get_node("FuelLabel")
		if fuel.text != "FUEL  12.5 L" or not fuel.visible or fuel.get_theme_color("font_color") != ScopeTheme.on_card(FieldPhoneHUD.COLOR_OK):
			problem = "%s must show the fuel gauge on arrival." % scene_path
		elif label.text != expected_mid or not label.visible:
			problem = "%s must show '%s' right after _ready, got '%s'." % [scene_path, expected_mid, label.text]
		elif label.get_theme_color("font_color") != ScopeTheme.on_card(FieldPhoneHUD.COLOR_OK):
			problem = "%s must show OK colour at 0.5 charge." % scene_path
		if problem == "":
			GameState.rover_fuel[GameState.TUNNEL_ROVER] = 1.0
			GameState.rover_battery[GameState.TUNNEL_ROVER] = 0.05
			zone._update_phone_speed()
			if fuel.text != "FUEL  1.0 L" or fuel.get_theme_color("font_color") != ScopeTheme.on_card(FieldPhoneHUD.COLOR_FAIL):
				problem = "%s must show a red low fuel reading." % scene_path
			elif label.text != expected_low:
				problem = "%s must update to '%s' on low charge, got '%s'." % [scene_path, expected_low, label.text]
			elif not label.has_theme_color_override("font_color") or label.get_theme_color("font_color") != ScopeTheme.on_card(FieldPhoneHUD.COLOR_FAIL):
				problem = "%s must override font_color to FAIL on low charge." % scene_path
		root.remove_child(zone)
		zone.free()
		if problem != "":
			break
	FarmCommands.guest = held_guest
	GameState.player_places = held_places
	GameState.rover_zone = held_zone
	GameState.rover_transforms = held_transforms
	GameState.rover_battery = held_bat
	GameState.rover_fuel = held_fuel
	ZoneDepth.set_local(0, {})  # the zone scenes leave their own map in use
	return problem


func test_every_zone_scene_root_extends_basalt_tunnels() -> String:
	for scene_path: String in _zone_scenes():
		var packed: PackedScene = load(scene_path) as PackedScene
		var zone: Node = packed.instantiate()
		var script: Script = zone.get_script() as Script
		var inherits_basalt: bool = false
		while script != null:
			if script == BasaltScript:
				inherits_basalt = true
				break
			script = script.get_base_script()
		zone.free()
		if not inherits_basalt:
			return "%s root script must be or extend basalt_tunnels.gd." % scene_path
	return ""


func test_the_row_reads_a_known_charge_at_ready_then_clears_when_the_rover_leaves() -> String:
	# Without the _ready refresh the row stays at its "BATTERY  --" default until the
	# first draw, so the exact 0.42 reading here fails on the old code.
	var held_fuel: Dictionary = GameState.rover_fuel.duplicate()
	var held_bat: Dictionary = GameState.rover_battery.duplicate()
	var held_transforms: Dictionary = GameState.rover_transforms.duplicate()
	var held_zone: String = GameState.rover_zone
	var held_places: Dictionary = GameState.player_places.duplicate(true)
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	GameState.rover_zone = GameState.TUNNELS_ZONE
	GameState._set_place(GameState.local_player_id, GameState.TUNNELS_ZONE, 0)
	GameState.rover_fuel[GameState.TUNNEL_ROVER] = 3.0
	GameState.rover_battery[GameState.TUNNEL_ROVER] = 0.42
	var expected: String = "BATTERY  " + RoverBattery.text(RoverBattery.shown_voltage(0.42))
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var packed: PackedScene = load(SceneSwitcher.TUNNELS_SCENE) as PackedScene
	var zone: Node = packed.instantiate()
	root.add_child(zone)
	zone.set_process(false)
	var label: Label = zone._hud.get_node("%SpeedLabel").get_parent().get_node("BatteryLabel") as Label
	var problem: String = ""
	var fuel: Label = label.get_parent().get_node("FuelLabel")
	if fuel.get_theme_color("font_color") != ScopeTheme.on_card(FieldPhoneHUD.COLOR_WARN):
		problem = "Fuel must be amber at 3 L."
	elif expected == "BATTERY  --":
		problem = "Precondition: the 0.42 reading must differ from the away text."
	elif label.text != expected:
		problem = "The zone must read '%s' right after _ready, got '%s'." % [expected, label.text]
	if problem == "":
		GameState.rover_zone = ""  # the rover is no longer in this zone
		if zone._rover.away_text() == "":
			problem = "Precondition: rover_zone == '' must make the tunnel rover away."
		else:
			zone._update_phone_speed()
			if fuel.text != "FUEL  --" or fuel.get_theme_color("font_color") != ScopeTheme.CARD_INK_MUTED:
				problem = "An away rover must clear the fuel reading and colour."
			elif label.text != "BATTERY  --":
				problem = "An away rover must show 'BATTERY  --', got '%s'." % label.text
			elif label.get_theme_color("font_color") != ScopeTheme.CARD_INK_MUTED:
				problem = "An away rover must clear the battery colour override."
	root.remove_child(zone)
	zone.free()
	FarmCommands.guest = held_guest
	GameState.player_places = held_places
	GameState.rover_zone = held_zone
	GameState.rover_transforms = held_transforms
	GameState.rover_battery = held_bat
	GameState.rover_fuel = held_fuel
	ZoneDepth.set_local(0, {})  # the zone scenes leave their own map in use
	return problem

extends RefCounted
## Surface rover headlights (slice 293): on at night and in a storm, off in daylight,
## worked out from the clock and weather alone; tunnel lights are unchanged.

const DAWN: float = 4.5
const DUSK: float = 19.5
const SURFACE_SCENE: String = "res://scenes/main_farm.tscn"
const TUNNEL_SCENES: Array[String] = ["res://scenes/ice_caves.tscn", "res://scenes/colony_mine.tscn",
	"res://scenes/basalt_tunnels.tscn", "res://scenes/flooded_aquifer.tscn",
	"res://scenes/olympus_caves.tscn", "res://scenes/valles_marineris.tscn", "res://scenes/polar_caps.tscn"]


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## A stormless day and a stormy day for seed 7, found by search.
func _day(want_storm: bool) -> int:
	for day: int in range(1, 400):
		if Weather.storm_on(7, day) == want_storm and (want_storm or not Weather.storm_on(7, day + 1)):
			return day  # a clear day is followed by another clear day
	return -1


func _lamp(at_hour: float, day: int) -> RoverLights:
	GameState.world_seed = 7
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, at_hour)
	var lights := RoverLights.new()
	lights.surface_mode = true
	_root().add_child(lights)
	return lights


func _free(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _run(body: Callable) -> String:
	var held_days: float = GameClock.elapsed_days
	var held_seed: int = GameState.world_seed
	var out: Variant = body.call()
	GameClock.elapsed_days = held_days
	GameState.world_seed = held_seed
	return out if out is String else "The test stopped early or did not return a String."


func test_rule_noon_off_night_on_storm_on() -> String:
	if RoverLights.surface_wants_lights(12.0, false, DAWN, DUSK):
		return "Lights on at noon."
	if not RoverLights.surface_wants_lights(22.0, false, DAWN, DUSK):
		return "Lights off at 22:00."
	if not RoverLights.surface_wants_lights(2.0, false, DAWN, DUSK):
		return "Lights off at 02:00."
	if not RoverLights.surface_wants_lights(12.0, true, DAWN, DUSK):
		return "Lights off in a daytime storm."
	if RoverLights.surface_wants_lights(7.0, false, DAWN, DUSK):
		return "Lights on at 07:00."
	return ""


func test_live_lights_follow_clock_weather_and_sleep() -> String:
	return _run(func() -> String:
		var clear: int = _day(false)
		var stormy: int = _day(true)
		if clear < 0 or stormy < 0:
			return "No clear/stormy day found for seed 7."
		var lights: RoverLights = _lamp(12.0, clear)
		var problem: String = ""
		if lights.visible:
			problem = "Lights on at noon."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(clear, 22.0)
		lights._process(0.0)
		if problem == "" and not lights.visible:
			problem = "Lights off at 22:00 after the clock passed dusk."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(clear + 1, 12.0)  # slept to the next morning's noon
		lights._process(0.0)
		if problem == "" and lights.visible:
			problem = "Lights still on after dawn."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(stormy, 12.0)
		lights._process(0.0)
		if problem == "" and not lights.visible:
			problem = "Lights off in a daytime storm."
		_free(lights)
		# A save loaded at night: a fresh node simply reads the clock.
		var loaded: RoverLights = _lamp(22.0, clear)
		if problem == "" and not loaded.visible:
			problem = "Lights off after loading a save at 22:00."
		var spots: int = 0
		for child: Node in loaded.get_children():
			if child is SpotLight3D:
				spots += 1
				if (child as SpotLight3D).shadow_enabled:
					problem = "Surface beam casts shadows."
		if spots != 2:
			problem = "Expected two beams, got %d." % spots
		var glows: int = 0
		for child: Node in loaded.get_children():
			if child is OmniLight3D:
				glows += 1
				if (child as OmniLight3D).shadow_enabled:
					problem = "Surface glow casts shadows."
				var om := child as OmniLight3D
				if not is_equal_approx(om.light_energy, RoverLights.GLOW_ENERGY) or not is_equal_approx(om.omni_range, RoverLights.GLOW_RANGE_M):
					problem = "Surface glow values changed."
		if glows != 1:
			problem = "Expected one glow, got %d." % glows
		_free(loaded)
		return problem)


func test_farm_scene_rover_and_remote_peer_follow_the_same_rule() -> String:
	return _run(func() -> String:
		var clear: int = _day(false)
		GameState.world_seed = 7
		GameClock.elapsed_days = GameClock.elapsed_at_hour(clear, 22.0)
		var scene: Node = (load(SURFACE_SCENE) as PackedScene).instantiate()
		_root().add_child(scene)
		var rover: RoverController = scene.get_node("WorldView/WorldViewport/World/Rover") as RoverController
		var own: RoverLights = rover.get_node_or_null("Headlights") as RoverLights
		var problem: String = ""
		if own == null or not own.surface_mode:
			problem = "Farm rover has no surface Headlights."
		else:
			var peer: RoverController = RoverController.spawn_peer_from(rover, "rover_peer")
			rover.get_parent().add_child(peer)
			var lamps: RoverLights = peer.get_node_or_null("Headlights") as RoverLights
			if lamps == null or lamps == own:
				problem = "Peer rover has no lights of its own."
			elif lamps.model_slot != peer.get_node("VisualRoot"):
				problem = "Peer lights point at the template's model slot."
			else:
				own._process(0.0)
				lamps._process(0.0)
				if not own.visible or not lamps.visible:
					problem = "Lights not on at 22:00 (own %s, peer %s)." % [own.visible, lamps.visible]
				GameClock.elapsed_days = GameClock.elapsed_at_hour(clear, 12.0)
				own._process(0.0)
				lamps._process(0.0)
				if own.visible or lamps.visible:
					problem = "Lights still on at noon."
		_free(scene)
		return problem)


func test_tunnel_scenes_keep_their_lights_as_before() -> String:
	for path: String in TUNNEL_SCENES:
		var text: String = FileAccess.get_file_as_string(path)
		if text.contains("surface_mode"):
			return "%s turns on surface mode." % path
	var held: bool = GameState.rover_lights
	var problem: String = ""
	for switch_on: bool in [true, false]:
		GameState.rover_lights = switch_on
		var slot := ModelSlot.new()
		var lights := RoverLights.new()
		lights.model_slot = slot
		_root().add_child(slot)
		_root().add_child(lights)
		lights._refresh()
		var beams: int = 0
		for child: Node in lights.get_children():
			if child is SpotLight3D:
				beams += 1
				var beam := child as SpotLight3D
				var same: bool = is_equal_approx(beam.light_energy, RoverLights.ENERGY) and is_equal_approx(beam.spot_range, RoverLights.RANGE_M)
				same = same and is_equal_approx(beam.spot_angle, RoverLights.ANGLE_DEG) and beam.light_color == RoverLights.COLOR
				if not same:
					problem = "Tunnel beam setup changed."
		if beams != 2:
			problem = "Tunnel lights have %d beams." % beams
		for child: Node in lights.get_children():
			if child is OmniLight3D:
				problem = "Tunnel lights grew a glow."
		if lights.visible != switch_on:
			problem = "Tunnel lights ignore the switch (switch %s, visible %s)." % [switch_on, lights.visible]
		lights.depth_dim_multiplier = 0.5
		for child: Node in lights.get_children():
			if child is SpotLight3D and not is_equal_approx((child as SpotLight3D).light_energy, RoverLights.ENERGY * 0.5):
				problem = "Tunnel depth dimming changed."
		_free(lights)
		_free(slot)
	GameState.rover_lights = held
	return problem

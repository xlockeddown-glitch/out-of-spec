extends RefCounted

const FarmTest: GDScript = preload("res://tests/test_farm_sounds.gd")


func test_surface_under_the_wheels_and_not_the_next_cell() -> String:
	var suite: FarmTest = FarmTest.new()
	return await suite._on_farm(func(_farm: Node, sound: FarmSounds) -> String:
		var own: RoverController = sound.rover
		var cell := Vector3i(1, 0, 2)
		GameState.plantings[cell] = {}
		own.global_position = own.soil_grid.to_global(own.soil_grid.map_to_local(cell))
		own._speed_mps = 5.0
		suite._step(sound, 0.5)
		GameState.plantings.erase(cell)
		if sound._roll.stream != GroundSounds.ROLLS[&"soil"]:
			return "The tyres missed the planted cell."
		var bare: Vector3 = own.global_position
		var ford := Vector3(-56.5, 0, -9)
		for i: int in 6:
			own.global_position = ford if i % 2 == 0 else bare
			sound._process(0.23)
			if sound._surface != &"soil":
				return "The tyres fluttered at the border."
		sound._process(0.23)
		if sound._roll.playing:
			return "The old surface did not fade away."
		suite._step(sound, 0.3)
		return "" if sound._roll.playing and sound._surface == &"dust" else "No dust after the crossing.")


func test_visible_ground_and_zones() -> String:
	for pair: Array in [[Vector3(6, 0, 32), &"metal"], [Vector3(-22, 0, -2.5), &"road"],
			[Vector3(-56.5, 0, -9), &"wet"], [Vector3(41, 0, -32), &"stone"], [Vector3(12, 0, -108), &"ice"]]:
		var got: StringName = GroundSounds.surface(pair[0], null, "")
		if got != pair[1]:
			return "%s gave %s instead of %s" % [pair[0], got, pair[1]]
	var was: String = ZoneDepth.local_zone
	var suite: FarmTest = FarmTest.new()
	var result: String = await suite._on_farm(func(_farm: Node, sound: FarmSounds) -> String:
		sound.below = true
		sound.rover.global_position = Vector3(-56.5, 0, -9)
		sound.rover._speed_mps = 6.0
		for zone: String in PlaceSounds.ZONE_AIRS:
			ZoneDepth.local_zone = zone
			suite._step(sound, 1.0)
			var want: StringName = &"ice" if zone in [IceDepth.ZONE, PolarDepth.ZONE] else (&"dust" if zone == VallesDepth.ZONE else &"stone")
			if sound._surface != want or sound._river.playing:
				return "Farm ground leaked into " + zone
		return "")
	ZoneDepth.local_zone = was
	return result


func test_shallow_pool_follows_visible_water() -> String:
	var zone: String = ZoneDepth.local_zone
	var layout: Dictionary = ZoneDepth.local_layout
	var pool: Dictionary = {"rect": Rect2i(11, 10, 2, 2), "depth_m": PitWater.WADE_MIN_M, "drained": false}
	ZoneDepth.local_zone = AquiferDepth.ZONE
	ZoneDepth.local_layout = {"pools": [pool]}
	var wet: StringName = GroundSounds.surface(Vector3.ZERO, null, AquiferDepth.ZONE)
	pool.drained = true
	var dry: StringName = GroundSounds.surface(Vector3.ZERO, null, AquiferDepth.ZONE)
	ZoneDepth.local_zone = zone
	ZoneDepth.local_layout = layout
	return "" if wet == &"wet" and dry == &"stone" else "Draining the pool missed the tyres."


func test_two_drivers_share_one_pair_of_loops_and_each_power_unit_has_a_voice() -> String:
	var suite: FarmTest = FarmTest.new()
	return await suite._on_farm(func(_farm: Node, sound: FarmSounds) -> String:
		var own: RoverController = sound.rover
		var friend: RoverController = RoverController.spawn_peer_from(own, "rover_2")
		own.get_parent().add_child(friend)
		friend.global_position = own.global_position + Vector3.RIGHT * 3.0
		friend.visible = true
		friend._speed_mps = 7.0
		own._speed_mps = 5.0
		var voices: Array[AudioStream] = []
		for power: StringName in FarmSounds.MOTORS:
			own._look_parts[Loadout.POWER] = power
			suite._step(sound, 0.5)
			if sound._motor.stream in voices or not sound._roll.playing or sound._rolling != own:
				return "Wrong motor for " + power
			voices.append(sound._motor.stream)
		var flat: float = sound._motor.pitch_scale
		own.position.y += 0.4
		sound._process(0.23)
		if sound._motor.pitch_scale >= flat or voices.size() != 4:
			return "Missing load or voice."
		own._speed_mps = 0.0
		suite._step(sound, 0.5)
		if sound._rolling != friend or sound._motor_share <= 0.0 or sound._motor_share > FarmSounds.OTHERS_SHARE:
			return "The other motor did not take over quietly."
		friend._speed_mps = 0.0
		suite._step(sound, 0.6)
		return "" if suite._heard == [&"start", &"stop"] and not sound._roll.playing and not sound._motor.playing else str(suite._heard))


func test_a_rover_that_replaces_another_is_heard_without_a_new_start() -> String:
	var suite: FarmTest = FarmTest.new()
	return await suite._on_farm(func(_farm: Node, sound: FarmSounds) -> String:
		var own: RoverController = sound.rover
		var first: RoverController = _friend(own, "rover_2")
		suite._step(sound, 1.0)
		if sound._rolling != first or suite._heard != [&"start"]:
			return "The friend's motor was not heard: %s" % [suite._heard]
		var count: int = own.get_tree().get_node_count_in_group(GameState.LIVE_ROVER_GROUP)
		first.free()
		var second: RoverController = _friend(own, "rover_3")
		if own.get_tree().get_node_count_in_group(GameState.LIVE_ROVER_GROUP) != count:
			return "This check needs as many rovers as before."
		suite._step(sound, 1.0)
		if sound._rolling != second or not sound._motor.playing:
			return "The rover that came instead is silent."
		second._speed_mps = 0.0
		suite._step(sound, 1.0)
		return "" if suite._heard == [&"start", &"stop"] else "Heard %s" % [suite._heard])


func _friend(own: RoverController, id: String) -> RoverController:
	var friend: RoverController = RoverController.spawn_peer_from(own, id)
	own.get_parent().add_child(friend)
	friend.global_position = own.global_position + Vector3.RIGHT * 3.0
	friend.visible = true
	friend._speed_mps = 7.0
	return friend


func test_a_motor_changes_in_a_fade_and_unknown_parts_get_the_plain_one() -> String:
	var suite: FarmTest = FarmTest.new()
	return await suite._on_farm(func(_farm: Node, sound: FarmSounds) -> String:
		var own: RoverController = sound.rover
		own._look_parts = {Loadout.POWER: &"silk_coil_harmonic_cell", Loadout.CHASSIS: &"standard_utility_cab"}
		own._speed_mps = 6.0
		suite._step(sound, 1.0)
		var silk: AudioStream = FarmSounds.MOTORS[&"silk_coil_harmonic_cell"]
		var full: float = sound._motor.volume_linear
		for parts: Dictionary in [{Loadout.POWER: &"from_a_later_build", Loadout.CHASSIS: &"also_later"}, {}]:
			own._look_parts = parts
			sound._check_s = 0.0
			sound._process(0.05)
			if parts and (sound._motor.stream != silk or sound._motor.volume_linear >= full):
				return "The motor was cut, not faded."
			suite._step(sound, 1.0)
			if sound._motor.stream != FarmSounds.MOTOR or not sound._motor.playing or sound._effort != 1.0:
				return "Unknown parts %s gave %s at %s" % [parts, sound._motor.stream, sound._effort]
		return "")


func test_boots_never_cut_off_another_sound_and_stay_under_the_tyres() -> String:
	var suite: FarmTest = FarmTest.new()
	var problem: String = await suite._on_farm(func(_farm: Node, sound: FarmSounds) -> String:
		if sound._boots_voice != null:
			return "A voice for boots before the first step."
		var phone: AudioStreamPlayer = sound._voices[sound._voice]
		sound.ask(&"phone")
		sound._process(0.01)
		var next: int = sound._voice
		for i: int in 2 * SceneSounds.VOICES:
			sound._boot(sound._ground.take(&"road"))
		if sound._voice != next or phone.stream != FarmSounds.SOUNDS[&"phone"][0] or not phone.playing:
			return "Boots took a voice from the phone."
		return "" if is_equal_approx(sound._boots_voice.volume_db, SceneSounds.STEP_DB) else "Boots at %s dB" % sound._boots_voice.volume_db)
	if problem != "":
		return problem
	var music: GDScript = load("res://tests/test_quiet_music.gd")
	var quietest: float = INF
	for kind: StringName in GroundSounds.ROLLS:
		quietest = minf(quietest, music.new()._rms_db(GroundSounds.ROLLS[kind].resource_path) + FarmSounds.ROLL_DB)
	for kind: StringName in GroundSounds.ROLLS:
		for i: int in 3:
			var boot: float = music.new()._rms_db("res://assets/sounds/boot_%s%d.wav" % [kind, i]) + SceneSounds.STEP_DB
			if boot >= quietest:
				return "Boot %s%d comes out at %.1f dB, the quietest tyres at %.1f dB." % [kind, i, boot, quietest]
	return ""


func test_tilled_ground_the_bridge_and_the_sump() -> String:
	var suite: FarmTest = FarmTest.new()
	var kept: Array = [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	var problem: String = await suite._on_farm(func(_farm: Node, sound: FarmSounds) -> String:
		var grid: FarmGrid = sound.rover.soil_grid
		var cell := Vector3i(1, 0, 2)
		var at: Vector3 = grid.to_global(grid.map_to_local(cell))
		GameState.tilled_cells.erase(cell)
		var bare: StringName = GroundSounds.surface(at, grid, "")
		GameState.tilled_cells[cell] = true
		var tilled: StringName = GroundSounds.surface(at, grid, "")
		GameState.tilled_cells.erase(cell)
		var bridge: Vector2 = WestRiver.bridge_at()
		var deck: StringName = GroundSounds.surface(Vector3(bridge.x, 0, bridge.y), grid, "")
		return "" if bare == &"dust" and tilled == &"soil" and deck == &"road" else "Bare %s, tilled %s, bridge %s" % [bare, tilled, deck])
	if problem != "":
		return problem
	# The sump is in the hub (depth 0) only; the depths below are dry.
	var found: Dictionary[StringName, bool] = {}
	for depth: int in range(0, 7):
		ZoneDepth.follow(depth, GameState.world_seed, 1)
		for x: int in range(-30, 31):
			for z: int in range(-30, 31):
				var at := Vector2(x, z)
				var kind: StringName = GroundSounds.surface(Vector3(x, 0, z), null, ZoneDepth.ZONE)
				if (kind == &"wet") != (TunnelRock.drawn_ground_m(at) < TunnelRock.WATER_M):
					problem = "The tunnel's floor at %s sounds like %s." % [at, kind]
				found[kind] = true
				if depth == 0 and kind == &"wet":
					found[&"hub_wet"] = true
				elif depth > 0 and kind != &"stone":
					problem = "Depth %d is dry, but %s sounds like %s." % [depth, at, kind]
	ZoneDepth.set_local(kept[0], kept[1], kept[2])
	return problem if problem != "" or found.has(&"hub_wet") and found.has(&"stone") else "The tunnels only sound like %s." % [found.keys()]


func test_the_farms_walker_steps_only_on_the_ground() -> String:
	var suite: FarmTest = FarmTest.new()
	return await suite._on_farm(func(_farm: Node, sound: FarmSounds) -> String:
		var camera := sound.get_viewport().get_camera_3d() as IsoCamera
		var walker := Walker.new()
		sound.get_parent().add_child(walker)
		camera.target = walker
		walker.global_position = sound.rover.global_position + Vector3(3, 6, 0)
		var heard: Array[int] = []
		for grounded: bool in [false, true]:
			for i: int in (300 if grounded else 0):
				walker.velocity = Vector3.DOWN * 8.0
				walker.move_and_slide()
				if walker.is_on_floor():
					break
			if walker.is_on_floor() != grounded:
				camera.target = sound.rover
				walker.free()
				return "The walker should %s the ground here." % ("reach" if grounded else "be above")
			suite._heard.clear()
			_stride(walker.model, sound)
			heard.append(suite._heard.count(&"step"))
		camera.target = sound.rover
		walker.free()
		return "" if heard == [0, 1] else "Steps in the air and on the ground: %s" % [heard])


## One swing of the walk that ends with the foot down.
func _stride(model: WalkerModel, sound: SceneSounds) -> void:
	model.speed_mps = 3.0
	for phase: float in [0.0, PI]:
		model._motion._phase = phase
		sound._process(0.1)


func test_boot_takes_and_no_step_when_still_riding_or_airborne() -> String:
	var boots := GroundSounds.new()
	for kind: StringName in GroundSounds.ROLLS:
		var last: AudioStream
		for i: int in 7:
			var next: AudioStream = boots.take(kind)
			if next == last or not next.resource_path.contains("boot_" + kind):
				return "Repeated or wrong boot on " + kind
			last = next
	var model := WalkerModel.new()
	model.speed_mps = 3.0
	boots.landed(model, true)
	model._motion._phase = PI
	var heard: bool = boots.landed(model, true)
	var silent: bool = not boots.landed(null, false) and not boots.landed(model, false)
	model.speed_mps = 0.0
	silent = silent and not boots.landed(model, true)
	model.free()
	return "" if heard and silent else "A footfall missed its contact."


func test_a_seat_silences_the_walk_even_before_the_camera_moves() -> String:
	var suite: FarmTest = FarmTest.new()
	return await suite._on_farm(func(_farm: Node, sound: FarmSounds) -> String:
		var camera := sound.get_viewport().get_camera_3d() as IsoCamera
		var walker := TunnelWalker.new()
		sound.get_parent().add_child(walker)
		camera.target = walker
		walker.model.speed_mps = 3.0
		for ride: bool in [false, true]:
			if ride:
				CoopWalkers.riding[GameState.local_player_id] = sound.rover.rover_id
			for phase: float in [0.0, PI]:
				walker.model._motion._phase = phase
				sound._process(0.1)
		CoopWalkers.riding.erase(GameState.local_player_id)
		camera.target = sound.rover
		walker.free()
		return "" if suite._heard == [&"step"] and sound._boots_voice.playing else "Walking then riding gave %s" % [suite._heard])

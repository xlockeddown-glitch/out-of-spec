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
		var start: int = Time.get_ticks_usec()
		for frame: int in 1200:
			sound._step_loops(1.0 / 60.0)
		print("Two vehicles, FarmSounds loops, mean microseconds per frame ", (Time.get_ticks_usec() - start) / 1200.0)
		var flat: float = sound._motor.pitch_scale
		own.position.y += 0.4
		sound._process(0.23)
		if sound._motor.pitch_scale >= flat or voices.size() != 4 or sound._fleet.size() != 2:
			return "Missing load or voice."
		own._speed_mps = 0.0
		suite._step(sound, 0.5)
		if sound._rolling != friend or sound._motor_share > FarmSounds.OTHERS_SHARE:
			return "The other motor did not take over quietly."
		friend._speed_mps = 0.0
		suite._step(sound, 0.6)
		return "" if suite._heard == [&"start", &"stop"] and not sound._roll.playing and not sound._motor.playing else str(suite._heard))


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
		return "" if suite._heard == [&"step"] else "Walking then riding gave %s" % [suite._heard])

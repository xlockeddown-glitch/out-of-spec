extends RefCounted
## The farm's shadows hold still between small steps of the sun, and their map is fitted to the view.

## A walk through the day finer than a frame (a frame is about 1/1800 h).
const WALK_HOURS: float = 0.0005
## Uneven speed within a stretch may make one step a little longer than the rest.
const LONGEST_STEP_M: float = DayNight.SHADOW_STEP_M * 1.5


func _with_sun(check: Callable) -> String:
	var before: float = GameClock.elapsed_days
	var sun := DayNight.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(sun)
	sun.set_process(false)
	var problem: String = check.call(sun)
	sun.free()
	GameClock.elapsed_days = before
	return problem


## The sun's direction once the clock says `hour` of day 3.
func _at(sun: DayNight, hour: float) -> Vector3:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, hour)
	sun._process(0.016)
	return sun.rotation_degrees


func test_the_sun_holds_still_between_steps() -> String:
	return _with_sun(func(sun: DayNight) -> String:
		for start: float in [5.5, 9.88, 12.1, 18.4, 22.0, 2.0]:
			var frames: int = 600
			var moves: int = 0
			var was: Vector3 = _at(sun, start)
			for i: int in range(1, frames + 1):
				var now: Vector3 = _at(sun, start + i / 1800.0)
				moves += int(not now.is_equal_approx(was))
				was = now
			if moves == 0 or moves > frames / 6:
				return "From %.2f h the sun moved in %d of %d frames" % [start, moves, frames]
		return "")


func test_the_same_time_gives_the_same_sun_from_anywhere() -> String:
	return _with_sun(func(sun: DayNight) -> String:
		for hour: float in [0.0, 4.5, 6.0, 9.883, 13.37, 19.4, 19.6, 23.99]:
			var first: Vector3 = Vector3.INF
			for earlier: float in [hour, hour - 0.01, hour + 0.01, 3.0, 12.0, 21.0]:
				_at(sun, fposmod(earlier, GameClock.HOURS_PER_DAY))
				var now: Vector3 = _at(sun, hour)
				if first == Vector3.INF:
					first = now
				if now != first:
					return "At %.2f h the sun is at %s, but %s after %.2f h" % [hour, first, now, earlier]
		return "")


func test_each_step_starts_at_the_same_time_every_day() -> String:
	return _with_sun(func(sun: DayNight) -> String:
		for i: int in 96:
			var hour: float = i * DayNight.STRETCH_HOURS
			var first: Vector3 = _at(sun, hour)
			for day: int in [1, 2, 7, 40, 333]:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)
				sun._process(0.016)
				if not sun.rotation_degrees.is_equal_approx(first):
					return "At %.2f h the sun is elsewhere on day %d" % [hour, day]
		return "")


func test_the_held_sun_stays_within_a_step_of_the_true_one() -> String:
	return _with_sun(func(sun: DayNight) -> String:
		var hour: float = 0.0
		var was: Vector2 = DayNight.shadow_tip(sun.sun_degrees(sun.held_hour(0.0)))
		while hour < GameClock.HOURS_PER_DAY:
			var held: float = sun.held_hour(hour)
			var tip: Vector2 = DayNight.shadow_tip(sun.sun_degrees(held))
			var off: float = tip.distance_to(DayNight.shadow_tip(sun.sun_degrees(hour)))
			if held > hour + 0.0001 or off > LONGEST_STEP_M:
				return "At %.3f h the shadow is %.3f m off its true place" % [hour, off]
			if tip.distance_to(was) > LONGEST_STEP_M:
				return "At %.3f h the shadow jumps %.3f m" % [hour, tip.distance_to(was)]
			was = tip
			hour += WALK_HOURS
		return "")


## An orthographic camera's shadow map covers all it can see, whatever the light's own distance
## says: the camera's far edge is what makes the map fine.
func test_the_farm_shadow_map_fits_the_view() -> String:
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var sun := farm.get_node("WorldView/WorldViewport/World/Sun") as DirectionalLight3D
	var camera := farm.get_node("WorldView/WorldViewport/World/IsoCamera") as IsoCamera
	var problem: String = ""
	if not sun.shadow_enabled or sun.directional_shadow_mode != DirectionalLight3D.SHADOW_ORTHOGONAL:
		problem = "The farm's sun does not draw one shadow map"
	elif camera.far > 120.0 or camera.far < camera.distance_m * 2.5 or sun.directional_shadow_max_distance < camera.far:
		problem = "The farm's view reaches %.0f m and its shadows %.0f m" % [camera.far, sun.directional_shadow_max_distance]
	elif sun.shadow_blur > 0.31:
		problem = "The farm's shadow blur is %.2f" % sun.shadow_blur
	farm.free()
	return problem


## The look runs when a camera wakes up. It sharpens a very soft shadow, but keeps an even sharper one as set.
func test_the_look_keeps_a_sharper_shadow() -> String:
	for blur: Array in [[0.3, 0.3], [1.0, CuteLook.SHADOW_BLUR]]:
		var stage := Node3D.new()
		var sun := DirectionalLight3D.new()
		var camera := Camera3D.new()
		stage.add_child(sun)
		stage.add_child(camera)
		sun.shadow_blur = blur[0]
		(Engine.get_main_loop() as SceneTree).root.add_child(stage)
		CuteLook.install(camera)
		var got: float = sun.shadow_blur
		stage.free()
		if not is_equal_approx(got, blur[1]):
			return "A shadow blur of %.2f became %.2f, not %.2f" % [blur[0], got, blur[1]]
	return ""

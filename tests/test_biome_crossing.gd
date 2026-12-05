extends RefCounted
## Crossing announcements on a straight test boundary and on the surface map.


func _boundary() -> BiomeCrossing:
	return BiomeCrossing.new(func(at: Vector2) -> StringName:
		if at.x > 10.0:
			return &"unknown"
		return &"frost_flats" if at.x >= 0.0 else BiomeData.FARM)


func _drive(crossing: BiomeCrossing, from: Vector2, to: Vector2) -> Array[String]:
	var lines: Array[String] = []
	var steps: int = maxi(1, ceili(from.distance_to(to)))
	for i: int in range(steps + 1):
		var line: String = crossing.sample(from.lerp(to, float(i) / steps))
		if not line.is_empty():
			lines.append(line)
	return lines


func test_first_sample_and_first_sample_after_reset_are_silent() -> String:
	var crossing: BiomeCrossing = _boundary()
	if not crossing.sample(Vector2(-1, 0)).is_empty():
		return "The first sample posted"
	crossing.reset()
	if not crossing.sample(Vector2(1, 0)).is_empty():
		return "The first sample after reset posted"
	return ""


func test_crossing_holds_before_posting_the_name() -> String:
	var crossing: BiomeCrossing = _boundary()
	var early: Array[String] = _drive(crossing, Vector2(-1, 0), Vector2(2, 0))
	if not early.is_empty():
		return "Posted before holding the new biome: %s" % [early]
	var line: String = crossing.sample(Vector2(3, 0))
	return "" if line == "Entering Frost Flats." else "Expected Frost Flats, got '%s'" % line


func test_boundary_jitter_posts_only_once() -> String:
	var crossing: BiomeCrossing = _boundary()
	var lines: Array[String] = _drive(crossing, Vector2(-1, 0), Vector2(3, 0))
	for x: float in [2.0, 1.0, -0.1, 0.1, -0.2, 0.2, -0.1, 0.1]:
		var line: String = crossing.sample(Vector2(x, 0))
		if not line.is_empty():
			lines.append(line)
	return "" if lines == ["Entering Frost Flats."] else "Jitter produced %s" % [lines]


func test_teleport_reseeds_silently() -> String:
	var crossing: BiomeCrossing = _boundary()
	crossing.sample(Vector2(-5, 0))
	var lines: Array[String] = _drive(crossing, Vector2(1, 0), Vector2(7, 0))
	return "" if lines.is_empty() else "Teleport produced %s" % [lines]


func test_returning_to_the_farm_posts_its_name() -> String:
	var crossing: BiomeCrossing = _boundary()
	var lines: Array[String] = _drive(crossing, Vector2(1, 0), Vector2(-5, 0))
	var expected: String = "Entering %s." % BiomeData.display_name(BiomeData.FARM)
	return "" if lines == [expected] else "Expected '%s', got %s" % [expected, lines]


func test_same_biome_does_not_repeat_after_silent_relocation() -> String:
	var crossing: BiomeCrossing = _boundary()
	var lines: Array[String] = _drive(crossing, Vector2(-1, 0), Vector2(4, 0))
	lines.append_array(_drive(crossing, Vector2(-2, 0), Vector2(4, 0)))
	return "" if lines == ["Entering Frost Flats."] else "Expected one crossing line, got %s" % [lines]


func test_unnamed_biome_is_silent() -> String:
	var lines: Array[String] = _drive(_boundary(), Vector2(9, 0), Vector2(15, 0))
	return "" if lines.is_empty() else "Unnamed biome produced %s" % [lines]


func test_parked_rover_does_not_post() -> String:
	var crossing: BiomeCrossing = _boundary()
	crossing.sample(Vector2(-1, 0))
	for x: int in range(5):
		if not crossing.sample(Vector2(x, 0), false).is_empty():
			return "A parked rover posted"
	return ""


func test_real_crossing_from_farm_to_lab_quarter() -> String:
	var lines: Array[String] = _drive(BiomeCrossing.new(), BiomeData.centre(BiomeData.FARM),
		BiomeData.centre(&"lab_quarter"))
	return "" if lines == ["Entering Lab Quarter."] else "The drive to the Lab Quarter produced %s" % [lines]

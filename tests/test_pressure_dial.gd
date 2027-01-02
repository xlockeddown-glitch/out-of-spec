extends RefCounted
## The reusable pressure dial face (slice 384): the angle mapping, the band and the marker.


func test_the_angle_runs_270_degrees_clockwise_from_the_lower_left() -> String:
	var full: float = GaugeRules.FULL_SCALE_KPA
	var cases: Array = [[0.0, 135.0], [full * 0.5, 270.0], [full, 405.0], [-40.0, 135.0], [full + 90.0, 405.0]]
	for pair: Array in cases:
		var got: float = rad_to_deg(PressureDial.angle_for(pair[0]))
		if absf(got - float(pair[1])) > 1e-3:
			return "%s kPa should sit at %s deg, got %s." % [pair[0], pair[1], got]
	var last: float = -INF
	for kpa: int in range(0, int(full) + 1, 5):
		var angle: float = PressureDial.angle_for(kpa)
		if angle <= last:
			return "The needle should turn one way as the pressure climbs (at %d kPa)." % kpa
		last = angle
	var sweep: float = PressureDial.angle_for(full) - PressureDial.angle_for(0.0)
	if absf(rad_to_deg(sweep) - PressureDial.SWEEP_DEG) > 1e-3:
		return "The sweep should be %s deg." % PressureDial.SWEEP_DEG
	return ""


## Slice 1263: on a small face the numbers ran into each other.
func test_a_small_face_shows_every_other_number() -> String:
	var dial := PressureDial.new()
	dial.full_scale = 600.0
	dial.major = 100.0
	var small: int = dial.numbers_every(36.0, 14)
	var large: int = dial.numbers_every(150.0, 16)
	dial.free()
	return "" if small == 2 and large == 1 else "A small face should skip every other number and a large one none, got %d and %d." % [small, large]


func test_set_reading_keeps_the_band_and_the_marker() -> String:
	var dial := PressureDial.new()
	var problem: String = ""
	if dial.marker >= 0.0:
		problem = "A new dial should show no reference marker."
	dial.set_reading(122.0, 110.0, 130.0)
	if problem == "" and (dial.value != 122.0 or dial.lo != 110.0 or dial.hi != 130.0 or dial.marker >= 0.0):
		problem = "set_reading should keep the value and band, with no marker by default."
	dial.set_reading(98.0, 110.0, 130.0, 117.5)
	if problem == "" and (dial.value != 98.0 or dial.marker != 117.5):
		problem = "set_reading should keep the reference marker."
	dial.set_reading(98.0, 110.0, 130.0, -1.0)
	if problem == "" and dial.marker >= 0.0:
		problem = "A marker below zero hides it."
	dial.free()
	return problem


func test_the_band_sits_between_its_ends_on_the_face() -> String:
	var lo: float = PressureDial.angle_for(110.0)
	var hi: float = PressureDial.angle_for(130.0)
	var mid: float = PressureDial.angle_for(120.0)
	if not (lo < mid and mid < hi):
		return "The painted band's middle should lie between its ends."
	if absf(rad_to_deg(hi - lo) - 20.0 / GaugeRules.FULL_SCALE_KPA * PressureDial.SWEEP_DEG) > 1e-3:
		return "A 20 kPa band should take its share of the sweep."
	return ""


func test_it_draws_headless_without_the_well() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var dial := PressureDial.new()
	dial.size = Vector2(300, 300)
	tree.root.add_child(dial)
	dial.set_reading(140.0, 110.0, 130.0, 121.0)
	await tree.process_frame
	await tree.process_frame
	dial.set_reading(0.0, 0.0, 0.0)  # no band, no marker
	await tree.process_frame
	dial.size = Vector2(10, 10)  # too small to draw: it just skips
	await tree.process_frame
	dial.free()
	var source: String = FileAccess.get_file_as_string("res://scripts/ui/pressure_dial.gd")
	if source.contains("WellRig") or source.contains("well_state"):
		return "The dial should not know about the well (slice 389 reuses it)."
	return ""

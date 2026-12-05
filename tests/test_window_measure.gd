extends RefCounted
## Unit tests for WindowMeasure and loading tools/measure_windowed.gd.


func test_summary_empty_and_single() -> String:
	var empty: Dictionary = WindowMeasure.summary(PackedInt64Array())
	for key: String in ["median_ms", "p95_ms", "mean_ms", "max_ms"]:
		if float(empty[key]) != 0.0:
			return "empty summary %s was %s, expected 0.0" % [key, str(empty[key])]
	var single: Dictionary = WindowMeasure.summary(PackedInt64Array([5000]))
	if not is_equal_approx(float(single["median_ms"]), 5.0):
		return "single median_ms was %s, expected 5.0" % str(single["median_ms"])
	if not is_equal_approx(float(single["p95_ms"]), 5.0):
		return "single p95_ms was %s, expected 5.0" % str(single["p95_ms"])
	if not is_equal_approx(float(single["mean_ms"]), 5.0):
		return "single mean_ms was %s, expected 5.0" % str(single["mean_ms"])
	if not is_equal_approx(float(single["max_ms"]), 5.0):
		return "single max_ms was %s, expected 5.0" % str(single["max_ms"])
	return ""


func test_summary_odd_even_and_p95() -> String:
	var odd: Dictionary = WindowMeasure.summary(PackedInt64Array([3000, 1000, 2000]))
	if not is_equal_approx(float(odd["median_ms"]), 2.0):
		return "odd median_ms was %s, expected 2.0" % str(odd["median_ms"])
	if not is_equal_approx(float(odd["mean_ms"]), 2.0):
		return "odd mean_ms was %s, expected 2.0" % str(odd["mean_ms"])
	if not is_equal_approx(float(odd["max_ms"]), 3.0):
		return "odd max_ms was %s, expected 3.0" % str(odd["max_ms"])

	var even: Dictionary = WindowMeasure.summary(PackedInt64Array([4000, 1000, 3000, 2000]))
	if not is_equal_approx(float(even["median_ms"]), 2.5):
		return "even median_ms was %s, expected 2.5" % str(even["median_ms"])
	if not is_equal_approx(float(even["mean_ms"]), 2.5):
		return "even mean_ms was %s, expected 2.5" % str(even["mean_ms"])
	if not is_equal_approx(float(even["max_ms"]), 4.0):
		return "even max_ms was %s, expected 4.0" % str(even["max_ms"])

	var twenty := PackedInt64Array()
	for i: int in range(20, 0, -1):
		twenty.append(i * 1000)
	var p95_res: Dictionary = WindowMeasure.summary(twenty)
	if not is_equal_approx(float(p95_res["p95_ms"]), 19.0):
		return "20-element p95_ms was %s, expected 19.0" % str(p95_res["p95_ms"])
	if not is_equal_approx(float(p95_res["median_ms"]), 10.5):
		return "20-element median_ms was %s, expected 10.5" % str(p95_res["median_ms"])
	return ""


func test_count_stats() -> String:
	var empty: Dictionary = WindowMeasure.count_stats(PackedInt32Array())
	if float(empty["median"]) != 0.0 or int(empty["min"]) != 0 or int(empty["max"]) != 0:
		return "empty count_stats was %s" % str(empty)
	var odd: Dictionary = WindowMeasure.count_stats(PackedInt32Array([30, 10, 20]))
	if not is_equal_approx(float(odd["median"]), 20.0) or int(odd["min"]) != 10 or int(odd["max"]) != 30:
		return "odd count_stats was %s" % str(odd)
	var even: Dictionary = WindowMeasure.count_stats(PackedInt32Array([40, 10, 20, 30]))
	if not is_equal_approx(float(even["median"]), 25.0) or int(even["min"]) != 10 or int(even["max"]) != 40:
		return "even count_stats was %s" % str(even)
	return ""


func test_format_row_exact() -> String:
	var stats: Dictionary = {
		"median_ms": 4.25,
		"p95_ms": 6.5,
		"mean_ms": 4.4,
		"max_ms": 8.0,
		"draw_calls": 120,
		"world_draw_calls": 95,
		"objects": 310,
		"primitives": 45000,
	}
	var got_on: String = WindowMeasure.format_row("Farm", true, stats)
	var expected_on: String = "SPOT Farm           [ON ]  ms: med   4.25 p95   6.50 mean   4.40 max   8.00  |  draw: tot  120 world   95 obj   310 prim   45000"
	if got_on != expected_on:
		return "format_row ON mismatch:\n  got:      '%s'\n  expected: '%s'" % [got_on, expected_on]
	var got_off: String = WindowMeasure.format_row("Badlands", false, stats)
	var expected_off: String = "SPOT Badlands       [OFF]  ms: med   4.25 p95   6.50 mean   4.40 max   8.00  |  draw: tot  120 world   95 obj   310 prim   45000"
	if got_off != expected_off:
		return "format_row OFF mismatch:\n  got:      '%s'\n  expected: '%s'" % [got_off, expected_off]
	return ""


func test_spots_unique_and_inside_land() -> String:
	if WindowMeasure.SPOTS.size() != 6:
		return "expected 6 spots, got %d" % WindowMeasure.SPOTS.size()
	var seen: Dictionary = {}
	for spot: Dictionary in WindowMeasure.SPOTS:
		var spot_name: String = String(spot["name"])
		if seen.has(spot_name):
			return "duplicate spot name: %s" % spot_name
		seen[spot_name] = true
		var at: Vector2 = spot["at"]
		if absf(at.x) > Terrain.HALF_M or absf(at.y) > Terrain.HALF_M:
			return "spot %s at %s is outside Terrain.HALF_M (%d)" % [spot_name, str(at), Terrain.HALF_M]
		var biome_id: StringName = spot["id"]
		if at != BiomeData.centre(biome_id):
			return "spot %s at %s does not match BiomeData.centre(%s) = %s" % [
				spot_name, str(at), String(biome_id), str(BiomeData.centre(biome_id))]
	return ""


func test_set_scatter_visible_toggles_and_noop() -> String:
	var root := Node3D.new()
	# No-op when absent or null.
	WindowMeasure.set_scatter_visible(null, false)
	WindowMeasure.set_scatter_visible(root, false)

	var scatter := Node3D.new()
	scatter.name = "SurfaceScatter"
	root.add_child(scatter)
	if not scatter.visible:
		root.free()
		return "new Node3D should start visible"
	WindowMeasure.set_scatter_visible(root, false)
	if scatter.visible:
		root.free()
		return "set_scatter_visible(false) did not hide SurfaceScatter"
	WindowMeasure.set_scatter_visible(root, true)
	if not scatter.visible:
		root.free()
		return "set_scatter_visible(true) did not show SurfaceScatter"
	root.free()
	return ""


func test_measure_windowed_script_loads() -> String:
	var script: GDScript = load("res://tools/measure_windowed.gd") as GDScript
	if script == null:
		return "tools/measure_windowed.gd failed to load"
	if not script.can_instantiate():
		return "tools/measure_windowed.gd cannot instantiate"
	return ""

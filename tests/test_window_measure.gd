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

	var twenty: PackedInt64Array = PackedInt64Array()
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
		"draw_calls": 120.0,
		"world_draw_calls": 95.5,
		"objects": 310.0,
		"primitives": 45000.0,
	}
	var got_on: String = WindowMeasure.format_row("Farm", "ON", stats)
	var expected_on: String = "SPOT Farm           [ON ]  ms: med   4.25 p95   6.50 mean   4.40 max   8.00  |  draw: tot(+shadow)   120.0 world(visible)    95.5 obj   310.0 prim   45000.0"
	if got_on != expected_on:
		return "format_row ON mismatch:\n  got:      '%s'\n  expected: '%s'" % [got_on, expected_on]
	var got_off: String = WindowMeasure.format_row("Badlands", "OFF", stats)
	var expected_off: String = "SPOT Badlands       [OFF]  ms: med   4.25 p95   6.50 mean   4.40 max   8.00  |  draw: tot(+shadow)   120.0 world(visible)    95.5 obj   310.0 prim   45000.0"
	if got_off != expected_off:
		return "format_row OFF mismatch:\n  got:      '%s'\n  expected: '%s'" % [got_off, expected_off]
	return ""


func test_format_row_on2_label() -> String:
	var got: String = WindowMeasure.format_row("Farm", "ON2", {})
	if not got.begins_with("SPOT Farm           [ON2]  ms: med   0.00"):
		return "format_row ON2 label wrong: '%s'" % got
	return ""


func test_parse_args_defaults() -> String:
	var got: Dictionary = WindowMeasure.parse_args(PackedStringArray())
	if bool(got["has_seed"]) or int(got["seed"]) != 0:
		return "default seed wrong: %s" % str(got)
	if int(got["warmup"]) != 120 or int(got["frames"]) != 240:
		return "default warmup/frames wrong: %s" % str(got)
	return ""


func test_parse_args_each_key() -> String:
	var got: Dictionary = WindowMeasure.parse_args(PackedStringArray(["seed=42", "warmup=7", "frames=9"]))
	if not bool(got["has_seed"]) or int(got["seed"]) != 42:
		return "seed parse wrong: %s" % str(got)
	if int(got["warmup"]) != 7 or int(got["frames"]) != 9:
		return "warmup/frames parse wrong: %s" % str(got)
	var neg: Dictionary = WindowMeasure.parse_args(PackedStringArray(["seed=-5"]))
	if not bool(neg["has_seed"]) or int(neg["seed"]) != -5:
		return "negative seed wrong: %s" % str(neg)
	return ""


func test_parse_args_clamps_and_junk() -> String:
	var clamped: Dictionary = WindowMeasure.parse_args(PackedStringArray(["warmup=-3", "frames=0"]))
	if int(clamped["warmup"]) != 0 or int(clamped["frames"]) != 1:
		return "clamps wrong: %s" % str(clamped)
	var neg_frames: Dictionary = WindowMeasure.parse_args(PackedStringArray(["frames=-10"]))
	if int(neg_frames["frames"]) != 1:
		return "negative frames did not clamp: %s" % str(neg_frames)
	var junk: Dictionary = WindowMeasure.parse_args(PackedStringArray(["bogus", "frames=abc", "=", "warmup", "seed"]))
	if int(junk["frames"]) != 1:
		return "junk frames should parse to 0 then clamp to 1: %s" % str(junk)
	if bool(junk["has_seed"]) or int(junk["warmup"]) != 120:
		return "bare keys without '=' must be ignored: %s" % str(junk)
	var junk_seed: Dictionary = WindowMeasure.parse_args(PackedStringArray(["seed=xyz"]))
	if not bool(junk_seed["has_seed"]) or int(junk_seed["seed"]) != 0:
		return "junk seed should be has_seed with 0: %s" % str(junk_seed)
	return ""


func test_sample_null_viewport() -> String:
	var got: Dictionary = WindowMeasure.sample(null)
	for key: String in ["draw_calls", "objects", "primitives", "world_draw_calls"]:
		if not got.has(key):
			return "sample(null) missing key %s" % key
	if int(got["world_draw_calls"]) != 0:
		return "sample(null) world_draw_calls was %s, expected 0" % str(got["world_draw_calls"])
	return ""


func test_summary_and_count_stats_do_not_mutate_input() -> String:
	var frames: PackedInt64Array = PackedInt64Array([3000, 1000, 2000])
	WindowMeasure.summary(frames)
	if frames != PackedInt64Array([3000, 1000, 2000]):
		return "summary changed its input: %s" % str(frames)
	var counts: PackedInt32Array = PackedInt32Array([30, 10, 20])
	WindowMeasure.count_stats(counts)
	if counts != PackedInt32Array([30, 10, 20]):
		return "count_stats changed its input: %s" % str(counts)
	return ""


func test_p95_exact_integer_index() -> String:
	# n=100: index 94 -> value 95; n=101: ceil(95.95)=96 -> index 95 -> value 96.
	var hundred: PackedInt64Array = PackedInt64Array()
	for i: int in range(100, 0, -1):
		hundred.append(i * 1000)
	var got_100: Dictionary = WindowMeasure.summary(hundred)
	if not is_equal_approx(float(got_100["p95_ms"]), 95.0):
		return "n=100 p95_ms was %s, expected 95.0" % str(got_100["p95_ms"])
	hundred.append(101000)
	var got_101: Dictionary = WindowMeasure.summary(hundred)
	if not is_equal_approx(float(got_101["p95_ms"]), 96.0):
		return "n=101 p95_ms was %s, expected 96.0" % str(got_101["p95_ms"])
	return ""


func test_spots_cover_every_biome_and_are_unique() -> String:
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
		if not BiomeData.has_biome(biome_id):
			return "spot %s uses unknown biome id %s" % [spot_name, String(biome_id)]
		if at != BiomeData.centre(biome_id):
			return "spot %s at %s does not match BiomeData.centre(%s) = %s" % [
				spot_name, str(at), String(biome_id), str(BiomeData.centre(biome_id))]
	var spot_ids: Dictionary = {}
	for spot: Dictionary in WindowMeasure.SPOTS:
		spot_ids[StringName(spot["id"])] = true
	var biome_ids: Array[StringName] = BiomeData.ids()
	if biome_ids.is_empty():
		return "BiomeData.ids() is empty"
	for id: StringName in biome_ids:
		if not spot_ids.has(id):
			return "biome %s in data/biomes.json has no spot" % String(id)
	if WindowMeasure.SPOTS.size() != biome_ids.size():
		return "%d spots for %d biomes" % [WindowMeasure.SPOTS.size(), biome_ids.size()]
	# The farm is checked against an explicit origin, not only BiomeData.centre.
	for spot: Dictionary in WindowMeasure.SPOTS:
		if StringName(spot["id"]) == &"farm":
			var farm_at: Vector2 = spot["at"]
			if farm_at != Vector2.ZERO:
				return "farm spot at %s, expected Vector2.ZERO" % str(farm_at)
			return ""
	return "no farm spot"


func _named_node3d(parent: Node, node_name: String) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = node_name
	parent.add_child(node)
	return node


func test_set_scatter_visible_toggles_and_counts() -> String:
	var root: Node3D = Node3D.new()
	# Null and absent give 0.
	if WindowMeasure.set_scatter_visible(null, false) != 0:
		root.free()
		return "null world should return 0"
	if WindowMeasure.set_scatter_visible(root, false) != 0:
		root.free()
		return "no scatter should return 0"

	var scatter: Node3D = _named_node3d(root, "SurfaceScatter")
	var sibling: Node3D = _named_node3d(root, "Sibling")
	if WindowMeasure.set_scatter_visible(root, false) != 1:
		root.free()
		return "one match should return 1"
	if scatter.visible:
		root.free()
		return "set_scatter_visible(false) did not hide SurfaceScatter"
	if not sibling.visible or not root.visible:
		root.free()
		return "sibling or root was hidden"
	WindowMeasure.set_scatter_visible(root, true)
	if not scatter.visible:
		root.free()
		return "set_scatter_visible(true) did not show SurfaceScatter"
	root.free()
	return ""


func test_set_scatter_visible_nested_two_matches_and_non_node3d() -> String:
	var root: Node3D = Node3D.new()
	var holder: Node3D = _named_node3d(root, "Holder")
	var inner: Node3D = _named_node3d(holder, "Inner")
	var deep: Node3D = _named_node3d(inner, "SurfaceScatter")
	var top: Node3D = _named_node3d(root, "SurfaceScatter")
	var other: Node3D = _named_node3d(root, "Other")
	# Under its own parent, so add_child keeps the name (a clashing sibling is renamed).
	var plain: Node = Node.new()
	plain.name = "SurfaceScatter"
	other.add_child(plain)
	if plain.name != &"SurfaceScatter":
		root.free()
		return "test setup: the plain Node did not keep the name SurfaceScatter"

	var changed: int = WindowMeasure.set_scatter_visible(root, false)
	var ok: bool = changed == 2 and not deep.visible and not top.visible
	var untouched: bool = root.visible and holder.visible and inner.visible and other.visible
	root.free()
	if changed != 2:
		return "two Node3D matches (one nested) should return 2, got %d" % changed
	if not ok:
		return "nested or top-level scatter was not hidden"
	if not untouched:
		return "root, holder, inner or sibling was hidden"
	return ""


func test_set_scatter_visible_class_branch() -> String:
	# SurfaceScatter._ready connects to GameState and builds meshes, but only once
	# in the tree; an unparented instance has no side effects.
	var root: Node3D = Node3D.new()
	var scatter: SurfaceScatter = SurfaceScatter.new()
	scatter.name = "NotCalledScatterByName"
	root.add_child(scatter)
	var changed: int = WindowMeasure.set_scatter_visible(root, false)
	var hidden: bool = not scatter.visible
	root.free()
	if changed != 1 or not hidden:
		return "SurfaceScatter by class: changed %d, hidden %s" % [changed, str(hidden)]
	return ""


func test_measure_windowed_script_loads() -> String:
	var tool_script: GDScript = load("res://tools/measure_windowed.gd") as GDScript
	if tool_script == null:
		return "tools/measure_windowed.gd failed to load"
	if not tool_script.can_instantiate():
		return "tools/measure_windowed.gd cannot instantiate"
	return ""

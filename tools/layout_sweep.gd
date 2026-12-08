extends SceneTree
## Run: godot --headless --path . --script res://tools/layout_sweep.gd -- seeds=100
## Optional: first=0 sets the first seed in the consecutive range.
## Load the measurement script after the project's autoloads are ready.

const DAYS: Array[int] = [1, 2, 3]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var sweep: GDScript = load("res://scripts/world/layout_sweep.gd") as GDScript
	var count: int = 100
	var first: int = 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("seeds="):
			count = maxi(int(arg.trim_prefix("seeds=")), 1)
		elif arg.begins_with("first="):
			first = int(arg.trim_prefix("first="))
	var seeds: Array[int] = []
	for offset: int in count:
		seeds.append(first + offset)

	var lanes: Dictionary = sweep.call("lane_sweep", seeds)
	print("LANES %d/%d passed (%.1f%%)" % [lanes["passed"], count, 100.0 * float(lanes["passed"]) / float(count)])
	var failures: Dictionary = lanes["failures"]
	for world_seed: int in failures:
		print("LANES seed %d: %s" % [world_seed, failures[world_seed]])

	var budgets: Dictionary = sweep.call("budget_sweep", seeds)
	for biome: String in budgets:
		var budget: Dictionary = budgets[biome]
		print("BUDGET %s small %s, big %s" % [
			biome, _format_tally(sweep, budget["small"]), _format_tally(sweep, budget["big"])])

	var coverage: Vector3 = sweep.call("basalt_grade_five_coverage", seeds)
	print("basalt grade-5 big coverage: %.2f/%.2f/%.2f %%" % [coverage.x, coverage.y, coverage.z])
	print("open band cells: %d" % sweep.call("open_band_cells"))

	var zones: Dictionary = sweep.call("zone_sweep", seeds, DAYS)
	var fallback: Dictionary = zones["fallback"]
	for zone: String in fallback:
		var depths: Dictionary = fallback[zone]
		for depth: int in depths:
			var tally: Dictionary = depths[depth]
			print("FALLBACK %s d%d %d/%d" % [zone, depth, tally["fallbacks"], tally["tries"]])
	var scatter: Dictionary = zones["scatter"]
	for zone: String in scatter:
		var depths: Dictionary = scatter[zone]
		for depth: int in depths:
			print("ZSCATTER %s d%d %s" % [zone, depth, _format_tally(sweep, depths[depth])])
	_wayfinding(seeds)
	print("SUMMARY %d seeds (%d..%d), zone days %d..%d, counts min/mean/max" % [
		count, seeds.front(), seeds.back(), DAYS.front(), DAYS.back()])
	quit()


## Slice 213: pads on roads, roads signed, depths with beacons (WayfindingAudit).
func _wayfinding(seeds: Array[int]) -> void:
	var audit: GDScript = load("res://scripts/world/wayfinding_audit.gd") as GDScript
	var pads: Dictionary = audit.call("pads")
	var roads: Dictionary = audit.call("roads")
	var farm: Dictionary = audit.call("farm_context")
	var posts: Node = (load("res://scripts/world/exit_signposts.gd") as GDScript).new()
	var none: Dictionary[Vector2i, int] = {}
	posts.call("build", none)
	var problems: Array[String] = []
	problems.append_array(audit.call("pad_problems", pads, roads))
	problems.append_array(audit.call("unbuilt_pads", pads, farm["built"]))
	problems.append_array(audit.call("uncalled_builders", FileAccess.get_file_as_string("res://scripts/main_farm.gd")))
	problems.append_array(audit.call("sign_problems", roads, posts))
	posts.free()
	var beacons: Dictionary = audit.call("beacon_audit")
	problems.append_array(beacons["problems"])
	problems.append_array(audit.call("walker_beacon_problems", seeds))
	for world_seed: int in seeds:
		problems.append_array(audit.call("seed_road_problems", world_seed, farm["fixed"], roads))
		for day: int in DAYS:
			problems.append_array(audit.call("seed_beacon_problems", world_seed, day, beacons["spots"]))
	print("WAYFINDING %d pads, %d roads, %d depths, %d lifts: %d problems" % [
		pads.size(), roads.size(), beacons["depths"], beacons["lifts"], problems.size()])
	for problem: String in problems.slice(0, 20):
		print("WAYFINDING %s" % problem)


func _format_tally(sweep: GDScript, tally: Dictionary) -> String:
	var average: float = sweep.call("mean", tally)
	return "%d/%.2f/%d (%d over budget)" % [tally["min"], average, tally["max"], tally["over"]]

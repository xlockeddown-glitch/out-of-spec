extends "res://tests/coop_net.gd"
## The clean water plant on the river pump pad (slice 390): models and feed pipes on the pad,
## standing spots kept clear, E use, the kept ground, live instruments from WaterPlant.view
## (shown values only), and each real model at its exact place.

const PIECES: Dictionary[String, String] = {
	"PlantFeedTee": "river_pipe_tee", "PlantFeedDive": "river_pipe_dive", "PlantFilter": "river_plant_filter",
	"PlantCleanPipe0": "river_pipe", "PlantCleanPipe1": "river_pipe", "PlantPanel": "river_plant_panel",
	"PlantCleanTank": "river_plant_tank", "PlantWasteDrum": "river_plant_drum",
}
## Where each piece stands (m) and its turn (degrees).
const PLACES: Dictionary[String, Vector4] = {
	"PlantFeedTee": Vector4(-31.5, -0.25, 12.0, 0.0), "PlantFeedDive": Vector4(-31.4, 0.0, 9.45, 180.0),
	"PlantFilter": Vector4(-30.4, 0.0, 9.3, 0.0), "PlantCleanPipe0": Vector4(-28.9, 0.0, 9.3, 0.0),
	"PlantCleanPipe1": Vector4(-26.9, 0.0, 9.3, 0.0), "PlantPanel": Vector4(-27.0, 0.0, 7.55, 0.0),
	"PlantCleanTank": Vector4(-24.95, 0.0, 8.6, -90.0), "PlantWasteDrum": Vector4(-31.55, 0.0, 8.0, 0.0),
}
## The writing on the panel, in the panel's own frame.
const PANEL_WRITING: Dictionary[String, Vector3] = {
	"ScreenLines": Vector3(0.0, 1.38, -0.29), "ScreenStatus": Vector3(0.0, 1.23, -0.29), "MaWindow": Vector3(0.0, 0.7, -0.29),
}
const MODELS: Array[String] = ["PlantFilter", "PlantPanel", "PlantCleanTank", "PlantWasteDrum", "PlantFeedTee"]
## How far round each standing spot nothing of the plant may stand (m).
const SPOT_CLEAR_M: float = 0.4
const SPOTS: Array[Vector2] = [WaterPlant.FILTER_AT, WaterPlant.PANEL_AT, WaterPlant.TANK_AT]


func _site_node(site: Node, piece: String) -> Node3D:
	return site.find_child(piece, true, false) as Node3D


## The node's world-space footprint on the ground from its size (yaw turns it).
func _foot(node: Node3D, size: Vector3) -> Rect2:
	var basis: Basis = node.transform.basis
	var half := Vector2.ZERO
	for axis: Vector3 in [basis.x * size.x * 0.5, basis.z * size.z * 0.5]:
		half += Vector2(absf(axis.x), absf(axis.z))
	return Rect2(Vector2(node.position.x, node.position.z) - half, half * 2.0)


func _sizes() -> Dictionary[String, Vector3]:
	return {"PlantFeedTee": RiverPumpSite.TEE_SIZE, "PlantFeedDive": RiverPumpSite.DIVE_SIZE,
		"PlantFilter": RiverPumpSite.FILTER_SIZE, "PlantCleanPipe0": RiverPumpSite.PIPE_SIZE,
		"PlantCleanPipe1": RiverPumpSite.PIPE_SIZE, "PlantPanel": RiverPumpSite.PANEL_SIZE,
		"PlantCleanTank": RiverPumpSite.CLEAN_TANK_SIZE, "PlantWasteDrum": RiverPumpSite.DRUM_SIZE}


func _hits_spot(foot: Rect2) -> Vector2:
	for spot: Vector2 in SPOTS:
		if foot.grow(SPOT_CLEAR_M).has_point(spot):
			return spot
	return Vector2.INF


func test_stakes_gone_and_models_load() -> String:
	var site: RiverPumpSite = RiverPumpSite.build()
	var problem: String = ""
	if site.find_child("PlantPadStakes", true, false) != null or site.find_child("Stake0", true, false) != null:
		problem = "The four survey stakes should be gone from the pad."
	for piece: String in PIECES:
		if problem != "":
			break
		var node: Node3D = _site_node(site, piece)
		if not ResourceLoader.exists("res://assets/voxels_cute/%s.glb" % PIECES[piece]):
			problem = "assets/voxels_cute/%s.glb is missing." % PIECES[piece]
		elif node == null or node.find_child("Fallback", true, false) != null:
			problem = "%s failed to load its model." % piece
	site.free()
	return problem


func test_models_on_the_pad_or_the_pipe_and_apart() -> String:
	var site: RiverPumpSite = RiverPumpSite.build()
	var problem: String = ""
	var sizes: Dictionary[String, Vector3] = _sizes()
	var feet: Dictionary[String, Rect2] = {}
	for piece: String in sizes:
		feet[piece] = _foot(_site_node(site, piece), sizes[piece])
	for piece: String in feet:
		var foot: Rect2 = feet[piece]
		if piece == "PlantFeedTee":
			# The tee stands in the pipe gap, on the line.
			if absf(foot.get_center().y - RiverPumpSite.PIPE_Z) > 0.01 or foot.position.x < -33.0 or foot.end.x > -30.0:
				problem = "The tee should sit on the pipe line in the gap: %s." % foot
		elif not RiverPumpSite.PLANT_PAD.grow(0.001).encloses(foot):
			problem = "%s %s is off PLANT_PAD." % [piece, foot]
		if problem != "":
			break
	for a: String in MODELS:
		for b: String in MODELS:
			if problem == "" and a < b and feet[a].grow(-0.01).intersects(feet[b].grow(-0.01)):
				problem = "%s and %s overlap." % [a, b]
	site.free()
	return problem


func test_flanges_meet() -> String:
	# Feed dive (yaw 180) flange at +X meets the filter inlet (local (-0.5, 0.25, 0.15)).
	var inlet := Vector2(RiverPumpSite.FILTER_AT.x - 0.5, RiverPumpSite.FILTER_AT.y + 0.15)
	var dive_flange := Vector2(RiverPumpSite.FEED_DIVE_AT.x + 0.5, RiverPumpSite.FEED_DIVE_AT.y)
	if inlet.distance_to(dive_flange) > 0.01:
		return "The feed dive's flange %s misses the filter inlet %s." % [dive_flange, inlet]
	var outlet_x: float = RiverPumpSite.FILTER_AT.x + 0.5
	var xs: Array[float] = RiverPumpSite.CLEAN_PIPE_XS
	if absf(xs[0] - 1.0 - outlet_x) > 0.01 or absf(xs[1] - xs[0] - 2.0) > 0.01:
		return "The clean pipe should start at the filter outlet and run in two joined lengths."
	# The tank turns its back (local +Z) to the west at yaw 90: its west face is half its depth away.
	if absf(xs[1] + 1.0 - (RiverPumpSite.CLEAN_TANK_AT.x - RiverPumpSite.CLEAN_TANK_SIZE.z * 0.5)) > 0.01:
		return "The clean pipe should end at the tank's west face."
	var tank_z: Vector2 = Vector2(RiverPumpSite.CLEAN_TANK_AT.y, RiverPumpSite.CLEAN_TANK_AT.y) + Vector2(-1.0, 1.0) * RiverPumpSite.CLEAN_TANK_SIZE.x * 0.5
	if RiverPumpSite.FILTER_AT.y < tank_z.x or RiverPumpSite.FILTER_AT.y > tank_z.y:
		return "The clean pipe should meet the tank's side."
	return ""


func test_standing_spots_and_gap_stay_clear() -> String:
	var site: RiverPumpSite = RiverPumpSite.build()
	var problem: String = ""
	var sizes: Dictionary[String, Vector3] = _sizes()
	for piece: String in sizes:
		var hit: Vector2 = _hits_spot(_foot(_site_node(site, piece), sizes[piece]))
		if hit != Vector2.INF:
			problem = "%s stands within %.1f m of the standing spot %s." % [piece, SPOT_CLEAR_M, hit]
			break
	var hose := _site_node(site, "PlantWasteHose")
	if problem == "" and hose == null:
		problem = "The waste hose is missing."
	if problem == "":
		for spot: Vector2 in SPOTS:
			var from := Vector2(RiverPumpSite.HOSE_FROM.x, RiverPumpSite.HOSE_FROM.z)
			var to := Vector2(RiverPumpSite.HOSE_TO.x, RiverPumpSite.HOSE_TO.z)
			if Geometry2D.get_closest_point_to_segment(spot, from, to).distance_to(spot) < SPOT_CLEAR_M:
				problem = "The waste hose runs over the standing spot %s." % spot
	if problem == "":
		var tee := _site_node(site, "PlantFeedTee")
		if tee.find_child("Solid", true, false) != null:
			problem = "The tee in the walker gap must take no collider."
		elif tee.position.y > -0.1:
			problem = "The tee should sit sunk in the gap so walkers and rovers cross it."
	if problem == "":
		for piece: String in MODELS.slice(0, 4):
			if _site_node(site, piece).find_child("Solid", false, false) == null:
				problem = "%s should be solid like the station's props." % piece
	site.free()
	return problem


func test_use_at_plant_spots_and_the_pump() -> String:
	var expect: Dictionary = {"filter": [WaterPlant.FILTER_AT, "verb_filter"], "panel": [WaterPlant.PANEL_AT, "verb_panel"],
		"tank": [WaterPlant.TANK_AT, "verb_tank"]}
	for spot: String in expect:
		var at: Vector2 = expect[spot][0]
		var use: Dictionary = RiverPumpSite.use_at(at)
		if use.get("spot") != spot or use.get("at") != at or use.get("verb") != WaterPlant.line(expect[spot][1]):
			return "At %s expected the %s, got %s." % [at, spot, use]
		if str(use.get("verb")) == "":
			return "The %s needs a verb line in data/water_plant.json." % spot
		var near: Dictionary = RiverPumpSite.use_at(at + Vector2(0.0, -(RiverPump.REACH_M - 0.3)))
		if near.is_empty():
			return "Just inside its reach the %s should still answer." % spot
	# Between the filter and the panel, the nearer one answers.
	if RiverPumpSite.use_at(WaterPlant.FILTER_AT.lerp(WaterPlant.PANEL_AT, 0.3)).get("spot") != "filter":
		return "Nearer the filter, the filter should answer."
	if RiverPumpSite.use_at(WaterPlant.PANEL_AT + Vector2(0.0, -6.0)) != {}:
		return "Far south of the pad nothing should answer."
	if RiverPumpSite.use_at(RiverPump.PUMP_AT).get("spot") != "pump" or RiverPumpSite.use_at(RiverPump.METER_AT).get("spot") != "meter":
		return "The pump and meter should still answer at their spots."
	return ""


func test_kept_ground_unchanged_and_covers_the_plant() -> String:
	var feet: Array[Rect2] = RiverPumpSite.footprints()
	if feet.size() != 2 or feet[0] != RiverPumpSite.STATION or feet[1] != RiverPumpSite.PLANT_PAD:
		return "Everything fits on the station and pad, so no new footprint: %s." % [RiverPumpSite.footprints()]
	var site: RiverPumpSite = RiverPumpSite.build()
	var problem: String = ""
	var sizes: Dictionary[String, Vector3] = _sizes()
	for piece: String in sizes:
		var foot: Rect2 = _foot(_site_node(site, piece), sizes[piece])
		for corner: Vector2 in [foot.position, foot.end, Vector2(foot.position.x, foot.end.y), Vector2(foot.end.x, foot.position.y)]:
			var inside: Vector2 = corner.lerp(foot.get_center(), 0.01)
			if not RiverPumpSite.covers(inside) or not RiverPumpSite.on_footprint(Terrain.cell_at(inside)):
				problem = "%s reaches off the kept ground at %s." % [piece, corner]
				break
		if problem != "":
			break
	site.free()
	return problem


## A farm with the pump woken; `ready` also makes RiverPump.ready() trust it.
func _farm(ready: bool) -> Node:
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(390)
	RiverPump.wake(farm)
	if ready:
		var test: Dictionary = {"ref": [62.5, 125.0, 187.5], "dial": [62.5, 125.0, 187.5], "ok": true}
		var state: Dictionary = farm.river_state
		state.on = true
		state.speed = 15
		state.tests = {"before": test.duplicate(true), "after": test.duplicate(true)}
		state.proof = {"seconds": 180.0, "tare_kg": 20.0, "gross_kg": 110.0, "meter_l": 90.0, "spilled": false, "ok": true, "error_pct": 0.0}
		RiverPump._settle(farm)
	return farm


func _instruments(site: RiverPumpSite) -> Dictionary:
	return {"needle": (_site_node(site, "PlantFilter").find_child("Needle", false, false) as Node3D).rotation.z,
		"ma": (site.find_child("MaWindow", true, false) as Label3D).text,
		"screen": (site.find_child("ScreenLines", true, false) as Label3D).text,
		"status": (site.find_child("ScreenStatus", true, false) as Label3D).text,
		"status_tint": (site.find_child("ScreenStatus", true, false) as Label3D).modulate,
		"bar": site.find_child("LevelBar", true, false) as Node3D,
		"water": _site_node(site, "PlantWasteDrum").find_child("water*", true, false) as Node3D}


func test_instruments_follow_the_view() -> String:
	var saved_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var site: RiverPumpSite = RiverPumpSite.build()
	var farm: Node = _farm(false)
	var problem: String = ""
	var now: Dictionary = _instruments(site)
	if now.water == null:
		problem = "The drum's water mesh was not found."
	elif now.water.visible:
		problem = "A new plant's drum should look empty."
	elif now.ma != "-- L/min" or not str(now.status).ends_with(RiverPumpSite.STATUS_WAIT):
		problem = "A fresh plant should show -- in the mA window and SET-UP PENDING: %s / %s." % [now.ma, now.status]
	elif absf(float(now.needle) - RiverPumpSite.filter_roll(0.0)) > 1e-5:
		problem = "A fresh filter needle should rest at 0."
	var limit := _site_node(site, "PlantFilter").find_child("LimitMark", false, false) as Node3D
	if problem == "" and (limit == null or absf(limit.rotation.z - RiverPumpSite.filter_roll(WaterPlant.num("DP_LIMIT_KPA"))) > 1e-5):
		problem = "The filter dial should carry a mark at DP_LIMIT_KPA."

	if problem == "":
		var plant: Dictionary = farm.river_state.plant
		plant.filter.gauge = 22.5
		plant.panel.points = {"4": 0.0, "8": 20.0}
		plant.level.shown = 150.0
		plant.balance = {"in": 1200.0, "clean": 800.0, "waste": 380.0, "gap": 20.0, "ok": false}
		site.refresh_plant(WaterPlant.view(farm))
		now = _instruments(site)
		var bar: Node3D = now.bar
		if absf(float(now.needle) - RiverPumpSite.filter_roll(22.5)) > 1e-5:
			problem = "The needle should follow plant.filter.gauge."
		elif now.ma != "%s L/min" % SP811.number(20.0, 1):
			problem = "The mA window should show the last fed point: %s." % now.ma
		elif not str(now.screen).contains("FILTER dP %s kPa" % SP811.number(22.5, 1)) or not str(now.screen).contains("LEVEL %s L" % SP811.number(150.0, 1)) \
				or not str(now.screen).contains("FLOW %s L/min" % SP811.number(1200.0 / (WaterPlant.num("BALANCE_HOURS") * 60.0), 1)):
			problem = "The screen should show the shown values: %s." % now.screen
		elif not bar.visible or absf(bar.scale.y - 150.0 / WaterPlant.num("TANK_CAP_L")) > 1e-4:
			problem = "The level bar should fill to shown / TANK_CAP_L, got %.3f." % bar.scale.y
		elif not now.water.visible:
			problem = "After a balance run the drum should hold water."

	if problem == "":
		# The true values never reach the instruments: change them all and nothing moves.
		var before: Dictionary = _instruments(site)
		var bar_before: Vector3 = (before.bar as Node3D).scale  # a value: the bar node itself is the same one after refresh
		farm.river_secret["plant"] = {"clog": 0.9, "stuck": false, "urv": 35.0, "gain": -0.2, "tank": 10.0, "dir": -1}
		site.refresh_plant(WaterPlant.view(farm))
		now = _instruments(site)
		for key: String in ["needle", "ma", "screen", "status"]:
			if now[key] != before[key]:
				problem = "The %s changed with a hidden value." % key
		if problem == "" and not (now.bar as Node3D).scale.is_equal_approx(bar_before):
			problem = "The level bar changed with a hidden value."

	if problem == "":
		farm.river_state.plant.balance = {}
		farm.river_state.plant.total = 0.0
		farm.river_state.plant.level.shown = 0.0
		site.refresh_plant(WaterPlant.view(farm))
		now = _instruments(site)
		if now.water.visible or (now.bar as Node3D).visible:
			problem = "Nothing made yet and an empty sensor: no drum water, no bar."
		farm.river_state.plant.total = 12.0
		site.refresh_plant(WaterPlant.view(farm))
		if problem == "" and not _instruments(site).water.visible:
			problem = "Once the plant has made water the drum should hold some."
	site.free()
	farm.free()
	FarmCommands.guest = saved_guest
	return problem


func test_screen_says_all_ok_only_while_running() -> String:
	var saved_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var site: RiverPumpSite = RiverPumpSite.build()
	var farm: Node = _farm(true)
	var plant: Dictionary = farm.river_state.plant
	plant.filter.ok = true
	plant.panel.ok = true
	plant.level.ok = true
	plant.balance = {"in": 1000.0, "clean": 700.0, "waste": 300.0, "gap": 0.0, "ok": true}
	var problem: String = ""
	if not WaterPlant.running(farm):
		problem = "The test plant should be running."
	else:
		site.refresh_plant(WaterPlant.view(farm))
		var now: Dictionary = _instruments(site)
		if not str(now.status).ends_with(RiverPumpSite.STATUS_OK) or now.status_tint != RiverPumpSite.SCREEN_OK_COLOR:
			problem = "A running plant should say ALL OK in green: %s." % now.status
		plant.balance.ok = false
		site.refresh_plant(WaterPlant.view(farm))
		now = _instruments(site)
		if problem == "" and (not str(now.status).ends_with(RiverPumpSite.STATUS_WAIT) or now.status_tint == RiverPumpSite.SCREEN_OK_COLOR):
			problem = "A plant that isn't running should say SET-UP PENDING: %s." % now.status
	site.free()
	farm.free()
	FarmCommands.guest = saved_guest
	return problem


## What is wrong with a built piece: it must draw its own model file, at its place.
func _piece_problem(site: RiverPumpSite, piece: String) -> String:
	var node: Node3D = _site_node(site, piece)
	if node == null or node.find_child("Fallback", true, false) != null:
		return "%s has no model." % piece
	var place: Vector4 = PLACES[piece]
	var turn: Basis = node.transform.basis
	if node.position.distance_to(Vector3(place.x, place.y, place.z)) > 0.001 or not turn.is_equal_approx(Basis(Vector3.UP, deg_to_rad(place.w))):
		return "%s stands at %s." % [piece, node.transform]
	var file: String = "res://assets/voxels_cute/%s.glb" % PIECES[piece]
	var drawn: int = 0
	for child: Node in node.get_children():
		# The model's node is named for its file; the rest are solids and moving parts.
		if not String(child.name).begins_with(PIECES[piece]):
			continue
		for part: MeshInstance3D in child.find_children("*", "MeshInstance3D", true, false):
			drawn += 1
			if not part.mesh.resource_path.begins_with(file + "::"):
				return "%s draws %s, not %s." % [piece, part.mesh.resource_path, file]
			# Only the drum's water levels take turns being shown.
			if not part.visible and not String(part.name).begins_with("water"):
				return "%s hides its %s." % [piece, part.name]
			# 5 cm voxels, neither moved nor turned inside the piece.
			var inside: Transform3D = _within(node, part)
			if not inside.is_equal_approx(Transform3D(Basis.from_scale(Vector3.ONE * 0.05), Vector3.ZERO)):
				return "%s's model is off its place: %s." % [piece, inside]
	return "" if drawn > 0 else "%s draws nothing." % piece


func _within(top: Node3D, part: Node3D) -> Transform3D:
	var out: Transform3D = part.transform
	var over: Node3D = part.get_parent() as Node3D
	while over != top:
		out = over.transform * out
		over = over.get_parent() as Node3D
	return out


func test_every_plant_piece_is_its_real_model_at_its_place() -> String:
	var site: RiverPumpSite = RiverPumpSite.build()
	var problem: String = ""
	for piece: String in PIECES:
		if problem == "":
			problem = _piece_problem(site, piece)
	if problem == "" and _site_node(site, "PlantWasteDrum").find_child("water*", true, false) == null:
		problem = "The drum's water mesh is missing."
	for called: String in PANEL_WRITING:
		var writing: Label3D = _site_node(site, "PlantPanel").get_node_or_null(called) as Label3D
		if problem == "" and (writing == null or writing.position.distance_to(PANEL_WRITING[called]) > 0.001 or not writing.visible):
			problem = "The panel's %s is not at its window." % called
	site.free()
	return problem


func test_the_waste_hose_starts_at_the_drum_fitting() -> String:
	# The drum model's fitting, in the drum's own frame (the drain_hose notch in
	# tools/voxgen/build_river_plant_small.py): change both together.
	var fitting_in_drum := Vector3(0.35, 0.2, -0.25)
	var site: RiverPumpSite = RiverPumpSite.build()
	var drum: Node3D = _site_node(site, "PlantWasteDrum")
	var hose: MeshInstance3D = _site_node(site, "PlantWasteHose") as MeshInstance3D
	var problem: String = ""
	if drum == null or hose == null:
		problem = "The waste drum and hose should both be built."
	else:
		# Where the built hose really starts: its middle, back along its length by half.
		var length: float = (hose.mesh as CylinderMesh).height
		var start: Vector3 = hose.position - hose.basis.y.normalized() * length * 0.5
		var fitting: Vector3 = drum.position + drum.basis * fitting_in_drum
		if start.distance_to(fitting) > 0.1:
			problem = "The waste hose should start at the drum's fitting, but it starts %.2f m away." % start.distance_to(fitting)
	site.free()
	return problem

extends RefCounted
## First Barrel on the ground (slice 385). Check the actual imported meshes
## against the pad, including the turn towards the camera.

const WellTests: GDScript = preload("res://tests/test_well_site.gd")


static func _well() -> Dictionary:
	return WellTests._state("done", 3, 3)


static func _state() -> Dictionary:
	return { "stage": "set", "reads": 0.0, "pumping": false, "weight": false, "weight_reads": 0.0 }


func test_the_site_hides_and_takes_both_solids_with_it() -> String:
	var site: BarrelSite = BarrelSite.build()
	var problem: String = ""
	site.refresh({}, _well())
	if site.visible or site.is_processing() or site.find_child("*Solid", true, false) != null:
		problem = "Nothing should stand on the cap before setup."
	site.refresh(_state(), _well())
	var pump: StaticBody3D = site.find_child("PumpSolid", true, false)
	var tank: StaticBody3D = site.find_child("TankSolid", true, false)
	if not site.visible or pump == null or tank == null:
		problem = "The pump and tank should both stand solid."
	if site.position != ClaimPatch.ground(WellRig.site_of(Vector2i(9, 9))):
		problem = "The barrel should stand at the well site."
	site.refresh({}, _well())
	if site.visible or is_instance_valid(pump) or is_instance_valid(tank):
		problem = "Removing the barrel should free both solids."
	site.refresh(_state(), _well())
	if site.find_children("*Solid", "StaticBody3D", true, false).size() != 2:
		problem = "Loading the barrel again should restore both solids."
	site.free()
	return problem


func test_all_four_models_load_without_fallbacks() -> String:
	var site: BarrelSite = BarrelSite.build()
	var problem: String = ""
	for part: String in ["Pump", "Beam", "Tank", "Weight"]:
		var piece: Node3D = site.find_child(part, true, false)
		if piece == null or piece.find_child("Fallback", false, false) != null or piece.get_child(0).find_children("*", "MeshInstance3D", true, false).is_empty():
			problem = "The voxel model for %s didn't load." % part
			break
	site.free()
	return problem


## The bounds of a mesh or solid in an ancestor's space, off the tree.
static func _bounds(node: Node3D, root: Node3D) -> AABB:
	var pose: Transform3D = node.transform
	var parent: Node3D = node.get_parent()
	while parent != root:
		pose = parent.transform * pose
		parent = parent.get_parent()
	if node is CollisionShape3D:
		var size: Vector3 = (node.shape as BoxShape3D).size
		return pose * AABB(-size * 0.5, size)
	return pose * (node as MeshInstance3D).get_aabb()


static func _model(piece: Node3D) -> AABB:
	var bounds: AABB = AABB(piece.position, Vector3.ZERO)
	for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		bounds = bounds.merge(_bounds(mesh, piece.get_parent()))
	return bounds.grow(-0.001)  # A face may sit flush against another.


func _clear(site: BarrelSite, well: WellSite) -> String:
	for node: Node3D in site.find_children("*", "Node3D", true, false):
		if not (node is MeshInstance3D or node is CollisionShape3D):
			continue
		var bounds: AABB = _bounds(node, site)
		for corner: int in 8:
			var at: Vector3 = bounds.get_endpoint(corner)
			if absf(at.x) > 3.0 or absf(at.z) > 3.0 or at.y < -0.001:
				return "%s leaves the pad at %s." % [node.name, at]
	if not is_equal_approx(site._root.rotation.y, well._root.rotation.y):
		return "The two sites should face the same way."
	var pump: AABB = _model(site.find_child("Pump", true, false))
	var tank: AABB = _model(site.find_child("Tank", true, false))
	var weight: AABB = _model(site.find_child("Weight", true, false))
	if pump.intersects(tank) or weight.intersects(tank) or weight.intersects(pump):
		return "The models overlap: %s %s %s." % [pump, tank, weight]
	var cap: AABB = _bounds(well._cap, well._root)
	if absf(pump.position.y - cap.end.y) > 0.002 or not pump.has_point(Vector3.UP * (cap.end.y + 0.01)):
		return "The pump should rest on top of the wellhead."
	for part: AABB in [pump, tank, weight]:
		if part.intersects(cap) or part.intersects(_model(well._gauge)) or part.intersects(_bounds(well._plate, well._root)):
			return "The barrel gear overlaps the cap, gauge or base plate."
		for bolt: MeshInstance3D in well._bolts.get_children():
			if part.intersects(_bounds(bolt, well._root)):
				return "The barrel gear overlaps a bolt."
	return ""


func test_the_pad_has_room_for_everything_in_both_weight_positions() -> String:
	var site: BarrelSite = BarrelSite.build()
	var well: WellSite = WellSite.build()
	well.refresh(_well())
	var state: Dictionary = _state()
	site.refresh(state, _well())
	var problem: String = _clear(site, well)
	if site._weight.position.y != 0.0:
		problem = "The loose weight should stand on the ground."
	state.weight = true
	state.weight_reads = 50.0
	site.refresh(state, _well())
	if problem == "":
		problem = _clear(site, well)
	if site._weight.position.y <= BarrelSite.TANK_AT.y or site._weight.position.x <= BarrelSite.TANK_AT.x:
		problem = "The weight should hang off the front on the filler side."
	well.free()
	site.free()
	return problem


func test_the_needle_follows_tank_and_weight_over_a_clockwise_sweep() -> String:
	var site: BarrelSite = BarrelSite.build()
	var needle: Node3D = site.find_child("Needle", true, false)
	var state: Dictionary = _state()
	var problem: String = ""
	if needle == null or needle.position.distance_to(BarrelSite.DIAL_AT) > 0.05 or needle.position.z >= BarrelSite.DIAL_AT.z:
		problem = "The needle should sit just in front of the scale."
	for kg: float in [0.0, 120.0, 300.0, 400.0, 600.0]:
		for hanging: bool in [false, true]:
			if problem != "":
				break
			state.reads = kg
			state.weight = hanging
			state.weight_reads = 47.0 if hanging else 0.0
			site.refresh(state, _well())
			var angle: float = deg_to_rad(135.0 + 270.0 * minf(kg + state.weight_reads, 600.0) / 600.0)
			var way: Vector3 = needle.basis * Vector3.RIGHT
			if not Vector2(-way.x, -way.y).is_equal_approx(Vector2.from_angle(angle)):
				problem = "Wrong angle at %s kg with weight %s." % [kg, hanging]
	site.free()
	return problem


func test_the_beam_rocks_only_while_pumping_and_rests_after_sale() -> String:
	var site: BarrelSite = BarrelSite.build()
	var beam: Node3D = site.find_child("Beam", true, false)
	var state: Dictionary = _state()
	site.refresh(state, _well())
	var problem: String = ""
	if site.is_processing() or beam.position != Vector3(0, 1.5, 0):
		problem = "The idle beam should rest at the fork."
	state.pumping = true
	site.refresh(state, _well())
	site._process(0.75)
	if not site.is_processing() or not is_equal_approx(beam.rotation_degrees.z, 12.0):
		problem = "The beam should rise in a quarter cycle."
	state.reads = 20.0
	site.refresh(state, _well())
	site._process(1.5)
	if not is_equal_approx(beam.rotation_degrees.z, -12.0):
		problem = "A new reading must not reset the stroke."
	state.pumping = false
	site.refresh(state, _well())
	if site.is_processing() or not is_zero_approx(beam.rotation.z) or site._sold.visible:
		problem = "The stopped beam should be level."
	state.stage = "sold"
	site.refresh(state, _well())
	if not site.visible or not site._sold.visible or site.is_processing():
		problem = "The sold tank should stay with its tag and the pump at rest."
	site.refresh({}, {})
	if site.is_processing():
		problem = "The hidden site should do no work."
	site.free()
	return problem


func test_e_still_answers_at_a_done_well_after_sale() -> String:
	var well: Dictionary = _well()
	var at: Vector2 = Vector2(well.site[0], well.site[1])
	if not BarrelSite.use_at({}, at, {}).is_empty() or not BarrelSite.use_at({}, at, WellTests._state("drilling")).is_empty():
		return "No pump until the well is capped."
	var state: Dictionary = {}
	for job: String in ["setup", "pump"]:
		var use: Dictionary = BarrelSite.use_at(state, at + Vector2.RIGHT * WellRig.REACH_M, well)
		if use.get("barrel") != job or use.at != at or use.verb == "" or use.verb != BarrelCase.line("verb_" + job):
			return "Wrong use at the edge of reach: %s." % [use]
		if not BarrelSite.use_at(state, at + Vector2.RIGHT * (WellRig.REACH_M + 0.1), well).is_empty():
			return "Too far to work the pump."
		state = _state()
	state.stage = "sold"
	return "" if BarrelSite.use_at(state, at, well).get("barrel") == "pump" else "Return to the pad for another barrel."

extends RefCounted
## Measure the meshes after import and placement, including the two smaller copies in town.
const FRESH_MODELS_EACH_TEST := true
const BarrelTests: GDScript = preload("res://tests/test_barrel_site.gd")
const WellTests: GDScript = preload("res://tests/test_well_site.gd")
const DRAWN := "res://assets/voxels_cute/"
var _errors: Array[String] = []


func _check(ok: bool, what: String) -> void:
	if not ok and what not in _errors:
		_errors.append(what)


func _bounds(model: Node3D, root: Node3D, part: String = "*") -> AABB:
	var box := AABB()
	for mesh: MeshInstance3D in model.find_children(part, "MeshInstance3D", true, false):
		var b: AABB = BarrelTests._bounds(mesh, root)
		box = box.merge(b) if box.has_volume() else b
	_check(box.has_volume(), "No geometry for " + part)
	return box


func _model(piece: Node3D, file: String, unit: float = 0.05, index: int = 0) -> Node3D:
	var model := piece.get_child(index) as Node3D
	_check(model.scene_file_path == DRAWN + file + ".glb" and model.visible, file + " missing cute scene")
	_check(model.scale.is_equal_approx(Vector3.ONE * unit), file + " scale")
	var old := (load("res://assets/voxels/" + file + ".glb") as PackedScene).instantiate() as Node3D
	var box: AABB = _bounds(model, model)
	var before: AABB = _bounds(old, old)
	old.free()
	_check(before.grow(0.05 / unit).encloses(box) and (box.size - before.size).length() * unit < 0.05, file + " bounds")
	_check(absf(box.position.y - before.position.y) * unit < 0.002, file + " foot")
	var count: int = 0
	var paints: Dictionary[String, Material] = {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		count += mesh.mesh.get_faces().size() / 3
		for i: int in mesh.mesh.get_surface_count():
			var paint: Material = mesh.get_active_material(i)
			_check(paints.get(paint.resource_name, paint) == paint, file + " duplicate paint " + paint.resource_name)
			paints[paint.resource_name] = paint
	var limit: int = 6000 if file == "marmalade_rover" else 4000 if file == "barrel_tank" else 3000
	_check(count > 0 and count <= limit, "%s uses %d triangles" % [file, count])
	return model


func test_pipe_seats_meet_on_the_rig() -> String:
	_errors.clear()
	var site := WellSite.build()
	var derrick: Node3D = site.find_child("Derrick", true, false)
	var crown: float = _bounds(derrick, site._root, "crown").position.y
	var tie: float = _bounds(derrick, site._root, "tie").position.y
	var last: float = _bounds(derrick, site._root, "collar").end.y
	for n: int in range(1, 4):
		site.refresh(WellTests._state("drilling", n, n))
		# The string goes down the well as it grows. Each seat is the pipe's below.
		var seat := Vector3.UP * (site._pipes[0].position.y)
		_check(seat.y < WellSite.PLATE_SIZE.y + 0.03, "Pipes hang over the plate")
		for i: int in n:
			var pipe: Node3D = site._pipes[i]
			var model: Node3D = _model(pipe, "well_pipe")
			var box: AABB = _bounds(model, site._root)
			var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
			_check(pipe.visible and foot.distance_to(seat) < 0.03, "Pipe %d joint at %s, expected %s" % [i, foot, seat])
			_check((pipe.basis * model.basis.y).normalized().is_equal_approx(Vector3.UP), "Pipe %d turned" % i)
			seat = foot + Vector3.UP * box.size.y
		_check(absf(seat.y - site._pipes[0].position.y - n) < 0.03, "Pipe string height")
		_check(seat.y > last + 0.2 and seat.y < tie and seat.y < crown, "Top of %d pipes at %.2f: each stands higher, under the crown" % [n, seat.y])
		last = seat.y
	site.free()
	return ", ".join(_errors)


func test_the_rod_works_in_sight_above_the_pipes() -> String:
	_errors.clear()
	var paused: bool = GameClock.paused
	var reduced: bool = GameSettings.reduced_effects()
	GameClock.paused = false
	GameSettings.set_reduced_effects(false)
	var site := WellSite.build()
	var derrick: Node3D = site.find_child("Derrick", true, false)
	var tie: float = _bounds(derrick, site._root, "tie").position.y
	var crown: AABB = _bounds(derrick, site._root, "crown")
	var bore: float = 1.45 * 0.05
	for n: int in 3:
		site.refresh(WellTests._state("drilling", n, n))
		var up: float = _bounds(site._rod, site._root, "Grip").position.y
		for run: bool in [true, false]:
			var what: String = "%d pipes, %s: " % [n, "running" if run else "drilled"]
			site.refresh(WellTests._state("drilling", n, n if run else n + 1), {}, {"run": run, "dial": 0.0})
			var top: float = _bounds(derrick, site._root, "collar").end.y
			for i: int in n:
				top = maxf(top, _bounds(site._pipes[i], site._root).end.y)
			var grip: AABB = _bounds(site._rod, site._root, "Grip")
			var bar: AABB = _bounds(site._rod, site._root, "Bar")
			_check(site._rod.is_visible() and grip.position.y > top + 0.03 and grip.end.y < tie, what + "grip out of sight")
			_check(up - grip.position.y > 0.1, what + "no drop to see")
			var kelly: AABB = _bounds(site._rod, site._root, "Kelly")
			_check(kelly.end.y > crown.position.y and kelly.end.y < crown.end.y - 0.1, what + "rod leaves the crown")
			_check(_bounds(site._rod, site._root, "Stem").size.x * 0.5 < bore, what + "stem wider than the bore")
			_check(site._auger.visible == (n == 0), what + "the auger shows only before the first pipe")
			# Nothing of the derrick's own string may hide it.
			for part: String in ["rod", "bit"]:
				var own: MeshInstance3D = derrick.find_child(part, true, false)
				_check(not own.visible or bar.position.y > _bounds(own.get_parent(), site._root, part).end.y, what + "hidden by the derrick's " + part)
			if run:
				var was: Basis = site._rod.basis
				site._process(0.1)
				_check(not site._rod.basis.is_equal_approx(was), what + "doesn't turn")
				_check(n > 0 or site._auger.visible and is_equal_approx(site._auger.rotation.y, site._rod.rotation.y), "The auger turns with it")
	site.free()
	GameClock.paused = paused
	GameSettings.set_reduced_effects(reduced)
	return ", ".join(_errors)


func test_beam_pivot_and_barrel_fittings() -> String:
	_errors.clear()
	var site := BarrelSite.build()
	var pump := site.get_node("Pad/Pump") as Node3D
	var tank := site.get_node("Pad/Tank") as Node3D
	var motor: Node3D = _model(pump, "barrel_pump")
	var vessel: Node3D = _model(tank, "barrel_tank")
	var arm: Node3D = _model(site._beam, "barrel_beam")
	var bell: Node3D = _model(site._weight, "barrel_weight")
	var bay := BuyingMeter.build()
	var spare := bay.get_node("Bay/Weight") as Node3D
	_model(spare, "barrel_weight")
	_check(spare.position == ClaimPatch.ground(BuyingMeter.WEIGHT_AT), "Spare weight off ground")
	var paused: bool = GameClock.paused
	var reduced: bool = GameSettings.reduced_effects()
	GameClock.paused = false
	GameSettings.set_reduced_effects(false)
	var state: Dictionary = BarrelTests._state()
	for kg: float in [0.0, 120.0, 400.0, 480.0]:
		for mode: String in ["loose", "weigh", "pump", "stop", "sold"]:
			state.stage = "sold" if mode == "sold" else "set"
			state.pumping = mode == "pump"
			state.weight = mode == "weigh"
			state.reads = kg
			state.weight_reads = 50.0
			site.refresh(state, BarrelTests._well())
			_check(site._sold.visible == (mode == "sold"), "Sale tag state")
			for step: int in (4 if state.pumping else 1):
				if state.pumping:
					site._process(BarrelSite.PERIOD_S / 4)
				var pin: Vector3 = _bounds(arm, pump, "journal").get_center()
				_check(pin.distance_to(_bounds(motor, pump, "bearing").get_center()) < 0.002, "Beam off bearing")
				var tilt: float = [12.0, 0.0, -12.0, 0.0][step] if state.pumping else 0.0
				_check(absf(site._beam.rotation_degrees.z - tilt) < 0.01, "Stroke at " + mode)
			_check(absf(_bounds(motor, site._root).position.y - 0.62) < 0.002, "Pump off cap")
			_check(absf(_bounds(vessel, site._root).position.y - WellSite.PLATE_SIZE.y) < 0.002, "Tank off plate")
			var dial: AABB = _bounds(vessel, tank, "dial")
			var face := Vector3(dial.get_center().x, dial.get_center().y, dial.position.z)
			_check(face.distance_to(BarrelSite.DIAL_AT) < 0.002 and site._needle.position.z < face.z, "Dial centre")
			var reading: float = kg + (50.0 if state.weight else 0.0)
			_check(absf(angle_difference(site._needle.rotation.z, BarrelSite.needle_roll(reading))) < 0.0001, "Needle reading")
			_check(_bounds(vessel, tank, "bezel").grow(0.02).has_point((tank.get_node("Full") as Label3D).position), "Full label")
			_check(_bounds(vessel, tank, "tank").grow(0.07).has_point(site._sold.position), "Sold label")
			_check(_bounds(bell, site._weight, "stamp").grow(0.01).has_point((site._weight.get_node("Stamp") as Label3D).position), "Weight label")
			var ring: Vector3 = _bounds(bell, site._root, "ring").get_center()
			if not state.weight:
				_check(absf(_bounds(bell, site._root).position.y) < 0.002, "Loose weight off floor")
			var bars: Array[MeshInstance3D] = []
			for child: Node in site._root.get_children():
				if child is MeshInstance3D and child.mesh is CylinderMesh:
					bars.append(child)
			_check(bars.size() == 6, "Missing tubing")
			if bars.size() == 6:
				_check(not state.weight or (bars[1].transform * bars[1].get_aabb()).has_point(ring), "Ring off crook")
				_check(_bounds(vessel, site._root, "hook").intersects(bars[0].transform * bars[0].get_aabb()), "Hook")
				_check(_bounds(motor, site._root, "elbow").intersects(bars[2].transform * bars[2].get_aabb()), "Outlet")
				_check(_bounds(vessel, site._root, "filler").intersects(bars[5].transform * bars[5].get_aabb()), "Filler")
				for i: int in [0, 2, 3, 4]:
					_check((bars[i].transform * bars[i].get_aabb()).intersects(bars[i+1].transform * bars[i+1].get_aabb()), "Tube joint")
	GameClock.paused = paused
	GameSettings.set_reduced_effects(reduced)
	bay.free()
	site.free()
	return ", ".join(_errors)


func test_motion_rests() -> String:
	_errors.clear()
	var site := BarrelSite.build()
	var well := WellSite.build()
	var state: Dictionary = BarrelTests._state()
	state.pumping = true
	site.refresh(state, BarrelTests._well())
	well.refresh(WellTests._state("drilling"), {}, {"run": true, "dial": 0.0})
	var paused: bool = GameClock.paused
	var reduced: bool = GameSettings.reduced_effects()
	for pause: bool in [true, false]:
		GameClock.paused = pause
		GameSettings.set_reduced_effects(not pause)
		site._process(0.75)
		well._process(0.75)
		_check(is_zero_approx(site._phase) and is_zero_approx(well._rod.rotation.y), "Movement during rest")
	# And begun mid-stroke: a pause holds it there, reduced effects bring it level.
	GameClock.paused = false
	GameSettings.set_reduced_effects(false)
	site._process(BarrelSite.PERIOD_S / 4)
	well._process(0.1)
	var tilt: float = site._beam.rotation.z
	var turn: float = well._rod.rotation.y
	_check(absf(tilt) > 0.1 and turn > 0.1, "Not mid-stroke")
	GameClock.paused = true
	site._process(0.3)
	well._process(0.3)
	_check(site._beam.rotation.z == tilt and well._rod.rotation.y == turn, "Moved while paused mid-stroke")
	GameClock.paused = false
	GameSettings.set_reduced_effects(true)
	site._process(0.3)
	well._process(0.3)
	_check(is_zero_approx(site._beam.rotation.z) and is_zero_approx(site._phase), "Beam froze tilted")
	_check(well._rod.rotation.y == turn, "Rod turned with reduced effects")
	GameSettings.set_reduced_effects(reduced)
	GameClock.paused = paused
	site.free()
	well.free()
	return ", ".join(_errors)


func test_patch_and_town_share_the_rover() -> String:
	_errors.clear()
	var patch := ClaimPatch.build()
	var town := WonkyColony.new()
	var roz := patch.get_node("RozRover") as Node3D
	var here: Node3D = _model(roz, "marmalade_rover", 0.1)
	var there: Node3D = _model(town.props.rover, "marmalade_rover", WonkyColony.ROVER_HALF_M / 30, 1)
	_check(roz.position == ClaimPatch.ground(ClaimCase.ROVER_AT), "Patch ground")
	_check(here.basis.is_equal_approx(ClaimPatch.lean(ClaimCase.ROVER_AT, 3.0).scaled(Vector3.ONE * 0.1)), "Wax slope")
	for mesh: MeshInstance3D in there.find_children("*", "MeshInstance3D", true, false):
		_check(mesh.visible == (str(mesh.name) not in WonkyColony.NOT_OURS), "Town " + str(mesh.name))
		_check(mesh.mesh == (here.find_child(str(mesh.name), true, false) as MeshInstance3D).mesh, "Rover mesh changed")
	_check(absf(_bounds(there, town.props.rover, "tyres").position.y) < 0.002, "Floating tyres")
	var wax := here.find_child("wax", true, false) as MeshInstance3D
	var laid: Transform3D = roz.transform * here.transform * wax.transform
	for v: Vector3 in wax.mesh.get_faces():
		if v.y < 0.02:
			var at: Vector3 = laid * v
			_check(absf(at.y - ClaimPatch.ground(Vector2(at.x, at.z)).y) < 0.03, "Puddle's edge off the ground")
	var mark := patch.get_node("SightingMark") as Node3D
	var target: Node3D = _model(mark, "sighting_mark")
	_check(mark.position == ClaimPatch.ground(ClaimCase.MARK_AT), "Mark moved")
	var paint: AABB = _bounds(target, mark, "arrow")
	_check(absf(paint.get_center().x) < 0.001 and absf(paint.end.y - 0.05) < 0.001 and absf(paint.position.z + 1) < 0.001, "Aim paint")
	var plate: AABB = _bounds(target, mark, "plate")
	var face := Vector3(plate.get_center().x, plate.get_center().y, plate.end.z)
	_check(face.distance_to(Vector3(1.15, 0.875, -1.35)) < 0.001, "Bearing face")
	_check((mark.get_node("MarkText") as Label3D).position.distance_to(face + Vector3.BACK * 0.02) < 0.001, "Bearing text")
	town.free()
	patch.free()
	return ", ".join(_errors)


func _door_fit(model: Node3D, slide: float) -> void:
	var panel: AABB = _bounds(model, model, "panel")
	var frame: AABB = _bounds(model, model, "frame")
	_check(absf(panel.position.x + 9 - slide) < 0.02 and absf(panel.size.x - 19) < 0.01, "Door width or travel")
	_check(absf(panel.position.y - 3) < 0.01 and absf(panel.end.y - 27) < 0.01, "Door misses track")
	_check(panel.end.z < frame.position.z and panel.end.x > 9.9 and panel.position.x < 10, "Door catches jamb or leaves rail")
	_check(panel.grow(2).intersects(_bounds(model, model, "thermometer")), "Thermometer left behind")


func test_the_room_and_both_benches() -> String:
	_errors.clear()
	var tree := Engine.get_main_loop() as SceneTree
	var area: String = WalkAreaScene.area_id
	var cell: Vector2i = WalkAreaScene.arrive_cell
	var was: Dictionary = GameState.maybe_state
	var ending: String = GameState.maybe_ending
	GameState.maybe_state = MaybeCase.clean()
	for episode: Dictionary in MaybeCase.episodes():
		GameState.maybe_state.solved.append(episode.id)
	GameState.maybe_ending = "lesson"
	WalkAreaScene.area_id = MaybeShed.ID
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	tree.root.add_child(scene)
	var room := scene.find_child("MaybeRoom", true, false) as MaybeRoom
	var machines: Dictionary[String, Node3D] = {"cannon": room._cannon, "chute": room._chute, "heater": room._heater,
		"choir": room._choir, "door": room._noon_door, "scale": room._duel_scale}
	for key: String in machines:
		var machine: Node3D = machines[key]
		var model: Node3D = _model(machine, "maybe_" + key)
		_check(machine.visible and absf(_bounds(model, room).position.y) < 0.002, key + " off floor")
		if key == "door":
			_door_fit(model, 0)
		if key == "scale":
			var face: AABB = _bounds(model, model, "dial")
			_check(face.end.is_equal_approx(Vector3(8, 32, 8)) and _bounds(model, model, "needle").position.z < face.position.z, "Duel pointer")
		if key == "choir":
			_check(absf(_bounds(model, machine, "cushion").end.y - MaybeRoom.CUSHION.y) < 0.001, "Soloist seat")
	var old: Node3D = _model(room._old_thermometer, "maybe_old_thermometer", 0.025)
	_check(room._old_thermometer.transform == MaybeRoom.ON_SHELF and _bounds(old, old, "gap").get_center().y == 13, "Broken thread")
	_model(room._kettle, "maybe_kettle", 0.025)
	var bench := room._kettle.get_parent() as Node3D
	var meter: Node3D = _model(bench, "field_meter_fm3", 0.025, 3)
	_check(meter.position == Vector3(0.35, 0.9, 0.3) and is_equal_approx(room._kettle.position.y, 0.9), "Bench top")
	scene.free()
	WalkAreaScene.area_id = area
	WalkAreaScene.arrive_cell = cell
	GameState.maybe_state = was
	GameState.maybe_ending = ending
	var bay := BuyingMeter.build()
	var scale := bay.get_node("Bay/BramScale") as Node3D
	_model(scale, "maybe_scale")
	_check(scale.position == ClaimPatch.ground(BuyingMeter.SCALE_AT), "Bram's scale")
	bay.free()
	var gift := StationGiftModel.of(StationGifts.parts("east_shelter")[0])
	tree.root.add_child(gift)
	var shelf := gift.find_children("*", "ModelSlot", true, false)[0] as ModelSlot
	_model(shelf, "maybe_kettle", 0.028)
	_check(is_equal_approx(shelf.position.y, 0.88), "Shelter shelf")
	gift.free()
	return ", ".join(_errors)


func test_sliding_leaf_and_rover_rest() -> String:
	_errors.clear()
	var town := WonkyColony.new()
	var model: Node3D = _model(town.props.door, "maybe_door", WonkyColony.DOOR_VOXEL_M, 1)
	var paused: bool = GameClock.paused
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	GameClock.paused = false
	town._look_left_s = 30
	for near: bool in [false, true, false]:
		town._somebody_near = near
		town._process(1)
		_door_fit(model, WonkyColony.LEAF_M / WonkyColony.DOOR_VOXEL_M if near else 0.0)
	for pause: bool in [true, false]:
		GameClock.paused = pause
		GameSettings.set_reduced_effects(not pause)
		town._process(0)
		var truck: Transform3D = town.props.rover.transform
		town._somebody_near = true
		town._process(1)
		_check(town.props.rover.transform == truck and is_zero_approx(town._open_m), "Town kept moving")
	GameClock.paused = paused
	GameSettings.set_reduced_effects(reduced)
	town.free()
	return ", ".join(_errors)


## Where every part of a door's model is, by name.
func _parts(door: Node3D) -> Dictionary[String, Vector3]:
	var out: Dictionary[String, Vector3] = {}
	for mesh: MeshInstance3D in door.get_child(1).find_children("*", "MeshInstance3D", true, false):
		out[str(mesh.name)] = _bounds(mesh.get_parent(), door, str(mesh.name)).get_center()
	return out


## Only the frame, its feet and its rail stay: read off the model, not off the list of what slides.
func _all_slid(door: Node3D, shut: Dictionary[String, Vector3], by: float, who: String) -> void:
	var now: Dictionary[String, Vector3] = _parts(door)
	_check(now.size() == 10, who + " door's parts: %d" % now.size())
	for part: String in now:
		var want: float = 0.0 if part in ["frame", "feet", "rail"] else by
		_check(now[part].distance_to(shut[part] + Vector3(want, 0, 0)) < 0.002, "%s door: %s moved %s" % [who, part, now[part] - shut[part]])


func test_the_whole_leaf_slides_for_both_and_holds_mid_way() -> String:
	_errors.clear()
	var paused: bool = GameClock.paused
	var reduced: bool = GameSettings.reduced_effects()
	GameClock.paused = false
	GameSettings.set_reduced_effects(false)
	var town := WonkyColony.new()
	var after: OnBehalfProps = town.after
	var door: Node3D = town.props.door
	var rover: Node3D = town.props.rover
	var shut: Dictionary[String, Vector3] = _parts(door)
	town._look_left_s = 99.0
	after._look_left_s = 99.0
	town._somebody_near = true
	town._process(5.0)
	_all_slid(door, shut, WonkyColony.LEAF_M, "Wonky")
	town._somebody_near = false
	town._process(5.0)
	_all_slid(door, shut, 0.0, "Wonky")
	after._near = true
	after._process(5.0)
	_all_slid(door, shut, -WonkyColony.LEAF_M, "Repaired")
	after._near = false
	after._process(0.4)
	# Mid-way, with the flag up: a pause holds all of it, reduced effects put it to rest.
	after.flag.visible = true
	after._process(0.1)
	var part_open: float = after._open_m
	var was: Array[Transform3D] = [rover.transform, after.flag.transform]
	_check(part_open > 0.1 and part_open < 1.0 and after.flag.rotation.y != 0.0, "Not mid-way")
	GameClock.paused = true
	after._process(0.3)
	_all_slid(door, shut, -part_open, "Paused")
	_check(rover.transform == was[0] and after.flag.transform == was[1], "Rover or flag moved while paused")
	GameClock.paused = false
	GameSettings.set_reduced_effects(true)
	after._process(0.3)
	_all_slid(door, shut, 0.0, "Still")
	_check(after.flag.rotation.y == 0.0 and rover.position.is_equal_approx(ClaimPatch.ground(WonkyColony.ROVER_AT)), "Rover or flag not at rest")
	town.free()
	GameClock.paused = paused
	GameSettings.set_reduced_effects(reduced)
	return ", ".join(_errors)

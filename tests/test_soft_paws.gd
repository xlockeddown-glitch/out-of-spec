extends RefCounted

const Paws := preload("res://scripts/world/soft_paws.gd")
const KINDS: Array[String] = ["hen", "goat", "rabbit"]


func test_parts_budget_and_family_resemblance() -> String:
	var stage := Node3D.new()
	var problem := _parts(stage)
	stage.free()
	return problem


func _parts(stage: Node3D) -> String:
	for kind: String in KINDS:
		var spec := GameState.animal_group("dome_" + kind)
		var first := Paws.new(kind, spec.model_scale)
		stage.add_child(first)
		if first.eyes.size() != 2 or first.ears.size() != (0 if kind == "hen" else 2):
			return kind + " is missing pieces of its face."
		if first.feet.size() != (2 if kind == "hen" else 4) or first.head.position.z >= 0:
			return kind + " needs feet or a head at the front."
		var triangles := 0
		for part: MeshInstance3D in first.find_children("*", "MeshInstance3D", true, false):
			triangles += part.mesh.get_faces().size() / 3
			if part.mesh.surface_get_material(0) != first.body.mesh.surface_get_material(0):
				return kind + " has an unshared coat."
		print(kind, " triangles ", triangles)
		if triangles > 2500 or triangles < 500:
			return "Unexpected triangle count for " + kind
		var sizes: Array[float] = []
		for i: int in int(spec.group_size):
			var one := Paws.new(kind, spec.model_scale, i)
			var two := Paws.new(kind, spec.model_scale, i)
			stage.add_child(one)
			stage.add_child(two)
			if one.scale != two.scale or one.scale.x in sizes or one.body.mesh != two.body.mesh:
				return kind + " has no stable differences."
			if one.head.mesh != first.head.mesh or one.feet[0].mesh != first.feet[0].mesh:
				return kind + " did not share its parts."
			sizes.append(one.scale.x)
	return ""


func test_nose_leads_walk_turn_and_flight() -> String:
	var farm := WildAnimals.new()
	GameState.get_tree().root.add_child(farm)
	var problem := ""
	for kind: String in KINDS:
		var entry: Dictionary = farm._groups["dome_" + kind].animals[0]
		if problem.is_empty():
			problem = _path(farm, entry)
	farm.free()
	return problem


func _path(farm: WildAnimals, entry: Dictionary) -> String:
	var rig: Paws = entry.visual
	var node: Node3D = entry.node
	node.position = Vector3.ZERO
	node.rotation.y = 0
	for way: Vector2 in [Vector2.UP, Vector2(0.2, 1).normalized(), Vector2.DOWN.rotated(PI)]:
		var fleeing := way.y < -0.9 and node.position != Vector3.ZERO
		var start := node.position
		for frame: int in 240:
			var before := node.position
			var yaw := node.rotation.y
			farm._walk(entry, way * 5, fleeing, 1.0 / 60, Vector2.INF)
			var travel := node.position - before
			var turn := absf(angle_difference(yaw, node.rotation.y))
			if turn > (0.251 if fleeing else 0.101):
				return rig.kind + " skipped the turn."
			if travel.length() > 0.0001:
				var nose := -rig.head.global_basis.z
				if Vector2(nose.x, nose.z).normalized().dot(way) < 0.999 or travel.normalized().dot(-node.basis.z) < 0.999:
					return rig.kind + " went tail first on frame " + str(frame)
		if node.position.distance_to(start) < (5.0 if fleeing else 1.9):
			return rig.kind + " took too long to set off."
	return ""


func test_planted_feet_hold_the_ground() -> String:
	var farm := WildAnimals.new()
	GameState.get_tree().root.add_child(farm)
	var problem := ""
	for kind: String in KINDS:
		if problem.is_empty():
			problem = _feet(farm, farm._groups["dome_" + kind].animals[0])
	farm.free()
	return problem


func _feet(farm: WildAnimals, entry: Dictionary) -> String:
	var rig: Paws = entry.visual
	entry.node.position = Vector3.ZERO
	entry.node.rotation = Vector3.ZERO
	var previous: Array[Vector3] = []
	var raised: Dictionary = {}
	var rests := 0
	for frame: int in 360:
		farm._walk(entry, Vector2.UP * 10, frame >= 180, 1.0 / 90, Vector2.INF)
		var planted := 0
		for i: int in rig.feet.size():
			var foot := rig.feet[i]
			var sole := foot.global_transform * (Vector3.UP * foot.mesh.get_aabb().position.y)
			if sole.y < -0.0001:
				return rig.kind + " stepped through the ground."
			if sole.y <= 0.0001:
				planted += 1
				if frame > 0 and previous[i].y <= 0.0001 and previous[i].distance_to(sole) > 0.0001:
					return rig.kind + " slid a planted foot on frame " + str(frame)
			else:
				raised[i] = true
			if frame == 0:
				previous.append(sole)
			previous[i] = sole
		if planted == 0 and rig.kind != "rabbit":
			return rig.kind + " floated."
		if planted == 4:
			rests += 1
	if raised.size() != rig.feet.size() or (rig.kind == "rabbit" and rests < 20):
		return rig.kind + " missed a step or a rest."
	for frame: int in 60:
		farm._walk(entry, Vector2.ZERO, false, 0.016, Vector2.INF)
	for i: int in rig.feet.size():
		if rig.feet[i].position != rig.stance[i] or not is_zero_approx(rig.position.y):
			return rig.kind + " never settled."
	return ""


func test_attention_feed_pause_and_culling() -> String:
	return _on_farm(_attention)


func _attention(farm: WildAnimals) -> String:
	var group: Dictionary = farm._groups.dome_hen
	var rig: Paws = group.animals[0].visual
	var old: Dictionary = GameState.animal_groups.duplicate(true)
	GameState.animal_groups.dome_hen = GameState._default_animal_state()
	farm.refresh_markers()
	GameState.animal_groups.dome_hen.fed_today = true
	GameState.animals_changed.emit()
	GameState.animal_groups = old
	rig.advance(0.19, 0, 0.5, true)
	if rig.position.y < 0.14 or rig.head.rotation.x < 0.25 or rig.head.rotation.y < 0.3:
		return "Missed the feed hop or the look up."
	var age := rig.age
	var held := GameClock.paused
	GameClock.paused = true
	farm._process(0.1)
	GameClock.paused = held
	if age != rig.age or rig.position.y < 0.14:
		return "The pause changed a pose."
	farm._reload()
	if rig.joy != 0 or rig.position.y != 0:
		return "A loaded farm remembered a hop."
	group.spot_pos = Vector3.ONE * 200
	farm._process(0.1)
	if age != rig.age:
		return "A distant group animated."
	group.spot_pos = Vector3.ZERO
	farm.hide()
	farm._process(0.1)
	if age != rig.age:
		return "A hidden group animated."
	farm.show()
	farm._process(0.1)
	return "" if rig.age > age else "The visible group never woke up."


func test_same_animal_on_walks_at_home_and_in_the_comic() -> String:
	var stage := Node3D.new()
	GameState.get_tree().root.add_child(stage)
	var problem := _places(stage)
	stage.free()
	return problem


func _places(stage: Node3D) -> String:
	var farm := WildAnimals.new()
	stage.add_child(farm)
	var bed := PetsAtHome.make("decor_pet_bed")
	stage.add_child(bed)
	for kind: String in KINDS:
		var group: Dictionary = farm._groups["dome_" + kind]
		var pet := PetFollower.model(kind)
		stage.add_child(pet)
		if not pet is Paws or pet.kind != kind:
			return "Old follower for " + kind
		for entry: Dictionary in group.animals:
			if not entry.node.get_child(0) is Paws or entry.visual.head.mesh != pet.head.mesh:
				return "Wrong farm drawing for " + kind
		bed._lay(kind, DecorLookFurniture.PET_SPOTS.decor_pet_bed[0])
		var lying := bed.get_child(-1).get_child(0)
		if not lying is Paws or lying.head.mesh != pet.head.mesh or lying.eyes[0].scale.y > 0.2:
			return "Wrong sleeper for " + kind
		var mesh: ArrayMesh = MeetingsView.Models.model(Callable(MeetingsView.Models, kind))
		var kit := RoundKit.new()
		Paws.Art.whole(kit, kind)
		if mesh.get_faces() != kit.mesh().get_faces():
			return "Wrong meeting drawing for " + kind
		for folder: String in ["voxels", "voxels_cute"]:
			if FileAccess.file_exists("res://assets/%s/dome_%s.glb" % [folder, kind]):
				return "Left the old drawing for " + kind
	var patch := ComicPatch.new()
	patch._stage = Node3D.new()
	patch.add_child(patch._stage)
	patch._add_things()
	var goat := patch._stage.get_node_or_null("Goat")
	var correct: bool = goat is Paws and goat.kind == "goat"
	patch.walker.free()
	patch._hud.free()
	patch.free()
	return "" if correct else "The comic goat was left behind."


## Runs a check at noon, with the clock going and the local player on foot, then puts everything back.
func _on_farm(check: Callable) -> String:
	var own := GameState.local_player_id
	var days := GameClock.elapsed_days
	var held := GameClock.paused
	var pace := GameClock.seconds_per_day
	var out: Dictionary = CoopWalkers.out.duplicate()
	var zones: Dictionary = CoopWalkers.in_zone.duplicate()
	var groups: Dictionary = GameState.animal_groups.duplicate(true)
	var dug := GameState.dug.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 12)
	GameClock.paused = false
	GameClock.seconds_per_day = 600
	CoopWalkers.in_zone.erase(own)
	GameState.dug.clear()
	_stand(Vector2.ZERO)
	var farm := WildAnimals.new()
	GameState.get_tree().root.add_child(farm)
	farm.set_process(false)
	farm._rng.seed = 768
	var problem: String = check.call(farm)
	farm.free()
	GameState.dug.assign(dug)
	GameState.animal_groups = groups
	CoopWalkers.in_zone.assign(zones)
	CoopWalkers.out.assign(out)
	GameClock.seconds_per_day = pace
	GameClock.paused = held
	GameClock.elapsed_days = days
	return problem


func _stand(at: Vector2) -> void:
	CoopWalkers.out[GameState.local_player_id] = [at.x, 0.0, at.y, 0.0, 0.0]


func _trust(kind: String, trust: int) -> void:
	var state: Dictionary = GameState._default_animal_state()
	state.trust = trust
	GameState.animal_groups["dome_" + kind] = state


func _flat(node: Node3D) -> Vector2:
	return Vector2(node.position.x, node.position.z)


## Runs the farm's own loop. Anything but nose first is a problem.
func _drive(farm: WildAnimals, entry: Dictionary, seconds: float, tally: Dictionary = {}) -> String:
	var node: Node3D = entry.node
	for frame: int in int(seconds * 60):
		var before := _flat(node)
		var yaw := node.rotation.y
		farm._process(1.0 / 60)
		var travel := _flat(node) - before
		var nose := Vector2(-node.basis.z.x, -node.basis.z.z)
		if travel.length() > 0.0002 and travel.normalized().dot(nose) < 0.999:
			return "%s slid at frame %d" % [entry.visual.kind, frame]
		tally.path = tally.get("path", 0.0) + travel.length()
		tally.turn = tally.get("turn", 0.0) + absf(angle_difference(yaw, node.rotation.y))
	return ""


## Leaves one animal of the kind, placed and aimed relative to its feeding spot.
func _only(farm: WildAnimals, kind: String, at: Vector2, target: Vector2) -> Dictionary:
	var group: Dictionary = farm._groups["dome_" + kind]
	while group.animals.size() > 1:
		group.animals.pop_back()
	var entry: Dictionary = group.animals[0]
	var spot := Vector2(group.spot_pos.x, group.spot_pos.z)
	entry.node.position = Vector3(spot.x + at.x, 0, spot.y + at.y)
	entry.target = spot + target
	return entry


func test_shy_animals_do_not_dither_at_the_edge_of_their_fear() -> String:
	return _on_farm(_dither)


func _dither(farm: WildAnimals) -> String:
	for kind: String in KINDS:
		_trust(kind, 0)
		# Its next spot is beside a player who stands still.
		var entry := _only(farm, kind, Vector2(0.6, 0), Vector2(2.5, 0))
		var spot := _flat(entry.node) - Vector2(0.6, 0)
		var player := spot + Vector2(6, 0)
		_stand(player)
		for second: int in 40:
			var tally := {}
			var problem := _drive(farm, entry, 1, tally)
			if problem != "":
				return problem
			if _flat(entry.node).distance_to(player) < 4.99:
				return kind + " walked up to someone it fears."
			if tally.turn > 4.5:
				return kind + " kept turning round."
		# Step just inside its shy radius: it should get well clear, not hover at 5 m.
		entry = _only(farm, kind, Vector2(1.1, 0), Vector2(1.1, 0))
		entry.fleeing = false
		var problem := _drive(farm, entry, 0.1)
		if problem != "" or not entry.fleeing:
			return problem if problem != "" else kind + " was not startled."
		var frames := 0
		while entry.fleeing and frames < 600:
			problem = _drive(farm, entry, 1.0 / 60 + 0.0001)
			frames += 1
			if problem != "":
				return problem
		if _flat(entry.node).distance_to(player) < 5.9:
			return kind + " calmed down too close and would dither."
	return ""


func test_cornered_animals_slip_along_the_edge() -> String:
	return _on_farm(_cornered)


func _cornered(farm: WildAnimals) -> String:
	for kind: String in KINDS:
		_trust(kind, 0)
		for start: float in [0.0, 0.7]:
			var at := Vector2(5.49, 0)
			var entry := _only(farm, kind, at, at)
			var spot := _flat(entry.node) - at
			entry.fleeing = false
			entry.visual.reset()
			var tally := {}
			# Walk from the middle right up to where it stood.
			for step: int in 60:
				_stand(spot + Vector2(1 + step * 0.06, start))
				var problem := _drive(farm, entry, 1.0 / 60 + 0.0001, tally)
				if problem != "":
					return problem
				if _flat(entry.node).distance_to(spot) > 5.51:
					return kind + " left home."
			if tally.path < 0.5:
				return kind + " stood still while the player walked up."
			var problem := _drive(farm, entry, 10, tally)
			if problem != "":
				return problem
			if _flat(entry.node).distance_to(spot + Vector2(4.54, start)) < 5.0:
				return kind + " never got away."
			if tally.turn > 12:
				return kind + " jittered along the edge."
		# With the player in the middle nowhere is better, so it waits.
		var still := _only(farm, kind, Vector2(5.45, 0), Vector2(5.45, 0))
		_stand(_flat(still.node) - Vector2(5.2, 0))
		still.fleeing = true
		_drive(farm, still, 2)
		var rest := {}
		_drive(farm, still, 3, rest)
		if rest.path > 0.001 or rest.turn > 0.001:
			return kind + " fidgeted at the edge."
	return ""


func test_tame_animals_wander_nose_first() -> String:
	return _on_farm(_wander)


func _wander(farm: WildAnimals) -> String:
	for kind: String in KINDS:
		_trust(kind, 3)
		var entry := _only(farm, kind, Vector2.ZERO, Vector2(2, 1))
		var spot := _flat(entry.node)
		_stand(spot + Vector2(1, 0))
		var tally := {}
		for second: int in 60:
			var problem := _drive(farm, entry, 1, tally)
			if problem != "":
				return problem
			if _flat(entry.node).distance_to(spot) > 3.8:
				return kind + " wandered off."
		if tally.path < 5:
			return kind + " hardly moved."
	return ""


func test_a_turn_in_mid_bound_lands_smoothly() -> String:
	return _on_farm(_mid_bound)


func _mid_bound(farm: WildAnimals) -> String:
	var entry := _only(farm, "rabbit", Vector2.ZERO, Vector2.ZERO)
	var rig: Paws = entry.visual
	entry.node.rotation.y = 0
	for way: Vector2 in [Vector2.DOWN, Vector2.ZERO]:
		rig.reset()
		entry.node.rotation.y = 0
		for frame: int in 60:
			farm._walk(entry, Vector2.UP * 5, true, 1.0 / 60, Vector2.INF)
			if rig.position.y > 0.12:
				break
		if rig.position.y <= 0.12:
			return "The rabbit never left the ground."
		var landed := false
		for frame: int in 14:
			var high := rig.position.y
			var foot := rig.feet[0].position
			farm._walk(entry, way * 5, false, 1.0 / 60, Vector2.INF)
			if absf(rig.position.y - high) > 0.045 or rig.feet[0].position.distance_to(foot) > 0.4:
				return "The rabbit dropped out of the air."
			landed = landed or rig.position.y < 0.001
		if not landed:
			return "The rabbit hung in the air."
	return ""


func test_hidden_feed_hops_are_forgotten_and_culled_animals_hold_still() -> String:
	return _on_farm(_culled)


func _culled(farm: WildAnimals) -> String:
	_trust("hen", 3)
	var entry := _only(farm, "hen", Vector2.ZERO, Vector2.ZERO)
	var rig: Paws = entry.visual
	var spot: Vector3 = entry.node.position
	_stand(Vector2(spot.x, spot.z + 4))
	var before := farm.get_viewport().get_camera_3d()
	var camera := Camera3D.new()
	farm.add_child(camera)
	camera.position = spot + Vector3(0, 1, 4)
	camera.rotation.y = PI
	camera.make_current()
	var problem := _look_away(farm, rig, camera)
	camera.free()
	if before != null:
		before.make_current()
	return problem


func _look_away(farm: WildAnimals, rig: Paws, camera: Camera3D) -> String:
	var age := rig.age
	GameState.animal_groups.dome_hen.fed_today = false
	farm.refresh_markers()
	GameState.animal_groups.dome_hen.fed_today = true
	farm.refresh_markers()
	if rig.joy <= 0:
		return "Feed gave no hop."
	farm._process(0.05)
	if rig.age != age:
		return "An animal off camera kept moving."
	camera.rotation.y = 0
	farm._process(0.05)
	if rig.age <= age or rig.position.y > 0.001:
		return "A feed hop played late, or the animal in view never moved."
	# The same goes for a group too far away and for a farm nobody is on.
	var spot: Vector3 = farm._groups.dome_hen.spot_pos
	rig.joy = 0.38
	farm._groups.dome_hen.spot_pos = Vector3.ONE * 200
	farm._process(0.05)
	farm._groups.dome_hen.spot_pos = spot
	if rig.joy > 0:
		return "A distant group saved its hop."
	rig.joy = 0.38
	farm.hide()
	farm._process(0.05)
	farm.show()
	return "" if rig.joy == 0 else "A hidden farm saved its hop."


func test_animals_sleep_at_night_and_wake_reset() -> String:
	return _on_farm(_night)


func _night(farm: WildAnimals) -> String:
	var entry := _only(farm, "rabbit", Vector2.ZERO, Vector2(3, 0))
	var rig: Paws = entry.visual
	for frame: int in 60:
		farm._walk(entry, Vector2.UP * 5, true, 1.0 / 60, Vector2.INF)
		if rig.position.y > 0.1:
			break
	farm._process(0.016)
	if not rig.visible:
		return "Asleep at noon."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 23)
	farm._process(0.016)
	if rig.visible or rig.position.y != 0 or rig.feet[0].position != rig.stance[0]:
		return "Night left an animal out or in mid-air."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 12)
	farm._process(0.016)
	return "" if rig.visible and rig.position.y < 0.05 else "Morning did not bring it back rested."


func test_feet_stand_on_dug_ground() -> String:
	return _on_farm(_dug)


func _dug(farm: WildAnimals) -> String:
	for kind: String in KINDS:
		var entry := _only(farm, kind, Vector2.ZERO, Vector2.ZERO)
		var rig: Paws = entry.visual
		var cell := Terrain.cell_at(_flat(entry.node))
		GameState.dug[cell] = 2
		var at := (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
		var lowest := INF
		var highest := -INF
		for corner: Vector2 in [Vector2(1.4, 0), Vector2(-1.4, 0), Vector2(0, 0.7), Vector2(0, -0.7)]:
			var pos := at + corner
			entry.node.position = Vector3(pos.x, Terrain.height(pos, GameState.dug), pos.y)
			farm._walk(entry, Vector2.ZERO, false, 0.016, Vector2.INF)
			for i: int in rig.feet.size():
				var sole := rig.feet[i].global_position
				var floor_y := Terrain.height(Vector2(sole.x, sole.z), GameState.dug)
				if absf(sole.y - rig.stance[i].y * rig.scale.y - floor_y) > 0.001:
					return kind + " has a foot off the dug ground."
				lowest = minf(lowest, floor_y)
				highest = maxf(highest, floor_y)
		if highest - lowest < 0.05:
			return "The hole near the " + kind + " was not a slope."
	return ""


func test_a_goat_settles_behind_the_tractor() -> String:
	return _on_farm(func(_farm: WildAnimals) -> String:
		return _with_pet("goat", func(pet: PetFollower, target: Node3D) -> String:
			pet.follow(target, null, 0.0)
			if not _flat(pet).is_equal_approx(Vector2(0.55, 0.95)):
				return "The goat should stay close on foot."
			var rover := RoverController.new()
			rover.keep_parked_on_exit = true
			target.add_child(rover)
			rover.rotation.y = PI * 0.25
			for frame: int in 120:
				pet.follow(rover, null, 1.0 / 60)
			var driver := rover.to_local(pet.global_position)
			if driver.z < Terrain.ROVER_HALF_LENGTH_M + 0.5:
				return "The goat settled against the tractor."
			var places: Array[float] = [driver.x]
			var rider := FarmWalkers.Passenger.new()
			target.add_child(rider)
			for slot: int in CoopWalkers.CREW_SEATS:
				rider.follow(rover, slot)
				for frame: int in 120:
					pet.follow(rider, null, 1.0 / 60)
				var at := rover.to_local(pet.global_position)
				if at.z < Terrain.ROVER_HALF_LENGTH_M + 0.5:
					return "The goat for seat %d settled under the tractor." % slot
				for x: float in places:
					if absf(at.x - x) < 0.5:
						return "The goat for seat %d shares another pet's spot." % slot
				places.append(at.x)
			return ""))


func test_followers_keep_up_nose_first() -> String:
	return _on_farm(func(_farm: WildAnimals) -> String:
		for kind: String in KINDS:
			for speed: float in [4.0, 7.2]:
				for fps: int in [30, 60]:
					var problem := _with_pet(kind, _keep_up.bind(speed, fps))
					if problem != "":
						return "%s at %.1f m/s and %d fps: %s" % [kind, speed, fps, problem]
		return "")


func _with_pet(kind: String, check: Callable) -> String:
	var stage := Node3D.new()
	GameState.get_tree().root.add_child(stage)
	var target := Node3D.new()
	stage.add_child(target)
	var pet := PetFollower.new()
	pet.species_id = kind
	stage.add_child(pet)
	var problem: String = check.call(pet, target)
	stage.free()
	return problem


func _keep_up(pet: PetFollower, target: Node3D, speed: float, fps: int) -> String:
	target.position = Vector3(-14, 0, 14)
	pet.follow(target, null, 1.0 / fps)
	var rig: Paws = pet._visual
	var hops := 0
	var up := false
	# A straight run, a sharp corner back, then round in a circle.
	for frame: int in 12 * fps:
		var time := float(frame) / fps
		var way := Vector2.UP if time < 3 else Vector2(1, 1).normalized()
		if time >= 5:
			way = Vector2.UP.rotated((time - 5) * speed / 8)
		target.position += Vector3(way.x, 0, way.y) * speed / fps
		target.rotation.y = atan2(-way.x, -way.y)
		var before := _flat(pet)
		pet.follow(target, null, 1.0 / fps)
		var travel := _flat(pet) - before
		if travel.length() > 0.0002 and travel.normalized().dot(Vector2(-pet.basis.z.x, -pet.basis.z.z)) < 0.999:
			return "slid on frame %d" % frame
		if travel.length() > 1.6:
			return "jumped %.2f m on frame %d" % [travel.length(), frame]
		if _flat(pet).distance_to(_flat(target)) > 5.5:
			return "fell behind by frame %d" % frame
		if rig.position.y > 0.1:
			up = true
		elif up and rig.position.y < 0.01:
			up = false
			hops += 1
	if rig.kind == "rabbit" and hops < 24:
		return "only %d hops" % hops
	return ""


func test_follower_height_eases_and_a_long_way_off_resets() -> String:
	return _on_farm(func(_farm: WildAnimals) -> String:
		for kind: String in KINDS:
			var problem := _with_pet(kind, _heights)
			if problem != "":
				return kind + " " + problem
		return "")


func _heights(pet: PetFollower, target: Node3D) -> String:
	var area := WalkArea.get_area(MineCrawl.ID)
	for frame: int in 30:
		pet.follow(target, area, 1.0 / 60)
	var flat := _flat(pet)
	for drop: float in [-2.0, 1.5]:
		target.position.y = drop
		for frame: int in 90:
			var high := pet.position.y
			pet.follow(target, area, 1.0 / 60)
			if absf(pet.position.y - high) > 0.45:
				return "jumped to a new height."
		if absf(pet.position.y - drop) > 0.01 or _flat(pet).distance_to(flat) > 0.02:
			return "stayed at its old height."
	var rig: Paws = pet._visual
	target.position.x += 2
	for frame: int in 40:
		pet.follow(target, area, 1.0 / 60)
		if rig._travel > 0:
			break
	if rig._travel <= 0:
		return "never set off."
	target.position.x += 30
	pet.follow(target, area, 1.0 / 60)
	if _flat(pet).distance_to(_flat(target)) > 2 or rig._travel != 0 or rig.position.y != 0:
		return "did not land rested after catching up."
	return ""

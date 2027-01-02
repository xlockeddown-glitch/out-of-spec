extends "res://tests/coop_farm.gd"
## Bram's honesty tin (slice 463): there while he is away, gone while he is back, in nobody's way.

const Fence := preload("res://scripts/world/field_fence.gd")
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const PAD := Rect2(13.5, -4.5, 5.0, 5.0)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


## Where the round's table has him at `hour`, as a figure that has stood there since.
func _put_bram(farm: GameStateScript, hour: float) -> void:
	for stop: Dictionary in NpcRounds.stops(HonestyTin.BRAM):
		if is_equal_approx(stop.hour, hour):
			farm.npc_rounds[HonestyTin.BRAM] = {"s": stop.s, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 1}


func _away_hours() -> Array[float]:
	var out: Array[float] = []
	for stop: Dictionary in NpcRounds.stops(HonestyTin.BRAM):
		if (stop.at as Vector2).distance_to(HonestyTin.bay_at()) > HonestyTin.AT_BAY_M:
			out.append(stop.hour)
	return out


func test_away_is_read_from_the_figure() -> String:
	var bay: Vector2 = HonestyTin.bay_at()
	if HonestyTin.away({"zone": "farm", "at": bay}) or HonestyTin.away({"zone": "farm", "at": bay + Vector2(0, NpcRounds.SIDE_MAX_M)}):
		return "At his stop, or a side step from it, he is in."
	if not HonestyTin.away({}) or not HonestyTin.away({"zone": "dome", "at": bay}) or not HonestyTin.away({"zone": "farm", "at": bay + Vector2(0, 9)}):
		return "Gone, in the dome or down the path, he is out."
	if _away_hours().size() < 2 or _away_hours().size() >= NpcRounds.stops(HonestyTin.BRAM).size():
		return "His day should have both kinds of stop: %s" % [_away_hours()]
	return ""


func test_a_guest_reads_the_same_as_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		for stop: Dictionary in NpcRounds.stops(HonestyTin.BRAM):
			_put_bram(farm, stop.hour)
			_same(guest)
			var out: bool = stop.hour in _away_hours()
			if not _both(func() -> bool: return HonestyTin.away(copy.npc_pose(HonestyTin.BRAM)) == out) or HonestyTin.away(farm.npc_pose(HonestyTin.BRAM)) != out:
				return "At his %s h stop the tin should be %s for both." % [stop.hour, "out" if out else "away"]
		return ""
	)


## The farm scene with Bram's round, the clock and the players put back after.
func _on_the_farm(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var days: float = GameClock.elapsed_days
	var paused: bool = GameClock.paused
	var rounds: Dictionary = GameState.npc_rounds.duplicate(true)
	var job: Variant = GameState.tractor_job
	var guest: bool = FarmCommands.guest
	GameClock.paused = true
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.ensure_player_rover(GameState.local_player_id)
	var farm: Node = FarmScene.instantiate()
	_tree().root.add_child(farm)
	await _frames()
	var tin: HonestyTin = farm.find_child("HonestyTin", true, false) as HonestyTin
	var problem: String = "The farm has no honesty tin." if tin == null else str(await body.call(farm, tin))
	FarmCommands.guest = guest
	farm.get_parent().remove_child(farm)
	farm.free()
	SaveGame.restore(held)
	GameState.tractor_job = job
	GameState.npc_rounds.assign(rounds)
	GameClock.elapsed_days = days
	GameClock.paused = paused
	Clickable.hovered = null
	return problem


func test_it_comes_and_goes_with_him() -> String:
	return await _on_the_farm(func(farm: Node, tin: HonestyTin) -> String:
		for as_guest: bool in [false, true]:
			FarmCommands.guest = as_guest
			for stop: Dictionary in NpcRounds.stops(HonestyTin.BRAM):
				_put_bram(GameState, stop.hour)
				tin.refresh()
				var out: bool = stop.hour in _away_hours()
				if tin.visible != out or tin.enabled != out or tin.input_ray_pickable != out or tin.is_in_group(Inspectable.GROUP) != out:
					return "At his %s h stop (guest: %s) the tin should be %s." % [stop.hour, as_guest, "there" if out else "gone"]
		FarmCommands.guest = false
		# It looks for itself, about once a second and not every frame.
		if tin.is_processing() or tin.is_physics_processing():
			return "The tin should not run every frame."
		var timers: Array[Node] = tin.find_children("*", "Timer", false, false)
		if timers.size() != 1 or (timers[0] as Timer).wait_time < 0.5:
			return "The tin should look about once a second."
		_put_bram(GameState, _away_hours()[0])
		(timers[0] as Timer).timeout.emit()
		if not tin.visible:
			return "The tin did not look."
		# Its line, on the farm's own hint, and no money moves.
		var before: int = GameState.credits
		tin.activate()
		var shown: String = (farm.get(&"_hover_hint") as Label).text
		if shown != HonestyTin.line_for(GameClock.get_day_index()) or shown == "":
			return "The hint reads '%s'." % shown
		return "" if GameState.credits == before else "The tin moved money."
	)


func test_it_is_in_nobody_s_way() -> String:
	return await _on_the_farm(func(farm: Node, tin: HonestyTin) -> String:
		_put_bram(GameState, _away_hours()[0])
		tin.refresh()
		await _tree().physics_frame
		await _tree().physics_frame
		if not tin.find_children("*", "PhysicsBody3D", true, false).is_empty() or not tin.find_children("*", "CSGShape3D", true, false).is_empty():
			return "The tin must have no body."
		if tin.collision_layer != 8 or tin.collision_mask != 0:
			return "The tin is only there to be clicked."
		# Every part stands on its own ground, and that is clear of the pad, the stand and every path walked.
		for node: Node in tin.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh.mesh is PlaneMesh:
				continue  # the soft shadow
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			if not HonestyTin.FOOTPRINT.encloses(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)):
				return "%s stands outside the tin's ground: %s" % [mesh.name, box]
		# The field's fence runs all round it at HALF_M, with posts on the line.
		if HonestyTin.FOOTPRINT.intersects(Rect2(Vector2.ONE * -Fence.HALF_M, Vector2.ONE * Fence.HALF_M * 2.0).grow(0.2)):
			return "The tin is in the field's fence."
		# A tractor stays on its pad, so a hand's width of room is enough.
		if HonestyTin.FOOTPRINT.grow(0.4).intersects(PAD):
			return "The tin is on the rover pad."
		# Off every road and trail, and out of the tractor's way: the drive in and out of the bay and
		# every lane the autopilot takes between the stops.
		var sample: Vector2 = HonestyTin.FOOTPRINT.position
		while sample.x <= HonestyTin.FOOTPRINT.end.x + 0.01:
			sample.y = HonestyTin.FOOTPRINT.position.y
			while sample.y <= HonestyTin.FOOTPRINT.end.y + 0.01:
				if DrawnPaths.on_drawn_path(sample, 0.3):
					return "The tin's ground is on a path at %s." % sample
				sample.y += 0.25
			sample.x += 0.25
		# The tin and the sign's post, each with the room a tractor's half width and its own.
		var things: Array[Vector2] = [HonestyTin.AT, HonestyTin.AT + Vector2(-0.95, 0.0)]
		var spots: Array[Vector3] = []
		for id: String in RoverAutopilot.stop_ids():
			spots.append(RoverAutopilot.stop_position(id))
		for x: float in [14.9, 16.0, 17.0, 19.0, 21.0]:
			for z: float in [-3.0, -2.0, -1.0]:
				spots.append(Vector3(x, 0.05, z))
		for from: Vector3 in spots:
			for goal: Vector3 in spots:
				var here: Vector3 = from
				for hop: int in 12:
					var next: Vector3 = RoverAutopilot.waypoint(here, goal)
					for k: int in ceili(here.distance_to(next) / 0.25) + 1:
						var at: Vector3 = here.move_toward(next, k * 0.25)
						var worst: float = 9.0
						for thing: Vector2 in things:
							worst = minf(worst, thing.distance_to(Vector2(at.x, at.z)))
						if worst < Terrain.ROVER_HALF_WIDTH_M + 0.3:
							return "A tractor driving %s to %s passes the tin at %s." % [from, goal, at]
					if next.is_equal_approx(here):
						break
					here = next
		var stand: CollisionShape3D = farm.find_child("BramFuelStand", true, false).get_node(^"Shape")
		var half: Vector3 = (stand.shape as BoxShape3D).size * 0.5
		var middle: Vector3 = stand.global_position
		if HonestyTin.FOOTPRINT.intersects(Rect2(middle.x - half.x, middle.z - half.z, half.x * 2.0, half.z * 2.0)):
			return "The tin is in the fuel stand."
		for id: String in NpcRounds.ids():
			var points: Array[Dictionary] = NpcRounds.route_points(id)
			for i: int in points.size():
				var next: Dictionary = points[(i + 1) % points.size()]
				if points[i].zone == "farm" and next.zone == "farm" and NpcDetours.hits_any(points[i].at, next.at, [HonestyTin.FOOTPRINT.grow(0.5)] as Array[Rect2]):
					return "%s walks through the tin." % id
		for world: int in 12:
			for id: StringName in FarmBoulders.layout(world):
				var wide: Vector2 = FarmBoulders.half_size(id)
				if HonestyTin.FOOTPRINT.intersects(Rect2(FarmBoulders.layout(world)[id] - wide, wide * 2.0)):
					return "World %d has a boulder on the tin." % world
		return _covers(farm, tin)
	)


## Seen from the farm camera: nothing hides the tin or the words, and the tin's click box hides nothing to click.
func _covers(farm: Node, tin: HonestyTin) -> String:
	var camera := IsoCamera.new()
	var way: Vector3 = Basis.from_euler(Vector3(deg_to_rad(camera.pitch_deg), deg_to_rad(camera.yaw_deg), 0.0)).z.normalized()
	camera.free()
	var space: PhysicsDirectSpaceState3D = tin.get_world_3d().direct_space_state
	for spot: Vector3 in [tin.global_position + Vector3(0, 0.4, 0), tin.sign_label.global_position]:
		var query := PhysicsRayQueryParameters3D.create(spot + way * 0.4, spot + way * 40.0)
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			return "%s stands between the camera and the tin." % (hit.collider as Node).get_path()
	var facing: float = (-tin.global_transform.basis.z).dot(Vector3(way.x, 0, way.z).normalized())
	if facing < 0.9:
		return "The sign looks away from the camera."
	var size: Vector3 = HonestyTin.CLICK_SIZE
	for x: float in [-0.5, 0.0, 0.5]:
		for y: float in [0.05, 0.5, 1.0]:
			for z: float in [-0.5, 0.0, 0.5]:
				var from: Vector3 = tin.global_transform * Vector3(size.x * x, size.y * y, size.z * z)
				var query := PhysicsRayQueryParameters3D.create(from, from - way * 20.0, 8, [tin.get_rid()])
				query.collide_with_areas = true
				query.collide_with_bodies = false
				query.hit_from_inside = true
				var hit: Dictionary = space.intersect_ray(query)
				if not hit.is_empty() and (hit.collider as Node3D).global_position.y > -1.0:
					return "The tin takes clicks meant for %s." % (hit.collider as Node).get_path()
	return "" if farm.is_inside_tree() else "The farm went."


func test_the_words_fit_and_take_turns() -> String:
	var lines: Array = DataManager.get_value(HonestyTin.TABLE, "lines", [])
	if lines.size() < 4:
		return "The tin needs four or five lines."
	var seen: Dictionary = {}
	for day: int in lines.size():
		var line: String = HonestyTin.line_for(day + 1)
		if line == "" or line.contains("[") or line.length() > 80 or seen.has(line):
			return "Day %d's line should be short and new: '%s'" % [day + 1, line]
		seen[line] = true
	if HonestyTin.line_for(1) != HonestyTin.line_for(1 + lines.size()) or HonestyTin.said("name") == "":
		return "The lines should come round again, and the tin have a name."
	var tin: HonestyTin = HonestyTin.build(func(_text: String) -> void: pass)
	_tree().root.add_child(tin)
	await _frames()
	var words: AABB = tin.sign_label.get_aabb()
	tin.free()
	if words.size.x <= 0.1 or words.size.x > HonestyTin.BOARD_M + 0.2 or words.size.y > HonestyTin.BOARD_R * 2.0 - 0.08:
		return "The sign's words run off the board: %s" % words.size
	return ""


## No building or wall is allowed on this ground today, so the pieces are put there by hand:
## should a farm ever hold one, the tin makes room and comes back when it goes.
func test_it_makes_room_for_what_is_built() -> String:
	return await _on_the_farm(func(_farm: Node, tin: HonestyTin) -> String:
		_put_bram(GameState, _away_hours()[0])
		tin.refresh()
		if not tin.visible:
			return "The tin should start out there."
		var at := Vector2i((HonestyTin.FOOTPRINT.get_center() / Terrain.CELL_M).floor())
		GameState.stone_pieces[at] = StonePieces.WALL
		GameState.stone_changed.emit()
		if tin.visible or tin.enabled:
			return "The tin pokes through the wall."
		GameState.stone_pieces.erase(at)
		GameState.stone_changed.emit()
		if not tin.visible:
			return "The tin should come back when the wall goes."
		GameState.structures[at] = { "kind": "fence", "rot": 0, "day_built": 1, "wear": 0, "upgraded": false, "repaired_day": -1 }
		GameState.structures_changed.emit()
		if tin.visible or tin.enabled:
			return "The tin pokes through the fence."
		GameState.structures.erase(at)
		GameState.structures_changed.emit()
		# A crop an old farm planted here before the field's fence came.
		GameState.plantings[Vector3i(at.x, 0, at.y)] = { "crop_id": "biscuit_reed", "planted_day": 0.0 }
		tin.refresh()
		if tin.visible or tin.enabled:
			return "The tin stands in an old crop."
		GameState.plantings.erase(Vector3i(at.x, 0, at.y))
		tin.refresh()
		return "" if tin.visible else "The tin should come back when the crop is picked."
	)


## Buildings on his stop move it, further than a side step: he is in there, not away.
func test_a_moved_bay_is_still_his_bay() -> String:
	return await _on_the_farm(func(_farm: Node, tin: HonestyTin) -> String:
		var bay: Vector2 = HonestyTin.bay_at()
		var held: Dictionary = GameState.stone_pieces.duplicate()
		var middle := Vector2i((bay / Terrain.CELL_M).floor())
		var reach: int = ceili((HonestyTin.AT_BAY_M + 2.0) / Terrain.CELL_M)
		for x: int in range(-reach, reach + 1):
			for y: int in range(-reach, reach + 1):
				GameState.stone_pieces[middle + Vector2i(x, y)] = StonePieces.WALL
		GameState.stone_changed.emit()
		_put_bram(GameState, NpcRounds.stops(HonestyTin.BRAM)[0].hour)
		var pose: Dictionary = GameState.npc_pose(HonestyTin.BRAM)
		var moved: float = (pose["at"] as Vector2).distance_to(bay)
		var in_bay: bool = not HonestyTin.away(pose, GameState.npc_detour(HonestyTin.BRAM))
		tin.refresh()
		var shown: bool = tin.visible
		GameState.stone_pieces.assign(held)
		GameState.stone_changed.emit()
		if moved <= HonestyTin.AT_BAY_M:
			return "The test moved his stop only %.1f m." % moved
		return "" if in_bay and not shown else "He stands at his moved stop and counts as away."
	)

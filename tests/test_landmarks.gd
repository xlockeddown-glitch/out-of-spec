extends RefCounted
## LD4 landmarks use fixed natural-ground transforms and share their footprints with scatter.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

var _roots: Array[Node3D] = []


func _cleanup() -> void:
	for root: Node3D in _roots:
		root.free()
	_roots.clear()


func _footprints() -> Dictionary[StringName, Dictionary]:
	return {
		&"frost_flats": FrostDressing.landmark_footprints(),
		&"landing_field": LandingDressing.landmark_footprints(),
		&"basalt_ridge": BasaltDressing.landmark_footprints(),
		&"farm": FarmYard.landmark_footprints(),
	}


func test_landmarks_build_at_natural_height_without_blocking_collision() -> String:
	var problem: String = _check_build()
	_cleanup()
	return problem


func _check_build() -> String:
	var frost := FrostDressing.new()
	var landing := LandingDressing.new()
	var basalt := BasaltDressing.new()
	var farm := FarmYard.new()
	var none: Dictionary[Vector2i, int] = {}
	var dig: Dictionary[Vector2i, int] = {}
	_roots.assign([frost, landing, basalt, farm])
	for root: Node3D in _roots:
		root.call("build", none)
	var dressings: Dictionary = {
		&"frost_flats": frost.get_node("Landmarks"),
		&"landing_field": landing.get_node("Landmarks"),
		&"basalt_ridge": basalt.get_node("Landmarks"),
		&"farm": farm,
	}
	var owners: Dictionary = {
		&"frost_flats": frost,
		&"landing_field": landing,
		&"basalt_ridge": basalt,
		&"farm": farm,
	}
	var feet_by_biome: Dictionary = _footprints()
	for biome: StringName in feet_by_biome:
		var group: LandmarkDressing = dressings[biome]
		var holder: Node3D = owners[biome]
		var feet: Dictionary = feet_by_biome[biome]
		if group.get_child_count() != feet.size():
			return "%s landmark count differs from its footprints" % biome
		if not group.find_children("*", "Light3D", true, false).is_empty():
			return "%s landmarks contain lights" % biome
		for object: CollisionObject3D in group.find_children("*", "CollisionObject3D", true, false):
			if not object is Clickable or object.collision_layer != 8 or object.collision_mask != 0:
				return "%s landmarks contain a collider outside the hover layer" % biome
		for shape: CollisionShape3D in group.find_children("*", "CollisionShape3D", true, false):
			if not shape.get_parent() is Clickable:
				return "%s landmarks contain a shape outside a Clickable" % biome
		for label: String in feet:
			var piece := group.get_node_or_null(label) as Node3D
			var at: Vector2 = feet[label].get_center()
			if piece == null or piece.find_children("*", "GeometryInstance3D", true, false).is_empty():
				return "%s has no visual" % label
			if not piece.position.is_equal_approx(Vector3(at.x, Terrain.height(at, {}, true), at.y)):
				return "%s is off its natural seat" % label
			var original: Transform3D = piece.transform
			dig = {Terrain.cell_at(at): 1}
			holder.call("settle", dig)
			holder.call("cover", dig)
			holder.call("settle", none)
			if piece.visible:
				return "%s showed through stone" % label
			holder.call("settle", dig)
			holder.call("cover", none)
			if piece.visible:
				return "%s showed through a dug cell" % label
			holder.call("settle", none)
			if not piece.visible or piece.transform != original:
				return "%s did not return to its exact seat" % label
	var mast := frost.get_node("Landmarks/ProbeMast") as Node3D
	var cap := mast.find_child("Cap", true, false) as MeshInstance3D
	var pole := cap.get_parent() as Node3D
	var cap_top: Vector3 = mast.transform * pole.transform * cap.transform * Vector3(0.0, 0.5, 0.0)
	var ground: float = Terrain.height(Vector2(cap_top.x, cap_top.z), {}, true)
	for offset: Vector2 in FrostDressing.PROBE_ROCK_OFFSETS:
		ground = maxf(ground, Terrain.height(Vector2(mast.position.x, mast.position.z) + offset, {}, true))
	if cap_top.y < ground + 6.0 or cap.visibility_range_end != 0.0:
		return "The probe mast needs at least 6 m of rise and no distance cutoff"
	var farm_eye := Vector3(0.0, Terrain.height(Vector2(0, 2), {}, true) + 1.7, 2.0)
	var steps: int = ceili(farm_eye.distance_to(cap_top))
	for i: int in range(1, steps):
		var sight: Vector3 = farm_eye.lerp(cap_top, float(i) / float(steps))
		if Terrain.height(Vector2(sight.x, sight.z), {}, true) >= sight.y:
			return "Natural ground blocks the view of the probe cap from the farm"
	return ""


func test_landmarks_match_the_pockets_clearing_and_lane() -> String:
	var frost: Dictionary[String, Rect2] = FrostDressing.landmark_footprints()
	if frost["ProbeMast"].get_center() != Vector2(12, -110):
		return "The probe mast is off its pocket center"
	for foot: Rect2 in frost.values():
		if foot.get_center().distance_to(Vector2(12, -110)) > 9.0:
			return "A Frost landmark is outside the probe pocket"
	var landing: Dictionary[String, Rect2] = LandingDressing.landmark_footprints()
	for label: String in ["Generator", "PumpingEngine", "ScrapHeap", "ScrapCargo", "ScrapTank"]:
		if landing[label].get_center().distance_to(Vector2(18, 112)) > 7.0:
			return "%s is outside the Landing scrapyard" % label
	var basalt: Dictionary[String, Rect2] = BasaltDressing.landmark_footprints()
	if basalt["CooledFlow"].get_center() != Vector2(52, -38):
		return "The cooled-flow plates are off their clearing center"
	var lane: Dictionary = DensityData.lanes(BiomeData.density(&"basalt_ridge"))[0]
	var points: Array[Vector2] = lane["points"]
	var found: bool = false
	for label: String in basalt:
		if label.begins_with("LaneMarker_"):
			var gap: float = INF
			for i: int in range(points.size() - 1):
				gap = minf(gap, BiomeData.segment_gap(basalt[label].get_center(), points[i], points[i + 1]))
			if not is_equal_approx(gap, float(lane["half_m"])):
				return "%s is off the rover lane edge" % label
			found = true
	return "" if found else "The rover lane has no markers"


func test_landmark_footprints_stay_in_their_biomes_and_keep_routes_open() -> String:
	var feet_by_biome: Dictionary = _footprints()
	var plot := Rect2(Vector2.ONE * -BiomeData.PLOT_HALF_M, Vector2.ONE * BiomeData.PLOT_HALF_M * 2.0)
	# Airlock approach and yard east and south-east of the dome.
	var dome_yard := Rect2(17.0, 10.0, 12.0, 10.0)
	var slab := Rect2(Vector2(-4, 102), Vector2(8, 8))
	for biome: StringName in feet_by_biome:
		var feet: Dictionary = feet_by_biome[biome]
		for label: String in feet:
			var foot: Rect2 = feet[label]
			if BiomeData.biome_at(foot.get_center()) != biome:
				return "%s sits outside %s" % [label, biome]
			if foot.intersects(plot) or foot.intersects(dome_yard):
				return "%s overlaps the plot or dome yard" % label
			for corner: Vector2 in [foot.position, foot.end, Vector2(foot.end.x, foot.position.y), Vector2(foot.position.x, foot.end.y)]:
				if BiomeData.road_gap(corner) <= BiomeData.ROAD_HALF_M:
					return "%s touches a road" % label
			for id: StringName in BiomeData.ids():
				var pad: Rect2 = LandmarkDressing.footprint(BiomeData.marker(id), Vector2.ONE * BiomeData.PAD_HALF_M)
				if foot.intersects(pad):
					return "%s touches a pad" % label
				for zone: StringName in BiomeData.zones(id):
					var entrance: Variant = BiomeData.entrance_at(id, zone)
					if entrance is Vector2 and foot.grow(4.0).has_point(entrance):
						return "%s crowds the way into %s" % [label, zone]
			for cell: Vector2i in _cells(foot):
				if BiomeData.is_road_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
					return "%s touches a road, pad or sign cell %s" % [label, cell]
			if biome == &"landing_field":
				var delivery: Rect2 = LandmarkDressing.footprint(LandingDressing.CRATE_AT, Vector2.ONE * 0.5)
				if foot.intersects(delivery):
					return "%s overlaps the Larder delivery" % label
				for light: Vector2 in LandingDressing.light_spots():
					if foot.grow(LandingDressing.LIGHT_SIZE_M * 0.5).has_point(light):
						return "%s overlaps an existing slab light" % label
				if foot.intersects(slab) and not label.begins_with("Taxi_"):
					return "%s crowds the existing slab" % label
				for key: String in ["terminal", "gantry_west", "gantry_east"]:
					var part: Vector4 = LandingDressing.parts()[key]
					if foot.intersects(LandmarkDressing.footprint(Vector2(part.x, part.y), Vector2(part.z, part.w))):
						return "%s overlaps the %s" % [label, key]
	return ""


func test_landmarks_and_their_margin_exclude_scatter_across_seeds() -> String:
	var reserved: Dictionary[Vector2i, bool] = {}
	for feet: Dictionary in _footprints().values():
		for foot: Rect2 in feet.values():
			for cell: Vector2i in _cells(foot.grow(1.0)):
				reserved[cell] = true
	for world_seed: int in [17, 271, 813]:
		var keep: Dictionary[Vector2i, bool] = BigScatter.keep_clear(world_seed)
		for cell: Vector2i in reserved:
			if not keep.has(cell):
				return "Landmark keep-clear omits %s (seed %d)" % [cell, world_seed]
		var scatter := SurfaceScatter.new()
		scatter.build(world_seed)
		var shown: Dictionary[Vector2i, bool] = _shown_instances(scatter)
		for cell: Vector2i in reserved:
			for index: int in scatter.props_at(cell):
				if shown.has(_instance_key(scatter._transforms[index].origin)):
					scatter.free()
					return "Visible scatter overlaps a landmark at %s (seed %d)" % [cell, world_seed]
			if not scatter.big_props_at(cell).is_empty():
				scatter.free()
				return "Big scatter overlaps a landmark at %s (seed %d)" % [cell, world_seed]
		scatter.free()
	return ""


## The visible MultiMesh slots of every group, as world position keys.
func _shown_instances(scatter: SurfaceScatter) -> Dictionary[Vector2i, bool]:
	var shown: Dictionary[Vector2i, bool] = {}
	for group: Vector3i in scatter._drawings:
		var multi: MultiMesh = scatter._drawings[group]
		var origin := Vector3(group.x * SurfaceScatter.CHUNK_M, 0, group.z * SurfaceScatter.CHUNK_M)
		for slot: int in multi.visible_instance_count:
			shown[_instance_key(multi.get_instance_transform(slot).origin + origin)] = true
	return shown


func _instance_key(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x * 1024.0), roundi(at.z * 1024.0))


func test_landing_slab_dashes_follow_the_whole_slab() -> String:
	var landing := LandingDressing.new()
	_roots.assign([landing])
	var none: Dictionary[Vector2i, int] = {}
	landing.build(none)
	var group := landing.get_node("Landmarks") as LandmarkDressing
	var slab := Rect2(Vector2(-4, 102), Vector2(8, 8))
	var on_slab: Array[Node3D] = []
	var off_slab: Array[Node3D] = []
	for label: String in LandingDressing.landmark_footprints():
		if not label.begins_with("Taxi_"):
			continue
		var piece := group.get_node(label) as Node3D
		var foot: Rect2 = LandingDressing.landmark_footprints()[label]
		if slab.encloses(foot):
			on_slab.append(piece)
		else:
			off_slab.append(piece)
	if on_slab.is_empty() or off_slab.is_empty():
		return "The Landing needs taxi dashes both on and off the slab"
	# A slab corner cell, away from every dash.
	var corner: Dictionary[Vector2i, int] = {Terrain.cell_at(slab.position + Vector2.ONE * 0.5): 1}
	for dash: Node3D in on_slab:
		if LandingDressing.landmark_footprints()[String(dash.name)].intersects(Rect2(slab.position, Vector2.ONE)):
			return "%s is not away from the slab corner" % dash.name
	landing.settle(corner)
	for dash: Node3D in on_slab:
		if dash.visible:
			return "%s showed over a dug slab corner" % dash.name
	for dash: Node3D in off_slab:
		if not dash.visible:
			return "%s was hidden by a dug slab corner" % dash.name
	landing.settle(none)
	for dash: Node3D in on_slab:
		if not dash.visible:
			return "%s stayed hidden after the corner was refilled" % dash.name
	landing.cover(corner)
	for dash: Node3D in on_slab:
		if dash.visible:
			return "%s showed over stone on a slab corner" % dash.name
	for dash: Node3D in off_slab:
		if not dash.visible:
			return "%s was hidden by stone on a slab corner" % dash.name
	landing.cover(none)
	for dash: Node3D in on_slab:
		if not dash.visible:
			return "%s stayed hidden after the stone was lifted" % dash.name
	_cleanup()
	return ""


func test_cooled_flow_stays_clear_of_lane_posts_and_vents() -> String:
	var basalt: Dictionary[String, Rect2] = BasaltDressing.landmark_footprints()
	var center: Vector2 = basalt["CooledFlow"].get_center()
	for label: String in basalt:
		if label.begins_with("LaneMarker_") and basalt[label].get_center().distance_to(center) <= BasaltDressing.FLOW_RADIUS_M:
			return "%s stands on the cooled-flow plates" % label
	for spot: Vector2 in BasaltDressing.spots():
		if spot.distance_to(center) <= BasaltDressing.FLOW_RADIUS_M:
			return "The vent at %s is under the cooled-flow plates" % spot
	return ""


func test_protocol_pin() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "Expected co-op protocol %d" % ProtocolPin.EXPECTED


func _cells(foot: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var first: Vector2i = Terrain.cell_at(foot.position)
	var last: Vector2i = Terrain.cell_at(foot.end)
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			out.append(Vector2i(x, z))
	return out

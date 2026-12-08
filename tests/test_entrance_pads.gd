extends RefCounted
## Every way in that data/biomes.json places must be where GameState builds its pad.

## Zones whose entrance is the pad itself. The Lava Tubes are apart: their entrance
## is the mouth and TUNNEL_PAD is the parking spot in front of it.
const PADS: Dictionary = {
	&"flooded_aquifer": GameState.AQUIFER_PAD,
	&"colony_mine": GameState.MINE_PAD,
	&"ice_caves": GameState.ICE_PAD,
	&"valles_marineris": GameState.VALLES_PAD,
	&"olympus_caves": GameState.OLYMPUS_PAD,
	&"polar_caps": GameState.POLAR_PAD,
}
## Placed ways in with no pad of their own to match (see above).
const NO_PAD: Array[StringName] = [&"lava_tubes"]


## Every surface pad: the zones' own and the Lava Tubes' parking spot.
func _all_pads() -> Array[Vector2]:
	var out: Array[Vector2] = [Vector2(GameState.TUNNEL_PAD.x, GameState.TUNNEL_PAD.z)]
	for pad_at: Vector3 in PADS.values():
		out.append(Vector2(pad_at.x, pad_at.z))
	return out


func test_placed_entrances_match_their_pads() -> String:
	var placed: Array[StringName] = []
	for id: StringName in BiomeData.ids():
		for zone: StringName in BiomeData.zones(id):
			var at: Variant = BiomeData.entrance_at(id, zone)
			if not at is Vector2 or NO_PAD.has(zone):
				continue
			if not PADS.has(zone):
				return "%s has a placed entrance in %s but is in neither PADS nor NO_PAD" % [zone, id]
			var pad: Vector3 = PADS[zone]
			if at != Vector2(pad.x, pad.z):
				return "%s's entrance in %s is %s, its pad is (%s, %s)" % [zone, id, at, pad.x, pad.z]
			placed.append(zone)
	for zone: StringName in PADS:
		if not placed.has(zone):
			return "%s has no placed entrance" % zone
	return ""


func test_listed_zones_are_real() -> String:
	var listed: Array = PADS.keys()
	listed.append_array(NO_PAD)
	for zone: StringName in listed:
		if not ZoneData.ids().has(zone):
			return "%s is not a zones.json id" % zone
	return ""


## Small scatter and big clutter keep SurfaceScatter.ENTRANCE_CLEAR_M from every
## surface pad. Every road lamp stands off each pad's 4 by 4 m footprint and outside
## the pad's own reach, GameState.TUNNEL_PAD_REACH_M.
func test_scatter_clutter_and_lamps_stay_clear_of_the_pads() -> String:
	var pads: Array[Vector2] = _all_pads()
	var checked: int = 0
	for id: StringName in RoadLamps.lamp_ids():
		for lamp: Vector2 in RoadLamps.spots(id):
			checked += 1
			for pad: Vector2 in pads:
				var off: Vector2 = (lamp - pad).abs()
				if maxf(off.x, off.y) <= BiomeData.PAD_HALF_M:
					return "A %s lamp at %s stands on the pad at %s" % [id, lamp, pad]
				if lamp.distance_to(pad) <= GameState.TUNNEL_PAD_REACH_M:
					return "A %s lamp at %s is within reach of the pad at %s" % [id, lamp, pad]
	if checked == 0:
		return "No road lamps to check"
	var reach: float = SurfaceScatter.ENTRANCE_CLEAR_M
	for seed_value: int in [0, 7, 99, 424242]:
		var small: Array[Dictionary] = SurfaceScatter.props(seed_value)
		var big: Array[Dictionary] = BigScatter.props(seed_value)
		if small.is_empty() or big.is_empty():
			return "Seed %d has nothing to check" % seed_value
		for pad: Vector2 in pads:
			for prop: Dictionary in small:
				if Vector2(prop["at"]).distance_to(pad) < reach:
					return "Seed %d: small prop at %s is on the pad at %s" % [seed_value, prop["at"], pad]
			for prop: Dictionary in big:
				for cell: Vector2i in prop["cells"]:
					var corner := Vector2(cell * Terrain.CELL_M)
					if pad.distance_to(pad.clamp(corner, corner + Vector2.ONE * Terrain.CELL_M)) < reach:
						return "Seed %d: big prop cell %s is on the pad at %s" % [seed_value, cell, pad]
	return ""


## The fixed dressing of the biomes that have any near a way in keeps
## SurfaceScatter.ENTRANCE_CLEAR_M from every surface pad
## (small scatter is checked above).
func test_dressing_stays_clear_of_the_pads() -> String:
	var feet: Dictionary[String, Rect2] = _dressing_feet()
	if feet.is_empty():
		return "Footprints were lost in the merge"
	if FrostDressing.spots().size() != FrostDressing.ROCKS.size():
		return "A listed frost rock was refused"
	for pad: Vector2 in _all_pads():
		for label: String in feet:
			var foot: Rect2 = feet[label]
			if pad.distance_to(pad.clamp(foot.position, foot.end)) < SurfaceScatter.ENTRANCE_CLEAR_M:
				return "The %s is on the pad at %s" % [label, pad]
	return ""


## The pads that are not a way in (biome markers, the field calibration pad, Bram's
## bay, the farm notice board) have no use reach of their own to keep: nothing placed
## by the layout stands on or touches their footprint, counting each item's own width.
func test_nothing_stands_on_the_other_pads() -> String:
	var pads: Dictionary[String, Rect2] = {}
	for id: StringName in BiomeMarkers.spoke_ids():
		pads["%s marker" % id] = LandmarkDressing.footprint(BiomeData.marker(id), Vector2.ONE * BiomeData.PAD_HALF_M)
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	for pad_name: String in ["FieldCalPad", "BramBay"]:
		var pad: Node3D = farm.get_node("WorldView/WorldViewport/World/" + pad_name)
		var shapes: Array[Node] = pad.find_children("*", "CollisionShape3D", false, false)
		var shape: CollisionShape3D = shapes[0] if shapes.size() == 1 else null
		if shape == null or not shape.shape is BoxShape3D or not pad.transform.basis.is_equal_approx(Basis.IDENTITY) 				or not shape.transform.basis.is_equal_approx(Basis.IDENTITY):
			farm.free()
			return "%s is not one unrotated, unscaled box" % pad_name
		var size: Vector3 = (shape.shape as BoxShape3D).size
		var at := Vector2(pad.position.x + shape.position.x, pad.position.z + shape.position.z)
		pads[pad_name] = LandmarkDressing.footprint(at, Vector2(size.x, size.z) * 0.5)
	farm.free()
	var board := Vector2(NoticeBoard.FARM_POSITION.x, NoticeBoard.FARM_POSITION.z)
	pads["notice board"] = LandmarkDressing.footprint(board, Vector2(NoticeBoard.PAD_SIZE.x, NoticeBoard.PAD_SIZE.z) * 0.5)
	var feet: Dictionary[String, Rect2] = _dressing_feet()
	if feet.is_empty():
		return "Footprints were lost in the merge"
	if FrostDressing.spots().size() != FrostDressing.ROCKS.size():
		return "A listed frost rock was refused"
	for id: StringName in RoadLamps.lamp_ids():
		for lamp: Vector2 in RoadLamps.spots(id):
			feet["%s lamp %s" % [id, lamp]] = LandmarkDressing.footprint(lamp, Vector2.ONE * RoadLamps.HEAD_SIZE_M * 0.5)
	# The board is wider than the post's footprint, and turns with its road.
	var post_half: float = maxf(ExitSignposts.FOOTPRINT_HALF_M, ExitSignposts.BOARD_SIZE.x * 0.5)
	for post: Dictionary in ExitSignposts.signs():
		feet["signpost %s" % post["at"]] = LandmarkDressing.footprint(post["at"], Vector2.ONE * post_half)
	for seed_value: int in [0, 7, 99, 424242]:
		for prop: Dictionary in SurfaceScatter.props(seed_value):
			var turn: int = roundi(float(prop["yaw"]) / TAU * SurfaceScatter._TURN_STEPS)
			var scale_parts: int = roundi(float(prop["scale"]) * SurfaceScatter._PARTS)
			var half: Vector2 = Vector2(SurfaceScatter._footprint_half(prop["kind"], turn, scale_parts)) / SurfaceScatter._PARTS
			feet["seed %d small prop %s" % [seed_value, prop["at"]]] = LandmarkDressing.footprint(prop["at"], half)
		for prop: Dictionary in BigScatter.props(seed_value):
			for cell: Vector2i in prop["cells"]:
				feet["seed %d big cell %s" % [seed_value, cell]] = Rect2(Vector2(cell * Terrain.CELL_M), Vector2.ONE * Terrain.CELL_M)
	var found: Array[String] = []
	for pad_label: String in pads:
		for label: String in feet:
			if pads[pad_label].intersects(feet[label], true):
				found.append("%s on %s" % [label, pad_label])
	return "; ".join(found)


func _dressing_feet() -> Dictionary[String, Rect2]:
	var feet: Dictionary[String, Rect2] = {}
	for rock: Vector4 in FrostDressing.spots():
		feet["frost rock %s" % rock] = LandmarkDressing.footprint(Vector2(rock.x, rock.y), Vector2.ONE * rock.z)
	for at: Vector2 in BasaltDressing.spots():
		feet["basalt vent %s" % at] = LandmarkDressing.footprint(at, Vector2.ONE * BasaltDressing.VENT_HALF_M)
	var parts: Dictionary[String, Vector4] = LandingDressing.parts()
	for part_name: String in parts:
		var part: Vector4 = parts[part_name]
		feet["landing " + part_name] = LandmarkDressing.footprint(Vector2(part.x, part.y), Vector2(part.z, part.w))
	# Keys are prefixed by biome: merged bare, same-named landmarks would overwrite each other.
	var expected: int = feet.size()
	var by_biome: Dictionary[String, Dictionary] = {
		"frost": FrostDressing.landmark_footprints(),
		"basalt": BasaltDressing.landmark_footprints(),
		"landing": LandingDressing.landmark_footprints(),
	}
	for biome: String in by_biome:
		var set_of: Dictionary = by_biome[biome]
		expected += set_of.size()
		for label: String in set_of:
			feet["%s landmark %s" % [biome, label]] = set_of[label]
	if feet.size() != expected:
		push_error("Footprints were lost in the merge")
		return {}
	return feet

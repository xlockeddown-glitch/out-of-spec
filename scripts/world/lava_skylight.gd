class_name LavaSkylight
extends RefCounted
## A skylight chamber in the Lava Tubes: one floor cell under a hole in the roof,
## picked from the day's layout so host and guest agree. Visual only.

const NO_CELL := Vector2i(-1, -1)
## Mix tag for which room the hole opens over (ZoneDepth.draw).
const DRAW_TAG: int = 470
## Tie-break among the room's centre-most free floor cells.
const TIE_TAG: int = 471
## Dusty pale Mars sky and shaft size [PLACEHOLDER]. The shaft stops at the tube's
## arch so it stays inside the rock.
const SKY_COLOR := Color(0.84, 0.76, 0.67)
const DUST_COLOR := Color(0.62, 0.54, 0.46)
const BEAM_RADIUS_M: float = 0.85
const BEAM_HEIGHT_M: float = TunnelRock.ARCH_HIGH_M
const BEAM_ALPHA: float = 0.62
const POOL_ALPHA: float = 0.42
## Pale rubble around the hole, in meters [PLACEHOLDER]. A group is its bearing in degrees, its
## place as a share of the radius, and how many stones it has.
const RUBBLE_GROUPS: Array[Vector3] = [Vector3(20, 1.0, 5), Vector3(118, 1.12, 3), Vector3(205, 0.95, 6), Vector3(292, 1.1, 2)]
const RUBBLE_RADIUS_M: float = 1.15
const RUBBLE_SIZE_M: float = 0.16


## The floor cell under the skylight, or NO_CELL when this depth has none.
## Depth 1 and the hub (depth 0) are dark. Every deeper Lava Tubes depth gets
## exactly one skylight room [ASSUMPTION: one per depth 2+, not a random chance;
## the doc's "now and then" is depth 1 with none and one room from depth 2 down].
static func cell(layout_data: Dictionary, world_seed: int, zone: String, depth: int, day: int) -> Vector2i:
	if zone != ZoneDepth.ZONE or depth < 2 or not layout_data.has("grid"):
		return NO_CELL
	var rooms: Array = layout_data.get("rooms", [])
	if rooms.is_empty():
		return NO_CELL
	var grid: PackedStringArray = layout_data["grid"]
	var excluded: Dictionary[Vector2i, bool] = {}
	for clear: Vector2i in ZoneDepth._kept_clear(depth):
		excluded[clear] = true
	var start: Variant = layout_data.get("start", ZoneDepth.START_CELL)
	if start is Vector2i:
		excluded[start] = true
	excluded[ZoneDepth.UP_CELL] = true
	for find: Variant in layout_data.get("finds", []):
		if find is Dictionary and (find as Dictionary).get("cell") is Vector2i:
			excluded[(find as Dictionary)["cell"]] = true
	for vent: Variant in ZoneHazards.vents_for(world_seed, zone, depth, day):
		if vent is Dictionary and (vent as Dictionary).get("cell") is Vector2i:
			excluded[(vent as Dictionary)["cell"]] = true
	var fall: Variant = layout_data.get("fall", {})
	if fall is Dictionary:
		for blocked: Variant in (fall as Dictionary).get("cells", []):
			if blocked is Vector2i:
				excluded[blocked] = true

	var base: int = ZoneDepth.stream(world_seed, zone, depth, day)
	var first: int = ZoneDepth.draw(base, DRAW_TAG, rooms.size())
	for offset: int in rooms.size():
		var room: Rect2i = rooms[(first + offset) % rooms.size()]
		# Twice the cell, so an even-sized room still has a centre to measure from.
		var centre_twice: Vector2i = room.position + room.end - Vector2i.ONE
		var nearest: Array[Vector2i] = []
		var best_distance: int = room.size.length_squared() * 4 + 1
		for candidate: Vector2i in ZoneDepth.floor_cells(grid, room):
			if excluded.has(candidate):
				continue
			var distance: int = (candidate * 2 - centre_twice).length_squared()
			if distance < best_distance:
				nearest.clear()
				best_distance = distance
			if distance == best_distance:
				nearest.append(candidate)
		if not nearest.is_empty():
			return nearest[ZoneDepth.draw(base, TIE_TAG, nearest.size())]
	return NO_CELL


## The skylight's floor position, or Vector3.INF when there is none.
static func position(layout_data: Dictionary, world_seed: int, zone: String, depth: int, day: int) -> Vector3:
	var chosen: Vector2i = cell(layout_data, world_seed, zone, depth, day)
	if chosen == NO_CELL:
		return Vector3.INF
	var grid: Variant = layout_data.get("grid", PackedStringArray())
	if grid is PackedStringArray and not (grid as PackedStringArray).is_empty():
		return TunnelRock.at_in(grid, chosen)
	return TunnelRock.at(chosen)


## A pale shaft of sky from the floor to the roof, a soft pool of light, and
## loose rubble under the hole. No collision and no Light3D: the depth's light
## budget is already spent, so the pool is unshaded (self-lit) only.
static func build(parent: Node3D, at: Vector3) -> Node3D:
	var skylight := Node3D.new()
	skylight.name = "LavaSkylight"
	skylight.position = at
	parent.add_child(skylight)

	SkyShaft.add_to(skylight, SKY_COLOR.lightened(0.35), BEAM_RADIUS_M, BEAM_HEIGHT_M, BEAM_ALPHA, POOL_ALPHA, 12)
	var rubble: MeshInstance3D = RoundKit.node(skylight, "Rubble", "lava_skylight_rubble", _rubble)
	rubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return skylight


## Rounded stones that fell with the roof, in loose groups: a big one, and smaller ones against it.
static func _rubble(kit: RoundKit) -> void:
	for group: Vector3 in RUBBLE_GROUPS:
		var way: float = deg_to_rad(group.x)
		var middle := Vector3(cos(way), 0, sin(way)) * RUBBLE_RADIUS_M * group.y
		for i: int in int(group.z):
			var pick: float = fposmod(sin(group.x + i * 12.9) * 4375.85, 1.0)
			var size: float = RUBBLE_SIZE_M * (2.3 if i == 0 else 0.75 + 0.9 * pick)
			var beside: float = way + TAU * (i / group.z + 0.2 * pick)
			var out: Vector3 = Vector3(cos(beside), 0, sin(beside)) * (0.0 if i == 0 else 0.17 + 0.13 * pick + size * 0.3)
			var tone: Color = DUST_COLOR.darkened(0.22 * pick) if i % 2 == 0 else DUST_COLOR.lightened(0.14 * pick)
			kit.ball(Vector3(size, size * 0.72, size * 0.84), tone, middle + out + Vector3.UP * size * 0.24, Vector3(12.0 * pick, pick * 300.0, 9.0), 9)

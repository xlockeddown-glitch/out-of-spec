class_name BotBath
extends RefCounted

const PATCHES := 9
const CLEAN := (1 << PATCHES) - 1
const FINDS := ["seed_stock", "nutrient_pack", "hydro_tomato", "hydro_berries"]
const LATER := "Come back to the tub in the dome."

static func deal(world: int, day: int) -> Dictionary:
	var roll := ZoneDepth.stream(world, "bath", 0, day)
	var face := ZoneDepth.draw(roll, 0, 100)
	var tier := 0
	for rarity: String in MugCall.TIERS:
		face -= int(Fishing.rarity_weight(rarity))
		if face < 0:
			break
		tier += 1
	return {"style": (day + ZoneDepth.draw(ZoneDepth.stream(world, "hat", 0, 0), 0, 3)) % 3,
		"duck": ZoneDepth.draw(roll, 1, 16) == 0, "rarity": MugCall.TIERS[tier],
		"good": FabRules.COLLECTIBLE_INPUT + FINDS[tier]}

static func seconds(level: int, mode: int) -> float:
	return (2.65 - minf(level, 40) * 0.01) * MinigameSettings.speed_factor(mode)

static func done(book: Dictionary, day: int, who: String) -> bool:
	return 0 in KnockStones.today(book, day).get("done", {}).get(who, [])

# Leave the door and the 0.6 m aisle round the fish tank alone. Even hidden stands
# keep their space. The tub itself never enters the walking or furniture maps.
static func place(walk: DomeWalk) -> Vector2:
	var boxes: Array[Rect2] = walk._low_parts.duplicate()
	for item: Clickable in walk.stations:
		if walk.is_ancestor_of(item) or item.is_in_group(NpcView.CLICK_GROUP):
			continue
		var at := walk.point(item)
		boxes.append(Rect2(at.x, at.z, 0, 0).grow(0.4))
		for node: Node in item.get_children():
			if node is CollisionShape3D and node.shape is BoxShape3D:
				var size: Vector3 = node.shape.size
				var box: AABB = node.global_transform * AABB(-size * 0.5, size)
				boxes.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	var legs: Array[PackedVector2Array] = []
	for id: String in NpcRounds.ids():
		var points := NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i].zone == NpcRounds.DOME and points[i - 1].zone == NpcRounds.DOME:
				legs.append(PackedVector2Array([points[i - 1].at, points[i].at]))
	var best := Vector2.INF
	var cost := INF
	for cell: Vector2i in walk.room_cells():
		var p := DomeWalk.FLOOR.position + Vector2(cell) * DomeWalk.CELL
		var d := p.distance_squared_to(Vector2(1.65, 2.65))
		if d >= cost or p.y < 0.5 or p.y > 4.8 or absf(p.x) > 4.8:
			continue
		if boxes.any(func(b: Rect2) -> bool: return p.distance_to(p.clamp(b.position, b.end)) < 1.28):
			continue
		if legs.any(func(l: PackedVector2Array) -> bool: return p.distance_to(Geometry2D.get_closest_point_to_segment(p, l[0], l[1])) < 1.12):
			continue
		best = p
		cost = d
	return best

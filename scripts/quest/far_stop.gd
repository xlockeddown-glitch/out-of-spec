class_name FarStop
extends RefCounted
## Host check: is who within reach metres of a spot in a far zone at one depth.
## Hub decks and moon depths keep poses in on_moon. On-foot crawls keep them in in_zone.
## The place table has to agree with place_of and depth_of.


static func pose(farm: Node, who: String, zone: String, depth: int) -> Array:
	if farm.place_of(who) != zone or farm.depth_of(who) != depth:
		return []
	var walkers: Node = farm._walkers()
	if walkers.is_in_zone(who, zone):
		var entry: Dictionary = walkers.in_zone[who]
		if int(entry.get("depth", -1)) != depth:
			return []
		var crawled: Array = entry.get("pose", [])
		return crawled if walkers.is_pose(crawled) else []
	var stood: Array = walkers.moon_poses(CoopWalkers.moon_room(zone, depth)).get(who, [])
	return stood if walkers.is_pose(stood) else []


static func at(farm: Node, who: String, zone: String, spot_at: Vector3, depth: int = 0, reach: float = 9.0) -> bool:
	# Nobody works in bed or on the way between two places.
	if farm.is_camping(who) or farm._in_transit.has(who):
		return false
	var stood: Array = pose(farm, who, zone, depth)
	if stood.is_empty():
		return false
	var spot: Vector3 = farm._walkers().spot(stood)
	return Vector2(spot.x - spot_at.x, spot.z - spot_at.z).length() <= reach

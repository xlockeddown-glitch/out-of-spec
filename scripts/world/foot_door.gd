class_name FootDoor
extends RefCounted
## Slice 1237: The Maybe and the colony ruin also let in someone who walks up to the door. Whoever
## walked in comes out on foot in front of the door; whoever drove is back in the parked rover.
## Distances and copy are [PLACEHOLDER].

## How near the doorstep E goes in.
const REACH_M: float = 3.0
## Host: how far from the doorstep a guest was last seen. Their last steps can be lost.
const HOST_REACH_M: float = 5.0
const RUIN_VERB: String = "Go into the old habitat"
## Where someone stands at the door: clear of the steps, and of a rover parked on the pad. The
## habitat's round hatch faces south, away from its pad.
const MAYBE_STEP := Vector2(-59.3, -45.2)
const RUIN_STEP := Vector2(96.1, 15.5)

## This screen's own player walked in. Read when the farm comes back.
static var on_foot: bool = false


## The doorstep of `area_id`, or Vector2.INF for a room that has no such door.
static func step_of(area_id: String) -> Vector2:
	if area_id == MaybeShed.ID:
		return MAYBE_STEP
	return RUIN_STEP if ColonyRuin.is_ruin(area_id) else Vector2.INF


static func spot_of(area_id: String, dug: Dictionary) -> Vector3:
	var step: Vector2 = step_of(area_id)
	return Vector3(step.x, Terrain.height(step, dug), step.y)


## The door beside `foot`: {"area", "at", "verb"}, or {}.
static func door_near(foot: Vector2) -> Dictionary:
	for door: Array in [[MaybeShed.ID, MaybeShed.VERB], [ColonyRuin.ID, RUIN_VERB]]:
		var step: Vector2 = step_of(door[0])
		if foot.distance_to(step) <= REACH_M:
			return {"area": door[0], "at": step, "verb": door[1]}
	return {}

class_name Motorcycle
extends RefCounted
## What the motorcycle's model decides, in one place, and the id of its sidecar.
## The ATV stands in for now. New art changes only this first group.

const MODEL := "res://assets/voxels_cute/atv.glb"
const WHEEL_RADIUS_M: float = 0.215
## How many of the wheels, counted from the first, turn with the bars.
const STEERED_WHEELS: int = 2
const SEAT_HEIGHT_M: float = 0.55
const GRIP_LEFT := Vector3(-0.28, 0.9, -0.4)
const GRIP_RIGHT := Vector3(0.28, 0.9, -0.4)
## Where the right boot rests. The left one mirrors it.
const FOOT_REST := Vector3(0.35, 0.25, -0.1)
## The passenger's hips, from the ground under the driver.
const SIDECAR_SEAT := Vector3(0.95, 0.5, 0.15)
const SIDECAR_SCALE: float = 0.78

## A sidecar's id is this and its driver's id, as a cart's is GolfCart.ID and its owner's.
const ID := "bike_"


static func here(walkers: Node, who: String) -> bool:
	return walkers.out.has(who) and walkers.rolling.get(who) == BuiltWheels.MOTORCYCLE


static func has_company(walkers: Node, who: String) -> bool:
	return walkers.rolling.get(who) == BuiltWheels.MOTORCYCLE and not walkers.passengers_of(ID + who).is_empty()

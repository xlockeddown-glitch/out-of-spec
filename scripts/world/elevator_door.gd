class_name ElevatorDoor
extends RefCounted
## The brass door in the Valles canyon's north wall (slice 531): where it stands, and a plain
## model of it. Sizes and colors are [PLACEHOLDER].

## Cells along the plan's top row. No talus heap reaches it in any of the three plans.
const CELL_X: int = 15
const WIDE_M: float = 3.0
const TALL_M: float = 3.4
## Deeper than the canyon wall's furthest step onto the floor (VallesLook.WALL_OFFSET_M), so
## no strata stand in front of the leaves.
const DEEP_M: float = 0.6
## The leaves' middle, in front of the frame's.
const LEAF_Z_M: float = 0.15
## How far the rock behind the door stands back: the cute look's outcrops bulge through the wall.
const ROCK_BACK_M: float = 1.0
const BRASS := Color("#d8a540")
const LEAF := Color("#9c7430")
const DARK := Color("#3a2a33")


static func cell_for(plan: Dictionary) -> Vector2i:
	return Vector2i(CELL_X, int(plan["top"]))


static func hub_position() -> Vector3:
	return TunnelRock.at_in(VallesDepth.hub_grid(), cell_for(VallesDepth.plan()))


## The rover is parked close enough, over the ground. Co-op asks too.
static func near_hub(at: Vector3) -> bool:
	var spot: Vector3 = hub_position()
	return Vector2(at.x - spot.x, at.z - spot.z).length() <= ZoneDepth.REACH_M


## The door, facing south, its back to the wall on the north side of its cell.
static func model() -> Node3D:
	var door := Node3D.new()
	door.name = "Door"
	door.position = hub_position() + Vector3(0.0, 0.0, -(TunnelRock.CELL_M - DEEP_M) / 2.0)
	if CuteLook.enabled():
		ElevatorDoorArt.build(door)
		return door
	for side: float in [-1.0, 1.0]:
		_box(door, Vector3(0.25, TALL_M, DEEP_M), Vector3(side * (WIDE_M - 0.25) / 2.0, TALL_M / 2.0, 0.0), BRASS)
	_box(door, Vector3(WIDE_M, 0.3, DEEP_M), Vector3(0.0, TALL_M - 0.15, 0.0), BRASS)
	_box(door, Vector3(WIDE_M - 0.5, TALL_M - 0.3, 0.1), Vector3(0.0, (TALL_M - 0.3) / 2.0, LEAF_Z_M), LEAF)
	_box(door, Vector3(0.06, TALL_M - 0.5, 0.04), Vector3(0.0, (TALL_M - 0.3) / 2.0, LEAF_Z_M + 0.07), DARK)
	_box(door, Vector3(0.12, 0.5, 0.12), Vector3(0.35, 1.3, LEAF_Z_M + 0.1), BRASS)
	return door


## Where a rock block of the canyon stands: set back when it is behind the door, else as it was.
## The band wall in front hides the gap.
static func rock_behind(block: Transform3D) -> Transform3D:
	var door: Vector3 = hub_position()
	var reach: float = (WIDE_M + block.basis.get_scale().x) / 2.0 + 0.4
	var north: float = door.z - TunnelRock.CELL_M / 2.0
	if block.origin.z < north and block.origin.z > north - TunnelRock.CELL_M and absf(block.origin.x - door.x) < reach:
		block.origin.z -= ROCK_BACK_M
	return block


static func _box(into: Node3D, size: Vector3, at: Vector3, tint: Color) -> void:
	into.add_child(TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(tint)))

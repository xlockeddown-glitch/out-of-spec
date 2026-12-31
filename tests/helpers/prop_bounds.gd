class_name PropBounds
extends RefCounted
## The space a prop's meshes take, for tests of where it stands and how big it is.


static func meshes(node: Node3D) -> Array[MeshInstance3D]:
	var pieces: Array[MeshInstance3D] = []
	for found: Node in node.find_children("*", "MeshInstance3D", true, false):
		pieces.append(found as MeshInstance3D)
	return pieces


## The box round everything drawn under `node`, in the world.
static func of(node: Node3D) -> AABB:
	var box := AABB()
	var first: bool = true
	for piece: MeshInstance3D in meshes(node):
		var part: AABB = piece.global_transform * piece.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


## Why `node` is not a heap to find on the floor at `floor_at` (in the world), or "".
static func heap_problem(node: Node3D, floor_at: Vector3) -> String:
	var box: AABB = of(node)
	var middle: Vector3 = box.get_center() - floor_at
	if absf(box.position.y - floor_at.y) > 0.1:
		return "The heap's lowest point is %.2f m off the floor." % (box.position.y - floor_at.y)
	if Vector2(middle.x, middle.z).length() > 0.4:
		return "The heap is not on its cell: %s." % middle
	var wide: float = maxf(box.size.x, box.size.z)
	if wide < 0.5 or wide > 2.0 or box.size.y < 0.25 or box.size.y > 1.4:
		return "The heap is the wrong size: %s." % box.size
	return ""

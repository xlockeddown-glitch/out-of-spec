class_name LiftBeacon
extends RefCounted
## Amber marker post beside every lift, so the lift reads from afar (the way-up beacon is teal).
## Built from the lift's own position only (seeded for the zone depths via ZoneDepth.lift_position, the fixed
## MoonDepth.LIFT_AT for the Outer Moons' depth 3), with no collision, so host and guest match.

const EMISSION_ENERGY := 2.6  # [PLACEHOLDER]
const AMBER := Color("#ffb000")
const POST_SIZE := Vector3(0.14, 2.4, 0.14)  # [PLACEHOLDER] Thin: it never narrows a lane.
## Corner of the lift deck, in front of the gantry and clear of the approach lane (the deck is 2.55 m).
const LIFT_OFFSET := Vector3(1.6, 0.0, 1.6)  # [PLACEHOLDER]


static func add_to_lift(lift: Node3D) -> void:
	var beacon := make()
	beacon.position = LIFT_OFFSET
	lift.add_child(beacon)


## A beacon at `at` (a lift's position plus LIFT_OFFSET is built by the caller) under `parent`.
static func add_at(parent: Node3D, at: Vector3) -> void:
	var beacon := make()
	beacon.position = at
	parent.add_child(beacon)


static func make() -> Node3D:
	var beacon := Node3D.new()
	beacon.name = "LiftBeacon"
	var amber := StandardMaterial3D.new()
	amber.albedo_color = AMBER
	amber.emission_enabled = true
	amber.emission = AMBER
	amber.emission_energy_multiplier = EMISSION_ENERGY
	var box := BoxMesh.new()
	box.size = POST_SIZE
	box.material = amber
	var post := MeshInstance3D.new()
	post.name = "Post"
	post.mesh = box
	post.position.y = POST_SIZE.y * 0.5
	beacon.add_child(post)
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(0.34, 0.34, 0.34)
	cap_mesh.material = amber
	var cap := MeshInstance3D.new()
	cap.name = "Lamp"
	cap.mesh = cap_mesh
	cap.position.y = POST_SIZE.y + 0.17
	beacon.add_child(cap)
	return beacon

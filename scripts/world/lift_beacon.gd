class_name LiftBeacon
extends RefCounted
## Amber marker post beside every lift, so the lift reads from afar (the way-up beacon is teal).
## Built from the lift's own position only (seeded for the zone depths via ZoneDepth.lift_position, the fixed
## MoonDepth.LIFT_AT for the Outer Moons' depth 3), with no collision, so host and guest match.

const CuteProps = preload("res://scripts/world/cute_props.gd")

const EMISSION_ENERGY := 2.6  # [PLACEHOLDER]
const AMBER := Color("#ffb000")
## A broken lift's beacon is dim and dull red, not amber: it reads as dead from afar. It follows the synced
## repair state (GameState.is_lift_repaired), so host and guest see the same look.
const BROKEN := Color("#6a2418")
const BROKEN_ENERGY := 0.25  # [PLACEHOLDER]
const POST_SIZE := Vector3(0.14, 2.4, 0.14)  # [PLACEHOLDER] Thin: it never narrows a lane.
## Corner of the lift deck, in front of the gantry and clear of the approach lane (the deck is 2.55 m).
const LIFT_OFFSET := Vector3(1.6, 0.0, 1.6)  # [PLACEHOLDER]


static func add_to_lift(lift: Node3D, repaired: bool = true) -> void:
	var beacon := make(repaired)
	beacon.position = LIFT_OFFSET
	lift.add_child(beacon)


## A beacon at `at` (a lift's position plus LIFT_OFFSET is built by the caller) under `parent`.
static func add_at(parent: Node3D, at: Vector3, repaired: bool = true) -> void:
	var beacon := make(repaired)
	beacon.position = at
	parent.add_child(beacon)


static func make(repaired: bool = true) -> Node3D:
	var beacon := Node3D.new()
	beacon.name = "LiftBeacon"
	var amber := _material(repaired)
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
	if CuteLook.enabled():
		CuteProps.marker(post, cap)
		post.material_override = amber
		cap.material_override = amber
	return beacon


static func _material(repaired: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var colour: Color = AMBER if repaired else BROKEN
	mat.albedo_color = colour
	mat.emission_enabled = true
	mat.emission = colour
	mat.emission_energy_multiplier = EMISSION_ENERGY if repaired else BROKEN_ENERGY
	return mat


## Restyles a built beacon when the lift's repair changes (the moon and belt scenes do not rebuild).
static func set_repaired(beacon: Node3D, repaired: bool) -> void:
	if not is_instance_valid(beacon):
		return
	var mat := _material(repaired)
	for part: String in ["Post", "Lamp"]:
		var mesh := beacon.get_node_or_null(part) as MeshInstance3D
		var box: BoxMesh = null if mesh == null else mesh.mesh as BoxMesh
		if box != null:
			box.material = mat
		elif mesh != null and CuteLook.enabled():
			mesh.material_override = mat


## True when the beacon is drawn in its broken look.
static func is_broken(beacon: Node3D) -> bool:
	if not is_instance_valid(beacon):
		return false
	var mesh := beacon.get_node_or_null("Lamp") as MeshInstance3D
	var box: BoxMesh = null if mesh == null else mesh.mesh as BoxMesh
	if box == null:
		if mesh != null and CuteLook.enabled():
			var glow := mesh.material_override as StandardMaterial3D
			return glow != null and glow.emission_energy_multiplier < EMISSION_ENERGY * 0.5
		return false
	var mat := box.material as StandardMaterial3D
	return mat != null and mat.emission_energy_multiplier < EMISSION_ENERGY * 0.5

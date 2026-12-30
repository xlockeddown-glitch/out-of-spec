class_name WayUpBeacon
extends RefCounted
## Visual exit landmark for the floors below the hub.

const MODEL_PATH := "res://assets/voxels/way_up_beacon_post.glb"
const VOXEL_M := 0.1
const EMISSION_ENERGY := 2.8  # [PLACEHOLDER]
const PAD_OFFSET := Vector3(1.15, 0.04, 1.0)  # [PLACEHOLDER] Off centre, on top of the slab.
## [PLACEHOLDER] The way home's sign on a hub's own pad, in the phone's words.
const SIGN_HOME: String = "WAY HOME"
const SIGN_LENT: String = "TUNNEL MOUTH"
const SIGN_AT := Vector3(0.0, 1.0, 0.0)
const HATCH_OFFSET := Vector3(1.32, 0.0, 1.0)  # [PLACEHOLDER] On the deck, just off a 2 m hatch rim.


static func wanted(depth: int) -> bool:
	return depth >= 1


static func add_to_pad(pad: Node3D, depth: int) -> void:
	CaveLanding.add_to(pad, ZoneDepth.local_zone)
	if wanted(depth):
		var beacon := make()
		beacon.position = PAD_OFFSET
		pad.add_child(beacon)
		if ZoneDepth.local_zone == MineDepth.ZONE:  # its post stops a mine cart
			MineCart.obstacle(beacon, Vector3.ZERO, Vector3(0.6, 3.0, 0.6))
	else:
		pad.add_child(TunnelLook.label(SIGN_LENT if GameState.rover_lent else SIGN_HOME, SIGN_AT))


## For the walker depths with no exit pad: a beacon at `at` (the way up plus an offset) under `parent`.
static func add_at(parent: Node3D, at: Vector3) -> void:
	var beacon := make()
	beacon.position = at
	parent.add_child(beacon)


static func make() -> Node3D:
	var beacon := Node3D.new()
	beacon.name = "WayUpBeacon"
	if ResourceLoader.exists(MODEL_PATH, "PackedScene"):
		var packed := load(MODEL_PATH) as PackedScene
		if packed != null and packed.can_instantiate():
			var model := packed.instantiate() as Node3D
			model.scale = Vector3.ONE * VOXEL_M  # the model is built in voxels
			var lamp := model.find_child("emit_light", true, false) as MeshInstance3D
			if lamp != null and lamp.mesh != null:
				var material := lamp.get_active_material(0) as StandardMaterial3D
				if material != null and material.emission_enabled:
					var bright := material.duplicate() as StandardMaterial3D
					bright.emission_energy_multiplier = EMISSION_ENERGY
					lamp.set_surface_override_material(0, bright)
					beacon.add_child(model)
					return beacon
			model.free()

	var box := BoxMesh.new()
	box.size = Vector3(0.6, 3.0, 0.6)
	var teal := StandardMaterial3D.new()
	teal.albedo_color = Color("#38e1c6")
	teal.emission_enabled = true
	teal.emission = teal.albedo_color
	teal.emission_energy_multiplier = EMISSION_ENERGY
	box.material = teal
	var fallback := MeshInstance3D.new()
	fallback.mesh = box
	fallback.position.y = box.size.y * 0.5
	beacon.add_child(fallback)
	return beacon

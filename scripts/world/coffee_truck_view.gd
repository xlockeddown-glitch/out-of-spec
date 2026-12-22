class_name CoffeeTruckView
extends Node3D
## Slice 425: draws The Ice Point (the iced coffee truck, Posy Brimble at the hatch) where the host
## has it (GameState.coffee_truck_pose), and the five timetable posts beside the parking spots.
## A guest hears the host about once a second, so the distance shown runs on toward it
## (CoffeeTruck.follow). The truck is solid for the rover and walkers (layer 1, like a wall), but
## the solid is switched off while the local player (on foot or in a rover) is inside it, or while
## it hops, and back on once they are clear, so nobody is ever pushed out or stuck.
##
## Every model is optional: a missing file draws a plain box stand-in, quietly.

const TRUCK_MODEL: String = "res://assets/voxels/coffee_truck.glb"
const WHEEL_MODEL: String = "res://assets/voxels/coffee_wheel.glb"
const VENDOR_MODEL: String = "res://assets/voxels/coffee_vendor.glb"
const CUP_MODEL: String = "res://assets/voxels/coffee_cup.glb"
const STOP_MODEL: String = "res://assets/voxels/coffee_stop.glb"
const BODY_SCALE: float = 0.1
const WORLD_LAYER: int = 1
const WHEEL_R_M: float = 0.42
const WHEEL_X_M: float = 0.95
const WHEEL_Z_M: Array[float] = [-1.4, 0.35, 1.35]
## Posy stands behind the counter, facing out of the hatch (+X).
const VENDOR_AT: Vector3 = Vector3(0.55, 0.8, 0.45)
## At the end of the counter, clear of her face.
const CUP_AT: Vector3 = Vector3(1.0, 1.35, 1.25)
## Posy sways a little while she serves (radians, and turns of the sway a second).
const SWAY: float = 0.16
const SWAY_HZ: float = 0.22
const BODY_SIZE: Vector3 = Vector3(2.2, 2.4, 4.4)
const BOB_M: float = 0.02
## On the move the solid goes off this far before the truck reaches somebody, and comes back
## once they are CLEAR_M further off.
const NEAR_M: float = 0.1
const CLEAR_M: float = 0.35
## Parked, it is off only for somebody at least this deep inside it, so walking or driving up
## against the truck meets a solid side; it is on again once they are out by TOUCH_M.
const INSIDE_M: float = 0.12
const TOUCH_M: float = 0.02
const TURN_RATE: float = 8.0
## The timetable boards (on the model's -Z side) face the fixed camera (IsoCamera, yaw 45), so they read.
const BOARD_YAW: float = -PI * 0.75
## The posts stand larger than life, so the times read from the game camera.
const POST_SCALE: float = 1.3
## The lamp over the hatch, lit while it serves in the dark hours [PLACEHOLDER].
const LAMP_AT: Vector3 = Vector3(1.9, 2.5, 0.5)
const LAMP_FROM_H: float = 17.5
const LAMP_TO_H: float = 7.5
const HONK_FROM_S: float = 0.0

## Returns the local player's places as Vector3(x, z, radius): on foot or in the rover.
## Set by the farm scene; empty means nobody to guard.
var local_spots: Callable = Callable()
var _truck: Node3D
var _lean: Node3D
var _wheels: Array[Node3D] = []
var _vendor: Node3D
var _arm: Node3D
var _honk: Label3D
var _lamp: OmniLight3D
var _body: StaticBody3D
var _posts: Dictionary[String, Node3D] = {}
var _shown_s: float = -1.0
var _yaw: float = 0.0
var _spin: float = 0.0
var _time: float = 0.0
## Off until the first sync has put the truck in its place: a solid at the origin would press
## the rover that starts there down through the ground.
var _solid: bool = false
var _last_s: float = -1.0
var _pose: Dictionary = {}


static func make() -> CoffeeTruckView:
	var view := CoffeeTruckView.new()
	view.name = "CoffeeTruckView"
	return view


func _ready() -> void:
	_build_truck()
	_build_posts()
	set_process(true)


## The truck's current drawn pose (the host's, eased): see GameState.coffee_truck_pose.
func shown_pose() -> Dictionary:
	return _pose


## The id of the stop whose timetable post is nearest `at` within `reach`, or "".
func nearest_post_stop(at: Vector2, reach: float) -> String:
	var best: String = ""
	var best_d: float = reach
	for id: String in _posts:
		var post: Node3D = _posts[id]
		var d: float = Vector2(post.global_position.x, post.global_position.z).distance_to(at)
		if d <= best_d:
			best_d = d
			best = id
	return best


## True when `at` is within `reach` of the serving hatch of a truck that is serving.
func hatch_within(at: Vector2, reach: float) -> bool:
	var pose: Dictionary = GameState.coffee_truck_pose()
	if pose.is_empty() or not bool(pose.get("serving", false)):
		return false
	return Vector2(pose["hatch"]).distance_to(at) <= reach


func _process(delta: float) -> void:
	sync(delta)


func sync(delta: float) -> void:
	delta = clampf(delta, 0.0, 1.0) if is_finite(delta) else 0.0
	_time += delta
	var host: Dictionary = GameState.coffee_truck_pose()
	if host.is_empty() or _truck == null:
		if _truck != null:
			_truck.visible = false
		_set_solid(false)
		return
	_truck.visible = true
	var length: float = CoffeeTruck.loop_length()
	var host_s: float = host["s"]
	var hopping: bool = bool(host.get("hopping", false))
	if _shown_s < 0.0 or hopping:
		_shown_s = host_s
	else:
		_shown_s = CoffeeTruck.follow(_shown_s, host_s, delta)
	var state: Dictionary = GameState.coffee_truck.duplicate()
	state["s"] = _shown_s
	var pose: Dictionary = CoffeeTruck.pose(state, GameClock.get_hour())
	if pose.is_empty():
		pose = host
	_pose = pose
	var at: Vector2 = pose["at"]
	var lift: float = float(host.get("lift", 0.0))
	# Wheels turn with the distance driven.
	var moved: float = 0.0
	if _last_s >= 0.0 and length > 0.0:
		moved = fposmod(_shown_s - _last_s, length)
		if moved < length * 0.5 and not hopping:
			_spin += moved / WHEEL_R_M
	_last_s = _shown_s
	for wheel: Node3D in _wheels:
		wheel.rotation.x = _spin
	var driving: bool = bool(pose.get("driving", false))
	var bob: float = (sin(_time * 9.0) * BOB_M + BOB_M) if driving else 0.0
	_truck.position = _on_ground(at) + Vector3(0.0, bob + lift, 0.0)
	_yaw = lerp_angle(_yaw, float(pose["yaw"]) + PI, clampf(delta * TURN_RATE, 0.0, 1.0)) if _time > delta + 0.01 else float(pose["yaw"]) + PI
	_truck.rotation.y = _yaw
	_lean.rotation.x = -0.03 * lift if hopping else 0.0
	if _arm != null:
		var waving: bool = bool(pose.get("serving", false)) and fposmod(_time, 6.0) < 2.0
		_arm.rotation.z = (sin(_time * 8.0) * 0.5 - 0.6) if waving else 0.0
	if _vendor != null:
		var sway: float = sin(_time * TAU * SWAY_HZ) * SWAY if bool(pose.get("serving", false)) else 0.0
		_vendor.rotation.y = -PI / 2.0 + sway
	if _honk != null:
		_honk.visible = _honking(pose)
	if _lamp != null:
		var hour: float = GameClock.get_hour()
		_lamp.visible = bool(pose.get("serving", false)) and (hour >= LAMP_FROM_H or hour < LAMP_TO_H)
	# A guest's picture may still be rolling up to a truck the host has already stopped.
	_guard(at, float(pose["yaw"]), hopping, driving or moved > 0.001)


## `at` on the ground as it is now, dug cells and all.
func _on_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, Terrain.height(at, GameState.dug), at.y)


## Honks while it hops or waits for somebody in its way, but not while parked at a stop.
func _honking(pose: Dictionary) -> bool:
	if bool(pose.get("hopping", false)):
		return true
	if not bool(pose.get("held", false)):
		return false
	var here: Vector2 = pose["at"]
	for stop: Dictionary in CoffeeTruck.stops():
		if here.distance_to(stop["at"]) <= CoffeeTruck.AT_M + 0.5:
			return false
	return true


## The solid is off while hopping, while the truck drives up to anyone this game moves, and
## while anyone is inside the box; on when clear.
func _guard(at: Vector2, yaw: float, hopping: bool, driving: bool) -> void:
	if hopping:
		_set_solid(false)
		return
	var margin: float = NEAR_M + (0.0 if _solid else CLEAR_M)
	if not driving:
		margin = -INSIDE_M if _solid else TOUCH_M
	var blocked: bool = false
	if local_spots.is_valid():
		var spots: Variant = local_spots.call()
		if spots is Array:
			for spot: Variant in spots as Array:
				if spot is Vector3:
					var v: Vector3 = spot
					if CoffeeTruck.box_hits(at, yaw, Vector2(v.x, v.y), v.z + margin):
						blocked = true
	_set_solid(not blocked)


func _set_solid(on: bool) -> void:
	if _body == null or on == _solid:
		return
	_solid = on
	_body.collision_layer = WORLD_LAYER if on else 0


func _slot(path: String, scale_m: float, parent: Node3D, at: Vector3 = Vector3.ZERO) -> ModelSlot:
	var slot := ModelSlot.new()
	slot.model_path = path
	slot.model_scale = scale_m
	slot.position = at
	parent.add_child(slot)
	return slot


func _box(size: Vector3, color: Color, parent: Node3D, at: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	mesh.position = at
	parent.add_child(mesh)
	return mesh


func _build_truck() -> void:
	_truck = Node3D.new()
	_truck.name = "Truck"
	add_child(_truck)
	_lean = Node3D.new()
	_truck.add_child(_lean)
	var body_slot: ModelSlot = _slot(TRUCK_MODEL, BODY_SCALE, _lean)
	if not body_slot.has_model():
		_box(Vector3(2.2, 2.0, 4.4), Color(0.85, 0.9, 0.95), _lean, Vector3(0, 1.3, 0))
		_box(Vector3(0.1, 1.0, 1.9), Color(0.3, 0.2, 0.15), _lean, Vector3(1.1, 1.9, 0.55))
	for z: float in WHEEL_Z_M:
		for side: float in [-1.0, 1.0]:
			var holder := Node3D.new()
			holder.position = Vector3(WHEEL_X_M * side, WHEEL_R_M, z)
			_lean.add_child(holder)
			var slot: ModelSlot = _slot(WHEEL_MODEL, 0.05, holder)
			if not slot.has_model():
				var tire := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = WHEEL_R_M
				cyl.bottom_radius = WHEEL_R_M
				cyl.height = 0.3
				tire.mesh = cyl
				tire.rotation.z = PI / 2.0
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(0.12, 0.12, 0.14)
				tire.material_override = mat
				holder.add_child(tire)
				_box(Vector3(0.32, 0.06, 0.06), Color(0.6, 0.6, 0.6), holder, Vector3.ZERO)
			_wheels.append(holder)
	var vendor_slot: ModelSlot = _slot(VENDOR_MODEL, 0.05, _lean, VENDOR_AT)
	vendor_slot.rotation.y = -PI / 2.0
	_vendor = vendor_slot
	if vendor_slot.has_model():
		_arm = vendor_slot.find_child("arm_wave", true, false) as Node3D
	else:
		_box(Vector3(0.5, 1.2, 0.4), Color(0.8, 0.45, 0.4), vendor_slot, Vector3(0, 0.6, 0))
		_box(Vector3(0.3, 0.3, 0.3), Color(0.95, 0.8, 0.65), vendor_slot, Vector3(0, 1.4, 0))
	var cup_slot: ModelSlot = _slot(CUP_MODEL, 0.05, _lean, CUP_AT)
	if not cup_slot.has_model():
		_box(Vector3(0.18, 0.28, 0.18), Color(0.95, 0.95, 0.9), cup_slot, Vector3(0, 0.14, 0))
	_honk = Label3D.new()
	_honk.text = "Honk!"
	_honk.font_size = 64
	_honk.pixel_size = 0.01
	_honk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_honk.no_depth_test = true
	_honk.position = Vector3(0, 4.6, 0)
	_honk.visible = false
	_truck.add_child(_honk)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.84, 0.6)
	_lamp.light_energy = 2.0
	_lamp.omni_range = 4.5
	_lamp.position = LAMP_AT
	_lamp.visible = false
	_truck.add_child(_lamp)
	_body = StaticBody3D.new()
	_body.name = "TruckSolid"
	_body.collision_layer = 0
	_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = BODY_SIZE
	shape.shape = box
	shape.position = Vector3(0, BODY_SIZE.y / 2.0, 0)
	_body.add_child(shape)
	_truck.add_child(_body)


func _build_posts() -> void:
	for stop: Dictionary in CoffeeTruck.stops():
		var post_at: Vector2 = stop["post"]
		if not post_at.is_finite() or str(stop["id"]) == CoffeeTruck.HOME:
			continue
		var post := Node3D.new()
		post.name = "Post_%s" % str(stop["id"])
		post.position = _on_ground(post_at)
		post.rotation.y = BOARD_YAW
		post.scale = Vector3.ONE * POST_SCALE
		add_child(post)
		var slot: ModelSlot = _slot(STOP_MODEL, 0.05, post)
		if not slot.has_model():
			_box(Vector3(0.7, 0.7, 0.7), Color(0.35, 0.3, 0.28), post, Vector3(0, 0.35, 0))
			_box(Vector3(0.12, 2.5, 0.12), Color(0.4, 0.4, 0.45), post, Vector3(0, 1.25, 0))
			_box(Vector3(0.68, 0.7, 0.08), Color(0.92, 0.9, 0.82), post, Vector3(0, 1.25, -0.2))
		var label := Label3D.new()
		label.text = "%s-\n%s" % [CoffeeTruck.clock_text(stop["arrive"]), CoffeeTruck.clock_text(stop["until"])]
		label.font_size = 58
		label.line_spacing = -4.0
		label.pixel_size = 0.0032
		label.modulate = Color(0.15, 0.12, 0.1)
		label.outline_size = 0
		label.position = Vector3(0, 1.34, -0.4)
		label.rotation.y = PI
		post.add_child(label)
		_posts[str(stop["id"])] = post

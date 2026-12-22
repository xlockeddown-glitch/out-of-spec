class_name CuteFloors
extends RefCounted
## Lifts the cute look's outdoor floors clear of the ground and of each other, so two level faces
## never share a height and flicker (slice 364). Only meshes move: areas, triggers and colliders
## stay where the rules put them. Runs once, when the farm scene has been built.

## Metres. A floor's top must clear the ground under it by at least this.
const CLEAR_M: float = 0.03
## Bram's bay floor ends level with the ground in the model; his docking pad's deck ends 0.01 m under it.
const BAY_LIFT_M: float = 0.03
const DOCK_LIFT_M: float = 0.07
const GULCH_LIFT_M: float = 0.03
## Neighbouring Lab Quarter pads overlap at a corner, so each stands this much over the last.
const LAB_STEP_M: float = 0.015
## The sinkhole's discs and how far their sides go on down where the ground falls away.
const RIM_M: float = 0.04
const HOLLOW_M: float = 0.06
const SKIRT_M: float = 0.5


static func lift(world: Node3D) -> void:
	# Both looks: the ground rises under the sinkhole and used to bury half of its flat discs.
	_lift_sinkhole(world)
	if not CuteLook.enabled():
		return
	_raise(world.get_node_or_null("BramBay/Visual"), BAY_LIFT_M)
	_raise(world.get_node_or_null("RoverPadModel"), DOCK_LIFT_M)
	var gulch: Node = world.get_node_or_null("Gulch")
	if gulch != null:
		for tile: Node in gulch.get_children():
			_raise(tile, GULCH_LIFT_M)
	for i: int in LabQuarterDressing.ROAD_SPOTS.size():
		_raise(world.get_node_or_null("LabQuarterDressing/Pad_%d" % i), LAB_STEP_M * i)
		_raise(world.get_node_or_null("LabQuarterDressing/Antenna_%d" % i), LAB_STEP_M * i)
	_lift_maybe_base(world.get_node_or_null("MaybeShedEntrance"))
	_lift_ice_ramp(world.get_node_or_null("IceRamp"))


## A slot keeps its own place, with its hint and shapes; only the model in it goes up. Nothing
## else that is lifted here holds a shape: test_nothing_solid_moves_with_the_look watches that.
static func _raise(node: Node, by_m: float) -> void:
	if node is ModelSlot:
		(node as ModelSlot).raise_model(by_m)
	elif node is Node3D and not node is CollisionObject3D:
		(node as Node3D).position.y += by_m


static func _lift_sinkhole(world: Node3D) -> void:
	var rim := world.get_node_or_null("SinkholeRim") as CSGCylinder3D
	var hollow := world.get_node_or_null("SinkholeHollow") as CSGCylinder3D
	if rim == null or hollow == null:
		return
	var at: Vector3 = GameState.AQUIFER_PAD
	var ground: float = LandingDressing.highest_under(Vector4(at.x, at.z, rim.radius, rim.radius), {}, true)
	for disc: Array in [[rim, RIM_M], [hollow, HOLLOW_M]]:
		var cylinder: CSGCylinder3D = disc[0]
		cylinder.height = SKIRT_M
		cylinder.position.y = ground + disc[1] - SKIRT_M * 0.5


## The Maybe's base ends level with the ground at its middle, and the ground slopes under it.
static func _lift_maybe_base(shed: Node3D) -> void:
	if shed == null:
		return
	var base := shed.get_node_or_null("Base") as MeshInstance3D
	if base == null or base.mesh == null:
		return
	# The shed is turned a quarter, so the base's length runs along z.
	var half: Vector3 = base.mesh.get_aabb().size * 0.5
	var ground: float = LandingDressing.highest_under(Vector4(shed.position.x, shed.position.z, half.z, half.x), {}, true)
	base.position.y = ground + CLEAR_M - half.y - shed.position.y


## The ramp's low front edge comes out just over the ground in front of it.
static func _lift_ice_ramp(ramp: Node3D) -> void:
	if ramp == null:
		return
	var slab: MeshInstance3D = null
	for child: Node in ramp.get_children():
		if child is MeshInstance3D and absf((child as MeshInstance3D).rotation.x) > 0.01:
			slab = child
	if slab == null:
		return
	var half: Vector3 = (slab.mesh as Mesh).get_aabb().size * 0.5
	var lift_m: float = -INF
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var top: Vector3 = ramp.position + slab.transform * Vector3(x * half.x, half.y, z * half.z)
			lift_m = maxf(lift_m, Terrain.height(Vector2(top.x, top.z), {}, true) - top.y)
	ramp.position.y += lift_m + CLEAR_M

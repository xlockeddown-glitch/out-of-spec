class_name SatelliteRelay
extends Node3D
## Fixed uplink endpoint. Rovers raycast to `get_uplink_point()` for LOS.
## Place it low on the horizon so terrain/rocks can actually occlude it.
## Shows the optical silk upgrade from GameState (brighter beacon, spool in bay).

@export var relay_name: String = "SAT-RELAY 01"
## Dish position used as the ray target. Falls back to this node's origin.
@export var uplink_point: Node3D
@export var beacon: OmniLight3D
## Voxel model; its emit_fiber part lights up only while a spool is slotted.
@export var mast_model: ModelSlot
@export var beacon_energy_base: float = 1.0
@export var beacon_energy_upgraded: float = 6.0

## The mast model (relay_mast.glb, which has its own two-step concrete plinth) stands
## 3 m square and 17.5 m tall with the beacon; the dish centre is where the scene puts
## the Dish marker. Hover boxes read these.
const TOWER_HALF_M: float = 1.5
const TOP_M: float = 17.5
## Where the red tag hangs: on the leg nearest the camera, leaning the way the leg does.
const TAG_AT := Vector3(1.045, 2.35, 1.045)
const TAG_LEAN_DEG: float = -4.6
const DISH_AT := Vector3(2.0, 15.5, 2.0)
const DISH_HALF_M: float = 1.5


var _lamps: Array[MeshInstance3D] = []
var _poll_s: float = 0.0


func _ready() -> void:
	if mast_model:
		for part: String in ["emit_beacon", "emit_bay_lamp", "emit_fiber"]:
			var lamp := mast_model.find_child(part, true, false) as MeshInstance3D
			if lamp:
				_lamps.append(lamp)
	_process(0.0)
	GameState.relay_changed.connect(_apply_upgrade)
	_apply_upgrade(GameState.relay_slotted)


func _process(delta: float) -> void:
	_poll_s -= delta
	if _poll_s > 0.0:
		return
	_poll_s = RoadLamps.POLL_S
	var lit: bool = RoadLamps.glow_now()
	# Zone relays (no mast model) keep their beacon on; only the farm relay follows the road lamps.
	if beacon and mast_model:
		beacon.visible = lit
	for lamp: MeshInstance3D in _lamps:
		var mat := lamp.get_active_material(0) as BaseMaterial3D
		# ModelSlot gives each lamp a private material with black albedo.
		mat.emission_enabled = lit
		mat.albedo_color = Color.BLACK if lit else mat.emission


func get_uplink_point() -> Vector3:
	return uplink_point.global_position if uplink_point else global_position


func _apply_upgrade(slotted: bool) -> void:
	if beacon:
		beacon.light_energy = beacon_energy_upgraded if slotted else beacon_energy_base
	if mast_model:
		mast_model.set_part_visible("emit_fiber", slotted)

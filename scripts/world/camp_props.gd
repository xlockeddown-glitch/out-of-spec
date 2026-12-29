class_name CampProps
extends Node3D
## A zone hub's camp (Camp says where): a tent, a heater
## and a bedroll. Shown only once the farm has opened the camp; while it is shut the
## spot is bare floor and nothing changes for anyone. Shows only; no rules.

const CANVAS := Color(0.62, 0.55, 0.42)
const ROLL := Color(0.28, 0.34, 0.40)
const STEEL := Color(0.45, 0.48, 0.54)
const DARK := Color(0.12, 0.12, 0.13)
const EMBER := Color(0.95, 0.55, 0.2)
## The heater's glow [PLACEHOLDER].
const LIGHT_RANGE_M: float = 5.0
const LIGHT_ENERGY: float = 0.9
## The floor footprint of the tent's ground, which the trail (ZoneTrails) routes round [PLACEHOLDER].
const FOOTPRINT_M := Vector2(3.0, 3.0)

## [PLACEHOLDER] The tent's sign, in the phone's own word for it.
const SIGN: String = "CAMP"
const SIGN_AT := Vector3(0.8, 2.1, -0.8)  # Over the ridge, clear of the canvas and of a crawlspace's name beside it.

var _zone: String = ""
var _camp: Node3D
var _tent_body: StaticBody3D


func _init(zone: String = "") -> void:
	_zone = zone


func _ready() -> void:
	name = "Camp"
	_camp = Node3D.new()
	_camp.name = "CampSpot"
	_camp.position = Camp.position(_zone)
	add_child(_camp)
	if _zone in CoopWalkers.WALK_ZONES:
		_tent_body = TunnelWalker.prop_box(_camp, Vector3(0, 0.7, 0), Vector3(2.0, 1.4, 2.2))
	if _zone == Shuttle.DEIMOS:
		_camp.add_child(_part(HubRocks.canopy(), Vector3(0.0, 0.7, 0.0), null))
		_camp.add_child(_part(_box(Vector3(2.0, 0.04, 2.4)), Vector3(0.0, 0.02, 0.0), _flat(DARK)))
		_camp.add_child(_part(_box(Vector3(0.5, 0.14, 1.6)), Vector3(1.25, 0.07, 0.0), _flat(ROLL)))
		MoonProps.soften(_camp.get_child(-2))
		HubRocks.fitting(_camp.get_child(-1) as MeshInstance3D, "roll")
	else:
		FarCampArt.pitch(_camp, Camp.is_moon_camp(_zone))
	FarCampArt.stove(_camp, _glow(EMBER, 1.4))
	var light := OmniLight3D.new()
	light.position = Vector3(-1.25, 0.9, 0.9)
	light.light_color = EMBER
	light.omni_range = LIGHT_RANGE_M
	light.light_energy = LIGHT_ENERGY
	_camp.add_child(light)
	_camp.add_child(TunnelLook.label(SIGN, SIGN_AT, CANVAS))
	show_open(GameState.camps_open.has(_zone))
	GameState.camps_changed.connect(_on_camps_changed)


func _on_camps_changed() -> void:
	show_open(GameState.camps_open.has(_zone))


## Shown once the farm has opened this zone's camp.
func show_open(open: bool) -> void:
	if _camp != null:
		_camp.visible = open
		if _tent_body != null:
			_tent_body.set_deferred("collision_layer", TunnelWalker.PROP_LAYER if open else 0)


func is_shown() -> bool:
	return _camp != null and _camp.visible


static func _box(size: Vector3) -> Mesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.BLACK
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


static func _part(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	return part

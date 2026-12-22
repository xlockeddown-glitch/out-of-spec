class_name BenchRain
extends Node3D
## Rain over the calibration bench and nowhere else (Glitch Pack B): one small cloud, a
## narrow column of drops and a puddle, for as long as Glitches names a cause. This
## machine's picture of the synced farm: nothing is saved or sent, and nothing gets wet.
## With reduced effects the cloud and the puddle stay and no drops fall.

const CHECK_S: float = 0.5
## From the bench top (CalStation's origin). All [PLACEHOLDER].
const PLACE := Vector3(-0.1, 0.0, 0.3)
const CLOUD_Y: float = 1.35
const RADIUS: float = 0.36
const DROPS: int = 36
const FALL_S: float = 0.5
const WATER_COLOR := Color(0.55, 0.74, 0.95, 0.7)
## The cloud's blocks: place, size, and how light: darker underneath.
const PUFFS: Array[Array] = [
	[Vector3(0.0, 0.0, 0.0), Vector3(0.6, 0.1, 0.4), 0.62],
	[Vector3(-0.22, 0.09, 0.0), Vector3(0.26, 0.14, 0.3), 0.8],
	[Vector3(0.2, 0.08, 0.03), Vector3(0.3, 0.12, 0.32), 0.76],
	[Vector3(-0.02, 0.14, -0.02), Vector3(0.28, 0.18, 0.28), 0.88],
	[Vector3(0.04, 0.07, 0.12), Vector3(0.24, 0.1, 0.22), 0.82],
]

## The instrument it rains for, or "".
var cause: String = ""

var _drops: CPUParticles3D
var _wait: float = 0.0


static func attach(bench: Node3D) -> BenchRain:
	var rain := BenchRain.new()
	rain.name = "BenchRain"
	rain.position = PLACE
	bench.add_child(rain)
	return rain


func _ready() -> void:
	hide()
	for puff: Array in PUFFS:
		var block := BoxMesh.new()
		block.size = puff[1]
		var light: float = puff[2]
		# Unshaded: the lamps hang above it, so a lit cloud is black from below.
		_mesh(block, Vector3(0.0, CLOUD_Y, 0.0) + puff[0], Color(light * 0.94, light * 0.97, light)).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var pool := CylinderMesh.new()
	pool.top_radius = RADIUS
	pool.bottom_radius = RADIUS
	pool.height = 0.01
	pool.radial_segments = 10
	_mesh(pool, Vector3(0.0, 0.012, 0.0), WATER_COLOR)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.07, 0.012)
	drop.material = _paint(WATER_COLOR)
	_drops = CPUParticles3D.new()
	_drops.name = "Drops"
	_drops.emitting = false
	_drops.amount = DROPS
	_drops.lifetime = FALL_S
	_drops.mesh = drop
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.position = Vector3(0.0, CLOUD_Y - 0.1, 0.0)
	_drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drops.emission_box_extents = Vector3(RADIUS * 0.7, 0.0, RADIUS * 0.6)
	_drops.direction = Vector3.DOWN
	_drops.spread = 0.0
	# From the cloud to the bench top in one lifetime, so no drop goes through it.
	_drops.gravity = Vector3.ZERO
	_drops.initial_velocity_min = (CLOUD_Y - 0.15) / FALL_S
	_drops.initial_velocity_max = _drops.initial_velocity_min
	add_child(_drops)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = CHECK_S
		refresh(GameState, GameClock.get_day_index())


func refresh(farm: Node, day: int) -> void:
	cause = Glitches.of(farm, day)["rain"]
	visible = cause != ""
	_drops.emitting = visible and not GameSettings.reduced_effects()
	_drops.visible = not GameSettings.reduced_effects()


func falling() -> bool:
	return visible and _drops.emitting


## Adds it and returns its paint.
func _mesh(mesh: PrimitiveMesh, at: Vector3, color: Color) -> StandardMaterial3D:
	var paint: StandardMaterial3D = _paint(color)
	mesh.material = paint
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.position = at
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
	return paint


static func _paint(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.9
	if color.a < 1.0:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return paint

class_name UplinkBeam
extends MeshInstance3D
## Short telemetry beam from the rover antenna toward the satellite relay:
## cyan while the link is clear, red when line of sight is blocked. Readable
## at a glance from the isometric camera.

const COLOR_CLEAR := Color(0.3, 0.85, 1.0, 0.55)
const COLOR_BLOCKED := Color(1.0, 0.35, 0.37, 0.35)

## The beam stays solid for this share of its length, then fades to nothing at the tip [PLACEHOLDER].
const SOLID_SHARE: float = 0.35

static var _fade: GradientTexture2D

@export var rover: RoverController
@export var length_m: float = 7.0

var _material := StandardMaterial3D.new()


func _ready() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.03
	cyl.bottom_radius = 0.06
	cyl.height = length_m
	cyl.cap_top = false
	cyl.cap_bottom = false
	mesh = cyl
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_texture = _fade_texture()
	_material.texture_repeat = false
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.emission_enabled = true
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	if rover == null or rover.satellite_relay == null:
		visible = false
		return
	var from: Vector3 = get_parent_node_3d().global_position
	if CuteLook.enabled():
		var slot := rover.get_node_or_null("VisualRoot") as ModelSlot
		if slot != null and slot.has_model():
			# Receiver in cute_tractor.py model units, including the short stalk.
			var receiver := Vector3(2.5, 17.5, 4.5) + Vector3(-0.25, 1.0, -0.55).normalized() * 0.75
			from = slot.to_global(receiver * slot.model_scale)
	var to: Vector3 = rover.satellite_relay.get_uplink_point()
	if from.is_equal_approx(to):
		visible = false
		return
	var dir: Vector3 = (to - from).normalized()
	# Cylinder axis is +Y: build a basis whose Y points along the beam.
	var y: Vector3 = dir
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y)
	global_transform = Transform3D(Basis(x, y, z), from + dir * (length_m * 0.5))
	var c: Color = COLOR_CLEAR if rover.has_line_of_sight else COLOR_BLOCKED
	_material.albedo_color = c
	_material.emission = Color(c.r, c.g, c.b)
	visible = true


## White, clear at the tip. A cylinder's side runs from v 0 at its top to v 0.5 at its foot.
static func _fade_texture() -> GradientTexture2D:
	if _fade == null:
		var gradient := Gradient.new()
		gradient.set_offset(0, 0.0)
		gradient.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
		gradient.set_offset(1, (1.0 - SOLID_SHARE) * 0.5)
		gradient.set_color(1, Color.WHITE)
		_fade = GradientTexture2D.new()
		_fade.gradient = gradient
		_fade.width = 1
		_fade.height = 128
		_fade.fill_from = Vector2.ZERO
		_fade.fill_to = Vector2.DOWN
	return _fade

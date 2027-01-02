class_name PickupGlint
extends Node3D
## Two batches for a whole scene. The view supplies only its local player's available finds.

const EVERY_S: float = 0.2
## More spots than a day's finds. Past this the kept ones are old days' and go.
const KEPT_MOST: int = 400
const INK: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool sparkle;
uniform vec4 honey : source_color = vec4(1.0);
uniform vec4 rim : source_color = vec4(1.0);
varying float opacity;
varying float selected;

void vertex() {
	opacity = INSTANCE_CUSTOM.x;
	selected = INSTANCE_CUSTOM.y;
	if (sparkle) {
		// One slow rise, then rest. Stagger neighbours by their place on the ground.
		float t = min(1.0, fract(TIME * 0.25 + INSTANCE_CUSTOM.z) * 2.6);
		opacity *= sin(t * 3.14159);
		MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.), vec4(0.,1.,0.,0.),
			vec4(0.,0.,1.,0.), MODELVIEW_MATRIX[3]);
		VERTEX.xy *= 0.46 + 0.15 * selected;
		VERTEX.xy += vec2(0.36, 0.65 + t * 0.76);
	}
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float d;
	if (sparkle) {
		d = max(p.x, p.y) + 3.5 * p.x * p.y;
	} else {
		d = abs(length(p) - 0.78) / (0.125 + 0.055 * selected);
	}
	// A toasted edge keeps the cream readable on frost and pale sand.
	ALBEDO = mix(honey.rgb, rim.rgb, smoothstep(0.42, 0.72, d));
	ALPHA = opacity * (1.0 - smoothstep(0.77, 1.08, d));
}
"""

var rings: MultiMesh
var sparks: MultiMesh
var _draw: Callable
var _wait: float = 0.0
var _still: bool
## Where a find's ring lies and which way it leans, by spot: five looks at the ground for each ring.
## Kept while the ground is `_land`, all that Terrain.height reads besides the spot.
var _lies: Dictionary[Vector2, Array] = {}
var _land: Array = []


func _init(capacity: int, draw: Callable) -> void:
	name = "PickupGlint"
	_draw = draw
	var shader := Shader.new()
	shader.code = INK
	rings = _batch(shader, capacity, false)
	sparks = _batch(shader, capacity, true)


func _batch(shader: Shader, capacity: int, sparkle: bool) -> MultiMesh:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter(&"sparkle", sparkle)
	paint.set_shader_parameter(&"honey", Color("#fff2b0") if sparkle else Color("#ffda85"))
	paint.set_shader_parameter(&"rim", Color("#aa5431"))
	var quad := QuadMesh.new()
	quad.material = paint
	quad.orientation = PlaneMesh.FACE_Z if sparkle else PlaneMesh.FACE_Y
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_custom_data = true
	group.mesh = quad
	group.instance_count = capacity
	group.visible_instance_count = 0
	var drawing := MultiMeshInstance3D.new()
	drawing.multimesh = group
	drawing.extra_cull_margin = 2.0
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drawing)
	return group


func _ready() -> void:
	GameState.farm_loaded.connect(clear)
	GameSettings.bus().reduced_effects_changed.connect(refresh.unbind(1))


func clear() -> void:
	rings.visible_instance_count = 0
	sparks.visible_instance_count = 0
	_wait = 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		refresh()


func refresh() -> void:
	clear()
	_wait = EVERY_S
	_still = GameSettings.reduced_effects()
	# By what it holds, so a guest's ground from the host and another farm's count too.
	var land: Array = [GameState.dug.hash(), Terrain.level_points.hash(), Terrain.river_cut, Terrain.pucker_cut]
	if land != _land or _lies.size() > KEPT_MOST:
		_land = land
		_lies.clear()
	_draw.call(self)


static func strength(distance: float, selected: bool) -> float:
	return 1.0 if selected else lerpf(0.72, 0.12, smoothstep(8.0, 24.0, distance))


## The ground's upward direction at a spot, from its height a ring's reach away on each side.
static func tilt(at: Vector2, height: Callable) -> Vector3:
	var reach: float = 0.9
	return Vector3(
		float(height.call(at - Vector2(reach, 0))) - float(height.call(at + Vector2(reach, 0))), reach * 2.0,
		float(height.call(at - Vector2(0, reach))) - float(height.call(at + Vector2(0, reach)))).normalized()


## A ring of this width lying on the ground whose upward direction is up.
static func pose_at(at: Vector3, up: Vector3, diameter: float) -> Transform3D:
	var lean := Basis(Quaternion(Vector3.UP, up.normalized())).scaled(Vector3.ONE * diameter)
	return Transform3D(lean, at + up.normalized() * 0.065)


## Pass the ground's upward direction on a slope so the ring lies on it. Flat floors keep up.
func mark(at: Vector3, foot: Vector2, selected: bool, ring_only: bool = false, up: Vector3 = Vector3.UP) -> void:
	var spot := Vector2(at.x, at.z)
	var ink := Color(strength(spot.distance_to(foot), selected), float(selected), fposmod(at.x * 0.37 + at.z * 0.13, 1.0))
	var pose := pose_at(at, up, 2.1 if selected else 1.8)
	_stamp(rings, pose, ink)
	if not ring_only and not _still:
		_stamp(sparks, pose, ink)


## A find on the open ground: its ring lies on the slope there.
func mark_ground(spot: Vector2, foot: Vector2, selected: bool, ring_only: bool = false) -> void:
	if not _lies.has(spot):
		_lies[spot] = [ForageView._ground(spot), ForageView.lean(spot)]
	var lie: Array = _lies[spot]
	mark(lie[0], foot, selected, ring_only, lie[1])


static func _stamp(group: MultiMesh, pose: Transform3D, ink: Color) -> void:
	var i: int = group.visible_instance_count
	if i >= group.instance_count:
		return
	group.set_instance_transform(i, pose)
	group.set_instance_custom_data(i, ink)
	group.visible_instance_count = i + 1

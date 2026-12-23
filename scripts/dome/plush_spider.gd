class_name PlushSpider
extends Node3D
## A tarantula as a plush toy: the cute look's spider, for every species (PlushLooks). One
## mesh, one material and one draw for the whole animal, shared with every other of its kind;
## bones move its body, pedipalps and legs, and its feet stay where they stand. The fur is
## drawn only for a spider the camera is close to: the same mesh again in a few shells, so
## nothing is built when the closer look opens.
##
## What moves it: `pace` (walking), `idles`, `sulk`, `eating`, `drinking`, and for a molt
## `curl` (legs drawn in, as on her back) and `wash` (a colour over the whole coat).

## Fur shells, and how far the longest fur stands out (in the spider's own units).
const FUR_SHELLS: int = 6
const FUR_LONG: float = 0.03
## The fur comes on inside NEAR_M of the camera and goes beyond FAR_M. [PLACEHOLDER]
const NEAR_M: float = 1.15
const FAR_M: float = 1.4
## Beyond this she does not fidget: nobody could see it.
const LIFE_M: float = 14.0
## How many may wear fur at once, and how much further off than the nearest the second may be.
const FUR_MOST: int = 2
const FUR_BESIDE_M: float = 0.1
const LOOK_S: float = 0.25
## A plush is this big beside the rare looks' own models (one unit of its mesh, in metres).
const NATURAL: float = 0.3
## How she holds her head: a little to one side.
const TILT_DEG: float = 6.0
const STEP_RATE: float = 9.0
const STRIDE: float = 0.055
const LIFT: float = 0.05
## An old skin: pale, dry and a little see-through in colour only.
const HUSK_WASH := Color(0.86, 0.74, 0.55, 0.8)
const HUSK_SIZE: float = 0.94
## A molt, as the coat shows it: dull and grey before and while she sheds, pale and new after.
const DULL_WASH := Color(0.27, 0.26, 0.28, 0.68)
const SOFT_WASH := Color(0.98, 0.9, 0.84, 0.55)
const NO_WASH := Color(0.0, 0.0, 0.0, 0.0)
## A keeper's leg band: how far down the shin, how wide, and how far off the fur.
const BAND_AT: float = 0.42
const BAND_WIDE: float = 0.046
const BAND_PROUD: float = 0.003

const SHADER: String = """
shader_type spatial;
// One spider, skin and fur: `shell` is 0.0 for the skin and up to 1.0 for the fur's tips.
instance uniform float shell = 0.0;
instance uniform vec4 wash : source_color = vec4(0.0);
instance uniform float dry = 0.0;
uniform float fur_long = 0.03;
varying vec3 rest;
varying float kind;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	rest = CUSTOM0.xyz;
	kind = CUSTOM0.w;
	VERTEX += NORMAL * shell * fur_long * COLOR.a;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float k = dry > 0.5 && kind < 2.5 ? 0.0 : kind;
	if (shell > 0.0) {
		// A strand is a spot of the coat that is still there this far out.
		if (COLOR.a < 0.05 || grain(rest * 115.0) < mix(0.32, 0.8, shell)) {
			discard;
		}
		c *= 0.8 + 0.6 * shell;
	} else if (k < 0.25) {
		c *= 0.82 + 0.3 * grain(rest * 90.0);
	}
	// Her eyes keep their own colour under a wash; an old skin's are as dry as the rest of it.
	c = mix(c, wash.rgb, wash.a * (k > 0.75 && k < 2.5 ? 0.0 : 1.0));
	// A little bolder from across the room, where the fur is not drawn.
	c *= 1.0 + 0.3 * smoothstep(2.5, 6.0, -VERTEX.z);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	if (k < 0.25) {
		// Felt: the light catches the pile at the edges.
		c = mix(c, c * 1.5 + vec3(0.06), edge * 0.8 * (shell > 0.0 ? 0.4 : 1.0));
	} else if (k < 0.75) {
		METALLIC = 0.85;
		ROUGHNESS = 0.3;
		SPECULAR = 0.6;
	} else if (k < 1.5) {
		ROUGHNESS = 0.06;
		SPECULAR = 0.9;
		c = mix(c, vec3(0.25, 0.3, 0.4), edge * 0.5);
	} else if (k < 2.5) {
		EMISSION = c * 0.9;
	} else {
		ROUGHNESS = 0.12;
		SPECULAR = 0.8;
		EMISSION = c * (dry > 0.5 ? 0.0 : 0.55);
	}
	ALBEDO = c;
}
"""

static var _material: ShaderMaterial = null
static var _binds: Skin = null
## Those close enough for fur, and how far off each is.
static var _close: Dictionary[PlushSpider, float] = {}

var species: String = "curlyhair"
var form: PlushLooks.Form = PlushLooks.Form.ADULT
var husk: bool = false
## How fast she walks: 0.0 standing, 1.0 a full walk. Whoever moves her sets it.
var pace: float = 0.0
## False while something else poses her: no fidgeting then.
var idles: bool = true
var eating: bool = false
var drinking: bool = false
## 0.0 content, 1.0 tucked up in a sulk with her hands over her eyes.
var sulk: float = 0.0:
	set(value):
		_stale = _stale or value != sulk
		sulk = value
## 0.0 standing, 1.0 legs drawn in against her belly: for one on her back in a molt.
var curl: float = 0.0:
	set(value):
		_stale = _stale or value != curl
		curl = value
## A colour over the whole coat (its alpha is how much): pale after a molt, say.
var wash := Color(0.0, 0.0, 0.0, 0.0):
	set(value):
		if value != wash:
			wash = value
			_tint()
## True while a molt keeps her still: she does not look about, whatever else she may do.
var resting: bool = false
## True while she works her way out of her old skin: on her back, her legs stir.
var shedding: bool = false

var _made: PlushLooks.Build = null
var _bones: Skeleton3D = null
var _coat: MeshInstance3D = null
var _fur: Array[MeshInstance3D] = []
var _thigh_rest: Array[Transform3D] = []
var _shin_rest: Array[Transform3D] = []
var _near: bool = false
var _alive: bool = true
var _stale: bool = true
var _look_left: float = 0.0
var _clock: float = 0.0
var _gait: float = 0.0
var _walk: float = 0.0
var _eat: float = 0.0
var _drink: float = 0.0
var _tilt: float = 1.0
var _tilt_to: float = 1.0
var _tilt_left: float = 3.0
var _turn: int = 0


func _exit_tree() -> void:
	_close.erase(self)


## The material every plush spider is drawn with.
static func material() -> ShaderMaterial:
	if _material == null:
		var shader := Shader.new()
		shader.code = SHADER
		_material = ShaderMaterial.new()
		_material.shader = shader
		_material.set_shader_parameter(&"fur_long", FUR_LONG)
	return _material


## A species as a plush, the size the rare looks' own models are.
static func make(species_id: String, as_form: PlushLooks.Form = PlushLooks.Form.ADULT, old_skin: bool = false) -> PlushSpider:
	var out := PlushSpider.new()
	out.species = species_id
	out.form = as_form
	out.husk = old_skin
	out._assemble()
	return out


## Puts the plush of `species_id` in a tank's spider node in place of what is there, in the
## cute look only. True if the plush is there now.
static func dress(holder: Node3D, species_id: String) -> bool:
	if holder == null or not CuteLook.enabled():
		return false
	for child: Node in holder.get_children():
		if child is PlushSpider:
			return true
	for child: Node in holder.get_children():
		if child is Node3D:
			(child as Node3D).visible = false
	holder.add_child(make(species_id))
	return true


## The plush of `species_id` in place of a tank's model, under its name, in the cute look only.
## What stands there now, either way.
static func instead_of(model: Node3D, species_id: String) -> Node3D:
	if model == null or not CuteLook.enabled() or model is PlushSpider:
		return model
	var plush: PlushSpider = make(species_id)
	var holder: Node = model.get_parent()
	plush.rotation = model.rotation
	holder.remove_child(model)
	model.queue_free()
	plush.name = model.name
	holder.add_child(plush)
	return plush


## Gives a plush spider's tank an old skin that matches her, in place of the voxel one.
static func shed(exuvia: Node3D, model: Node3D) -> void:
	var her := model as PlushSpider
	if exuvia == null or her == null or exuvia.has_node(^"PlushHusk"):
		return
	for child: Node in exuvia.get_children():
		if child is Node3D:
			(child as Node3D).visible = false
	var skin: PlushSpider = make(her.species, her.form, true)
	skin.name = &"PlushHusk"
	skin.scale = her.scale * HUSK_SIZE
	skin.rotation.y = PI * 0.8
	exuvia.add_child(skin)


## Tells a spider how it feels, if it is a plush one.
static func feel(model: Node3D, sulking: float) -> void:
	var her := model as PlushSpider
	if her != null:
		her.sulk = sulking


## Tells a spider where in its molt it is and how far over on its back (0.0 to 1.0), if it is a
## plush one: dull and flat-coated before, legs up and stirring while it sheds, pale and still after.
static func molt(model: Node3D, stage: Molts.Stage, over: float) -> void:
	var her := model as PlushSpider
	if her == null:
		return
	her.resting = stage != Molts.Stage.BRIGHT
	her.shedding = stage == Molts.Stage.MOLTING
	her.curl = over
	her.wash = SOFT_WASH if stage == Molts.Stage.SOFT else NO_WASH if stage == Molts.Stage.BRIGHT else DULL_WASH


## True if `part` is a plush spider's own coat or fur, which shows a molt by itself.
static func wears(part: Node) -> bool:
	return part.get_parent() != null and part.get_parent().get_parent() is PlushSpider


## Tells a spider how it walks and what it is at, if it is a plush one.
static func walk(model: Node3D, speed: float, may_idle: bool, at_dish: bool = false, at_meal: bool = false) -> void:
	var her := model as PlushSpider
	if her != null:
		her.pace = speed
		her.idles = may_idle
		her.drinking = at_dish
		her.eating = at_meal


## A keeper's band around each front leg of the plush spider under `holder`, if there is one:
## "LegBandLeft" and "LegBandRight". Each rides its shin, so it stays on as she shifts.
static func band_legs(holder: Node3D, paint: Material) -> bool:
	var found: Array[Node] = holder.find_children("*", "Skeleton3D", true, false)
	var her: PlushSpider = null if found.is_empty() else found[0].get_parent() as PlushSpider
	if her == null:
		return false
	for side: int in 2:
		var leg: int = side * 4
		var rides := BoneAttachment3D.new()
		rides.name = &"LegBandLeftOn" if side == 0 else &"LegBandRightOn"
		her._bones.add_child(rides)
		rides.bone_idx = PlushLooks.LEG + leg * 2 + 1
		var ring := CylinderMesh.new()
		var around: float = her._made.shin_thick + FUR_LONG * her._made.leg_fuzz + BAND_PROUD
		ring.top_radius = around
		ring.bottom_radius = around
		ring.height = BAND_WIDE
		ring.radial_segments = 10
		ring.rings = 1
		ring.cap_top = false
		ring.cap_bottom = false
		var band := MeshInstance3D.new()
		band.name = &"LegBandLeft" if side == 0 else &"LegBandRight"
		band.mesh = ring
		band.material_override = paint
		var shin: Transform3D = _along(her._made.knees[leg], her._made.ankles[leg])
		band.transform = Transform3D(shin.basis, her._made.knees[leg].lerp(her._made.ankles[leg], BAND_AT))
		rides.add_child(band)
	return true


## How many fur shells are showing.
func fur_showing() -> int:
	return _fur.size() if _near else 0


func bones() -> Skeleton3D:
	return _bones


func build() -> PlushLooks.Build:
	return _made


func has_mark(mark: String) -> bool:
	return _made != null and _made.marks.has(mark)


## How many points of her coat are painted `colour` (of `kind`, if one is given): what a mark is made of.
func painted(colour: Color, kind: float = -1.0) -> int:
	var arrays: Array = _made.mesh.surface_get_arrays(0)
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var kinds: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var found: int = 0
	colour = colour.srgb_to_linear()
	for at: int in colours.size():
		var here: Color = colours[at]
		if absf(here.r - colour.r) + absf(here.g - colour.g) + absf(here.b - colour.b) < 0.03 \
				and (kind < 0.0 or is_equal_approx(kinds[at * 4 + 3], kind)):
			found += 1
	return found


func _assemble() -> void:
	name = &"PlushHusk" if husk else &"RareSpider" if RareSpiderLook.has_look(species) else &"PlushSpider"
	_made = PlushLooks.build(species, form, material())
	scale = Vector3.ONE * NATURAL * _made.size
	if _binds == null:
		_binds = Skin.new()
		for bone: int in PlushLooks.BONES:
			_binds.add_bind(bone, Transform3D.IDENTITY)
	_bones = Skeleton3D.new()
	_bones.name = &"Bones"
	for bone: int in PlushLooks.BONES:
		_bones.add_bone("b%d" % bone)
	add_child(_bones)
	_coat = _layer(&"Coat", 0.0)
	_coat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if husk else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for leg: int in PlushLooks.LEGS:
		_thigh_rest.append(_along(_made.hips[leg], _made.knees[leg]).affine_inverse())
		_shin_rest.append(_along(_made.knees[leg], _made.ankles[leg]).affine_inverse())
	_tilt = -1.0 if species.hash() % 2 == 0 else 1.0
	_tilt_to = _tilt
	_turn = species.hash() % 4
	_tint()
	_pose()
	set_process(not husk)


func _layer(part: StringName, shell: float) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = part
	out.mesh = _made.mesh
	out.skin = _binds
	_bones.add_child(out)
	out.set_instance_shader_parameter(&"shell", shell)
	return out


func _tint() -> void:
	var color: Color = HUSK_WASH if husk else wash
	for part: MeshInstance3D in ([_coat] as Array[MeshInstance3D]) + _fur:
		if part != null:
			part.set_instance_shader_parameter(&"wash", color)
			part.set_instance_shader_parameter(&"dry", 1.0 if husk else 0.0)


## Godot turns `_process` on again as a node enters the tree, so an old skin is stilled here too.
func _ready() -> void:
	set_process(not husk)


func _process(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0 or (_near and _coat.material_overlay != null):
		_look_left = LOOK_S
		_look()
	var busy: bool = pace > 0.0 or _walk > 0.0 or _eat != float(eating) or _drink != float(drinking)
	_walk = move_toward(_walk, minf(pace, 1.0), delta * 4.0)
	_eat = move_toward(_eat, float(eating), delta * 3.0)
	_drink = move_toward(_drink, float(drinking), delta * 2.0)
	_gait += delta * STEP_RATE * maxf(pace, 0.0)
	# She chews, laps and breathes over a meal or at her dish too, where she may not look about.
	var lively: bool = _alive and not GameSettings.reduced_effects() and (curl == 0.0 or shedding) and is_visible_in_tree()
	var fidgets: bool = lively and idles and sulk == 0.0 and not resting
	lively = lively and (fidgets or eating or drinking or shedding)
	if lively:
		_clock += delta
		_turn += 1
	if fidgets:
		_tilt_left -= delta
		if _tilt_left <= 0.0:
			_tilt_left = randf_range(4.0, 9.0)
			_tilt_to = -_tilt_to
		_tilt = move_toward(_tilt, _tilt_to, delta * 2.5)
	# Out of sight nothing is posed until she shows again.
	if not is_visible_in_tree():
		_stale = _stale or busy
		return
	# Far off, a fidget is drawn every fourth frame: nobody can tell.
	if busy or _stale or (lively and (_near or _turn % 4 == 0)):
		_pose()


## What changes slowly: whether the camera is close enough for the fur, or to see her at all.
func _look() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var away: float = camera.global_position.distance_to(global_position) if camera != null else INF
	_alive = away < LIFE_M
	# A coat that is dimmed or paled over (a molt) lies flat: the overlay cannot follow the fur.
	# An old skin is dry: it has no fur, and takes none from her beside it.
	var near: bool = away < (FAR_M if _near else NEAR_M) and is_visible_in_tree() and _coat.material_overlay == null and not husk
	# Fur is for the one being looked at (and her mate beside her), not for the neighbours.
	if near:
		_close[self] = away
		var nearer: int = 0
		var nearest: float = away
		for other: PlushSpider in _close:
			if other != self and _close[other] < away:
				nearer += 1
				nearest = minf(nearest, _close[other])
		near = nearer < FUR_MOST and away < nearest + FUR_BESIDE_M
	else:
		_close.erase(self)
	if near == _near:
		return
	_near = near
	if near and _fur.is_empty():
		for shell: int in FUR_SHELLS:
			var fur: MeshInstance3D = _layer(StringName("Fur%d" % (shell + 1)), float(shell + 1) / float(FUR_SHELLS))
			fur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_fur.append(fur)
		_tint()
	for fur: MeshInstance3D in _fur:
		fur.visible = near
		fur.material_overlay = null


## Sets every bone from how she feels and what she is at.
func _pose() -> void:
	_stale = false
	var tuck: float = 0.75 if husk else smoothstep(0.0, 1.0, sulk)
	var calm: float = 1.0 - maxf(tuck, curl)
	var t: float = _clock
	var chew: float = sin(t * 9.0)
	# The body: lower in a sulk, nose down at the dish or over a meal, a small bob when walking.
	var low: float = 0.05 * tuck + 0.035 * _drink + 0.02 * _eat
	var bob: float = 0.006 * sin(t * 1.7) * calm + 0.012 * absf(sin(_gait)) * _walk + 0.006 * chew * _eat
	var nose: float = -deg_to_rad(15.0) * _drink - deg_to_rad(9.0) * _eat + deg_to_rad(2.0) * sin(t * 1.1) * calm * (1.0 - _drink)
	var roll: float = deg_to_rad(TILT_DEG) * _tilt * calm * (1.0 - _drink) * (1.0 - _eat) + deg_to_rad(3.0) * sin(_gait) * _walk
	var body: Transform3D = _about(Vector3(0.0, 0.12, 0.0), Basis.from_euler(Vector3(nose, 0.0, roll)))
	body.origin.y += bob - low
	_bones.set_bone_pose(PlushLooks.BODY, body)
	var wag: float = 0.09 * sin(_gait) * _walk + 0.05 * sin(t * 9.0) * _eat
	var breath: float = 1.0 + 0.018 * sin(t * 2.3) * calm
	var abdomen := Transform3D(Basis.from_euler(Vector3(deg_to_rad(5.0) * tuck - nose * 0.6, wag, 0.0)).scaled_local(Vector3.ONE * breath), Vector3.ZERO)
	_bones.set_bone_pose(PlushLooks.ABDOMEN, body * _about(_made.neck, abdomen.basis))
	for side: int in 2:
		var mirror: float = -1.0 if side == 0 else 1.0
		# Hands over her eyes in a sulk, down on the ground to drink, to her mouth in turn to eat.
		var wave: float = sin(t * 1.3 + float(side) * 2.0) * 0.07 * calm
		var bite: float = 0.5 + 0.5 * sin(t * 9.0 + float(side) * PI)
		var pitch: float = wave - 0.95 * _drink - (0.35 + 0.4 * bite) * _eat + 0.1 * tuck - 0.7 * curl
		var yaw: float = (0.72 * tuck + 0.3 * _eat + 0.25 * curl) * mirror
		var arm: Transform3D = body * _about(_made.shoulders[side], Basis.from_euler(Vector3(pitch, yaw, 0.0)))
		_bones.set_bone_pose(PlushLooks.PALP + side * 2, arm)
		var bend: float = 0.5 * _drink + 0.35 * bite * _eat + 0.5 * curl
		_bones.set_bone_pose(PlushLooks.PALP + side * 2 + 1, arm * _about(_made.elbows[side], Basis.from_euler(Vector3(bend, 0.0, 0.0))))
	for leg: int in PlushLooks.LEGS:
		var mirror: float = -1.0 if leg < 4 else 1.0
		var hip: Vector3 = body * _made.hips[leg]
		var rest: Vector3 = _made.ankles[leg]
		var ankle: Vector3 = rest
		# Drawn in toward the body in a sulk.
		ankle = ankle.lerp(Vector3(_made.hips[leg].x * 1.25, rest.y, lerpf(rest.z, _made.hips[leg].z, 0.6)), 0.55 * tuck)
		if _walk > 0.0:
			var step: float = _gait + (PI if (leg + (0 if leg < 4 else 1)) % 2 == 0 else 0.0)
			ankle.z += STRIDE * cos(step) * _walk
			ankle.y += LIFT * maxf(sin(step), 0.0) * _walk
		if curl > 0.0:
			var folded := Vector3(mirror * 0.13, -0.02, _made.hips[leg].z * 1.5 + 0.03)
			if shedding:
				# Each leg pushes slowly at the old skin, in its own time.
				folded += Vector3(mirror * 0.035 * sin(t * 2.1 + float(leg) * 1.9), 0.03 * sin(t * 1.6 + float(leg) * 2.6), 0.0)
			ankle = ankle.lerp(body * folded, curl)
		var pole: Vector3 = body.basis.y.lerp(Vector3(mirror * 0.9, -0.45, 0.0), curl)
		var knee: Vector3 = _knee(hip, ankle, _made.hips[leg].distance_to(_made.knees[leg]), _made.knees[leg].distance_to(rest), pole)
		var reach: Vector3 = knee + (ankle - knee).normalized() * _made.knees[leg].distance_to(rest)
		_bones.set_bone_pose(PlushLooks.LEG + leg * 2, _along(hip, knee) * _thigh_rest[leg])
		_bones.set_bone_pose(PlushLooks.LEG + leg * 2 + 1, _along(knee, reach) * _shin_rest[leg])


## Where the knee is for a hip and an ankle: bent toward `pole`. A leg too short is straight.
static func _knee(hip: Vector3, ankle: Vector3, thigh: float, shin: float, pole: Vector3) -> Vector3:
	var to: Vector3 = ankle - hip
	var far: float = clampf(to.length(), absf(thigh - shin) + 0.001, thigh + shin - 0.001)
	var way: Vector3 = to.normalized()
	var along: float = (thigh * thigh - shin * shin + far * far) / (2.0 * far)
	var up: Vector3 = pole - way * pole.dot(way)
	up = up.normalized() if up.length_squared() > 1e-8 else Vector3.UP
	return hip + way * along + up * sqrt(maxf(thigh * thigh - along * along, 0.0))


static func _along(a: Vector3, b: Vector3) -> Transform3D:
	return Transform3D(PlushMesh.facing(a, b), a)


## A turn about a point.
static func _about(pivot: Vector3, turn: Basis) -> Transform3D:
	return Transform3D(turn, pivot - turn * pivot)

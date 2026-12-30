class_name UmbraRing
extends Node3D
## The farm clock drives the shadow. The counter shows minutes on the modeled chord.

static func num(key: String) -> float:
	return UmbraCase.num("ledge/" + key)


static func sample(row: Variant, days: float) -> Dictionary:
	var result := {"active": false, "phase": 0.0, "dark": false, "lux": num("day_lux"), "minutes": 0}
	if not row is Dictionary or str(row.get("moon")) != Shuttle.PHOBOS or not is_finite(days) or days < 0:
		return result
	var until: Variant = row.get("ends_at")
	if not (until is float or until is int) or not is_finite(until) or days >= float(until):
		return result
	if not row.get("expedition", false) is bool or Shuttle.is_expedition(row):
		return result
	var departure: float = float(until) - Shuttle.trip_hours() / 24.0
	if departure > days + UmbraCase.TIME_SLACK or departure < -UmbraCase.TIME_SLACK:
		return result
	var start: float = departure + num("offset_h") / 24.0
	var length: float = num("duration_h") / 24.0
	var phase: float = (days - start) / length
	# Two ways of adding hours to a fractional day can differ by a few ulps.
	if absf(days - start) <= UmbraCase.TIME_SLACK:
		phase = 0.0
	if absf(days - start - length) <= UmbraCase.TIME_SLACK:
		phase = 1.0
	result.before_s = (start - days) * GameClock.DEFAULT_SECONDS_PER_DAY
	result.active = true
	result.phase = clampf(phase, 0.0, 1.0)
	result.dark = phase >= 0.0 and phase < 1.0
	result.minutes = floori(result.phase * num("minutes") + UmbraCase.TIME_SLACK)
	if result.dark:
		result.lux = num("dark_lux")
	return result


static func local() -> Dictionary:
	return sample(GameState.shuttle_trips.get(GameState.local_player_id), GameClock.elapsed_days)


## Camera-space sky [PLACEHOLDER]. The relief is fixed to the globe. Only the occulted light travels.
const PLANET := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float day;
varying vec2 pos;
void vertex() { pos = VERTEX.xy; }
float grain(vec2 uv) {
	vec2 i = floor(uv), f = smoothstep(vec2(0.), vec2(1.), fract(uv));
	float k = dot(i,vec2(1.,157.));
	vec4 m = fract(sin(k + vec4(0.,1.,157.,158.)) * 43758.54);
	return mix(mix(m.x,m.y,f.x), mix(m.z,m.w,f.x),f.y);
}
void fragment() {
	float z = sqrt(max(0., 1.-dot(pos,pos)));
	vec2 uv = mat2(vec2(.97,-.24),vec2(.24,.97))*pos;
	uv /= .65 + .35*z;
	float g = grain(uv*4.+6.) + .36*grain(uv*11.) + .12*grain(uv*34.);
	float dust = g + .14*sin(uv.y*14.+g*3.);
	vec3 clay = mix(vec3(.36,.085,.055),vec3(.86,.31,.115),smoothstep(.38,.72,dust));
	clay = mix(clay,vec3(1.,.68,.38),smoothstep(.78,1.15,dust));
	clay = mix(clay,vec3(1.,.86,.68),smoothstep(1.06,1.13,abs(uv.y)+.12*g));
	float light = .45 + .5*z + .16*pos.y - .12*pos.x;
	ALBEDO = mix(vec3(.004,.002,.005),clay*light + vec3(.19,.11,.08)*pow(1.-z,3.),day);
}
"""

const LIMB := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec2 blue;
uniform float power;
uniform float gather;
uniform vec3 ice : source_color;
uniform vec3 rust : source_color;
uniform vec3 dusk : source_color;
varying vec2 pos;
void vertex() { pos = VERTEX.xy; }
void fragment() {
	float angle = acos(clamp(dot(normalize(pos),blue),-1.,1.));
	vec3 edge = mix(rust,dusk,smoothstep(.45,3.14159,angle));
	edge = mix(ice,edge,smoothstep(.12,.75,angle));
	ALBEDO = edge * power * (1. + gather * exp(-angle*angle*12.));
}
"""

var sun := DirectionalLight3D.new()
var sky := WorldEnvironment.new()
var counter := Label.new()
var stars: MeshInstance3D
var bead: MeshInstance3D
var disk: MeshInstance3D
var ring: MeshInstance3D
var suppressed: bool = false
var light: Dictionary


## IsoCamera dresses the nearest lights as it enters the tree.
func setup_light(scene: WalkAreaScene) -> void:
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-34, -54, 0)
	sun.shadow_enabled = true
	scene.add_child(sun)
	sky.name = "Sky"
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("#04030a")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	scene.add_child(sky)


func setup(scene: WalkAreaScene) -> void:
	counter.name = "Eclipse"
	counter.position = Vector2(16, 49)
	counter.add_theme_font_size_override(&"font_size", 18)
	scene.get_node("UI").add_child(counter)
	name = "Umbra"
	scene.camera.add_child(self)
	# An orthographic scale of five degrees per meter keeps the disk round at any width.
	var radius := num("disk_deg") * 0.1
	bead = _circle("SunDisk", 0.0, 0.46, """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void fragment() { ALBEDO = vec3(1.0, 0.91, 0.62); }""")
	bead.position.z = -90
	disk = _circle("Mars", 0.0, radius, PLANET)
	ring = _circle("Annulus", 1.0, radius, LIMB)
	var mat := ring.material_override as ShaderMaterial
	mat.set_shader_parameter(&"ice", Color("#cfe3ff"))
	mat.set_shader_parameter(&"rust", Color("#c98a5a"))
	mat.set_shader_parameter(&"dusk", Color("#6b3a2a"))
	var st := UmbraCamp._begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 568
	for i: int in 320:
		var p := Vector3(rng.randf_range(-31, 31), rng.randf_range(-13, 14), -100)
		var w := rng.randf_range(0.014, 0.047)
		var h := Vector3.UP * w * 1.4
		var x := Vector3.RIGHT * w
		UmbraCamp._tri(st, p + h, p + x, p - h, Color.WHITE)
		UmbraCamp._tri(st, p - h, p - x, p + h, Color.WHITE)
	stars = UmbraCamp._finish(self, st, "Stars")
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stars.material_override = paint
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _circle(title: String, inner: float, radius: float, code: String) -> MeshInstance3D:
	var st := UmbraCamp._begin()
	var outer := 1.0 if inner == 0 else 1.0 + num("rim_deg") * 0.2 / radius
	for i: int in 192:
		var p := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 192)
		var q := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / 192)
		UmbraCamp._tri(st, p * inner, p * outer, q * outer, Color.WHITE)
		if inner > 0:
			UmbraCamp._tri(st, p * inner, q * outer, q * inner, Color.WHITE)
	var part := UmbraCamp._finish(self, st, title)
	part.scale = Vector3.ONE * radius
	part.position = Vector3(0, 6.34, -88 if inner > 0 else -89)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	part.material_override = mat
	return part


func seek() -> void:
	light = sample(null, GameClock.elapsed_days) if suppressed else local()
	counter.visible = light.active
	if light.active:
		counter.text = UmbraLedge.line("counter") % SP811.integer(light.minutes)
	var phase: float = light.phase
	var duration := num("duration_h") * GameClock.DEFAULT_SECONDS_PER_DAY / 24.0
	var seconds := phase * duration
	var day := 0.0 if light.dark else 1.0
	var reduced := GameSettings.reduced_effects()
	if light.active and not light.dark and phase < 1:
		day = smoothstep(0, 2.0 if reduced else 1.0, light.before_s)
	elif light.dark:
		# Ease the last bead into daylight without moving the clock boundaries.
		day = 1.0 - smoothstep(0.0, 0.85 if reduced else 0.65, duration - seconds)
	# The Sun travels behind the opaque globe. Its last edge slips out of sight at phase zero.
	bead.visible = light.active and not light.dark
	if bead.visible:
		var side := 1.0 if phase >= 1.0 else -1.0
		var away: float = -light.before_s - duration if side > 0 else light.before_s
		bead.position.x = side * (disk.scale.x - bead.scale.x + 0.092 * minf(away, 35.0))
		if side < 0:
			day *= lerpf(0.48, 1.0, smoothstep(0.0, 10.0, away))
	sun.light_energy = 1.1 * day
	sun.light_color = Color("#db8260").lerp(CuteLook.SUN, day)
	sky.environment.ambient_light_energy = lerpf(0.24, 0.74, day)
	sky.environment.ambient_light_color = Color("#ce8869").lerp(Color("#dbd6ed"), day)
	var power := smoothstep(0.26, 1.8, seconds) * (1.0 - day) if light.dark else 0.0
	stars.visible = power > 0
	ring.visible = stars.visible
	(stars.material_override as StandardMaterial3D).albedo_color = Color("#c8d8fa") * power
	(disk.material_override as ShaderMaterial).set_shader_parameter(&"day", day)
	var mat := ring.material_override as ShaderMaterial
	mat.set_shader_parameter(&"power", power * smoothstep(0.8, 2.3, seconds))
	mat.set_shader_parameter(&"blue", Vector2.from_angle(lerpf(PI, 0, phase)))
	mat.set_shader_parameter(&"gather", 0.0 if reduced else smoothstep(0.93, 1, phase))

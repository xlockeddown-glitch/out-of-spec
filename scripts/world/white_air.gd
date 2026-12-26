class_name WhiteAir
extends Node3D

const Q := preload("res://scripts/quest/supper_quest.gd")
# The camera is high and off to one side. Fog by ground distance, including on the rope.
const MIST: String = """
shader_type spatial;
render_mode cull_disabled;
uniform vec2 feet;
uniform float strength;
uniform float reach;
uniform vec4 pale : source_color;
void fragment() {
	vec2 here = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	ALBEDO = pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4));
	ROUGHNESS = 0.85;
	FOG = vec4(pale.rgb, strength * smoothstep(reach * 0.65, reach, distance(feet, here)));
}
"""
var scene: WalkAreaScene
var panel: PanelContainer
var fog := ShaderMaterial.new()
var _post: ShaderMaterial
var _rope: Node3D
var pan := AudioStreamPlayer3D.new()
var lamps: Array[MeshInstance3D] = []
var strength: float = 0
var leg: int = 0
var meters: float = 0
var counted: int = 0
var compass: int = 0
var _bias: int
var _last: Vector2
var _slips: Array[int]
var _beat: float = 0
var _rescue: float = 0
var _snow := CPUParticles3D.new()

func build(room: WalkAreaScene) -> void:
	scene = room
	scene.add_child(self)
	# Ink from the camera pass would draw the rope even through opaque fog.
	_post = scene.camera.get_node("CutePost").material_override
	scene._hint.add_theme_color_override(&"font_color", ScopeTheme.GLASS_DEEP)
	panel = ScopeTheme.chip("", ScopeTheme.TEAL, ScopeTheme.INK, 22)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.position += Vector2(-16, 16)
	scene.get_node("UI").add_child(panel)
	_rope = scene._root.get_node("WhiteWalk/ReturnRope")
	fog.shader = Shader.new()
	fog.shader.code = MIST
	fog.set_shader_parameter("pale", scene._env.background_color)
	fog.set_shader_parameter("reach", float(Q.LANTERN_M))
	for part: MeshInstance3D in scene._root.get_node("WhiteWalk").find_children("*", "MeshInstance3D", false, false):
		if part.name.begins_with("Lantern"):
			lamps.append(part)
			var paint: StandardMaterial3D = part.material_override.duplicate()
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			part.material_override = paint
		else:
			part.material_override = fog
	pan.stream = SticksUI.SOUNDS.knock
	pan.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	add_child(pan)
	var ears := AudioListener3D.new()
	add_child(ears)
	ears.make_current()
	ears.rotation = scene.camera.rotation
	var flake := SphereMesh.new()
	flake.radius = 0.023
	flake.height = 0.046
	_snow.mesh = flake
	_snow.amount = 44
	_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_snow.emission_sphere_radius = 2.5
	_snow.gravity = Vector3(0.8, -1.2, 0)
	add_child(_snow)
	GameState.farm_loaded.connect(_reset)
	_reset()
	_process(0)

func _reset() -> void:
	leg = -1
	_bias = Q.bias(GameState)

func _process(delta: float) -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	# Chet strings it after supper. Any earlier it leads through the white, and nobody has to count.
	_rope.visible = row.stage in ["eaten", "home"]
	var white: bool = not WhiteWalk.air_is_clear(GameState)
	if not white and strength == 0:
		panel.hide()
		_snow.emitting = false
		return
	strength = move_toward(strength, float(white), delta)
	var at: Vector3 = scene.walker.position
	var here := Vector2(at.x, at.z)
	_post.set_shader_parameter("outline", 1.0 - strength)
	fog.set_shader_parameter("feet", here)
	fog.set_shader_parameter("strength", strength)
	position = at + Vector3.UP
	_snow.emitting = white and not GameSettings.reduced_effects()
	_snow.visible = _snow.emitting
	# Keep the eight keyboard headings on the compass marks.
	scene.camera.rotation.y = deg_to_rad(scene.camera.yaw_deg + strength * _bias)
	var next: int = Q.WALK.find(row.stage) + 1
	if next != leg:
		leg = next
		meters = 0
		_last = here
		_slips = Q.lots(GameState, leg)
		_rescue = 0
	meters += here.distance_to(_last)
	_last = here
	counted = Q.count(meters, _slips)
	compass = posmod(roundi(-rad_to_deg(scene.walker.rotation.y)) + _bias, 360)
	var text: String = Q.line("heading").format({"n": compass}) + "\n" + Q.line("distance").format({"n": counted})
	if leg:
		text += "\n" + Q.line("leg").format({"n": leg, "bearing": Q.BEARINGS[leg - 1]})
	(panel.get_child(0) as Label).text = text
	panel.modulate.a = strength
	panel.visible = white or strength > 0
	for friend: WalkerModel in scene.friends.values():
		friend.visible = strength < 1 or scene._dist(friend.position) <= Q.LANTERN_M
	_rescue = move_toward(_rescue, float(row.found != 0), delta)
	for i: int in lamps.size():
		var lamp: MeshInstance3D = lamps[i]
		var toward: Vector2 = WhiteWalk.lantern(i) - here
		var rescue: bool = leg > 0 and i == leg and row.found != 0
		var fade: float = strength * smoothstep(Q.LANTERN_M - 0.7, Q.LANTERN_M, toward.length())
		if rescue:
			fade *= 1 - _rescue
		lamp.visible = fade < 1
		var paint := lamp.material_override as StandardMaterial3D
		paint.albedo_color.a = 1 - fade
		paint.no_depth_test = rescue and toward.length() > Q.LANTERN_M
		# Keep the lost walker's light in view, on the true bearing. The sound stays at the cairn.
		var shown: Vector2 = here + toward.limit_length(6) if rescue else WhiteWalk.lantern(i)
		lamp.position = Vector3(shown.x, lamp.position.y, shown.y)
		if rescue:
			pan.position = Vector3(toward.x, 0, toward.y)
			_beat -= delta
			if _beat <= 0:
				pan.play()
				_beat = 2.5
	if not row.found:
		pan.stop()
		_beat = 0

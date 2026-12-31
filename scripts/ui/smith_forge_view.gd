class_name SmithForgeView
extends SmithView
## The moving parts use the same model and hinges as the forge in the room.

const STEEL := ScopeTheme.GLASS_LINE

var model := SmithForgeStand.MODEL.instantiate() as Node3D
var board: Node3D = model.find_child("Bellows", true, false)
var folds: Node3D = model.find_child("BellowsLeather", true, false)
var _needle: Node3D = model.find_child("Needle", true, false)
var _bar := MeshInstance3D.new()
var _steel := StandardMaterial3D.new()
var _phase := 0.0
var _puff := false
var _burst := 0.0


func _ready() -> void:
	_frame(model, 18.5, Vector3(-9, 21, 36), Vector3(0, 7, 0))
	_front.draw.connect(_draw_burst)
	var billet := BoxMesh.new()
	billet.size = Vector3(7.6, 0.8, 1.2)
	_bar.mesh = billet
	_bar.material_override = _steel
	_steel.emission_enabled = true
	model.add_child(_bar)
	_bar.position = model.find_child("Coals", true, false).position + Vector3(0, 1.55, 1.8)


func show_reading(reading: int, maximum: int, working: bool) -> void:
	_bar.visible = working
	if not working and _burst > 0.0:
		_burst = 0.0
		_front.queue_redraw()
	_needle.rotation.z = lerpf(2.2, -2.2, float(reading) / maximum)
	var heat := clampf(float(reading) / float(Smithing.numbers().harden.full_to_c), 0.0, 1.0)
	var red := ScopeTheme.CARD_ALERT.lerp(ScopeTheme.RED, 0.45)
	_steel.albedo_color = STEEL.lerp(red, heat * 2.0) if heat < 0.5 else red.lerp(ScopeTheme.TERRA.lerp(EMBER, 0.38), heat * 2.0 - 1.0)
	_steel.emission = _steel.albedo_color * heat


func pump(delta: float, held: bool) -> void:
	if not held and is_equal_approx(_phase, roundf(_phase)):
		return
	var motion: Dictionary = SmithForgeStand.layout.bellows
	var speed: float = Smithing.numbers().work.pumps_per_s
	if GameSettings.reduced_effects():
		_phase = 0.0
	elif held:
		_phase = fposmod(_phase + delta * speed, 1.0)
	else:
		_phase = move_toward(_phase, roundf(_phase), delta * speed)
	var a := float(motion.stroke_radians) * (1.0 - cos(TAU * _phase)) / 2.0
	var h: float = motion.open_half_angle
	var b := h - a / 2.0
	board.rotation.z = a
	folds.rotation.z = float(motion.open_mid_angle) + a / 2.0
	folds.scale = Vector3(cos(b) / cos(h), sin(b) / sin(h), 1.0)


func burst(steam: bool) -> void:
	_puff = steam
	_burst = 0.0 if GameSettings.reduced_effects() else 1.0
	_front.queue_redraw()


func _process(delta: float) -> void:
	if _burst > 0.0:
		_burst = maxf(0.0, _burst - delta / float(Smithing.numbers().work.burst_s))
		_front.queue_redraw()


func _draw_burst() -> void:
	if _burst <= 0.0:
		return
	var picture := Vector2(FRAME)
	var offset := _camera.unproject_position(_bar.global_position) - picture / 2.0
	var origin := size / 2.0 + offset * minf(size.x / picture.x, size.y / picture.y)
	var t := 1.0 - _burst
	for i: int in 11:
		var ray := Vector2.UP.rotated((i - 5) * 0.28)
		if _puff:
			var at := origin + Vector2(ray.x * (20 + t * 40), -t * (65 + 12 * (i % 4)))
			_front.draw_circle(at, 8 + t * 19, Color(Color.WHITE, _burst * 0.6))
		else:
			var at := origin + ray * t * (90 + 18 * (i % 3)) + Vector2.DOWN * 44 * t * t
			Art.star(_front, at, 3 + 6 * _burst, Color(CuteLook.CREAM if i % 2 else EMBER, _burst))

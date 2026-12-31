class_name GemSettingView
extends SmithView
## Keep the setting on the near side as the tool turns. The flash follows the prongs in 3D.

var model: SmithToolModel
var _turntable := Node3D.new()
var _motion: Dictionary = Smithing.numbers().setting
var _anvil := preload("res://assets/voxels_cute/smith_anvil.glb").instantiate() as Node3D
var _time := 0.0
var _elapsed := 0.0
var _preview := false
var _glint := 0.0


func _ready() -> void:
	_frame(_turntable, 10, Vector3(0, 3, 20), Vector3.ZERO)
	_turntable.add_child(_anvil)
	var body := _anvil.find_child("body", true, false) as MeshInstance3D
	_anvil.position = -body.get_aabb().get_center()
	_front.draw.connect(_flash)


func display(kind: String, gem: String, preview: bool) -> void:
	if model and model.kind == kind and model.gem == gem and _preview == preview:
		return
	if model:
		model.free()
	_front.queue_redraw()
	_glint = 0
	_preview = preview
	_elapsed = INF
	_anvil.visible = kind == ""
	if kind == "":
		_camera.size = 10
		_turntable.rotation = Vector3(0, _motion.turn, 0)
		return
	model = SmithToolModel.new(kind, gem)
	_turntable.add_child(model)
	model.position = -model.bounds.get_center()
	var extent := model.bounds.size
	_camera.size = maxf(extent.y, extent.x * FRAME.y / FRAME.x) * _motion.margin
	_turntable.rotation.z = _motion.tilt if extent.y > extent.x and kind != "lantern" else 0.0
	_process(0.0)


func seat() -> void:
	if model and model.stone and not _preview and not GameSettings.reduced_effects():
		_elapsed = 0.0
		_process(0.0)


func _process(delta: float) -> void:
	if not model or not is_visible_in_tree():
		return
	var still := GameSettings.reduced_effects()
	_time = 0.0 if still else _time + delta
	_turntable.rotation.y = _motion.turn * cos(_time * TAU / _motion.period_s)
	if not model.stone:
		return
	_elapsed = INF if still else _elapsed + delta
	var gap: float = _motion.gap * (1.0 if _preview else 1.0 - smoothstep(0, _motion.slide_s, _elapsed))
	model.float_stone(gap)
	var t := clampf((_elapsed - _motion.slide_s) / _motion.flash_s, 0, 1)
	if _glint > 0 or t < 1:
		_glint = sin(PI * t) if t < 1 else 0.0
		_front.queue_redraw()


func _flash() -> void:
	if _glint <= 0 or not model:
		return
	var at := _camera.unproject_position(model.to_global(model.setting))
	var scale_to_fit := minf(size.x / FRAME.x, size.y / FRAME.y)
	var center := size / 2 + (at - Vector2(FRAME) / 2) * scale_to_fit
	for i: int in range(1, 9):
		_front.draw_circle(center, i * 8 * _glint, Color(ScopeTheme.GOLD, 0.09))
	Art.star(_front, center, 48 * _glint, ScopeTheme.GOLD)
	Art.star(_front, center, 35 * _glint, Color.WHITE)

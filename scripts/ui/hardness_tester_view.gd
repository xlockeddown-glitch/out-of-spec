class_name HardnessTesterView
extends SmithView
## The screw slides through the wheel. Only the wheel turns. The tool rides on the screw.

var model := HardnessTesterStand.MODEL.instantiate() as Node3D
var wheel: Node3D = model.find_child("Handwheel", true, false)
var lever: Node3D = model.find_child("Lever", true, false)
var table: Node3D = model.find_child("ScrewTable", true, false)
var needle: Node3D = model.find_child("Needle", true, false)
var tool: Node3D
var _rest := table.position.y
var _motion: Dictionary = Smithing.numbers().tester
var _kind := ""
var _lens := Control.new()


func _ready() -> void:
	_frame(model, 14.0, Vector3(4, 13, 36), Vector3(0, 6.3, 0))
	_magnify()


## Look straight across the table so even the last bit of daylight under the tip is visible.
func _magnify() -> void:
	var detail := SubViewport.new()
	detail.size = Vector2i(320, 320)
	detail.transparent_bg = true
	detail.gui_disable_input = true
	detail.msaa_3d = Viewport.MSAA_2X
	model.get_viewport().add_child(detail)
	var camera := Camera3D.new()
	detail.add_child(camera)
	camera.environment = _camera.environment
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.25
	camera.position = Vector3(0, (_rest + float(SmithStand.models.hardness_tester.tip_y)) / 2.0, 5)
	_front.add_child(_lens)
	_lens.mouse_filter = MOUSE_FILTER_IGNORE
	_lens.size = Vector2(136, 136)
	_lens.position = Vector2(14, 16)
	_lens.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_lens.draw.connect(func() -> void:
		_lens.draw_circle(_lens.size / 2, 63, NotebookPaper.CLOTH, true, -1, true))
	_front.draw.connect(func() -> void:
		if _lens.visible:
			_front.draw_circle(_lens.position + _lens.size / 2, 68, ScopeTheme.GOLD, true, -1, true))
	var closeup := TextureRect.new()
	closeup.texture = detail.get_texture()
	closeup.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	closeup.mouse_filter = MOUSE_FILTER_IGNORE
	_lens.add_child(closeup)
	closeup.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func load_tool(kind: String) -> void:
	_lens.visible = kind != ""
	if kind == _kind:
		return
	_kind = kind
	_front.queue_redraw()
	if tool != null:
		tool.free()
		tool = null
	if kind.is_empty():
		return
	tool = (load("res://assets/voxels_cute/smith_%s.glb" % kind) as PackedScene).instantiate()
	table.add_child(tool)
	var body := tool.find_child("body", true, false) as MeshInstance3D
	var factor := float(_motion.tool_height) / body.get_aabb().size.y
	tool.scale = Vector3.ONE * factor
	# The grip is directly below the highest point of the head or handle.
	var grip: Array = SmithStand.models["smith_" + kind].grip
	tool.position = -Vector3(grip[0], body.get_aabb().position.y, grip[2]) * factor


func pose(lift: float, pull: float, angle: float) -> void:
	var travel := (float(SmithStand.models.hardness_tester.tip_y) - _rest - float(_motion.tool_height)) * lift
	table.position.y = _rest + travel
	wheel.rotation.y = TAU * travel / float(SmithStand.models.hardness_tester.thread_pitch)
	lever.rotation.z = float(_motion.lever_radians) * pull
	needle.rotation.z = angle

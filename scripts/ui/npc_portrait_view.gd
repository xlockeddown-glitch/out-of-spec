class_name NpcPortraitView
extends TextureRect
## A private camera. The walker's tag and mood sign belong in the world outside.

const SIZE := Vector2i(184, 184)
const HOP_S: float = 0.26
var view: SubViewport
var figure: NpcFigure
var _line: String
var _hop: float = 0.0


func _init() -> void:
	custom_minimum_size = SIZE
	size_flags_horizontal = SIZE_SHRINK_CENTER
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)


func show_person(id: String, named: String, member: int = 0) -> void:
	if NpcFigure.NAMES.has(id) or NpcFigure.body_builder.is_valid():
		figure = NpcFigure.make(id, true, member)
	if figure == null:
		var names: PackedStringArray = named.split(" ", false)
		var initials: String = named.left(1)
		if names.size() > 1:
			initials += names[-1].left(1)
		add_child(NotebookSticker.new(&"", true, id, SIZE.x))
		var letters: Label = PaperPanel.label(initials.to_upper(), 52)
		letters.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letters.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(letters)
		letters.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		return
	figure.get_node("NameTag").free()
	figure.get_node("MoodIcon").hide()
	figure.process_mode = PROCESS_MODE_DISABLED
	view = SubViewport.new()
	view.size = SIZE
	view.own_world_3d = true
	view.gui_disable_input = true
	add_child(view)
	texture = view.get_texture()
	view.add_child(figure)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-32, 148, 0)
	view.add_child(light)
	var camera := Camera3D.new()
	camera.fov = 19
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = PaperPanel.BACKDROP
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = PaperPanel.PAPER
	camera.environment.ambient_light_energy = 0.78
	view.add_child(camera)
	# Frame the head including hats. A replacement body without joints fits as a whole.
	var head: Node3D = figure.get_node_or_null("Body/Upper/Head")
	var bounds := AABB()
	for part: MeshInstance3D in (head if head != null else figure).find_children("*", "MeshInstance3D", true, false):
		if part.visible and part.mesh != null:
			var box: AABB = part.global_transform * part.get_aabb()
			bounds = bounds.merge(box) if bounds.has_surface() else box
	var span: float = maxf(bounds.size.x * 1.22, bounds.size.y * 1.55)
	var aim: Vector3 = bounds.get_center() - Vector3.UP * span * 0.08
	camera.look_at_from_position(aim + Vector3(0.42, 0.23, -3.1) * span, aim)
	GameSettings.bus().reduced_effects_changed.connect(_motion)
	_motion(GameSettings.reduced_effects())


func _motion(still: bool) -> void:
	set_process(not still)
	_hop = 0.0
	figure.position.y = 0.0
	view.render_target_update_mode = SubViewport.UPDATE_ONCE if still else SubViewport.UPDATE_WHEN_VISIBLE


func speak(mood: String, line: String) -> void:
	if figure == null:
		return
	if mood != figure.mood():
		figure.set_mood(mood)
		if not is_processing():
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if line != _line:
		_line = line
		if is_processing() and line != "":
			_hop = HOP_S


func _process(delta: float) -> void:
	figure.advance(delta)
	_hop = maxf(0.0, _hop - delta)
	figure.position.y = 0.045 * sin(PI * _hop / HOP_S)

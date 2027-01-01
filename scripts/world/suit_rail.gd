extends StaticBody3D
## The wire is high enough to walk under. Each suit swings from its collar.
const MARKS: Array[int] = [1, 5, 12, 24, 40] # [PLACEHOLDER]
const CLOTH: Array[Color] = [Color("#ff7969"), Color("#59e6ca"), Color("#ffc943"), Color("#b497ff"), Color("#73ccff")]
const INK := Color("#242445")
const CREAM := Color("#fff4cd")
const NAME_SIZE: float = 0.0075
var line: Array[MeshInstance3D] = []
var leaders := Label3D.new()
var sign := Label3D.new()
var plaque: MeshInstance3D
var _paint := StandardMaterial3D.new()


func _ready() -> void:
	name = "SuitRail"
	# Its bodies stop walkers, not clicks: the click box behind them must stay reachable.
	input_ray_pickable = false
	position = SuitPatches.AT
	rotation_degrees.y = 45
	_paint.vertex_color_use_as_albedo = true
	var frame := PlushMesh.new()
	for side: int in [-1, 1]:
		var head := Vector3(side * 2, 2.45, 0)
		frame.limb(head, Vector3(side * 2, 0, 0), 0.1, 0.12, INK, 6)
		frame.limb(head, Vector3(side * 1.7, 2.8, 0), 0.1, 0.1, CLOTH[2], 5)
		_suit(Vector3(side * 0.95, 2.8, 0), -1)
	frame.limb(Vector3(-1.7, 2.8, 0), Vector3(1.7, 2.8, 0), 0.1, 0.1, INK, 6)
	_solid(Vector3(0, 1.4, 0), Vector3(4.2, 2.8, 0.65))
	for x: float in [2.0, 11.3]:
		frame.limb(Vector3(x, 0, 0), Vector3(x, 4.6, 0), 0.12, 0.08, INK, 6)
		_solid(Vector3(x, 2.3, 0), Vector3(0.2, 4.6, 0.2))
	frame.limb(Vector3(2, 4.5, 0), Vector3(11.3, 4.5, 0), 0.046, 0.046, INK, 5)
	for i: int in 5:
		line.append(_suit(Vector3(3 + 1.82 * i, 4.5, 0), i))
	var basket := Vector3(0, 0.1, 0.64)
	_solid(basket + Vector3.UP * 0.3, Vector3(1.3, 0.8, 1.3))
	for i: int in 5:
		frame.loop(basket + Vector3.UP * 0.14 * i, Basis(Vector3.RIGHT, PI / 2), 0.46 + 0.04 * i, 0.091, Color("#bc6139"), 1, 12, 3)
		frame.ball(basket + Vector3(sin(i * 2.5) * 0.32, 0.6, cos(i * 2.5) * 0.32), Vector3(0.29, 0.23, 0.25), CLOTH[i], 6, 3)
	for i: int in 10:
		var spoke := Vector3(cos(i * TAU / 10), 0, sin(i * TAU / 10))
		frame.limb(basket + spoke * 0.46, basket + spoke * 0.64 + Vector3.UP * 0.56, 0.075, 0.075, CLOTH[2], 4)
	_mount(frame, Vector3.ZERO)
	_label(sign, Vector3(0, 3.65, 0), "PATCH A SUIT", 0.013)
	_label(leaders, Vector3(6.65, 4.85, 0), "", NAME_SIZE)
	leaders.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	BoardWords.over([leaders])
	var board := BoxMesh.new()
	board.material = StandardMaterial3D.new()
	board.material.albedo_color = Color("#4b3f78")
	plaque = MeshInstance3D.new()
	plaque.mesh = board
	plaque.rotation = leaders.rotation
	add_child(plaque)
	GameState.suits_changed.connect(refresh)
	GameState.loadouts_changed.connect(refresh)
	CoopSession.player_joined.connect(refresh.unbind(1))
	CoopSession.player_left.connect(refresh.unbind(1))
	refresh()


func _label(label: Label3D, at: Vector3, words: String, scale_m: float) -> void:
	label.rotation_degrees.x = -35.264
	label.position = at
	label.text = words
	label.font = ScopeTheme.display_font()
	label.font_size = 64
	label.pixel_size = scale_m
	label.modulate = CREAM
	label.outline_modulate = INK
	label.outline_size = 20
	add_child(label)


func _solid(at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	add_child(shape)


func _mount(parts: PlushMesh, at: Vector3) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = parts.commit(_paint)
	model.position = at
	add_child(model)
	return model


func _suit(at: Vector3, i: int) -> MeshInstance3D:
	var m := PlushMesh.new()
	var dye: Color = CREAM if i < 0 else CLOTH[i]
	m.loop(Vector3(0, -0.27, 0), Basis(Vector3.RIGHT, 1.1), 0.28, 0.085, INK, 1, 9, 3)
	m.limb(Vector3.ZERO, Vector3(0, -0.29, -0.16), 0.05, 0.05, CREAM, 4)
	m.ball(Vector3(0, -0.85, 0), Vector3(0.47, 0.68, 0.4), dye, 8, 5)
	for s: int in [-1, 1]:
		var hand := Vector3(s * 0.72, -1.05 + s * (i - 1) * 0.19, 0)
		var foot := Vector3(s * 0.25, -1.98, 0)
		m.limb(Vector3(s * 0.36, -0.6, 0), hand, 0.21, 0.15, dye, 5)
		m.limb(Vector3(s * 0.19, -1.25, 0), foot, 0.22, 0.17, dye, 5)
		m.ball(hand, Vector3(0.17, 0.22, 0.17), INK, 6, 3)
		m.ball(foot, Vector3(0.21, 0.21, 0.32), INK, 6, 3)
		var patch := Vector3(s * 0.15, -0.86 + s * 0.15, 0.35)
		m.ball(patch, Vector3(0.19, 0.17, 0.065), CLOTH[(i + 3 + s) % 5], 5, 3)
		for j: int in 3:
			m.gem(patch + Vector3((j - 1) * 0.08, 0.07, 0.055), Basis.IDENTITY, Vector3(0.02, 0.045, 0.02), CREAM)
	return _mount(m, at)


func refresh() -> void:
	for i: int in 5:
		line[i].visible = GameState.suits_mended >= MARKS[i]
	leaders.visible = line[4].visible
	plaque.visible = leaders.visible
	var names: PackedStringArray = ["MOST MENDED"]
	var ids: Array = GameState.suit_rows.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var more: int = GameState.suit_rows[a].count - GameState.suit_rows[b].count
		return more > 0 if more != 0 else a.naturalcasecmp_to(b) < 0)
	for who: String in ids.slice(0, 3):
		names.append(CoopUI.player_name(who))
	leaders.text = "\n".join(names)
	# The board is only as big as its words, so it hides little of the dock.
	var words: Vector2 = leaders.font.get_multiline_string_size(leaders.text, HORIZONTAL_ALIGNMENT_CENTER, -1, leaders.font_size) * NAME_SIZE
	(plaque.mesh as BoxMesh).size = Vector3(words.x + 0.6, words.y + 0.35, 0.1)
	plaque.position = leaders.position + plaque.basis * Vector3(0, words.y / 2, -0.1)


func _process(_delta: float) -> void:
	var still := GameSettings.reduced_effects()
	for i: int in line.size():
		line[i].rotation.z = 0 if still else sin(Time.get_ticks_msec() * 0.002 + i) * 0.055

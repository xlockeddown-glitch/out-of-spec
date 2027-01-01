class_name WeightTable
extends MeshInstance3D

const BRASS := Color("ffd16a")
const EDGE := Color("fff0b0")
const WOOD := Color("bd604b")
const TEAL := Color("227a81")
const STEPS: Array[int] = [1, 5, 12, 24, 40]
const RIBBONS: Array[Color] = [Color.AQUA, Color.HOT_PINK, Color.LIME_GREEN, Color.CORAL, Color.DEEP_SKY_BLUE]
const PITCH := Vector3(-35.264, 0, 0)
var board := Label3D.new()
var leaders := Label3D.new()

func _ready() -> void:
	position = FalseWeight.TABLE
	rotation_degrees.y = 45
	var table := CylinderShape3D.new()
	table.radius = 1.23
	table.height = 1.14
	_solid(table, Vector3.UP * 0.57)
	var stand := BoxShape3D.new()
	stand.size = Vector3(4.4, 0.64, 1.14)
	_solid(stand, Vector3(-3.9,0.32,0))
	for signpost: Label3D in [board, leaders]:
		signpost.font_size = 60
		signpost.rotation_degrees = PITCH
		signpost.outline_size = 9
		add_child(signpost)
		BoardWords.over([signpost])
	board.text = "FIND THE\nFALSE WEIGHT"
	GameState.false_weights_changed.connect(refresh)
	GameState.loadouts_changed.connect(refresh)
	refresh()

func _solid(hull: Shape3D, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = hull
	var body := StaticBody3D.new()
	body.input_ray_pickable = false
	body.position = at
	body.add_child(shape)
	add_child(body)

func _paint(kit: MoonKit, label: Label3D, center: Vector3, width: float) -> void:
	kit.rod(center * Vector3(1,0,1), center, 0.07, WOOD, 5)
	kit.box(center, Vector3(width,1.86,0.16), TEAL, 0.08, 0, 0, PITCH)
	label.position = center + label.basis.z * 0.095
	# Two lines may stand taller than three.
	label.pixel_size = 0.0068 if label.text.count("\n") > 1 else 0.0098
	for line: String in label.text.split("\n"):
		var font: Font = label.font if label.font else ThemeDB.fallback_font
		label.pixel_size = minf(label.pixel_size, (width-0.18) / maxf(1, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x))

func refresh() -> void:
	var k := MoonKit.new(WOOD)
	k.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.84,0),Vector2(0.72,0.17),Vector2(0.24,0.3),Vector2(0.4,0.58),Vector2(0.2,0.8),Vector2(0.74,1)]), WOOD, [TEAL,BRASS,WOOD,WOOD,BRASS])
	k.can(Vector3.UP, 1.23, 0.16, BRASS, 0.055, 22, 0, TEAL)
	k.can(Vector3(0,1.16,0.55), 0.53, 0.08, BRASS, 0.03, 14, 0, Color("8e1946"))
	for i: int in 9:
		var at := Vector3((i%3-1)*0.24,1.24,0.55+(i/3-1)*0.24)
		k.frustum(at, 0.108, 0.085, 0.15, BRASS, 7)
		k.can(at + Vector3.UP*0.15, 0.05, 0.07, EDGE, 0.018, 6)
	var pivot := Vector3(0,2.46,-0.28)
	k.frustum(Vector3(0,1.16,-0.28), 0.19, 0.055, 1.3, BRASS)
	k.ball(pivot, 0.16, Color.SALMON, 8)
	for side: int in [-1,1]:
		var end: Vector3 = pivot + Vector3.RIGHT * side * 0.78
		k.rod(pivot, end, 0.06, EDGE, 6)
		var pan: Vector3 = end - Vector3.UP*0.86
		k.lathe(pan, PackedVector2Array([Vector2.ZERO,Vector2(0.36,0.13),Vector2(0.38,0.18),Vector2(0.32,0.18),Vector2(0,0.045)]), BRASS, [BRASS,EDGE,EDGE,WOOD], 12)
		for i: int in 3:
			k.rod(end, pan + Vector3.UP*0.16 + Vector3.RIGHT.rotated(Vector3.UP,TAU*i/3)*0.35, 0.017, EDGE, 4)
	_paint(k, board, Vector3(0.75,3.35,-0.92), 5.45)
	k.box(Vector3(-3.9,0.32,0), Vector3(4.4,0.64,1.14), TEAL, 0.22)
	var total: int = GameState.false_weights.get("total", 0)
	for i: int in STEPS.size():
		if total < STEPS[i]:
			break
		var r: float = 0.24 + i*0.07
		var at := Vector3(-2.1-i*0.62-i*i*0.06,0.64,0)
		k.can(at, r, r*2.15, BRASS, r*0.2, 12, 0, EDGE)
		k.can(at + Vector3.UP*r*1.28, r*1.04, 0.17, RIBBONS[i], 0.02, 12)
		at.y += r*2.15
		var grip: Vector3 = at + Vector3.UP*r*0.65
		if i < 4:
			k.frustum(at, r*0.3, r*0.24, r*0.65, WOOD, 8)
		match i:
			0: k.ball(grip, r*0.54, BRASS, 7)
			1: k.frustum(grip, r*0.8, r*0.12, r*0.62, BRASS, 5)
			2: k.rod(grip - Vector3.RIGHT*r, grip + Vector3.RIGHT*r, r*0.3, BRASS, 7)
			3: k.frustum(grip, r*0.28, r*0.9, r*0.65, BRASS, 8)
			4:
				for side: int in [-1,1]:
					var corner: Vector3 = grip + Vector3.RIGHT*r*side*0.68
					k.rod(at + Vector3.RIGHT*r*side*0.5, corner, 0.09, BRASS, 6)
					k.rod(corner, grip + Vector3.UP*r*0.65, 0.09, EDGE, 6)
	var rows: Dictionary = GameState.false_weights.get("rows", {})
	leaders.visible = total >= STEPS.back() and not rows.is_empty()
	if leaders.visible:
		var ids: Array = rows.keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return rows[a].count > rows[b].count)
		var names: PackedStringArray = []
		for who: String in ids.slice(0,3):
			names.append(CoopUI.player_name(who))
		leaders.text = "\n".join(names)
		_paint(k, leaders, Vector3(-4.9,3.34,-0.48), 5.5)
	mesh = k.finish()

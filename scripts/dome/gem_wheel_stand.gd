class_name GemWheelStand
extends Node3D
## The small table in the dome where stones are washed and cut. The wash bowl is always there.
## The wheel and its angle gauge stand beside it once the farm owns the angle block.

signal clicked

const TABLE_SIZE := Vector3(0.7, 0.5, 0.45)

var click: Clickable
var _title := ZoomLabel.new()
var _wheel: Node3D


func _ready() -> void:
	_build_model()
	LabFloor.dress(_title, ScopeTheme.AMBER)
	_title.position = Vector3(0.0, TABLE_SIZE.y + 0.55, 0.0)
	add_child(_title)
	click = Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(TABLE_SIZE.x, 0.8, TABLE_SIZE.z)
	shape.shape = hit
	shape.position.y = 0.4
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.upgrades_changed.connect(refresh)  # Buying the block, also as a guest hears of it.
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	var owned: bool = GameState.is_in_service(GemCutting.ID)
	_wheel.visible = owned
	_title.text = sign_words()
	click.hint = "Gem wheel: clean, cut and polish a stone" if owned else "Gem wash bowl: clean a stone"
	click.verb = "Cut a stone" if owned else "Clean a stone"


static func sign_words() -> String:
	return "GEM WHEEL" if GameState.is_in_service(GemCutting.ID) else "GEM WASH BOWL"


## [PLACEHOLDER] Swap the finished model in here. It needs a table with a wash bowl that is always
## shown, and `_wheel`, the part that shows once the farm owns the angle block. The front faces +z.
func _build_model() -> void:
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	_wheel = Node3D.new()
	_wheel.name = "Wheel"
	var wood: Color = NotebookPaper.PAPER_EDGE
	var gold: Color = ScopeTheme.GOLD
	var white: Color = NotebookPaper.PAPER.lightened(0.6)
	var teal: Color = ScopeTheme.TEAL
	_box(model, Vector3(TABLE_SIZE.x, 0.05, TABLE_SIZE.z), Vector3(0, TABLE_SIZE.y - 0.025, 0), wood)
	_box(model, Vector3(TABLE_SIZE.x - 0.08, 0.03, TABLE_SIZE.z - 0.08), Vector3(0, 0.14, 0), wood)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_box(model, Vector3(0.05, TABLE_SIZE.y - 0.05, 0.05), Vector3(x * 0.31, TABLE_SIZE.y / 2.0 - 0.025, z * 0.185), wood.darkened(0.15))
	_disc(model, 0.075, 0.125, 0.08, Vector3(-0.2, 0.54, 0.05), NotebookPaper.CLOTH)
	_disc(model, 0.118, 0.118, 0.012, Vector3(-0.2, 0.577, 0.05), white)
	_disc(model, 0.1, 0.1, 0.012, Vector3(-0.2, 0.58, 0.05), teal.lightened(0.4))
	model.add_child(_wheel)
	_box(_wheel, Vector3(0.34, 0.06, 0.32), Vector3(0.15, 0.53, 0.0), NotebookPaper.CLOTH)
	_disc(_wheel, 0.12, 0.12, 0.03, Vector3(0.11, 0.58, 0.02), teal.lightened(0.15))
	_disc(_wheel, 0.02, 0.02, 0.02, Vector3(0.11, 0.6, 0.02), gold)
	_box(_wheel, Vector3(0.03, 0.3, 0.03), Vector3(0.27, 0.71, -0.06), gold)
	var arm := _box(_wheel, Vector3(0.2, 0.025, 0.025), Vector3(0.2, 0.72, -0.02), gold.lightened(0.2))
	arm.rotation.z = deg_to_rad(45.0)
	_disc(_wheel, 0.004, 0.028, 0.035, Vector3(0.125, 0.63, -0.02), NotebookUI.STAMP_INK.lightened(0.25))


static func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent, mesh, at, color)


static func _disc(parent: Node3D, low: float, high: float, tall: float, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = low
	mesh.top_radius = high
	mesh.height = tall
	mesh.radial_segments = 24
	return _part(parent, mesh, at, color)


static func _part(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.6
	mesh.material = paint
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part

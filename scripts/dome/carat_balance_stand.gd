class_name CaratBalanceStand
extends Node3D
## The small table in the dome with the carat balance on it. Hidden until the farm owns the carat
## weights. Everything _stand_in() makes is a plain stand-in for the art step to replace.

signal clicked

const TABLE_SIZE := Vector3(0.5, 0.5, 0.4)

var click: Clickable
var _title := ZoomLabel.new()


func _ready() -> void:
	_stand_in()
	LabFloor.dress(_title, ScopeTheme.AMBER)
	_title.position = Vector3(0.0, TABLE_SIZE.y + 0.5, 0.0)
	_title.text = "CARAT BALANCE"
	add_child(_title)
	click = Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = "Carat balance: weigh a stone in air and in water"
	click.verb = "Weigh a stone"
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(TABLE_SIZE.x, 0.8, TABLE_SIZE.z)
	shape.shape = hit
	shape.position.y = 0.4
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.upgrades_changed.connect(refresh)  # Buying the weights, also as a guest hears of it.
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	visible = GameState.is_in_service(CaratBalance.ID)
	if click.enabled != visible:
		click.enabled = visible
		click.collision_layer = 8 if visible else 0
		if not visible and Clickable.hovered == click:
			Clickable.hovered = null


## Plain boxes: a table, a post, a beam, two pans and a glass of water.
func _stand_in() -> void:
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	var top: float = TABLE_SIZE.y
	_box(model, TABLE_SIZE, Vector3(0.0, top / 2.0, 0.0), ScopeTheme.TERRA)
	_box(model, Vector3(0.03, 0.26, 0.03), Vector3(0.0, top + 0.13, 0.0), ScopeTheme.GOLD)
	_box(model, Vector3(0.36, 0.02, 0.02), Vector3(0.0, top + 0.26, 0.0), ScopeTheme.GOLD)
	for side: float in [-1.0, 1.0]:
		_box(model, Vector3(0.12, 0.015, 0.12), Vector3(side * 0.16, top + 0.14, 0.0), ScopeTheme.AMBER)
	_box(model, Vector3(0.09, 0.10, 0.09), Vector3(-0.16, top + 0.05, 0.0), ScopeTheme.TEAL)


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	mesh.material = paint
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)

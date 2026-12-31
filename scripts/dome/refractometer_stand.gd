class_name RefractometerStand
extends Node3D
## The small bench in the dome with the gem refractometer on it. Hidden until the farm owns the
## reference glass. Everything under "Model" is a plain stand-in for the art step to replace.

signal clicked

const TABLE_SIZE := Vector3(0.5, 0.5, 0.4)
const WOOD := Color(0.45, 0.35, 0.25)
const BODY := Color(0.30, 0.40, 0.44)
const BRASS := Color(0.78, 0.62, 0.30)

var click: Clickable
var _title := ZoomLabel.new()


func _ready() -> void:
	_box(self, "Table", TABLE_SIZE, Vector3(0.0, TABLE_SIZE.y / 2.0, 0.0), WOOD)
	var model := Node3D.new()
	model.name = "Model"
	model.position.y = TABLE_SIZE.y
	add_child(model)
	_box(model, "Body", Vector3(0.30, 0.12, 0.16), Vector3(0.0, 0.06, 0.0), BODY)
	_box(model, "Eyepiece", Vector3(0.07, 0.14, 0.07), Vector3(-0.08, 0.18, 0.0), BRASS)
	_box(model, "Plate", Vector3(0.09, 0.02, 0.09), Vector3(0.08, 0.13, 0.0), BRASS)
	LabFloor.dress(_title, Color(0.95, 0.80, 0.45))
	_title.position = Vector3(0.0, TABLE_SIZE.y + 0.5, 0.0)
	_title.text = "GEM REFRACTOMETER"
	add_child(_title)
	click = Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = "Gem refractometer: find out which gem a rough stone is"
	click.verb = "Measure a stone"
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(TABLE_SIZE.x, 0.8, TABLE_SIZE.z)
	shape.shape = hit
	shape.position.y = 0.4
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.upgrades_changed.connect(refresh)  # Buying the glass, also as a guest hears of it.
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	visible = GameState.is_in_service(Refractometer.ID)
	if click.enabled != visible:
		click.enabled = visible
		click.collision_layer = 8 if visible else 0
		if not visible and Clickable.hovered == click:
			Clickable.hovered = null


func _box(parent: Node3D, named: String, size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	mesh.material = paint
	var part := MeshInstance3D.new()
	part.name = named
	part.mesh = mesh
	part.position = at
	parent.add_child(part)

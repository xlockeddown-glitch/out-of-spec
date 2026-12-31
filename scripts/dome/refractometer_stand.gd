class_name RefractometerStand
extends Node3D
## The small bench in the dome with the gem refractometer on it. Hidden until the farm owns the
## reference glass.

signal clicked

const TABLE_SIZE := Vector3(0.5, 0.5, 0.4)
const MODEL := preload("res://assets/voxels_cute/gem_refractometer.glb")

var click: Clickable
var _title := ZoomLabel.new()


func _ready() -> void:
	var model := MODEL.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * 0.1
	model.rotation.y = PI  # Eyecup toward the aisle on the north side of the bench.
	add_child(model)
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

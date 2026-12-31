class_name SmithForgeStand
extends Node3D
## The forge stays in the dome even before the farm buys the thermometer.

signal clicked

const MODEL := preload("res://assets/voxels_cute/smith_forge.glb")
static var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/smith_models.json")).smith_forge

var click := Clickable.new()
var _title := ZoomLabel.new()
var _coals: MeshInstance3D
var _cold := StandardMaterial3D.new()


func _ready() -> void:
	var model := MODEL.instantiate() as Node3D
	model.scale = Vector3.ONE * 0.1
	add_child(model)
	_coals = model.find_child("Coals", true, false)
	_cold.albedo_color = ScopeTheme.GLASS_LINE
	LabFloor.dress(_title, ScopeTheme.AMBER)
	_title.text = "FORGE"
	_title.position.y = 1.75
	add_child(_title)
	click.collision_layer = 8
	click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(layout.footprint_m[0], 1.5, layout.footprint_m[1])
	shape.shape = hit
	shape.position.y = hit.size.y / 2.0
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.upgrades_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	var owned := GameState.is_in_service(Smithing.ID)
	_coals.material_override = null if owned else _cold
	click.hint = "Make or rework a tool." if owned else Smithing.NOT_OWNED
	click.verb = "Forge a tool" if owned else "Inspect"

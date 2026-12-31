class_name SmithStand
extends Node3D
## Both benches stay in the room before the farm buys their standards.

signal clicked

static var models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/smith_models.json"))

var click := Clickable.new()
var _title := ZoomLabel.new()


func _build(model: Node3D, words: String) -> void:
	model.scale = Vector3.ONE * 0.1
	add_child(model)
	var body := model.find_child("body", true, false) as MeshInstance3D
	var bounds := model.transform * body.transform * body.get_aabb()
	LabFloor.dress(_title, ScopeTheme.AMBER)
	_title.text = words
	_title.position.y = bounds.end.y + 0.25
	add_child(_title)
	click.collision_layer = 8
	click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = bounds.size
	shape.shape = hit
	shape.position = bounds.get_center()
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.upgrades_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


func sign_words() -> String:
	return _title.text


func refresh() -> void:
	pass

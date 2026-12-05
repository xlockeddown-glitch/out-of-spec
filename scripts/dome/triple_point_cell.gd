class_name TriplePointCell
extends Node3D
## The prestige water triple-point cell on a small lab shelf (docs/design/belt_and_outer_moons.md
## section 5.8, slice 60): sealed pure water whose temperature is fixed by physics at 0.01 C, with a
## plaque. Shown once the farm owns it (GameState.prestige_cell_owned). A display only: no stat, no
## command, no new save field. [PLACEHOLDER] A glass-and-plank greybox until a voxel model is placed.

signal inspected(text: String)

const PLANK_SIZE: Vector3 = Vector3(0.5, 0.05, 0.3)
const CELL_SIZE: Vector3 = Vector3(0.12, 0.2, 0.12)
const PLAQUE_SIZE: Vector3 = Vector3(0.3, 0.08, 0.02)
const GLASS_COLOUR := Color(0.7, 0.9, 1.0, 0.6)
## [PLACEHOLDER] What the interact key does at the cell, for the "[E] verb" prompt.
const VERB: String = "Look"

var _click: Clickable


func _ready() -> void:
	GameState.prestige_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


## Whether the cell and its plaque are on the shelf.
func is_shown() -> bool:
	return visible


func refresh() -> void:
	visible = GameState.prestige_cell_owned
	if _click != null:
		_click.enabled = visible
		return
	_add_box("Plank", PLANK_SIZE, Vector3(0.0, -CELL_SIZE.y / 2.0 - PLANK_SIZE.y / 2.0, 0.0), Color(0.45, 0.35, 0.25))
	_add_box("Cell", CELL_SIZE, Vector3.ZERO, GLASS_COLOUR)
	_add_box("Plaque", PLAQUE_SIZE, Vector3(0.0, -CELL_SIZE.y / 2.0 - PLANK_SIZE.y - 0.04, 0.12), Color(0.75, 0.7, 0.4))
	var text := Label3D.new()
	text.name = "PlaqueText"
	text.text = Shuttle.text("prestige_cell_plaque")
	text.pixel_size = 0.0015
	text.font_size = 32
	text.position = Vector3(0.0, -CELL_SIZE.y / 2.0 - PLANK_SIZE.y - 0.04, 0.135)
	add_child(text)
	var click := Clickable.new()
	_click = click
	click.enabled = visible
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = Shuttle.text("prestige_hint_cell")
	click.verb = VERB
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = CELL_SIZE
	shape.shape = hit
	click.add_child(shape)
	click.clicked.connect(func() -> void: inspected.emit(Shuttle.text("prestige_cell_taken")))
	add_child(click)


func _add_box(part_name: String, size: Vector3, at: Vector3, colour: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = part_name
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	if colour.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = material
	mesh.position = at
	add_child(mesh)

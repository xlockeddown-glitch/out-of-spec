class_name CookingStation
extends Node3D
## Slice 330: the dome's kitchen counter. Click it to cook, experiment and read the recipe book.

signal clicked

const HINT: String = "Kitchen"
## [PLACEHOLDER] What the interact key does here, for the "[E] verb" prompt.
const VERB: String = "Cook"

var click: Clickable


func _ready() -> void:
	var counter := CSGBox3D.new()
	counter.size = Vector3(1.4, 0.9, 0.6)
	counter.position = Vector3(0, 0.45, 0)
	add_child(counter)
	var hob := CSGBox3D.new()
	hob.size = Vector3(0.5, 0.04, 0.4)
	hob.position = Vector3(-0.3, 0.92, 0)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.5, 0.2, 0.08)
	glow.emission_enabled = true
	glow.emission = Color(0.95, 0.5, 0.2)
	glow.emission_energy_multiplier = 0.5
	hob.material = glow
	add_child(hob)
	var title := Label3D.new()
	title.text = "KITCHEN"
	title.pixel_size = 0.004
	title.font_size = 48
	title.modulate = Color(0.95, 0.6, 0.3)
	title.position = Vector3(0, 1.35, 0)
	add_child(title)
	click = Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = HINT
	click.verb = VERB
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 1.6, 0.7)
	shape.shape = box
	shape.position = Vector3(0, 0.8, 0)
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)

class_name RedTag
extends Node3D
## The red DO NOT USE tag on an instrument's model, shown while that instrument is tagged
## out (TagOut). A card on a string, built here; it has nothing to walk into or click.

const RED := Color(0.78, 0.09, 0.08)
## The card's size at scale 1, m [PLACEHOLDER].
const CARD := Vector3(0.16, 0.24, 0.008)
const STRING_M: float = 0.08

var instrument_id: String = ""


## Hangs a tag for `id` under `parent`, its string's top at `at`, `size` times the usual.
static func hang(parent: Node3D, id: String, at: Vector3, size: float = 1.0, turn_deg: float = 0.0) -> RedTag:
	var tag := RedTag.new()
	tag.name = "RedTag"
	tag.instrument_id = id
	tag.position = at
	tag.scale = Vector3.ONE * size
	tag.rotation_degrees = Vector3(0.0, turn_deg, -6.0)
	parent.add_child(tag)
	return tag


func _ready() -> void:
	_box(Vector3(0.006, STRING_M, 0.006), Vector3(0.0, -STRING_M / 2.0, 0.0), Color(0.85, 0.8, 0.68))
	var middle := Vector3(0.0, -STRING_M - CARD.y / 2.0, 0.0)
	_box(CARD, middle, RED)
	_box(Vector3(CARD.x * 0.86, CARD.y * 0.5, CARD.z * 1.3), middle - Vector3(0.0, CARD.y * 0.12, 0.0), Color(0.97, 0.94, 0.88))
	# The words on both faces.
	for side: float in [1.0, -1.0]:
		var words := Label3D.new()
		words.text = "DO NOT\nUSE"
		words.font_size = 64
		words.pixel_size = 0.0005
		words.outline_size = 0
		words.modulate = RED
		words.double_sided = false
		words.position = middle + Vector3(0.0, -CARD.y * 0.12, side * CARD.z)
		words.rotation.y = 0.0 if side > 0.0 else PI
		add_child(words)
	GameState.drift_exposure_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	visible = GameState.is_tagged(instrument_id)


func _box(size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.8
	mesh.material = paint
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	add_child(part)

class_name ChetRadio
extends Node3D
## The field radio in the dome that Chet calls on (Give or Take, part 1). Hidden until his envelope
## job and Orin's survey are done; it stays afterwards. [PLACEHOLDER] Greybox shapes and spot.

signal clicked

const TABLE_SIZE := Vector3(0.5, 0.5, 0.4)
const WOOD := Color(0.45, 0.35, 0.25)
const CASE := Color(0.30, 0.40, 0.34)
const GRILLE := Color(0.16, 0.18, 0.17)
const STEEL := Color(0.66, 0.68, 0.70)
const LAMP := Color(0.95, 0.35, 0.25)

var click: Clickable
var _title := Label3D.new()


func _ready() -> void:
	_box(TABLE_SIZE, Vector3(0.0, TABLE_SIZE.y / 2.0, 0.0), WOOD)
	var top: float = TABLE_SIZE.y
	_box(Vector3(0.36, 0.22, 0.18), Vector3(0.0, top + 0.11, 0.0), CASE)
	_box(Vector3(0.16, 0.14, 0.01), Vector3(-0.07, top + 0.11, 0.095), GRILLE)
	_box(Vector3(0.05, 0.05, 0.02), Vector3(0.10, top + 0.08, 0.10), STEEL)
	_box(Vector3(0.03, 0.03, 0.02), Vector3(0.10, top + 0.16, 0.10), LAMP)
	_box(Vector3(0.012, 0.34, 0.012), Vector3(0.15, top + 0.38, -0.05), STEEL)
	_title.pixel_size = 0.0026
	_title.font_size = 48
	_title.outline_size = 12
	_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_title.modulate = Color(0.95, 0.80, 0.45)
	_title.position = Vector3(0.0, top + 0.66, 0.0)
	_title.text = ChetCase.line("stand_title")
	add_child(_title)
	click = Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(TABLE_SIZE.x, 0.8, TABLE_SIZE.z)
	shape.shape = hit
	shape.position = Vector3(0.0, 0.4, 0.0)
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.chet_changed.connect(refresh)
	GameState.certainty_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)  # The two quests before it open the call.
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	var stage: String = GameState.chet_stage
	visible = stage != ""
	click.hint = ChetCase.line("stand_hint_done" if stage == "done" else "stand_hint")
	click.verb = ChetCase.line("verb_look" if stage == "done" else "verb_call" if stage in ["", "ready", "home"] else "verb_work")
	if GameState.certainty_stage != "":  # Bought: the same radio, a new call sign.
		var shown: Dictionary = CollapseCase.call_sign(GameState)
		if shown.is_empty():
			shown = CertaintyCase.call_sign(GameState.certainty_stage)
		_title.text = shown.title
		click.hint = shown.hint
		click.verb = shown.verb
	else:
		_title.text = ChetCase.line("stand_title")
	if click.enabled != visible:
		click.enabled = visible
		click.collision_layer = 8 if visible else 0
		if not visible and Clickable.hovered == click:
			Clickable.hovered = null


func _box(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _part(box, at, color)


func _part(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	part.material_override = material
	part.position = at
	add_child(part)
	return part

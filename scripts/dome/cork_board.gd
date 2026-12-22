class_name CorkBoard
extends Node3D
## The corkboard on the dome's back wall, right of the airlock. A few old notes hang on it, and
## Form C-1 once Sora-7 has worked a few days. [PLACEHOLDER] Greybox shapes and spot.

signal clicked

const BOARD_SIZE := Vector3(0.74, 0.84, 0.04)
const FRAME := Color(0.36, 0.25, 0.16)
const CORK := Color(0.72, 0.53, 0.34)
const PAPER := Color(0.97, 0.94, 0.85)
const LINES := Color(0.45, 0.43, 0.40)
const TITLE := Color(0.95, 0.80, 0.45)

var click: Clickable
var form: Node3D
var _title := Label3D.new()
var _stamp: MeshInstance3D


func _ready() -> void:
	_box(self, BOARD_SIZE + Vector3(0.08, 0.08, -0.01), Vector3.ZERO, FRAME)
	_box(self, BOARD_SIZE, Vector3(0.0, 0.0, 0.01), CORK)
	_note(self, Vector3(-0.25, 0.27, 0.035), Vector2(0.16, 0.2), Color(0.98, 0.88, 0.52), 4.0, ScopeTheme.TEAL)
	_note(self, Vector3(-0.2, -0.31, 0.035), Vector2(0.22, 0.15), Color(0.74, 0.86, 0.92), -3.0, ScopeTheme.AMBER)
	_note(self, Vector3(0.24, -0.31, 0.035), Vector2(0.15, 0.15), Color(0.95, 0.76, 0.76), 5.0, ScopeTheme.TEAL)
	form = _note(self, Vector3(0.08, 0.08, 0.04), Vector2(0.42, 0.56), PAPER, -1.5, ScopeTheme.AMBER)
	_stamp = _box(form, Vector3(0.1, 0.1, 0.01), Vector3(0.11, -0.19, 0.012), ScopeTheme.TEAL)
	_title.pixel_size = 0.004
	_title.font_size = 36
	_title.outline_size = 12
	_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_title.modulate = TITLE
	_title.position = Vector3(0.0, BOARD_SIZE.y / 2.0 + 0.2, 0.12)
	add_child(_title)
	click = Clickable.new()
	click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = BOARD_SIZE + Vector3(0.1, 0.1, 0.2)
	shape.shape = hit
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.credential_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


## With no form on it, it is a board on a wall: nothing to press.
func refresh() -> void:
	var stage: String = GameState.credential_stage
	var hung: bool = stage != ""
	form.visible = hung
	_stamp.visible = stage == FormC1.SPONSORED
	_title.text = FormC1.line("board_title")
	_title.visible = hung
	click.hint = FormC1.line("board_hint")
	click.verb = FormC1.line("verb")
	click.enabled = hung
	click.collision_layer = 8 if hung else 0
	if not hung and Clickable.hovered == click:
		Clickable.hovered = null


## A sheet with a few written lines and its pin.
func _note(parent: Node3D, at: Vector3, size: Vector2, color: Color, tilt_deg: float, pin: Color) -> Node3D:
	var note := Node3D.new()
	note.position = at
	note.rotation.z = deg_to_rad(tilt_deg)
	parent.add_child(note)
	_box(note, Vector3(size.x, size.y, 0.01), Vector3.ZERO, color)
	for i: int in maxi(2, int(size.y / 0.075)):
		_box(note, Vector3(size.x * (0.72 if i % 2 == 0 else 0.55), 0.012, 0.004), Vector3(-size.x * 0.05, size.y * 0.5 - 0.075 - 0.055 * i, 0.007), LINES)
	_box(note, Vector3(0.03, 0.03, 0.03), Vector3(0.0, size.y * 0.5 - 0.025, 0.015), pin)
	return note


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part

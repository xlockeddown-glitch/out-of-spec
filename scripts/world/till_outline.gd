class_name TillOutline
extends MeshInstance3D
## A quiet cream line around the cell under the rover while Space would till, plant or
## harvest it (RoverController.space_works_soil(), the act's own rule). Beside it, the
## DigOutline marks the cell in front, the one a dig takes. View only: nothing is saved
## or sent.

## [PLACEHOLDER] Over the farm's soil tiles, and wide enough to be the first line seen.
const LIFT_M: float = 0.1
const WIDTH_M: float = 0.08
const COLOR := Color(ScopeTheme.ENAMEL_TOP, 0.85)
## [PLACEHOLDER] The rule is asked when the rover comes to another cell, and this often on
## one cell (s): it looks at every fissure and boulder.
const ASK_S: float = 0.2

@export var rover: RoverController

var _cell := Vector2i.MAX
var _drawn := Vector2i.MAX
var _wait: float = 0.0
var _mesh := ImmediateMesh.new()
var _material := StandardMaterial3D.new()


func _ready() -> void:
	mesh = _mesh
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = COLOR
	GameState.terrain_changed.connect(_forget)


func _process(delta: float) -> void:
	if rover == null:
		return
	var under: Vector3i = rover.cell_under()
	var cell := Vector2i(under.x, under.z)
	_wait -= delta
	if cell == _cell and _wait > 0.0:
		return
	_cell = cell
	_wait = ASK_S
	visible = rover.space_works_soil()
	if visible and cell != _drawn:
		_drawn = cell
		DigOutline.draw_cell(_mesh, _material, cell, WIDTH_M, LIFT_M)


func _forget() -> void:
	_drawn = Vector2i.MAX


## The cell it was last drawn around.
func shown_cell() -> Vector2i:
	return _drawn

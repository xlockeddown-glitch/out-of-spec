class_name WorkSquare
extends MeshInstance3D
## Slice 444: the main square. It marks the soil cell under the tractor, the one Space tills
## (or, once tilled, plants, checks or harvests), and shows only while Space would do
## something there. It is a bold full frame with a soft fill, so it cannot be mistaken for the
## quiet corner brackets of the dig target (DigOutline), which is a different cell in front.

## How far above the ground (clear of the raised soil tiles of the classic look), how thick the frame is, and the fill's opacity [PLACEHOLDER].
const LIFT_M: float = 0.2
const FRAME_M: float = 0.16
const FILL_ALPHA: float = 0.22
const FRAME_ALPHA: float = 0.95

@export var rover: RoverController

var _cell := Vector3i(0, -1, 0)
var _material := StandardMaterial3D.new()
var _mesh := ImmediateMesh.new()


## The soil cell Space would work with this rover now, or Vector3i(0, -1, 0) when it would do
## nothing: no soil grid, no rover on the farm's ground, the player out on foot, or the
## cell is rock. Also what the tests ask.
static func cell_of(of_rover: RoverController) -> Vector3i:
	var none := Vector3i(0, -1, 0)
	if of_rover == null or of_rover.soil_grid == null or not of_rover.can_aim_dig():
		return none
	var cell: Vector3i = of_rover.soil_grid.world_to_cell(of_rover.global_position)
	var item: int = of_rover.soil_grid.get_cell_item(cell)
	if item != FarmGrid.Tile.SOIL_UNTILLED and item != FarmGrid.Tile.SOIL_TILLED:
		return none
	return cell


func _ready() -> void:
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.vertex_color_use_as_albedo = true
	GameState.terrain_changed.connect(_forget)


func _process(_delta: float) -> void:
	var cell: Vector3i = cell_of(rover)
	visible = cell.y == 0
	if not visible:
		return
	if cell != _cell:
		_cell = cell
		_draw()


func _forget() -> void:
	_cell = Vector3i(0, -1, 0)


## The soil cell's footprint as a rect in world x, z.
func footprint() -> Rect2:
	var grid: GridMap = rover.soil_grid
	var centre: Vector3 = grid.to_global(grid.map_to_local(_cell))
	var size := Vector2(grid.cell_size.x, grid.cell_size.z)
	return Rect2(Vector2(centre.x, centre.z) - size * 0.5, size)


func _draw() -> void:
	var rect: Rect2 = footprint()
	var teal: Color = ScopeTheme.TEAL
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material)
	_quad(rect, Color(teal, FILL_ALPHA))
	var frame := Color(ScopeTheme.INK, FRAME_ALPHA)
	var w: float = FRAME_M
	_quad(Rect2(rect.position, Vector2(rect.size.x, w)), frame)
	_quad(Rect2(rect.position + Vector2(0.0, rect.size.y - w), Vector2(rect.size.x, w)), frame)
	_quad(Rect2(rect.position + Vector2(0.0, w), Vector2(w, rect.size.y - 2.0 * w)), frame)
	_quad(Rect2(rect.position + Vector2(rect.size.x - w, w), Vector2(w, rect.size.y - 2.0 * w)), frame)
	_mesh.surface_end()


## One flat quad that follows the ground (a point each metre).
func _quad(rect: Rect2, color: Color) -> void:
	var corners: Array[Vector2] = [rect.position, rect.position + Vector2(rect.size.x, 0.0), rect.end, rect.position + Vector2(0.0, rect.size.y)]
	for index: int in [0, 1, 2, 0, 2, 3]:
		var point: Vector2 = corners[index]
		_mesh.surface_set_color(color)
		_mesh.surface_add_vertex(Vector3(point.x, Terrain.height(point, GameState.dug) + LIFT_M, point.y))

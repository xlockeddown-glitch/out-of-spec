class_name VentMap
extends Control
## Visit-only breadcrumb trail and terminal overlay. Colours and sizes [PLACEHOLDER].

const PX: float = 10.0
const MARGIN: float = 16.0
const WALL := Color("393c45")
const UNKNOWN := Color("11131a")
const FLOOR := Color("696465")
const TRAIL := Color("ffe294")
const PLAYER := Color.WHITE
const FAN := Color("ff755f")
const REFILL := Color("73ffc6")
const BLAST := Color("ff903a")

var area: WalkArea
var visited: Dictionary = {}
var player: Vector2i
var mapped: bool = false
var trail_scale: float = 1.0


func _init(for_area: WalkArea) -> void:
	area = for_area
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(area.width(), area.height()) * PX
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -size.x - MARGIN
	offset_right = -MARGIN
	offset_top = MARGIN
	offset_bottom = MARGIN + area.height() * PX
	visit(area.spawn_cell)


## True once per floor cell this visit.
func visit(cell: Vector2i) -> bool:
	if area.char_at(cell) == WalkArea.WALL:
		return false
	if cell != player:
		player = cell
		queue_redraw()
	if visited.has(cell):
		return false
	visited[cell] = true
	return true


func _center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * PX


func trail_radius() -> float:
	return PX * 0.17 * trail_scale


func _draw() -> void:
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			var color: Color = UNKNOWN
			if area.char_at(cell) == WalkArea.WALL:
				color = WALL
			elif mapped:
				color = VentLook.THIN if area.thin_air.has(cell) else FLOOR
				if cell in area.blast.get("cells", []):
					color = BLAST
			draw_rect(Rect2(Vector2(cell) * PX, Vector2.ONE * PX), color)
			if visited.has(cell):
				draw_circle(_center(cell), trail_radius(), TRAIL)
	if mapped:
		for door: Dictionary in area.doors:
			draw_circle(_center(door.cell), PX * 0.4, FAN)
		for cache: Dictionary in area.caches:
			draw_circle(_center(cache.cell), PX * 0.35, WalkAreaScene.CACHE_COLOR)
		for cell: Vector2i in area.air_refills:
			draw_circle(_center(cell), PX * 0.35, REFILL)
		draw_circle(_center(area.hatch_cell), PX * 0.45, WalkAreaScene.HATCH_COLOR)
	draw_circle(_center(player), PX * 0.45, PLAYER)

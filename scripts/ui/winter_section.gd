extends Control
## A section through the ice at the strap, with fresh snow at the arrow.
const ICE := Color("#C2EEFA")
const EDGE := Color("#5688A8")
const LEATHER := Color("#713D31")
const GOLD := Color("#FFBF35")

func _ready() -> void:
	custom_minimum_size = Vector2(152, 216)
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var zoom := minf(size.x / 126, size.y / 216)
	draw_set_transform(size * 0.5 - Vector2(63, 108) * zoom, 0, Vector2.ONE * zoom)
	draw_rect(Rect2(22, 10, 82, 196), EDGE)
	draw_rect(Rect2(25, 10, 76, 196), ICE)
	draw_rect(Rect2(29, 10, 55, 196), Color("#E4FAFF"))
	draw_rect(Rect2(94, 10, 4, 196), Color("#93CEE9"))
	for y: int in [7, 209]:
		draw_line(Vector2(22, y), Vector2(104, y), EDGE, 12, true)
		draw_line(Vector2(27, y - 2), Vector2(99, y - 2), ICE, 3, true)
	draw_colored_polygon([Vector2(3, 17), Vector2(23, 24), Vector2(3, 31)], GOLD)
	var bands: Array = WhichWinterQuest.core().lines
	for i: int in bands.size():
		var y := 39 + i * 31
		draw_arc(Vector2(42 + (i * 17) % 40, y - 13), 3, 0, TAU, 14, Color("#93CEE9"), 1.4, true)
		if bands[i] == "thaw":
			draw_line(Vector2(25, y), Vector2(101, y), EDGE, 1.7, true)
			continue
		var storm: bool = bands[i] == "storm"
		var dust := Color("#AB3226") if storm else Color("#765040")
		draw_line(Vector2(25, y), Vector2(101, y), dust, 13 if storm else 5)
		for j: int in 12:
			draw_circle(Vector2(29 + j * 6, y - 2 + (j * 7) % 4), 1.6, Color("#FFA968") if storm else Color("#C39063"))
	draw_rect(Rect2(31, 14, 4, 188), Color(1, 1, 1, 0.53))
	# Canvas satchel with the strap looped over the flap.
	draw_arc(Vector2(62, 183), 10, PI, TAU, 18, LEATHER, 4, true)
	draw_rect(Rect2(40, 179, 45, 23), LEATHER)
	draw_rect(Rect2(43, 181, 39, 18), Color("#EBAE60"))
	draw_polyline([Vector2(43, 182), Vector2(62, 192), Vector2(82, 182)], LEATHER, 2, true)
	draw_circle(Vector2(62, 192), 3, GOLD)

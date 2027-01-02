extends Control
## A section through the ice at the strap, with fresh snow at the arrow.
const ICE := PolarLook.ICE_PALE_BLUE
const EDGE := PolarLook.ICE_DEEP_BLUE
const LEATHER := FarHallArt.HIDE
const GOLD := PaperTheme.RUST_INK

func _ready() -> void:
	custom_minimum_size = Vector2(152, 216)
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var zoom := minf(size.x / 126, size.y / 216)
	draw_set_transform(size * 0.5 - Vector2(63, 108) * zoom, 0, Vector2.ONE * zoom)
	draw_rect(Rect2(22, 10, 82, 196), EDGE)
	draw_rect(Rect2(25, 10, 76, 196), ICE)
	draw_rect(Rect2(29, 10, 55, 196), FarHallArt.FROST)
	draw_rect(Rect2(94, 10, 4, 196), FarHallArt.ICE)
	for y: int in [7, 209]:
		draw_line(Vector2(22, y), Vector2(104, y), EDGE, 12, true)
		draw_line(Vector2(27, y - 2), Vector2(99, y - 2), ICE, 3, true)
	draw_colored_polygon([Vector2(3, 17), Vector2(23, 24), Vector2(3, 31)], GOLD)
	var bands: Array = WhichWinterQuest.core().lines
	for i: int in bands.size():
		var y := 39 + i * 31
		draw_arc(Vector2(42 + (i * 17) % 40, y - 13), 3, 0, TAU, 14, FarHallArt.ICE, 1.4, true)
		if bands[i] == "thaw":
			draw_line(Vector2(25, y), Vector2(101, y), EDGE.darkened(0.25), 1.7, true)
			continue
		var storm: bool = bands[i] == "storm"
		var dust := ScopeTheme.CARD_ALERT if storm else LEATHER
		draw_line(Vector2(25, y), Vector2(101, y), dust, 13 if storm else 5)
		for j: int in 12:
			draw_circle(Vector2(29 + j * 6, y - 2 + (j * 7) % 4), 1.6, ScopeTheme.MARS_LIT if storm else FarHallArt.WORN)
	draw_rect(Rect2(31, 14, 4, 188), PolarLook.SNOW_WHITE)
	# Canvas satchel with the strap looped over the flap.
	draw_arc(Vector2(62, 183), 10, PI, TAU, 18, LEATHER, 4, true)
	draw_rect(Rect2(40, 179, 45, 23), LEATHER)
	draw_rect(Rect2(43, 181, 39, 18), PolarLook.CORE_AMBER)
	draw_polyline([Vector2(43, 182), Vector2(62, 192), Vector2(82, 182)], LEATHER, 2, true)
	draw_circle(Vector2(62, 192), 3, GOLD)

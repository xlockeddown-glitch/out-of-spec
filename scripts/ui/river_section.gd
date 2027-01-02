extends Control
## The river seen from above, once for each way. Two arrows add up on the way down and pull against each
## other on the way up. Under each is the time that the two speeds would take, beside the one on the watch.

const WIDE := 300.0
const HIGH := 252.0
const PER_MS := 54.0


func _ready() -> void:
	custom_minimum_size = Vector2(WIDE, HIGH)
	size_flags_vertical = SIZE_SHRINK_BEGIN  # Both ways are in view on a phone.
	mouse_filter = MOUSE_FILTER_IGNORE
	GameState.side_changed.connect(queue_redraw)


func show_speeds() -> void:
	queue_redraw()


func _draw() -> void:
	var row: Dictionary = RiverSpeedQuest.row_of(GameState)
	draw_set_transform(Vector2((size.x - WIDE) * 0.5, (size.y - HIGH) * 0.5))
	var known: bool = row.stage not in ["", "down", "up", "sums"]
	var speeds := Vector2(RiverSpeedQuest.tune().boat_ms, RiverSpeedQuest.river_ms()) if known else Vector2(RiverSpeedQuest.tried) / 10.0
	var tries: bool = known or row.stage == "sums"
	_way("down", 0.0, speeds, tries, row.stage not in ["", "down"])
	_way("up", 136.0, speeds, tries, row.stage not in ["", "down", "up"])


func _way(way: String, top: float, speeds: Vector2, tries: bool, timed: bool) -> void:
	var font := get_theme_default_font()
	var river := Rect2(0, top + 24, WIDE, 62)
	draw_string(font, Vector2(2, top + 17), RiverSpeedQuest.line("sums_way_" + way), HORIZONTAL_ALIGNMENT_LEFT, 90, 18, PaperTheme.INK)
	var water := ScopeTheme.chip_box(ScopeTheme.GLASS_LINE) as StyleBoxFlat
	water.bg_color = PaperTheme.BLUE.lerp(PaperTheme.MINT, 0.5)
	draw_style_box(water, river)
	for x: float in [14.0, WIDE - 14.0]:
		draw_line(Vector2(x, river.position.y - 5), Vector2(x, river.end.y + 5), PaperTheme.RUST_INK, 5)
	if tries:
		# Both arrows start where the boat does. The river's always points right.
		var sign_x: float = 1.0 if way == "down" else -1.0
		var start: float = 30.0 if way == "down" else WIDE - 30.0
		_arrow(Vector2(start, top + 41), sign_x * speeds.x * PER_MS, PaperTheme.RUST_INK)
		_arrow(Vector2(start + sign_x * speeds.x * PER_MS, top + 66), speeds.y * PER_MS, PaperTheme.TEAL_INK)
		draw_string(font, Vector2(92, top + 17), RiverSpeedQuest.line("sums_boat", {"v": RiverSpeedQuest.seconds_text(speeds.x)}), HORIZONTAL_ALIGNMENT_LEFT, 106, 16, PaperTheme.RUST_INK)
		draw_string(font, Vector2(196, top + 17), RiverSpeedQuest.line("sums_river", {"v": RiverSpeedQuest.seconds_text(speeds.y)}), HORIZONTAL_ALIGNMENT_LEFT, 106, 16, PaperTheme.TEAL_INK)
		var takes: float = RiverSpeedQuest.would_take_s(way, speeds)
		var fits: bool = RiverSpeedQuest.fits(way, speeds)
		var words: String = RiverSpeedQuest.line("sums_never") if takes == INF else RiverSpeedQuest.line("sums_takes", {"s": RiverSpeedQuest.seconds_text(takes)})
		draw_string(font, Vector2(4, top + 110), words, HORIZONTAL_ALIGNMENT_LEFT, 140, 19, PaperTheme.TEAL_INK if fits else PaperTheme.RUST_INK)
	if timed:
		draw_string(font, Vector2(128, top + 110), RiverSpeedQuest.line("sums_measured", {"s": SP811.integer(roundi(RiverSpeedQuest.post_s(way)))}), HORIZONTAL_ALIGNMENT_RIGHT, WIDE - 132, 17, PaperTheme.INK)


func _arrow(from: Vector2, long: float, tint: Color) -> void:
	if absf(long) < 1.0:
		draw_circle(from, 4, tint, true, -1, true)
		return
	var tip := from + Vector2(long, 0)
	var head: float = minf(absf(long), 14.0) * signf(long)
	draw_line(from, tip - Vector2(head * 0.8, 0), tint, 7)
	draw_colored_polygon([tip, tip + Vector2(-head, -10), tip + Vector2(-head, 10)], tint)

extends Control

const Q := LakeOverflowQuest

func _ready() -> void:
	custom_minimum_size = Vector2(152, 122)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameState.side_changed.connect(queue_redraw)


func _draw() -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	var at := Vector2(size.x * 0.5, 68)
	var colors := [PaperTheme.BLUE.darkened(0.28), PaperTheme.HONEY.darkened(0.24), PaperTheme.MINT.darkened(0.35)]
	if row.stage == "lit" or row.found & Q.HINT:
		var sunk: bool = row.stage != "lit"
		draw_rect(Rect2(at + Vector2(-64, 13), Vector2(128, 38)), PaperTheme.BLUE)
		draw_line(at + Vector2(-64, 13), at + Vector2(64, 13), PaperTheme.TEAL_INK, 3.0, true)
		var float_at := at + Vector2(0, 26 if sunk else 12)
		draw_circle(float_at, 17, colors[int(row.value) - Q.THROW if sunk else int(row.value)], true, -1, true)
		draw_line(float_at + Vector2(12, 6), at + Vector2(58, 1), PaperTheme.RUST_INK, 2.0, true)
		draw_rect(Rect2(float_at + Vector2(-6, -30), Vector2(12, 16)), PaperTheme.HONEY)
		return
	var rim: Color = PaperTheme.INK.lightened(0.26)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-56, -19), at + Vector2(17, -19),
		at + Vector2(10, 39), at + Vector2(-48, 39)]), rim)
	var water: float = -14.0 if (row.found & (Q.BRIM | Q.HELD)) else 0.0
	draw_rect(Rect2(at + Vector2(-45, water), Vector2(53, 33 - water)), PaperTheme.BLUE)
	draw_rect(Rect2(at + Vector2(34, 7), Vector2(25, 32)), PaperTheme.CREAM)
	if row.found & Q.HELD:
		draw_rect(Rect2(at + Vector2(37, 20), Vector2(19, 16)), PaperTheme.BLUE)
	for tick: int in 3:
		draw_line(at + Vector2(49, 14 + tick * 8), at + Vector2(56, 14 + tick * 8), rim, 1.5)
	var index: int = Q.selected(row.found)
	if index >= 0:
		draw_circle(at + Vector2(-20, 9 if row.found & Q.HELD else -36), 13.0 + index * 2,
			colors[index], true, -1, true)
	else:
		for i: int in colors.size():
			draw_circle(at + Vector2(-45 + i * 42, -42), 12.0 + i * 2, colors[i], true, -1, true)

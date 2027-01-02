class_name LevelCard
extends CanvasLayer
## The small card for a new level: the skill's own little picture (LevelSparkShapes), the words,
## and what the level brings. When there is room beside a page, it is one small line at the edge.
## It takes no clicks and no focus.

const LAYER: int = 91
const PICTURE_PX: int = 92
const SMALL_PICTURE_PX: int = 44
const WORDS_WIDE: float = 380.0
## Near the character the words wrap sooner, down to this; after that the card itself shrinks.
const WORDS_NARROW: float = 240.0
## The card stays this far from the middle of the character, for the firework too [PLACEHOLDER].
const CLEAR_PX: float = 110.0
## The big card stands at the left edge, this far down the screen, clear of the character, the
## log and the lines for what a button does [PLACEHOLDER].
const DOWN: float = 0.34
const EDGE_PX: float = 20.0
## On a phone the big card covers nothing in this group: the dome's readings and the watch.
const KEEP_CLEAR: StringName = &"level_card_clear"
const GAP_PX: float = 16.0
const NEWS_PX: int = 20
const SMALL_TOP_PX: float = 6.0
const COME_S: float = 0.22

var card := PanelContainer.new()
var words: Label
var news: Label
var small: bool = false
## Where the character stands across the screen (LevelUps).
var middle_px: float = INF

var _big: MeshInstance3D
var _age_s: float = 0.0
var _keep_s: float = 0.0
var _down: float = 0.0  # how far under its usual place the big card stands
var _told: Array = []
var _lines: VBoxContainer


static func make(skill: String, level: int, rewards: String, tier: int, at_edge: bool, keep_s: float) -> LevelCard:
	var made := LevelCard.new()
	made.name = "LevelCard"
	made.small = at_edge
	made._keep_s = keep_s
	made._told = [skill, level, rewards, tier]
	made._build(skill, level, rewards, tier)
	return made


static func line(skill: String, level: int) -> String:
	return "%s is now level %s." % [DataManager.get_record(GameState.SKILLS_TABLE, StringName(skill), "skills").get("display_name", skill), SP811.integer(level)]


func _build(skill: String, level: int, rewards: String, tier: int) -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tint: Color = LevelSpark.group_colors(skill)[0]
	card.add_theme_stylebox_override(&"panel", ScopeTheme.box(NotebookPaper.PAPER, LevelSparkShapes.GOLD.darkened(0.12) if tier > LevelSpark.PLAIN else tint.darkened(0.15), 4 if tier > LevelSpark.PLAIN else 3, 14, 8 if small else 12))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 8 if small else 14)
	row.add_child(_picture(skill, SMALL_PICTURE_PX if small else PICTURE_PX))
	var lines := VBoxContainer.new()
	_lines = lines
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	words = NotebookUI._words(line(skill, level), NotebookSticker.INK, 20 if small else 27)
	words.autowrap_mode = TextServer.AUTOWRAP_OFF if small else TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(words)
	if rewards != "" and not small:
		news = NotebookUI._words(rewards, NotebookSticker.INK, NEWS_PX)
		news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(news)
	row.add_child(lines)
	card.add_child(row)
	if small:
		card.grow_horizontal = Control.GROW_DIRECTION_BOTH
		card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		card.position.y = SMALL_TOP_PX
		card.pivot_offset_ratio = Vector2(0.5, 0)
	else:
		card.grow_vertical = Control.GROW_DIRECTION_BOTH
		card.set_anchors_preset(Control.PRESET_TOP_LEFT)
		card.anchor_top = DOWN
		card.anchor_bottom = DOWN
		card.offset_left = EDGE_PX
		card.offset_right = EDGE_PX
		card.pivot_offset_ratio = Vector2(0, 0.5)
	card.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	add_child(card)


## The skill's big thing in a little world of its own.
func _picture(skill: String, px: int) -> Control:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.size = Vector2i.ONE * px * 2
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 1.5
	eye.position = Vector3(0, 0, 4)
	view.add_child(eye)
	_big = MeshInstance3D.new()
	var meshes: Array[ArrayMesh] = LevelSpark.big_meshes(skill)
	LevelSpark._show(_big, meshes[0], view)
	_big.transform = Transform3D.IDENTITY
	if meshes[1] != null:
		var part := MeshInstance3D.new()
		LevelSpark._show(part, meshes[1], _big)
		part.transform = LevelSparkMoves.part(LevelSpark.record(skill)["move"], 0.97)
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER  # a taller card must not cut its sides off
	frame.custom_minimum_size = Vector2.ONE * px
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(view)
	return frame


func _ready() -> void:
	_place()


func _process(delta: float) -> void:
	if not visible:
		return  # nobody can read it, so its time waits
	_age_s += delta
	if _age_s >= _keep_s:
		queue_free()
		return
	_big.rotation = Vector3(0.1, 0.0 if GameSettings.reduced_effects() else 0.4 * sin(_age_s * 2.4), 0)
	_place()


## Lets go soon, as another one waits.
func hurry(most_s: float) -> void:
	_keep_s = minf(_keep_s, maxf(_age_s + COME_S, most_s))


## A page opened over the big card: it goes on as the small one at the edge.
func make_small(most_s: float) -> void:
	small = true
	_down = 0.0
	_keep_s = minf(_keep_s, _age_s + most_s)
	card.free()
	card = PanelContainer.new()
	news = null
	_build.callv(_told)
	_place()


## How large the card is drawn. In a small window it is larger, yet it stays off the character.
func _fit() -> float:
	var fit: float = maxf(1.0, 0.8 / get_tree().root.get_stretch_transform().get_scale().y)
	if small:
		return fit
	var room: float = middle_px - CLEAR_PX - EDGE_PX
	var around: float = card.get_combined_minimum_size().x - _lines.get_combined_minimum_size().x
	var whole: float = ceilf(words.get_theme_font(&"font").get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, words.get_theme_font_size(&"font_size")).x) + 2.0
	var wide: float = maxf(minf(whole if news == null else maxf(whole, WORDS_WIDE), room / fit - around), minf(whole, WORDS_NARROW))
	if not is_equal_approx(words.custom_minimum_size.x, wide):
		words.custom_minimum_size.x = wide
		if news != null:
			news.custom_minimum_size.x = wide
		# The box closes around its middle again when the words need fewer lines.
		card.offset_top = _down
		card.offset_bottom = _down
		card.offset_right = EDGE_PX
	return minf(fit, room / (around + wide))


## On a phone the big card goes down under whatever is in KEEP_CLEAR and stands in its place. Where
## the rest of the screen is too low for it, it is drawn smaller, as far as its words can be read.
func _under_readings(fit: float) -> float:
	var down: float = 0.0
	if not small and PhoneZoom.is_small():
		var screen: Vector2 = card.get_viewport_rect().size
		var own: Vector2 = card.get_combined_minimum_size()
		var middle: float = screen.y * DOWN
		for taken: Control in get_tree().get_nodes_in_group(KEEP_CLEAR):
			var box: Rect2 = taken.get_global_rect()
			var half: float = own.y * fit / 2.0
			if not taken.is_visible_in_tree() or box.position.x >= EDGE_PX + own.x * fit \
					or box.end.y + GAP_PX <= middle - half or box.position.y >= middle + half:
				continue
			var least: float = PhoneZoom.WORDS / (PhoneZoom.pixels() * NEWS_PX)
			fit = minf(fit, maxf(least, (screen.y - box.end.y - GAP_PX * 2.0) / own.y))
			middle = box.end.y + GAP_PX + own.y * fit / 2.0
		down = middle - screen.y * DOWN
	if not is_equal_approx(down, _down):
		_down = down
		card.offset_top = down
		card.offset_bottom = down
	return fit


func _place() -> void:
	var fit: float = _under_readings(_fit())
	var come: float = clampf(_age_s / COME_S, 0.0, 1.0)
	var go: float = clampf((_keep_s - _age_s) / COME_S, 0.0, 1.0)
	card.modulate.a = minf(come, go)
	if GameSettings.reduced_effects():
		card.scale = Vector2.ONE * fit
		return
	card.scale = Vector2.ONE * fit * (0.85 + 0.15 * LevelSparkMoves._spring(come)) * (1.0 if go >= 1.0 else 0.9 + 0.1 * go)

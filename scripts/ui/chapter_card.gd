class_name ChapterCard
extends CanvasLayer
## Full-screen story chapter card: painted picture (or fallback color plate),
## title, one line, and CONTINUE. Modal over the game; marks nothing seen itself.

signal closed

const GROUP: StringName = &"chapter_card"
const FADE_S: float = 0.4
const GUARD_S: float = 0.4
const DRIFT_FRAC: float = 0.02
const DRIFT_S: float = 12.0
const MAX_PICTURE := Vector2(1280.0, 720.0)
const EDGE_PX: float = 24.0
const SEPARATION_PX: int = 12

const PLATES: Dictionary[String, Color] = {
	"arrival": Color("#C66240"),
	"trusted": Color("#2E6F6D"),
	"approx": Color("#B5802A"),
	"silk": Color("#3E5B76"),
	"export": Color("#4E6B47"),
}

## Overridable so tests can verify missing-picture fallback even once art exists.
static var pictures_dir: String = "res://assets/ui/chapters"

var chapter_id: String = ""
var closed_by_player: bool = false

var _record: Dictionary = {}
var _blocked_before: bool = false
var _focus_before: Control
var _closing: bool = false
var _elapsed: float = 0.0
var _reduced: bool = false

var _shade: ColorRect
var _paper: PanelContainer
var _column: VBoxContainer
var _frame: Control
var _picture: Control
var _title: Label
var _line: Label
var _continue: Button
var _prompt_text: String = ""


static func open_for(parent: Node, id: String) -> ChapterCard:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	if parent.get_tree().get_first_node_in_group(GROUP) != null:
		return null
	var record: Dictionary = StoryChapters.record_of(id)
	if record.is_empty():
		return null
	var card := ChapterCard.new()
	card.chapter_id = id
	card._record = record
	parent.add_child(card)
	return card


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	_reduced = GameSettings.reduced_effects()

	_shade = ColorRect.new()
	_shade.color = Color(0.08, 0.05, 0.08, 0.68)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.add_to_group(QuestsUI.MODAL_GROUP)
	_shade.theme = ScopeTheme.theme()
	_shade.modulate.a = 1.0 if _reduced else 0.0
	add_child(_shade)

	_paper = PanelContainer.new()
	_paper.add_theme_stylebox_override(&"panel", ScopeTheme.box(ClockUI.PAPER, ScopeTheme.ENAMEL_LIP, 3, 24, 20))
	_shade.add_child(_paper)

	_column = VBoxContainer.new()
	_column.add_theme_constant_override(&"separation", SEPARATION_PX)
	_paper.add_child(_column)

	_frame = Control.new()
	_frame.clip_contents = true
	_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_column.add_child(_frame)
	_picture = _make_picture()
	_frame.add_child(_picture)

	_title = PlanBoardUI._label(PlayerText.glue(str(_record.get("title", ""))), ScopeTheme.CARD_INK, 34)
	_title.add_theme_font_override(&"font", ScopeTheme.display_font())
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_child(_title)

	_line = PlanBoardUI._label(PlayerText.glue(str(_record.get("line", ""))), ScopeTheme.CARD_INK, 22)
	_line.add_theme_font_override(&"font", ScopeTheme.body_font())
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_child(_line)

	_continue = PlanBoardUI._button("")
	_continue.theme_type_variation = ScopeTheme.PHONE_KEY
	_continue.add_theme_font_override(&"font", ScopeTheme.display_font())
	_continue.add_theme_font_size_override(&"font_size", 24)
	_continue.custom_minimum_size.y = 48
	_continue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_continue.pressed.connect(_on_continue_pressed)
	_column.add_child(_continue)
	_refresh_prompt()

	get_viewport().size_changed.connect(_fit)
	CoopSession.lost.connect(close)
	GameState.farm_loaded.connect(close)

	_fit()
	_continue.grab_focus()


func _make_picture() -> Control:
	var path: String = "%s/%s.webp" % [pictures_dir, chapter_id]
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path, "Texture2D") as Texture2D
		if tex != null:
			var rect := TextureRect.new()
			rect.texture = tex
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			return rect
	var plate := ColorRect.new()
	plate.color = PLATES.get(chapter_id, ScopeTheme.ENAMEL_INSET)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return plate


func _refresh_prompt() -> void:
	var next_text: String = PlayerText.glue("CONTINUE  (%s)" % Controls.prompt(&"ui_accept"))
	if next_text != _prompt_text:
		_prompt_text = next_text
		_continue.text = next_text


func _fit() -> void:
	if not is_inside_tree():
		return
	var extent: Vector2 = get_viewport().get_visible_rect().size
	var max_paper: Vector2 = (extent - Vector2(EDGE_PX * 2.0, EDGE_PX * 2.0)).max(Vector2(320.0, 240.0))
	var pad_x: float = _paper.get_combined_minimum_size().x - _column.get_combined_minimum_size().x
	var max_inner_w: float = maxf(max_paper.x - pad_x, 240.0)
	var target_inner_w: float = minf(MAX_PICTURE.x, max_inner_w)

	# Measure the words at the target width with zero picture height first.
	_frame.custom_minimum_size = Vector2.ZERO
	_paper.size = Vector2(target_inner_w + pad_x, 0.0)
	var words_h: float = _paper.get_combined_minimum_size().y
	var avail_h: float = maxf(max_paper.y - words_h, 90.0)
	var pic_h: float = minf(MAX_PICTURE.y, minf(avail_h, target_inner_w * 9.0 / 16.0))
	var pic_w: float = minf(MAX_PICTURE.x, pic_h * 16.0 / 9.0)

	# Re-check in case narrowing to 16:9 wrapped a line onto an extra row.
	_frame.custom_minimum_size = Vector2(pic_w, pic_h)
	_paper.size = Vector2(pic_w + pad_x, 0.0)
	var over: float = _paper.get_combined_minimum_size().y - max_paper.y
	if over > 0.0:
		pic_h = maxf(pic_h - over, 90.0)
		pic_w = minf(MAX_PICTURE.x, pic_h * 16.0 / 9.0)
		_frame.custom_minimum_size = Vector2(pic_w, pic_h)
		_paper.size = Vector2(pic_w + pad_x, 0.0)

	_paper.size = _paper.get_combined_minimum_size()
	_paper.position = ((extent - _paper.size) * 0.5).max(Vector2(EDGE_PX, EDGE_PX))
	_pose_picture()


func _pose_picture() -> void:
	var frame_size: Vector2 = _frame.custom_minimum_size
	if _reduced:
		_picture.size = frame_size
		_picture.position = Vector2.ZERO
		return
	var extra: Vector2 = frame_size * DRIFT_FRAC
	_picture.size = frame_size + extra
	var t: float = clampf(_elapsed / DRIFT_S, 0.0, 1.0)
	_picture.position = -extra * t


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if _closing:
		return
	_elapsed += maxf(delta, 0.0)
	if is_inside_tree():
		if SceneSwitcher.swap_pending() or GameState.local_player_id in CoopBeds.in_bed:
			close()
			return
		var owner: Control = get_viewport().gui_get_focus_owner()
		if owner != _continue:
			_continue.grab_focus()
	_refresh_prompt()
	_reduced = GameSettings.reduced_effects()
	_shade.modulate.a = 1.0 if _reduced else clampf(_elapsed / FADE_S, 0.0, 1.0)
	_pose_picture()


func _on_continue_pressed() -> void:
	if _elapsed < GUARD_S:
		return
	closed_by_player = true
	close()


func _input(event: InputEvent) -> void:
	if _closing:
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction:
		get_viewport().set_input_as_handled()
		if _elapsed >= GUARD_S and (event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel")):
			closed_by_player = true
			close()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	queue_free()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if _picture is TextureRect:
		(_picture as TextureRect).texture = null
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	elif is_instance_valid(_continue) and _continue.has_focus():
		_continue.release_focus()

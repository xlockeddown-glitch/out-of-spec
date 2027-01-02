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
## The longest frame the card counts: loading the picture makes the first one long, and that
## must not use up the fade and the time in which presses are swallowed.
const MAX_FRAME_S: float = 0.1
const MAX_PICTURE := Vector2(1280.0, 720.0)
const EDGE_PX: float = 24.0
const PAD := Vector2(26.0, 24.0)
const GAP_PX: float = 14.0
const TITLE_PX: int = 58
const LINE_PX: int = 28
const KEY_PX: int = 24
const KEY_SIZE := Vector2(300.0, 52.0)

const PLATES: Dictionary[String, Color] = {
	"arrival": Color("#C66240"),
	"trusted": Color("#2E6F6D"),
	"approx": Color("#B58029"),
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
var _paper: Panel
var _frame: Control
var _picture: Control
var _title: Label
var _line: Label
var _continue: Button
var _prompt_text: String = ""
## False from a mouse press in the swallowed time until the next one.
var _down_counts: bool = true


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
	_shade.color = Color(0.08, 0.05, 0.08, 0.8)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.add_to_group(QuestsUI.MODAL_GROUP)
	_shade.set_meta(PhoneZoom.OWN_FIT, true)
	_shade.theme = PaperTheme.theme()
	_shade.modulate.a = 1.0 if _reduced else 0.0
	add_child(_shade)

	_paper = Panel.new()
	_paper.add_theme_stylebox_override(&"panel", ScopeTheme.box(ClockUI.PAPER, ScopeTheme.ENAMEL_LIP, 3, 22, 0))
	_shade.add_child(_paper)

	_frame = Control.new()
	_frame.clip_contents = true
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.add_child(_frame)
	_picture = _make_picture()
	_frame.add_child(_picture)

	_title = _words("title", TITLE_PX, ScopeTheme.display_font())
	_line = _words("line", LINE_PX, ScopeTheme.body_font())

	_continue = PlanBoardUI._button("")
	_continue.theme_type_variation = ScopeTheme.PHONE_KEY
	_continue.add_theme_font_override(&"font", ScopeTheme.display_font())
	_continue.add_theme_font_size_override(&"font_size", KEY_PX)
	_continue.button_down.connect(func() -> void: _down_counts = _elapsed >= GUARD_S)
	_continue.pressed.connect(_on_continue_pressed)
	_paper.add_child(_continue)

	get_viewport().size_changed.connect(_fit)
	CoopSession.lost.connect(close)
	GameState.farm_loaded.connect(close)

	_refresh_prompt()
	_continue.grab_focus()


func _words(key: String, font_px: int, font: Font) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(str(_record.get(key, ""))), ScopeTheme.CARD_INK, font_px)
	label.add_theme_font_override(&"font", font)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_paper.add_child(label)
	return label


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
		_fit()


## Laid out by hand: containers know the height of wrapped words only a frame late, and the
## picture gets what the words leave over.
func _fit() -> void:
	if not is_inside_tree():
		return
	var extent: Vector2 = get_viewport().get_visible_rect().size
	var room: Vector2 = extent - (Vector2(EDGE_PX, EDGE_PX) + PAD) * 2.0
	# The whole card stays in view on a small screen, so its words grow and the picture gives way.
	var tall: float = PhoneZoom.key_height()
	var more: float = 1.5 if tall > 0.0 else 1.0
	_title.add_theme_font_size_override(&"font_size", roundi(TITLE_PX * more))
	_line.add_theme_font_size_override(&"font_size", roundi(LINE_PX * more))
	_continue.add_theme_font_size_override(&"font_size", roundi(KEY_PX * more))
	var key_size: Vector2 = _continue.get_combined_minimum_size().max(Vector2(KEY_SIZE.x, maxf(KEY_SIZE.y, tall)))
	var picture := Vector2(minf(MAX_PICTURE.x, room.x), 0.0)
	var title_h: float = 0.0
	var line_h: float = 0.0
	# A smaller picture makes narrower paper, which can wrap the words once more.
	for i: int in 4:
		title_h = _height_at(_title, picture.x)
		line_h = _height_at(_line, picture.x)
		var left: float = room.y - title_h - line_h - key_size.y - GAP_PX * 3.0
		var height: float = maxf(minf(picture.x * 9.0 / 16.0, left), 90.0)
		if is_equal_approx(height, picture.x * 9.0 / 16.0):
			break
		picture.x = floorf(height * 16.0 / 9.0)
	picture.y = picture.x * 9.0 / 16.0

	_frame.position = PAD
	_frame.size = picture
	_title.position = Vector2(PAD.x, PAD.y + picture.y + GAP_PX)
	_title.size = Vector2(picture.x, title_h)
	var line_w: float = _even_width(_line, picture.x, line_h)
	_line.size = Vector2(line_w, line_h)
	_line.position = Vector2(PAD.x + (picture.x - line_w) * 0.5, _title.position.y + title_h)
	_continue.size = key_size
	_continue.position = Vector2(PAD.x + (picture.x - key_size.x) * 0.5, _line.position.y + line_h + GAP_PX * 1.5)
	_paper.size = Vector2(picture.x + PAD.x * 2.0, _continue.position.y + key_size.y + PAD.y)
	_paper.position = ((extent - _paper.size) * 0.5).round()
	_pose_picture()


## The narrowest width that needs no more rows, so a wrapped line leaves no word alone below.
static func _even_width(label: Label, width: float, height: float) -> float:
	var narrow: float = width
	while narrow > width * 0.4 and _height_at(label, narrow - 20.0) <= height:
		narrow -= 20.0
	_height_at(label, narrow)  # or it keeps the rows of the last width tried
	return narrow


static func _height_at(label: Label, width: float) -> float:
	label.size = Vector2(width, 0.0)
	return label.get_minimum_size().y


func _pose_picture() -> void:
	var frame_size: Vector2 = _frame.size
	if _reduced:
		_picture.size = frame_size
		_picture.position = Vector2.ZERO
		return
	var extra: Vector2 = frame_size * DRIFT_FRAC
	_picture.size = frame_size + extra
	var t: float = clampf(_elapsed / DRIFT_S, 0.0, 1.0)
	_picture.position = -extra * t


func _process(delta: float) -> void:
	step(minf(delta, MAX_FRAME_S))


func step(delta: float) -> void:
	if _closing:
		return
	_elapsed += maxf(delta, 0.0)
	if is_inside_tree():
		if SceneSwitcher.swap_pending() or GameState.local_player_id in CoopBeds.in_bed:
			close()
			return
		if get_viewport().gui_get_focus_owner() != _continue:
			_continue.grab_focus()
		_refresh_prompt()
	_reduced = GameSettings.reduced_effects()
	_shade.modulate.a = 1.0 if _reduced else clampf(_elapsed / FADE_S, 0.0, 1.0)
	_pose_picture()


func _on_continue_pressed() -> void:
	if _elapsed < GUARD_S or not _down_counts:
		return
	closed_by_player = true
	close()


func _input(event: InputEvent) -> void:
	if _closing:
		return
	if Controls.panel_input(event):
		get_viewport().set_input_as_handled()
		if _elapsed >= GUARD_S and (event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel")):
			closed_by_player = true
			close()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


## Its node in QuestsUI.MODAL_GROUP.
func shade() -> Control:
	return _shade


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
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree() \
			and _focus_before.focus_mode != Control.FOCUS_NONE:
		_focus_before.grab_focus()
	elif is_instance_valid(_continue) and _continue.has_focus():
		_continue.release_focus()

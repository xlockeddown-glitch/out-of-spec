class_name TagOutRow
extends Button
## One instrument on the TAG OUT page: its round sticker, its name, its due-day sticker in the
## sticker's own color, a red tag on a string when it is out of use, and what a press does.
## The whole row is one key. Its `text` says it all in words too; what is seen is laid over it.
##
## It is drawn from TagOutUI.rows() alone: due days and tags, never whether an instrument has
## drifted. Sizes are [PLACEHOLDER].

## High enough for a fingertip at the zoom PhoneZoom gives this page.
const TALL: float = 74.0
const WORDS: int = 22
const SMALL: int = 19
const TAG_SIZE := Vector2(168, 52)
## A sticker with more to say than fits in this width breaks its line, and the row grows with it.
const STICKER_WIDEST: float = 300.0
## How far a tag hangs askew, and how far it swings when it is hung, in degrees.
const TAG_LEAN: float = -3.0
const TAG_SWING: float = 16.0
const TAG_SWING_S: float = 0.9
## What the sticker says, to its color and its ink.
const STICKERS: Dictionary[StringName, Array] = {
	&"good": [NotebookSticker.COLOURS[5], ScopeTheme.CARD_INK],
	&"today": [NotebookUI.NOTE, ScopeTheme.CARD_INK],
	&"late": [NotebookSticker.COLOURS[0], ScopeTheme.CARD_ALERT],
	&"away": [NotebookSticker.COLOURS[2], ScopeTheme.CARD_INK],
	&"plus": [NotebookSticker.COLOURS[1], CertaintyUI.GREEN_ON_PAPER],
}


## `asked` is the row that waits for its second press. `hung_for` is how many seconds ago its tag
## was hung, so a row that is made anew goes on with the swing where the last one was.
func _init(row: Dictionary, asked: bool, hung_for: float = INF) -> void:
	text = TagOutUI.confirm_text(row) if asked else TagOutUI.row_text(row)
	disabled = row["away"] and not row["tagged"]
	set_meta(&"row", row["id"])
	clip_text = true
	custom_minimum_size.y = TALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var face: Color = NotebookPaper.PAPER.lightened(0.6)
	if asked:
		face = NotebookUI.NOTE
	elif row["tagged"]:
		face = PaperTheme.PEACH.lightened(0.45)
	for state: StringName in PaperTheme.STATES:
		var fill: Color = face.lerp(NotebookUI.HIGHLIGHTER, 0.5) if state == &"hover" else face
		if state == &"disabled":
			fill = PaperPanel.off_fill()
		add_theme_stylebox_override(state, ScopeTheme.box(fill, ScopeTheme.CARD_ALERT if row["tagged"] else NotebookPaper.PAPER_EDGE, 2, 16, 6))
	# The words are drawn piece by piece over the key instead.
	for part: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color", &"font_disabled_color"]:
		add_theme_color_override(part, Color.TRANSPARENT)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override(&"separation", 14)
	add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 12
	line.offset_right = -12
	line.minimum_size_changed.connect(func() -> void: custom_minimum_size.y = maxf(TALL, line.get_combined_minimum_size().y + 12.0))
	var picture: PaperSticker = PaperSticker.of_instrument(row["id"], TALL - 14.0)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(picture)
	var name_label: Label = _words(text.get_slice("  CONFIRM", 0) if asked else str(row["name"]), ScopeTheme.CARD_INK, WORDS)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name_label)
	if row["tagged"]:
		line.add_child(HungTag.new(hung_for))
	if not asked:
		var look: Array = STICKERS[row["look"]]
		var sticker: Label = _chip(row["sticker"], look[0], look[1])
		if sticker.get_combined_minimum_size().x > STICKER_WIDEST:
			sticker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sticker.custom_minimum_size.x = STICKER_WIDEST
		line.add_child(sticker)
	if asked:
		line.add_child(_chip("CONFIRM", ScopeTheme.CARD_ALERT, Color.WHITE))
	elif row["tagged"]:
		line.add_child(_chip("TAKE THE TAG OFF", PaperTheme.HONEY, ScopeTheme.CARD_INK, true))
	elif not row["away"]:
		line.add_child(_chip("TAG OUT", PaperTheme.HONEY, ScopeTheme.CARD_INK, true))


static func _words(words: String, ink: Color, font_size: int) -> Label:
	var out: Label = ScopeTheme.label(words, ink, font_size)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.autowrap_mode = TextServer.AUTOWRAP_OFF
	out.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return out


## A sticker, or with `raised` the look of a key.
static func _chip(words: String, fill: Color, ink: Color, raised: bool = false) -> Label:
	var out: Label = _words(words, ink, SMALL)
	out.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var face: StyleBoxFlat = PaperTheme.tag_box(fill)
	face.set_content_margin_all(7)
	face.content_margin_left = 14
	face.content_margin_right = 14
	if raised:
		face.set_corner_radius_all(14)
		face.border_width_bottom = 5
	out.add_theme_stylebox_override(&"normal", face)
	return out


## The red DO NOT USE tag, hung on a string from the top of the row.
class HungTag extends Control:
	const ROOM: float = TAG_SIZE.x - 32.0
	var _hung_for: float

	func _init(hung_for: float) -> void:
		_hung_for = hung_for
		custom_minimum_size = TAG_SIZE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		pivot_offset = Vector2(14, TAG_SIZE.y / 2.0)
		rotation_degrees = TAG_LEAN

	func _ready() -> void:
		# A container puts a child's lean back to none when it lays it out.
		(get_parent() as Container).sort_children.connect(func() -> void:
			if rotation_degrees == 0.0:
				rotation_degrees = TAG_LEAN)
		if _hung_for < TAG_SWING_S and not GameSettings.reduced_effects():
			rotation_degrees = TAG_SWING
			var swing: Tween = create_tween()
			swing.tween_property(self, ^"rotation_degrees", TAG_LEAN, TAG_SWING_S).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			swing.custom_step(_hung_for)

	func _draw() -> void:
		var to: Vector2 = TAG_SIZE
		var body := PackedVector2Array([Vector2(16, 5), Vector2(to.x - 2, 5), Vector2(to.x - 2, to.y - 5), Vector2(16, to.y - 5), Vector2(2, to.y / 2.0 + 9), Vector2(2, to.y / 2.0 - 9)])
		draw_colored_polygon(Transform2D(0.0, Vector2(2, 4)) * body, Color(ScopeTheme.SHADOW, 0.18))
		draw_colored_polygon(body, ScopeTheme.CARD_ALERT)
		body.append(body[0])
		draw_polyline(body, ScopeTheme.CARD_ALERT.darkened(0.35), 2.0, true)
		draw_arc(Vector2(4, to.y / 2.0 - 12), 12.0, PI * 0.9, PI * 2.35, 16, NotebookSticker.INK, 2.0, true)
		draw_circle(Vector2(14, to.y / 2.0), 5.0, NotebookPaper.PAPER, true, -1.0, true)
		var font: Font = ScopeTheme.body_font()
		var wide: float = ROOM
		var size_now: int = letters()
		draw_string(font, Vector2(25, to.y / 2.0 + size_now * 0.36), TagOut.TAG, HORIZONTAL_ALIGNMENT_CENTER, wide, size_now, Color.WHITE)

	## The size of its words: what the tag has room for.
	static func letters() -> int:
		var out: int = SMALL
		while out > 12 and ScopeTheme.body_font().get_string_size(TagOut.TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, out).x > ROOM:
			out -= 1
		return out

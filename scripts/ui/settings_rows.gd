class_name SettingsRows
extends HBoxContainer
## The settings kept on this PC (GameSettings), in two short columns: the picture on the left,
## the rest on the right. The title menu and the pause menu both show these same rows. Every
## change is seen or heard at once. All words here are [PLACEHOLDER].

const FULL_TEXT: String = "Full screen"
const FULL_KEYS: String = " (Alt+Enter)"
const VSYNC_TEXT: String = "Vsync"
const VSYNC_OFF: String = " (up to %d frames a second)"
const SHARPNESS_TEXT: String = "Picture sharpness: %s"
const SHARPNESS_HINT: String = "Lower helps a slow PC, but blurs the signs in the world."
const REDUCED_TEXT: String = "Reduced effects"
const BROCHURE_TEXT: String = "Brochure Style: %s"
const BROCHURE_HELD: String = " (%s while effects are reduced)"
const BROCHURE_HINT: String = "Ink outlines and flat colors in places drawn like a comic."
const MUSIC_TEXT: String = "Music volume"
const VOLUME_TEXT: String = "Sound volume"
const TEXT_SIZE_TEXT: String = "Text size: %s"
## A name for each of GameSettings.TEXT_SIZES.
const TEXT_SIZE_NAMES: Array[String] = ["Normal", "Larger", "Largest"]
## Wide enough for the longest words of a switch, so nothing moves when one is pressed.
const COLUMN_WIDTH: float = 480.0
const FONT_TEXT: int = 18
## How far a column's card reaches past its rows, on paper.
const CARD_EDGE: int = 16

var full_screen: CheckButton
var vsync: CheckButton
var sharpness_label: Label
var sharpness_keys: Array[Button] = []
## Empty while no place in this build is drawn like a comic (ComicLook.PLACES_IN_BUILD).
var brochure_keys: Array[Button] = []
var brochure_label: Label
var music: HSlider
var music_label: Label
var volume: HSlider
var volume_label: Label
var text_size_label: Label
var text_size_keys: Array[Button] = []
var reduced_effects: CheckButton
## Plays once when the volume changes, so the player hears what they picked.
var sample: AudioStreamPlayer
var _dragging: bool = false
var _volume_unsaved: bool = false


static func open_phone(from: Node) -> void:
	if not PlaytestNotes.is_typing() and from.get_tree().get_first_node_in_group(&"phone_page") == null:
		from.add_child(preload("res://scripts/ui/phone_cards.gd").new())


func _init(brochure: bool = ComicLook.PLACES_IN_BUILD) -> void:
	add_theme_constant_override(&"separation", 28)
	var picture: VBoxContainer = _column()
	full_screen = _switch(picture, "FullScreenButton", GameSettings.set_full_screen)
	vsync = _switch(picture, "VsyncButton", GameSettings.set_vsync)
	sharpness_label = ScopeTheme.label("", ScopeTheme.INK, FONT_TEXT)
	sharpness_keys = _choice(picture, "Sharpness", sharpness_label, GameSettings.SHARPNESSES.map(_share), _on_sharpness)
	sharpness_label.get_parent().add_child(ScopeTheme.label(SHARPNESS_HINT, ScopeTheme.INK_MUTED, 16))
	if brochure:
		brochure_label = ScopeTheme.label("", ScopeTheme.INK, FONT_TEXT)
		brochure_keys = _choice(picture, "Brochure", brochure_label, ComicLook.NAMES, _on_brochure)
		brochure_label.get_parent().add_child(ScopeTheme.label(BROCHURE_HINT, ScopeTheme.INK_MUTED, 16))
	var rest: VBoxContainer = _column()
	_volume_row(rest)
	_music_row(rest)
	text_size_label = ScopeTheme.label("", ScopeTheme.INK, FONT_TEXT)
	text_size_keys = _choice(rest, "TextSize", text_size_label, TEXT_SIZE_NAMES, _on_text_size)
	reduced_effects = _switch(rest, "ReducedEffectsButton", GameSettings.set_reduced_effects)
	reduced_effects.toggled.connect(_name_brochure.unbind(1))
	var phone: Button = ScopeTheme.button("PHONE", FONT_TEXT)
	phone.name = "Phone"
	rest.add_child(phone)
	phone.pressed.connect(open_phone.bind(self))
	_side(reduced_effects, phone)
	_lead_focus()
	refresh()


## The same rows on the notebook's paper (PaperTheme): dark ink, and a pastel card under each column.
func paper() -> void:
	add_theme_constant_override(&"separation", CARD_EDGE * 2 + 16)
	for label: Label in find_children("*", "Label", true, false):
		var hint: bool = label.get_theme_color(&"font_color") == ScopeTheme.INK_MUTED
		label.add_theme_color_override(&"font_color", PaperTheme.MUTED if hint else PaperTheme.INK)
	for slider: HSlider in [volume, music]:
		var caption := slider.get_parent().get_child(0) as Label
		# Lambdas, because a second connection of the same method with other values is refused.
		slider.focus_entered.connect(func() -> void: caption.add_theme_color_override(&"font_color", ScopeTheme.CARD_ALERT))
		slider.focus_exited.connect(func() -> void: caption.add_theme_color_override(&"font_color", PaperTheme.INK))
	var fills: Array[Color] = [PaperTheme.BLUE.lightened(0.3), PaperTheme.LILAC.lightened(0.35)]
	for column: Node in get_children():
		if column is VBoxContainer:
			var card: StyleBoxFlat = PaperTheme.card_box(fills.pop_front())
			card.border_color = card.bg_color.darkened(0.14)
			(column as VBoxContainer).draw.connect(func() -> void:
				(column as VBoxContainer).draw_style_box(card, Rect2(Vector2.ZERO, (column as VBoxContainer).size).grow(CARD_EDGE)))


func _enter_tree() -> void:
	GameSettings.screen.switched.connect(refresh)


func _exit_tree() -> void:
	GameSettings.screen.switched.disconnect(refresh)
	keep()


## The arrow keys and the pad go down one column and across to the other. By where the rows
## are alone, down from a switch would jump to a text size.
func _lead_focus() -> void:
	_stack(full_screen, vsync)
	_stack(vsync, sharpness_keys[0])
	for key: Button in sharpness_keys:
		key.focus_neighbor_top = key.get_path_to(vsync)
		if not brochure_keys.is_empty():
			key.focus_neighbor_bottom = key.get_path_to(brochure_keys[0])
	for key: Button in brochure_keys:
		key.focus_neighbor_top = key.get_path_to(sharpness_keys[0])
	_stack(volume, music)
	_stack(music, text_size_keys[0])
	for key: Button in text_size_keys:
		key.focus_neighbor_top = key.get_path_to(music)
		key.focus_neighbor_bottom = key.get_path_to(reduced_effects)
	reduced_effects.focus_neighbor_top = reduced_effects.get_path_to(text_size_keys[0])
	full_screen.focus_neighbor_right = full_screen.get_path_to(volume)
	_side(vsync, text_size_keys[0])
	_side(sharpness_keys[-1], reduced_effects)
	if not brochure_keys.is_empty():
		_side(brochure_keys[-1], reduced_effects)


## The way out at the foot of both columns, to `below` and back.
func lead_down_to(below: Control) -> void:
	for last: Control in sharpness_keys if brochure_keys.is_empty() else brochure_keys:
		last.focus_neighbor_bottom = last.get_path_to(below)
	_stack(reduced_effects, below)


static func _stack(upper: Control, lower: Control) -> void:
	upper.focus_neighbor_bottom = upper.get_path_to(lower)
	lower.focus_neighbor_top = lower.get_path_to(upper)


static func _side(left: Control, right: Control) -> void:
	left.focus_neighbor_right = left.get_path_to(right)
	right.focus_neighbor_left = right.get_path_to(left)


## Everything as it is kept now.
func refresh() -> void:
	full_screen.set_pressed_no_signal(GameSettings.full_screen())
	vsync.set_pressed_no_signal(GameSettings.vsync())
	reduced_effects.set_pressed_no_signal(GameSettings.reduced_effects())
	_name_switches()
	var share: int = GameSettings.SHARPNESSES.find(GameSettings.sharpness())
	sharpness_label.text = SHARPNESS_TEXT % sharpness_keys[share].text
	_press_only(sharpness_keys, share)
	_name_brochure()
	var size_now: int = GameSettings.TEXT_SIZES.find(GameSettings.text_size())
	text_size_label.text = TEXT_SIZE_TEXT % TEXT_SIZE_NAMES[size_now]
	_press_only(text_size_keys, size_now)
	volume.set_value_no_signal(GameSettings.sound_volume() * 100.0)
	volume_label.text = _percent(volume.value)
	music.set_value_no_signal(GameSettings.music_volume() * 100.0)
	music_label.text = _percent(music.value)


## The volume is written once, when the menu closes or the game ends, not on every step of the slider.
func keep() -> void:
	_dragging = false
	if _volume_unsaved:
		_volume_unsaved = false
		GameSettings.save_sound_volume()


func _column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = COLUMN_WIDTH
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 10)
	add_child(column)
	return column


func _switch(parent: Node, node_name: String, on_toggled: Callable) -> CheckButton:
	var button := CheckButton.new()
	button.name = node_name
	button.add_theme_font_size_override(&"font_size", FONT_TEXT)
	button.toggled.connect(on_toggled)
	button.toggled.connect(_name_switches.unbind(1))
	parent.add_child(button)
	return button


## ON or OFF in words, as SHOW THE WAY has it: the switch's own dot is small and grey.
func _name_switches() -> void:
	full_screen.text = ScopeTheme.switch_text(FULL_TEXT, full_screen.button_pressed) + FULL_KEYS
	vsync.text = ScopeTheme.switch_text(VSYNC_TEXT, vsync.button_pressed) + ("" if vsync.button_pressed else VSYNC_OFF % GameSettings.FREE_FPS)
	reduced_effects.text = ScopeTheme.switch_text(REDUCED_TEXT, reduced_effects.button_pressed)


## A key for each name, side by side, and the one in use named in words over them (`says`).
func _choice(parent: Node, node_name: String, says: Label, names: Array, on_picked: Callable) -> Array[Button]:
	var rows := VBoxContainer.new()
	rows.name = node_name
	rows.add_theme_constant_override(&"separation", 4)
	parent.add_child(rows)
	rows.add_child(says)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	rows.add_child(row)
	var group := ButtonGroup.new()
	var keys: Array[Button] = []
	for i: int in names.size():
		var key: Button = ScopeTheme.button(names[i], FONT_TEXT)
		key.name = "Key%d" % i
		key.toggle_mode = true
		key.button_group = group
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.pressed.connect(on_picked.bind(i))
		row.add_child(key)
		keys.append(key)
	return keys


func _press_only(keys: Array[Button], which: int) -> void:
	for i: int in keys.size():
		keys[i].set_pressed_no_signal(i == which)


func _share(share: float) -> String:
	return "%d %%" % roundi(share * 100.0)


func _on_sharpness(which: int) -> void:
	GameSettings.set_sharpness(GameSettings.SHARPNESSES[which])
	refresh()


## What the player picked, and what is drawn when reduced effects hold it back.
func _name_brochure() -> void:
	if brochure_keys.is_empty():
		return
	var picked: int = GameSettings.comic_look()
	var drawn: int = ComicLook.level()
	brochure_label.text = BROCHURE_TEXT % ComicLook.NAMES[picked]
	if drawn != picked:
		brochure_label.text += BROCHURE_HELD % ComicLook.NAMES[drawn]
	_press_only(brochure_keys, picked)


func _on_brochure(which: int) -> void:
	GameSettings.set_comic_look(which)
	_name_brochure()


func _on_text_size(which: int) -> void:
	GameSettings.set_text_size(GameSettings.TEXT_SIZES[which])
	refresh()


func _volume_row(parent: Node) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	var name_label: Label = ScopeTheme.label(VOLUME_TEXT, ScopeTheme.INK, FONT_TEXT)
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(name_label)
	volume = HSlider.new()
	volume.name = "SoundVolume"
	volume.max_value = 100.0
	volume.step = 5.0
	volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The bare slider barely changes when picked, so its name lights up for keys and pad.
	volume.focus_entered.connect(name_label.add_theme_color_override.bind(&"font_color", ScopeTheme.TEAL))
	volume.focus_exited.connect(name_label.add_theme_color_override.bind(&"font_color", ScopeTheme.INK))
	row.add_child(volume)
	volume_label = ScopeTheme.label("", ScopeTheme.INK, FONT_TEXT)
	volume_label.custom_minimum_size.x = 56.0
	volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(volume_label)
	sample = AudioStreamPlayer.new()
	sample.stream = DoorGreaseUI.SOUNDS["hold"]
	sample.volume_db = DoorGreaseUI.SOUND_DB
	add_child(sample)
	volume.value_changed.connect(_on_volume)
	volume.drag_started.connect(func() -> void: _dragging = true)
	volume.drag_ended.connect(_on_volume_drag_ended)


func _music_row(parent: Node) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	var caption: Label = ScopeTheme.label(MUSIC_TEXT, ScopeTheme.INK, FONT_TEXT)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(caption)
	music = HSlider.new()
	music.name = "MusicVolume"
	music.step = 5.0
	music.max_value = 100.0
	music.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	music.focus_entered.connect(caption.add_theme_color_override.bind(&"font_color", ScopeTheme.TEAL))
	music.focus_exited.connect(caption.add_theme_color_override.bind(&"font_color", ScopeTheme.INK))
	row.add_child(music)
	music_label = ScopeTheme.label("", ScopeTheme.INK, FONT_TEXT)
	music_label.custom_minimum_size.x = 56.0
	music_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(music_label)
	music.value_changed.connect(func(value: float) -> void:
		music_label.text = _percent(value)
		GameSettings.set_music_volume(value / 100.0)
		_volume_unsaved = true)


func _percent(value: float) -> String:
	return "Off" if value <= 0.0 else "%d %%" % roundi(value)


func _on_volume(value: float) -> void:
	volume_label.text = _percent(value)
	GameSettings.set_sound_volume(value / 100.0)
	_volume_unsaved = true
	if not _dragging:
		sample.play()


func _on_volume_drag_ended(changed: bool) -> void:
	_dragging = false
	if changed:
		sample.play()

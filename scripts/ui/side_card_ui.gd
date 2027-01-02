class_name SideCardUI
extends CanvasLayer
## describe(row) returns {title, lines, readings: [{name, value, unit}]}.
## Add unit for a number or choices: {argument: caption} and action (default side_choose).
## Add cost: true when a wrong answer on this page takes an hour, so the title says so.
## extra: {caption: Callable(page)} for buttons that send nothing. picture: a texture path.

## The sticker beside the title: what the card is about, and its color in NotebookSticker.COLOURS.
const STICKERS: Dictionary[String, Array] = {
	"twelve_hundred_tall": [&"map", 2], "the_goat_ate_the_small_print": [&"paper", 1], "nine_out_of_ten": [&"cup", 5],
	"the_hill_breathes": [&"leaf", 1], "geralds_thirty": [&"leaf", 1], "eight_months_late": [&"letter", 0],
	"seven_watches": [&"clock", 3], "a_small_cloud": [&"drop", 2], "the_tray_that_stood_still": [&"wheel", 3],
	"soup_for_a_spider": [&"spider", 4], "the_well_that_wandered": [&"map", 5], "the_honest_dipstick": [&"fuel", 3],
	"colder_said_the_robot": [&"thermometer", 2], "nana_says_its_in_tune": [&"bell", 3], "soup_for_two": [&"pot", 0],
	"penhallow_double_nine": [&"clock", 0], "penhallow_window_jam": [&"pot", 1], "upshaw_stool_mark": [&"dial", 3],
	"the_wrong_green_stone": [&"lens", 1], "pims_big_tunnel": [&"map", 3], "the_frostline_clock": [&"clock", 2],
	"a_hands_width": [&"hand", 0], "thousand_year_glow": [&"lamp", 5], "weighing_asterisk": [&"balance", 4],
	"gerald_underground": [&"person", 1], "sorry_bolt": [&"wrench", 2], "which_winter": [&"log", 2],
	"warm_for_six_hours": [&"thermometer", 0], "how_thick_is_the_ice": [&"echo", 5], "twenty_bricks": [&"block", 0],
	"dados_picture_wall": [&"frame", 4], "six_minutes_for_the_mail": [&"letter", 2], "wendells_ruler": [&"block", 3],
	"bird_in_the_wall": [&"dial", 1], "mind_the_net": [&"star", 4], "ten_swings": [&"star", 2], "stand_up": [&"star", 0],
	"gus_learns_to_wait": [&"clock", 4], "fifteen_swings": [&"star", 5], "thank_you_bed_114": [&"bell", 2],
	"opening_night": [&"star", 3], "how_many_beetles": [&"paw", 1], "nearest_the_peg": [&"weight", 3],
	"posy_waved_at_a_cloud": [&"lens", 2], "room_for_everyone": [&"heart", 4], "the_flapping_umbrellas": [&"drop", 0],
	"four_times_the_boot_washer": [&"drop", 5], "how_fast_is_the_river": [&"drop", 2], "eleven_hooks": [&"tag", 3],
	"one_button_for_everything": [&"panel", 1], "a_lamp_for_one_pea": [&"lamp", 3],
	"nana_was_not_speeding": [&"truck", 0], "the_tank_that_wasnt_leaking": [&"drop", 2], "the_soup_is_never_hot": [&"pot", 3],
	"green_hats": [&"lamp", 1],
	"who_pulls_harder": [&"weight", 0], "nobody_slides": [&"star", 1], "how_far_the_snail_went": [&"paw", 3],
	"catch_the_stick": [&"clock", 5],
	"sunshine_for_lunch": [&"lamp", 4], "tea_trolley_falls_over": [&"cup", 0], "dancing_teacups": [&"cup", 2],
	"who_was_here_last_night": [&"wheel", 5],
}
## The keys of a card that are not its main one, in turn.
const KEY_FACES: Array[Color] = [PaperTheme.BLUE, PaperTheme.PEACH, PaperTheme.LILAC, PaperTheme.MINT, PaperTheme.HONEY]
const LIVE_KEYS: Array[String] = [
	SunshineQuest.ID, TrolleyQuest.ID, TeacupsQuest.ID, NightVisitorQuest.ID,
	PenhallowDoubleNine.ID, PenhallowWindowJam.ID, UpshawStoolMark.ID, RiverSpeedQuest.ID, SpeedingQuest.ID,
]

var _paper: Dictionary = {}
var quest: String
var describe: Callable
var _shell: FieldPanel
var _scroll := ScrollContainer.new()
var _lines: VBoxContainer
var _actions: VBoxContainer
var _stops: Array[Control] = []
var _close: Button
var _again: Button
var _aside := false  # _again leaves this quest, so focus waits on Close instead
var _number: LineEdit
var _busy: bool = false
var _hold_until: int = 0
## Why the last answer was wrong, on the pages that show that at the top.
var _reason: String = ""
var _shown: Array = []
var _notice: String = ""  # The card's own note, so a stale one can be dropped.
var _said: Array = []  # The lines this page shows, as printed.
var _pushed: Dictionary[int, int] = {}
var _blocked: bool
var _before: Control
var _wide: bool
var _day: int
var _drawn: Control  # What Nettie's quests draw beside the words. It may have keys of its own.
var _live_keys: bool
var _main_key: Button
var _pressed_key: Button

## Only a guessed angle steps. The two observations never move.
class Pictures extends Control:
	var views: Array
	var second: bool = false
	var elapsed: float = 0.0

	func _ready() -> void:
		custom_minimum_size.y = 108
		GameSettings.bus().reduced_effects_changed.connect(_reduce)
		_reduce(GameSettings.reduced_effects())

	func _reduce(on: bool) -> void:
		second = false
		elapsed = 0.0
		set_process(not on and views.back().has("next"))
		queue_redraw()

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= 0.6:
			elapsed = 0.0
			second = not second
			queue_redraw()

	func angles(view: Dictionary) -> Array[float]:
		var turns: Array[float] = [view.turn]
		if view.has("next"):
			if GameSettings.reduced_effects():
				turns.append(view.next)
			elif second:
				turns[0] = view.next
		return turns

	func _draw() -> void:
		var width: float = size.x / views.size()
		for i: int in views.size():
			var turns: Array[float] = angles(views[i])
			var spacing: float = width / turns.size()
			var radius: float = minf(36.0, spacing * 0.44)
			for j: int in turns.size():
				var center := Vector2(width * i + spacing * (j + 0.5), 39)
				draw_circle(center, radius, PaperTheme.RUST_INK, true, -1, true)
				draw_circle(center, radius - 3, Color.WHITE, true, -1, true)
				for spoke: int in TrayQuest.SPOKES:
					var angle: float = TAU * (turns[j] + float(spoke) / TrayQuest.SPOKES)
					draw_line(center, center + Vector2.from_angle(angle) * (radius - 5), MaybeYardProps.TEAL, 5, true)
				draw_circle(center, 6, PaperTheme.RUST_INK, true, -1, true)
			draw_string(get_theme_default_font(), Vector2(i * width, 101), views[i].caption, HORIZONTAL_ALIGNMENT_CENTER, width, 20, PaperTheme.INK)

## The picture follows the same reading as the buttons.
class LotGauge extends Control:
	var lean := 0.0
	var motion: Tween
	var reading: Dictionary = {}

	func _ready() -> void:
		custom_minimum_size.y = 88
		GameSettings.bus().reduced_effects_changed.connect(_reduce)

	func _reduce(on: bool) -> void:
		if on and motion:
			motion.kill()
			_set_lean(reading.get("lean", 0))

	func _set_lean(amount: float) -> void:
		lean = amount
		queue_redraw()

	func show_reading(next: Dictionary) -> void:
		if next == reading: return
		reading = next
		if motion: motion.kill()
		if lean > 0 and next.get("lean") == 0 and not GameSettings.reduced_effects():
			motion = create_tween()
			motion.tween_method(_set_lean, lean, 0.0, 0.4).set_trans(Tween.TRANS_SINE)
		else:
			_set_lean(next.get("lean", 0))

	func _draw() -> void:
		var mid := size * 0.5
		if reading.has("target"):
			# One tick per lumen. Brackets mark the full allowed range.
			var half: int = reading.band * 14
			draw_line(mid - Vector2(140, 0), mid + Vector2(140, 0), PaperTheme.INK, 3)
			draw_rect(Rect2(mid - Vector2(half, 14), Vector2(half * 2, 28)), PaperTheme.TEAL_INK, false, 3)
			for i: int in range(-10, 11):
				var tick := mid + Vector2(i * 14, 0)
				draw_line(tick, tick + Vector2.UP * (26 if i == 0 else 7), PaperTheme.INK, 3)
			draw_string(get_theme_default_font(), mid + Vector2(-60, 39), "%d lm" % reading.target, HORIZONTAL_ALIGNMENT_CENTER, 120, 18, PaperTheme.INK)
			return
		draw_line(mid + Vector2(-98, 38), mid + Vector2(98, 38), PaperTheme.MUTED, 2)
		draw_set_transform(mid, -lean * 0.016)
		for x: int in [-52, 52]:
			draw_line(Vector2(x, 38), Vector2(x, -16), PaperTheme.RUST_INK, 9)
		draw_rect(Rect2(-70, -24, 140, 24), PaperTheme.HONEY.darkened(0.2))
		draw_rect(Rect2(-54, -21, 108, 18), Color.WHITE)
		for x: int in [-11, 11]:
			draw_line(Vector2(x, -21), Vector2(x, -3), PaperTheme.INK, 2)
		draw_circle(Vector2(lean * 3.5, -12), 7, PaperTheme.TEAL_INK)

var _gauge: LotGauge
var _pictures: Pictures
var _picture: TextureRect

func _loaded() -> void:
	if Structures.Lots.ROWS.has(quest) and not FarmCommands.guest:
		queue_free()
		return
	if not FarmCommands.guest:
		_shell.note.text = ""
		if is_instance_valid(_number):
			_number.clear()

## The host sends the farm before answering the finder's request.
static func open_list(parent: Node) -> void:
	if GameState.shopping_lists.is_empty() or QuestsUI.other_panel_open(parent.get_tree()):
		return
	var record: Dictionary = DataManager.get_record(&"shopping_lists", GameState.shopping_lists.back(), "lists")
	if record.is_empty():
		return
	var page := SideCardUI.new()
	page._paper = record.duplicate()
	page._paper.note = "List %d of %d" % [GameState.shopping_lists.size(), Forage.LIST_COUNT]
	parent.add_child(page)


## What somebody just said, on a card with their name on it.
static func open_words(parent: Node, who: String, words: String) -> void:
	if words == "" or QuestsUI.other_panel_open(parent.get_tree()):
		return
	var colon: int = words.find(": ")
	# The card is already headed with the name, so one speaker is not named twice.
	if colon > 0 and not "\n" in words and not " and " in who and who.to_upper().contains(words.left(colon)):
		words = words.substr(colon + 2)
	var page := SideCardUI.new()
	page._paper = {"title": who, "text": words}
	parent.add_child(page)


static func open_for(parent: Node, id: String, make_card: Callable) -> void:
	if QuestsUI.other_panel_open(parent.get_tree()):
		return
	var page := SideCardUI.new()
	page.quest = id
	page.describe = make_card
	parent.add_child(page)

func _ready() -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		for direction: int in [-1, 1]:
			if Pads.leaning(axis, direction, DialUI.STICK_REST):
				_pushed[axis] = direction
	# Only a notice needs the clock. A found shopping list has no quest to look up again.
	set_process(false)
	layer = 90
	_before = get_viewport().gui_get_focus_owner()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	_live_keys = quest in LIVE_KEYS
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	host.add_to_group(QuestsUI.MODAL_GROUP)
	if Structures.Lots.ROWS.has(quest):
		host.set_meta(PhoneZoom.BESIDE_PHONE, true)
	if not _paper.is_empty():
		_shell = _paper_shell(host, _paper.title, 620.0, 56.0)
		_shell.title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_shell.note.text = _paper.get("note", "")
		_shell.body.add_child(_scroll)
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.custom_minimum_size.y = 172.0
		var paper := PanelContainer.new()
		paper.add_theme_stylebox_override(&"panel", PaperTheme.pastel_box(_shell.sticker.color()))
		paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_scroll.add_child(paper)
		paper.add_child(ScopeTheme.label(_paper.text, PaperTheme.INK, 24))
		_close = _shell.close_key("Close", queue_free)
		_close.custom_minimum_size.y = 50.0
		_stops.append(_close)
		_close.grab_focus()
		_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
		if not FarmCommands.guest:  # A guest gets the farm again after every change.
			GameState.farm_loaded.connect(queue_free)
		get_viewport().size_changed.connect(_fit)
		GameSettings.bus().phone_changed.connect(_fit)
		_fit()
		return
	_shell = _paper_shell(host, "", 960.0, 46.0)
	_shell.title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shell.body.add_child(_scroll)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_wide = quest in [FlagRopeQuest.ID, SorryBoltQuest.ID, GeraldQuest.ID, WhichWinterQuest.ID, WarmerQuest.ID, IceEchoQuest.ID, PeaLampQuest.ID, SpeedingQuest.ID, TankQuest.ID, SilverBowlQuest.ID, MailDropQuest.ID, RulerQuest.ID, BirdWallQuest.ID, MindTheNetQuest.ID, TenSwingsQuest.ID, BrickRowQuest.ID, PictureWallQuest.ID, StandUpQuest.ID, GusWaitsQuest.ID, FifteenSwingsQuest.ID, Bed114Quest.ID, OpeningNightQuest.ID, BeanbagQuest.ID, CloudQuest.ID, BlanketQuest.ID, WeighGoatQuest.ID, RiverSpeedQuest.ID] or TryoutCorner.PICTURES.has(quest)
	var room := FieldPanel.ring_room(_scroll)
	var column: Container = FieldPanel.side_by_side(room) if _wide else FieldPanel.stack(room, 14)
	if quest == TankQuest.ID:
		column.add_child(preload("res://scripts/ui/tank_section.gd").new())
	elif quest == Bed114Quest.ID:
		column.add_child(preload("res://scripts/ui/drop_section.gd").new())
	elif quest == BeanbagQuest.ID:
		column.add_child(preload("res://scripts/ui/beanbag_section.gd").new())
	elif quest == CloudQuest.ID:
		column.add_child(preload("res://scripts/ui/cloud_section.gd").new())
	elif quest == BlanketQuest.ID:
		column.add_child(preload("res://scripts/ui/blanket_section.gd").new())
	elif quest == RiverSpeedQuest.ID:
		column.add_child(preload("res://scripts/ui/river_section.gd").new())
	if TryoutCorner.PICTURES.has(quest):
		_drawn = load(TryoutCorner.PICTURES[quest]).new()
		if &"page" in _drawn:
			_drawn.page = self
		column.add_child(_drawn)
	if _wide:
		for section: Node in column.get_children():
			ground(section as Control, _shell.sticker.color())
	_lines = FieldPanel.stack(column, 4 if _wide else 8)
	_actions = FieldPanel.stack(column, 8)
	_close = _shell.close_key(SideCase.words("close"), queue_free)
	if _live_keys:
		dress_key(_close)
	if _wide:
		room.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	get_viewport().size_changed.connect(_fit)
	GameSettings.bus().phone_changed.connect(_fit)
	GameState.side_changed.connect(_refresh)
	# Some pages have something new every day. A guest gets no day_started.
	_day = GameClock.get_day_index()
	GameClock.day_started.connect(_new_day.unbind(1))
	GameClock.guest_time_shown.connect(_new_day)
	# A neighbor's lot can clear while the card is open.
	for change: Signal in [GameState.structures_changed, GameState.terrain_changed, GameState.stone_changed]:
		change.connect(_refresh)
	# A friend's edit keeps the draft. Loading a book always starts a fresh entry.
	GameState.farm_loaded.connect(_loaded)
	_fit()
	_refresh()

## Room kept clear between the card and the phone's edge.
const PHONE_GAP: float = 28.0
## The least room in which the wide card can show its words and keys side by side.
const WIDE_ROOM: float = 800.0

## The phone drawn beside this card, or null when there is none. On the farm the world is
## a SubViewport and the phone sits in the HUD above it, so look from the viewport up
## to the nearest parent that holds a phone. A scene without one (or a split-screen
## half that has none) keeps the whole width.
func _phone() -> FieldPhoneHUD:
	if GameSettings.put_away():
		return null
	var node: Node = get_viewport()
	while node != null:
		for found: Node in node.find_children("*", "FieldPhoneHUD", true, false):
			var hud: FieldPhoneHUD = found as FieldPhoneHUD
			if hud != null and hud.is_visible_in_tree() and not hud.put_away:
				return hud
		node = node.get_parent()
	return null

func _phone_right() -> float:
	var hud: FieldPhoneHUD = _phone()
	return hud.anchor_left if hud != null else 1.0

func _fit() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var center: Control = _shell.panel.get_parent()
	if _wide:
		# Canvas units normally shrink with the whole HUD. Keep a key at least 48 screen pixels tall.
		var host: Control = center.get_parent()
		var zoom := maxf(minf(1, size.y / 600), 0.8 / get_viewport().get_screen_transform().get_scale().y)
		host.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
		host.set_meta(PhoneZoom.OWN_LETTERS, true)
		host.set_anchors_preset(Control.PRESET_TOP_LEFT)
		host.scale = Vector2.ONE * zoom
		host.size = size / zoom
		# Beside the phone when both columns fit there. A smaller screen needs its whole width, so the
		# card then lies over the phone until it is closed.
		var beside: float = _phone_right()
		if host.size.x * beside < (1040.0 if quest in [WhichWinterQuest.ID, SpeedingQuest.ID, TankQuest.ID, Bed114Quest.ID, BeanbagQuest.ID, CloudQuest.ID, BlanketQuest.ID, RiverSpeedQuest.ID] or TryoutCorner.PICTURES.has(quest) else WIDE_ROOM):
			beside = 1.0
		center.anchor_right = beside
		_shell.panel.custom_minimum_size.x = minf(1260, host.size.x * beside - (PHONE_GAP + 16.0 if beside < 1.0 else 32.0))
		_scroll.custom_minimum_size.y = minf(310, host.size.y - 220)
		_fit_title()
		# On a short screen the keys start at the top, so long words beside them never push them out of view.
		_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER if _scroll.custom_minimum_size.y >= 310 else Control.SIZE_SHRINK_BEGIN
		return
	var right: float = _phone_right()
	center.anchor_right = right
	# The card sits beside the phone, so it has the width that is left, not the whole screen.
	var room: float = size.x * right - (PHONE_GAP + 16.0 if right < 1.0 else 32.0)
	if not _paper.is_empty():
		_shell.panel.custom_minimum_size.x = minf(620.0, room)
		_scroll.custom_minimum_size.y = clampf(size.y - 320.0, 120.0, 172.0)
		return
	_shell.panel.custom_minimum_size.x = minf(1040.0, room)
	_scroll.custom_minimum_size.y = minf(540.0, size.y - 320.0)

func _exit_tree() -> void:
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_inside_tree() and _before.is_visible_in_tree():
		_before.grab_focus()

func _button(parent: Control, text: String, press: Callable) -> void:
	var button: Button = ScopeTheme.button(PlayerText.glue(text), 22)
	button.custom_minimum_size = Vector2(58, 50)
	parent.add_child(button)  # first, so that the key knows its margins
	if _live_keys:
		dress_key(button)
		button.pressed.connect(_press_key.bind(button, press))
	else:
		button.pressed.connect(press)
	_stops.append(button)


func dress_key(button: Button) -> void:
	button.add_theme_stylebox_override(&"focus", PaperTheme.ring())
	_face_key(button, false)
	ScopeTheme.animate_key(button)


## The next key is as warm as honey. The others have a light tint of the page's own sticker.
func _face_key(button: Button, main: bool) -> void:
	var face: StyleBox = button.get_theme_stylebox(&"normal")
	PaperTheme.tint(button, PaperTheme.HONEY.lerp(PaperTheme.PEACH, 0.35) if main else _shell.sticker.color().lerp(Color.WHITE, 0.3),
		face.get_margin(SIDE_LEFT), face.get_margin(SIDE_RIGHT))


## Extra keys can send an answer through a page's own callback.
func _press_key(key: Button, press: Callable) -> void:
	_pressed_key = key
	press.call()
	_pressed_key = null

## A notice about a parked rover or the end of an hour has no signal of its own. A card with a notice, even an
## empty one, is looked at again twice a second.
var _look: float = 0.0

func _process(delta: float) -> void:
	_look += delta
	if _look < 0.5: return
	_look = 0.0
	_refresh()

func _new_day() -> void:
	if _day != GameClock.get_day_index():
		_day = GameClock.get_day_index()
		_refresh()

## The cream sheet with the card's own sticker, `width` of it, beside the title.
func _paper_shell(host: Control, words: String, width: float, sticker: float) -> FieldPanel:
	var look: Array = STICKERS.get(quest, [&"house" if Structures.Lots.ROWS.has(quest) else &"paper", absi(quest.hash()) % NotebookSticker.COLOURS.size()])
	var made: FieldPanel = FieldPanel.build(host, words, width, true, look[0], NotebookSticker.COLOURS[look[1]])
	if quest == GeraldQuest.ID:
		made.sticker.letter("G")
	if _paper.has("title") and not _paper.has("note"):  # Somebody speaks: the first letter of the name.
		made.sticker.show_as(&"person", NotebookSticker.COLOURS[posmod(words.hash(), NotebookSticker.COLOURS.size())])
		made.sticker.letter(words)
	made.sticker.custom_minimum_size = Vector2.ONE * sticker
	made.sticker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.sticker.greet()
	return made

## A pastel sheet behind a drawing. It is no child that a card counts, and it takes no room of its own.
static func ground(on: Control, color: Color) -> void:
	if on == null or on is Container:
		return
	var sheet := Panel.new()
	sheet.show_behind_parent = true
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_theme_stylebox_override(&"panel", PaperTheme.pastel_box(color))
	on.add_child(sheet, false, Node.INTERNAL_MODE_FRONT)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -6)
	sheet.offset_right = 1  # A gap to the tag beside it.

## The title of a wide card keeps to one line: a second one would push the card off a phone.
func _fit_title() -> void:
	var font: Font = _shell.title.get_theme_font(&"font")
	var room: float = _shell.panel.custom_minimum_size.x - 150.0  # Its edges, the sticker and the gap.
	var size: int = 36
	while size > 22 and font.get_string_size(_shell.title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
		size -= 1
	_shell.title.add_theme_font_size_override(&"font_size", size)

## A reading stands on a colored tag, and a reason on a honey one.
func _paint_lines(first_reading: int, why: String) -> void:
	for i: int in _lines.get_child_count():
		var label := _lines.get_child(i) as Label
		var face: Color = Color.TRANSPARENT
		# On Gerald's page the green sticker matches the primary key. Leave the notes on paper.
		if quest != PeasQuest.ID and first_reading <= 2 and _lines.get_child_count() == first_reading and why == "":
			face = _shell.sticker.color()  # Only a few words: they stand on a sheet of the card's own color.
		elif i >= first_reading:
			face = KEY_FACES[(i - first_reading) % KEY_FACES.size()]
		elif why != "" and label.text == why:
			face = PaperTheme.HONEY
		if face == Color.TRANSPARENT:
			label.remove_theme_stylebox_override(&"normal")
		else:
			# A bar down its left and no edge round it: with an edge it looked like a key.
			var tag: StyleBoxFlat = PaperTheme.tag_box(face.lerp(Color.WHITE, 0.35))
			tag.set_border_width_all(0)
			tag.border_width_left = 6
			tag.border_color = face.darkened(0.3)
			tag.set_corner_radius_all(4)
			if _wide:  # Here every line has to stay in view on a phone, so the tag takes no room from the words.
				tag.set_content_margin_all(0)
				tag.set_expand_margin_all(1)
				tag.expand_margin_left = 12
				tag.expand_margin_right = 6
			label.add_theme_stylebox_override(&"normal", tag)

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[quest]
	var card: Dictionary = describe.call(row.duplicate())
	if quest == FlagRopeQuest.ID and card.has("extra"):  # Nana's longer introduction at the ship.
		_lines.size_flags_stretch_ratio = 1.2
	_shell.title.text = SideCase.titled(card.title, card)
	if _wide:
		_fit_title()
	var lines: Array = []
	for line: String in card.get("lines", []):
		lines.append(PlayerText.glue(_spoken(line, card)))
	for reading: Dictionary in card.get("readings", []):
		lines.append(PlayerText.glue(SideCase.words("reading").format(reading)))
	_said = lines
	FieldPanel.set_lines(_lines, lines, PlayerText.glue(card.get("explanation", "")), 18 if _wide else 22)
	_paint_lines(lines.size() - card.get("readings", []).size(), PlayerText.glue(card.get("explanation", "")))
	if card.has("gauge"):
		if not _gauge:
			_gauge = LotGauge.new()
			_lines.get_parent().add_child(_gauge)
			_lines.get_parent().move_child(_gauge, _actions.get_index())
		_gauge.show_reading(card.gauge)
	elif _gauge:
		_gauge.free()
		_gauge = null
	# A new reason stands at the top of Nettie's pages, so go up to it.
	var reason: String = card.get("explanation", "") if TryoutCorner.PICTURES.has(quest) else ""
	var go_up: bool = reason not in ["", _reason]
	_reason = reason
	if go_up:
		_scroll.set_deferred("scroll_vertical", 0)
	var choices: Dictionary = card.get("choices", {})
	if card.get("core", false):
		if _shown.is_empty():
			var section := preload("res://scripts/ui/winter_section.gd").new()
			_lines.get_parent().add_child(section)
			_lines.get_parent().move_child(section, 0)
		_actions.visible = not choices.is_empty()
	var action: StringName = card.get("action", &"side_choose")
	var again: String = card.get("again", "")
	var shown: Array = [row.stage, action, choices, card.get("unit"), again]
	var extra: Dictionary = card.get("extra", {})
	var bench: Dictionary = card.get("bench", {})
	shown.append_array([extra.keys(), card.get("picture", ""), bench.get("id", "")])
	_show_picture(card.get("picture", ""))
	if card.has("pictures"):
		shown.append(card.pictures)
		if shown != _shown:
			if _pictures != null:
				_pictures.free()
				_pictures = null
			if not card.pictures.is_empty():
				_pictures = Pictures.new()
				_pictures.views = card.pictures
				_lines.get_parent().add_child(_pictures)
				_lines.get_parent().move_child(_pictures, _actions.get_index())
			# New evidence leaves the draft and focus alone.
			if shown.slice(0, -1) == _shown.slice(0, -1):
				_shown = shown.duplicate(true)
				return
	elif again != "" and not card.has("unit"):
		shown.append(row)
	var notice: String = card.get("notice", "")
	if shown == _shown:
		# Keep the player's number while friends take readings.
		if notice != _notice:
			if _shell.note.text in ["", _notice]: _shell.note.text = notice
			_notice = notice
			set_process(card.has("notice"))
		return
	# News on the same page leaves the focus and the scroll where the player put them.
	var same_page: bool = not _shown.is_empty() and _shown[0] == row.stage
	var held: Control = get_viewport().gui_get_focus_owner() if same_page else null
	var held_text: String = (held as Button).text if held is Button else ""
	var held_scroll: int = 0 if go_up else _scroll.scroll_vertical
	if not _shown.is_empty():
		# A friend can advance the card while our last hint is still visible.
		if _shown[0] != row.stage:
			_shell.note.text = ""
		_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
	_shown = shown.duplicate(true)
	if _drawn != null:
		_drawn.queue_redraw()
	_stops = [_close]
	if _drawn != null and _drawn.has_method(&"stops"):
		_stops.append_array(_drawn.stops())
	if again != "" or _again != null:
		_shell.note.text = ""
		_number = null
		if _again == null:
			var press: Callable = func() -> void: _scroll.scroll_vertical = 0
			if card.has("again_action"):
				_aside = true
				var alternate: Callable = card.again_action
				press = func() -> void:
					if not _busy and Time.get_ticks_msec() >= _hold_until:
						alternate.call(self)
			_again = _shell.key(again, press)
			if _live_keys:
				dress_key(_again)
			_shell.footer.move_child(_again, _close.get_index())
		_again.visible = again != ""
		if _again.visible:
			_again.text = again
			_stops.append(_again)
			if not same_page: _scroll.scroll_vertical = 0
	if _shell.note.text == _notice: _shell.note.text = ""
	_notice = notice
	set_process(card.has("notice"))
	if card.has("notice"):
		_shell.note.text = card.notice
	_wait_on().grab_focus()
	_main_key = null
	var next_keys: Array[Button] = []
	for child: Node in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	if not bench.is_empty():
		var work: HandWork = HandWork.add_to(self, _actions, bench)
		_main_key = work.key
	elif has_meta(HandWork.NEXT):
		remove_meta(HandWork.NEXT)  # Only a job that follows at once takes the focus.
	if card.has("unit"):
		var entry := FieldPanel.side_by_side(_actions)
		_number = LineEdit.new()
		_number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		entry.add_child(_number)
		_stops.append(_number)
		var unit := ScopeTheme.label(PlayerText.glue(card.unit), PaperTheme.TEAL_INK, 24)
		unit.autowrap_mode = TextServer.AUTOWRAP_OFF  # A label that wraps asks for no width in a row.
		entry.add_child(unit)
		var pad: Container = GridContainer.new() if _wide else HFlowContainer.new()
		_actions.add_child(pad)
		if _wide:
			# Two rows of six leave the whole keypad in view on a phone.
			pad.columns = 6
			_number.custom_minimum_size = Vector2(112, 62)
			pad.add_theme_constant_override(&"h_separation", 6)
		for digit: String in "1234567890.-":
			_button(pad, digit, func() -> void: _number.text += digit)
		_button(entry if _wide else pad, SideCase.words("clear"), _number.clear)
		_button(entry if _wide else _actions, SideCase.words("answer"), _answer)
		FieldPanel.set_primary(_stops.back() as Button)
		_main_key = _stops.back() as Button
	elif action in [&"side_step", &"side_read", &"side_answer", &"side_choose"]:
		var side_by_side: Control = _actions
		if not bench.is_empty() or card.has("columns"):  # The picture takes the room of two rows of buttons. Four short ones stand under what they name.
			side_by_side = GridContainer.new()
			side_by_side.columns = card.get("columns", 4 if choices.size() == 4 else 2)
			side_by_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_actions.add_child(side_by_side)
		for arg: Variant in choices:
			if arg is String and arg == "later" and Structures.Lots.ROWS.has(quest):
				_button(_actions, choices[arg], queue_free)
				_stops.back().grab_focus()
			else:
				_button(side_by_side, choices[arg], _send.bind(action, arg))
				if choices.size() == 1:
					FieldPanel.set_primary(_stops.back() as Button)
					_main_key = _stops.back() as Button
				elif not _live_keys:
					PaperTheme.tint(_stops.back() as Button, KEY_FACES[choices.keys().find(arg) % KEY_FACES.size()])
				next_keys.append(_stops.back() as Button)
				_stops.back().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for caption: String in extra:
		_button(_actions, caption, _press_extra.bind(extra[caption]))
		if not _live_keys:
			PaperTheme.tint(_stops.back() as Button, PaperTheme.LILAC)
		next_keys.append(_stops.back() as Button)
	if _live_keys:
		if _main_key == null and next_keys.size() == 1:
			_main_key = next_keys[0]
		if _main_key != null:
			_face_key(_main_key, true)
		else:
			# When there are several possible answers, the player's focus chooses the warm key.
			for key: Button in next_keys:
				key.focus_entered.connect(_face_key.bind(key, true))
				key.focus_exited.connect(_face_key.bind(key, false))
	if _wide:
		for stop: Control in _stops:
			stop.custom_minimum_size = stop.custom_minimum_size.max(Vector2(62, 62))
			# A lone minus or plus is a small mark on a large key.
			var mark: bool = _live_keys and stop is Button and (stop as Button).text in ["−", "+"]
			stop.add_theme_font_size_override(&"font_size", 32 if mark else 19)
			if stop is Button and (stop.get_parent() == _actions or stop.get_parent() is HandWork):
				stop.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		for stop: Control in _stops:
			stop.custom_minimum_size.y = maxf(stop.custom_minimum_size.y, 50.0)
	if _wide or Structures.Lots.ROWS.has(quest):
		# A transparent center still lets a shadow tint the words underneath.
		var ring := PaperTheme.ring()
		for stop: Control in _stops:
			stop.add_theme_stylebox_override("focus", ring)
	if same_page:
		for stop: Control in _stops:
			if stop == held or (held_text != "" and stop is Button and (stop as Button).text == held_text):
				stop.grab_focus()
		_scroll.set_deferred("scroll_vertical", held_scroll)

func _show_picture(path: String) -> void:
	if path == "":
		if _picture:
			_picture.free()
			_picture = null
		return
	if not _picture:
		_picture = TextureRect.new()
		_picture.custom_minimum_size = Vector2(0, 150)
		_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_lines.get_parent().add_child(_picture)
		_lines.get_parent().move_child(_picture, _actions.get_index())
	_picture.texture = load(path)

func _press_extra(call: Callable) -> void:
	call.call(self)
	if not is_queued_for_deletion():
		_refresh()

func _answer() -> void:
	if _live_keys and _pressed_key == null:
		ScopeTheme.press_key(_main_key)
	var text: String = _number.text.strip_edges()
	if not text.is_valid_float() or not is_finite(text.to_float()):
		_shell.note.text = SideCase.words("number")
		if _live_keys:
			ScopeTheme.key_verdict(_main_key, false)
		return
	_send(&"side_answer", text.to_float())

func _send(action: StringName, arg: Variant) -> void:
	if _busy or is_queued_for_deletion() or Time.get_ticks_msec() < _hold_until:
		if _again != null and _again.visible and not is_queued_for_deletion():
			_wait_on().grab_focus()
		return
	_busy = true
	var before := _shown
	var stage: String = SideCase.stage_of(GameState, quest)
	var key: Button = _pressed_key if _pressed_key != null else _main_key if is_instance_valid(_main_key) else null
	var caption: String = key.text if is_instance_valid(key) else ""
	var answer: Variant = await FarmCommands.request(action, [quest, arg])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if _live_keys and caption != "" and answer is Dictionary:
		# The host sends the book first. A free try can be accepted yet leave the question open.
		var right: bool = answer.get("ok", false) and (action != &"side_answer" or stage != SideCase.stage_of(GameState, quest))
		_show_verdict(key if is_instance_valid(key) else null, caption, right)
	# The farm's news can redraw this page before the reply arrives (always, for the host).
	# The reply still belongs to whoever pressed, less any line the new page already says.
	var said: String = PlayerText.glue(_spoken(WellUI.said_by(answer), describe.call(GameState.side_state[quest].duplicate())))
	if _again != null:
		for line: String in _said:
			said = said.replace(line, "") if line != "" else said
	var lot := Structures.Lots.ROWS.has(quest)
	var lost := lot and action == &"side_answer" and said == FarmCommands.MAYBE_DONE_TEXT
	if lost and Structures.Lots.ROWS[quest].has("job"):
		said = "No reply yet. Wait for the host to confirm the answer."
	if lost and before == _shown:
		# Wait for the host's book. Reopening is also safe since a paid peg stays marked.
		for choice: Button in _actions.get_children():
			choice.disabled = true
			if Structures.Lots.ROWS[quest].has("job"):
				choice.text += " (waiting)"
				FieldPanel.says_why(choice)
			_stops.erase(choice)
	if lost and before != _shown:
		# The host's news got here first, so the page already shows what came of it.
		_shell.note.text = _notice
	elif said.strip_edges() != "" or not lot:
		_shell.note.text = said.strip_edges()
	if lot and not lost and before == _shown and answer is Dictionary and not answer.get("ok", false):
		return
	_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
	_wait_on().grab_focus()


func _show_verdict(key: Button, caption: String, right: bool) -> void:
	if is_instance_valid(key) and key.is_inside_tree():
		ScopeTheme.key_verdict(key, right)
		return
	# An answer may replace the keys synchronously. Use the replacement if one
	# still bears the same caption, or light the next key as confirmation.
	for stop: Control in _stops:
		if stop is Button and (stop as Button).text == caption:
			ScopeTheme.key_verdict(stop as Button, right)
			return
	if right:
		ScopeTheme.key_verdict(_main_key if is_instance_valid(_main_key) else _close, true)
	else:
		ScopeTheme.shake_control(_shell.note)

## Someone who stands in front of you is not on the radio.
func _spoken(line: String, card: Dictionary) -> String:
	return line.replace(" (radio):", ":") if card.get("in_person", false) else line

func _wait_on() -> Button:
	return _again if _again != null and _again.visible and not _aside else _close

func _input(event: InputEvent) -> void:
	if event is InputEventMouse or Controls.for_notes(event):
		return
	if event is InputEventJoypadMotion and not _fresh_push(event as InputEventJoypadMotion):
		get_viewport().set_input_as_handled()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var previous: bool = event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev")
	var next: bool = event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next", false, true)
	var pad: bool = event is InputEventJoypadButton or event is InputEventJoypadMotion
	if not focused is LineEdit or pad:
		previous = previous or event.is_action_pressed(&"ui_left")
		next = next or event.is_action_pressed(&"ui_right")
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
	elif next or previous:
		var direction: int = 1 if next else -1
		# With only footer buttons left, up and down still need to reach the
		# last lines. Left, right and Tab keep moving between the buttons.
		var scroll := _again != null and _stops.all(_shell.footer.is_ancestor_of) and _scroll.get_v_scroll_bar().visible \
			and (event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down"))
		if _stops.size() == 1 or scroll:
			_scroll.scroll_vertical += direction * 80
		else:
			_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops:
		if focused is LineEdit:
			_answer()
		elif focused != _close or Time.get_ticks_msec() >= _hold_until:
			(focused as Button).pressed.emit()
	elif focused is LineEdit and not pad:
		return
	get_viewport().set_input_as_handled()

## A stick sends many events for one push. Only the first one moves the focus.
func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	var way: int = held
	if absf(motion.axis_value) < DialUI.STICK_REST:
		way = 0
	elif absf(motion.axis_value) >= DialUI.STICK_PUSH:
		way = signi(int(signf(motion.axis_value)))
	_pushed[motion.axis] = way
	return way != 0 and way != held

func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()

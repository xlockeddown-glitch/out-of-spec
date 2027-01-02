class_name QuickStart
extends Control
## Only the title menu can request an automatic showing. A day-one save
## opened again is still an old farm, even on a brand new PC.

static var offer_next: bool = false
static var path: String = "user://first_days.cfg"
const MORE_TEXT: String = "Show all the steps"
const LESS_TEXT: String = "Show only what comes next"
const PICTURES: Array[StringName] = [&"sock", &"heart", &"house", &"pot", &"weight", &"lamp", &"star"]

var _guide: ControlsGuideUI
var _blocked: bool
var _before: Control
var _lines: Array[Label] = []
var _close: Button
## The step this player is at. Only that one and the next show, until _all. -1: every row shows.
var _step: int = -1
var _all: bool = false
var _rows: Array[Control] = []
var _marks: Array[Label] = []
var _more: Button
var _pad: bool


static func seen() -> bool:
	var file := ConfigFile.new()
	return file.load(path) == OK and file.get_value("sheet", "seen", false) == true


static func open_from(guide: ControlsGuideUI, automatic: bool = false) -> QuickStart:
	var sheet := QuickStart.new()
	if not automatic:
		guide.close()
		sheet._guide = guide
	guide.get_parent().add_child(sheet)
	if automatic:
		GameClock.hold_for(sheet)
	return sheet


func _ready() -> void:
	_step = step_now()
	_build("Your first days", PICTURES)
	if not seen():
		var file := ConfigFile.new()
		file.set_value("sheet", "seen", true)
		if file.save(path + ".tmp") == OK:
			DirAccess.rename_absolute(path + ".tmp", path)


## Which of the seven lines is the one to do now, from what this player and the farm have done.
static func step_now() -> int:
	var who: String = GameState.local_player_id
	if not GameState.plantings.is_empty() or GameState.action_count("plant_crop", GameState.local_player_id) > 0:
		return 4 if GameClock.get_day_index() <= 1 else 5
	if not GameState.tilled_cells.is_empty():
		return 3
	if who == GameState.HOST_PLAYER_ID and GameState.tractor_job > GameState.TRACTOR_JOB_WALK:
		return 2
	return 0


## The sheet itself: a heading, one line beside each picture (_refresh() writes them) and Close.
func _build(heading: String, pictures: Array[StringName]) -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_force_pass_scroll_events = false
	_blocked = RoverController.input_blocked
	_before = get_viewport().gui_get_focus_owner()
	RoverController.input_blocked = true
	GameState.farm_loaded.connect(_dismiss)
	var shade := ColorRect.new()
	shade.color = NotebookPaper.CLOTH_DARK
	shade.modulate.a = 0.45
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var paper := PanelContainer.new()
	paper.custom_minimum_size.x = 900
	paper.add_theme_stylebox_override("panel", ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.CLOTH, 10, 24, 34))
	center.add_child(paper)
	var stack: VBoxContainer = FieldPanel.stack(paper, 10)
	var title: Label = NotebookUI._words(heading, NotebookPaper.CLOTH, 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)
	for picture: StringName in pictures:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 18)
		stack.add_child(line)
		var mark: Label = NotebookUI._words("", NotebookPaper.CLOTH, 28)
		mark.custom_minimum_size.x = 70
		mark.hide()
		line.add_child(mark)
		_marks.append(mark)
		line.add_child(NotebookSticker.new(picture, true, picture, 48))
		var label: Label = NotebookUI._words("", NotebookUI.INK, 28)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_child(label)
		_lines.append(label)
		var rule := ColorRect.new()
		rule.color = NotebookPaper.RULE
		rule.custom_minimum_size.y = 2
		stack.add_child(rule)
		_rows.append_array([line, rule] as Array[Control])
	if _step >= 0:
		_more = NotebookUI._paper_button("", NotebookUI.NOTE, false)
		_more.size_flags_horizontal = SIZE_SHRINK_CENTER
		stack.add_child(_more)
		_more.pressed.connect(_show_all)
		_fold()
	_close = NotebookUI._paper_button("", NotebookUI.NOTE, false)
	_close.size_flags_horizontal = SIZE_SHRINK_CENTER
	stack.add_child(_close)
	_close.pressed.connect(close)
	_refresh()
	_close.grab_focus()


func _show_all() -> void:
	_all = not _all
	_fold()


func _fold() -> void:
	for i: int in _rows.size():
		_rows[i].visible = _all or i / 2 in [_step, _step + 1]
	for i: int in _marks.size():
		_marks[i].text = "Now" if i == _step else "Next" if i == _step + 1 else ""
		_marks[i].visible = not _all
	_more.text = LESS_TEXT if _all else MORE_TEXT


static func tractor_line() -> String:
	var locked: bool = GameState.local_player_id == GameState.HOST_PLAYER_ID and GameState.tractor_locked()
	var start: String = "Fit the drive coupling first. " if locked else ""
	return "%sDig [%s] with a shovel or digger. Sit in the tractor to till, plant and harvest [%s]." % [start, Controls.prompt(&"rover_dig"), Controls.prompt(&"rover_till")]


func _refresh() -> void:
	_pad = Controls.shown_pad()
	_lines[0].text = "Walk with %s. Look for a sign by your feet." % Controls.move_prompt()
	_lines[1].text = "Stand by someone and press %s to talk." % Controls.prompt(&"interact")
	_lines[2].text = tractor_line()
	_lines[3].text = "You pay for each seed when you plant it. After that the cistern waters your crops."
	_lines[4].text = "Your instruments slowly go wrong, and crops go by what they say. Check them at the dome bench."
	var menu: String = ActionsMenuUI.CHORD_TEXT if _pad else Controls.prompt(&"open_actions")
	var sleep: String = Controls.short_prompt(&"end_day")
	if sleep in ["", Controls.SHORT_MENU]:
		sleep = menu + ", then " + EndDayPage.TITLE
	_lines[5].text = "Sleep to save. Press %s." % sleep
	if FarmCommands.guest:
		_lines[5].text = "To go to bed, press %s. The day ends when everyone is in bed. The farm is saved on the host's computer." % sleep
	_lines[6].text = "Not sure what to do next? Open the menu with %s and choose %s" % [menu, ActionsMenuUI.WHAT_NOW_LABEL]
	_close.text = "Close  [%s]" % Controls.prompt(&"ui_cancel")


func _process(_delta: float) -> void:
	if Controls.shown_pad() != _pad:
		_refresh()


func _input(event: InputEvent) -> void:
	if not visible or Controls.for_notes(event) or PhoneZoom.takes(event):
		return
	get_viewport().set_input_as_handled()
	if _more != null and _on_more(event):
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed):
		close()


## The key that shows every step: pressed with the mouse or a finger, or chosen with up and down.
func _on_more(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down"):
		(_close if _more.has_focus() else _more).grab_focus()
		return true
	var mouse := event as InputEventMouseButton
	var hit: bool = mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT and Rect2(Vector2.ZERO, _more.size).has_point(_more.get_global_transform_with_canvas().affine_inverse() * mouse.position)
	if (hit and not mouse.pressed) or (event.is_action_pressed(&"ui_accept") and _more.has_focus()):
		_show_all()
		return true
	return hit


func close() -> void:
	_dismiss()
	if is_instance_valid(_guide):
		_guide.open()


func _dismiss() -> void:
	hide()
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()
	queue_free()


func _exit_tree() -> void:
	if visible:
		RoverController.input_blocked = _blocked

class_name FalseWeightUI
extends Control

const W = preload("res://scripts/systems/false_weight.gd")
const CARD := Vector2(1320, 770)
const WOOD := Color("936141")
const GOLD := Color("ffcf67")
const INK := PaperTheme.INK
const MINT := Color("82f4cd")
const MARKS: Array[String] = ["true", "may be light", "may be heavy", "may be either"]
const COLORS: Array[Color] = [MINT, Color.SKY_BLUE, Color.LIGHT_SALMON, Color.PLUM]

var _title := PaperTheme.heading("Find the false weight", &"balance", PaperTheme.HONEY)
var hub: BeltHub
var day: int = GameClock.get_day_index()
var end: float
var who: String = GameState.local_player_id
var game: FalseWeight
var left: int
var right: int
var history: Array[String] = []
var page: int
var cursor: int
var held: Dictionary[int, int] = {}
var saved: bool
var sending: bool
var retry: bool
var message: String
var swing: Tween
var tilt: float:
	set(value):
		tilt = value
		queue_redraw()

func _ready() -> void:
	name = "FalseWeight"
	_title.add_theme_font_size_override(&"font_size", 40)
	PaperTheme.heading_picture(_title, 44)
	add_child(_title)
	hub = get_parent().get_parent()
	end = GameState.shuttle_trips[who].ends_at
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_to_group(QuestsUI.MODAL_GROUP)
	process_mode = PROCESS_MODE_ALWAYS
	GameState.farm_loaded.connect(queue_free)
	CoopSession.lost.connect(queue_free)
	GameState.false_weights_changed.connect(_receipt)
	# A push that picked the table belongs to the hub.
	for direction: Vector2i in hub._pad_pointer._stick_held:
		if hub._pad_pointer._stick_held[direction]:
			held[0 if direction.x else 1] = direction.x + direction.y
	_start(0)

func _process(_delta: float) -> void:
	if day != GameClock.get_day_index():
		hub._toast("Fresh sets have arrived. Come and try them!")
		queue_free()
	elif get_tree().paused or not hub._near_table() or not hub._has_trip() or GameState.shuttle_trips.get(who, {}).get("ends_at") != end \
			or GameState.place_of(who) != Shuttle.BELT or GameState.depth_of(GameState.local_player_id) != 0 \
			or QuestsUI.other_panel_open(get_tree(), self) or RoverController.input_blocked:
		queue_free()

func _start(kind: int) -> void:
	game = W.puzzle(GameState, who, day, kind)
	left = 0
	right = 0
	cursor = 0
	page = 0
	history.clear()
	saved = false
	retry = false
	message = ""
	_tip(0)
	_receipt()

# Only this player's stamp on this day's set can supply the grade and story.
func _receipt() -> void:
	var row: Dictionary = W.row(GameState.false_weights, who)
	var index: int = W.receipt(row, day, game.kind)
	if index >= 0:
		saved = true
		retry = false
		message = "%d was too %s.   %s!   %s" % [absi(game.hidden), "light" if game.hidden < 0 else "heavy",
			row.today[index].substr(1), W.story(GameState.world_seed, row.count - row.today.size() + index)]
		queue_redraw()

func reply(answer: String) -> void:
	sending = false
	if saved or answer in ["", W.SAVED]:
		saved = true
		message = "Set saved. Waiting for the slip."
		_receipt()
	elif answer in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
		retry = true
		message = "No reply yet. Send it again."
	else:
		# Only this try is known to have failed: an earlier one with a lost reply may have been paid,
		# also after Start again or a reopened screen.
		message = ("It may have been saved. " if retry else "This try wasn't saved. ") + answer
	queue_redraw()

func _submit() -> void:
	sending = true
	message = "Sending the weighings…"
	var answer: String = await FarmCommands.request(&"solve_false_weight", [day,game.kind,absi(game.possible[0]),game.proof])
	if is_inside_tree() and not is_queued_for_deletion():
		reply(answer)

func _tip(direction: int) -> void:
	if swing:
		swing.kill()
	var angle: float = -direction * 0.155
	if GameSettings.reduced_effects() or direction == 0:
		tilt = angle
	else:
		swing = create_tween()
		swing.tween_property(self,"tilt",angle,0.42).from(0.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _numbers(mask: int) -> String:
	var ids: PackedStringArray = []
	for i: int in game.marks.size():
		if mask & (1 << i):
			ids.append(str(i+1))
	return " ".join(ids)

func _next_set() -> int:
	return (game.kind + 1) % W.daily(GameState, who)

func press(other_pan: bool = false) -> void:
	var n: int = game.marks.size()
	queue_redraw()
	if cursor == n+5:
		queue_free()
	elif cursor == n+4:
		page = (page+1) % maxi(1, ceili(history.size()/8.0))
	elif sending:
		return
	elif cursor == n+3:
		_start(_next_set())
	elif saved:
		return
	elif cursor == n+2:
		_start(game.kind)
	elif game.count() == 1:
		if cursor == n+1:
			_submit()
	elif cursor < n:
		var bit: int = 1 << cursor
		if (left|right) & bit:
			left &= ~bit
			right &= ~bit
		elif other_pan:
			right |= bit
		else:
			left |= bit
		_tip(0)
		message = ""
	elif cursor == n:
		if not game.weigh(left,right):
			message = "Put the same number on each pan. No empty pans."
			return
		var result: int = W.tip(game.hidden,left,right)
		message = ["Level", "Left down", "Right down"][result]
		history.append("%s   vs   %s     %s" % [_numbers(left), _numbers(right), message])
		page = 0
		_tip(result)
		left = 0
		right = 0
		cursor = 0

func origin() -> Vector2:
	return (size-CARD*_zoom())*0.5

func _zoom() -> float:
	return PhoneZoom.page_scale(CARD,size)

func slot(i: int) -> Rect2:
	var n: int = game.marks.size()
	if i < n:
		return Rect2(660 - n*71 + i*142,422,138,196)
	if PhoneZoom.is_small():
		# Leave the top of the key where it is unless 360 px of screen calls for more room.
		var high: float = clampf(PhoneZoom.key_height() / _zoom(), 96, 104)
		return Rect2(24 + (i - n) * 213, CARD.y - high, 204, high)
	return Rect2(24+(i-n)*213,690,204,58)

func _input(event: InputEvent) -> void:
	if is_queued_for_deletion() or PlaytestNotes.is_typing():
		return
	var n: int = game.marks.size()
	var step: int = 0
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var at: Vector2 = (event.position - origin()) / _zoom()
		for i: int in n+6:
			if slot(i).has_point(at):
				cursor = i
				press(event.button_index == MOUSE_BUTTON_RIGHT or at.x > slot(i).get_center().x)
				break
	elif event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
			return
		if absf(event.axis_value) < DialUI.STICK_REST:
			held.erase(event.axis)
			return
		step = int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_PUSH or held.get(event.axis) == step:
			return
		held[event.axis] = step
		if held.size() > 1:
			return
		if event.axis == JOY_AXIS_LEFT_Y:
			step = n if cursor < n else -cursor
	elif event.is_action_pressed(&"ui_cancel"):
		queue_free()
	elif event.is_action_pressed(&"open_actions") or event.is_action_pressed(&"open_pause"):
		hide()
		queue_free()
		return
	elif event.is_action_pressed(&"ui_accept"):
		press()
	elif cursor < n and ((event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_X) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X)):
		press(true)
	# Shift+Tab also counts as ui_focus_next, so look for it first.
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		step = -1
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		step = 1
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down"):
		step = n if cursor < n else -cursor
	else:
		# Farm keys must not act behind the table. F11 still opens a playtest note.
		var key := event as InputEventKey
		if (key != null and key.pressed and key.physical_keycode != KEY_F11 and key.keycode != KEY_F11) \
				or (event is InputEventJoypadButton and event.is_pressed()):
			get_viewport().set_input_as_handled()
		return
	if step:
		cursor = n if step == n else posmod(cursor + step,n+6)
		queue_redraw()
	get_viewport().set_input_as_handled()

func _text(words: String, x: float, y: float, font_size: int = 22, color: Color = INK, width: float = 1260) -> void:
	var font: Font = ScopeTheme.body_font()
	font_size = PhoneZoom.drawn(self,font_size,_zoom())
	while font_size > 12 and font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > width:
		font_size -= 1
	draw_string(font, Vector2(x-width/2,y),words,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.03,0.04,0.08,0.74))
	PhoneZoom.lay(self, origin(), _zoom())
	draw_style_box(PaperTheme.sheet(), Rect2(Vector2.ZERO, CARD))
	_title.position = origin() + Vector2(44, 12) * _zoom()
	_title.scale = Vector2.ONE * _zoom()
	var n: int = game.marks.size()
	var sets: Array[String] = ["Easy set", "Harder set", "Extra set"]
	var clue: String = "One is too light" if n == 9 else "One is too light or too heavy"
	draw_style_box(PaperTheme.tag_box(PaperTheme.HONEY), Rect2(610, 20, 680, 48))
	_text(sets[game.kind] + "    •    " + clue, 950, 52, 24, INK, 656)
	draw_style_box(PaperTheme.pastel_box(PaperTheme.BLUE), Rect2(30, 82, 770, 270))
	draw_style_box(PaperTheme.pastel_box(PaperTheme.HONEY), Rect2(814, 82, 476, 270))
	draw_line(Vector2(450,151),Vector2(450,329),WOOD,17)
	draw_line(Vector2(363,329),Vector2(537,329),WOOD,21)
	for side: int in [-1,1]:
		var top := Vector2(450,151) + Vector2(side*231,0).rotated(tilt)
		draw_line(Vector2(450,151),top,WOOD,17,true)
		draw_line(Vector2(450,151),top,GOLD,13,true)
		var center: Vector2 = top + Vector2.DOWN*119
		for edge: int in [-1,1]:
			draw_line(top,center+Vector2.RIGHT*104*edge, WOOD,3,true)
		draw_colored_polygon([center+Vector2(-110,0),center+Vector2(110,0),center+Vector2(74,25),center+Vector2(-74,25)],GOLD)
		var weights: PackedStringArray = _numbers(left if side < 0 else right).split(" ",false)
		for i: int in weights.size():
			var foot: Vector2 = center + Vector2((i%5 - (mini(5,weights.size()-5*(i/5))-1)*0.5)*32,-31*(i/5))
			draw_circle(foot-Vector2(0,27),6,GOLD)
			draw_style_box(ScopeTheme.box(GOLD,WOOD,2,6),Rect2(foot-Vector2(15,25),Vector2(30,25)))
			_text(weights[i],foot.x,foot.y-5,18,INK,28)
		_text("LEFT" if side<0 else "RIGHT",center.x,center.y+20,17,INK)
	draw_circle(Vector2(450,151),19,Color.CORAL)
	_text("Weighings   %d" % history.size(), 1052, 112, 23, PaperTheme.TITLE_INK)
	var small: bool = PhoneZoom.is_small()
	for i: int in mini(8,history.size()-page*8):
		var index: int = history.size()-page*8-i
		var row: String = "%d.   %s" % [index,history[index-1]]
		if small:
			row = row.replace("     ", "  ").replace("   vs   ", " vs ")
		_text(row, 1052, 141 + 28 * i, 19, INK, 452)
	var feedback: String = message if message else "Put equal numbers on the pans, then press Weigh."
	var px: int = PhoneZoom.drawn(self, 24, _zoom())
	var font: Font = ScopeTheme.body_font()
	if font.get_string_size(feedback, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 1260:
		draw_multiline_string(font, Vector2(30, 375), feedback, HORIZONTAL_ALIGNMENT_CENTER, 1260, px, 2, PaperTheme.GOOD)
	else:
		_text(feedback, 660, 394, px, PaperTheme.GOOD)
	for i: int in n:
		var center: Vector2 = slot(i).get_center()
		var mark: int = game.marks[i]
		var color: Color = COLORS[mark]
		var pan: String = "Left" if left & (1<<i) else ("Right" if right & (1<<i) else "")
		var tile := slot(i).grow(-2)
		draw_style_box(PaperTheme.pastel_box(PaperTheme.MINT if pan else PaperTheme.HONEY), tile)
		if cursor == i:
			draw_style_box(PaperTheme.ring(), tile)
		var edge: Color = PaperTheme.GOOD if pan else WOOD
		# The pan name goes on the handle so Return has a whole line even on a phone.
		var handle: float = 46 if pan.is_empty() else 92
		draw_style_box(ScopeTheme.box(GOLD, edge, 3, 9), Rect2(center + Vector2(-handle / 2, -90), Vector2(handle, 44)))
		draw_style_box(ScopeTheme.box(GOLD, edge, 3, 18), Rect2(center + Vector2(-55, -56), Vector2(110, 51)))
		if not pan.is_empty():
			_text(pan, center.x, center.y - 64, 21, INK, 86)
		_text(str(i + 1), center.x - 20, center.y - 17, 38)
		var p := center + Vector2(23, -31)
		draw_circle(p,18,INK)
		if mark == 0:
			draw_circle(p,10,color)
		elif mark == 3:
			draw_colored_polygon([p+Vector2.UP*13,p+Vector2.RIGHT*12,p+Vector2.DOWN*13,p+Vector2.LEFT*12],color)
		else:
			var h: int = 1 if mark == 1 else -1
			draw_colored_polygon([p+Vector2(0,-13*h),p+Vector2(12,9*h),p+Vector2(-12,9*h)],color)
		var mark_text: String = MARKS[mark]
		if small and mark != 0:
			var lines := mark_text.rsplit(" ", false, 1)
			_text(lines[0], center.x, center.y + 20, 19)
			mark_text = lines[1]
		_text(mark_text, center.x, center.y + (47 if small else 35), 19, INK, 128)
		var choice: String = "Left|Right" if small else "Left | Right"
		if not pan.is_empty():
			choice = "Return"
		_text(choice, center.x, center.y + 81, 18, INK, 128)
	_text("Enter or A for left    •    X for right    •    Press again to return    •    Click either half",660,660,21)
	var claim: String = "That's the one" if game.count()==1 else "%d possible" % game.count()
	var labels: Array[String] = ["Weigh","Saved" if saved else ("Send again" if retry else claim),"Start again",sets[_next_set()],"More results","Close"]
	var next: int = 3 if saved else (1 if game.count() == 1 else 0)
	for i: int in labels.size():
		var rect: Rect2 = slot(n+i)
		if small:
			rect = rect.grow_individual(0,-4,0,-10)
		var disabled: bool = (i<3 and (saved or sending)) or (i==0 and game.count()==1) or (i==1 and game.count()!=1) or (i==4 and history.size()<=8)
		var kind: StringName = ScopeTheme.MAIN_KEY if i == next else &"Button"
		draw_style_box(PaperTheme.theme().get_stylebox(&"disabled" if disabled else &"normal", kind), rect)
		if cursor == n + i:
			draw_style_box(PaperTheme.ring(), rect)
		_text(labels[i], rect.get_center().x, rect.get_center().y + 8, 22, PaperPanel.off_ink() if disabled else INK, 191)

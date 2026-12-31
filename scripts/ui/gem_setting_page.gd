class_name GemSettingPage
extends VBoxContainer
## The forge owns the sheet, the list and the command round trip. Keep only IDs between updates.

const EFFECTS := {
	"suit_wear": "Your suit wears out up to %d %% more slowly.",
	"ore": "You get up to %d %% more ore.",
	"water": "You use up to %d %% less water.",
	"heat": "You get up to %d %% more protection from heat.",
	"cold": "You get up to %d %% more protection from cold.",
	"light": "You get up to %d %% more light.",
	"stamina": "You use up to %d %% less stamina.",
}

var view := GemSettingView.new()
var mount: Button
var carry: Button
var tool_id := 0
var stamp := ""
var _screen: SmithScreen
var _jewel := GemJewel.new()
var _benefit: Label
var _guide: Label
var _row: Dictionary
var _stone: Dictionary
var _has_cuts := false


func build(screen: SmithScreen, body: Control) -> void:
	_screen = screen
	body.add_child(view)
	body.add_child(self)
	custom_minimum_size.x = screen._chart.custom_minimum_size.x
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 10)
	var card := HBoxContainer.new()
	add_child(card)
	_jewel.custom_minimum_size = Vector2(96, 96)
	_jewel.size_flags_vertical = SIZE_SHRINK_CENTER
	card.add_child(_jewel)
	_benefit = screen._note(card, "")
	_benefit.add_theme_font_size_override(&"font_size", GemScreen.BODY)
	_benefit.size_flags_horizontal = SIZE_EXPAND_FILL
	_guide = screen._text(self, "")
	_guide.size_flags_vertical = SIZE_EXPAND_FILL
	mount = screen._button(self, "mount", "", _mount)
	carry = screen._button(self, "carry", "", _carry)
	for button: Button in [mount, carry]:
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		button.gui_input.connect(screen._one_press)
	GemScreen.Art.paint(carry, GemScreen.MINT)


func list_choices() -> void:
	var who := GameState.local_player_id
	var tools := Smithing.rows(GameState, who)
	_row = {}
	_stone = {}
	_screen._text(_screen._list, "Your tools", NotebookPaper.CLOTH_DARK, 26)
	if tools.is_empty():
		_screen._note(_screen._list, "Make a tool here at the forge first.")
	for row: Dictionary in tools:
		var words := str(_screen._book.kinds[row.kind].name).capitalize()
		if row.has("gem"):
			words += "  ·  " + Gems.label(row.gem)
		if SmithToolModel.carried_id(who) == row.id:
			words += "\nYou're carrying this tool."
		_screen._choice(row.kind, row.id, words)
		_screen._stones.back().set_pressed_no_signal(row.id == tool_id)
		if row.id == tool_id:
			_row = row
	if _row.is_empty():
		tool_id = 0
	_screen._text(_screen._list, "Your cut stones", NotebookPaper.CLOTH_DARK, 26)
	var pouch := Gems.pouch(GameState, who)
	_has_cuts = false
	for i: int in pouch.size():
		var stone: Dictionary = pouch[i]
		if not stone.has("cut_tenths"):
			continue
		_has_cuts = true
		var selected := stamp == Gems.stamp(stone)
		if selected:
			_stone = stone
		var words := "%s\n%s\n%s cut (%d)" % [Gems.label(stone), Gems.carats(stone), GemCutting.word(stone.cut_grade), stone.cut_grade]
		_screen._stone_button(stone, i, words, selected)
	if _stone.is_empty():
		stamp = ""
	if not _has_cuts:
		_screen._note(_screen._list, "Cut a stone on the gem wheel first." if not pouch.is_empty() else "You have no cut stones in your pouch.")


func update() -> void:
	var set_already := _row.has("gem")
	var carried := tool_id != 0 and SmithToolModel.carried_id(GameState.local_player_id) == tool_id
	var stone: Dictionary = _row.get("gem", _stone)
	view.display(_row.get("kind", ""), stone.get("gem", ""), not set_already and not stone.is_empty())
	_jewel.visible = not stone.is_empty()
	_benefit.text = "Choose a cut stone to see how it can help you."
	if not _has_cuts:
		_benefit.text = "You can set one cut stone in each tool."
	if not stone.is_empty():
		_jewel.show_gem(stone.gem)
		var best := Smithing.benefit_best(stone.gem)
		_benefit.text = PlayerText.glue(Gems.label(stone) + "\n" + EFFECTS[best.kind] % roundi(best.share * 100))
	_guide.text = "Choose a tool to see its setting."
	if Smithing.rows(GameState, GameState.local_player_id).is_empty():
		_guide.text = "You can make a tool on the first page."
	if tool_id != 0:
		_guide.text = "You can carry this tool with or without a gem."
		if set_already:
			_guide.text = "If you take the gem out, you get the whole stone back."
			if _has_cuts:
				_guide.text = Smithing.ALREADY_SET + " You get the whole stone back."
		elif not _stone.is_empty():
			_guide.text = "Setting the gem won't damage it."
	mount.visible = tool_id != 0 and not stone.is_empty()
	mount.text = "Take the gem out" if set_already else "Set the gem"
	carry.visible = tool_id != 0
	carry.text = "Put it away" if carried else "Carry this tool"
	_screen._message.text = PlayerText.glue(_screen._said if _screen._said != "" else "A gem helps only you and only while you carry its tool. You can carry one tool at a time.")
	_screen._calibrated.visible = true
	_screen._calibrated.text = "A better cut and a tool in its best hardness range give you more."


func _mount() -> void:
	if _screen._busy or _screen._closing or not mount.is_visible_in_tree():
		return
	var remove := _row.has("gem")
	var answer: Variant = await _screen._ask(&"unset_gem" if remove else &"set_gem", [tool_id] if remove else [tool_id, stamp])
	if answer == null:
		return
	_screen._tell(answer)
	if answer == "" and not remove:
		view.seat()
		carry.grab_focus()


func _carry() -> void:
	if _screen._busy or _screen._closing or not carry.is_visible_in_tree():
		return
	var id := 0 if SmithToolModel.carried_id(GameState.local_player_id) == tool_id else tool_id
	var answer: Variant = await _screen._ask(&"carry_tool", [id])
	if answer != null:
		_screen._tell(answer)

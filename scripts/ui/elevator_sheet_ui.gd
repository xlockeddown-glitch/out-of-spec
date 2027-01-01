class_name ElevatorSheetUI
extends ElevatorPage
## The commissioning card (slice 533): pick a floor, see its two readings, lay their share on the
## paper strip, then hang the tags or write the heights. It never says whether an answer fits.
## What isn't filed belongs to this screen alone.

const NUDGES: Array[int] = [-10, -1, 1, 10]
const HEIGHT_NUDGES: Array[int] = [-100, -10, -1, 1, 10, 100]
const MOST_PA: int = 9999
const UNWRITTEN: int = -1

## This player's unfiled work on this farm, so that a walk back to a port doesn't lose it, and
## the last answer that cost an hour with what was said to it. Never saved.
static var _kept: Dictionary = {}

## Whether it was opened where the tags hang.
var at_card: bool = false
var _draft: Dictionary
var _stage: String = ""
var _pair: Label
var _numbers: Dictionary[String, Label] = {}
var _share: Label
var _strip := Strip.new()
var _strip_words: Label
var _ask: Label
var _tags: HBoxContainer
var _dials: HBoxContainer
var _status: Label
var _misses: Label
var _matched_note: Label
var _last_wrong: Dictionary = {}


static func open_for(from: WalkAreaScene, from_card: bool = true) -> void:
	if QuestsUI.other_panel_open(from.get_tree()):
		return
	var page := ElevatorSheetUI.new()
	page.scene = from
	page.at_card = from_card
	from.add_child(page)


## The draft for the farm that is open.
static func draft() -> Dictionary:
	var state: Dictionary = GameState.elevator_state
	var whose: Array = [GameState.world_seed, GameState.local_player_id]
	if _kept.get("whose", []) != whose:
		_kept = { "whose": whose, "floor": "", "bottom": 0, "top": 0, "mars": false, "tags": ["", "", "", "", ""], "heights": {}, "wrong": {} }
		for place: String in ElevatorCase.FLOORS:
			_kept.heights[place] = UNWRITTEN
	# An older save was loaded: that answer was never given.
	if not _kept.wrong.is_empty() and int(_kept.wrong.miss) > int(state.miss):
		_kept.wrong = {}
	# Heights are only typed once the order is filed, so any left here are from a later save.
	if asked() == "order":
		for place: String in ElevatorCase.FLOORS:
			_kept.heights[place] = UNWRITTEN
	return _kept


## "order", "sheet", or "" when there is nothing to file.
static func asked() -> String:
	match str(GameState.elevator_state.stage):
		"running":
			return "order"
		"ordered":
			return "sheet"
	return ""


func _build(column: VBoxContainer) -> void:
	_draft = draft()
	_stage = GameState.elevator_state.stage
	_last_wrong = (GameState.elevator_state["wrong"] as Dictionary).duplicate()
	_title.text = line("sheet_title")
	_text(column, ElevatorRoom.say("card"), SMALL, ScopeTheme.INK_MUTED)
	var floors: HBoxContainer = _row(column)
	for place: String in ElevatorCase.FLOORS:
		_button(floors, place, floor_name(place), _pick.bind(place))
	_pair = _text(column, "")
	_pair.custom_minimum_size.y = 52
	var work: HBoxContainer = _row(column, 6)
	for end: String in ["bottom", "top"]:
		_numbers[end] = _text(work, "", BODY)
		_numbers[end].custom_minimum_size.x = 190
		for by: int in NUDGES:
			_button(work, "%s_%d" % [end, by], SP811.signed(by, 0), _nudge.bind(end, by)).custom_minimum_size.x = 58
	_button(work, "use", line("use"), _use).custom_minimum_size.x = 190
	var side: HBoxContainer = _row(column)
	_share = _text(side, "", BODY)
	_strip_words = _text(side, "", BODY)
	_button(side, "turn", line("turn"), _turn)
	_strip.custom_minimum_size.y = 120
	column.add_child(_strip)
	_ask = _text(column, "")
	_matched_note = _text(column, line("second_high"), SMALL, ScopeTheme.AMBER)
	_tags = _row(column)
	for i: int in ElevatorCase.FLOORS.size():
		_button(_tags, "tag_%d" % i, "", _hang.bind(i))
	_dials = _row(column, 6)
	for by: int in HEIGHT_NUDGES:
		_button(_dials, "height_%d" % by, SP811.signed(by, 0), _nudge_height.bind(by))
	_button(_dials, "take", line("take"), _take).custom_minimum_size.x = 260
	var last: HBoxContainer = _row(column)
	_status = _text(last, "")
	_misses = _text(last, "", SMALL, ScopeTheme.INK_MUTED)
	_button(last, "file", line("file"), _file)
	if _draft.floor == "":
		_choose(ElevatorCase.FLOORS[0])
	(func() -> void:
		if is_inside_tree():
			_harmless().grab_focus()
			# The hint that cost an hour is still there.
			var hint: String = _saved_hint()
			if hint != "":
				_say(hint)
			elif _draft.wrong.get("what", "-") == asked():
				_say(_draft.wrong.line)).call_deferred()


## The picked floor's own button: picking it again changes nothing.
func _harmless() -> Button:
	return _buttons[_draft.floor]


# --- The two readings and the strip --------------------------------------------------------

static func _limit() -> int:
	return ElevatorCase.ORDER_MIN if asked() == "order" else ElevatorCase.SHEET_MIN


static func pair_now(place: String) -> Dictionary:
	return ElevatorCase.pair(GameState.elevator_state.readings, place, _limit())


## The two readings of a floor, or what is missing for them.
static func pair_text(place: String) -> String:
	var found: Dictionary = pair_now(place)
	if not found.is_empty():
		return line("pair").format({ "floor": _end_text(found.top), "lobby": _end_text(found.bottom), "minutes": minutes_text(found.apart) })
	var readings: Array = GameState.elevator_state.readings
	var far: Dictionary = ElevatorCase.pair(readings, place, ElevatorCase.MAX_MINUTE)
	if not far.is_empty():
		return line("apart").format({ "floor": floor_name(place), "minutes": minutes_text(far.apart) })
	var has: Callable = func(where: String) -> bool:
		return readings.any(func(row: Dictionary) -> bool: return row.port and row.place == where)
	var missing: String = "missing_top" if has.call(ElevatorCase.LOBBY) else ("missing_bottom" if has.call(place) else "missing_both")
	return line(missing).format({ "floor": floor_name(place) })


static func _end_text(row: Dictionary) -> String:
	return "%s: %s, %s, %s" % [floor_name(row.place), pa_text(row.pa), line("meter_" + row.meter), when_text(row.at)]


static func minutes_text(minutes: int) -> String:
	return line("minute" if minutes == 1 else "minutes").format({ "n": SP811.integer(minutes) })


## The thin end's share of the thick one, or 0 while there is none.
func _share_now() -> float:
	return float(_draft.top) / float(_draft.bottom) if _draft.bottom > 0 and _draft.top > 0 else 0.0


## The height beside the marker, rounded to 10 m, or -1 when the marker is off the strip.
func _strip_m() -> int:
	if not Strip.holds(_share_now()):
		return -1
	return roundi(ElevatorCase.height_m(_draft.bottom, _draft.top, _scale()) / 10.0) * 10


func _scale() -> float:
	return ElevatorCase.SCALE_M if _draft.mars else ElevatorCase.EARTH_M


func _choose(place: String) -> void:
	_draft.floor = place
	_use_pair()


## The numbers as they were read. Without a pair there are none.
func _use_pair() -> void:
	var found: Dictionary = pair_now(_draft.floor)
	_draft.bottom = 0 if found.is_empty() else int(found.bottom.pa)
	_draft.top = 0 if found.is_empty() else int(found.top.pa)


func _pick(place: String) -> void:
	if _busy or _draft.floor == place:
		return
	_choose(place)
	_refresh()


func _use() -> void:
	_use_pair()
	_refresh()


func _nudge(end: String, by: int) -> void:
	_draft[end] = clampi(int(_draft[end]) + by, 0, MOST_PA)
	_refresh()


func _turn() -> void:
	_draft.mars = not _draft.mars
	_refresh()


# --- The answer ------------------------------------------------------------------------------

## Hangs the picked floor's tag here. A tag that hung here goes where the picked one came from,
## and the same tag again comes off.
func _hang(slot: int) -> void:
	var tags: Array = _draft.tags
	var was: int = tags.find(_draft.floor)
	if was >= 0:
		tags[was] = "" if was == slot else tags[slot]
	if was != slot:
		tags[slot] = _draft.floor
	_refresh()


func _nudge_height(by: int) -> void:
	_draft.heights[_draft.floor] = clampi(maxi(0, _draft.heights[_draft.floor]) + by, 0, ElevatorSheet.MOST_M)
	_refresh()


func _take() -> void:
	_draft.heights[_draft.floor] = clampi(_strip_m(), 0, ElevatorSheet.MOST_M)
	_refresh()


## What would be sent, as a copy.
func _entry() -> Variant:
	return (_draft.tags if asked() == "order" else _draft.heights).duplicate()


func _full() -> bool:
	return not _draft.tags.has("") if asked() == "order" else not _draft.heights.values().has(UNWRITTEN)


## Greyed only while the entry is the very one that was wrong.
func _was_wrong() -> bool:
	if asked() == "sheet":
		if _saved_hint() != "" and GameState.elevator_state["wrong"] == _entry():
			return true
	return _draft.wrong.get("what", "-") == asked() and _draft.wrong.values == _entry()


static func _saved_hint() -> String:
	return ElevatorSheet.paid_hint(GameState.elevator_state) if asked() == "sheet" else ""


## Static, so that the hint is kept even if the page was closed before the host answered.
static func _send(what: String, values: Variant) -> Variant:
	var kept: Dictionary = draft()
	var answer: Variant = await FarmCommands.request(&"elevator_answer", [what, ElevatorSheet.packed(values)])
	if answer is Dictionary and answer.get("cost", false):
		# On a guest the count may still be on its way.
		kept.wrong = { "what": what, "values": values, "line": answer.line, "miss": int(GameState.elevator_state.miss) }
	return answer


func _file() -> void:
	if _busy or is_queued_for_deletion() or not at_card or asked() == "" or not _full() or _was_wrong():
		return
	_busy = true
	_refresh()
	var answer: Variant = await _send(asked(), _entry())
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	_say(WellUI.said_by(answer))
	_refresh()
	_settle()


func _changed() -> void:
	super()
	if is_queued_for_deletion():
		return
	var state: Dictionary = GameState.elevator_state
	# A friend's paid hint is everybody's. Only a new one speaks, over nothing said since.
	if state["wrong"] != _last_wrong:
		_last_wrong = (state["wrong"] as Dictionary).duplicate()
		if not _busy and _saved_hint() != "":
			_say(_saved_hint())
	if _stage == state.stage:
		return
	_stage = state.stage
	if not _busy:  # Otherwise the answer says it.
		_say(line("friend_filed"))


# --- Showing it ---------------------------------------------------------------------------------

func _refresh() -> void:
	var state: Dictionary = GameState.elevator_state
	var what: String = asked()
	var filed: bool = ElevatorSheet.filed(state)
	for place: String in ElevatorCase.FLOORS:
		var said: String = floor_name(place)
		if what == "sheet":
			said += ": " + (line("unwritten") if _draft.heights[place] == UNWRITTEN else m_text(_draft.heights[place]))
		elif filed:
			said += ": " + m_text(state.sheet[place])
		var picked: bool = _draft.floor == place
		_buttons[place].text = "> %s <" % said if picked else said
		_enable(place, true)
	_pair.text = PlayerText.glue(pair_text(_draft.floor))
	_numbers["bottom"].text = "%s %s" % [line("bottom"), pa_text(_draft.bottom)]
	_numbers["top"].text = "%s %s" % [line("top"), pa_text(_draft.top)]
	for end: String in ["bottom", "top"]:
		for by: int in NUDGES:
			_enable("%s_%d" % [end, by], true)
	_enable("use", not pair_now(_draft.floor).is_empty())
	_enable("turn", true)
	var share: float = _share_now()
	_share.text = line("no_share") if share <= 0.0 else line("share").format({ "share": SP811.number(share, 3) })
	var height: int = _strip_m()
	_strip_words.text = line("off_strip") if height < 0 else line("strip").format({ "height": m_text(height) })
	if share <= 0.0:
		_strip_words.text = ""
	_strip.lay(share, _draft.mars)
	_ask.text = PlayerText.glue(_ask_text(what, filed))
	_matched_note.visible = state["matched"]
	_tags.visible = what == "order"
	for i: int in ElevatorCase.FLOORS.size():
		var tag: String = _draft.tags[i]
		var where: String = line("lowest") if i == 0 else (line("highest") if i == 4 else SP811.integer(i + 1))
		_buttons["tag_%d" % i].text = "%s: %s" % [where, line("no_tag") if tag == "" else floor_name(tag)]
		_enable("tag_%d" % i, at_card and what == "order")
	_dials.visible = what == "sheet"
	for by: int in HEIGHT_NUDGES:
		_enable("height_%d" % by, at_card and what == "sheet")
	_enable("take", at_card and what == "sheet" and height >= 0)
	_buttons["file"].visible = what != ""
	_enable("file", at_card and what != "" and _full() and not _was_wrong())
	_status.text = PlayerText.glue(_status_text(what))
	_misses.text = "" if int(state.miss) == 0 else line("misses").format({ "n": SP811.integer(state.miss) })


func _ask_text(what: String, filed: bool) -> String:
	if what == "order":
		return line("order")
	var names: Array = ElevatorCase.UPWARD.map(floor_name)
	return "%s %s" % [line("hung").format({ "floors": ", ".join(PackedStringArray(names)) }), line("filed" if filed else "heights")]


func _status_text(what: String) -> String:
	if what == "":
		return ""
	if not at_card:
		return line("where")
	if _busy:
		return line("waiting")
	if not _full():
		return line("not_full_" + what)
	return line("same_again" if _was_wrong() else "cost")


## The paper strip: the share along the upper edge, the height along the lower one. Turning it
## over changes only the heights that are printed.
class Strip extends Control:
	const LEAST: float = 0.5
	const PAD: float = 34.0
	const LINE_WIDE: float = 4.0
	var share: float = 0.0
	var mars: bool = false

	static func holds(at: float) -> bool:
		return at >= LEAST and at <= 1.0

	func lay(at: float, mars_side: bool) -> void:
		share = at
		mars = mars_side
		queue_redraw()

	func heading() -> String:
		return str(DataManager.get_value(ElevatorCase.TABLE, "strip/" + ("mars" if mars else "earth"), ""))

	## Where a share stands. Equal heights are equally far apart, on both sides.
	func x_of(at: float) -> float:
		return PAD + (size.x - 2.0 * PAD) * log(at) / log(LEAST)

	func _baselines() -> PackedFloat32Array:
		return [30.0, size.y / 2.0 + 8.0, size.y - 18.0]

	## What is written on the strip: { said, at (the middle of its baseline), points }.
	func words() -> Array[Dictionary]:
		var bases: PackedFloat32Array = _baselines()
		var small: int = PhoneZoom.drawn(self, 18)
		var out: Array[Dictionary] = []
		for k: int in range(0, 51, 5):
			var at: float = 1.0 - k / 100.0
			out.append({ "said": SP811.number(at, 2), "at": Vector2(x_of(at), bases[0]), "points": small })
		out.append({ "said": heading(), "at": Vector2(size.x / 2.0, bases[1]), "points": 26 })
		var scale_m: float = _scale_m()
		var height: int = 0
		while exp(-height / scale_m) >= LEAST:
			out.append({ "said": ElevatorPage.m_text(height), "at": Vector2(x_of(exp(-height / scale_m)), bases[2]), "points": small })
			height += 500
		return out

	func word_box(word: Dictionary) -> Rect2:
		var font: Font = get_theme_default_font()
		var wide: float = font.get_string_size(word.said, HORIZONTAL_ALIGNMENT_LEFT, -1, word.points).x
		return Rect2(word.at - Vector2(wide / 2.0, font.get_ascent(word.points)), Vector2(wide, font.get_height(word.points)))

	func _scale_m() -> float:
		return ElevatorCase.SCALE_M if mars else ElevatorCase.EARTH_M

	## The red line's pieces, each from y to y: from edge to edge, with a gap at every word it meets.
	func share_lines() -> Array[Vector2]:
		var pieces: Array[Vector2] = []
		if not holds(share):
			return pieces
		var x: float = x_of(share)
		var from: float = 0.0
		for word: Dictionary in words():
			var box: Rect2 = word_box(word).grow(LINE_WIDE)
			if x < box.position.x or x > box.end.x:
				continue
			# A crumb between two words says nothing.
			if box.position.y - from >= LINE_WIDE or from == 0.0:
				pieces.append(Vector2(from, box.position.y))
			from = box.end.y
		pieces.append(Vector2(from, size.y))
		return pieces

	func _draw() -> void:
		var ink: Color = ScopeTheme.CARD_INK
		draw_rect(Rect2(Vector2.ZERO, size), QuietUI.PAPER)
		draw_rect(Rect2(Vector2.ZERO, size), ScopeTheme.ENAMEL_LIP, false, 3.0)
		for k: int in 51:
			var x: float = x_of(1.0 - k / 100.0)
			var long: bool = k % 5 == 0
			draw_line(Vector2(x, 0.0), Vector2(x, 12.0 if long else 6.0), ink, 2.0 if long else 1.0)
		var scale_m: float = _scale_m()
		var height: int = 0
		while exp(-height / scale_m) >= LEAST:
			var x: float = x_of(exp(-height / scale_m))
			var long: bool = height % 500 == 0
			draw_line(Vector2(x, size.y), Vector2(x, size.y - (12.0 if long else 6.0)), ink, 2.0 if long else 1.0)
			height += 100
		for word: Dictionary in words():
			var box: Rect2 = word_box(word)
			draw_string(get_theme_default_font(), Vector2(box.position.x, word.at.y), word.said, HORIZONTAL_ALIGNMENT_LEFT, -1, word.points,
				ScopeTheme.TERRA_DARK if word.said == heading() else ink)
		for piece: Vector2 in share_lines():
			draw_line(Vector2(x_of(share), piece.x), Vector2(x_of(share), piece.y), ScopeTheme.CARD_ALERT, LINE_WIDE)

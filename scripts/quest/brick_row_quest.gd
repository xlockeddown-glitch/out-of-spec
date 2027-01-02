class_name BrickRowQuest
extends SideRules
## Slice 1017: why Lintel's walls come out too long. The player measures five bricks, works out how long a
## row of 20 will be and lays it. Then more rows show the most a row can be off, and how far off most rows are.
## Lengths of single bricks are kept in tenths of a millimeter over the drawing.

const ID := "twenty_bricks"
const STAGES: Array[String] = ["asked", "predicted", "laid", "worst", "likely", "kept"]
const PICKS: Array[String] = ["mixed", "longest", "trim"]
## The first five bits of `found`: bricks measured, groups of five laid, or rows tried.
const FIVE: int = 5
const ALL: int = (1 << FIVE) - 1
const HINT: int = 1 << FIVE
const ROWS: Array[String] = ["longest", "shortest", "mixed", "mixed", "mixed"]


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "brick_row")


static func count() -> int:
	return int(tune().bricks)


# --- Lengths -------------------------------------------------------------------------

## The size of every brick in a row. "own" is the first row the player lays, 0 to 4 are the ones tried later.
static func sizes(row: Variant) -> Array[int]:
	var d := tune()
	var out: Array[int] = []
	if row is String or ROWS[row] == "mixed":
		for size: float in (d.own if row is String else d.mixed[row - 2]):
			out.append(int(size))
		return out
	out.resize(count())
	out.fill(int(d.typical) + int(d.give) * (1 if row == 0 else -1))
	return out


static func sum(of: Array[int]) -> int:
	return of.reduce(func(total: int, size: int) -> int: return total + size, 0)


## How much longer than the drawing these bricks are together, mm.
static func over_mm(of: Array[int]) -> float:
	return sum(of) / 10.0


static func length_mm(of: Array[int]) -> float:
	return of.size() * float(tune().drawn_mm) + over_mm(of)


static func drawn_row() -> float:
	return count() * float(tune().drawn_mm)


## A row of average bricks, mm.
static func typical_row() -> float:
	return drawn_row() + count() * tune().typical / 10.0


static func give_mm() -> float:
	return tune().give / 10.0


## The most a row can be off, mm.
static func most_mm() -> float:
	return count() * give_mm()


## How far off most rows are, mm: errors that go either way at random add up with the square root of the count.
static func usual_mm() -> float:
	return snappedf(sqrt(count()) * give_mm(), 0.1)


# --- The row on the bench ------------------------------------------------------------

## The bricks on the bench now, from the stop at the left.
static func lying(row: Dictionary) -> Array[int]:
	var own := sizes("own")
	match str(row.stage):
		"", "asked":
			return []
		"predicted":
			return own.slice(0, _bits(row.found) * FIVE)
		"laid":
			return own
		"worst":
			var last: float = row.value
			if last == floorf(last) and last >= 0 and last < FIVE and row.found & (1 << int(last)):
				return sizes(int(last))
			return sizes(FIVE - 1) if row.found & ALL == ALL else own
		"likely":
			return sizes(FIVE - 1)
	own.sort()
	return own


## How far over the drawing each finished row was, mm: the dots on the dial.
static func dots(row: Dictionary) -> Array[float]:
	var out: Array[float] = []
	if row.stage in ["", "asked", "predicted"]:
		return out
	out.append(over_mm(sizes("own")))
	for nth: int in FIVE:
		if row.stage in ["likely", "kept"] or (row.stage == "worst" and row.found & (1 << nth)):
			out.append(over_mm(sizes(nth)))
	return out


static func _bits(found: int) -> int:
	var n: int = 0
	for bit: int in FIVE:
		n += int(found & (1 << bit) != 0)
	return n


## The next brick to measure, or the next mixed row to lay, or -1.
static func next_bit(found: int, from: int = 0) -> int:
	for bit: int in range(from, FIVE):
		if not found & (1 << bit):
			return bit
	return -1


# --- Words ---------------------------------------------------------------------------

static func line(key: String, more: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if "{" not in words:
		return words
	var d := tune()
	return words.format(more).format({"bricks": SP811.integer(count()), "drawn": SP811.integer(d.drawn_mm),
		"drawn_row": SP811.number(drawn_row(), 0), "typical_row": SP811.number(typical_row(), 0),
		"give": SP811.number(give_mm(), 1),
		"most": SP811.number(most_mm(), 0), "usual": SP811.number(usual_mm(), 1),
		"own": SP811.number(length_mm(sizes("own")), 1),
		"gap_mixed": SP811.integer(d.gap_mm.mixed), "gap_longest": SP811.integer(d.gap_mm.longest)})


static func measured(nth: int) -> String:
	return line("measured", {"nth": SP811.integer(nth + 1), "length": SP811.number(tune().drawn_mm + sizes("own")[nth] / 10.0, 1)})


## The name and length of a row that was tried.
static func row_line(row: int) -> String:
	var off: float = length_mm(sizes(row)) - typical_row()
	return line("row_longer" if off > 0 else "row_shorter", {"name": line("row_" + ROWS[row]),
		"length": SP811.number(length_mm(sizes(row)), 1), "off": SP811.number(absf(off), 1)})


## What Lintel says first on a visit while she waits for the player, or after the quest. "" when she has nothing to add.
static func says(farm: Node) -> String:
	var row: Dictionary = farm.side_state[ID]
	if row.stage == "kept":
		return line("after_" + kept_pick(row))
	return line("way") if row.stage != "" and row.stage != "likely" else ""


## The sign on the bench after the quest.
static func sign_text(pick: String) -> String:
	return line("sign", {"mm": SP811.number(tune().gap_mm.get(pick, drawn_row()), 0)})


## The button at the bench.
static func bench_hint(farm: Node) -> String:
	var row: Dictionary = farm.side_state[ID]
	return line({"asked": "see_measure", "predicted": "see_lay", "laid": "see_answer", "worst": "see_rows",
		"likely": "see_answer", "kept": "see_sorted"}.get(row.stage, "see_bench"))


# --- Rules ---------------------------------------------------------------------------

func stages() -> Array[String]:
	return STAGES


func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["likely", "kept"] else ([] as Array[String])


## What Lintel builds with. A damaged save can say that the quest is over without saying how: then it's the usual row.
static func kept_pick(row: Dictionary) -> String:
	return row.pick if row.pick in PICKS else PICKS[0]


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or farm.is_camping(who) or farm._in_transit.has(who):
		return no
	var with_lintel: bool = stage in ["", "likely"]
	if not _at(farm, who, Hairbreadth.CELLS["lintel" if with_lintel else "bench"]):
		return no
	var row: Dictionary = farm.side_state[ID]
	match stage:
		"":
			return "" if act == "step" and arg == "talk" else no
		"asked", "worst":
			if act == "read":
				return "" if arg < FIVE else no
			if act != "answer" or row.found & ALL != ALL:
				return no
			return _again(row, arg)
		"predicted":
			return "" if act == "step" and arg == "play" else no
		"laid":
			return _again(row, arg) if act == "answer" else no
		"likely":
			return "" if act == "choose" and arg in PICKS else no
	return no


static func _at(farm: Node, who: String, cell: Vector2i) -> bool:
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who, Hairbreadth.ID):
		return false
	var at: Vector3 = walkers.spot(walkers.area_poses(Hairbreadth.ID)[who])
	return at.is_finite() and at.distance_to(WalkArea.get_area(Hairbreadth.ID).cell_to_world(cell)) <= WalkArea.REACH_M + 0.5


## The same wrong answer again gives the same help and costs nothing.
static func _again(row: Dictionary, value: float) -> String:
	return hint(row.stage, value) if row.found & HINT and row.value == value else ""


func step(_farm: Node, row: Dictionary, task: String) -> Dictionary:
	if task == "talk":
		row.stage = "asked"
		return {"row": row, "line": line("thanks")}
	row.found |= 1 << maxi(next_bit(row.found), 0)
	var bricks := lying(row)
	if bricks.size() >= count() or row.found & ALL == ALL:
		row.stage = "laid"
		row.found = 0
	return {"row": row, "line": line("so_far", {"count": SP811.integer(bricks.size()),
		"length": SP811.number(length_mm(bricks), 1), "over": SP811.number(over_mm(bricks), 1)})}


func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if row.stage == "asked":
		return {"row": row, "line": measured(thing)}
	row.value = float(thing)
	return {"row": row, "line": row_line(thing)}


static func hint(stage: String, value: float) -> String:
	var d := tune()
	match stage:
		"asked":
			if value == drawn_row():
				return line("drawing")
			if absf(value - count() * (d.drawn_mm + sizes("own").slice(0, FIVE).max() / 10.0)) <= d.slip_mm:
				return line("longest_only")
			return line("whole" if value < drawn_row() / 2 else "average")
		"laid":
			if is_equal_approx(value, give_mm()):
				return line("one_brick")
			if is_equal_approx(value, over_mm(sizes(0))):
				return line("from_drawing")
			if is_equal_approx(value, most_mm() * 2):
				return line("both_ways")
			return line("whole_row" if value > drawn_row() / 2 else "multiply")
	return line("too_close" if value < usual_mm() else "too_far")


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var want: float = {"asked": typical_row(), "laid": most_mm(), "worst": usual_mm()}[row.stage]
	var slip: float = tune().slip_mm if row.stage == "asked" else tune().slip
	if absf(value - want) > slip + 1e-9:
		return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}
	return {"right": true, "stage": STAGES[STAGES.find(row.stage) + 1], "found": 0,
		"line": line({"asked": "predicted", "laid": "worst", "worst": "tell"}[row.stage])}


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "kept"
	return {"row": row, "line": line("end_" + pick)}


# --- Pages ---------------------------------------------------------------------------

## The page at the bench, or the one with Lintel.
static func card(row: Dictionary, with_lintel: bool = true) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}}
	if with_lintel and not row.stage in ["", "likely", "kept"]:
		page.lines = [line("way")]  # The work is at the bench, out of reach from here.
		return page
	match str(row.stage):
		"":
			page.lines = [line("intro"), line("fine")]
			page.action = &"side_step"
			page.choices["talk"] = line("ask")
		"asked":
			if row.found & ALL == ALL:
				page.lines = [line("question_asked")]
				page.unit = "mm"
			else:
				page.lines = [line("asked")]
				page.action = &"side_read"
				page.choices[next_bit(row.found)] = line("measure")
		"predicted":
			page.lines = [line("predicted")]
		"laid":
			page.lines = [line("laid"), line("each"), line("question_laid")]
			page.unit = "mm"
		"worst":
			_worst(page, row)
		"likely":
			page.lines = [line("likely")] if with_lintel else [line("cancel"), line("root"), line("tell")]
			if with_lintel:
				for pick: String in PICKS:
					page.choices[pick] = line(pick)
		"kept":
			page.lines = [line("end_" + kept_pick(row))] if with_lintel else [line("sorted")]
	page.cost = page.has("unit") or page.get("action") == &"side_answer"
	if page.cost and row.found & HINT:
		page.notice = hint(row.stage, row.value)
	return page


static func _worst(page: Dictionary, row: Dictionary) -> void:
	if row.found & ALL == ALL:
		var off: Array = [sizes("own"), sizes(2), sizes(3), sizes(4)].map(func(bricks: Array[int]) -> String:
			return SP811.number(absf(length_mm(bricks) - typical_row()), 1))
		page.lines = [line("mixed_rows", {"off": ", ".join(off.slice(0, -1)), "last": off[-1]}), line("question_worst")]
		page.action = &"side_answer"
		for mm: float in [most_mm(), give_mm(), usual_mm()]:
			page.choices[mm] = line("about", {"mm": SP811.number(mm, 1)})
		return
	page.lines = [line("dots" if row.found & ALL else "lay_rows")]
	page.action = &"side_read"
	for nth: int in 2:
		if not row.found & (1 << nth):
			page.choices[nth] = line("lay_" + ROWS[nth])
	var mixed: int = next_bit(row.found, 2)
	if mixed > 0:
		page.choices[mixed] = line("lay_mixed")


## The five measured bricks, drawn with the difference much larger than it is, or the dial with a dot for every row.
class Drawing extends Control:
	var row: Dictionary = {}

	func show_row(now: Dictionary) -> void:
		row = now.duplicate()
		custom_minimum_size.y = 112 if row.stage == "asked" else 90
		queue_redraw()

	func _draw() -> void:
		if row.stage in ["", "asked"]:
			_bricks()
		else:
			_dial()

	func _bricks() -> void:
		var bricks := BrickRowQuest.sizes("own").slice(0, FIVE)
		var tall: float = size.y / FIVE
		var drawn: float = size.x * 0.52
		for nth: int in FIVE:
			var known: bool = row.found & (1 << nth) != 0
			var long: float = drawn + (bricks[nth] * size.x * 0.022 if known else 0.0)
			var box := Rect2(8, nth * tall + 2, long, tall - 5)
			var face := StyleBoxFlat.new()
			face.bg_color = HairbreadthArt.size_tint(bricks[nth]) if known else NotebookSticker.PENCIL
			face.set_corner_radius_all(5)
			draw_style_box(face, box)
			if known:
				draw_string(ScopeTheme.body_font(), Vector2(8 + size.x * 0.68, box.end.y + 1),
					SP811.number(BrickRowQuest.tune().drawn_mm + bricks[nth] / 10.0, 1) + " mm", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PaperTheme.INK)
		draw_dashed_line(Vector2(8 + drawn, 0), Vector2(8 + drawn, size.y), PaperTheme.INK, 2, 6)

	func _at(mm: float) -> float:
		return 24 + (mm + 4) / 16.0 * (size.x - 48)

	func _dial() -> void:
		var base: float = 50
		draw_line(Vector2(_at(-4), base), Vector2(_at(12), base), PaperTheme.INK, 3)
		for mm: int in range(-4, 13):
			var up: float = 14 if mm % 4 == 0 else 7
			draw_line(Vector2(_at(mm), base), Vector2(_at(mm), base + up), PaperTheme.INK, 2)
			if mm % 4 == 0:
				draw_string(ScopeTheme.body_font(), Vector2(_at(mm) - 45, base + 38),
					SP811.number(BrickRowQuest.drawn_row() + mm, 0), HORIZONTAL_ALIGNMENT_CENTER, 90, 18, PaperTheme.INK)
		var stacked: Array[float] = []
		for mm: float in BrickRowQuest.dots(row):
			var up: int = stacked.filter(func(other: float) -> bool: return absf(other - mm) < 0.7).size()
			stacked.append(mm)
			var spot := Vector2(_at(mm), base - 14 - up * 21)
			draw_circle(spot, 9, PaperTheme.INK, true, -1, true)
			draw_circle(spot, 7, HairbreadthArt.size_tint((mm / BrickRowQuest.count()) * 10.0), true, -1, true)


class Page extends SideCardUI:
	var drawing: Control = Drawing.new()
	## The stages with a drawing on their page.
	var drawn: Array[String] = ["asked", "worst", "likely"]
	var with_lintel: bool = false

	func _refresh() -> void:
		super()
		if drawing.get_parent() == null:
			_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
			var columns := _lines.get_parent()
			var left := FieldPanel.stack(columns, 6)
			columns.move_child(left, 0)
			left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			left.add_child(drawing)
			_lines.reparent(left)
		drawing.show_row(GameState.side_state[quest])
		var stage: String = GameState.side_state[quest].stage
		drawing.visible = stage in drawn and (not with_lintel or stage == drawn[-1])
		_actions.visible = _actions.get_child_count() > 0
		if _shell.note.text in _said:
			_shell.note.text = ""

	## A row is laid in the open, so the page goes away and leaves its result under the bench.
	func _send(action: StringName, arg: Variant) -> void:
		var trying: bool = action == &"side_read" and GameState.side_state[quest].stage == "worst"
		await super(action, arg)
		if not is_inside_tree() or is_queued_for_deletion():
			return
		if trying and GameState.side_state[quest].found & (1 << int(arg)):
			(get_parent() as WalkAreaScene)._toast(BrickRowQuest.row_line(int(arg)))
			queue_free()
		elif _shell.note.text in _said:
			_shell.note.text = ""


static func open(scene: Node, with_lintel: bool) -> bool:
	if not offered(GameState) or QuestsUI.other_panel_open(scene.get_tree()):
		return false
	var page := Page.new()
	page.quest = ID
	page.with_lintel = with_lintel
	page.describe = card.bind(with_lintel)
	scene.add_child(page)
	return true

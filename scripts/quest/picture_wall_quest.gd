class_name PictureWallQuest
extends SideRules
## Slice 1018: why most bricks from the second press don't fit Dado's picture wall. The player measures five and
## finds the perfect average, then tries bricks in the wall and sees that fewer than half fit. Ten bricks from the
## old press show why: their average is worse, but they are all almost the same length.
## Lengths of single bricks are kept in tenths of a millimeter over the drawing.

const ID := "dados_picture_wall"
const STAGES: Array[String] = ["asked", "trying", "count", "more", "why", "choice", "kept"]
const PICKS: Array[String] = ["sort", "old", "fix"]
## The first five bits of `found`: bricks measured, groups of five tried, or the old press measured.
const FIVE: int = 5
const ALL: int = (1 << FIVE) - 1
const HINT: int = 1 << FIVE
## The groups of five that are tried before the player works out how many bricks the wall takes.
const FIRST: int = 2
## What the player can answer about the two presses, by the number that is sent.
const REASONS: Dictionary[float, String] = {1.0: "alike", 2.0: "closer", 3.0: "shorter"}


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "picture_wall")


static func holes() -> int:
	return int(tune().holes)


# --- Bricks --------------------------------------------------------------------------

## The size of each brick from the "second" press or the "old" one, in the order they are picked up.
static func sizes(press: String) -> Array[int]:
	var out: Array[int] = []
	for size: float in tune()[press]:
		out.append(int(size))
	return out


static func mm(size: float) -> float:
	return float(tune().drawn_mm) + size / 10.0


static func average(of: Array[int]) -> float:
	return mm(float(BrickRowQuest.sum(of)) / maxi(of.size(), 1))


static func fits(size: int) -> bool:
	return absi(size) <= int(tune().give)


static func fitting(of: Array[int]) -> int:
	return of.filter(fits).size()


## The bricks from the second press that have been tried in the wall.
static func tried(row: Dictionary) -> Array[int]:
	var bricks := sizes("second")
	match str(row.stage):
		"", "asked":
			return []
		"trying":
			return bricks.slice(0, BrickRowQuest._bits(row.found) * FIVE)
		"count", "more":
			return bricks.slice(0, FIRST * FIVE)
	return bricks


## How many bricks it takes to fill every opening, going by the ones that were tried first.
static func needed() -> float:
	return float(holes() * FIRST * FIVE) / maxi(fitting(sizes("second").slice(0, FIRST * FIVE)), 1)


# --- Words ---------------------------------------------------------------------------

static func line(key: String, more: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if "{" not in words:
		return words
	var second := sizes("second")
	var old := sizes("old")
	var first := second.slice(0, FIRST * FIVE)
	return words.format(more).format({"holes": SP811.integer(holes()), "drawn": SP811.number(tune().drawn_mm, 0),
		"low": SP811.number(mm(-tune().give), 1), "high": SP811.number(mm(tune().give), 1),
		"average": SP811.number(average(second.slice(0, FIVE)), 1), "old_average": SP811.number(average(old), 1),
		"first": SP811.integer(first.size()), "first_fit": SP811.integer(fitting(first)),
		"each": SP811.number(needed() / holes(), 1), "needed": SP811.number(needed(), 0),
		"all": SP811.integer(second.size()), "all_fit": SP811.integer(fitting(second)),
		"old": SP811.integer(old.size()), "old_fit": SP811.integer(fitting(old))})


static func measured(nth: int) -> String:
	return line("measured", {"nth": SP811.integer(nth + 1), "length": SP811.number(mm(sizes("second")[nth]), 1)})


## What Dado says first on a visit while the bricks wait for the player, or after the quest. "" when there is nothing to add.
static func says(farm: Node) -> String:
	var row: Dictionary = farm.side_state[ID]
	if row.stage == "kept":
		return line("after_" + kept_pick(row))
	return line("way") if row.stage != "" and row.stage != "choice" else ""


## The button at the wall.
static func wall_hint(farm: Node) -> String:
	return line({"asked": "see_measure", "trying": "see_try", "count": "see_answer", "more": "see_try",
		"why": "see_answer", "choice": "see_answer", "kept": "see_full"}.get(farm.side_state[ID].stage, "see_wall"))


# --- Rules ---------------------------------------------------------------------------

func stages() -> Array[String]:
	return STAGES


func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["choice", "kept"] else ([] as Array[String])


## What Dado does now. A damaged save can say that the quest is over without saying how: then it's the usual way.
static func kept_pick(row: Dictionary) -> String:
	return row.pick if row.pick in PICKS else PICKS[0]


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or farm.is_camping(who) or farm._in_transit.has(who):
		return no
	if not BrickRowQuest._at(farm, who, Hairbreadth.CELLS["dado" if stage in ["", "choice"] else "pictures"]):
		return no
	var row: Dictionary = farm.side_state[ID]
	match stage:
		"":
			return "" if act == "step" and arg == "talk" else no
		"asked":
			if act == "read":
				return "" if arg < FIVE else no
			return _again(row, arg) if act == "answer" and row.found & ALL == ALL else no
		"trying", "more":
			return "" if act == "step" and arg == "play" else no
		"count":
			return _again(row, arg) if act == "answer" else no
		"why":
			if act == "read":
				return "" if arg == 0 else no
			return _again(row, arg) if act == "answer" and row.found & 1 and arg in REASONS else no
		"choice":
			return "" if act == "choose" and arg in PICKS else no
	return no


## The same wrong answer again gives the same help and costs nothing.
static func _again(row: Dictionary, value: float) -> String:
	return hint(row.stage, value) if row.found & HINT and row.value == value else ""


func step(_farm: Node, row: Dictionary, task: String) -> Dictionary:
	if task == "talk":
		row.stage = "asked"
		return {"row": row, "line": line("thanks")}
	if row.stage == "more":
		row.stage = "why"
		row.found = 0
		return {"row": row, "line": line("filled")}
	row.found |= 1 << maxi(BrickRowQuest.next_bit(row.found), 0)
	var bricks := tried(row)
	if bricks.size() >= FIRST * FIVE or row.found & ALL == ALL:
		row.stage = "count"
		row.found = 0
	return {"row": row, "line": line("so_far", {"fit": SP811.integer(fitting(bricks)), "count": SP811.integer(bricks.size())})}


func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	return {"row": row, "line": measured(thing) if row.stage == "asked" else line("old_press")}


static func hint(stage: String, value: float) -> String:
	match stage:
		"asked":
			var five := sizes("second").slice(0, FIVE)
			return line("all_five" if absf(value - average(five) * FIVE) <= 1.0 else "average")
		"count":
			if value == holes():
				return line("every_brick")
			if is_equal_approx(value, needed() - FIRST * FIVE):
				return line("the_rest")
			return line("multiply")
	return line("not_" + REASONS.get(value, "closer"))


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var right: bool = absf(value - {"asked": average(sizes("second").slice(0, FIVE)), "count": needed(), "why": 1.0}[row.stage]) <= tune().slip + 1e-9
	if not right:
		return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}
	return {"right": true, "stage": STAGES[STAGES.find(row.stage) + 1], "found": 0,
		"line": line({"asked": "trying", "count": "more", "why": "right"}[row.stage])}


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "kept"
	return {"row": row, "line": line("end_" + pick)}


# --- Pages ---------------------------------------------------------------------------

## The page at the wall, or the one with Dado.
static func card(row: Dictionary, with_dado: bool = true) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}}
	if with_dado and not row.stage in ["", "choice", "kept"]:
		page.lines = [line("way")]  # The work is at the wall, out of reach from here.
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
				page.choices[BrickRowQuest.next_bit(row.found)] = line("measure")
		"trying", "more":
			page.lines = [line(row.stage)]
		"count":
			page.lines = [line("count"), line("question_count")]
			page.unit = line("unit")
		"why":
			if row.found & 1:
				page.lines = [line("both"), line("question_why")]
				page.action = &"side_answer"
				for reason: float in [2.0, 1.0, 3.0]:
					page.choices[reason] = line(REASONS[reason])
			else:
				page.lines = [line("why")]
				page.action = &"side_read"
				page.choices[0] = line("measure_old")
		"choice":
			page.lines = [line("choice")] if with_dado else [line("single"), line("long_row"), line("tell_dado")]
			if with_dado:
				for pick: String in PICKS:
					page.choices[pick] = line(pick)
		"kept":
			page.lines = [line("end_" + kept_pick(row))] if with_dado else [line("full")]
	page.cost = page.has("unit") or page.get("action") == &"side_answer"
	if page.cost and row.found & HINT:
		page.notice = hint(row.stage, row.value)
	return page


## A dot for every brick on a line of lengths. The green band is where a brick fits its opening.
class Drawing extends Control:
	const SIDE: float = 138.0
	## The line ends this far from the drawing, in tenths of a millimeter.
	const ENDS: float = 15.0
	var row: Dictionary = {}

	func show_row(now: Dictionary) -> void:
		row = now.duplicate()
		custom_minimum_size.y = 114
		queue_redraw()

	func _at(size_of: float) -> float:
		return SIDE + (clampf(size_of, -ENDS, ENDS) + ENDS) / (2 * ENDS) * (size.x - SIDE - 24)

	func _draw() -> void:
		var base: float = size.y - 22
		var give: float = PictureWallQuest.tune().give
		draw_rect(Rect2(_at(-give - 0.5), 0, _at(give + 0.5) - _at(-give - 0.5), base), Color(HairbreadthArt.LEAF, 0.35))
		draw_line(Vector2(_at(-ENDS), base), Vector2(_at(ENDS), base), PaperTheme.INK, 2)
		for size_of: int in [-10, 0, 10]:
			draw_line(Vector2(_at(size_of), base - 5), Vector2(_at(size_of), base + 3), PaperTheme.INK, 2)
			_word(Vector2(_at(size_of) - 50, size.y - 2), SP811.number(PictureWallQuest.mm(size_of), 0), HORIZONTAL_ALIGNMENT_CENTER, 100)
		if row.stage == "asked":
			_measured(base)
			return
		_press(PictureWallQuest.sizes("second"), PictureWallQuest.line("second_press"), base * 0.5)
		if row.stage != "why" or row.found & 1:
			_press(PictureWallQuest.sizes("old"), PictureWallQuest.line("old_name"), base)

	func _measured(base: float) -> void:
		var bricks := PictureWallQuest.sizes("second")
		for nth: int in FIVE:
			var y: float = (nth + 0.5) * base / FIVE
			if row.found & (1 << nth):
				_word(Vector2(0, y + 6), SP811.number(PictureWallQuest.mm(bricks[nth]), 1) + " mm")
				_dot(bricks[nth], y)

	func _press(bricks: Array[int], named: String, base: float) -> void:
		var compared: bool = row.stage != "why" or row.found & 1
		_word(Vector2(0, base - (25 if compared else 14)), named)
		if compared:
			_word(Vector2(0, base - 5), PictureWallQuest.line("on_average", {"mm": SP811.number(PictureWallQuest.average(bricks), 1)}))
		var stacked: Dictionary[int, int] = {}
		for size_of: int in bricks:
			_dot(size_of, base - 9 - stacked.get(size_of, 0) * 13)
			stacked[size_of] = stacked.get(size_of, 0) + 1

	func _dot(size_of: int, y: float) -> void:
		draw_circle(Vector2(_at(size_of), y), 6.5, PaperTheme.INK, true, -1, true)
		draw_circle(Vector2(_at(size_of), y), 5, PictureWall.tint(size_of), true, -1, true)

	func _word(at: Vector2, text: String, to: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, wide: float = -1) -> void:
		draw_string(ScopeTheme.body_font(), at, text, to, wide, 18, PaperTheme.INK)


class Page extends BrickRowQuest.Page:
	func _init() -> void:
		drawing.free()
		drawing = Drawing.new()
		drawn = ["asked", "why", "choice"]


static func open(scene: Node, with_dado: bool) -> bool:
	if not offered(GameState) or QuestsUI.other_panel_open(scene.get_tree()):
		return false
	var page := Page.new()
	page.quest = ID
	page.with_lintel = with_dado
	page.describe = card.bind(with_dado)
	scene.add_child(page)
	return true

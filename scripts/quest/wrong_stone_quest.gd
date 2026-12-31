class_name WrongStoneQuest
extends SideRules

const ID: String = "the_wrong_green_stone"
const STAGES: Array[String] = ["asked", "read", "checked", "fixed", "told"]
const PICKS: Array[String] = ["difference", "refund", "swap"]
const ENDINGS: Dictionary = {"difference": "told_difference", "refund": "told_refund", "swap": "told_swap"}
const HINT: int = 1 << 7
# Each stage answers in its own range, so a friend's late press can't count against the next one.
const BROOCH: int = 100
const BLOCK: int = 10
const SALE: int = 1000
static var _lens: bool = false

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

static func tune(key: String) -> Variant:
	return DataManager.get_value(&"side_quests", "wrong_stone/" + key)

static func names() -> Array:
	return tune("names")

static func gem_name(gem: String) -> String:
	return str(Gems.data().gems[gem].name)

static func index(thousandths: int) -> String:
	return SP811.number(thousandths / 1000.0, 3)

static func chet_read(sale: int) -> int:
	return int(tune("sales")[sale].reading)

## Chet's reading with the instrument's error taken off.
static func true_read(sale: int) -> int:
	return chet_read(sale) - int(tune("off"))

## The one stone on the list whose range holds this reading.
static func truth(sale: int) -> String:
	var value: int = true_read(sale)
	for gem: String in names():
		var row: Dictionary = Gems.data().gems[gem]
		if value >= roundi(row.index_low * 1000) and value <= roundi(row.index_high * 1000):
			return gem
	return ""

static func next_sale(row: Dictionary) -> int:
	for sale: int in range(1, tune("sales").size()):
		if not row.found & (1 << sale):
			return sale
	return 0

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["fixed", "told"] else ([] as Array[String])

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if not offered(farm):
		return no
	if stage in ["", "asked"]:
		var far: String = farm.npc_reach_problem("lin", who)
		if far != "":
			return far
	elif farm.place_of(who) != ZonePresence.DOME:
		return line("at_radio")
	var row: Dictionary = farm.side_state[ID]
	var whole: bool = act == "answer" and arg == floorf(arg)
	match stage:
		"":
			return "" if act == "step" and arg == "talk" else no
		"asked":
			if not whole or arg < BROOCH or arg >= BROOCH + names().size():
				return no
		"read":
			if not whole or arg < BLOCK + 1 or arg > BLOCK + 3:
				return no
		"checked":
			if not whole or arg < SALE or int(arg) % SALE >= names().size():
				return no
			var sale: int = int(arg) / SALE
			if sale != next_sale(row):
				return line("settled") if sale < tune("sales").size() and row.found & (1 << sale) else no
		"fixed":
			return "" if act == "choose" and arg in PICKS else no
		_:
			return no
	# The same wrong answer again, perhaps from a friend, costs nothing more.
	if row.found & HINT and row.value == arg:
		return why(stage, arg)
	return ""

static func why(stage: String, value: float) -> String:
	if stage == "read":
		return line("why_low" if value == BLOCK + 2 else "why_unsure").format(block_numbers())
	var sale: int = 0 if stage == "asked" else int(value) / SALE
	var gem: String = names()[int(value) - BROOCH if stage == "asked" else int(value) % SALE]
	var row: Dictionary = Gems.data().gems[gem]
	return line("outside").format({"gem": gem_name(gem), "low": SP811.number(row.index_low, 3),
		"high": SP811.number(row.index_high, 3), "value": index(true_read(sale))})

static func block_numbers() -> Dictionary:
	var glass: int = int(Gems.data().refractometer.glass)
	return {"glass": index(glass), "shown": index(glass + int(tune("off"))), "off": index(int(tune("off")))}

func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": line("lend")}

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var right: bool
	var next: String
	var said: String
	var found: int = row.found & ~HINT
	match row.stage:
		"asked":
			right = names()[int(value) - BROOCH] == truth(0)
			next = "read"
			said = line("named") + "\n" + line("after")
		"read":
			right = value == BLOCK + 1
			next = "checked"
			said = line("checked").format(block_numbers())
		"checked":
			var sale: int = int(value) / SALE
			right = names()[int(value) % SALE] == truth(sale)
			found |= 1 << sale
			var more: bool = next_sale({"found": found}) != 0
			next = "checked" if more else "fixed"
			said = done_line(sale) if more else line("corrected")
		_:
			return {}
	if not right:
		return {"right": false, "line": "", "hint": why(row.stage, value), "hint_bit": HINT}
	return {"right": true, "stage": next, "found": found, "line": said}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "told"
	return {"row": row, "line": line(ENDINGS[pick])}

static func done_line(sale: int) -> String:
	return line("done").format({"buyer": line(tune("sales")[sale].buyer), "true": index(true_read(sale)),
		"gem": gem_name(truth(sale)).to_lower()})

## A stone and the readings it can give, for its answer button.
static func _range(gem: String) -> String:
	var row: Dictionary = Gems.data().gems[gem]
	return line("range").format({"gem": gem_name(gem), "low": SP811.number(row.index_low, 3),
		"high": SP811.number(row.index_high, 3)})

## `from` is the scene the page opened over. Without it there is no way back to ordinary talk.
## `with_lin` is true on the page opened by talking to Dr. Lin. It never turns into the radio's page.
static func card(row: Dictionary, from: Node = null, with_lin: bool = false) -> Dictionary:
	var lines: Array[String] = []
	var extra: Dictionary = {}
	var choices: Dictionary = {}
	var page: Dictionary = {"title": line("title"), "lines": lines, "again": line("again"),
		"choices": choices, "extra": extra, "picture": ""}
	var sale: int = -1
	var to_radio: bool = with_lin and row.stage in ["read", "checked", "fixed"]
	match "to_radio" if to_radio else str(row.stage):
		"to_radio":
			lines.append(line("named"))
			if row.stage == "read":
				lines.append(line("after"))
			lines.append(line("at_radio"))
		"":
			lines.append(line("intro"))
			page.action = &"side_step"
			choices["talk"] = line("ask")
		"asked":
			sale = 0
			lines.append_array([line("lend"), line("reading").format({"value": index(true_read(0))})])
			lines.append(line("which"))
			page.action = &"side_answer"
			for i: int in names().size():
				choices[float(BROOCH + i)] = _range(names()[i])
		"read":
			var numbers: Dictionary = block_numbers()
			lines.append_array([line("named"), line("block").format(numbers), line("chet_block"), line("off_question")])
			page.action = &"side_answer"
			var captions: Array[String] = [line("high"), line("low"), line("unsure")]
			for i: int in captions.size():
				choices[float(BLOCK + 1 + i)] = captions[i].format(numbers)
		"checked":
			sale = next_sale(row)
			lines.append(line("example").format({"read": index(chet_read(0)), "off": block_numbers().off,
				"true": index(true_read(0))}))
			for i: int in range(1, sale):
				lines.append(done_line(i))
			var entry: Dictionary = tune("sales")[sale]
			lines.append(line("sale").format({"buyer": line(entry.buyer), "read": index(chet_read(sale)),
				"sold": gem_name(entry.sold).to_lower()}))
			page.action = &"side_answer"
			for i: int in names().size():
				choices[float(SALE * sale + i)] = _range(names()[i])
		"fixed":
			lines.append_array([line("corrected"), line("make_right")])
			for pick: String in PICKS:
				choices[pick] = line(pick)
		"told":
			lines.append_array([line(ENDINGS[row.pick]), line("closing")])
	if row.found & HINT and not to_radio:
		lines.append(why(row.stage, row.value))
	if sale >= 0:
		extra[line("lens")] = func(_page: Node) -> void: _lens = not _lens
		if _lens:
			page.picture = Gems.CUT_PICTURE % truth(sale)
	if from != null and row.stage != "told":
		extra[line("other_lin" if with_lin else "other_chet")] = _leave.bind(from, with_lin)
	return page

static func _leave(page: Node, from: Node, lin: bool) -> void:
	page.tree_exited.connect(_talk.bind(from, lin), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	page.queue_free()

# `from` stays untyped: a room freed with its page cannot be passed to a Node.
static func _talk(from: Variant, lin: bool) -> void:
	if not is_instance_valid(from):
		return
	if lin:
		ConversationUI.open_for(from, "lin")
	elif not CertaintyUI.open_for(from):
		ChetRadioUI.open_for(from)

static func _open(from: Node, with_lin: bool) -> bool:
	_lens = false
	SideCardUI.open_for(from, ID, card.bind(from, with_lin))
	return true

## Dr. Lin brings out the brooch. False when she has ordinary things to say.
static func open_lin(from: Node) -> bool:
	if not offered(GameState) or GameState.side_state[ID].stage not in ["", "asked"] \
			or GameState.npc_reach_problem("lin", GameState.local_player_id) != "":
		return false
	return _open(from, true)

static func open_radio(from: Node) -> bool:
	if not offered(GameState) or GameState.side_state[ID].stage not in ["read", "checked", "fixed"]:
		return false
	return _open(from, false)

class_name TuneQuest
extends SideRules

const ID: String = "nana_says_its_in_tune"
const STAGES: Array[String] = ["heard", "apart", "one", "two", "three", "played"]
const LENGTHS: Array[float] = [0.500, 0.400, 0.375, 0.300, 0.250]
const ERRORS: Array[float] = [1.6, 1.0, 1.2]
const SPOON_MM: float = 1.5
const HINT: int = 1 << 7
const SECONDS: int = 5
static var _last_farm: int
static var _last_ms: int
static var _last_who: String
var _sender: String

func stages() -> Array[String]:
	return STAGES

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

static func low(farm: Node, pair: int) -> bool:
	var coin: int = SideCase.seeded(farm, ID, mini(pair, 1)).randi_range(0, 1)
	return coin == int(pair == 2)

static func note(length_m: float) -> float:
	return SingingCave.SOUND_MPS / (4.0 * length_m)

static func twin(pair: int, below: bool) -> float:
	var pitch: float = note(LENGTHS[pair]) + (-ERRORS[pair] if below else ERRORS[pair])
	return SingingCave.SOUND_MPS / (4.0 * pitch)

static func wet_rate(pair: int, below: bool) -> float:
	return absf(note(twin(pair, below) - SPOON_MM / 1000.0) - note(LENGTHS[pair]))

static func swell(rate: float, seconds: float) -> float:
	return 0.5 - 0.5 * cos(TAU * rate * seconds)

static func heard(row: Dictionary) -> bool:
	return bool(row.found & (1 << STAGES.find(row.stage)))

static func at_chair(farm: Node, who: String) -> bool:
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	return farm.place_of(who) == ZonePresence.FARM and not farm._walkers().is_in_area(who) \
		and not farm._walkers().is_riding(who) and foot.distance_to(EchoCase.NANA_AT) <= EchoCase.REACH_M

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if not farm.quest_state.has(ID) or QuestEngine.is_done(farm, ID) or not QuestEngine.is_done(farm, GalleryQuests.ID):
		return no
	# A friend can have advanced the pair and even taken the next reading already.
	if act == "answer" and _last_farm == farm.get_instance_id() and who != _last_who \
			and Time.get_ticks_msec() - _last_ms < GalleryQuests.TOGETHER_MS:
		return line("together")
	if stage == "":
		return "" if act == "step" and arg == "talk" and at_chair(farm, who) else no
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who, LowerGallery.ID):
		return no
	var at: Vector3 = walkers.spot(walkers.area_poses(LowerGallery.ID)[who])
	var tubes: Vector3 = WalkArea.get_area(LowerGallery.ID).cell_to_world(LowerGallery.CELLS.tubes)
	if not at.is_finite() or at.distance_to(tubes) > WalkArea.REACH_M + 0.5:
		return no
	if stage == "three":
		return "" if act == "step" and arg == "play" else no
	var bit: int = STAGES.find(stage)
	if bit not in range(4):
		return no
	if act == "read":
		return "" if arg == bit else no
	if act != "answer" or not is_finite(arg) or arg < 0 or arg > 100 or (bit > 0 and arg not in [1.0, 2.0]):
		return no
	var row: Dictionary = farm.side_state[ID]
	if not heard(row):
		return line("first" if bit == 0 else "missing")
	if row.found & HINT and row.value == arg:
		return hint(farm, bit, arg)
	_sender = who
	return ""

func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	row.stage = "heard" if action == "talk" else "played"
	return {"row": row, "line": line(row.stage)}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	return {"row": row, "line": line("count" if thing == 0 else "spoon")}

static func hint(farm: Node, bit: int, value: float) -> String:
	if bit == 0:
		return line("five" if value >= 7 and value <= 9 else "hint")
	return line("slow" if low(farm, bit - 1) else "fast")

static func success(farm: Node, bit: int) -> String:
	if bit == 0:
		return line("right").format({"rate": SP811.number(ERRORS[0], 1)})
	var pair: int = bit - 1
	var mm: float = absf(twin(pair, low(farm, pair)) - LENGTHS[pair]) * 1000.0
	return line("still").format({"mm": SP811.number(mm, 1)})

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()
	_last_who = _sender
	var bit: int = STAGES.find(row.stage)
	var right: bool = value >= 1.4 and value <= 1.8 if bit == 0 else value == (1 if low(farm, bit - 1) else 2)
	if not right:
		return {"right": false, "line": "", "hint": hint(farm, bit, value), "hint_bit": HINT}
	return {"right": true, "stage": STAGES[bit + 1], "found": row.found & ~HINT, "line": success(farm, bit)}

static func card(row: Dictionary, farm: Node = GameState) -> Dictionary:
	var lines: Array[String] = []
	var page: Dictionary = {"title": line("title"), "lines": lines, "again": line("top")}
	var bit: int = STAGES.find(row.stage)
	if bit < 0:
		return page
	if bit == 5:
		lines.assign([line("radio"), line("played"), line("after")])
		return page
	if bit > 0:
		lines.append(success(farm, bit - 1))
	if bit == 4:
		lines.append(line("agree"))
		page.action = &"side_step"
		page.choices = {"play": line("play")}
		return page
	if bit > 0 or heard(row):
		page.again = line("again")
	if bit == 1 and not heard(row):
		lines.append(line("radio"))
		lines.append(line("sharp"))
	elif bit == 2 and not heard(row):
		lines.append(line("more"))
	if not heard(row):
		if bit == 0:
			lines.append(line("first"))
		page.action = &"side_read"
		page.choices = {bit: line("listen" if bit == 0 else "pour")}
	else:
		lines.append(line("count" if bit == 0 else "spoon"))
		lines.append(line("question" if bit == 0 else "what"))
		lines.append(hint(farm, bit, row.value) if row.found & HINT else GalleryQuests.line("hour"))
		if bit == 0:
			page.unit = ""
		else:
			page.action = &"side_answer"
			page.choices = {1.0: line("keep"), 2.0: line("tip")}
	return page

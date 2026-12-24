class_name YardQuests
extends SideRules
## The Test Yard's side quests. "A Small Cloud Follows You Home": the oven's thermometer runs a
## minute behind. Every right answer is worked out from the numbers below.

const ID: String = "a_small_cloud"
const COLD_C: float = 20.0
const HOT_C: float = 100.0
## How much of the way a thermometer has come after one time constant, and how long that takes.
const PART: float = 0.632
const LAG_S: float = 60.0
const DIPPED_C: float = COLD_C + PART * (HOT_C - COLD_C)
const CLIMB_C: float = 0.5  ## Each second.
const BEHIND_C: float = CLIMB_C * LAG_S
const CLOUD_C: float = 180.0
const OPEN_AT_C: float = CLOUD_C - BEHIND_C
const BEHIND_NEAR_C: float = 2.0
const OPEN_NEAR_C: float = 3.0

const STAGES: Array[String] = ["asked", "loose", "timed", "lagged", "baked", "settled"]
const OPTIONS: Array[String] = ["yard", "dome"]
const PLATE: int = 0
const DIP: int = 1

# Two friends can answer before either has read the other's reply: only the first one counts.
const TOGETHER_MS: int = 1000
static var _last_farm: int = 0
static var _last_ms: int = -TOGETHER_MS


static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))


static func row_now() -> Dictionary:
	return GameState.side_state[ID]


## [PLACEHOLDER] The game has no weekdays: every seventh day is a Tuesday.
static func tuesday() -> bool:
	return GameClock.get_day_index() % 7 == 1


## Whether Tibby has pinned the eighth card, about the weather.
static func sorry_card() -> bool:
	return row_now().stage in ["baked", "settled"]


# --- The rules -------------------------------------------------------------------------

func stages() -> Array[String]:
	return STAGES


func picks(stage: String) -> Array[String]:
	if stage in ["baked", "settled"]:
		return OPTIONS
	return []


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	var again: bool = act == "choose" and stage == "settled"
	if not farm.quest_state.has(ID) or (QuestEngine.is_done(farm, ID) and not again):
		return no
	var room: String = MaybeYard.ID
	var cell := Vector2i(-1, -1)
	if stage == "" and act == "step" and arg == "talk":
		room = MaybeShed.ID
		cell = MaybeRoom.CELLS.tibby
	elif stage == "loose" and act == "read" and arg == DIP:
		cell = MaybeYard.CELLS.dip_baths
	elif (stage == "asked" and act == "step" and arg == "open") or (stage == "loose" and act == "read" and arg == PLATE) \
			or (stage in ["timed", "lagged"] and act == "answer") or (stage in ["baked", "settled"] and act == "choose" and arg in OPTIONS):
		cell = MaybeYard.CELLS.cloud_oven
	if cell.x < 0 or not farm._walkers().is_in_area(who, room):
		return no
	var pose: Array = farm._walkers().in_area[who].pose
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(cell)
	if Vector2(pose[0], pose[2]).distance_to(Vector2(at.x, at.z)) > WalkArea.REACH_M + 0.5:
		return no
	if act == "answer" and _last_farm == farm.get_instance_id() and Time.get_ticks_msec() - _last_ms < TOGETHER_MS \
			and farm.side_state[ID].by != who:
		return line("together")
	if act == "answer" and _unkept(stage, arg):
		return hint(stage, arg)
	return ""


## The book keeps one number. It can't tell a slip of 0 from no answer, or a second "30" from the
## right one before it, so their hints would be gone when the card opens again: they are free.
static func _unkept(stage: String, value: float) -> bool:
	return value == 0.0 or (stage == "lagged" and _near(value, BEHIND_C, BEHIND_NEAR_C))


func step(_farm: Node, row: Dictionary, what: String) -> Dictionary:
	row.stage = "asked" if what == "talk" else "loose"
	return {"row": row, "line": line("tibby" if what == "talk" else "loose")}


static func reading(thing: int) -> String:
	if thing == PLATE:
		return line("plate") % [CLIMB_C, CLOUD_C]
	return line("dip") % [DIPPED_C, LAG_S, PART * 100.0]


func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if row.found == 3:
		row.stage = "timed"
	return {"row": row, "line": reading(thing)}


## The first right answer opens the next question, so a friend's late one must not be judged by that.
func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()
	if row.stage == "timed" and _near(value, BEHIND_C, BEHIND_NEAR_C):
		return {"right": true, "stage": "lagged", "line": line("behind")}
	if row.stage == "lagged" and _near(value, OPEN_AT_C, OPEN_NEAR_C):
		return {"right": true, "stage": "baked", "line": line("baked")}
	return {"right": false, "line": "", "hint": hint(row.stage, value)}


static func _near(value: float, wanted: float, by: float) -> bool:
	return value >= wanted - by and value <= wanted + by


static func hint(stage: String, value: float) -> String:
	if stage == "timed":
		if _near(value, LAG_S / CLIMB_C, BEHIND_NEAR_C):
			return line("divided")
		return line("seconds" if _near(value, LAG_S, BEHIND_NEAR_C) else "climb")
	if _near(value, CLOUD_C, OPEN_NEAR_C):
		return line("thunder") % [CLOUD_C, CLOUD_C + BEHIND_C]
	return line("added") if _near(value, CLOUD_C + BEHIND_C, OPEN_NEAR_C) else line("really") % CLOUD_C


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "settled"
	return {"row": row, "line": line("said/" + pick)}


static func card(row: Dictionary) -> Dictionary:
	var lines: Array[String] = []
	for thing: int in [PLATE, DIP]:
		if row.found & (1 << thing):
			lines.append(reading(thing))
	var page: Dictionary = {"title": line("title"), "lines": lines}
	if row.stage in ["timed", "lagged"]:
		page.unit = "°C"
		if row.stage == "lagged":
			lines.append(line("known") % BEHIND_C)
		lines.append(line("ask/" + row.stage))
		# A paid hint is still there when the card opens again.
		if not _unkept(row.stage, row.value):
			lines.append(hint(row.stage, row.value))
	elif row.stage in ["baked", "settled"]:
		lines.append(line("ask/baked") if row.pick == "" else line("said/" + row.pick))
		page.choices = {"yard": line("yard"), "dome": line("dome")}
	return page


# --- What a press does -------------------------------------------------------------------

## What the oven or the baths do now: a key of "spots" in the words, or "" for their old line.
static func spot_act(spot: String) -> String:
	var row: Dictionary = row_now()
	if spot == "cloud_oven":
		match row.stage:
			"asked": return "open"
			"loose": return "plate"
			"timed", "lagged", "baked": return "card"
			"settled": return "card" if GameClock.elapsed_days < row.wait_until else ""
	elif spot == "dip_baths" and row.stage == "loose" and not row.found & (1 << DIP):
		return "dip"
	return ""


static func use_spot(scene: WalkAreaScene, spot: String) -> void:
	match spot_act(spot):
		"open": await send(scene, &"side_step", "open")
		"plate": await send(scene, &"side_read", PLATE)
		"card": SideCardUI.open_for(scene, ID, card)
		"dip": await DipTest.of(scene).press()
		_: scene._toast(MaybeYard.LINES[spot])


## Tibby tells about the cloud once, and then talks as always.
static func talk(scene: WalkAreaScene, who: String) -> void:
	if GameState.quest_state.has(ID) and row_now().stage == "":
		await send(scene, &"side_step", "talk")
	else:
		NpcTalk.talk(scene, who)


## One request at a time: a second press would put "You can't do that" over the answer.
static func send(scene: WalkAreaScene, action: StringName, arg: Variant) -> void:
	if scene.has_meta(&"yard_asking"):
		return
	scene.set_meta(&"yard_asking", true)
	var answer: Variant = await FarmCommands.request(action, [ID, arg])
	if is_instance_valid(scene) and scene.is_inside_tree():
		scene.remove_meta(&"yard_asking")
		scene._toast(WellUI.said_by(answer))


## The hints of the oven and the baths say what a press does now.
static func freshen(scene: WalkAreaScene) -> void:
	for spot: String in ["cloud_oven", "dip_baths"]:
		var held: Array = scene._interactions.get("maybe_yard:" + spot, [])
		if held.is_empty():
			continue
		var act: String = spot_act(spot)
		if act == "dip":
			act = DipTest.of(scene).hint_key()
		var words: String = MaybeYard.NAMES[spot] if act == "" else line("spots/" + act)
		var said: String = "[%s] %s" % [Controls.prompt(&"interact"), words]
		if held[1].hint != said:
			held[1].hint = said
			scene._hint_dirty = true


## The yard's one hint line: a phone message waits until no page and no answer is up.
class PhoneLine extends Node:
	var scene: WalkAreaScene
	var waiting: Array[String] = []

	func _ready() -> void:
		GameState.phone_message.connect(_keep)

	func _keep(text: String) -> void:
		waiting.append(text)

	func _process(_delta: float) -> void:
		if not waiting.is_empty() and scene._toast_left <= 0.0 and not QuestsUI.other_panel_open(get_tree()):
			scene._toast(waiting.pop_front())

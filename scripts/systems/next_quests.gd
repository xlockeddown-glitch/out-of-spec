class_name NextQuests
extends RefCounted
## The next level is read from the shared farm. Personal quests use the reader's book.
## Keep the preview on the live farm so phone refreshes do not scan the quest table.

const CACHE: StringName = &"_next_quests"

var _table: Dictionary
var _table_size: int = -1
var _level: int = 0
var _day: int = 0
var _present: Array[String] = []
var _answers: Dictionary[String, Dictionary] = {}


static func lines(farm: Node, who: String) -> Dictionary:
	if not farm.has_meta(CACHE):
		var preview := NextQuests.new()
		farm.set_meta(CACHE, preview)
		farm.farm_loaded.connect(preview._clear)
		farm.quests_changed.connect(preview._clear)
		farm.credibility_changed.connect(preview._clear.unbind(1))
		farm.skill_leveled.connect(preview._clear.unbind(3))
		farm.npc_moods_changed.connect(preview._clear)
	var cache: NextQuests = farm.get_meta(CACHE)
	var table: Dictionary = DataManager._section_index(QuestEngine.TABLE, QuestEngine.SECTION)
	var level: int = farm.lab_level()
	var day: int = GameClock.get_day_index()
	var present: Array[String] = farm.players_present()
	if level != cache._level or day != cache._day or present != cache._present or not is_same(table, cache._table) or table.size() != cache._table_size:
		cache._level = level
		cache._day = day
		cache._present = present
		cache._table = table
		cache._table_size = table.size()
		cache._clear()
	if not cache._answers.has(who):
		cache._answers[who] = _read(farm, who, level)
	return cache._answers[who].duplicate()


func _clear() -> void:
	_answers.clear()


static func _read(farm: Node, who: String, level: int) -> Dictionary:
	var present: Array[String] = farm.players_present()
	var alone: Array[String] = [who]
	var own_book: Dictionary = farm.player_quest_state.get(who, {})
	var next: int = 0
	var finish: String = ""
	var unopened: bool = false
	var coming: bool = false
	for quest: Dictionary in QuestEngine.quests():
		var personal: bool = quest.get("scope") == QuestEngine.SCOPE_PLAYER
		var book: Dictionary = own_book if personal else farm.quest_state
		if book.has(str(quest.id)) or not _listed(quest):
			continue
		var gates: Dictionary = quest.get("gates", {})
		var options: Array = quest.get(QuestEngine.ANY_GATE, [{}])
		var offer: Dictionary = quest.get("offer", {})
		if QuestEngine.offer_lapsed(offer, farm.quest_state):
			continue
		unopened = true
		var players: Array[String] = alone if personal else present
		var owner: String = who if personal else ""
		if quest.get("kind") == "first" or QuestQueue.waits(farm, quest) or not QuestEngine.offer_holds(farm, offer, players, owner):
			continue
		if QuestEngine.gates_hold(farm, gates, players, owner) and QuestEngine.any_gate_holds(farm, quest, players, owner):
			# Open already, but a morning has still to bring it (the queue, the first week). A giver
			# with a story under way brings the next one only after that, so that one doesn't count.
			coming = coming or personal or not QuestEngine.giver_is_busy(farm, quest, book, players)
			continue
		var missing: Array[String] = []
		if not _other_gates(farm, gates, players, owner, missing):
			continue
		var required: int = _lab_part(farm, gates)
		for option: Dictionary in options:
			if _secret(option):
				continue
			var blockers: Array[String] = missing.duplicate()
			if not _other_gates(farm, option, players, owner, blockers):
				continue
			var need: int = maxi(required, _lab_part(farm, option))
			if blockers.is_empty() and need > level and (next == 0 or need < next):
				next = need
			elif finish == "" and need <= level and blockers.size() == 1:
				finish = _open_title(farm, owner, blockers[0])
	if coming:
		return _words("coming", "mornings")
	if next > 0:
		return _words("at_level", "your_level", {"level": SP811.integer(next), "now": SP811.integer(level)})
	if finish != "":
		return _words("finish", "", {"quest": finish})
	if unopened:
		return _words("waiting")
	return _words("every", "morning")


static func _words(key: String, why: String = "", fields: Dictionary = {}) -> Dictionary:
	var copy: Dictionary = DataManager.get_value(&"within_reach", "next_quests", {})
	return {"text": str(copy.get(key, "")).format(fields), "why": str(copy.get(why, "")).format(fields)}


static func _listed(quest: Dictionary) -> bool:
	if QuestEngine.is_daily(quest) or quest.get("hidden", false) or not QuestEngine.is_sound(quest):
		return false
	var options: Array = quest.get(QuestEngine.ANY_GATE, [{}])
	return not _secret(quest.get("gates", {})) and not options.all(_secret)


static func _secret(gates: Dictionary) -> bool:
	if not gates.has("lab_gate"):
		return false
	var gate: Dictionary = DataManager.get_record(&"skills", StringName(gates.get("lab_gate", "")), "lab_gates")
	return gate.get("next") == "something new"


static func _lab_part(farm: Node, gates: Dictionary) -> int:
	var need: int = int(gates.get("lab_level", 0))
	var gate: String = str(gates.get("lab_gate", ""))
	if gate != "" and gate not in farm.lab_gates_kept:
		need = maxi(need, farm.lab_gate_level(gate))
	return need


## Check everything except lab level. Record unmet quest prerequisites so the
## preview can name a single open quest when finishing it will clear the gate.
static func _other_gates(farm: Node, gates: Dictionary, players: Array[String], owner: String, missing: Array[String]) -> bool:
	var other: Dictionary = gates.duplicate()
	other.erase("lab_level")
	other.erase("lab_gate")
	other.erase("quest_done")
	if not QuestEngine.gates_hold(farm, other, players, owner):
		return false
	var done: Variant = gates.get("quest_done", [])
	for value: Variant in (done if done is Array else [done]):
		var id: String = str(value)
		if id not in missing and not QuestEngine.gates_hold(farm, {"quest_done": id}, players, owner):
			missing.append(id)
	return true


static func _open_title(farm: Node, owner: String, id: String) -> String:
	var quest: Dictionary = DataManager.get_record(QuestEngine.TABLE, id, QuestEngine.SECTION)
	if quest.is_empty() or not _listed(quest):
		return ""
	var personal: bool = quest.get("scope") == QuestEngine.SCOPE_PLAYER
	if personal and owner == "":
		return ""
	var book: Dictionary = farm.player_quest_state.get(owner, {}) if personal else farm.quest_state
	var entry: Dictionary = book.get(id, {})
	if entry.get("done") != -1 or not entry.get("steps_done") is Array or QuestLog.open_step(quest, entry).is_empty():
		return ""
	return str(quest.title)

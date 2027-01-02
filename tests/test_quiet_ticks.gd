extends RefCounted
## What the farm does many times a second over and over: the tanks tell the screens only when they show
## something new, and a quest of the loaded data is checked for mistakes once.

const Tanks: GDScript = preload("res://tests/test_guest_tanks.gd")
const Quests: GDScript = preload("res://tests/test_quests.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
## The first stands a hygrometer 18 % off, the second only 4 %.
const HARDY: String = "banded_regolith_runner"
const TENDER: String = "crystal_weaver"
const TICKS: int = 600


## Runs `body` on a farm where both tarantulas are caught, with the number of enclosures_changed heard.
func _webbing(body: Callable) -> String:
	return Tanks.new()._with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		for species: String in [HARDY, TENDER]:
			if not farm.catch_species(species):
				return "%s was not caught." % species
		farm.hygrometer.error = 0.0
		farm._tick_enclosures(farm.tank_molt_days(HARDY) * 0.301)
		var heard: Array[int] = [0]
		farm.enclosures_changed.connect(func() -> void: heard[0] += 1)
		return body.call(farm, heard))


func test_webbing_inside_one_percent_says_nothing() -> String:
	return _webbing(func(farm: GameStateScript, heard: Array[int]) -> String:
		var step: float = farm.tank_molt_days(HARDY) * 0.0001 / TICKS
		var want: float = farm.enclosures[HARDY]["molt_progress"]
		for i: int in TICKS:
			farm._tick_enclosures(step)
			want = minf(1.0, want + step * SpiderCare.pace(farm, HARDY) / farm.tank_molt_days(HARDY))
		if heard[0] > 1:
			return "%d small ticks told the screens %d times." % [TICKS, heard[0]]
		return "" if farm.enclosures[HARDY]["molt_progress"] == want else "The webbing itself must go on every tick.")


func test_a_new_percent_a_wait_and_a_spool_are_told_once() -> String:
	return _webbing(func(farm: GameStateScript, heard: Array[int]) -> String:
		var day: float = farm.tank_molt_days(HARDY)
		farm._tick_enclosures(0.0)
		heard[0] = 0
		var before: String = farm.enclosure_text(HARDY)
		farm._tick_enclosures(day * 0.0102)
		if farm.enclosure_text(HARDY) == before or heard[0] != 1:
			return "A new percent was told %d times." % heard[0]
		# One waits and the other goes on.
		farm.hygrometer.max_error = 50.0
		farm.hygrometer.error = 10.0
		for i: int in 20:
			farm._tick_enclosures(0.0)
		if farm.enclosure_pause_reason(TENDER) == "" or farm.enclosure_pause_reason(HARDY) != "" or heard[0] != 2:
			return "A tank that waits was told %d times." % (heard[0] - 1)
		# The last tank pauses, then the first starts up again.
		farm.hygrometer.error = 50.0
		for i: int in 20:
			farm._tick_enclosures(0.0)
		if heard[0] != 3:
			return "The last tank pausing was told %d times." % (heard[0] - 2)
		farm.hygrometer.error = 0.0
		for i: int in 20:
			farm._tick_enclosures(0.0)
		if heard[0] != 4:
			return "Webbing again was told %d times." % (heard[0] - 3)
		farm._tick_enclosures(day * 2.0)
		if not farm.is_enclosure_spool_ready(HARDY) or heard[0] != 5:
			return "A ready spool was told %d times." % (heard[0] - 4)
		return "")


func test_all_tanks_pausing_together_send_one_message() -> String:
	return _webbing(func(farm: GameStateScript, heard: Array[int]) -> String:
		farm.hygrometer.max_error = 50.0
		var before: int = farm.phone_count
		for pause: int in [1, 2]:
			farm.hygrometer.error = 50.0
			for tick: int in 20:
				farm._tick_enclosures(0.0)
			if farm.phone_count != before + pause or heard[0] != 1 or not farm.phone_log[-1].contains("stopped spinning silk"):
				return "Expected one message and one refresh per pause."
			farm.hygrometer.error = 0.0
			farm._tick_enclosures(0.0)
			heard[0] = 0
		# A spool is ready when the other tank pauses. Once it is taken, all of them are paused.
		farm.enclosures[HARDY]["molt_stage"] = farm.MoltStage.MOLTED
		farm.hygrometer.error = 50.0
		farm._tick_enclosures(0.0)
		if farm.phone_count != before + 2 or heard[0] != 1:
			return "With a spool ready the pause should only refresh the page."
		farm.enclosures[HARDY]["molt_stage"] = 0
		for tick: int in 20:
			farm._tick_enclosures(0.0)
		if farm.phone_count != before + 3:
			return "Every tank is paused now, and there were %d messages." % (farm.phone_count - before - 2)
		# A farm that loads with its tanks paused says nothing new, also when this one was spinning.
		var saved: Dictionary = farm.farm_to_dict()
		farm.hygrometer.error = 0.0
		farm._tick_enclosures(0.0)
		if farm.enclosure_pause_reason(HARDY) != "":
			return "The tanks should be spinning again."
		var why: String = farm.farm_from_dict(saved)
		var loaded: int = farm.phone_count
		farm._tick_enclosures(0.0)
		if why != "" or farm.enclosure_pause_reason(HARDY) == "" or farm.phone_count != loaded:
			return "Loading sent the message again. %s" % why
		return "")


func test_every_thread_of_the_web_is_told() -> String:
	return _webbing(func(farm: GameStateScript, _heard: Array[int]) -> String:
		var shown: Array[int] = [TankSilk.spun(farm.enclosures[HARDY]["molt_progress"])]
		farm.enclosures_changed.connect(func() -> void: shown[0] = TankSilk.spun(farm.enclosures[HARDY]["molt_progress"]))
		for i: int in 1000:
			farm._tick_enclosures(farm.tank_molt_days(HARDY) * 0.0007)
			var spun: int = TankSilk.spun(farm.enclosures[HARDY]["molt_progress"])
			if shown[0] != spun:
				return "The web has %d threads and the tank was told of %d." % [spun, shown[0]]
		return "")


func test_a_quest_of_the_loaded_data_is_checked_once() -> String:
	var quests: RefCounted = Quests.new()
	var quest: Dictionary = quests._quest("quiet_one", [quests._credits_step(100)])
	return quests._run(func(farm: GameStateScript) -> String:
		var present: Array[String] = [HOST]
		farm.credits = 0
		QuestEngine.update(farm, present)
		if not farm.quest_state.has("quiet_one"):
			return "The quest must be offered: %s" % [farm.quest_state]
		# Broken where it lies, which the game never does, so that a second check would show.
		quest["zone"] = "nowhere"
		farm.credits = 1000
		QuestEngine.update(farm, present)
		if int(farm.quest_state["quiet_one"].get("done", -1)) < 0:
			return "The same quest was checked a second time."
		# The same id with other data is another quest, and so is one in another table.
		if QuestEngine.is_sound(quest.duplicate(true)):
			return "A changed copy must be checked."
		DataManager._records[&"quests"]["quests"] = {&"quiet_one": quest}
		if QuestEngine.is_sound(quest):
			return "A quest in a table just loaded must be checked."
		quest.erase("zone")
		return "" if QuestEngine.is_sound(quest) else "A quest put right must be taken up again.", [quest])


func test_every_shipped_quest_is_sound() -> String:
	for look: int in 2:
		for quest: Dictionary in QuestEngine.quests():
			if QuestEngine.is_sound(quest) != (QuestEngine.data_problem(quest) == ""):
				return "%s: the two checks differ." % quest["id"]
	return ""

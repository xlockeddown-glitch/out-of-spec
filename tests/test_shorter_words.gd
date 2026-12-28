extends RefCounted
## Shorter words: what a look at a thing says reads at a glance, with a warning first; a quest step
## is one plain instruction; and what somebody says fits a bubble.

const GameStateScript := preload("res://scripts/autoload/GameState.gd")
const CARD_MAX: int = 140
const CARD_LINES: int = 2
const CARD_WIDTH: float = 1280.0
const STEP_MAX: int = 90
const BEAT_MAX: int = 160
const DAY: int = 1234
const PLOTS: int = 27
## As tools/check_copy_and_ui.py has them.
const BEAT_KEYS: Array[String] = ["lines", "friend_lines", "memory_lines", "opening", "closing", "offer_line", "line", "say", "says",
	"said", "speech", "reply", "replies", "thanks", "shrug", "wrong", "dishes", "leaving_line", "phone", "errand_lines"]
const MARK: String = "[PLACEHOLDER] "


func _farm(body: Callable) -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.reset_credibility()
	farm.credits = 1000000
	farm.get_sensor(farm.SOIL_PROBE_ID).error = 0.0
	farm.get_sensor(farm.SOIL_PROBE_ID).cal_due_day = DAY + 5
	var clock: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 9.0)
	var out: Variant = body.call(farm)
	GameClock.elapsed_days = clock
	farm.free()
	return out if out is String else "The test stopped early."


## `count` planted plots, all but the first at 40 %, that one at 38 %.
func _plant(farm: GameStateScript, count: int) -> void:
	for x: int in count:
		var cell := Vector3i(x % 8 - 4, 0, x / 8 - 4)
		farm.tilled_cells[cell] = true
		farm.plant_crop(cell)
		farm.plantings[cell]["setpoint"] = 0.38 if x == 0 else 0.4


## "" for a card that reads at a glance: short, and no more than two lines on a small screen.
func _card(text: String) -> String:
	if text.strip_edges() == "":
		return "\nAn empty card."
	if text.length() > CARD_MAX:
		return "\n%d letters: '%s'" % [text.length(), text]
	var font: Font = ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() != null else null
	if font == null:
		font = ThemeDB.fallback_font
	var size: int = load("res://scripts/main_farm.gd").HINT_FONT_SIZE
	var high: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, CARD_WIDTH, size).y
	if roundi(high / font.get_height(size)) > CARD_LINES:
		return "\n%d lines: '%s'" % [roundi(high / font.get_height(size)), text]
	return ""


func test_the_probe_sums_up_the_plots() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		if not farm.soil_probe_card().contains("Nothing planted"):
			return "Nothing is planted: '%s'" % farm.soil_probe_card()
		_plant(farm, 1)
		if not farm.soil_probe_card().contains(" 1 plot, 38 %.") or farm.soil_probe_card().contains("plots,"):
			return "One plot: '%s'" % farm.soil_probe_card()
		_plant(farm, PLOTS)
		if farm.plantings.size() != PLOTS:
			return "Only %d plots took a crop." % farm.plantings.size()
		var card: String = farm.soil_probe_card()
		if not card.begins_with(Inspectable.display_name("soil_moisture_probe") + ": ") \
				or not card.contains("27 plots, 40 % on average. Driest: 38 %.") or not card.ends_with("IN TOLERANCE. Cal due day %d." % (DAY + 5)):
			return "%d plots: '%s'" % [PLOTS, card]
		return _card(card))


func test_the_probe_warns_before_it_reads() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		_plant(farm, PLOTS)
		var probe: DriftingSensor = farm.get_sensor(farm.SOIL_PROBE_ID)
		var out: String = ""
		for error: float in [0.9, 1.5]:
			probe.error = probe.mpe * error
			var card: String = farm.soil_probe_card()
			if not card.begins_with(DriftingSensor.band_label(probe.get_observed_band())):
				out += "\nThe band must come first: '%s'" % card
			out += _card(card)
		probe.cal_due_day = 3
		var late: String = farm.soil_probe_card()
		if not late.begins_with("OUT OF TOLERANCE. CAL %s." % DriftingSensor.overdue_text(3)) or not late.contains("27 plots"):
			out += "\nOverdue must come before the reading: '%s'" % late
		probe.error = 0.0
		if not farm.soil_probe_card().begins_with("CAL OVERDUE"):
			out += "\nOverdue only: '%s'" % farm.soil_probe_card()
		probe.error = probe.mpe * 1.5
		# Corners on a ripe crop, from a probe that is very late: the longest it gets.
		farm.exposure_tier = 3
		for cell: Vector3i in farm.plantings:
			farm.plantings[cell]["crop_id"] = "dust_turnip"
			farm.plantings[cell]["days_grown"] = 99
		late = farm.soil_probe_card()
		if not late.contains("Corners") or late.find("Corners") > late.find("27 plots"):
			out += "\nThe corners come before the reading: '%s'" % late
		return out + _card(late))


func test_the_cistern_warns_before_it_reads() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var out: String = ""
		for liters: float in [0.5, farm.CISTERN_CAPACITY_L, farm.CISTERN_CAPACITY_L * 10.0]:
			farm.cistern_liters = liters
			out += _card(farm.cistern_card())
			if not farm.cistern_card().begins_with(Inspectable.display_name("water_cistern")):
				out += "\nThe name comes first: '%s'" % farm.cistern_card()
		farm.cistern_liters = 0.0
		if not farm.cistern_card().begins_with("Empty."):
			out += "\nEmpty comes first: '%s'" % farm.cistern_card()
		return out + _card(farm.cistern_card()))


func test_every_thing_reads_at_a_glance() -> String:
	return _farm(func(farm: GameStateScript) -> String:
		var out: String = ""
		for id: StringName in DataManager.get_ids(&"props"):
			if not String(id).begins_with("_"):
				out += _card(Inspectable.inspect_text(id))
		for day: int in 7:
			out += _card(HonestyTin.line_for(day))
		var kept: Dictionary = { "by": "1", "day": DAY, "text": "W".repeat(12), "farm": "W".repeat(12) }
		for id: String in Showpieces.ids():
			farm.showpieces[id] = kept.duplicate()
			for hour: int in 24 * 10:
				GameClock.elapsed_days = DAY + hour / 24.0
				out += _card(Showpieces.press_text(farm, id))
		var given: Dictionary = {}
		for id: String in StationGifts.ids():
			given[id] = kept.duplicate()
			out += _card(StationGifts.press_text(given, id, DAY)) + _card(StationGifts.press_text(given, id, DAY + 1))
		for id: String in SpecialPets.ids().filter(SpecialPets.is_tarantula):
			out += _card(SpecialPets.look_text(id))
		for row: Dictionary in DataManager.get_value(&"quests", QuestEngine.KEEPSAKES, []):
			out += _card("%s: %s" % [QuestEngine.keepsake_name(row["id"]), QuestEngine.keepsake_text(row["id"])])
		var around: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/look_around.json"))
		for kind: String in around["kinds"]:
			for line: Dictionary in around["kinds"][kind]["lines"]:
				out += _card("%s: %s" % [around["kinds"][kind]["name"], line["text"]])
		return out)


## The same by a real click on each tank in the dome: its own words, the gauges tagged or far out, silk
## on its way or ready. No warning gives way to anything.
func test_a_click_on_a_tank_keeps_its_warning() -> String:
	var mood: RefCounted = load("res://tests/test_spider_mood.gd").new()
	var caught: Array[String] = []
	for id: Variant in GameState.CATCHABLE:
		caught.append(String(id))
	return await mood._dome(func(dome: Node) -> String:
		var said: String = ""
		var gauges: Array[String] = [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]
		for tagged: Array in [[], [gauges[0]], [gauges[1]], gauges]:
			for off: float in [0.0, 60.0]:
				for stage: int in [GameState.MoltStage.ACTIVE, GameState.MoltStage.MOLTED]:
					GameState.tagged_instruments.clear()
					for id: String in gauges:
						mood._shown(id, off)
						if id in tagged:
							GameState.tagged_instruments.append(id)
					GameState.molt_stage = stage
					GameState.molt_progress = 0.5 if stage == GameState.MoltStage.ACTIVE else 1.0
					for id: String in GameState.enclosures:
						GameState.enclosures[id]["molt_stage"] = stage
						GameState.enclosures[id]["molt_progress"] = GameState.molt_progress
					mood._settle(dome)
					for tank: Terrarium in dome._moody_tanks:
						if tank.species_id != "" and not GameState.is_caught(tank.species_id):
							continue
						dome._toast_left = 0.0
						dome._toast_text = ""
						dome._moody_tanks[tank].activate()
						var card: String = dome._toast_text
						var status: String = GameState.molt_text() if tank.species_id == "" else GameState.enclosure_status(tank.species_id)
						var where: String = "\n%s, tagged %s, off %s: '%s'" % [tank.name, tagged, off, card]
						said += _card(card)
						if not card.contains(mood._name(tank)):
							said += where + " has no name."
						if status.begins_with("WEBBING PAUSED") and not card.begins_with(status):
							said += where + " does not start with '%s'." % status
						if status.begins_with("SILK READY") and tank.species_id != "" and not card.contains(status):
							said += where + " does not say '%s'." % status
						if status.begins_with("WEBBING PAUSED") and tank.species_id != "":
							# A long description gives way, never the warning.
							var long: String = GameState.tank_card(tank.species_id, "%s: %s." % [mood._name(tank), "she likes it warm ".repeat(6)])
							said += _card(long)
							if not long.begins_with(status) or not long.contains(mood._name(tank)):
								said += "\n%s: a long description pushed out the warning: '%s'" % [tank.name, long]
						if tank == dome._sentinel_tank and gauges[0] in tagged and not card.contains("hygrometer tagged DO NOT USE"):
							said += where + " hides the tag."
		return said.left(1500), caught)


## Every tank the farm can have, with a look at a spider that has the most to say.
func test_a_tank_reads_at_a_glance() -> String:
	var dome: Node = load("res://scenes/dome_interior.tscn").instantiate()
	var ids: Array[String] = [String(GameState.dome_species_id)]
	for id: Variant in GameState.CATCHABLE:
		ids.append(String(id))
	var out: String = _farm(func(farm: GameStateScript) -> String:
		var said: String = ""
		var sulk: String = "She has turned her back and tucked in all eight knees. The display says she's fine, but only just."
		var hoard: String = "She has the hygrometer's and the thermometer's stickers. She's keeping them."
		for id: String in ids:
			farm.enclosures[id] = { "molt_progress": 1.0, "molt_stage": farm.MoltStage.MOLTED, "exuvia_until_day": 0 }
			for origin: String in farm.ENCLOSURE_ORIGIN_LINES:
				farm.enclosure_origins[id] = origin
				var bare: String = dome._climate_text(id)
				for looks: Array[String] in [[] as Array[String], [sulk, "She's hungry. Her last meal was on day 1,234."] as Array[String], [hoard] as Array[String]]:
					for off: float in [0.0, 60.0]:
						farm.get_sensor(farm.HYGROMETER_ID).error = off
						farm.get_sensor(farm.THERMOMETER_ID).error = off
						farm.enclosures[id]["molt_stage"] = farm.MoltStage.ACTIVE if off > 0.0 else farm.MoltStage.MOLTED
						var card: String = farm.tank_card(id, bare, looks)
						said += _card(card)
						if off > 0.0 and farm.enclosure_status(id).begins_with("WEBBING PAUSED") and not card.begins_with("WEBBING PAUSED"):
							said += "\nPaused comes first: '%s'" % card
						if not card.contains(bare.get_slice(":", 0)):
							said += "\nNo name: '%s'" % card
						if off == 0.0 and looks.size() > 0 and not looks.any(func(look: String) -> bool: return card.contains(look)):
							said += "\nWhat she does is not in it: '%s'" % card
		return said)
	dome.free()
	return out


# --- The words in data/ ----------------------------------------------------------

func _texts(value: Variant, path: String, out: Dictionary) -> void:
	if value is Dictionary:
		for key: String in value:
			if key != "id" and not key.begins_with("_"):
				_texts(value[key], path + "/" + key, out)
	elif value is Array:
		for i: int in (value as Array).size():
			_texts(value[i], "%s[%d]" % [path, i], out)
	elif value is String:
		out[path] = (value as String).replace(MARK, "")


func _is_beat(path: String) -> bool:
	for part: String in path.split("/", false):
		var key: String = part.get_slice("[", 0)
		if key in BEAT_KEYS or key.begins_with("reply_"):
			return true
	return path.begins_with("dialogue_dispatches.json") and (path.contains("/npcs/") or path.contains("/morning_dispatches["))


func test_every_step_and_beat_is_short() -> String:
	var steps := RegEx.create_from_string("/steps\\[\\d+\\]/text$")
	var out: String = ""
	var counted := Vector2i.ZERO
	for file: String in DirAccess.get_files_at("res://data"):
		if file.get_extension() != "json":
			continue
		var texts: Dictionary = {}
		_texts(JSON.parse_string(FileAccess.get_file_as_string("res://data/" + file)), file, texts)
		for path: String in texts:
			var long: int = (texts[path] as String).length()
			if steps.search(path) != null:
				counted.x += 1
				if long > STEP_MAX:
					out += "\n%s: a step of %d letters." % [path, long]
			elif _is_beat(path):
				counted.y += 1
				if long > BEAT_MAX:
					out += "\n%s: a beat of %d letters." % [path, long]
	if counted.x < 300 or counted.y < 1000:
		out += "\nOnly %s steps and beats were found." % counted
	return out


## A ready spool behind a full shelf, in a tank whose words name the tagged gauge: the card says all of it.
func test_a_full_shelf_still_fits_beside_a_tag() -> String:
	var mood: RefCounted = load("res://tests/test_spider_mood.gd").new()
	return await mood._dome(func(dome: Node) -> String:
		var id: String = mood.SENTINEL
		mood._shown(GameState.HYGROMETER_ID, 0.0)
		mood._shown(GameState.THERMOMETER_ID, 0.0)
		GameState.tagged_instruments.append(GameState.HYGROMETER_ID)
		GameState.enclosures[id]["molt_progress"] = 1.0
		GameState.enclosures[id]["molt_stage"] = int(GameState.MoltStage.MOLTED)
		GameState._spool_species.clear()
		GameState._spool_damaged.clear()
		for i: int in GameState.SILK_SHELF:
			GameState._add_spool(StringName(id), false)
		GameState.robots["TR-9"] = { "name": "TR-9", "state": "released", "cards": [{ "job": GameState.JOB_COLLECT }] }
		mood._settle(dome)
		var shelf: String = GameState.silk_shelf_line(id).strip_edges()
		if shelf == "":
			return "The shelf is not full, so this test checks nothing."
		for tank: Terrarium in dome._moody_tanks:
			if tank.species_id != id:
				continue
			dome._toast_left = 0.0
			dome._toast_text = ""
			dome._moody_tanks[tank].activate()
			var card: String = dome._toast_text
			var out: String = _card(card)
			for part: String in [mood._name(tank), "hygrometer tagged DO NOT USE", GameState.enclosure_status(id), shelf]:
				if not card.contains(part):
					out += "\nNo '%s' in '%s'" % [part, card]
			return out
		return "Her tank is not in the dome.")

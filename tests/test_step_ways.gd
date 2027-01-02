extends RefCounted
## A quest step that names a compass way is checked against where the spot really is. A new step
## with such a word needs a row in WAYS, or in INDOORS when the spot is not on the farm map.

## Names that only hold a compass word. They send nobody anywhere.
const NAMES: Array[String] = ["West River", "East Stone", "North and South Stone", "North Stone", "South Stone",
	"west mailbox", "south mailbox", "east mailbox", "west bank", "east stars", "west stars", "west road",
	"west lot", "south lot", "east lot"]
## Spots inside another zone, which have their own axes. Checked by hand against the scene.
const INDOORS: Array[String] = ["penhallow_double_nine/watch", "penhallow_window_jam/cold",
	"upshaw_stool_mark/views", "the_frostline_clock/read", "thousand_year_glow/read", "sorry_bolt/loose",
	"warm_for_six_hours/ran", "how_thick_is_the_ice/tapped", "a_lamp_for_one_pea/pots"]
## How far a word may be off. The next of the eight ways is 45 degrees away.
const SLACK_DEG: float = 32.0
const SLACK_M: float = 4.0
const TURN: Dictionary = {"north": 0.0, "north-north-east": 22.5, "northeast": 45.0, "east": 90.0, "southeast": 135.0,
	"south": 180.0, "southwest": 225.0, "west": 270.0, "northwest": 315.0}


## quest/step: [[from, to], ...], one pair for each way the step names, in its order.
static func _ways() -> Dictionary:
	var plot: Vector2 = StationLayout.site_at("farm")
	var scrub := Vector2(WildAnimals.HOME_SPOTS.scrub.x, WildAnimals.HOME_SPOTS.scrub.z)
	var lake: Vector2 = PuckerLake.CENTER
	var odile: Array = [[lake, PuckerCase.ODILE_AT]]
	var sound: Array = [[lake, PuckerCase.sound_at()]]
	var streams: Array = []
	for groove: Array in PuckerLake.GROOVES:
		streams.append([lake, groove[0]])
	return {
		"read_the_probe/read": [[plot, StationLayout.SOIL_PROBE_AT]],
		"masa_public_lease/read": [[plot, StationLayout.SOIL_PROBE_AT]],
		"wrong_address/meet": [[plot, SecondCase.spot(SecondCase.CLOCK_KEEPER)]],
		"the_hill_breathes/open": [[VoteCase.TABLE_AT, CupboardCrack.MOUTH]],
		"the_well_that_wandered/open": [[ClaimCase.ROZ_AT, PatchQuests.HATCH_AT]],
		"bad_air_good_ground/meet": [[plot, GroundfallCase.HATCH_AT]],
		"the_tank_that_wasnt_leaking/asked": [[plot, GroundfallCase.HATCH_AT]],
		"nearest_the_peg/asked": [[plot, GroundfallCamp.stand_at("dov")]],
		"posy_waved_at_a_cloud/asked": [[plot, GroundfallCamp.stand_at("posy")]],
		"room_for_everyone/asked": [[plot, GroundfallCamp.stand_at("tamsin")]],
		"who_pulls_harder/asked": [[plot, GroundfallCamp.stand_at("dov")]],
		"nobody_slides/asked": [[plot, GroundfallCamp.stand_at("tamsin")]],
		"how_far_the_snail_went/asked": [[plot, GroundfallCamp.stand_at("dov")]],
		"catch_the_stick/asked": [[plot, GroundfallCamp.stand_at("tamsin")]],
		"something_knocks_back/knock": [[plot, SticksCase.HATCH_AT]],
		"the_bridge_that_doesnt_fit/misfit": [[SticksCase.HATCH_AT, BridgeCase.TABLE_AT]],
		"burrow_end_lamp/enter": [[plot, BurrowCase.HATCH_AT]],
		"everything_is_lovely/arrive": [[plot, QuietCase.HATCH_AT]],
		"pucker_up/met": odile, "the_stone_that_quit/why": odile, "how_much_lake/volume": odile,
		"one_drop_at_a_time/refuge": odile, "opening_day/jars": odile,
		"the_lamp_that_sank/measure": odile,
		"how_much_moon_to_paint/cut": [[UmbraCamp.CENTER + UmbraCamp.DESK_AT, UmbraCrescentQuest.spot()]],
		"ten_times_sourer/flows": streams, "ten_times_sourer/sours": streams,
		"ten_times_sourer/q2": [[lake, PuckerLook.PAN_AT]],
		"the_stone_that_quit/drum": [[lake, PuckerLook.DRUM_AT]],
		"how_much_lake/line": sound, "how_much_lake/drops": sound, "one_drop_at_a_time/q5": sound,
		"opening_day/poured": sound, "opening_day/stocked": sound,
		"fan_nine/drains": [[lake, PuckerLook.pipe_at("7")]],
		"thank_you_bed_114/asked": [[plot, GroundfallCamp.stand_at("tamsin")]],
		"a_small_companion/feed": [[plot, scrub]], "daily_lin_hens/feed": [[plot, scrub]],
		"bring_a_poncho/camp": [[Terrain.RELAY, UmbraCamp.CENTER + UmbraCamp.DESK_AT]],
	}


static func _problem(step: String, text: String, spots: Array, finder: RegEx) -> String:
	var found: Array[RegExMatch] = finder.search_all(text)
	if found.size() != spots.size():
		return "%s names %d ways and the test knows %d." % [step, found.size(), spots.size()]
	for i: int in found.size():
		var way: Vector2 = spots[i][1] - spots[i][0]
		var turn: float = rad_to_deg(atan2(way.x, -way.y))
		var word: String = found[i].get_string("way").to_lower()
		if absf(wrapf(turn - TURN[word], -180.0, 180.0)) > SLACK_DEG:
			return "%s says %s, but the spot is %s (%.0f degrees)." % [step, word, PlaceBearing.bearing_word(spots[i][0], spots[i][1]), fposmod(turn, 360.0)]
		var metres: String = found[i].get_string("m")
		if metres != "" and absf(way.length() - float(metres)) > SLACK_M:
			return "%s says %s m, but it is %.0f m." % [step, metres, way.length()]
	return ""


func test_every_compass_word_points_at_its_spot() -> String:
	var finder := RegEx.create_from_string("(?i)(?:(?<m>\\d+) m )?\\b(?<way>north-north-east|north(?:east|west)?|south(?:east|west)?|east|west)\\b")
	var ways: Dictionary = _ways()
	var known: Array = ways.keys()
	var wrong: Array[String] = []
	for quest: Dictionary in DataManager.get_value(&"quests", "quests"):
		for row: Dictionary in quest.steps:
			var step: String = "%s/%s" % [quest.id, row.id]
			var text: String = row.text
			for called: String in NAMES:
				text = text.replacen(called, "")
			if finder.search(text) == null or step in INDOORS:
				continue
			var problem: String = "%s names a way. Add its spot to this test." % step
			if ways.has(step):
				known.erase(step)
				problem = _problem(step, text, ways[step], finder)
			if problem != "":
				wrong.append(problem)
	for step: String in known:
		wrong.append("%s no longer names a way." % step)
	# The check itself must catch the two old mistakes: the wrong side, and one way off.
	for old: Array in [["the_bridge_that_doesnt_fit/misfit", "the cold gap, south of the hatch"], ["pucker_up/met", "on the southeast shore"],
			["bring_a_poncho/camp", "60 m west of the relay mast"]]:
		if _problem(old[0], old[1], ways[old[0]], finder) == "":
			wrong.append("The test let \"%s\" through." % old[1])
	return "\n".join(wrong)

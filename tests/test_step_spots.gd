extends RefCounted
## The arrow on the farm stops at the pad, the hatch or the shuttle. From there on only the words
## lead, so a step in a far place has to name its spot, or the person who stands there.

## Arrow place -> the words that count as a spot beyond it.
const SPOTS: Dictionary[String, Array] = {
	"shuttle_terminal": ["Phobos", "Deimos", "Hullabaloo", "Outer Moons", "belt outpost", "landing pad", "Larder",
		"the shelter", "Ta-Dah", "Footnotes", "Field House", "Prove-It Bench", "the bench", "the table", "the tower",
		"crowd's mark", "BIG LOUD", "Otto", "Fizz", "Pru", "Frostline", "green lamp", "base clock", "Pim's flag", "at his flag"],
	"polar_pad": ["Polar Caps", "striped post", "the post", "tall tube", "the tube", "glove rail"],
	"olympus_pad": ["Olympus", "the swing"],
	"valles_pad": ["Valles Marineris", "lobby", "Floor", "five floors", "brass door", "the card", "same card", "elevator car", "the top", "the window", "Nearly"],
	"quiet_house_door": ["Quiet House", "the house", "Philippa", "Hush", "hall clock", "the meter", "shelter sign", "post room", "the kitchen"],
	"the_maybe": ["the Maybe", "Test Yard", "the oven", "yard lamp", "the lamp", "thimble kitchen"],
	"b_shift_hatch": ["B Shift", "Wendell", "Aggie"],
	"frost_flats": ["Frost Flats", "the post", "Chet"],
	"nana_cave": ["cave", "three stones", "your stones", "Nana Bea", "Lower Gallery"],
	"ice_pad": ["Ice Caves", "that lift"],
	"aquifer_pad": ["Aquifer", "brick town", "Lintel", "Dado", "picture wall"],
	"tunnel_pad": ["Lava Tubes"],
}
## Steps with no arrow at all that are done at one fixed spot.
const NO_ARROW: Dictionary[String, String] = {
	"everybodys_map_is_wrong/mark": "survey board", "seven_watches/counted": "hall clock",
	"seven_watches/clear": "winter garden", "seven_watches/proved": "winter garden",
	"soup_for_a_spider/known": "thimble kitchen", "soup_for_a_spider/set": "thimble kitchen",
	"a_small_cloud/lagged": "cloud oven", "the_honest_dipstick/marked": "the tank in Old Number Nought",
	"the_honest_dipstick/known": "the tank in Old Number Nought", "eight_months_late/aged": "B Shift",
	"eight_months_late/gathered": "B Shift",
}
## Done where the player already stands: the step before names the spot. Don't add to it, name the spot.
const SAME_SPOT: Array[String] = ["the_goat_ate_the_small_print/home", "the_meter_that_cant_shout/test",
	"the_meter_that_cant_shout/alarm", "the_soup_is_never_hot/taped", "the_soup_is_never_hot/why",
	"wendells_ruler/sum", "wendells_ruler/height", "twenty_bricks/predicted", "twenty_bricks/laid",
	"twenty_bricks/worst", "twenty_bricks/likely", "dados_picture_wall/trying", "dados_picture_wall/more",
	"dados_picture_wall/why", "dados_picture_wall/choice"]


static func _names_spot(text: String, words: Array) -> bool:
	return words.any(func(word: String) -> bool: return text.contains(word))


func test_a_step_far_away_names_its_spot() -> String:
	var wrong: Array[String] = []
	var same: Array = SAME_SPOT.duplicate()
	var bare: Array = NO_ARROW.keys()
	for quest: Dictionary in DataManager.get_value(&"quests", "quests"):
		for row: Dictionary in quest.steps:
			var step: String = "%s/%s" % [quest.id, row.id]
			var text: String = row.text
			if NO_ARROW.has(step):
				bare.erase(step)
				if not text.contains(NO_ARROW[step]):
					wrong.append("%s should name its spot, %s." % [step, NO_ARROW[step]])
			var place: String = QuestGuide.place_of(quest.id, row.id)
			# Umbra's lines are keys into its own table.
			if not SPOTS.has(place) or text.begins_with("umbra/"):
				continue
			if _names_spot(text, SPOTS[place]):
				if step in same:
					wrong.append("%s names its spot now. Take it out of SAME_SPOT." % step)
			elif step not in same:
				wrong.append("%s is past %s, but names no spot there: \"%s\"" % [step, place, text])
			same.erase(step)
	for step: String in same + bare:
		wrong.append("%s is not such a step any more. Take it out of this test." % step)
	# The check itself must catch two old lines.
	for old: Array in [["nana_cave", "Tune the second pair."], ["polar_pad", "Work out how many winters ago the bag fell."]]:
		if _names_spot(old[1], SPOTS[old[0]]):
			wrong.append("The test let \"%s\" through." % old[1])
	return "\n".join(wrong)

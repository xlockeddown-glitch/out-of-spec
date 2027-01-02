class_name MorningDispatch
extends RefCounted
## BNH's morning message: one card a day from a shuffled deck (GameState._dispatch_deck, the host's
## alone), and no card comes twice before the deck is through.
##
## A card that states something about the farm's own instruments, silk or sky names in `when` what has
## to be so. It is asked at the draw, by what a player can look up and never by a hidden true error.
## One that doesn't hold stays in the deck for another morning. A card without `when` is only talk.
## A card in an old save has no `when`: the data's own card of that id is asked.

const TABLE: StringName = &"dialogue_dispatches"
const LIST: String = "morning_dispatches"
## Below this the steering's TUR is worth a dispatch: the 4:1 its card names. [PLACEHOLDER]
const LOW_TUR: float = 4.0


## The message on a new farm's first morning. It is no card, so the deck stays whole.
static func first() -> Dictionary:
	return DataManager.get_value(TABLE, "first_morning", {})


## Host: the next card that is true this morning, taken out of the deck, or {}.
static func draw(farm: Node) -> Dictionary:
	var deck: Array[Dictionary] = farm._dispatch_deck
	var at: int = _next(farm, deck)
	if at < 0:
		# All that is left waits for its morning. The others are shuffled in under it.
		var again: Array[Dictionary] = []
		for card: Dictionary in DataManager.get_records(TABLE, LIST):
			if not deck.any(func(left: Dictionary) -> bool: return left.get("id") == card.get("id")):
				again.append(card)
		farm._shuffle(again)
		again.append_array(deck)
		deck.assign(again)
		at = _next(farm, deck)
	if at < 0:
		return {}
	var drawn: Dictionary = _card(deck.pop_at(at))
	return { "id": drawn.get("id", ""), "sender": drawn.get("sender", "?"), "text": words(farm, drawn) }


## The place of the top card that holds, or -1.
static func _next(farm: Node, deck: Array[Dictionary]) -> int:
	for i: int in range(deck.size() - 1, -1, -1):
		if holds(farm, str(_card(deck[i]).get("when", ""))):
			return i
	return -1


static func _card(kept: Dictionary) -> Dictionary:
	for card: Dictionary in DataManager.get_records(TABLE, LIST):
		if card.get("id") == kept.get("id"):
			return card
	return kept


## Whether what a card says is so on this farm now. A name that isn't known never holds.
static func holds(farm: Node, when: String) -> bool:
	if when == "":
		return true
	var today: int = GameClock.get_day_index()
	var steering: DriftingSensor = farm.get_sensor(farm.STEERING_ID)
	var hygrometer: DriftingSensor = farm.get_sensor(farm.HYGROMETER_ID)
	if steering == null or hygrometer == null:
		return false  # a farm with no instruments yet has nothing to report
	var last: Dictionary = farm.last_cal_records.get(farm.STEERING_ID, {})
	match when:
		"hygrometer_overdue":
			return hygrometer.is_overdue(today) and not farm.is_tagged(farm.HYGROMETER_ID)
		"steering_low_tur":
			var tur: Variant = last.get("tur")  # null after a zero from the phone: no standard, no TUR
			return (tur is float or tur is int) and tur > 0.0 and snappedf(tur, 0.1) < LOW_TUR
		"steering_in_guard_band":
			return not farm.is_tagged(farm.STEERING_ID) and steering.get_observed_band() == DriftingSensor.Band.GUARDBAND
		"steering_adjusted":
			return not last.is_empty() and absf(last["as_found"]) - absf(last["as_left"]) >= steering.resolution
		"steering_interval_shorter":
			return not last.is_empty() and int(last.get("interval_days", 0)) < int(last.get("previous_interval_days", 0))
		"humidity_standard_uncertified":
			var standard: String = hygrometer.calibrated_by
			return farm.owned_standards.has(standard) and not farm.certificates.has(standard)
		"silk_in_relay":
			return farm.relay_slotted
		"flare_tonight":
			return farm.is_flare_day(today)
		"old_skin":
			return Molts.skin_shows(farm, String(farm.dome_species_id)) or farm.enclosures.keys().any(func(id: Variant) -> bool: return Molts.skin_shows(farm, str(id)))
	return false


## A card's words, with the farm's own readings where it has places for them.
static func words(farm: Node, card: Dictionary) -> String:
	var text: String = str(card.get("text", ""))
	if not text.contains("{as_found}"):
		return text
	var last: Dictionary = farm.last_cal_records.get(farm.STEERING_ID, {})
	var steering: DriftingSensor = farm.get_sensor(farm.STEERING_ID)
	return text.format({ "as_found": steering.format_value(float(last.get("as_found", 0.0))), "as_left": steering.format_value(float(last.get("as_left", 0.0))) })

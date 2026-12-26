class_name StarPictures
extends RefCounted
## The day index turns at 06:00, after dawn. Both sides of midnight share a deal.

const TABLE: StringName = &"star_pictures"
const REACH: float = 3.0
const BAD: String = "The star pictures have a damaged record."


static func pictures() -> Array[Dictionary]:
	return DataManager.get_records(TABLE, "pictures")


static func picture(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, id, "pictures")


static func tonight(world_seed: int) -> Array[String]:
	return deal(world_seed, GameClock.get_day_index())


# Shuffle four nights at a time. One fixed column keeps adjacent deals distinct.
static func deal(world_seed: int, day: int) -> Array[String]:
	var deck: Array[String] = []
	for row: Dictionary in pictures():
		deck.append(row.id)
	if deck.size() < 3:
		return deck
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "eyepiece"])
	for i: int in range(deck.size() - 1, 0, -1):
		var other: int = rng.randi_range(0, i)
		var held: String = deck[i]
		deck[i] = deck[other]
		deck[other] = held
	var out: Array[String] = []
	var block: int = floori(day / 4.0)
	for column: int in 3:
		var index: int = 4 * column + posmod(day + block * column, 4)
		if index < deck.size():
			out.append(deck[index])
	for id: String in deck:
		if out.size() < 3 and id not in out:
			out.append(id)
	return out


static func near(farm: Node, who: String) -> bool:
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	return foot.is_finite() and farm.place_of(who) == ZonePresence.FARM \
		and foot.distance_to(MapFillNear.telescope(farm.world_seed)) <= REACH


static func sky(farm: Node) -> String:
	var why: String = StarCase.sky_problem(farm)
	return "The stars are hiding behind the dust." if why == StarCase.line("storm") else why


static func done(farm: Node, who: String) -> Array:
	return farm.star_night.done.get(who, []) if farm.star_night.get("day") == GameClock.get_day_index() else []


static func report(farm: Node, who: String, id: String) -> String:
	if FarmCommands.guest or who not in farm.players_present() or who == farm.MANAGER_ID or farm.robots.has(who) or not near(farm, who):
		return "Walk over to the telescope first."
	var why: String = sky(farm)
	if why != "":
		return why
	if id not in tonight(farm.world_seed):
		return "That picture isn't up just now."
	if id in done(farm, who):
		return "You already found that one this time."
	var day: int = GameClock.get_day_index()
	if farm.star_night.get("day") != day:
		farm.star_night = {"day": day, "done": {}}
	farm.star_night.done.get_or_add(who, []).append(id)
	var mine: Array = farm.star_finds.get_or_add(who, [])
	var first: bool = id not in mine
	if first:
		mine.append(id)
	if id not in farm.star_board:
		farm.star_board.append(id)
	var source: Dictionary = DataManager.get_record(&"skills", "star_picture", "xp_sources")
	farm._award_xp("star_picture", who, float(source.first_scale) if first else 1.0)
	farm.star_pictures_changed.emit()
	return ""


# A well-formed old id may have left the catalogue. Discard it when installing the save.
static func _valid(ids: Variant, limit: int) -> bool:
	if not ids is Array or ids.size() > limit:
		return false
	for id: Variant in ids:
		if not id is String or id.length() > 32 or not id.is_valid_ascii_identifier() or ids.count(id) != 1:
			return false
	return true


static func problem(data: Dictionary) -> String:
	var night: Dictionary = data.get("star_night", {})
	if not night.is_empty() and (night.size() != 2 or not night.get("day") is int or night.day < 0 \
			or night.day > 2147483647 or not night.get("done") is Dictionary):
		return BAD
	if not _valid(data.get("star_board", []), 12):
		return BAD
	for limit: int in [3, 12]:
		var records: Dictionary = night.get("done", {}) if limit == 3 else data.get("star_finds", {})
		if records.size() > GameState.MAX_KNOWN_GUESTS + 1:
			return BAD
		for who: Variant in records:
			if not who is String or who.length() > 32 or not who.is_valid_ascii_identifier() or not _valid(records[who], limit):
				return BAD
	return ""


static func current(ids: Array) -> Array:
	return ids.filter(func(id: String) -> bool: return not picture(id).is_empty())

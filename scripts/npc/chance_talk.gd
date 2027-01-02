class_name ChanceTalk
extends RefCounted
## Slice 1054: now and then somebody is down in a cave or out at the belt. Who, where and what about.
## Ilse, Noor and Mungo pick one of three places a day. The four of slice 1251 stay home more often, and when the
## place they picked is taken. A cave has one visitor on about half of all days, and never two.
## Moods, gifts and friendship are NpcMoods'. A heard talk is this player's own: the day it was
## answered, under "chance:<place>:<talk>" in their bond's `fired`. ChancePerson draws them.
## Words and cells: data/chance_talks.json. The far-out places (slice 1081) have a table of their own: FarTalks.

const TABLE: StringName = &"chance_talks"
const BELT: String = BeltHub.BELT
## Person -> where they may be. "" is a day at home.
const PEOPLE: Dictionary[String, Array] = {
	"ilse": [MineCrawl.ID, LavaCrawl.ID, OlympusCrawl.ID],
	"noor": [AquiferCrawl.ID, IceCrawl.ID, PolarCrawl.ID],
	"mungo": [VallesCrawl.ID, BELT, ""],
	# New people go at the end: a person's place here is part of their dice, and whoever comes first gets the cave.
	"marit": [LavaCrawl.ID, AquiferCrawl.ID, "", "", ""],
	"ravi": [MineCrawl.ID, VallesCrawl.ID, "", "", ""],
	"delphine": [IceCrawl.ID, OlympusCrawl.ID, "", "", ""],
	"lowell": [PolarCrawl.ID, "", "", "", ""],
}
## An animal and a person in one cave keep this many cells between them.
const APART: float = 2.0


static func value(key: String, fallback: Variant = "") -> Variant:
	return DataManager.get_value(TABLE, key, fallback)


static func words(key: String, npc_id: String) -> String:
	return str(value("words/" + key)).format({"name": NpcMoods.definition(npc_id).name.get_slice(" ", 0)})


# --- Who is where ---------------------------------------------------------------------------

static var _day_key: Array = []
static var _day: Dictionary[String, Dictionary] = {}

## Everybody who is out on `day`: place -> {who, cell, at}. The same for every player of a farm.
static func for_day(world_seed: int, day: int) -> Dictionary[String, Dictionary]:
	# Kept for the day: dealing it costs a phone several milliseconds, and it is asked often.
	var key: Array = [world_seed, day]
	if key != _day_key:
		_day_key = key
		_day = _deal(world_seed, day)
	return _day


static func _deal(world_seed: int, day: int) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	var people := PEOPLE.keys()
	var animals := Meetings.cave_for_day(world_seed, day)
	for i: int in people.size():
		var roll := ZoneDepth.stream(world_seed, "chance_talk", i, day)
		var places: Array = PEOPLE[people[i]]
		var place: String = places[ZoneDepth.draw(roll, 0, places.size())]
		if place == "" or place in out:
			continue
		var spots: Array[Vector2] = []
		for cell: Array in value("places/%s/cells" % place, []):
			var spot := Vector2(cell[0], cell[1])
			if animals.all(func(m: Dictionary) -> bool: return m.area != place or spot.distance_to(m.cell) >= APART):
				spots.append(spot)
		if spots.is_empty():
			continue
		var spot := spots[ZoneDepth.draw(roll, 1, spots.size())]
		var at := Vector3(spot.x, 0, spot.y) if place == BELT else WalkArea.get_area(place).cell_to_world(Vector2i(spot))
		out[place] = {"who": people[i], "cell": Vector2i(spot), "at": at}
	return out


static func at_place(world_seed: int, day: int, place: String) -> Dictionary:
	return (FarTalks.for_day(world_seed, day) if place in FarTalks.PLACES else for_day(world_seed, day)).get(place, {})


## Ilse waits by the coat hooks and Noor by her hats for as long as those quests run, and not elsewhere as well. The three
## who come to see a finished set (FinishedSets) stay out of the caves that day, and so does whoever is
## on the farm to show a small game (ShownFirst).
static func busy(farm: Node, npc_id: String) -> bool:
	return npc_id == "ilse" and ElevenHooksQuest.offered(farm) or npc_id == "noor" and GreenHatsQuest.offered(farm) \
		or (npc_id == "imogen" and LakeJobs.offered(farm, UmbraCrescentQuest.ID)) \
		or ShownFirst.visiting(farm, npc_id) or npc_id in FinishedSets.data.visitors and FinishedSets.party_on(farm, GameClock.get_day_index()) != ""


## Where this person is today, or "".
static func place_of(farm: Node, npc_id: String) -> String:
	if busy(farm, npc_id):
		return ""
	var day := GameClock.get_day_index()
	var today := FarTalks.for_day(farm.world_seed, day) if npc_id in FarTalks.PEOPLE else for_day(farm.world_seed, day)
	for place: String in today:
		if today[place].who == npc_id:
			return place
	return ""


## Whether this is somebody who talks the way this class says. Kestrel, who has a shop too, only does
## out at the far place she is at today.
static func covers(farm: Node, npc_id: String, who: String) -> bool:
	if npc_id == FarTalks.KESTREL:
		var at: String = farm.place_of(who)
		return at in FarTalks.PLACES and place_of(farm, npc_id) == at
	return npc_id in PEOPLE or npc_id in FarTalks.PEOPLE


static func title(place: String) -> String:
	if place == "":
		return ""
	if place == Shuttle.OWN:
		return GameState._place_word(place)
	return ZonePresence.label(place) if place == BELT or place in FarTalks.PLACES else WalkArea.get_area(place).title


## "" or why `who` can't talk to them now. The host's answer counts.
static func reach_problem(farm: Node, who: String, npc_id: String) -> String:
	var walkers: Node = farm._walkers()
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present() or walkers.is_riding(who):
		return "Only players can talk to characters."
	var place := place_of(farm, npc_id)
	if place == "":
		return words("away", npc_id)
	# The host isn't told where on a deck somebody stands, as with the belt's desk and shop.
	if place == BELT or place in FarTalks.PLACES:
		return "" if farm.place_of(who) == place and farm.depth_of(who) == 0 else words("away", npc_id)
	if walkers._area_of(who) != place:
		return words("away", npc_id)
	var away: Vector3 = walkers.spot(walkers.in_area[who].pose) - at_place(farm.world_seed, GameClock.get_day_index(), place).at
	return "" if Vector2(away.x, away.z).length() <= WalkArea.REACH_M else words("far", npc_id)


# --- What they talk about -------------------------------------------------------------------

static func _key(place: String, talk: Dictionary) -> String:
	return "chance:%s:%s" % [place, talk.id]


## What this person can talk about with this player in `place` now. Some of it waits for an earlier talk
## (`after`), or for the player to have caught one of a few fish (`caught`).
static func talks(farm: Node, npc_id: String, who: String, place: String) -> Array:
	if place in FarTalks.PLACES:
		return FarTalks.talks(farm, npc_id, who, place)
	var heard: Dictionary = NpcMoods.bond(farm, npc_id, who).get("fired", {})
	var first: String = value("places/%s/who" % place)
	return value("places/%s/talks" % place, []).filter(func(talk: Dictionary) -> bool:
		return talk.get("who", first) == npc_id and (not talk.has("after") or heard.has("chance:" + str(talk.after))) \
			and (not talk.has("caught") or talk.caught.any(func(fish: String) -> bool: return not Fishing.log_entry(farm, who, fish).is_empty())))


## The talk this person has for this player today, or {}. One a day; what hasn't been heard comes
## first, then what was heard longest ago.
static func topic(farm: Node, npc_id: String, who: String) -> Dictionary:
	var place := place_of(farm, npc_id)
	if place == "":
		return {}
	var heard: Dictionary = NpcMoods.bond(farm, npc_id, who).get("fired", {})
	var today := GameClock.get_day_index()
	var best: Dictionary = {}
	var oldest := today
	for talk: Dictionary in talks(farm, npc_id, who, place):
		var day := int(heard.get(_key(place, talk), -1))
		if day == today:
			return {}
		if day < oldest:
			oldest = day
			best = talk
	return best


static func choice_id(talk: Dictionary, pick: int) -> String:
	return "chance_%s_%d" % [talk.id, pick + 1]


## Host: an answer ends the talk for today.
static func choose(farm: Node, npc_id: String, choice: String, who: String) -> String:
	var talk := topic(farm, npc_id, who)
	for pick: int in talk.get("say", []).size():
		if choice == choice_id(talk, pick):
			NpcMoods.bond(farm, npc_id, who, true).fired[_key(place_of(farm, npc_id), talk)] = GameClock.get_day_index()
			farm.npc_moods_changed.emit()
			return ""
	return "That choice is not available."

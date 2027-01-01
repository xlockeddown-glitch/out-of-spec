class_name FarTalks
extends RefCounted
## Slice 1081: on some days somebody is out at one of the four far places: the player's own moon,
## Frostline Base, Phobos or Deimos. Who is where, what they came to do and what they talk about.
## ChanceTalk asks here for these places, and keeps what was heard; ChancePerson draws them.
## Words, cells and what stands next to them: data/far_talks.json.

const TABLE: StringName = &"far_talks"
const PLACES: Array[String] = [Shuttle.OWN, Shuttle.OUTER_MOONS, Shuttle.PHOBOS, Shuttle.DEIMOS]
## Person -> where they may be. Nobody is in two places on one day.
const PEOPLE: Dictionary[String, Array] = {
	"winifred": [Shuttle.OWN, Shuttle.OUTER_MOONS, Shuttle.DEIMOS],
	"alf": [Shuttle.OUTER_MOONS, Shuttle.PHOBOS, Shuttle.DEIMOS],
	"imogen": [Shuttle.OWN, Shuttle.PHOBOS, Shuttle.DEIMOS],
	KESTREL: [Shuttle.OWN, Shuttle.OUTER_MOONS, Shuttle.PHOBOS],
}
## She is at the dome on flare days, so she is never out here on one.
const KESTREL: String = "kestrel"
## Loose things on the ground stay this far from where somebody may stand.
const CLEAR_M: float = 2.2


static func value(key: String, fallback: Variant = "") -> Variant:
	return DataManager.get_value(TABLE, key, fallback)


static func cells(place: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for cell: Array in value("places/%s/cells" % place, []):
		out.append(Vector2(cell[0], cell[1]))
	return out


## Everybody who is out on `day`: place -> {who, cell, at}. The same for every player of a farm.
static func for_day(world_seed: int, day: int) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	var free: Array = PEOPLE.keys()
	if GameState.is_flare_day(day):
		free.erase(KESTREL)
	# A new order each day, so the last place isn't always left with whoever nobody else took.
	var order := PLACES.duplicate()
	var roll := ZoneDepth.stream(world_seed, "far_talk", PLACES.size(), day)
	for i: int in order.size() - 1:
		var j := i + ZoneDepth.draw(roll, i, order.size() - i)
		var place: String = order[i]
		order[i] = order[j]
		order[j] = place
	for place: String in order:
		roll = ZoneDepth.stream(world_seed, "far_talk", PLACES.find(place), day)
		if ZoneDepth.draw(roll, 0, 100) >= int(value("chance_pct", 0)):
			continue
		var may := free.filter(func(who: String) -> bool: return place in PEOPLE[who])
		var spots := cells(place)
		if may.is_empty() or spots.is_empty():
			continue
		var who: String = may[ZoneDepth.draw(roll, 1, may.size())]
		var spot := spots[ZoneDepth.draw(roll, 2, spots.size())]
		free.erase(who)
		out[place] = {"who": who, "cell": Vector2i(spot), "at": Vector3(spot.x, 0, spot.y)}
	return out


## What this person may talk about here with this player: not yet what follows on from a talk they
## haven't had or a quest they haven't done.
static func talks(farm: Node, npc_id: String, who: String, place: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var heard: Dictionary = NpcMoods.bond(farm, npc_id, who).get("fired", {})
	var moon := {"moon": ChanceTalk.title(Shuttle.OWN)}
	for row: Dictionary in value("places/%s/talks" % place, []):
		if row.who != npc_id or (row.has("after") and not heard.has("chance:" + str(row.after))) \
				or (row.has("quest") and not QuestEngine.is_done(farm, row.quest, who)):
			continue
		var talk := row.duplicate()
		for part: String in ["lines", "say", "reply"]:
			talk[part] = (row[part] as Array).map(func(text: String) -> String: return text.format(moon))
		out.append(talk)
	return out


## What somebody says out here once their talk is over, when their own lines are about another place.
static func idle(npc_id: String, day: int) -> String:
	var lines: Array = value("idle/" + npc_id, [])
	return "" if lines.is_empty() else str(lines[posmod(day, lines.size())])


## Says of a loose thing of ZoneScatter's whether it may lie where it does.
static func clear_of(place: String) -> Callable:
	var spots := cells(place)
	return func(prop: Dictionary) -> bool:
		var at := ZoneScatter.transform_of(prop, ZoneScatter.MOON_GRID_SIZE).origin
		return spots.all(func(spot: Vector2) -> bool: return spot.distance_to(Vector2(at.x, at.z)) >= CLEAR_M)

class_name DailyDials
extends RefCounted

# Count in marks from the left, even on the fractional scale.
const TABLE: StringName = &"daily_dials"
const DIVISION: int = 5
const PLACES: Dictionary[String, String] = {"farm": "camp_glass", QuietHouse.ID: "quiet_warm",
	RelayHut.ID: "hut_cold", WinterGarden.ID: "garden_damp"}
# In the camp, beside the kitchen sign, over the bunk and in the second bed.
const SPOTS: Dictionary[String, Vector3] = {
	"camp_glass": Vector3(-89.2, 1.36, -4.1), "quiet_warm": Vector3(4.12, 1.62, 2.18),
	"hut_cold": Vector3(-4.76, 1.97, -1.37), "garden_damp": Vector3(2.46, 1.45, 4.44),
}

static func row(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, id, "dials")

static func line(key: String) -> String:
	return DataManager.get_value(TABLE, key)

static func number(dial: Dictionary, tick: int) -> String:
	return SP811.number(dial.low + dial.mark * tick, dial.get("decimals", 0))

static func last(dial: Dictionary) -> int:
	return roundi((dial.high - dial.low) / dial.mark)

static func reading(world: int, dial: Dictionary, day: int) -> int:
	# Alternate even and odd offsets. No previous day needs to be stored or replayed.
	var spread: int = int(dial.spread)
	var first: int = roundi((dial.middle - dial.low) / dial.mark) - spread
	var parity: int = day & 1
	return first + parity + 2 * ZoneDepth.draw(ZoneDepth.stream(world, dial.id, 0, day), 0, spread + 1 - parity)

# Empty slots precede day one, and the pencil fills today's last slot.
static func book(world: int, dial: Dictionary, day: int, written: bool) -> Array[int]:
	var strip: Array[int] = []
	for when: int in range(day - 6, day + 1):
		strip.append(reading(world, dial, when) if when >= 1 and (when < day or written) else -1)
	return strip

static func choices(world: int, dial: Dictionary, day: int) -> Array[int]:
	var right: int = reading(world, dial, day)
	var roll: int = ZoneDepth.stream(world, dial.id, 1, day)
	var near: int = right + (1 if roll & 1 else -1)
	var by: int = DIVISION if roll & 2 else -DIVISION
	var far: int = right + by if 0 <= right + by and right + by <= last(dial) else right - by
	var out: Array[int] = [near, far]
	if roll & 4:
		out.reverse()
	out.insert(ZoneDepth.draw(roll, 1, 3), right)
	return out

static func is_open(farm: Node, id: String) -> bool:
	match id:
		"camp_glass": return GroundfallCase.stage_of(farm) == "landed"
		"quiet_warm": return QuietCase.stage_of(farm) == "alarm_set" and not BedsCase.is_night(farm.quiet_state)
		"hut_cold": return HutCase.stage_of(farm) == "done"
		"garden_damp": return WinterGarden.is_open(farm) and QuestEngine.is_done(farm, WatchesQuest.ID)
	return false

static func in_reach(farm: Node, who: String, id: String) -> bool:
	var spot: Vector3 = SPOTS[id]
	var target := Vector2(spot.x, spot.z)
	if id == "camp_glass":
		return not farm._walkers().is_in_area(who) and ClaimCase.foot_of(farm, who).distance_to(target) <= WalkArea.REACH_M
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who, row(id).place):
		return false
	var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
	return Vector2(at.x, at.z).distance_to(target) <= WalkArea.REACH_M

static func clean(raw: Variant, players: Array) -> Dictionary:
	var book: Dictionary = {}
	if raw is Dictionary:
		for who: Variant in raw:
			if not who is String or who not in players or not raw[who] is Dictionary:
				continue
			for id: String in SPOTS:
				var day: Variant = raw[who].get(id)
				if day is int and day >= 0:
					book.get_or_add(who, {})[id] = mini(day, GameClock.get_day_index())
	return book

static func answer(farm: Node, who: String, id: String, day: int, choice: int) -> Dictionary:
	if FarmCommands.guest or who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present() \
			or not is_open(farm, id) or not in_reach(farm, who, id):
		return {"ok": false, "line": SideCase.words("refused")}
	if day != GameClock.get_day_index():
		return {"ok": false, "line": line("fresh"), "today": GameClock.get_day_index()}
	if farm.dial_days.get(who, {}).get(id, -1) >= day:
		return {"ok": false, "line": line("again")}
	var dial: Dictionary = row(id)
	if choice not in choices(farm.world_seed, dial, day) or choice != reading(farm.world_seed, dial, day):
		return {"ok": false, "line": line("hint")}
	farm.dial_days.get_or_add(who, {})[id] = day
	farm._award_xp("read_dial", who)
	farm.dials_changed.emit()
	return {"ok": true, "line": line("written") + " " + dial.words[posmod(day - 1, 3)]}

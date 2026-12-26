extends RefCounted
## Read receipts stay in letter order, even when the clock goes back.

const HOURS: Array[int] = [8, 12, 17]
const REACH: float = 2.5
## Game minutes the host still counts a bottle's earlier spots, so reading the chart can't lose a right answer to drift.
const GRACE_MIN: int = 90
const SHELVES: Array[int] = [1, 6, 15, 30, 60]
const BANK := Vector2(-43, 24.4)
const COURSE: Array[Vector2] = [Vector2(-42.2, 17), Vector2(-42.5, 20.5), Vector2(-44.5, 23.5), Vector2(-47.5, 25.8), Vector2(-50.5, 28)]
const ALREADY: String = "Already on the shelf."
const WRONG: String = "Good try! Check the other bays."
const MARKS: Array[String] = ["tall rock", "twin rocks", "three rocks"]
const LETTERS: Array[String] = [
	"Pip here. Has anyone seen a runaway bun?",
	"Moss here. Does it answer to anything?",
	"Fig here. I whistled and a bun came over.",
	"Pip again. Does it have a raisin on each side?",
	"Fig here. It did when I found it.",
	"Moss here. I can lend you two raisins and an alibi.",
	"Pip here. Bring the bun to my dock for tea.",
	"Fig here. Which dock is yours?",
	"Moss here. Look for the one with the hungry face.",
	"Pip here. That was my window, Moss.",
	"Fig here. The bun has invited six more buns.",
	"Moss here. I'll bring a bigger teapot.",
	"Thanks for the tea, you two! Who took my boat?  Pip",
	"Fig here. Is it round with a raisin on each side?",
	"Moss here. I think we ate your boat.",
	"Pip here. Shall we build one together?",
	"Fig here. Moss and I have the planks and a whole jar of jam.",
	"Moss here. Our boat floats and we named it Crumbs!",
]


static func position_at(day: int, slot: int, days: float) -> Vector2:
	if not is_finite(days) or floorf(days) != day - 1 or slot < 0 or slot >= HOURS.size():
		return Vector2.INF
	var age: float = (days - GameClock.elapsed_at_hour(day, HOURS[slot])) * 24.0
	if age < 0:
		return Vector2.INF
	# One leg per hour in full current. Fan out into separate clumps at the bend.
	var leg: int = mini(floori(age), 3)
	var end: Vector2 = COURSE[leg + 1]
	if leg == 3:
		end += Vector2(-0.64, 0.48) * ((slot + day) % 3 - 1)
	return COURSE[leg].lerp(end, minf(age - leg, 1.0))


# Each bay has a different rock group and a different number of trees.
# The two clues rule out different bays, one by each landmark.
static func chart(day: int, slot: int, world_seed: int) -> Dictionary:
	var seed_value: int = ZoneDepth.stream(world_seed, "bay", slot, day)
	var rocks: Array[int] = [0, 1, 2]
	var trees: Array[int] = [1, 2, 3]
	for i: int in [2, 1]:
		rocks.insert(i, rocks.pop_at(ZoneDepth.draw(seed_value, i, i + 1)))
		trees.insert(i, trees.pop_at(ZoneDepth.draw(seed_value, i + 2, i + 1)))
	var first: int = ZoneDepth.draw(seed_value, 0, 3)
	var second: int = (first + 1 + ZoneDepth.draw(seed_value, 5, 2)) % 3
	return {"rocks": rocks, "trees": trees, "no_rock": rocks[first], "no_tree": trees[second]}


static func answer(day: int, slot: int, world_seed: int) -> int:
	var map: Dictionary = chart(day, slot, world_seed)
	for bay: int in 3:
		if map.rocks[bay] != map.no_rock and map.trees[bay] != map.no_tree:
			return bay
	return -1


static func receipts(post: Dictionary, who: String) -> PackedInt32Array:
	return post.get("readers", {}).get(who, PackedInt32Array())


static func summary(reads: PackedInt32Array) -> String:
	var days: Dictionary[int, int] = {}
	for code: int in reads:
		var day: int = floori(code / 3.0)
		days[day] = days.get(day, 0) + 1
	var whole: int = days.values().count(3)
	return "%s read, %d of 18 letters, %s with all three." % [SP811.integer(reads.size()), mini(18, reads.size()), ("1 day" if whole == 1 else SP811.integer(whole) + " days")]


static func valid(raw: Variant, guests: Array) -> bool:
	if not raw is Dictionary or raw.is_typed():
		return false
	if raw.is_empty():
		return true
	if raw.size() != 2 or not raw.get("total") is int or raw.total < 1 or raw.total > 1000000000:
		return false
	if not raw.get("readers") is Dictionary or raw.readers.is_typed() or raw.readers.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	var left: int = raw.total
	for who: Variant in raw.readers:
		var row: Variant = raw.readers[who]
		if not who is String or who.length() > 26 or (who != GameState.HOST_PLAYER_ID and who not in guests) or not row is PackedInt32Array or row.is_empty() or row.size() > 10000:
			return false
		left -= row.size()
		var seen: Dictionary[int, bool] = {}
		for code: int in row:
			if code < 0 or code >= 3 * (PuckerCase.MAX_DAY + 1) or seen.has(code):
				return false
			seen[code] = true
	return left >= 0


static func bank(at: Vector2) -> bool:
	return at.is_finite() and Terrain.river_cut and not WestRiver.on_bridge(at) and WestRiver.shore_m(at) >= 0 and WestRiver.depth_m(at) == 0


static func claim(farm: Node, who: String, day: int, slot: int, bay: int) -> String:
	if FarmCommands.guest or not is_finite(GameClock.elapsed_days) or day < 0 or day > PuckerCase.MAX_DAY or day != GameClock.get_day_index() \
			or slot < 0 or slot >= HOURS.size() or bay < 0 or bay >= 3 or (who != farm.HOST_PLAYER_ID and who not in farm.guest_ids.values()):
		return "Check the date on the chart."
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if farm.place_of(who) != ZonePresence.FARM or farm._walkers().is_in_area(who) or farm._walkers().is_riding(who) or not bank(foot) or not farm._walkers().spot(farm._walkers().out[who]).is_finite():
		return "Stand on the riverbank."
	var at: Vector2 = position_at(day, slot, GameClock.elapsed_days)
	var post: Dictionary = farm.bottle_post
	# A copy: a refusal must leave the saved row alone.
	var reads: PackedInt32Array = receipts(post, who).duplicate()
	var code: int = 3 * day + slot
	var right: int = answer(day, slot, farm.world_seed)
	if at.is_finite() and code in reads and right == bay:
		return ALREADY
	# The chart stays open while the bottle drifts, so any spot from the last GRACE_MIN minutes counts.
	var slack: float = 0.0 if who == farm.HOST_PLAYER_ID else CoopWalkers.AREA_SLACK_M
	if not at.is_finite() or not _was_near(foot, day, slot, REACH + slack) or code in reads:
		return "Try the reeds when it drifts past."
	if right != bay:
		return WRONG
	var next: Dictionary = {"total": post.get("total", 0) + 1, "readers": post.get("readers", {}).duplicate()}
	reads.append(code)
	next.readers[who] = reads
	if not valid(next, farm.guest_ids.values()):
		return "The log is full."
	farm.bottle_post = next
	farm._award_xp("read_bottle", who)
	farm.bottles_changed.emit()
	return ""


static func _was_near(foot: Vector2, day: int, slot: int, reach: float) -> bool:
	for back: int in GRACE_MIN + 1:
		if foot.distance_to(position_at(day, slot, GameClock.elapsed_days - back / 1440.0)) <= reach:
			return true
	return false


static func letter(reads: PackedInt32Array, day: int, slot: int) -> String:
	var index: int = reads.find(day * 3 + slot)
	return "" if index < 0 else LETTERS[index % LETTERS.size()]


static func shelves(total: int) -> int:
	return SHELVES.filter(func(step: int) -> bool: return step <= total).size()

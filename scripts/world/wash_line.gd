class_name WashLine
extends RefCounted

const COUNT := 3
const WAIT := 180
const LATER := "That load is gone."
const NAMES := ["Enormous sock", "Quilted vest", "Patched tea towel", "Very Important Pajamas"]
const Mode := MinigameSettings.Mode
# Cell centers in Market Square, by East Post and Works Yard, then by Science Plaza with spares.
# Few spots stay clear on every farm. The first of each of the first two rings does, so two lines
# can always stand. The racks sit at an angle, so those two neighbors don't touch.
# Check the routes and the lines on each day in test_wash_line.
const POINTS := [
	[Vector2(1, -31), Vector2(81, 37), Vector2(99, 37)],
	[Vector2(3, -31), Vector2(-19, 101), Vector2(-27, 85), Vector2(-27, 91), Vector2(-27, 93)],
	[Vector2(-27, -57), Vector2(-27, -55), Vector2(-1, -33), Vector2(-5, -37), Vector2(-7, -43), Vector2(-5, -49)]]

static func place(farm: Node, slot: int, day: int) -> Vector2:
	var ring: Array = POINTS[slot]
	var world: int = farm.world_seed
	var start := ZoneDepth.draw(ZoneDepth.stream(world, "basket", slot, day), 0, ring.size())
	var sites := MugTrays._sites(world, day) + SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	var ground := FarmBorders.open_ground(world)
	for i: int in ring.size():
		var at: Vector2 = ring[(start + i) % ring.size()]
		var cell := Terrain.cell_at(at)
		if cell not in paths or cell in ground.dressing or not OldShapes.open(farm, at):
			continue
		if not ground.is_free(at, 1.2, {}) or sites.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4):
			continue
		if not SurfaceScatter.cell_props(world, floori(at.x / SurfaceScatter.CELL_M), floori(at.y / SurfaceScatter.CELL_M)).is_empty():
			continue
		var level := true
		for x: int in range(-1, 2):
			for z: int in range(-1, 2):
				if absf(Terrain.height(at + Vector2(x, z), farm.dug) - Terrain.height(at, farm.dug)) > 0.1:
					level = false
		if level:
			return at
	return Vector2.INF

static func deal(world: int, day: int, slot: int) -> Dictionary:
	var seed_value := ZoneDepth.stream(world, "wash", slot, day)
	var roll := ZoneDepth.draw(seed_value, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		roll -= int(Fishing.rarity_weight(tier))
		if roll < 0:
			rarity = tier
			break
	var items: Array[int] = []
	var first := ZoneDepth.draw(seed_value, 1, 4)
	for i: int in 6 + ZoneDepth.draw(seed_value, 2, 3):
		items.append((first + i) % 4)
	return {"seed": seed_value, "items": items, "rarity": rarity}

# A gust delays the crossing. The marker and the host use the same millisecond window.
static func swing(row: Dictionary, index: int, level: int, mode: int) -> Dictionary:
	var gust := index % 3 == 1
	var mid := 2950 + ZoneDepth.draw(row.seed, 3 + index, 551) + (750 if gust else 0)
	var speed := MinigameSettings.speed_factor(mode)
	var width := (560 + mini(level, 50) * 3) * MinigameSettings.sweet_factor(mode)
	return {"gust": gust, "mid": roundi(mid / speed), "width": roundi(width / speed)}

static func caught(beat: Dictionary, ms: int) -> bool:
	return absi(ms - beat.mid) <= beat.width

# The walking pose can arrive before the guest knows the day or even the seed.
static func pose_id(turn: Dictionary) -> String:
	var a: Dictionary = turn.answer
	return "%d:%d:%d:%d:%s:%d" % [turn.at.x, turn.at.y, a.pinned, int(a.reverse), a.hat, a.get("kind", 0)]

static func valid_pose(id: String, phase: String) -> bool:
	var parts := id.split(":")
	if parts.size() != 6 or parts[5] not in ["0", "1", "2", "3"] or phase not in ["", "peg", "cheer"] or parts[3] not in ["0", "1"]:
		return false
	for i: int in 2:
		var n := parts[i].to_int()
		if str(n) != parts[i] or absi(n) >= Terrain.HALF_M or n % 2 == 0:
			return false
	var target := parts[4].trim_prefix("player_")
	return parts[2] == str(clampi(parts[2].to_int(), 0, 8)) and (parts[4] == "" or
		(target.to_int() > 0 and parts[4] == "player_" + str(target.to_int())))

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	var parts := id.split(":")
	var find := {"at": Vector2(parts[0].to_int(), parts[1].to_int()), "wash": parts[2].to_int(),
		"reverse": parts[3] == "1", "hat": parts[4], "kind": parts[5].to_int()}
	KnockStones.queue_pose(walkers, who, phase, mode, find)

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._wash_turns:
		var turn: Dictionary = walkers.farm._wash_turns[who]
		if turn.answer.mode != Mode.OFF:
			walkers.session.tell_pick(who, "wash", pose_id(turn), "peg", turn.answer.mode, player)

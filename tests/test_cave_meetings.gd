extends RefCounted

const Deposits: GDScript = preload("res://tests/test_crawl_deposits.gd")
# Hash of all sixty daily farm layouts per seed, recorded on fc49c114.
const FARM: Dictionary[int, int] = {0: 3514921447, 7: 55196414, 99: 3800666714, 384: 84826835, 424242: 2764618102}


func test_sixty_days() -> String:
	var seen: Dictionary = {}
	for world_seed: int in FARM:
		var days: Array[int] = []
		var empty: Dictionary = {}
		for day: int in 60:
			days.append(hash(Meetings.for_day(world_seed, day)))
			var today := Meetings.cave_for_day(world_seed, day)
			if today.size() != 4 or today != Meetings.cave_for_day(world_seed, day):
				return "Expected four repeatable meetings on day %d." % day
			var caves: Array[String] = []
			var gifts := 0
			for m: Dictionary in today:
				if m.area in caves or m.id != m.kind or m.area != Meetings.CAVES[m.kind].area:
					return "Repeated or misplaced animal %s." % m
				caves.append(m.area)
				if m.gift in ["stone", "seed_stock"]:
					gifts += 1
				elif m.gift != "":
					return "Unknown gift."
				var area := WalkArea.get_area(m.area)
				var cell: Vector2i = m.cell
				if m.at != area.cell_to_world(cell):
					return "Off center."
				if cell not in seen.get_or_add(m.id, []):
					seen[m.id].append(cell)
					var why := _site(area, cell)
					if why != "":
						return "%s %s %s" % [area.id, cell, why]
			if gifts != 1:
				return "Expected one gift."
			for id: String in HandMining.NODES:
				empty[id] = 0 if id in caves else int(empty.get(id, 0)) + 1
				if empty[id] > 10:
					return id + " stayed empty."
		if hash(days) != FARM[world_seed]:
			return "Changed the farm draw for %d." % world_seed
	for kind: String in Meetings.CAVES:
		if seen.get(kind, []).size() != Meetings.CAVES[kind].cells.size():
			return "Not all sites came up for " + kind
	return ""


func _site(area: WalkArea, cell: Vector2i) -> String:
	if area.char_at(cell) != "." or cell.distance_to(area.hatch_cell) < 2 or cell in Deposits.new()._used(area):
		return "Occupied floor."
	if cell in area.thin_air or cell in area.blast.get("cells", []) or area.nodes.any(func(n: Dictionary) -> bool: return n.cell == cell):
		return "Hazard or deposit."
	var before := WalkAreaState.new(area).reachable(area.spawn_cell)
	if not before.erase(cell):
		return "Behind a puzzle."
	var blocked := Deposits.Blocked.new(area)
	blocked.excluded = cell
	return "" if blocked.reachable(area.spawn_cell) == before else "No way past."

class_name Meetings
extends RefCounted

const CLEAR: float = 4.0
const KINDS: Dictionary[String, Dictionary] = {
	"chicks": {"animal": "hen", "count": 4, "spots": 1, "ring": false, "night": false, "radius": 1.6},
	"lookout": {"animal": "goat", "count": 1, "spots": 1, "ring": false, "night": false, "radius": 0.0},
	"pair": {"animal": "rabbit", "count": 2, "spots": 2, "ring": true, "night": false, "radius": 0.0},
	"file": {"animal": "goat", "count": 4, "spots": 1, "ring": true, "night": false, "radius": 2.4},
	"far_hen": {"animal": "hen", "count": 1, "spots": 1, "ring": true, "night": false, "radius": 0.0},
	"night_rabbits": {"animal": "rabbit", "count": 3, "spots": 2, "ring": false, "night": true, "radius": 1.3},
	"sleepers": {"animal": "goat", "count": 2, "spots": 1, "ring": true, "night": true, "radius": 0.0},
}


# Small, hand-picked resting places. Even with the cell closed, the first visitor
# can get to every other cell. The ice maze has just one such empty end.
const CAVES: Dictionary[String, Dictionary] = {
	"mine_hen": {"area": MineCrawl.ID, "animal": "hen", "cells": [Vector2i(1, 3), Vector2i(1, 4), Vector2i(1, 5)]},
	"lava_goat": {"area": LavaCrawl.ID, "animal": "goat", "cells": [Vector2i(1, 4), Vector2i(3, 5), Vector2i(5, 5)]},
	"ice_rabbits": {"area": IceCrawl.ID, "animal": "rabbit", "cells": [Vector2i(3, 3)]},
	"valles_goat": {"area": VallesCrawl.ID, "animal": "goat", "cells": [Vector2i(3, 7), Vector2i(5, 7), Vector2i(6, 7)]},
	"aquifer_rabbits": {"area": AquiferCrawl.ID, "animal": "rabbit", "cells": [Vector2i(2, 4), Vector2i(3, 4)]},
	"olympus_hen": {"area": OlympusCrawl.ID, "animal": "hen", "cells": [Vector2i(4, 5), Vector2i(9, 5)]},
	"polar_rabbit": {"area": PolarCrawl.ID, "animal": "rabbit", "cells": [Vector2i(5, 6), Vector2i(9, 6), Vector2i(16, 6)]},
}


const ROOMS: Dictionary[String, Dictionary] = {
	"song_rabbit": {"area": SingingCave.ID, "animal": "rabbit", "cells": [Vector2i(1, 10), Vector2i(15, 10)]},
	"gallery_goat": {"area": LowerGallery.ID, "animal": "goat", "cells": [Vector2i(13, 11), Vector2i(14, 11)]},
	"garden_hen": {"area": WinterGarden.ID, "animal": "hen", "cells": [Vector2i(3, 9), Vector2i(5, 9)]},
	"locker_hen": {"area": DeepLockers.ID, "animal": "hen", "cells": [Vector2i(3, 5), Vector2i(4, 4)]},
	"barrel_goat": {"area": NumberNought.ID, "animal": "goat", "cells": [Vector2i(5, 9), Vector2i(8, 8)]},
	"snow_rabbits": {"area": WhiteWalk.ID, "animal": "rabbit", "cells": [Vector2i(2, 9), Vector2i(10, 17)]},
}


static func has_room(area_id: String) -> bool:
	return ROOMS.values().any(func(spec: Dictionary) -> bool: return spec.area == area_id)


static func room_open(farm: Node, area_id: String) -> bool:
	match area_id:
		SingingCave.ID: return EchoCase.open(farm)
		LowerGallery.ID: return LowerGallery.is_open(farm)
		WinterGarden.ID: return WinterGarden.is_open(farm)
		DeepLockers.ID: return DeepLockers.is_open(farm)
		NumberNought.ID: return NumberNought.is_open(farm)
		WhiteWalk.ID: return WhiteWalk.is_open(farm)
	return false


static func rooms_for_day(world_seed: int, day: int) -> Array[Dictionary]:
	# Deal the same two groups every day. Only the resting place changes on a return.
	var bag := ROOMS.keys()
	var deal := ZoneDepth.stream(world_seed, "rooms", 0, 0)
	var roll := ZoneDepth.stream(world_seed, "room_meetings", 0, day)
	var today: Array[Dictionary] = []
	for i: int in ROOMS.size():
		var kind: String = bag.pop_at(ZoneDepth.draw(deal, i, bag.size()))
		if i % 2 != day % 2:
			continue
		var spec: Dictionary = ROOMS[kind]
		var area := WalkArea.get_area(spec.area)
		var cells := _open_cells(area, spec.cells)
		if cells.is_empty():
			continue
		var cell := cells[ZoneDepth.draw(roll, i, cells.size())]
		today.append({"id": kind, "kind": kind, "area": area.id, "cell": cell, "at": area.cell_to_world(cell), "gift": ""})
	return today


static func cave_for_day(world_seed: int, day: int) -> Array[Dictionary]:
	# One cave is due today. Leave tomorrow's out so the four always change.
	var bag := CAVES.keys()
	var today: Array[Dictionary] = []
	if bag.size() < 5:
		return today
	var start := ZoneDepth.draw(ZoneDepth.stream(world_seed, "caves", 0, 0), 0, bag.size())
	var due := posmod(start + day, bag.size())
	var first: String = bag[due]
	bag.erase(bag[(due + 1) % bag.size()])
	bag.erase(first)
	var roll := ZoneDepth.stream(world_seed, "cave_meetings", 0, day)
	for i: int in 4:
		var kind: String = first if i == 0 else bag.pop_at(ZoneDepth.draw(roll, 10 + i, bag.size()))
		var spec: Dictionary = CAVES[kind]
		var area := WalkArea.get_area(spec.area)
		var cells := _open_cells(area, spec.cells)
		if cells.is_empty():
			continue
		var cell := cells[ZoneDepth.draw(roll, i, cells.size())]
		today.append({"id": kind, "kind": kind, "area": area.id, "cell": cell, "at": area.cell_to_world(cell), "gift": ""})
	if not today.is_empty():
		today[ZoneDepth.draw(roll, 4, today.size())].gift = ["stone", "seed_stock"][ZoneDepth.draw(roll, 5, 2)]
	return today


static func _open_cells(area: WalkArea, sites: Array, state: WalkAreaState = null) -> Array[Vector2i]:
	var reach := (state if state != null else WalkAreaState.new(area)).reachable(area.spawn_cell)
	return bare_cells(area, sites.filter(func(cell: Vector2i) -> bool: return reach.has(cell)))


## The ones of `sites` that are floor with nothing else on them, whether or not anybody gets there yet.
static func bare_cells(area: WalkArea, sites: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in sites:
		if area.char_at(cell) == WalkArea.FLOOR and cell != area.spawn_cell and cell.distance_to(area.hatch_cell) >= 2:
			cells.append(cell)
	for target: Array in area.targets():
		cells.erase(target[2])
	for group: Array in [area.pieces, area.nodes, area.doors, area.fishing_spots, area.scenery, area.ladders,
			area.refills, area.valves, area.plates, area.pair_switches, area.look.get("lights", [])]:
		for part: Dictionary in group:
			cells.erase(part.cell)
	for door: Dictionary in SideRooms.doors_of(area.id, true):
		cells.erase(SideRooms.end_in(door, area.id).cell)
	for cell: Vector2i in area.air_refills + area.thin_air.keys() + area.blast.get("cells", []):
		cells.erase(cell)
	return cells


static func for_day(world_seed: int, day: int) -> Array[Dictionary]:
	return Forage.layout(world_seed, day).homes.duplicate(true)


static func place(world_seed: int, day: int, finds: Array[Dictionary], ground: FarmBorders.Taken) -> Array[Dictionary]:
	var roll := ZoneDepth.stream(world_seed, "meetings", 0, day)
	var side := ZoneDepth.draw(roll, 0, 4)
	var today := _homes(world_seed, day, finds, ground, side, true)
	var all: int = KINDS.values().reduce(func(sum: int, spec: Dictionary) -> int: return sum + spec.spots, 0)
	if today.size() < all:
		# Moving one family off the sand can crowd out a later one. Then the sand is open to all.
		var open := _homes(world_seed, day, finds, ground, side, false)
		if open.size() > today.size():
			today = open
	if not today.is_empty():
		today[ZoneDepth.draw(roll, 1, today.size())].gift = ["stone", "seed_stock"][ZoneDepth.draw(roll, 2, 2)]
	return today


static func _homes(world_seed: int, day: int, finds: Array[Dictionary], ground: FarmBorders.Taken, side: int, avoid_sand: bool) -> Array[Dictionary]:
	var today: Array[Dictionary] = []
	for kind: String in KINDS:
		var spec: Dictionary = KINDS[kind]
		for i: int in spec.spots:
			var id := "%s_%d" % [kind, i]
			# One rabbit family close to home and one in the ring.
			var ring: bool = spec.ring or (spec.night and i == 1)
			var cells: int = 80 * (Forage.BAND if ring else 80)
			var start := ZoneDepth.draw(ZoneDepth.stream(world_seed, id, 0, day), 0, cells)
			# Keep off the sand shelves, but hold the first spot there in case nothing else is free.
			var home := Vector2.INF
			for attempt: int in cells:
				var index := (start + attempt * 1931) % cells
				var at := Vector2(index % 80 * 2 - 79, index / 80 * 2 + (81 if ring else -79))
				if side >= 2:
					at.y = -at.y
				if side % 2 == 1:
					at = Vector2(at.y, at.x)
				var sandy: bool = avoid_sand and GameState.Castles.by_sand(at, CLEAR)
				if sandy and home.is_finite():
					continue
				# Scatter margins apply to the home. Check actual footprints across the whole circle.
				if not ground.is_free(at, CLEAR, {Terrain.cell_at(at): true}):
					continue
				if OuterFill.on_dealt_path(at, CLEAR) or BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + CLEAR:
					continue
				if FarmBorders._cells(at, CLEAR, 0).keys().any(func(c: Vector2i) -> bool: return ground.dressing.has(c)):
					continue
				if WildAnimals.HOME_SPOTS.values().any(func(p: Vector3) -> bool: return at.distance_to(Vector2(p.x, p.z)) < 15):
					continue
				if finds.any(func(f: Dictionary) -> bool: return at.distance_to(f.at) < 8):
					continue
				if today.any(func(m: Dictionary) -> bool: return at.distance_to(m.at) < 20):
					continue
				home = at
				if not sandy:
					break
			if home.is_finite():
				today.append({"id": id, "kind": kind, "at": home, "gift": ""})
			side = (side + 1) % 4
	return today


static func at_time(meeting: Dictionary, minutes: float) -> Vector2:
	return meeting.at + Vector2.from_angle(TAU * fposmod(minutes, 24.0) / 24.0) * float(KINDS[meeting.kind].radius)


static func record_problem(record: Variant) -> String:
	if not record is Dictionary:
		return "'animals_met' must be a dictionary."
	if record.is_empty():
		return ""
	if record.size() != 2 or not record.get("day") is int or record.day < 0 or not record.get("players") is Dictionary:
		return "'animals_met' needs a day and its players."
	for who: Variant in record.players:
		if not who is String or who.strip_edges() == "" or not record.players[who] is Array:
			return "'animals_met' needs a player and a list."
		var valid: Array[String] = []
		valid.assign(CAVES.keys() + ROOMS.keys() + MoonMeetings.KINDS.keys())
		for kind: String in KINDS:
			for i: int in KINDS[kind].spots:
				valid.append("%s_%d" % [kind, i])
		for id: Variant in record.players[who]:
			if not id is String or not valid.has(id):
				return "'animals_met' holds an unknown or repeated meeting."
			valid.erase(id)
	return ""

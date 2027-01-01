extends RefCounted
## Ground shared by the small farm games. Each one deals its spots from the same
## open places and keeps off the spots of the games before it in ORDER. It all
## comes from the seed and the day, so the host and a guest deal alike.

## A game may only ask about the games named before it.
const ORDER: Array[StringName] = [&"frost", &"core", &"asterisk", &"dew", &"grit", &"rabbit", &"radio", &"tortoise"]
## Far enough apart that two prompts never share a player.
const APART_M := 4.0

static var _key: Array = []
static var _fixed_key: Array = []
static var _fixed: Array = []
static var _ground: FarmBorders.Taken
static var _ground_world := 0
static var _base: Array[Vector2] = []
static var _open_of: FarmBorders.Taken
static var _open: Array[Vector2] = []


## What the games all keep clear of: finds, stands, doors, and the places the
## wash, puffs and boat baskets take on a bare farm.
static func fixed(world: int, day: int) -> Array:
	if _fixed_key == [world, day]:
		return _fixed
	var taken := MugTrays._sites(world, day).duplicate()
	for row: Array in MugTrays.POINTS + EggRuns.POINTS:
		taken.append_array(row)
	taken.append_array([LandMeasure.AIRLOCK, SurveyNails.POST, SurveyNails.BOARD, HonestyTin.AT,
		Fishing.RACK, Fishing.BENCH, Fishing.DINER, Fishing.FALLBACK, Vector2(21.2, 1.6), Vector2(-37, 18.6), LinBasketProp.footprint().get_center(),
		RiverSpeedQuest.LANDING, RiverSpeedQuest.STAND, RiverSpeedQuest.BOARD,
		StationProjects.board_at(), StationProjects.site_at(StationProjects.FOOTBRIDGE), StationProjects.site_at(StationProjects.FOOTBRIDGE, true)])
	var bare := _bare(world)
	taken.append_array(SurveyNails.spots(bare, day))
	taken.append_array(LinsDisplay.spots(world, day))
	for slot: int in PollenPuffs.COUNT:
		taken.append(PollenPuffs.place(bare, slot, day))
	for ring: Array in WashLine.POINTS:
		taken.append_array(ring)
	for slot: int in PuffBoat.COUNT:
		taken.append(PuffBoat.place(bare, slot, day))
	bare.free()
	taken.make_read_only()
	_fixed = taken
	_fixed_key = [world, day]
	return _fixed


static func _bare(world: int) -> Node:
	var bare: Node = GameState.get_script().new()
	bare.world_seed = world
	return bare


## Forage grid cells a walker can reach on the bare farm: dry, off roads and drawn
## walks, out of the kept lanes and pads, and clear of rovers and neighbours. The
## day does not change these. Ground that only scatter is kept off will do: the
## strictly empty cells are too few for every game at once.
static func _walkable(world: int) -> Array[Vector2]:
	var ground := FarmBorders.open_ground(world)
	if _ground_world == world and ground == _ground:
		return _base
	var bare := _bare(world)
	var paths := SurveyNails.paths(bare)
	bare.free()
	var kept := FarmBorders.keep_clear(world)
	_base = []
	var cells := Forage.WIDTH * Forage.WIDTH
	for i: int in cells:
		var at := Forage._candidate(i * 1931 % cells, 0, false)
		var cell := Terrain.cell_at(at)
		if cell not in paths or cell in ground.dressing or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0:
			continue
		if GameState.Castles.by_sand(at) or GolfCart.SITE.has_point(cell) or DrawnPaths.on_drawn_path(at, 0.96):
			continue
		if FarmEdges._cell_open(cell, kept) and ground.is_free(at, 0.96, {}) and RabbitCrossing.clear_route(at) and not AsteriskSays._traffic(at):
			_base.append(at)
	_ground_world = world
	_ground = ground
	return _base


## The walkable cells that are also clear of everything in fixed() today.
static func open(world: int, day: int) -> Array[Vector2]:
	var base := _walkable(world)
	if _key == [world, day] and _open_of == _ground:
		return _open
	var taken := fixed(world, day)
	var found: Array[Vector2] = []
	found.assign(base.filter(func(at: Vector2) -> bool: return not near(taken, at, APART_M)))
	found.make_read_only()
	_open = found
	_open_of = _ground
	_key = [world, day]
	return _open


static func near(points: Array, at: Vector2, gap: float) -> bool:
	return points.any(func(p: Vector2) -> bool: return p.distance_to(at) < gap)


## Every spot, spares included, of the games before `who`.
static func before(who: StringName, world: int, day: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for id: StringName in ORDER:
		if id == who:
			break
		match id:
			&"frost": out.append_array(FrostZippers.spots(world, day))
			&"core": out.append_array(CoreHalves.spots(world, day))
			&"asterisk": out.append_array(AsteriskSays.spots(world, day))
			&"dew": out.append_array(DewTrays.spots(world, day))
			&"grit": out.append_array(GritSieve.spots(world, day))
			&"rabbit": out.append_array(RabbitCrossing.spots(world, day))
			&"radio": out.append_array(SayAgainChet.spots(world, day))
	return out


## Deal up to `want` of `deck`, `gap` apart and off the earlier games' spots.
## A crowded day lets the spares stand closer to each other. A costly test of a
## place goes in `fits`, so only the places asked about are measured.
static func deal(who: StringName, world: int, day: int, deck: Array, want: int, gap: float, tight := APART_M, fits := Callable()) -> Array[Vector2]:
	var others := before(who, world, day)
	var out: Array[Vector2] = []
	for own: float in [gap, tight]:
		for at: Vector2 in deck:
			if out.size() >= want:
				return out
			if not near(out, at, own) and not near(others, at, APART_M) and (not fits.is_valid() or fits.call(at)):
				out.append(at)
	return out


## The open places in an order of this game's own.
static func shuffled(who: String, world: int, day: int) -> Array[Vector2]:
	var deck := open(world, day).duplicate()
	var roll := ZoneDepth.stream(world, who, 0, day)
	for i: int in range(deck.size() - 1, 0, -1):
		var j := ZoneDepth.draw(roll, i, i + 1)
		var swap: Vector2 = deck[i]
		deck[i] = deck[j]
		deck[j] = swap
	return deck

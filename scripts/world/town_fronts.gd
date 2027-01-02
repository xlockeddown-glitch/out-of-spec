class_name TownFronts
extends Node3D
## Closed shops round Station Square and cottages above the lake. Scenery, but solid.
##
## Nothing about them is saved or sent. Whether one stands follows from what every player's game
## already knows: the map seed, the day, what is dug, built and planted, and where people and vehicles
## are. So host and guest agree, also just after joining. Players' things and everything that can be
## found come first: a plot with any of it stays empty, and a front waits until nobody stands there.

const PATH := "res://data/town_fronts.json"

static var _table: Dictionary = {}
static var _shops: Array[Dictionary] = []
static var _plots: Array[Dictionary] = []
static var _by_cell: Dictionary[Vector2i, int] = {}
## Plots a seed leaves no room for: ore, boulders and small scenes were dealt there first.
static var _taken: Dictionary[int, bool] = {}
static var _taken_seed: int = -1
static var _taken_ready: bool = false
## Plots that today's games, animals and visitors need, for one farm.
static var _today: Dictionary[int, bool] = {}
static var _today_key: Array = []
## Goes up when anything that can move a place of the day has changed.
static var _changes: int = 0
## The ones in the scene, for the layers that draw small things on the ground.
static var _here: TownFronts

## Which fronts are on show now, in the order of the table.
var shown: Array[bool] = []
var bodies: Array[StaticBody3D] = []
## Called when a front comes or goes.
signal changed
var _poll_s: float = 0.0


# --- The plots --------------------------------------------------------------------

static func reset() -> void:
	_table.clear()
	_shops.clear()
	_plots.clear()
	_by_cell.clear()
	_taken_ready = false
	forget()


## Called by GameState whenever the ground or a book of places changes.
static func forget() -> void:
	_changes += 1


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _table


static func number(key: String) -> float:
	return float(table()["numbers"][key])


## Just the shops, still at the same indices in the combined list.
static func rows() -> Array[Dictionary]:
	plots()
	return _shops


## Both kinds use one cell index and one set of collision and clearance rules.
## Turns follow StreetKit. Zero faces south and 90 faces east.
static func plots() -> Array[Dictionary]:
	if _plots.is_empty():
		for shop: Dictionary in table()["fronts"]:
			_add_plot(shop)
			_shops.append(_plots.back())
		for cottage: Dictionary in Waterside.cottages()["cottages"]:
			_add_plot(cottage)
	return _plots


static func _add_plot(row: Dictionary) -> void:
	var at := Vector2(row["at"][0], row["at"][1])
	var turn: float = deg_to_rad(float(row["turn"]))
	var round_m: float = float(row.get("round", 0.0))
	var half := Vector2.ONE * round_m if round_m > 0.0 else Vector2(row["half"][0], row["half"][1])
	var plan := PackedVector2Array()
	if round_m > 0.0:
		for k: int in 16:
			plan.append(at + Vector2.from_angle(TAU * k / 16.0) * round_m)
	else:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			plan.append(at + (corner * half).rotated(-turn))
	var box := Rect2(plan[0], Vector2.ZERO)
	for p: Vector2 in plan:
		box = box.expand(p)
	var cells: Array[Vector2i] = []
	for cell: Vector2i in StreetKit.cells(box):
		if _meets(plan, Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M)):
			cells.append(cell)
			_by_cell[cell] = _plots.size()
	var plot := row.duplicate()
	plot.merge({"at": at, "turn": turn, "half": half, "round": round_m, "plan": plan, "box": box, "cells": cells}, true)
	_plots.append(plot)


static func _meets(plan: PackedVector2Array, box: Rect2) -> bool:
	return not Geometry2D.intersect_polygons(plan, PackedVector2Array([box.position, Vector2(box.end.x, box.position.y),
			box.end, Vector2(box.position.x, box.end.y)])).is_empty()


## The front whose plot holds this cell, or -1.
static func plot_at(cell: Vector2i) -> int:
	plots()
	return _by_cell.get(cell, -1)


## For RoverAutopilot, as [middle, half, turn]. Every plot, standing or not, so a route never changes with them.
static func hulls() -> Array[Array]:
	var out: Array[Array] = []
	for row: Dictionary in plots():
		out.append([row["at"], Vector2(-1.0, row["round"]) if row["round"] > 0.0 else row["half"], -row["turn"]])
	return out


## People's detours keep off every plot. FillTidy still paints the original shop layout.
static func boxes(include_cottages: bool = false) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for row: Dictionary in (plots() if include_cottages else rows()):
		out.append(row["box"])
	return out


## The solid part of the fronts that stand, in narrow upright boxes, for checks that know no turned ones.
static func solids(farm: Node) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for k: int in plots().size():
		if stands(farm, k):
			out.append_array(strips(k))
	return out


static func strips(k: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var box: Rect2 = plots()[k]["box"]
	var count: int = ceili(box.size.x / number("strip_m"))
	var wide: float = box.size.x / count
	for i: int in count:
		var left: float = box.position.x + wide * i
		var cut: Array[PackedVector2Array] = Geometry2D.intersect_polygons(plots()[k]["plan"], PackedVector2Array([
				Vector2(left, box.position.y - 1.0), Vector2(left + wide, box.position.y - 1.0),
				Vector2(left + wide, box.end.y + 1.0), Vector2(left, box.end.y + 1.0)]))
		for part: PackedVector2Array in cut:
			var strip := Rect2(part[0], Vector2.ZERO)
			for p: Vector2 in part:
				strip = strip.expand(p)
			out.append(strip)
	return out


# --- Who comes first --------------------------------------------------------------

## Whether front `k` stands on this farm now. The same answer on every player's game.
static func stands(farm: Node, k: int) -> bool:
	return not is_used(farm, k) and not seed_taken(farm.world_seed).has(k) and not today_taken(farm).has(k) and not is_busy(farm, k)


## Something of a player's is on the plot, or ore that grew back there.
static func is_used(farm: Node, k: int) -> bool:
	for cell: Vector2i in plots()[k]["cells"]:
		if k >= _shops.size() and Vector3i(cell.x, 0, cell.y) in farm.tilled_cells:
			return true
		if cell in farm.dug or cell in farm.new_pockets or farm.forage_covered((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M):
			return true
	return false


static func seed_taken(world_seed: int) -> Dictionary[int, bool]:
	if _taken_ready and _taken_seed == world_seed:
		return _taken
	var out: Dictionary[int, bool] = {}
	var ore: Dictionary = SurfaceScatter._seed_delta(world_seed).duplicate()
	ore.merge(Structures.Lots.cells())
	for rock: Vector2i in HillDressing.rocks(world_seed):
		ore[Terrain.cell_at(Vector2(rock))] = true
	var things: Array[Rect2] = [Rect2(StarBoard.site(world_seed), Vector2.ZERO).grow(StarBoard.DISK)]
	for prop: Dictionary in BigScatter.props(world_seed):
		things.append(Rect2(Vector2(prop["at"]), Vector2.ZERO).grow(maxf(prop["size"].x, prop["size"].z) * 0.5))
	# A scene stands where it was dealt or where it is drawn now. Both are kept.
	for piece: Dictionary in MapFillNear.dealt_layout(world_seed) + MapFillNear.layout(world_seed):
		if piece["place"] != &"":
			things.append(Rect2(piece["at"], Vector2.ZERO).grow(piece["radius"]))
	for k: int in plots().size():
		var row: Dictionary = _plots[k]
		if row.cells.any(func(cell: Vector2i) -> bool: return ore.has(cell)) \
				or (k >= _shops.size() and Waterside.cottage_reserved(row, world_seed)) \
				or _overlaps(row, things, 0.3):
			out[k] = true
	_taken = out
	_taken_seed = world_seed
	_taken_ready = true
	return out


## Most of the day's places are a long way off. Only clip polygons near the plot.
static func _overlaps(row: Dictionary, things: Array[Rect2], margin: float) -> bool:
	var near: Rect2 = row.box.grow(margin)
	for thing: Rect2 in things:
		if near.intersects(thing, true) and _meets(row.plan, thing.grow(margin)):
			return true
	return false


static func today_taken(farm: Node) -> Dictionary[int, bool]:
	var day: int = GameClock.get_day_index()
	var key: Array = [farm.get_instance_id(), farm.world_seed, day, _changes, farm.forage_night()]
	if key == _today_key:
		return _today
	var out: Dictionary[int, bool] = {}
	var ground: Dictionary[Vector2i, bool] = {}
	ground.merge(GameState.Castles.cells(GameState.Castles.site(farm), 2.0))
	ground.merge(GameState.Shoes.cells(GameState.Shoes.site(farm), 1.0))
	for cell: Vector2i in PingCase.pod_cells(PingCase.of(farm.second_state)) + NanaCase.kept_cells(NanaCase.of(farm.second_state)):
		ground[cell] = true
	var things: Array[Rect2] = places_today(farm, day)
	# The lake plots are also on ground where either dew morning can land. Tonight's lights count from
	# the morning on, so that a cottage never goes at dusk while somebody looks at it.
	var for_homes: Array[Rect2] = things.duplicate()
	for at: Vector2 in Waterside.lights_tonight(farm, day):
		if at.is_finite():
			for_homes.append(Rect2(at, Vector2.ZERO).grow(0.3))
	var fixed := MugTrays.FarmSpots.fixed(farm.world_seed, day)
	var finds: Array[Vector2] = MugTrays._sites(farm.world_seed, day)
	for k: int in plots().size():
		var row: Dictionary = _plots[k]
		if row.cells.any(func(cell: Vector2i) -> bool: return ground.has(cell)) \
				or _overlaps(row, things if k < _shops.size() else for_homes, number("keep_m")) \
				or (k >= _shops.size() and Waterside.cottage_covers(row, fixed, for_homes, finds)):
			out[k] = true
	# Looking a place up can write it down, which counts as a change.
	_today = out
	_today_key = [key[0], key[1], key[2], _changes, key[4]]
	return out


## The ground that today's small games, finds, animals and visitors use.
static func places_today(farm: Node, day: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var add: Callable = func(at: Vector2, half: Vector2 = Vector2.ONE * 0.3) -> void:
		if at.is_finite():
			out.append(Rect2(at - half, half * 2.0))
	for id: String in KeptSpots._games():
		var places: GDScript = KeptSpots._games()[id]
		for slot: int in places.COUNT:
			if places == PollenPuffs:
				add.call(PollenPuffs.site(farm, slot, day), PollenPuffs.deal(farm.world_seed, day, slot, 1).span.abs() + Vector2.ONE * 0.3)
			else:
				add.call(places.place(farm, slot, day))
	var visit: Dictionary = ShownFirst.today(farm)
	if not visit.is_empty():
		var game: Vector2 = ShownFirst.spot(farm, visit.game, visit.slot, day)
		if game.is_finite():
			add.call(GameVisitor.spot_by(farm, game, day))
	for at: Vector2 in SurveyNails.spots(farm, day) + OldShapes.sites(farm.world_seed, day):
		add.call(at)
	# The night lights are slow to work out, and nobody can see them by day.
	if farm.forage_night():
		for at: Vector2 in GameState.Gnats.spots(farm, day):
			add.call(at)
	add.call(Crockery.site(farm))
	if farm.well_state.has("site"):
		add.call(PatchQuests.stake_at(farm))
	for meeting: Dictionary in Meetings.for_day(farm.world_seed, day):
		add.call(meeting.at, Vector2.ONE * float(Meetings.KINDS[meeting.kind].radius))
	# What was written down for today stays kept, also while its game is not out.
	var book: Dictionary = KeptSpots._book(farm)
	if book.get("day") == day:
		for id: String in book.today:
			for slot: int in book.today[id]:
				add.call(book.today[id][slot])
	return out


## Someone or something that can move is inside the solid part right now. A front that stands keeps them out,
## so leaning on its wall doesn't count.
static func is_busy(farm: Node, k: int) -> bool:
	var plan: PackedVector2Array = plots()[k]["plan"]
	var middle: Vector2 = plots()[k]["at"]
	var slack: float = number("slack_m")
	for at: Vector2 in farm._build_walkers():
		if at.distance_to(middle) < 5.0 and PuckerLook.plan_gap_m(plan, at) < Walker.RADIUS_M - slack:
			return true
	for id: String in farm.rover_transforms:
		if id != GameState.TUNNEL_ROVER and not farm.rover_is_away(id) and _over(plan, middle, GolfCart._rover_at(farm, id), StonePieces.ROVER_HALF, slack):
			return true
	var small: Vector2 = GolfCart.flat(GolfCart.SIZE) * 0.5
	for cart: Transform3D in farm._cart_places():
		if _over(plan, middle, cart, small, slack):
			return true
	if farm == GameState:
		for cart: GolfCart in CoopWalkers.cart_nodes.values():
			if is_instance_valid(cart) and cart.is_inside_tree() and _over(plan, middle, cart.global_transform, small, slack):
				return true
	return false


static func _over(plan: PackedVector2Array, middle: Vector2, pose: Transform3D, half: Vector2, slack: float) -> bool:
	var at: Vector2 = GolfCart.flat(pose.origin)
	if at.distance_to(middle) > 6.0:
		return false
	var side: Vector2 = GolfCart.flat(pose.basis.x).normalized() * (half.x - slack)
	var ahead: Vector2 = GolfCart.flat(pose.basis.z).normalized() * (half.y - slack)
	return not Geometry2D.intersect_polygons(plan, PackedVector2Array([at - side - ahead, at + side - ahead, at + side + ahead, at - side + ahead])).is_empty()


## Why this cell can't be dug, or built on with `building`, because of a front that stands there, or "".
static func problem(farm: Node, cell: Vector2i, building: bool = false) -> String:
	var k: int = plot_at(cell)
	if k < 0 or not stands(farm, k):
		return ""
	var text := table() if k < _shops.size() else Waterside.cottages()
	return str(text["build" if building else "dig"])


## Whether a rover driving from `a` to `b` would run into a front that stands. One already there may leave.
static func blocks_route(farm: Node, a: Vector2, b: Vector2) -> bool:
	for k: int in plots().size():
		var plan: PackedVector2Array = plots()[k]["plan"]
		var was: float = PuckerLook.plan_gap_m(plan, a)
		if was < 8.0 and PuckerLook.plan_gap_m(plan, b) < minf(was, StonePieces.ROVER_HALF.x) and stands(farm, k):
			return true
	return false


# --- On the map -------------------------------------------------------------------

func _ready() -> void:
	name = "TownFronts"
	for row: Dictionary in plots():
		var look := MeshInstance3D.new()
		look.name = str(row["id"]).capitalize()
		look.mesh = look_of(row).mesh()
		look.transform = pose_of(row)
		look.visible = false
		look.add_child(_body_of(row))
		bodies.append(look.get_child(0))
		shown.append(false)
		add_child(look)
	for moved: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.crops_changed,
			GameState.farm_loaded, GameState.world_seed_changed]:
		moved.connect(refresh, CONNECT_DEFERRED)
	_here = self
	refresh()


func _exit_tree() -> void:
	if _here == self:
		_here = null


func _process(delta: float) -> void:
	_poll_s -= delta
	if _poll_s <= 0.0:
		refresh()


## Puts up the fronts that stand and takes down the others.
func refresh() -> void:
	_poll_s = number("poll_s")
	# Just after joining, a guest waits for the host's first word on who stands where.
	if GameState._walkers()._awaits_word:
		return
	var now: Array[bool] = []
	for k: int in plots().size():
		now.append(stands(GameState, k))
	if now == shown:
		return
	shown = now
	for k: int in now.size():
		(get_child(k) as Node3D).visible = now[k]
		bodies[k].collision_layer = Ford.LAYER_WORLD if now[k] else 0
	changed.emit()


## The cells under the fronts on show. What is only drawn on the ground there hides.
static func shown_cells() -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	if is_instance_valid(_here):
		for k: int in _here.shown.size():
			if _here.shown[k]:
				for cell: Vector2i in plots()[k]["cells"]:
					out[cell] = true
	return out


static func pose_of(row: Dictionary) -> Transform3D:
	var no_dig: Dictionary[Vector2i, int] = {}
	var heights: Dictionary[Vector2i, float] = {}
	var high: float = -INF
	for p: Vector2 in Array(row["plan"]) + [row["at"]]:
		high = maxf(high, RoadSurface.ground_m(p, no_dig, heights))
	return Transform3D(Basis(Vector3.UP, row["turn"]), Vector3(row["at"].x, high + number("floor_m"), row["at"].y))


static func look_of(row: Dictionary) -> StreetKit.Bag:
	if not row.has("board"):
		return StreetKit.model(StringName("waterside_cottage_" + row["id"]))
	var bag := StreetKit.Bag.new()
	bag.put(StreetKit.model(StringName("front_" + row["id"])), Transform3D.IDENTITY)
	for part: Array in [[row["words"], row["board"]], [row["note"], row["slate"]]]:
		var b: Array = part[1]
		bag.put(StreetKit.words(part[0], b[4], b[3]),
				Transform3D(Basis.IDENTITY, Vector3(b[0], b[1], b[2] + 0.012)))
	return bag


static func _body_of(row: Dictionary) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = 0
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var tall: float = number("high_m") + number("deep_m")
	if row["round"] > 0.0:
		var drum := CylinderShape3D.new()
		drum.radius = row["round"]
		drum.height = tall
		shape.shape = drum
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(row["half"].x * 2.0, tall, row["half"].y * 2.0)
		shape.shape = box
	shape.position.y = tall * 0.5 - number("deep_m")
	body.add_child(shape)
	return body

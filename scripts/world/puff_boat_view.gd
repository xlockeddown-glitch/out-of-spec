class_name PuffBoatView
extends Node3D

const LEAF := Color("82c653")
const PEA := Color("daf080")
const GOLD := Color("ffbe50")
const MELON := Color("f47964")
const WOOD := EggRunsView.WOOD
const CREAM := EggRunsView.CREAM
const INK := EggRunsView.INK
const POOL := Color("59b9bd")

static func basket(k: RoundKit) -> void:
	k.can(0.31, 0.4, 0.33, WOOD, Vector3(0, -0.06, 0))
	for i: int in 4:
		k.ring(0.32 + 0.025 * i, 0.041, EggRunsView.HONEY, Vector3.UP * (0.04 + i * 0.08))
	k.ring(0.32, 0.032, WOOD, Vector3.UP * 0.28, Vector3(90, 0, 0))
	for i: int in 3:
		k.leaf(0.53, 0.28, LEAF if i != 1 else PEA, Vector3(-0.27, 0.23, -0.18 + i * 0.14), Vector3(0, 0, 18))
	# Pleats between two wooden cheeks, with a brass nozzle.
	for i: int in 5:
		k.ball(Vector3(0.43, 0.082, 0.24), WOOD if i in [0, 4] else MELON, Vector3(0.07, 0.28 + i * 0.053, 0.23))
	k.rod(Vector3(0.2, 0.39, 0.23), Vector3(0.44, 0.39, 0.23), 0.054, GOLD)

static func jetty(k: RoundKit) -> void:
	for i: int in 4:
		k.box(Vector3(0.154, 0.13, 0.34), EggRunsView.HONEY, Vector3(i * 0.16 - 0.24, 0.04, 0))
	for side: int in [-1, 1]:
		k.can(0.055, 0.055, 0.24, WOOD, Vector3(0.29 * side, -0.06, 0.09))
	k.can(0.028, 0.028, 0.5, WOOD, Vector3(0, 0.08, -0.11))
	k.ball(Vector3.ONE * 0.087, GOLD, Vector3(0, 0.58, -0.11))
	k.box(Vector3(0.28, 0.17, 0.048), MELON, Vector3(0.13, 0.45, -0.11))
	k.box(Vector3(0.07, 0.07, 0.056), CREAM, Vector3(0.13, 0.45, -0.11), Vector3(0, 0, 45))

static func obstacle(k: RoundKit, i: int) -> void:
	if i == 1:
		k.ball(Vector3(0.41, 0.38, 0.32), KnockStonesView.CLAY[1])
		k.ball(Vector3(0.21, 0.28, 0.23), KnockStonesView.CLAY[2], Vector3(0.17, 0, 0.04))
	elif i == 2:
		k.ball(Vector3(0.34, 0.21, 0.19), GOLD)
		k.ball(Vector3(0.15, 0.24, 0.07), MELON, Vector3(-0.17, 0, 0))
		k.ball(Vector3.ONE * 0.046, INK, Vector3(0.09, 0.065, 0.06))
	else:
		k.can(0.2, 0.21, 0.045, LEAF, Vector3.DOWN * 0.024)
		for j: int in 6:
			k.leaf(0.125, 0.08, CREAM, Vector3.UP * 0.02, Vector3(0, j * 60, 20))
		k.ball(Vector3.ONE * 0.095, GOLD, Vector3.UP * 0.06)

static func hull(k: RoundKit, rider: int, other: bool) -> void:
	k.ball(Vector3(0.32, 0.14, 0.5), MELON if other else LEAF, Vector3.UP * 0.025)
	for side: int in [-1, 1]:
		k.leaf(0.58, 0.21, GOLD if other else PEA, Vector3(side * 0.084, 0.01, 0.26), Vector3(side * 36, 90, 0))
	if other:
		k.rod(Vector3(0, 0.05, -0.12), Vector3(0, 0.38, -0.12), 0.016, WOOD)
		k.box(Vector3(0.19, 0.11, 0.045), MELON, Vector3(-0.085, 0.33, -0.12))
	var tint: Color = [CREAM, MELON, GOLD][rider]
	k.ball(Vector3(0.21, 0.23, 0.16), tint, Vector3(0, 0.19, 0.04))
	if rider == 0:
		k.ball(Vector3(0.23, 0.24, 0.2), GOLD, Vector3(-0.048, 0.19, -0.07))
	elif rider == 1:
		k.ring(0.109, 0.021, CREAM, Vector3(0, 0.19, 0.06), Vector3(90, 0, 0))
	else:
		k.can(0.15, 0.15, 0.035, WOOD, Vector3.UP * 0.27)
		k.can(0.087, 0.065, 0.085, MELON, Vector3.UP * 0.29)
	for side: int in [-1, 1]:
		var eye := Vector3(side * 0.044, 0.215, 0.11)
		if rider == 0:
			k.rod(eye, eye + Vector3.UP * 0.1, 0.014, CREAM)
			eye.y += 0.1
		k.ball(Vector3.ONE * 0.039, INK, eye)

# Same toys on the bank and on the page. The paper river spreads the
# lanes out to keep a boat visible even at the smallest window size.
class Run extends Node3D:
	var slot: int
	var at: Vector2
	var row: Dictionary
	var page: bool
	var fish: Node3D
	var boats: Dictionary[String, MeshInstance3D] = {}
	var yaw: float

	func spot(x: float, y: float) -> Vector3:
		if page:
			return Vector3(x * 0.019, 0, 2.02 - y * 0.00404)
		var p := PuffBoat.point(slot, at, x * 0.01, y * 0.001)
		var height := Terrain.WASH_LEVEL_M + CuteNearLook.WATER_LIFT_M if slot == PuffBoat.FORD else WestRiver.level_m(p) + RiverLook.WATER_LIFT_M
		return Vector3(p.x, height, p.y)

	func build(index: int, bank: Vector2, deal: Dictionary, paper: bool) -> void:
		slot = index
		at = bank
		row = deal
		page = paper
		if page:
			RoundKit.node(self, "River", "puff_river", func(k: RoundKit) -> void:
				k.box(Vector3(6.32, 0.22, 6.5), POOL, Vector3.DOWN * 0.11, Vector3.ZERO, 0.52)
				for side: int in [-1, 1]:
					k.box(Vector3(0.7, 0.32, 6.24), EggRunsView.HONEY, Vector3(side * 2.84, -0.08, 0), Vector3.ZERO, 0.33)
					for i: int in 8:
						k.ball(Vector3(0.43, 0.01, 0.07), EggRunsView.ENAMEL, Vector3(side * (1.25 + sin(i) * 0.9), 0.006, i * 0.69 - 2.4)))
		else:
			var stand := RoundKit.node(self, "Basket", "puff_basket", PuffBoatView.basket, ForageView._ground(at))
			stand.quaternion = Quaternion(Vector3.UP, ForageView.lean(at))
			# Match the farm mesh diagonal even across a cell corner.
			var low := Vector2i(at.floor())
			var t := at - Vector2(low)
			var sign_step := 1 if t.x + t.y <= 1.0 else -1
			if sign_step < 0:
				low += Vector2i.ONE
				t = Vector2.ONE - t
			stand.position.y = Terrain.point_height(low, GameState.dug) * (1.0 - t.x - t.y) \
				+ Terrain.point_height(low + Vector2i.RIGHT * sign_step, GameState.dug) * t.x \
				+ Terrain.point_height(low + Vector2i.DOWN * sign_step, GameState.dug) * t.y
			var way := at.direction_to(PuffBoat.CENTERS[slot])
			yaw = atan2(-way.x, -way.y)
		var dock := RoundKit.node(self, "Jetty", "puff_jetty", PuffBoatView.jetty, spot(row.goal, 1090 if page else 1130 if slot == PuffBoat.FORD else 1070))
		dock.rotation.y = yaw
		dock.scale = Vector3(2, 1, 1) if page else Vector3(1, 0.54, 1)
		for i: int in PuffRun.MARKS.size():
			var toy := RoundKit.node(self, "Toy", "puff_toy%d" % i, PuffBoatView.obstacle.bind(i),
				spot(PuffRun.lane(row, i, 0), PuffRun.MARKS[i]))
			toy.scale = Vector3.ONE * (1.6 if page else 0.78)
			if i == 2:
				fish = toy

	func sail(who: String, x: float, y: float, age: float, spin: float, wave: bool) -> void:
		if who not in boats:
			var other := who != GameState.local_player_id
			var leaf := RoundKit.node(self, "Boat", "leaf%d_%s" % [row.rider, other], PuffBoatView.hull.bind(row.rider, other))
			RoundKit.node(leaf, "Hand", "puff_hand", func(k: RoundKit) -> void:
				k.rod(Vector3.ZERO, Vector3(0.072, 0.064, 0), 0.022, CREAM)
				k.ball(Vector3.ONE * 0.065, CREAM, Vector3(0.072, 0.064, 0)), Vector3(0.077, 0.18, 0.06))
			RoundKit.node(leaf, "Splash", "puff_splash", func(k: RoundKit) -> void:
				k.ring(0.29, 0.018, CREAM, Vector3.ZERO, Vector3.ZERO, 20, 0.6))
			leaf.scale = Vector3.ONE * (1.73 if page else 0.86)
			boats[who] = leaf
		var boat := boats[who]
		boat.show()
		boat.position = spot(x, y)
		var still := GameSettings.reduced_effects()
		boat.rotation.y = yaw + (0.0 if still else spin * TAU)
		var hand := boat.get_child(0) as Node3D
		hand.rotation.z = (0.5 if still else sin(age * 13)) if wave else -1.0
		var splash := boat.get_child(1) as Node3D
		splash.visible = not still and spin > 0
		splash.scale = Vector3.ONE * (2.0 - spin)
		if not still:
			boat.position.y += sin(age * 4) * 0.014

	func show_friends(age: float, delta: float) -> Dictionary:
		var fleet := PuffBoat.fleet(slot)
		for who: String in boats:
			if who not in fleet and (who != GameState.local_player_id or (not page and not fleet.is_empty())):
				boats[who].hide()
		for who: String in fleet:
			if page and who == GameState.local_player_id:
				continue
			var other: Dictionary = fleet[who]
			var before := boats[who].position if who in boats else spot(0, 0)
			sail(who, other.x, other.y, age, 0, other.wave)
			boats[who].position = before.lerp(boats[who].position, minf(1, delta * 6))
		return fleet

var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var runs: Dictionary[int, Run] = {}
var day: int
var _age := 0.0

func _ready() -> void:
	for changed: Signal in [GameState.puff_boats_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	gone = ClearedSpots.of(self, PuffBoat.COUNT, func() -> Dictionary: return KnockStones.today(GameState.puff_boats, day),
		func(slot: int) -> Node3D: return runs.get(slot))
	refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	var done: Array = KnockStones.today(GameState.puff_boats, day).get("done", {}).get(GameState.local_player_id, [])
	left.clear()
	for run: Run in runs.values():
		run.hide()
		run.queue_free()
	runs.clear()
	for slot: int in PuffBoat.COUNT:
		var at := PuffBoat.place(GameState, slot, day)
		if not at.is_finite():
			continue
		if slot not in done:
			left[slot] = at
		var run := Run.new()
		runs[slot] = run
		add_child(run)
		run.build(slot, at, PuffRun.deal(GameState.world_seed, day, slot, 1, 0), false)
	gone.tidy()

func target() -> Dictionary:
	for slot: int in runs:
		if not PuffBoat.near(GameState, GameState.local_player_id, runs[slot].at):
			continue
		if slot in left or PuffBoat.fleet(slot).values().any(func(f: Dictionary) -> bool: return not f.wave):
			return {"at": ForageView._ground(runs[slot].at), "action": &"interact", "puff": slot,
				"verb": "Puff the little boat" if slot in left else "Puff for a friend"}
	return {}

func _process(delta: float) -> void:
	if day != GameClock.get_day_index():
		refresh()
	_age += delta
	for run: Run in runs.values():
		if run.show_friends(_age, delta).is_empty():
			run.sail(GameState.local_player_id, 0, 0, _age, 0, false)

class_name PollenPuffsView
extends Node3D

const WOOD := EggRunsView.WOOD
const CREAM := EggRunsView.CREAM
const JADE := EggRunsView.FELT
const GOLD := Color("ffb32e")
const PINK := Color("ff8591")
const INK := MugTraysView.INK

var day: int
var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var pots: Array[MeshInstance3D] = []
var puffs: Array[MeshInstance3D] = []
var _spots: Dictionary[int, Dictionary] = {}
var _ring: MeshInstance3D
var _age := 0.0
var _playing := -1

func _ready() -> void:
	for slot: int in PollenPuffs.COUNT:
		var pot := MeshInstance3D.new()
		add_child(pot)
		pots.append(pot)
		var puff := MeshInstance3D.new()
		pot.add_child(puff)
		puffs.append(puff)
	_ring = RoundKit.node(self, "Breeze", "pollen_ring", func(k: RoundKit) -> void:
		k.ring(0.75, 0.055, CREAM)
		for s: int in [-1, 1]:
			k.rod(Vector3(0, 0.05, -0.92), Vector3(s * 0.28, 0.05, -0.64), 0.076, JADE))
	_ring.hide()
	for changed: Signal in [GameState.pollen_puffs_changed, GameState.world_seed_changed, GameState.terrain_changed,
			GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	GameState.carts_changed.connect(_check_carts)
	GameState.farm_loaded.connect(stop)
	gone = ClearedSpots.of(self, PollenPuffs.COUNT, func() -> Dictionary: return KnockStones.today(GameState.pollen_puffs, day),
		func(slot: int) -> Node3D: return pots[slot])
	refresh()

func stop() -> void:
	_playing = -1
	_ring.hide()
	refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	var done: Array = KnockStones.today(GameState.pollen_puffs, day).get("done", {}).get(GameState.local_player_id, [])
	_spots.clear()
	for slot: int in pots.size():
		var at := PollenPuffs.site(GameState, slot, day)
		var pot := pots[slot]
		pot.visible = at.is_finite()
		if not pot.visible:
			continue
		pot.position = ForageView._ground(at)
		var vent := slot == 3
		var full := slot in done
		pot.mesh = RoundKit.made("pollen_pot_%s_%s" % [vent, full], _pot.bind(vent, full))
		var row := PollenPuffs.deal(GameState.world_seed, day, slot, 1)
		_spots[slot] = {"at": at, "row": row, "full": full}
		if slot != _playing:
			puffs[slot].visible = not full
			puffs[slot].mesh = cluster(row.gold)
	_check_carts()

# Driving can send a change every tick. A pot with a cart beside it stays where it is and waits.
func _check_carts() -> void:
	left.clear()
	for slot: int in _spots:
		var spot := _spots[slot]
		spot.parked = not PollenPuffs.clear_of_carts(GameState, spot.at, spot.row)
		if not spot.parked and not spot.full:
			left[slot] = spot.at
	if _playing not in left:
		_ring.hide()
	gone.tidy()

func cart_blocks(slot: int, at: Vector2) -> bool:
	return slot in _spots and _spots[slot].at == at and _spots[slot].get("parked", false)

func target() -> Dictionary:
	for slot: int in left:
		if OldShapes.near(GameState, GameState.local_player_id, left[slot]):
			return {"at": pots[slot].position, "verb": "Catch pollen with a soft paddle", "action": &"interact", "pollen": slot}
	return {}

func _process(delta: float) -> void:
	if day != GameClock.get_day_index():
		stop()
	var still := GameSettings.reduced_effects()
	_age += delta
	for slot: int in left:
		if slot != _playing:
			var t := _age + slot * 2.4
			puffs[slot].position = Vector3(0, 1.36, 0) if still else Vector3(sin(t) * 0.46, 1.36 + cos(t * 2) * 0.12, 0)

# Aiming is local to each player's paddle. Friends may be on another trip.
func aim(slot: int, row: Dictionary, step: int, fraction: float) -> void:
	_playing = slot
	var goal := PollenPuffs.goal(row, step)
	var wind: Vector2 = row.puffs[step / 2].normalized()
	_ring.show()
	_ring.position = ForageView._ground(left[slot] + goal) + Vector3.UP * 0.08
	_ring.rotation.y = atan2(-wind.x, -wind.y) + (PI if step % 2 else 0.0)
	var puff := puffs[slot]
	puff.visible = step % 2 == 0
	if puff.visible:
		var t := 1.0 if GameSettings.reduced_effects() else fraction
		var at := goal + wind * (1 - t) * 0.92 + wind.orthogonal() * sin(t * PI) * 0.26
		# The ground out there can be higher or lower than at the pot.
		var rise := ForageView._ground(left[slot] + goal).y - pots[slot].position.y
		puff.position = Vector3(at.x, rise + (0.92 if row.gold else 1.22) + (1 - t) * 0.47, at.y)

static func cluster(gold: bool) -> ArrayMesh:
	return RoundKit.made("pollen_gold" if gold else "pollen_fluff", _cluster.bind(gold))

static func _cluster(k: RoundKit, gold: bool) -> void:
	var tint := GOLD if gold else CREAM
	k.ball(Vector3.ONE * 0.52, tint)
	for i: int in (9 if gold else 6):
		var side := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / (9 if gold else 6))
		var at := side * 0.23 + Vector3.UP * (0.12 if i % 2 else -0.09)
		k.ball(Vector3.ONE * (0.39 if gold else 0.29), tint.lightened(0.12 * (i % 3)), at)
		k.ball(Vector3.ONE * 0.095, CREAM if gold else GOLD, at * 2.25)

static func _pot(k: RoundKit, vent: bool, full: bool) -> void:
	var clay := EggRunsView.ENAMEL if vent else EggRunsView.RED
	k.can(0.37, 0.53, 0.71, clay, Vector3.DOWN * 0.03)
	k.ring(0.5, 0.084, CREAM, Vector3.UP * 0.65)
	k.ring(0.39, 0.038, JADE, Vector3.UP * 0.12)
	k.can(0.43, 0.43, 0.025, GOLD if full else WOOD, Vector3.UP * 0.68)
	for s: int in [-1, 1]:
		k.ball(Vector3(0.084, 0.13, 0.084), INK, Vector3(s * 0.15, 0.4, 0.437))
		k.ball(Vector3(0.11, 0.064, 0.08), PINK, Vector3(s * 0.26, 0.32, 0.36))
		k.leaf(0.45, 0.28, JADE, Vector3(s * 0.32, 0.55, 0), Vector3(0, 0, 90 - s * 67))
	if vent:
		for i: int in 3:
			k.box(Vector3(0.38, 0.06, 0.28), CREAM, Vector3(0, 0.75 + i * 0.09, -0.36), Vector3(-15, 0, 0))
	for i: int in (5 if full else 2):
		var at := Vector3(-0.31 if i == 0 else 0.31, 0.88, -0.11) if i < 2 else Vector3(0.21 * (i - 3), 1.21 if i == 3 else 0.96, 0.16)
		k.rod(Vector3.UP * 0.5, at, 0.035, JADE)
		for j: int in 5:
			k.ball(Vector3.ONE * 0.17, PINK if i % 2 else CREAM, at + Vector3.UP.rotated(Vector3.BACK, TAU * j / 5) * 0.116)
		k.ball(Vector3.ONE * 0.16, GOLD, at + Vector3.BACK * 0.056)

static func paddle(k: RoundKit) -> void:
	k.rod(Vector3.BACK * 0.09, Vector3.FORWARD * 0.44, 0.054, WOOD)
	k.ball(Vector3(0.5, 0.16, 0.53), JADE, Vector3.FORWARD * 0.5)
	k.ring(0.204, 0.048, CREAM, Vector3(0, 0.05, -0.5))
	k.ball(Vector3(0.38, 0.15, 0.38), PINK, Vector3(0, 0.062, -0.5))
	for i: int in 8:
		var at := Vector3(0, 0.094, -0.5) + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8) * 0.2
		k.ball(Vector3.ONE * 0.045, GOLD, at)

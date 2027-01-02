class_name RabbitCrossingView
extends Node3D

const Art := preload("res://scripts/world/meeting_models.gd")
const WOOD := EggRunsView.WOOD
const HONEY := EggRunsView.HONEY
const PIPE := EggRunsView.ENAMEL
const RIM := EggRunsView.FELT

var day: int
var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var _shown: Dictionary[int, Node3D] = {}
var _hinges: Dictionary[int, Node3D] = {}

func _ready() -> void:
	for changed: Signal in [GameState.rabbit_crossings_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	gone = ClearedSpots.of(self, RabbitCrossing.COUNT, func() -> Dictionary: return KnockStones.today(GameState.rabbit_crossings, day),
		func(slot: int) -> Node3D: return _shown.get(slot))
	refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	var done: Array = KnockStones.today(GameState.rabbit_crossings, day).get("done", {}).get(GameState.local_player_id, [])
	left.clear()
	for slot: int in RabbitCrossing.COUNT:
		var at := RabbitCrossing.place(GameState, slot, day)
		if at.is_finite() and slot not in done:
			left[slot] = at
		var pos := ForageView._ground(at) if at.is_finite() else Vector3.INF
		var site := [GameState.world_seed, day, pos, slot in done]
		if slot in _shown:
			var old: Node3D = _shown[slot]
			if old.get_meta("site") == site:
				continue
			old.hide()
			old.queue_free()
			_shown.erase(slot)
			_hinges.erase(slot)
		if at.is_finite():
			var root := RoundKit.node(self, "Crossing", "rabbit_drain", _drain, pos, Vector3.UP * 45)
			root.set_meta("site", site)
			_shown[slot] = root
			var row := RabbitBridges.deal(GameState.world_seed, day, slot, 1)
			for side: int in [-1, 1]:
				var hinge := Vector3(side * 0.39, 0.54, 0)
				var leaf := RoundKit.node(root, "Bridge", "rabbit_bridge", _bridge, hinge, Vector3(0, 90 + side * 90, 0))
				if side < 0:
					_hinges[slot] = leaf
					leaf.rotation.z = 0.74 if slot in left else 0.0
				if slot in left:
					_bunny(root, Vector3(side * 0.64, 0.58, 0), side, 0.037)
					if row.family >= 0:
						_bunny(root, Vector3(side * 0.63, 0.58, 0.29), side, 0.017)
			if row.asleep:
				var nap := RoundKit.node(root, "Nap", "rabbit_nap", _nap, Vector3(0, 0.06, 0.46))
				nap.scale *= 0.023
	gone.tidy(true)

func target() -> Dictionary:
	for slot: int in left:
		if OldShapes.near(GameState, GameState.local_player_id, left[slot]):
			return {"at": ForageView._ground(left[slot]), "rabbit": slot, "action": &"interact", "verb": "Help the rabbits cross"}
	return {}

func _process(_delta: float) -> void:
	if day != GameClock.get_day_index():
		refresh()
	var still := GameSettings.reduced_effects()
	for slot: int in _hinges:
		var angle := 0.74 if slot in left else 0.0
		for who: String in CoopWalkers.gathering:
			var play: Dictionary = CoopWalkers.gathering[who]
			if play.phase == "flip" and play.find.at == Vector2(_shown[slot].position.x, _shown[slot].position.z):
				angle = 0.4 if still else 0.48 + 0.46 * sin((Time.get_ticks_msec() - int(play.start)) * 0.005)
				break
		_hinges[slot].rotation.z = angle

static func _bunny(parent: Node3D, at: Vector3, side: int, size: float) -> void:
	var bun := RoundKit.node(parent, "Rabbit", "crossing_bun", Art.rabbit, at, Vector3.UP * side * 113)
	bun.scale *= size

static func _nap(k: RoundKit) -> void:
	Art.body(k, "rabbit", false)
	Art.face(k, "rabbit", RoundKit.pose(Vector3(0, 4.1, 2.9), Vector3(-28, 151, 12)), true)

static func _drain(k: RoundKit) -> void:
	for s: int in [-1, 1]:
		k.box(Vector3(0.51, 0.56, 0.71), WOOD, Vector3(0.62 * s, 0.25, 0), Vector3.ZERO, 0.13)
		k.box(Vector3(0.55, 0.14, 0.76), HONEY, Vector3(0.62 * s, 0.51, 0))
		k.rod(Vector3(0.39 * s, 0.54, -0.34), Vector3(0.39 * s, 0.54, 0.34), 0.058, RIM)
		k.ball(Vector3.ONE * 0.13, Art.GOLD, Vector3(0.39 * s, 0.54, 0.34))
	k.rod(Vector3(0, 0.21, -0.44), Vector3(0, 0.21, 0.44), 0.26, PIPE)
	k.ring(0.245, 0.052, RIM, Vector3(0, 0.21, 0.43), Vector3.RIGHT * 90)
	k.ball(Vector3(0.44, 0.44, 0.04), Art.INK, Vector3(0, 0.21, 0.455))

static func _bridge(k: RoundKit) -> void:
	for i: int in 3:
		k.box(Vector3(0.12, 0.086, 0.54), PIPE if i == 2 else HONEY, Vector3(0.065 + i * 0.13, 0, 0))

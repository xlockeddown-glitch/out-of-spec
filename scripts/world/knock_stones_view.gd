class_name KnockStonesView
extends Node3D

const CLAY := [Color("cd785c"), Color("748ca9"), Color("9881ad"), Color("629d95")]
const SAND := Color("e8a476")
var stones: Array[MeshInstance3D] = []
var left: Dictionary[int, Vector2] = {}
var stars: Array[MeshInstance3D] = []
var forage: ForageView
var day: int

func _ready() -> void:
	for slot: int in KnockStones.COUNT:
		stones.append(MeshInstance3D.new())
		add_child(stones.back())
	for changed: Signal in [GameState.knock_stones_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(refresh)
	GameSettings.bus().reduced_effects_changed.connect(refresh.unbind(1))
	refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	left.clear()
	for star: MeshInstance3D in stars:
		star.hide()
		star.queue_free()
	stars.clear()
	var done: Array = KnockStones.today(GameState.knock_stones, day).get("done", {}).get(GameState.local_player_id, [])
	for slot: int in stones.size():
		var stone := stones[slot]
		var at := KnockStones.place(GameState, slot, day)
		stone.visible = at.is_finite()
		if not stone.visible:
			continue
		var item := KnockStones.find_index(GameState.world_seed, day, slot)
		var open := slot in done
		var style := (day + slot) % 12
		stone.position = ForageView._ground(at)
		stone.quaternion = Quaternion(Vector3.UP, ForageView.lean(at))
		stone.mesh = RoundKit.made("knock%d_%d" % [style, item if open else -1], body.bind(style, item if open else -1))
		if not open:
			left[slot] = at
			if forage and item >= 7:
				stars.append(forage._shimmer(at))

func target() -> Dictionary:
	for slot: int in left:
		if OldShapes.near(GameState, GameState.local_player_id, left[slot]):
			return {"knock": slot, "at": stones[slot].position, "action": &"interact", "verb": "Something hollow? Knock on it."}
	return {}

static func body(k: RoundKit, style: int, item: int) -> void:
	var clay: Color = CLAY[style % 4]
	var cream := clay.lerp(ScopeTheme.ENAMEL_TOP, 0.68)
	k.ring(KnockStones.RADIUS_M - 0.08, 0.08, SAND, Vector3.UP * 0.01, Vector3.ZERO, 24)
	k.ball(Vector3(1.51, 0.14, 1.5), SAND.darkened(0.14))
	k.ball(Vector3(0.29, 0.33, 0.26), cream, Vector3(-0.47, 0.19, 0.35), Vector3(0, 0, -24))
	if item >= 0:
		for side: int in [-1, 1]:
			var center := Vector3(side * 0.39, 0.21, 0)
			k.ball(Vector3(0.56, 0.45, 0.86), clay, center)
			k.ball(Vector3(0.49, 0.14, 0.72), cream, center + Vector3.UP * 0.17)
			k.ball(Vector3(0.38, 0.1, 0.6), clay.darkened(0.35), center + Vector3.UP * 0.2)
			crystal(k, item, center + Vector3.UP * 0.27)
		return
	var h := 0.61 + 0.07 * (style % 3)
	k.ball(Vector3(1.17, h, 1.02), clay, Vector3.UP * h * 0.58, Vector3(0, 0, style % 3 * 8 - 8))
	k.ball(Vector3(0.73, h * 0.89, 0.86), clay, Vector3(-0.19, h * 0.55, -0.01))
	k.ball(Vector3(0.82, h, 0.88), clay.lightened(0.08), Vector3(0.13, h * 0.58, -0.06))
	k.ball(Vector3(1.19, 0.49, 1.09), cream, Vector3.UP * 0.25)
	for i: int in 16:
		k.ball(Vector3(0.08, 0.06, 0.05), clay, Vector3(0.58 * sin(TAU * i / 16), 0.25 + sin(i * 4) * 0.06, 0.53 * cos(TAU * i / 16)))
	for i: int in 3 + style % 2:
		var x := (i - 1.0 - 0.5 * (style % 2)) * 0.24
		var p := Vector3(x, h * 1.04 - absf(x) * 0.35, 0.22)
		k.ball(Vector3.ONE * 0.26, clay.darkened(0.22), p)
		k.ball(Vector3.ONE * 0.22, cream, p + Vector3(0, 0.05, 0.04))

static func crystal(k: RoundKit, item: int, at: Vector3 = Vector3.ZERO) -> void:
	var tint: Color = KnockStones.FINDS[item][2]
	for i: int in [-1, 0, 1]:
		var p := at + Vector3(i * 0.12, 0.06 - abs(i) * 0.05, 0)
		k.box(Vector3(0.12, 0.24, 0.12), tint, p, Vector3(10, 45, -i * 26))
		k.box(Vector3.ONE * 0.09, tint.lightened(0.6), p + Vector3(i * 0.04, 0.1, 0), Vector3(0, 0, 45))

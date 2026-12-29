class_name WobbleStackView
extends Node3D

const TONES := [Color("96c7d6"), Color("ffcf8e"), Color("90cec0"), Color("dc9fbd"), Color("b6ace2"), Color("ffac87")]
const CREAM := EggRunsView.CREAM
const INK := EggRunsView.INK
const MOSS := Color("7ab15e")

# The page and the hall use the same ledge, stones and little inspector.
class Tower extends Node3D:
	var stones: Array[MeshInstance3D] = []
	var sleeper: MeshInstance3D
	var _toppled: Dictionary = {}
	var _fell_at: int

	func build(world: int, day: int, slot: int) -> void:
		RoundKit.node(self, "Ledge", "wobble_ledge", _ledge)
		for i: int in WobbleStack.HEIGHT:
			var shape: int = WobbleStack.stone(world, day, slot, i, 1, 0).shape
			stones.append(RoundKit.node(self, "Stone", "wobble_%d" % shape, _stone.bind(shape)))
		sleeper = RoundKit.node(self, "Inspector", "wobble_nap", _nap)
		heap()

	func _ledge(k: RoundKit) -> void:
		k.can(0.29, 0.30, 0.088, Color("786792"))
		k.can(0.31, 0.30, 0.045, Color("bb94ad"), Vector3.UP * 0.065)
		k.can(0.014, 0.012, 0.65, EggRunsView.WOOD, Vector3(0.205, 0.1, -0.18))
		k.ball(Vector3.ONE * 0.052, ScopeTheme.GOLD, Vector3(0.205, 0.75, -0.18))
		k.box(Vector3(0.145, 0.092, 0.023), EggRunsView.RED, Vector3(0.14, 0.66, -0.18))
		k.ball(Vector3(0.048, 0.048, 0.018), CREAM, Vector3(0.14, 0.66, -0.168))

	func _stone(k: RoundKit, shape: int) -> void:
		var tint: Color = TONES[shape]
		var width := 0.184 if shape == 1 else 0.239
		k.ball(Vector3(width, 0.104, 0.19), tint, Vector3.ZERO, Vector3.ZERO, 20)
		if shape == 2:
			for i: int in 3:
				k.ball(Vector3(0.067, 0.04, 0.085), MOSS.lightened(i * 0.08), Vector3(0.04 * i - 0.04, 0.034, 0.048))
		else:
			for i: int in 3:
				k.ball(Vector3.ONE * (0.018 - i * 0.003), CREAM, Vector3(-0.036 + i * 0.023, 0.013, 0.078 + i * 0.005))

	func _nap(k: RoundKit) -> void:
		var fur := Color("f5a565")
		k.ball(Vector3(0.28, 0.2, 0.24), fur, Vector3.UP * 0.095)
		k.ball(Vector3(0.2, 0.126, 0.13), CREAM, Vector3(0, 0.08, 0.057))
		k.ball(Vector3(0.035, 0.022, 0.022), INK, Vector3(0, 0.08, 0.12))
		for s: int in [-1, 1]:
			k.ball(Vector3(0.085, 0.096, 0.061), fur, Vector3(s * 0.088, 0.166, 0))
			k.ball(Vector3(0.051, 0.052, 0.03), TONES[3], Vector3(s * 0.088, 0.173, 0.022))
			k.ball(Vector3(0.07, 0.05, 0.071), fur, Vector3(s * 0.054, 0.03, 0.08))
			k.tube([Vector3(s * 0.031, 0.11, 0.115), Vector3(s * 0.051, 0.1, 0.112), Vector3(s * 0.071, 0.11, 0.099)], 0.007, INK)

	func heap() -> void:
		sleeper.hide()
		for i: int in stones.size():
			var a := TAU * (i % 3) / 3
			stones[i].show()
			stones[i].rotation = Vector3.ZERO
			stones[i].position = Vector3(0.126 * sin(a), 0.159 + 0.094 * (i / 3), 0.126 * cos(a))

	func stack(count: int, tilt: float = 0, hop: float = 1) -> void:
		for i: int in stones.size():
			var stone := stones[i]
			stone.visible = i < count
			stone.rotation.z = -tilt
			stone.position = Vector3.UP * 0.107 + Vector3(0, 0.052 + 0.094 * i, 0).rotated(Vector3.BACK, -tilt)
		sleeper.visible = count == stones.size() and tilt == 0
		sleeper.position = Vector3(-0.46 * (1 - hop), 0.677 + 0.19 * sin(PI * hop) - 0.672 * (1 - hop) ** 2, 0)

	# A new step back at zero on the same ticket is a fall, even on the first stone.
	func watch(play: Dictionary, previous: Dictionary, tilt: float) -> bool:
		if play != previous:
			_toppled = {}
			if not play.height and not play.lean and previous.get("ticket") == play.ticket and play.step > previous.step:
				_toppled = previous
				_fell_at = Time.get_ticks_msec()
		var ms := Time.get_ticks_msec() - _fell_at
		if play.height or play.lean:
			stack(play.height + int(play.lean != 0), tilt)
		elif _toppled and ms < 1000 and not GameSettings.reduced_effects():
			scatter(_toppled.height + 1, _toppled.lean != 0, ms * 0.001)
		else:
			heap()
		return not _toppled.is_empty()

	func scatter(count: int, pushed: bool, t: float) -> void:
		stack(count, 0.16)
		for i: int in count:
			var stone := stones[i]
			var side := 1 if (i % 2) else -1
			var floor_y := 0.06
			var start_y := 0.99 if not pushed and i == count - 1 else stone.position.y
			var land := sqrt((start_y - floor_y) / 4)
			var after := maxf(0, t - land)
			stone.position.x = side * t * (0.52 + i * 0.064)
			stone.position.y = maxf(floor_y, start_y - 4 * t * t) + 0.19 * absf(sin(after * 14)) * exp(-4 * after)
			stone.rotation.z = -side * t * 8

var slot: int
var day: int
var finished: bool
var tower: Tower
var _site: Array
var _watching: Dictionary = {}

func _ready() -> void:
	for changed: Signal in [GameState.wobble_stacks_changed, GameState.world_seed_changed, GameState.farm_loaded]:
		changed.connect(refresh)
	add_child(PickupGlint.new(1, _glint))
	refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	finished = slot in KnockStones.today(GameState.wobble_stacks, day).get("done", {}).get(GameState.local_player_id, [])
	if _site != [GameState.world_seed, day]:
		_site = [GameState.world_seed, day]
		if tower:
			tower.hide()
			tower.queue_free()
			tower = null
		var at := WobbleStack.place(GameState.world_seed, day, slot)
		if at.is_finite():
			tower = Tower.new()
			add_child(tower)
			tower.position = at
			tower.rotation.y = PI / 4
			tower.build(GameState.world_seed, day, slot)
	if tower:
		if finished:
			tower.stack(WobbleStack.HEIGHT)
		else:
			tower.heap()

func near(at: Vector3) -> bool:
	return tower != null and tower.position.distance_to(at) <= WobbleStack.REACH and (not finished or WobbleStack.friend(slot, day) != "")

func _glint(signs: PickupGlint) -> void:
	var who := GameState.local_player_id
	if tower and not finished and CoopWalkers.is_in_zone(who, WobbleStack.ZONES[slot]):
		var foot := CoopWalkers.spot(CoopWalkers.pose_of(who))
		signs.mark(tower.position, Vector2(foot.x, foot.z), near(foot))

func _process(_delta: float) -> void:
	if day != GameClock.get_day_index():
		refresh()
	if not tower:
		return
	for phase: String in ["cheer", "stack"]:
		var who := WobbleStack.friend(slot, day, phase)
		if who == "":
			continue
		var play := WobbleStack.playing(slot, day, who, phase)
		if phase == "cheer":
			tower.stack(WobbleStack.HEIGHT)
		else:
			var tilt: float = play.lean * (0.16 if GameSettings.reduced_effects() else 0.16 + 0.08 * sin(Time.get_ticks_msec() * 0.012))
			tower.watch(play, _watching, tilt)
		_watching = play
		return
	if _watching:
		_watching = {}
		refresh()

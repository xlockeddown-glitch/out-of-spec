class_name AsteriskSaysView
extends Node3D

const Paws := preload("res://scripts/world/soft_paws.gd")

# A warm slab, a few crumbs of sandstone and a bell on a bright collar.
# Use the same joints and timing for the close-up on the page.
class Goat extends Node3D:
	var site: Array
	var animal: Paws
	const REST := -2.58

	func build(tier: String) -> void:
		var coat := MugCall.TIERS.find(tier)
		RoundKit.node(self, "WarmRock", "asterisk_rock", func(k: RoundKit) -> void:
			var clay: Color = KnockStonesView.CLAY[0]
			k.ball(Vector3(1.78, 0.42, 1.54), clay, Vector3.UP * 0.06)
			k.ball(Vector3(1.57, 0.26, 1.38), KnockStonesView.SAND, Vector3.UP * 0.16)
			for i: int in 5:
				var a := 0.45 + 1.15 * i
				k.ball(Vector3(0.24, 0.19, 0.22), clay.lightened(i * 0.08), Vector3(0.72 * cos(a), 0.07, 0.69 * sin(a))))
		animal = Paws.new("goat", 0.1, coat)
		add_child(animal)
		animal.position.y = 0.27
		animal.rotation.y = REST
		RoundKit.node(animal.body, "Bell", "asterisk_bell%d" % coat, func(k: RoundKit) -> void:
			var ribbon: Color = [EggRunsView.FELT, EggRunsView.RED, KnockStonesView.CLAY[2], Paws.Art.GOLD][coat]
			k.ring(3.27, 0.53, ribbon, Vector3(0, 6.6, -2.1), Vector3.RIGHT * 44)
			k.ball(Vector3.ONE * 1.86, Paws.Art.GOLD, Vector3(0, 4.26, -4.96))
			for i: int in 3:
				var tip := Vector3.UP.rotated(Vector3.BACK, i * PI / 3) * 0.65
				var center := Vector3(0, 4.26, -5.85)
				k.rod(center - tip, center + tip, 0.11, Paws.Art.INK))

	func act(move: int, t: float) -> void:
		var pulse := smoothstep(0, 0.36, t) * (1 - smoothstep(0.46, 0.82, t))
		var hoof := pulse * (1 - smoothstep(0.4, 0.54, t)) if move == 1 else 0.0
		var turn := smoothstep(0.06, 0.9, t) if move == 2 else 0.0
		var dip := pulse if move == 3 else 0.0
		animal.feet[2].position = animal.stance[2] + Vector3(0, 2.6, -1.8) * hoof
		animal.rotation.y = REST + TAU * turn
		animal.body.position.y = 0.52 * hoof - 0.5 * dip
		animal.head.position = Paws.Art.NECK.goat + Vector3(0, -3.1, -1.5) * dip
		animal.head.rotation.x = -0.96 * dip
		for i: int in 2:
			animal.ears[i].rotation.x = 0.45 * pulse
		animal.feet[0].position.y = absf(sin(turn * TAU * 2)) * 0.8

var left: Dictionary[int, Vector2] = {}
var day: int
var _shown: Dictionary[int, Goat] = {}
var _age := 0.0

func _ready() -> void:
	for changed: Signal in [GameState.asterisk_says_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	var done: Array = KnockStones.today(GameState.asterisk_says, day).get("done", {}).get(GameState.local_player_id, [])
	left.clear()
	for slot: int in AsteriskSays.COUNT:
		var at := AsteriskSays.place(GameState, slot, day)
		if at.is_finite() and slot not in done:
			left[slot] = at
		var pos := ForageView._ground(at) if at.is_finite() else Vector3.INF
		var key := [GameState.world_seed, day, pos]
		if slot in _shown:
			if _shown[slot].site == key:
				continue
			_shown[slot].hide()
			_shown[slot].queue_free()
			_shown.erase(slot)
		if at.is_finite():
			var goat := Goat.new()
			_shown[slot] = goat
			add_child(goat)
			goat.site = key
			goat.position = pos
			goat.rotation.y = PI / 4
			goat.build(GoatSteps.rarity(GameState.world_seed, day, slot))

func target() -> Dictionary:
	var who := GameState.local_player_id
	for slot: int in left:
		var at := left[slot]
		if OldShapes.near(GameState, who, at):
			return {"at": ForageView._ground(at), "asterisk": slot, "action": &"interact", "verb": "Play Asterisk Says"}
	return {}

func _process(delta: float) -> void:
	if day != GameClock.get_day_index():
		refresh()
	_age += delta
	for slot: int in _shown:
		var goat := _shown[slot]
		var t := _age + slot * 2.4
		var moving := slot in left
		var beat := 2.4
		for who: String in CoopWalkers.gathering:
			var pose: Dictionary = CoopWalkers.gathering[who]
			if pose.find.has("asterisk") and pose.find.at == Vector2(goat.position.x, goat.position.z) and CoopWalkers.on_farm(who):
				moving = true
				beat = GoatSteps.beat(pose.mode)
				t = (Time.get_ticks_msec() - int(pose.start)) * 0.001
				break
		if GameSettings.reduced_effects() or not moving:
			goat.act(0, 0)
		else:
			goat.act(1 + int(t / beat) % 3, fmod(t, beat) / minf(beat, 1.6))

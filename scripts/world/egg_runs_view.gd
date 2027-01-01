class_name EggRunsView
extends Node3D

const Paws := preload("res://scripts/world/soft_paws.gd")
const WOOD := Color("ae5938")
const HONEY := Color("efaa62")
const FELT := Color("387978")
const ENAMEL := Color("88d2c4")
const RED := Color("cb5045")
const CREAM := Color("fff0cb")
const INK := MugTraysView.INK
const PROMPT := "The egg catcher needs adjusting. Try the wooden egg."

# The page uses a longer run so the two tracks stay legible in profile.
class Nest extends Node3D:
	const POST_RADIUS := 0.056

	var hen: Paws
	var wheels: Array[Node3D] = []
	var covers: Array[Node3D] = []
	var eggs: Array[Node3D] = []
	var wood: Node3D
	var paired: bool
	var crossed: bool
	var tiny: bool
	var length: float
	var rest_angle: float
	var site: Array

	func build(row: Dictionary, page: bool, done: bool) -> void:
		paired = row.lanes.size() == 2
		crossed = row.rarity == "rare"
		tiny = row.rarity == "legendary"
		length = 2.12 if page else 1.08
		RoundKit.node(self, "Nest", "nest_%s_%s" % [row.rarity, page], _stand)
		hen = Paws.new("hen", GameState.animal_group("dome_hen").model_scale * (0.7 if tiny else 1.0))
		add_child(hen)
		hen.sit_hen()
		hen.position = Vector3(-0.56, 0.935, 0)
		hen.rotation.y = -1.96
		for i: int in row.lanes.size():
			var wheel := RoundKit.node(self, "Brake", "egg_brake%d" % i, _wheel.bind(i),
				_hub(i))
			wheels.append(wheel)
			var cover := RoundKit.node(self, "Cover", "egg_gate", func(k: RoundKit) -> void:
				k.rod(Vector3(0, 0, -0.15), Vector3(0, 0, 0.15), 0.063, WOOD)
				k.ball(Vector3(0.11, 0.17, 0.36), HONEY)
				k.ball(Vector3(0.058, 0.058, 0.058), RED, Vector3.BACK * 0.166), path(i, 0.025) + Vector3.UP * 0.08)
			covers.append(cover)
			set_brake(i, row.lanes[i].low if done else row.lanes[i].start, done)
			var egg := _make_egg(false)
			eggs.append(egg)
			egg.visible = done
			egg.position = stop(i, EggRoll.END.cup)
		rest_angle = wheels[0].rotation.z
		wood = _make_egg(true)
		wood.visible = not done
		wood.position = stop(0, EggRoll.START)
		if done:
			settle()
		else:
			watch(wood.position)

	# Your egg is in, so she tucks her head low.
	func settle() -> void:
		hen.head.position = Paws.Art.NECK.hen + Vector3(0, -1.4, 1.3)
		hen.head.rotation = Vector3(-0.84, -1.2, 0.25)

	func set_brake(i: int, brake: int, open: bool) -> void:
		wheels[i].rotation.z = (3 - brake) * 0.55
		covers[i].visible = not open

	func watch(at: Vector3) -> void:
		var to := hen.transform.affine_inverse() * at - hen.body.position - hen.head.position
		hen.head.rotation = Vector3(clampf(to.normalized().y * 0.95, -0.9, 0.48), clampf(atan2(-to.x, -to.z) * 0.72 - 0.31, -1.38, 1.38), 0)

	# Rails, paint, wheels and rolling eggs all use this center line.
	func path(i: int, t: float) -> Vector3:
		var side := (0.23 if i else -0.23) if paired else 0.0
		var drop := smoothstep(0.0, 0.75, t)
		if crossed:
			side *= 1 - 2 * smoothstep(0.16, 0.59, t)
			# The lower egg needs the full drop under the other bed at the crossing.
			drop = smoothstep(0.0, 0.32, t) if i else smoothstep(0.43, 0.75, t)
		return Vector3(-0.225 + length * t, 0.84 - 0.38 * drop, side)

	func stop(i: int, t: float) -> Vector3:
		return path(i, t) + Vector3.UP * (0.087 if tiny else 0.12)

	func _make_egg(striped: bool) -> Node3D:
		var piece := RoundKit.node(self, "Egg", "egg_stripe" if striped else "egg_shell", func(k: RoundKit) -> void:
			var base := HONEY if striped else CREAM
			k.lathe([Vector2(0, -0.121), Vector2(0.06, -0.1), Vector2(0.094, -0.06), Vector2(0.1, -0.024),
				Vector2(0.098, 0.021), Vector2(0.077, 0.075), Vector2(0.045, 0.112), Vector2(0, 0.129)],
				[base, base, base, RED if striped else base, base, base, base]))
		if tiny:
			piece.scale *= 0.7
		return piece

	func _post(i: int) -> Vector3:
		# Cross under the second lane before its steep drop.
		var t := 0.04 if crossed and i == 0 else 0.17 + i * 0.31
		return path(i, t) - Vector3.UP * 0.04

	func _hub(i: int) -> Vector3:
		var post := _post(i)
		return Vector3(post.x, 0.55 if not i else 0.435, 0.39) if paired else post + Vector3(0, -0.09, 0.2)

	func _wheel(k: RoundKit, i: int) -> void:
		k.can(0.14, 0.14, 0.085, INK, Vector3.ZERO, Vector3.RIGHT * 90)
		k.can(0.119, 0.119, 0.04, RED if i else ENAMEL, Vector3.BACK * 0.078, Vector3.RIGHT * 90)
		for j: int in 10:
			k.ball(Vector3.ONE * 0.035, HONEY, Vector3(0.135 * sin(j * TAU / 10), 0.135 * cos(j * TAU / 10), 0.055))
		k.rod(Vector3.BACK * 0.12, Vector3(0, 0.09, 0.12), 0.016, INK)
		k.ball(Vector3(0.094 if i else 0.055, 0.054, 0.028), CREAM, Vector3.BACK * 0.13)

	func _stand(k: RoundKit) -> void:
		var seat := Vector3(-0.56, 0.78, 0)
		for s: int in [-1, 1]:
			for x: float in [-0.59, length * 0.74 - 0.225]:
				k.can(0.079, 0.064, 0.78 if x < 0 else 0.45, WOOD, Vector3(x, -0.025, s * (0.24 if paired or x < 0 else 0.12)))
			k.rod(seat + Vector3(-0.02, -0.23, s * 0.24), path(int(paired and s > 0), 0.07) - Vector3.UP * 0.05, 0.052, HONEY)
		k.can(0.32, 0.402, 0.13, WOOD, seat - Vector3.UP * 0.08)
		k.ring(0.375, 0.04, HONEY, seat + Vector3.UP * 0.046)
		k.ball(Vector3(0.76, 0.266, 0.78), RED, seat + Vector3.UP * 0.09)
		k.ring(0.355, 0.024, CREAM, seat + Vector3.UP * 0.113)
		for i: int in (2 if paired else 1):
			k.rod(_post(i), _hub(i), POST_RADIUS, WOOD)
			var bed: Array[PackedVector3Array] = []
			for j: int in 33:
				var p := path(i, j / 32.0)
				var edge := PackedVector3Array()
				for a: int in 12:
					edge.append(p + Vector3(0, -0.042 + 0.05 * cos(a * PI / 6), 0.19 * sin(a * PI / 6)))
				bed.append(edge)
			k.skin(bed, [FELT, FELT, WOOD, WOOD, WOOD, WOOD, WOOD, WOOD, WOOD, WOOD, FELT, FELT], true, RoundKit.MATTE, false, false, true)
			for s: int in [-1, 1]:
				var rail: Array[Vector3] = []
				for j: int in 33:
					rail.append(path(i, j / 32.0) + Vector3(0, 0.01, 0.16 * s))
				k.tube(rail, 0.036, HONEY, 9)
				k.ball(Vector3.ONE * 0.075, HONEY, rail[-1])
				if paired:
					for j: int in 15:
						var p := path(i, (j + 0.5) / 15) + Vector3(0, 0.044, s * 0.16)
						k.ball(Vector3(0.085 if i else 0.039, 0.024, 0.04), RED if i else FELT, p)
			var cup := path(i, EggRoll.END.cup)
			k.can(0.132, 0.179, 0.113, ENAMEL, cup + Vector3.DOWN * 0.093)
			k.ring(0.164, 0.028, CREAM, cup + Vector3.UP * 0.036)
			k.ball(Vector3(0.285, 0.075, 0.285), RED, cup)
			k.ball(Vector3(0.15, 0.11, 0.4), FELT, path(i, 1))

var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var day: int
var _shown: Dictionary[int, Nest] = {}
var _age := 0.0

func _ready() -> void:
	for changed: Signal in [GameState.egg_runs_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	gone = ClearedSpots.of(self, EggRuns.COUNT, func() -> Dictionary: return KnockStones.today(GameState.egg_runs, day),
		func(slot: int) -> Node3D: return _shown.get(slot))
	refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	var done: Array = KnockStones.today(GameState.egg_runs, day).get("done", {}).get(GameState.local_player_id, [])
	left.clear()
	for slot: int in EggRuns.COUNT:
		var at := EggRuns.place(GameState, slot, day)
		if at.is_finite() and slot not in done:
			left[slot] = at
		var pos := ForageView._ground(at) if at.is_finite() else Vector3.INF
		var key := [GameState.world_seed, day, pos, slot in done]
		if slot in _shown:
			if _shown[slot].site == key:
				continue
			_shown[slot].hide()
			_shown[slot].queue_free()
			_shown.erase(slot)
		if at.is_finite():
			var stand := Nest.new()
			_shown[slot] = stand
			add_child(stand)
			stand.site = key
			stand.position = pos
			stand.rotation.y = PI / 4
			stand.build(EggRoll.deal(GameState.world_seed, day, slot), false, slot in done)
	gone.tidy(true)

func target() -> Dictionary:
	var who := GameState.local_player_id
	var foot := ClaimCase.foot_of(GameState, who)
	var nearest := {}
	var best := INF
	for slot: int in left:
		var at := left[slot]
		if foot.distance_to(at) < best and OldShapes.near(GameState, who, at):
			best = foot.distance_to(at)
			nearest = {"at": ForageView._ground(at), "egg": slot, "action": &"interact", "verb": PROMPT}
	return nearest

func _process(delta: float) -> void:
	# A guest can hear the morning's news before its own clock turns.
	if day != GameClock.get_day_index():
		refresh()
	if GameSettings.reduced_effects():
		return
	_age += delta
	for slot: int in _shown:
		var stand := _shown[slot]
		var turned := false
		var nearest := 81.0
		var angle := stand.rest_angle
		var goal := stand.wood.position
		for who: String in CoopWalkers.out:
			if not CoopWalkers.on_farm(who):
				continue
			var at := stand.to_local(CoopWalkers.spot(CoopWalkers.out[who]))
			var find: Dictionary = CoopWalkers.gathering.get(who, {}).get("find", {})
			if find.get("egg") == slot and find.get("at") == Vector2(stand.position.x, stand.position.z):
				turned = true
				angle += 0.55 * sin(_age * 5)
				goal = at + Vector3.UP * 1.25
				break
			if at.length_squared() < nearest:
				nearest = at.length_squared()
				if cos(_age * 1.4 + slot) > 0:
					goal = at + Vector3.UP * 1.55
		stand.wheels[0].rotation.z = angle
		# A friend can still be at work on a nest you have finished.
		if slot not in left and not turned:
			stand.settle()
			continue
		stand.hen.head.position = Paws.Art.NECK.hen
		var before := stand.hen.head.quaternion
		stand.watch(goal)
		stand.hen.head.quaternion = before.slerp(stand.hen.head.quaternion, minf(1, delta * 5))

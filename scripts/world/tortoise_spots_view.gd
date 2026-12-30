class_name TortoiseSpotsView
extends Node3D

const TIN := Color("b8acac")
const PLUM := Color("80527b")
const WOOD := EggRunsView.WOOD
const HONEY := EggRunsView.HONEY
const CREAM := EggRunsView.CREAM
const INK := EggRunsView.INK

# The page spreads the same scene across the width of the paper.
class Stand extends Node3D:
	const STEP := 0.22
	var page: bool
	var lid: MeshInstance3D
	var lamp: MeshInstance3D
	var glow := OmniLight3D.new()
	var patch := MeshInstance3D.new()
	var pet := Node3D.new()
	var body: MeshInstance3D
	var feet: Array[MeshInstance3D] = []
	var eyes: Array[MeshInstance3D] = []
	var baby: PetModel
	var notch := -1
	var awake := false
	var stroll := 1.0

	func build(tiny: bool, wide: bool) -> void:
		page = wide
		var base := RoundKit.node(self, "Stand", "sun_stand", _stand, Vector3(0, _floor_at(0, -0.48), -0.48))
		lid = RoundKit.node(base, "Lid", "sun_lid", _lid, Vector3(0, 0.44, 0))
		lamp = RoundKit.node(lid, "Lantern", "sun_lamp", _lamp)
		lamp.add_child(glow)
		glow.position.y = 0.26
		glow.light_color = CREAM
		glow.light_energy = 0.36
		glow.omni_range = 1.35
		add_child(patch)
		add_child(pet)
		body = RoundKit.node(pet, "Shell", "sun_shell0", _shell.bind(0))
		for side: int in [-1, 1]:
			eyes.append(PetModel._eye_node(body, PetModel.TORTOISE_EYE * Vector3(side, 1, 1), PetModel.TORTOISE_EYE_RADIUS))
			for front: bool in [true, false]:
				feet.append(RoundKit.node(pet, "Foot", "sun_leg%s" % front, PetModel._draw_tortoise_leg.bind(front)))
		if tiny:
			baby = PetModel.make("tortoise")
			body.add_child(baby)
			baby.set_process(false)
			baby.position = Vector3(0, 0.31, 0.02)
			baby.scale *= 0.43
		light()

	func light() -> void:
		var hour := GameClock.get_hour()
		lamp.visible = hour < StructuresView.NIGHT_UNTIL or hour >= StructuresView.NIGHT_FROM

	func _floor_at(x: float, z: float) -> float:
		if page:
			return 0
		return Terrain.height(Vector2(position.x + x, position.z + z), GameState.dug) - position.y

	func aim(pick: int) -> void:
		if notch == pick:
			return
		notch = pick
		lid.rotation_degrees = Vector3(54, (pick - 6) * 5, -7)
		patch.position = Vector3((pick - 6) * (STEP if page else 0.07), 0, 0.12)
		if page and patch.mesh:
			return
		var k := RoundKit.new()
		var radius := 0.36 if page else 0.26
		k.can(radius, radius, 0.0085, HONEY, Vector3.UP * 0.004, Vector3.ZERO, 32, 0, RoundKit.GLOW)
		k.ring(radius, 0.009, CREAM, Vector3.UP * 0.011, Vector3.ZERO, 32, RoundKit.GLOW, 0.35)
		var points: PackedVector3Array = k._points[RoundKit.GLOW]
		for i: int in points.size():
			var p := points[i] + patch.position
			points[i].y += _floor_at(p.x, p.z)
		k._points[RoundKit.GLOW] = points
		patch.mesh = k.mesh()
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# A tucked leg still touches the ground. Step out a little farther with each sun.
	func pose(target: float, warmth: float, walk: float, stride: float = 0) -> void:
		var x := (target - 6) * (STEP if page else 0.055) + walk * 0.11
		var z := 0.12 + walk * 0.13
		pet.position = Vector3(x, _floor_at(x, z), z)
		pet.rotation.y = -2.35
		var shade := roundi(warmth * 4)
		body.mesh = RoundKit.made("sun_shell%d" % shade, _shell.bind(shade))
		body.scale.y = 0.76 + warmth * 0.08 + 0.12 * sin(PI * walk)
		for eye: MeshInstance3D in eyes:
			eye.scale.y = 2 * PetModel.TORTOISE_EYE_RADIUS * (0.12 if warmth == 0 or (walk > 0.15 and walk < 0.26) else 1.0)
		if baby:
			for part: Node in baby.get_children():
				if part is MeshInstance3D and part.name != &"Body":
					part.scale.y = part.scale.x * (1.0 if walk > 0.85 else 0.12)
		for i: int in feet.size():
			var reach := 0.49 + 0.51 * clampf(warmth - i * 0.67, 0, 1)
			var step := sin(TAU * walk * 2) + stride
			var foot := Vector3(-0.145 if i < 2 else 0.145, 0, -0.135 if i % 2 == 0 else 0.155) * reach
			foot.z += step * (0.034 if i in [0, 3] else -0.034)
			var local := pet.transform * foot
			foot.y = _floor_at(local.x, local.z) - pet.position.y + 0.096 * body.scale.y
			feet[i].position = foot
			feet[i].scale.y = body.scale.y

	func _shell(k: RoundKit, shade: int) -> void:
		PetModel._draw_tortoise_body(k)
		var colors: PackedColorArray = k._colors[RoundKit.MATTE]
		for i: int in colors.size():
			var c := colors[i]
			if c.r > c.g * 1.1:
				colors[i] = c.lerp(PLUM.lerp(HONEY, shade / 12.0), 0.63)
		k._colors[RoundKit.MATTE] = colors

	func _stand(k: RoundKit) -> void:
		k.can(0.24, 0.19, 0.095, WOOD, Vector3.DOWN * 0.016)
		k.ring(0.187, 0.019, HONEY, Vector3.UP * 0.07)
		k.tube([Vector3.UP * 0.06, Vector3(-0.043, 0.24, 0), Vector3.UP * 0.44] as Array[Vector3], 0.053, WOOD)
		k.rod(Vector3.LEFT * 0.29 + Vector3.UP * 0.44, Vector3(0.29, 0.44, 0), 0.036, INK)
		for side: int in [-1, 1]:
			k.ball(Vector3(0.089, 0.104, 0.104), HONEY, Vector3(side * 0.28, 0.44, 0))

	func _lid(k: RoundKit) -> void:
		k.can(0.225, 0.25, 0.055, TIN, Vector3.ZERO, Vector3.ZERO, 28)
		k.ring(0.242, 0.021, CREAM, Vector3.UP * 0.059)
		k.ring(0.174, 0.009, PLUM, Vector3.UP * 0.055)
		k.can(0.095, 0.081, 0.14, WOOD, Vector3.UP * 0.05)
		k.can(0.108, 0.057, 0.049, PLUM, Vector3.UP * 0.18)
		k.ring(0.045, 0.013, HONEY, Vector3.UP * 0.25, Vector3.RIGHT * 90)

	func _lamp(k: RoundKit) -> void:
		k.ball(Vector3(0.215, 0.151, 0.215), CREAM, Vector3.UP * 0.125, Vector3.ZERO, 16, RoundKit.GLOW)

var day: int
var left: Dictionary[int, Vector2] = {}
var _shown: Dictionary[int, Stand] = {}

func _ready() -> void:
	GameState.farm_loaded.connect(_reload)
	for changed: Signal in [GameState.tortoise_days_changed, GameState.world_seed_changed, GameState.terrain_changed,
			GameState.structures_changed, GameState.stone_changed, GameState.crops_changed, GameState.nails_changed, GameState.well_changed]:
		changed.connect(refresh)
	_reload()

func _reload() -> void:
	for stand: Stand in _shown.values():
		stand.free()
	_shown.clear()
	refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	var done: Dictionary = KnockStones.today(GameState.tortoise_days, day).get("done", {})
	left.clear()
	for slot: int in TortoiseSpots.COUNT:
		var at := TortoiseSpots.place(GameState, slot, day)
		var pos := ForageView._ground(at) if at.is_finite() else Vector3.INF
		var site := [GameState.world_seed, day, pos]
		if at.is_finite():
			for corner: Vector2 in SurfaceScatter._BLEND_STEPS + SurfaceScatter._DIAGONAL_STEPS:
				site.append(Terrain.height(at + corner, GameState.dug))
		var stand: Stand = _shown.get(slot)
		if stand and stand.get_meta("site") != site:
			stand.free()
			_shown.erase(slot)
			stand = null
		if not at.is_finite():
			continue
		if slot not in done.get(GameState.local_player_id, []):
			left[slot] = at
		var awake := done.values().any(func(slots: Array) -> bool: return slot in slots)
		if not stand:
			stand = Stand.new()
			_shown[slot] = stand
			add_child(stand)
			stand.position = pos
			stand.set_meta("site", site)
			stand.build(TortoiseSun.deal(GameState.world_seed, day, slot, 1).tiny, false)
		elif awake != stand.awake:
			stand.stroll = 0 if awake else 1
			stand.notch = -1
		stand.awake = awake
		_show_stand(stand, 0)

func target() -> Dictionary:
	for slot: int in left:
		if OldShapes.near(GameState, GameState.local_player_id, left[slot]):
			return {"at": ForageView._ground(left[slot]), "tortoise": slot, "action": &"interact", "verb": "Warm the tortoise"}
	return {}

func _process(delta: float) -> void:
	if day != GameClock.get_day_index():
		refresh()
	for stand: Stand in _shown.values():
		_show_stand(stand, delta)

func _show_stand(stand: Stand, delta: float) -> void:
	stand.light()
	var still := GameSettings.reduced_effects()
	var pick := 6 if stand.awake else 1
	for play: Dictionary in CoopWalkers.gathering.values():
		if play.find.has("tortoise") and play.phase == "aim" and play.find.at == Vector2(stand.position.x, stand.position.z):
			pick = 6 if still else 6 + roundi(5 * sin((Time.get_ticks_msec() - int(play.start)) * 0.002))
			break
	if stand.notch != pick or stand.stroll < 1:
		stand.stroll = 1.0 if still else minf(1, stand.stroll + delta * 0.4)
		stand.aim(pick)
		stand.pose(6, 3.0 if stand.awake else 0.0, stand.stroll if stand.awake else 0.0)

extends Node3D
## One rack for the viewer, a separate set of shoes for every pitcher.
const Rules := preload("res://scripts/world/horseshoes.gd")
const TINT := [Color("#ef674f"), Color("#2cb5ae"), Color("#ffbd44"), Color("#9074d9")]
const MILK := Color("#fff1c3")
const SAND := Color("#f5bc71")
const WOOD := Color("#ae5338")
const DARK := Color("#593c47")
var center := Vector2.INF
var rack: Array[MeshInstance3D] = []
var cap: MeshInstance3D
var ribbon: MeshInstance3D
var sets: Dictionary = {}
var sounds: Array[AudioStreamWAV] = []


func _ready() -> void:
	for changed: Signal in [GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed,
			GameState.crops_changed, GameState.farm_loaded, GameState.world_seed_changed]:
		changed.connect(refresh)
	GameState.farm_loaded.connect(reset)
	refresh()


func reset() -> void:
	for group: Node in sets.values():
		group.free()
	sets.clear()


func ground(offset: Vector2) -> Vector3:
	return Vector3(offset.x, Terrain.height(center + offset, GameState.dug) - position.y, offset.y)


func refresh() -> void:
	reset()
	for child: Node in get_children():
		child.free()
	rack.clear()
	center = Rules.site(GameState)
	if not center.is_finite():
		return
	position = Vector3(center.x, Terrain.height(center, GameState.dug), center.y)
	RoundKit.node(self, "Sand", "pitch_pit", _pit)
	cap = RoundKit.node(self, "Button", "pitch_cap", _cap, Vector3.UP * 1.06)
	ribbon = RoundKit.node(self, "Windsock", "pitch_flag", _flag, Vector3(-0.85, 1.12, -0.93))
	var shelf := ground(Vector2(-0.93, 4.1))
	RoundKit.node(self, "Rack", "pitch_rack", _rack, shelf)
	for i: int in 4:
		var shoe := _shoe(self, i, i)
		shoe.position = shelf + Vector3(0, 0.42, (i - 1.5) * 0.34)
		shoe.rotation_degrees = Vector3(62, 90, 0)
		shoe.scale = Vector3.ONE * 0.78
		rack.append(shoe)
	for i: int in 2:
		for j: int in range(-3, 4):
			RoundKit.node(self, "Chalk", "pitch_mark%d" % i, _mark.bind(i), ground(Vector2(j * 0.2, 4.55 + i)))


static func _pit(k: RoundKit) -> void:
	k.box(Vector3(2, 0.34, 2), WOOD, Vector3.ZERO, Vector3.ZERO, 0.22, 0.08)
	k.box(Vector3(1.93, 0.11, 1.93), SAND, Vector3.UP * 0.16, Vector3.ZERO, 0.19)
	for side: int in [-1, 1]:
		k.box(Vector3(0.14, 0.2, 2), TINT[0], Vector3(side * 0.93, 0.17, 0))
		k.box(Vector3(1.8, 0.16, 0.13), WOOD, Vector3(0, 0.16, side * 0.935))
	for i: int in 12:
		var z := (i - 5.5) * 0.14
		k.ball(Vector3(1.68, 0.055, 0.12), SAND.lightened(0.13), Vector3(0, 0.21, z))
	k.box(Vector3(1.9, 0.46, 0.2), TINT[1], Vector3(0, 0.38, -0.94), Vector3.ZERO, 0.1, 0.09)
	for i: int in range(-2, 3):
		k.box(Vector3(0.16, 0.16, 0.06), MILK if i else TINT[2], Vector3(i * 0.32, 0.44, -0.84), Vector3(0, 0, 45))
	k.can(0.09, 0.08, 0.9, DARK, Vector3.UP * 0.2)
	for i: int in 4:
		k.can(0.097, 0.097, 0.1, MILK if i % 2 else TINT[0], Vector3.UP * (0.66 + i * 0.1))
	k.can(0.04, 0.04, 0.65, WOOD, Vector3(-0.85, 0.55, -0.93))
	k.ball(Vector3.ONE * 0.13, TINT[2], Vector3(-0.85, 1.2, -0.93))


static func _cap(k: RoundKit) -> void:
	k.ball(Vector3(0.34, 0.24, 0.34), TINT[2])
	for x: float in [-0.07, 0.07]:
		k.ball(Vector3(0.04, 0.07, 0.04), DARK, Vector3(x, 0, 0.15))
	k.box(Vector3(0.09, 0.05, 0.08), TINT[0], Vector3(0, -0.025, 0.17))


static func _flag(k: RoundKit) -> void:
	for i: int in 4:
		k.box(Vector3(0.11, 0.13, 0.055), MILK if i == 1 else TINT[0], Vector3(0.055 + i * 0.1, -i * 0.028, sin(i * 2.0) * 0.035))


static func _rack(k: RoundKit) -> void:
	for z: float in [-0.56, 0.56]:
		k.box(Vector3(0.28, 0.5, 0.15), WOOD, Vector3(0, 0.12, z))
	k.box(Vector3(0.4, 0.16, 1.4), TINT[1], Vector3.UP * 0.26)
	k.box(Vector3(0.09, 0.19, 1.36), MILK, Vector3(-0.13, 0.39, 0))


static func _mark(k: RoundKit, i: int) -> void:
	k.box(Vector3(0.19 if not i else 0.12, 0.12, 0.1), MILK if not i else TINT[2], Vector3.DOWN * 0.02)


static func _iron(k: RoundKit, slot: int, player: int) -> void:
	var arc: Array[Vector3] = [Vector3(-0.16, 0, 0.16)]
	for j: int in 13:
		arc.append(Vector3(-cos(j * PI / 12), 0, -sin(j * PI / 12)) * 0.16)
	arc.append(Vector3(0.16, 0, 0.16))
	k.tube(arc, 0.054, TINT[slot], 8)
	for x: float in [-0.16, 0.16]:
		k.box(Vector3(0.13, 0.115, 0.11), TINT[player], Vector3(x, 0, 0.16))
		k.box(Vector3(0.115, 0.11, 0.035), MILK, Vector3(x, 0, 0.09))
	for dot: int in slot + 1:
		var a := (dot - slot * 0.5) * 0.38
		k.ball(Vector3.ONE * 0.045, MILK, Vector3(0.16 * sin(a), 0.05, -0.16 * cos(a)))


static func _shoe(parent: Node3D, i: int, player: int) -> MeshInstance3D:
	return RoundKit.node(parent, "Shoe", "iron%d_%d" % [i, player], _iron.bind(i, player))


static func _dent(k: RoundKit) -> void:
	k.can(0.19, 0.19, 0.016, WOOD.lightened(0.22))
	k.ring(0.19, 0.032, SAND)


static func _stars(k: RoundKit) -> void:
	for i: int in 8:
		var a := TAU * i / 8
		k.box(Vector3(0.09, 0.2, 0.09), TINT[i % 4], Vector3(sin(a), 0.2 * sin(3 * a), cos(a)) * 0.55, Vector3(0, rad_to_deg(a), 35))


# A damped pair of metal tones, a short sandy knock and two separate strikes.
static func _sound(kind: int) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 16000
	var data := PackedByteArray()
	data.resize(16000)
	for i: int in 8000:
		var t := i / 16000.0
		if kind == 2 and t >= 0.18:
			t -= 0.18
		var sample := sin(TAU * 885 * t) + 0.45 * sin(TAU * 1412 * t)
		if kind == 0:
			sample = (sin(TAU * t * (150 - 240 * t)) + 0.32 * sin(i * i * 0.27)) * exp(-25 * t)
		data.encode_s16(2 * i, int(12500 * sample * minf(1, t * 240) * exp(-15 * t)))
	sound.data = data
	return sound


func _group(who: String) -> Node3D:
	var group := Node3D.new()
	add_child(group)
	sets[who] = group
	for i: int in 4:
		_shoe(group, i, posmod(who.trim_prefix("player_").to_int() - 1, 4))
	for i: int in 4:
		RoundKit.node(group, "Dent", "pitch_dent", _dent)
	RoundKit.node(group, "Cheer", "pitch_stars", _stars, Vector3.UP * 1.25)
	var sound := AudioStreamPlayer3D.new()
	sound.max_distance = 16
	sound.volume_db = -6
	group.add_child(sound)
	return group


func _process(_delta: float) -> void:
	if not center.is_finite():
		return
	var me := GameState.local_player_id
	var breeze := Rules.wind(GameState.world_seed, GameClock.get_day_index(), GameState.skill_level("stamina", me), MinigameSettings.mode())
	ribbon.rotation.z = -1.15 if breeze == 0 else -0.08
	ribbon.rotation.y = PI if breeze < 0 else 0.0
	cap.rotation.y = 0
	var used := 0
	var active: Array[String] = []
	for who: String in GameState.pitch_runs:
		var r: Dictionary = GameState.pitch_runs[who]
		if r.get("at") == center:
			active.append(who)
			_show(who, r)
			if who == me:
				used = r.shots.size() + int(r.held)
	for who: String in sets.keys():
		if who not in active:
			sets[who].free()
			sets.erase(who)
	for i: int in 4:
		rack[i].visible = i >= used


func _show(who: String, r: Dictionary) -> void:
	var group: Node3D = sets[who] if sets.has(who) else _group(who)
	var still := GameSettings.reduced_effects()
	var start := ground(Rules.LINE + Vector2(0.42, r.line)) + Vector3.UP * 1.0
	var count: int = r.shots.size()
	var star: Node3D = group.get_child(8)
	star.hide()
	for i: int in 4:
		var shoe: Node3D = group.get_child(i)
		var dent: Node3D = group.get_child(i + 4)
		dent.hide()
		shoe.visible = i < count + int(r.held)
		if i >= count:
			if shoe.visible:
				var swing := 0.0 if still else sin(Time.get_ticks_msec() * 0.004)
				shoe.position = start + Vector3(0, 0.12 * swing * swing, swing * 0.31)
				shoe.rotation = Vector3(1 + swing * 0.6, 0, 0)
			continue
		var shot: Vector3 = r.shots[i]
		var last: bool = not r.held and i == count - 1
		var age: float = r.age - Rules.FLIGHT if last else 5.0
		var t := 1.0 if still else clampf(1 + age / Rules.FLIGHT, 0, 1)
		var end := Vector3(shot.x, 0.29 + (i * 0.105 if shot.z >= 3 else 0.0), shot.y)
		if shot.z == 2:
			end.y += 0.12
		shoe.position = start.lerp(end, t) + Vector3.UP * 5.6 * t * (1 - t)
		shoe.rotation = Vector3(0, t * TAU + i * 0.55, -signf(shot.x) * t if shot.z == 2 else 0.0)
		if t < 1:
			continue
		dent.visible = shot.z < 2
		dent.position = Vector3(shot.x, 0.23, shot.y)
		if last and group.get_meta("heard", -1) != r.number:
			group.set_meta("heard", r.number)
			if age < 0.45:
				if sounds.is_empty():
					sounds.assign([_sound(0), _sound(1), _sound(2)])
				var sound: AudioStreamPlayer3D = group.get_child(9)
				sound.stream = sounds[2 if shot.z == 4 else int(shot.z >= 2)]
				sound.play()
		if still or age >= 1.1:
			continue
		if shot.z == 2:
			shoe.rotation.z += sin(age * 24) * (1.1 - age) * 0.25
		if shot.z == 4:
			cap.rotation.y = TAU * minf(age / 0.7, 1)
		if r.first:
			star.show()
			star.scale = Vector3.ONE * (0.2 + sin(age * PI / 1.1))
			star.rotation.y = age * 3


func comment(result: int, n: int) -> String:
	return ["The sand caught it.", "Close counts here. Quality has filed a complaint.", "Leaner. Technically still in contact with the standard.", "Right on the button.", "One for each ear."][result]

extends Node3D
## One rack for the viewer, a separate set of shoes for every pitcher.
const Rules := preload("res://scripts/world/horseshoes.gd")
const TINT := [Color("#ef674f"), Color("#2cb5ae"), Color("#ffbd44"), Color("#9074d9")]
const MILK := Color("#fff1c3")
const SAND := Color("#f5bc71")
const WOOD := Color("#ae5338")
const DARK := Color("#593c47")
const PAST := " past"
# Milliseconds a missed landing stays out: the whole time, and at least this long
# when the next round already has a shoe down.
const OUT_MS := 1800
const GLIMPSE_MS := 600
const ASIDES := [
	["The sand caught it.", "That one missed the stake.", "You made a small crater."],
	["Close counts here, whatever Quality says.", "That's close enough to score."],
	["It's a leaner! It's still touching the stake.", "It's leaning on the stake."],
	["Right on the button.", "A perfect fit. Keep the receipt."],
	["One for each ear.", "You got two on the stake!"]]
const BRAM_LINES := [
	["Doc, that's where I keep my spare nuts.", "Good catch, sand. You're hired."],
	["One washer short, Doc.", "I'd count it. My wrench is wider."],
	["That's how I stand after a long shift.", "Easy, Doc. It's having a little rest."],
	["Fits like a socket, Doc.", "That's the sound of a tidy toolbox."],
	["Twice! I thought that was my kettle.", "Doc, you've found the doorbell."]]
# Behind the pit and by the throwing line, both outside the lane.
const LAMPS := [Vector2(1.6, -0.7), Vector2(-1.6, 4.7)]
var center := Vector2.INF
var lamps: Array[MeshInstance3D] = []
var lit: bool = false
var lamp_wait: float = 0.0
var rack: Array[MeshInstance3D] = []
var cap: MeshInstance3D
var ribbon: MeshInstance3D
var sets: Dictionary = {}
var heard: Dictionary = {}
var late: Dictionary = {}
var sounds: Array[AudioStreamWAV] = []


func _ready() -> void:
	for changed: Signal in [GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed,
			GameState.crops_changed, GameState.farm_loaded, GameState.world_seed_changed]:
		changed.connect(refresh)
	GameState.farm_loaded.connect(reset)
	GuestMorning.watch(self, reset)
	refresh()


func reset() -> void:
	for group: Node in sets.values():
		group.free()
	sets.clear()
	heard.clear()
	late.clear()


func ground(offset: Vector2) -> Vector3:
	return Vector3(offset.x, Terrain.height(center + offset, GameState.dug) - position.y, offset.y)


func refresh() -> void:
	var next := Rules.site(GameState)
	if center == next:
		return
	reset()
	for child: Node in get_children():
		child.free()
	rack.clear()
	lamps.clear()
	center = next
	if not center.is_finite():
		return
	position = Vector3(center.x, Terrain.height(center, GameState.dug), center.y)
	RoundKit.node(self, "Sand", "pitch_pit", _pit)
	cap = RoundKit.node(self, "Button", "pitch_cap", _cap, Vector3.UP * 1.06)
	ribbon = RoundKit.node(self, "Windsock", "pitch_flag", _flag, Vector3(-0.85, 1.12, -0.93))
	var shelf := ground(Vector2(-0.93, 2.5))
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
	for at: Vector2 in LAMPS:
		_lamp(ground(at))
	_light(RoadLamps.glow_now())


# The road lamps' lantern, a little shorter, with a small light of its own.
func _lamp(at: Vector3) -> void:
	var pole := MeshInstance3D.new()
	pole.name = "Lantern"
	pole.position = at + Vector3.UP * 0.45
	add_child(pole)
	var head := MeshInstance3D.new()
	head.position.y = 0.6
	pole.add_child(head)
	RoadLamps.CuteProps.lantern(pole, head, 0.9, 0.3)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.84, 0.6)
	light.light_energy = 2.0
	light.omni_range = 4.5
	light.position = head.position
	pole.add_child(light)
	lamps.append(head)


func _light(on: bool) -> void:
	lit = on
	for head: MeshInstance3D in lamps:
		head.material_override = RoadLamps.head_material(on)
		head.get_parent().get_child(1).visible = on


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


func _process(delta: float) -> void:
	if not center.is_finite():
		return
	lamp_wait -= delta
	if lamp_wait <= 0:
		lamp_wait = RoadLamps.POLL_S
		if lit != RoadLamps.glow_now():
			_light(not lit)
	var camera := get_viewport().get_camera_3d()
	if GameState.pitch_runs.is_empty() and sets.is_empty() and camera and not camera.is_position_in_frustum(global_position) and not camera.is_position_in_frustum(global_position + Vector3.BACK * 5):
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
		if not Rules.run_is_current(r):
			continue
		var old := _missed(who, r)
		if old:
			active.append(who + PAST)
			_show(who + PAST, r.past.merged({"held": false}))
		if r.get("at") == center:
			active.append(who)
			_show(who, r)
			# Two rounds never lie in the sand together.
			sets[who].visible = not (old and _down(r))
			if who == me:
				used = r.shots.size() + int(r.held)
	if active.is_empty() and bram_here():
		var turn := bram_turn(GameState.world_seed, GameClock.get_day_index(), GameClock.get_hour(), Rules.SITES.find(center))
		if not turn.is_empty():
			active.append("bram")
			_show("bram", turn)
	for who: String in sets.keys():
		if who not in active:
			sets[who].free()
			sets.erase(who)
	for book: Dictionary in [heard, late]:
		for who: String in book.keys():
			if who != "bram" and not GameState.pitch_runs.has(who.trim_suffix(PAST)):
				book.erase(who)
	for i: int in 4:
		rack[i].visible = i >= used


# A round can end or start over between two snapshots. Lay its last shoes out for a
# moment on any screen that did not see them land.
func _missed(who: String, r: Dictionary) -> bool:
	var past: Dictionary = r.get("past", {})
	if past.get("at") != center or past.age >= Rules.KEEP or r.get("shots", []).size() >= past.shots.size():
		return false
	var now := Time.get_ticks_msec()
	if heard.get(who, 0) < past.number and late.get(who, [0])[0] != past.number:
		late[who] = [past.number, now]
	return late.get(who, [0])[0] == past.number and now - late[who][1] < (GLIMPSE_MS if _down(r) else OUT_MS)


# Whether this round has a shoe in the sand.
func _down(r: Dictionary) -> bool:
	var flying: bool = not r.get("held", true) and r.age < Rules.FLIGHT and not GameSettings.reduced_effects()
	return r.get("shots", []).size() > int(flying)


func _show(who: String, r: Dictionary) -> void:
	var group: Node3D = sets[who] if sets.has(who) else _group(who)
	var past := who.ends_with(PAST)
	var key := who
	who = who.trim_suffix(PAST)
	var still := GameSettings.reduced_effects()
	var start := ground(Rules.LINE + Vector2(0.42, r.line)) + Vector3.UP * 1.0
	if who == "bram":
		start = ground(Rules.BRAM + Vector2(-0.4, 0)) + Vector3.UP
	else:
		var foot := ClaimCase.foot_of(GameState, who)
		if foot.is_finite() and foot.distance_to(center + Rules.LINE) < 2:
			start = ground(foot - center + Vector2(0.42, 0)) + Vector3.UP
	var count: int = r.shots.size()
	var rings := 0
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
		var end := Vector3(shot.x, 0.29 + (rings * 0.105 if shot.z >= 3 else 0.0), shot.y)
		rings += int(shot.z >= 3)
		if shot.z == 2:
			end.y += 0.12
		shoe.position = start.lerp(end, t) + Vector3.UP * 5.6 * t * (1 - t)
		shoe.rotation = Vector3(0, t * TAU + i * 0.55, -signf(shot.x) * t if shot.z == 2 else 0.0)
		if t < 1:
			continue
		dent.visible = shot.z < 2
		dent.position = Vector3(shot.x, 0.23, shot.y)
		if last and age >= 0 and heard.get(key, -1) != r.number:
			heard[key] = r.number
			if age < 0.45 or past:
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


func bram_here() -> bool:
	if not center.is_finite() or GameClock.get_hour() < 19.5 or GameClock.get_hour() >= 21:
		return false
	var pose := GameState.npc_pose("bram")
	return not pose.is_empty() and not pose.walking and (center + Rules.BRAM).distance_to(pose.at) < 0.3


# Short turns, once he has walked over to site `at`. A player always goes first.
static func bram_turn(world: int, day: int, hour: float, at: int = 0) -> Dictionary:
	var elapsed := (hour - 19.5) * GameClock.DEFAULT_SECONDS_PER_DAY / 24 - Rules.BRAM_WALK[at]
	if elapsed < 0 or hour >= 21:
		return {}
	var n := floori(elapsed / 12)
	var t := elapsed - n * 12
	if t >= 5:
		return {}
	var roll := ZoneDepth.stream(world, "bram_shoe", n, day)
	var shots := PackedVector3Array()
	if t >= 1.5:
		shots.append(Rules.land(world, day, "bram", n, (ZoneDepth.draw(roll, 0, 17) - 8) * 0.075, 0.6, 0, -1))
	return {"number": n, "age": maxf(0, t - 1.5), "shots": shots, "held": shots.is_empty(), "first": false, "line": 0}


func comment(result: int, n: int) -> String:
	var day := GameClock.get_day_index()
	if bram_here():
		return "Bram: " + NpcMoods.daily_line(GameState.world_seed, day, "bram", str(result), BRAM_LINES[result])
	var lines: Array = ASIDES[result]
	return lines[(day + n) % lines.size()]

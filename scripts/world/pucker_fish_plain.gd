class_name PuckerFishPlain
extends RefCounted
## The plain look of the ten Pucker Lake fish (slice 490): the same fish in a few simple rounded pieces,
## in the same colours, with the same parts so that PuckerFish can move them. Sizes are in metres here and
## in tenths of a metre for StoryClay (U).

const U: float = 10.0
const INK := Color("#15121c")
const WHITE := Color.WHITE


## What each fish is made of: radii of its body, where its joints sit (from the body's middle), its colours.
static func look(id: String) -> Dictionary:
	match id:
		"pucker_dace":
			return {"y": 0.086, "r": Vector3(0.060, 0.072, 0.090), "body": Color("#fbe9ee"), "belly": Color("#f6c9d3"), "fin": Color("#f4728c"), "eye": 0.030, "mouth": Color("#ec6f6e"),
				"dorsal": Vector3(0, 0.062, 0.012), "dh": 0.08, "tail": 0.108, "tl": 0.09, "fin_at": Vector3(0.05, -0.026, -0.012), "fl": 0.06}
		"rustwhisker_mudminnow":
			return {"y": 0.090, "r": Vector3(0.060, 0.066, 0.104), "body": Color("#8f5c38"), "belly": Color("#f3ddb2"), "fin": Color("#b07b4c"), "eye": 0.0245, "mouth": Color("#4b1622"),
				"dorsal": Vector3(0, 0.062, 0.020), "dh": 0.08, "tail": 0.118, "tl": 0.09, "fin_at": Vector3(0.052, -0.024, -0.040), "fl": 0.058}
		"grumble_tetra":
			return {"y": 0.057, "r": Vector3(0.050, 0.052, 0.054), "body": Color("#9a78d0"), "belly": Color("#cdb6f0"), "fin": Color("#8a62c6"), "eye": 0.0165, "mouth": Color("#5e3f9a"),
				"dorsal": Vector3(0, 0.046, 0.010), "dh": 0.045, "tail": 0.054, "tl": 0.045, "fin_at": Vector3(0.046, -0.012, -0.006), "fl": 0.036}
		"dribble_goby":
			return {"y": 0.102, "r": Vector3(0.040, 0.072, 0.084), "body": Color("#6fd6ae"), "belly": Color("#ddf8ea"), "fin": Color("#47b994"), "eye": 0.0235, "mouth": Color("#3b3a52"),
				"dorsal": Vector3(0, 0.070, 0.010), "dh": 0.065, "tail": 0.092, "tl": 0.07, "fin_at": Vector3(0.036, -0.014, -0.020), "fl": 0.048}
		"pickle_eel":
			return {"y": 0.052, "r": Vector3(0.058, 0.060, 0.105), "body": Color("#7a9b2e"), "belly": Color("#c9dc7a"), "fin": Color("#b9cf4a"), "eye": 0.0215, "mouth": Color("#43211b"),
				"dorsal": Vector3(0, 0.050, 0.0), "dh": 0.04, "tail": 0.086, "tl": 0.0, "fin_at": Vector3(0.046, -0.010, -0.050), "fl": 0.034}
		"bathing_cap_bream":
			return {"y": 0.085, "r": Vector3(0.068, 0.080, 0.082), "body": Color("#3f8fe3"), "belly": Color("#b4dcf8"), "fin": Color("#2f6fcb"), "eye": 0.030, "mouth": Color("#3b2744"),
				"dorsal": Vector3(0, 0.078, 0.026), "dh": 0.075, "tail": 0.098, "tl": 0.095, "fin_at": Vector3(0.066, -0.026, -0.018), "fl": 0.066}
		"towel_stripe_darter":
			return {"y": 0.091, "r": Vector3(0.042, 0.048, 0.086), "body": Color("#f2705a"), "belly": Color("#fff0d2"), "fin": Color8(255, 200, 61), "eye": 0.0, "mouth": Color("#5b2330"),
				"dorsal": Vector3(0, 0.050, 0.012), "dh": 0.05, "tail": 0.090, "tl": 0.075, "fin_at": Vector3(0.034, -0.032, -0.034), "fl": 0.056}
		"waterwing_sunfish":
			return {"y": 0.086, "r": Vector3(0.044, 0.086, 0.078), "body": Color("#f4c334"), "belly": Color("#fff0b0"), "fin": Color("#e8a92a"), "eye": 0.027, "mouth": Color("#5a2a1e"),
				"dorsal": Vector3(0, 0.082, 0.020), "dh": 0.065, "tail": 0.084, "tl": 0.06, "fin_at": Vector3(0.050, -0.010, -0.012), "fl": 0.024}
		"parasol_char":
			return {"y": 0.072, "r": Vector3(0.046, 0.056, 0.112), "body": Color("#2da79e"), "belly": Color("#f6e2c4"), "fin": Color("#1f857f"), "eye": 0.0235, "mouth": Color("#3e2430"),
				"dorsal": Vector3(0, 0.056, -0.002), "dh": 0.0, "tail": 0.134, "tl": 0.09, "fin_at": Vector3(0.044, -0.024, -0.040), "fl": 0.05}
		"blue_hour_trout":
			return {"y": 0.084, "r": Vector3(0.050, 0.066, 0.118), "body": Color("#1f3f9a"), "belly": Color("#6f8fdb"), "fin": Color("#2a3f9e"), "eye": 0.0245, "mouth": Color("#101840"),
				"dorsal": Vector3(0, 0.064, 0.004), "dh": 0.065, "tail": 0.134, "tl": 0.095, "fin_at": Vector3(0.046, -0.028, -0.034), "fl": 0.052}
	# Anyone else: a plain little grey-green fish.
	return {"y": 0.075, "r": Vector3(0.055, 0.065, 0.095), "body": Color("#9bb5a8"), "belly": Color("#dde8e0"), "fin": Color("#6f8f86"), "eye": 0.024, "mouth": Color("#3b3a52"),
		"dorsal": Vector3(0, 0.060, 0.010), "dh": 0.06, "tail": 0.100, "tl": 0.08, "fin_at": Vector3(0.050, -0.020, -0.020), "fl": 0.05}


static func build(fish: PuckerFish, id: String) -> void:
	var d: Dictionary = look(id)
	var r: Vector3 = d["r"]
	var y: float = d["y"]
	var skin: Color = d["body"]
	var fin: Color = d["fin"]
	var eye_r: float = d["eye"]
	var dorsal_at: Vector3 = d["dorsal"]
	var tail_z: float = d["tail"]
	var fin_at: Vector3 = d["fin_at"]
	var body := StoryClay.new()
	body.ball(Vector3.ZERO, r * 2.0 * U, skin)
	body.ball(Vector3(0, -0.30 * r.y, 0.02 * r.z) * U, Vector3(r.x * 1.7, r.y * 1.2, r.z * 1.8) * U, d["belly"])
	if id == "towel_stripe_darter":
		_towel(body, r)
	for side: float in NpcFigure.SIDES:
		if eye_r > 0.0:
			var at := Vector3(side * r.x * 0.74, r.y * 0.30, -r.z * 0.70)
			if id == "dribble_goby":  # frog eyes, up on the top
				at = Vector3(side * r.x * 0.62, r.y * 0.94, -r.z * 0.34)
				_ball(body, at + Vector3(0, -eye_r * 0.5, 0), Vector3.ONE * eye_r * 2.5, skin)
			_ball(body, at, Vector3.ONE * eye_r * 2.0, INK)
			_ball(body, at + Vector3(-eye_r * 0.30 * side, eye_r * 0.35, -eye_r * 0.75), Vector3.ONE * eye_r * 0.8, WHITE)
			_ball(body, Vector3(side * r.x * 0.88, -r.y * 0.12, -r.z * 0.52), Vector3(eye_r * 1.3, eye_r * 1.1, eye_r * 0.4), Color("#f58a98"), Vector3(0, -side * 0.7, 0))
		else:  # eyes shut: two happy arcs
			body.hoop(Vector3(side * r.x * 0.80, r.y * 0.34, -r.z * 0.66) * U, Vector2(0.026, 0.020) * U, 0.045, Color("#6b2c2a"), Vector3(0, -side * 0.9, 0), 10)
	if id == "pucker_dace":
		body.hoop(Vector3(0, -r.y * 0.20, -r.z * 1.02) * U, Vector2(0.040, 0.044) * U, 0.17, d["mouth"])
	else:
		_ball(body, Vector3(0, -r.y * 0.28, -r.z * 0.98), Vector3(r.x * 0.70, r.y * 0.20, 0.014), d["mouth"])
	_extras(body, id, r, skin, fin)
	fish.piece("body", "Body", body, Vector3(0, y, 0))
	_pieces(fish, id, d)


static func _pieces(fish: PuckerFish, id: String, d: Dictionary) -> void:
	var r: Vector3 = d["r"]
	var y: float = d["y"]
	var skin: Color = d["body"]
	var fin: Color = d["fin"]
	var dorsal_at: Vector3 = d["dorsal"]
	var tail_z: float = d["tail"]
	var fin_at: Vector3 = d["fin_at"]
	var dorsal := StoryClay.new()
	var dh: float = d["dh"]
	if id != "parasol_char":
		for i: int in 3:
			var tall: float = dh * (1.0 - 0.22 * absf(i - 1.0))
			dorsal.ball(Vector3(0, tall * 0.5, (i - 1.0) * dh * 0.32) * U, Vector3(0.012, tall, dh * 0.46) * U, fin, Vector3(0.28 * (i - 1.0), 0, 0))
	else:
		_parasol(dorsal)
	fish.piece("dorsal", "Dorsal", dorsal, Vector3(0, y, 0) + dorsal_at)
	var tail := StoryClay.new()
	var tl: float = d["tl"]
	if tl > 0.0:
		for side: float in NpcFigure.SIDES:
			tail.ball(Vector3(0, side * tl * 0.28, tl * 0.46) * U, Vector3(0.012, tl * 0.56, tl * 0.92) * U, fin, Vector3(-side * 0.6, 0, 0))
	else:  # the eel's tail is a curl, like the stalk on a pickle
		tail.tube([Vector3(0, 0.0, 0.0), Vector3(0, 0.012, 0.030) * U, Vector3(0, 0.034, 0.048) * U, Vector3(0, 0.058, 0.040) * U, Vector3(0, 0.060, 0.016) * U],
			[0.28, 0.2, 0.15, 0.1, 0.07], skin)
	fish.piece("tail", "Tail", tail, Vector3(0, y + (0.004 if id == "pickle_eel" else 0.0), tail_z))
	var fl: float = d["fl"]
	for side: float in NpcFigure.SIDES:
		var flipper := StoryClay.new()
		if id == "waterwing_sunfish":  # the arm floats stand in for its fins
			flipper.hoop(Vector3(side * 0.016, 0, 0) * U, Vector2(0.062, 0.062) * U, 0.15, Color("#ff7a1c"), Vector3(0, PI / 2, 0))
		elif id == "towel_stripe_darter":  # propped straight down
			flipper.ball(Vector3(side * fl * 0.2, -fl * 0.45, fl * 0.1) * U, Vector3(fl * 0.5, fl, 0.010) * U, fin, Vector3(0, side * 0.5, 0))
		else:
			flipper.ball(Vector3(side * fl * 0.40, -fl * 0.10, fl * 0.30) * U, Vector3(fl * 0.95, fl * 0.62, 0.014) * U, fin, Vector3(0, -side * 0.65, -side * 0.35))
		fish.piece("fin_l" if side < 0.0 else "fin_r", "FinL" if side < 0.0 else "FinR", flipper, Vector3(side * fin_at.x, y + fin_at.y, fin_at.z))
	match id:
		"rustwhisker_mudminnow":
			_whiskers(fish, y, r)
		"dribble_goby":
			_drips(fish, y)
		"blue_hour_trout":
			lamps(fish, y, r)


## A ball placed and sized in metres.
static func _ball(clay: StoryClay, at: Vector3, size: Vector3, tint: Color, turn: Vector3 = Vector3.ZERO) -> void:
	clay.ball(at * U, size * U, tint, turn)


static func _towel(body: StoryClay, r: Vector3) -> void:
	var bands: Array[Color] = [Color("#fff0d2"), Color("#2fb6b0"), Color("#fff0d2"), Color8(255, 200, 61), Color("#fff0d2")]
	for i: int in bands.size():
		var z: float = -0.050 + 0.034 * i
		var scale: float = sqrt(maxf(1.0 - pow(z / r.z, 2.0), 0.05))
		body.ball(Vector3(0, 0, z) * U, Vector3(r.x * 2.06 * scale, r.y * 2.06 * scale, 0.017) * U, bands[i])


static func _parasol(dorsal: StoryClay) -> void:
	dorsal.tube([Vector3(0, 0, 0), Vector3(0, 0.030, 0.0) * U, Vector3(0, 0.064, 0.0) * U], [0.04, 0.04, 0.04], Color("#c7a56a"), 6)
	dorsal.ball(Vector3(0, 0.060, 0) * U, Vector3(0.150, 0.050, 0.150) * U, Color("#e24840"))
	for i: int in 4:  # cream spokes
		dorsal.ball(Vector3(0, 0.066, 0) * U, Vector3(0.152, 0.046, 0.030) * U, Color("#fff3dc"), Vector3(0, i * PI / 4.0, 0))


static func _extras(body: StoryClay, id: String, r: Vector3, skin: Color, fin: Color) -> void:
	match id:
		"rustwhisker_mudminnow":
			body.hoop(Vector3(0, 0, -0.028) * U, Vector2(r.x * 2.14, r.y * 2.12) * U, 0.17, Color("#ba4a20"))
		"grumble_tetra":
			for i: int in 7:
				var a: float = i * 0.9
				body.ball(Vector3(sin(a) * r.x * 0.95, cos(a * 1.3) * r.y * 0.8, 0.02 + 0.03 * sin(a * 2.0)) * U, Vector3.ONE * 0.011 * U, Color("#b896ea"))
		"pickle_eel":
			for i: int in 8:
				var a: float = i * 1.7
				body.ball(Vector3(sin(a) * r.x * 0.96, cos(a) * r.y * 0.96, -0.07 + 0.02 * i) * U, Vector3.ONE * 0.012 * U, Color("#a8c84a"))
		"bathing_cap_bream":
			body.ball(Vector3(0, r.y * 0.30, -r.z * 0.34) * U, Vector3(r.x * 2.08, r.y * 1.36, r.z * 1.34) * U, Color("#f6f4ee"))
			body.ball(Vector3(0, -r.y * 0.62, -r.z * 0.40) * U, Vector3(0.024, 0.008, 0.024) * U, Color("#f2c94c"))
		"waterwing_sunfish":
			body.ball(Vector3(0, -r.y * 0.30, -r.z * 0.98) * U, Vector3(0.012, 0.014, 0.010) * U, Color("#f27d90"))
		"blue_hour_trout":
			pass


## The trout's lamps are a piece of their own so that they can glow.
static func lamps(fish: PuckerFish, y: float, r: Vector3) -> void:
	var clay := StoryClay.new()
	clay.shine = true
	for side: float in NpcFigure.SIDES:
		for i: int in 7:
			clay.ball(Vector3(side * r.x * 0.97, -0.004, -0.060 + 0.0195 * i) * U, Vector3.ONE * 0.016 * U, Color("#8df3ff"))
	fish.piece("body__Lights", "Lights", clay, Vector3(0, y, 0))


static func _whiskers(fish: PuckerFish, y: float, r: Vector3) -> void:
	var scarf := StoryClay.new()
	scarf.tube([Vector3(0, 0, 0), Vector3(0.006, -0.020, 0.040) * U, Vector3(0.010, -0.040, 0.100) * U], [0.14, 0.15, 0.17], Color("#ba4a20"), 8)
	fish.piece("scarf", "Scarf", scarf, Vector3(0.040, y + 0.020, -0.050))
	for side: float in NpcFigure.SIDES:
		var w := StoryClay.new()
		w.tube([Vector3(0, 0, 0), Vector3(side * 0.026, -0.004, -0.014) * U, Vector3(side * 0.056, -0.020, -0.004) * U, Vector3(side * 0.070, -0.046, 0.020) * U],
			[0.06, 0.05, 0.04, 0.03], Color("#ee8a2e"), 6)
		fish.piece("whisker_l" if side < 0.0 else "whisker_r", "WhiskerL" if side < 0.0 else "WhiskerR", w, Vector3(side * 0.036, y - 0.022, -0.098))


static func _drips(fish: PuckerFish, y: float) -> void:
	for key: String in ["drip_a", "drip_b"]:
		var drop := StoryClay.new()
		drop.ball(Vector3.ZERO, Vector3(0.026, 0.032, 0.026) * U, Color("#a9e6f7"))
		drop.ball(Vector3(0, 0.014, 0) * U, Vector3(0.010, 0.020, 0.010) * U, Color("#a9e6f7"))
		fish.piece(key, key.to_pascal_case(), drop, Vector3(-0.014 if key == "drip_a" else 0.016, y - 0.070, -0.040 if key == "drip_a" else 0.030), true)

class_name PuckerFish
extends Node3D
## The ten fish of Pucker Lake, as swimming art (slice 490). `PuckerFish.make(id)` gives one that
## swims on the spot: tail, fins and a small bob. It looks along -Z and its belly rests on the origin.
## `PuckerFish.picture(id)` is its see-through catch-card picture. Nothing here is part of the game's rules.

const IDS: Array[String] = [
	"pucker_dace", "rustwhisker_mudminnow", "grumble_tetra", "dribble_goby", "pickle_eel",
	"bathing_cap_bream", "towel_stripe_darter", "waterwing_sunfish", "parasol_char", "blue_hour_trout",
]
const MODEL_DIR: String = "res://assets/voxels_cute/fish_%s.glb"
const PICTURE_DIR: String = "res://assets/ui/pucker_fish/%s.png"
## Every fish has these; a few have more (see EXTRA_PARTS).
const PARTS: Array[String] = ["body", "dorsal", "tail", "fin_l", "fin_r"]
const EXTRA_PARTS: Dictionary[String, Array] = {
	"rustwhisker_mudminnow": ["scarf", "whisker_l", "whisker_r"],
	"dribble_goby": ["drip_a", "drip_b"],
	"blue_hour_trout": ["body__Lights"],
}
## All motion is a whole number of beats in this many seconds, so the loop closes and time never grows.
const CYCLE_S: float = 12.0
const BOB_M: float = 0.012
const DRIP_EVERY_BEATS: float = 4.0
## How much the lights shine at glow 0 and at glow 1 (the strength of the glow in the model's lamp finish).
const LAMP_DIM: float = 0.15
const LAMP_FULL: float = 2.4
## The recovery body of each fish, in metres: its middle's height, its radii, the colors of skin, belly and
## fins, its eyes' radius, where the top fin and its height go, the tail's place and length, a side fin's
## place and length. The joints are the model's own, so either body swims the same.
const RECOVERY: Dictionary[String, Array] = {
	"pucker_dace": [0.0864, Vector3(0.060, 0.076, 0.090), Color("#fbe9ee"), Color("#f6c9d3"), Color("#f4728c"), 0.030, Vector3(0, 0.062, 0.012), 0.075, 0.108, 0.09, Vector3(0.050, -0.026, -0.012), 0.060],
	"rustwhisker_mudminnow": [0.0897, Vector3(0.060, 0.074, 0.104), Color("#8f5c38"), Color("#f3ddb2"), Color("#b07b4c"), 0.025, Vector3(0, 0.062, 0.020), 0.075, 0.118, 0.09, Vector3(0.052, -0.024, -0.040), 0.058],
	"grumble_tetra": [0.0568, Vector3(0.050, 0.052, 0.054), Color("#9a78d0"), Color("#cdb6f0"), Color("#8a62c6"), 0.017, Vector3(0, 0.046, 0.010), 0.045, 0.054, 0.05, Vector3(0.046, -0.012, -0.006), 0.036],
	"dribble_goby": [0.1019, Vector3(0.040, 0.076, 0.084), Color("#6fd6ae"), Color("#ddf8ea"), Color("#47b994"), 0.024, Vector3(0, 0.070, 0.010), 0.060, 0.092, 0.07, Vector3(0.036, -0.014, -0.020), 0.048],
	"pickle_eel": [0.0518, Vector3(0.056, 0.052, 0.105), Color("#7a9b2e"), Color("#c9dc7a"), Color("#b9cf4a"), 0.022, Vector3(0, 0.050, 0), 0.040, 0.086, 0.0, Vector3(0.046, -0.010, -0.050), 0.034],
	"bathing_cap_bream": [0.085, Vector3(0.068, 0.080, 0.082), Color("#3f8fe3"), Color("#b4dcf8"), Color("#2f6fcb"), 0.030, Vector3(0, 0.078, 0.026), 0.070, 0.098, 0.09, Vector3(0.066, -0.026, -0.018), 0.066],
	"towel_stripe_darter": [0.0914, Vector3(0.042, 0.048, 0.086), Color("#f2705a"), Color("#fff0d2"), Color("#ffc83d"), 0.018, Vector3(0, 0.050, 0.012), 0.050, 0.090, 0.075, Vector3(0.034, -0.032, -0.034), 0.056],
	"waterwing_sunfish": [0.0859, Vector3(0.044, 0.086, 0.078), Color("#f4c334"), Color("#fff0b0"), Color("#e8a92a"), 0.027, Vector3(0, 0.082, 0.020), 0.060, 0.084, 0.06, Vector3(0.050, -0.010, -0.012), 0.024],
	"parasol_char": [0.0722, Vector3(0.046, 0.060, 0.112), Color("#2da79e"), Color("#f6e2c4"), Color("#1f857f"), 0.024, Vector3(0, 0.056, -0.002), 0.0, 0.134, 0.09, Vector3(0.044, -0.024, -0.040), 0.050],
	"blue_hour_trout": [0.0844, Vector3(0.050, 0.070, 0.118), Color("#1f3f9a"), Color("#6f8fdb"), Color("#2a3f9e"), 0.025, Vector3(0, 0.064, 0.004), 0.060, 0.134, 0.095, Vector3(0.046, -0.028, -0.034), 0.052],
	"unknown": [0.066, Vector3(0.055, 0.065, 0.095), Color("#9bb5a8"), Color("#dde8e0"), Color("#6f8f86"), 0.024, Vector3(0, 0.060, 0.010), 0.060, 0.100, 0.08, Vector3(0.050, -0.020, -0.020), 0.050],
}
const INK := Color("#15121c")

## How brightly the trout's lights shine, 0 (dark) to 1 (full). The other fish ignore it.
var glow: float = 1.0:
	set = set_glow

var fish_id: String = ""
var _fish: Node3D
var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Vector3] = {}
var _lamp: StandardMaterial3D
var _modelled_flag: bool = false
var _time: float = 0.0


## A fish for `id`. An id that is not one of the ten gives a small grey-green fish. `model_path` is for tests.
static func make(id: String, model_path: String = "") -> PuckerFish:
	var fish := PuckerFish.new()
	fish.fish_id = id if IDS.has(id) else "unknown"
	fish.name = "Fish_" + fish.fish_id
	fish._fish = Node3D.new()
	fish._fish.name = "Fish"
	fish.add_child(fish._fish)
	if not (IDS.has(id) and fish._modelled(model_path if model_path != "" else MODEL_DIR % id, id)):
		fish._recover()
	fish._ready_parts()
	fish.advance(0.0)
	return fish


## The catch-card picture (256x160, see-through), or null for an unknown id or a missing file.
static func picture(id: String) -> Texture2D:
	if not IDS.has(id):
		return null
	var path: String = PICTURE_DIR % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func parts_for(id: String) -> Array[String]:
	var out: Array[String] = PARTS.duplicate()
	out.append_array(EXTRA_PARTS.get(id, []))
	return out


## The part called `part_id` ("tail", "fin_l" ...), or null.
func part(part_id: String) -> Node3D:
	return _parts.get(part_id)


## True when the fish is drawn from its model, false for the recovery body.
func is_modelled() -> bool:
	return _modelled_flag


func set_glow(value: float) -> void:
	glow = clampf(value, 0.0, 1.0)
	if _lamp != null:
		_lamp.emission_energy_multiplier = lerpf(LAMP_DIM, LAMP_FULL, glow)
		_lamp.albedo_color = Color.WHITE.darkened(0.5 * (1.0 - glow))


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if GameSettings.reduced_effects():  # It floats still.
		_time = 0.0
	else:
		_time = fposmod(_time + delta, CYCLE_S)
	var beat: float = TAU * _time / CYCLE_S  # one turn is one cycle; every motion below is a whole number of them
	_fish.position = Vector3(0.0, BOB_M * (0.5 - 0.5 * cos(beat * 2.0)), 0.0)
	_fish.rotation = Vector3(0.03 * sin(beat * 2.0), 0.0, 0.035 * sin(beat * 3.0))
	var wag: float = 0.34
	var flap: float = 0.28
	match fish_id:
		"pickle_eel", "parasol_char":
			wag = 0.46
		"grumble_tetra":
			_fish.position.x = 0.0015 * sin(beat * 37.0)  # a shiver
			flap = 0.45
		"waterwing_sunfish":
			flap = 0.42
	_parts["tail"].rotation.y = wag * sin(beat * 5.0)
	_parts["dorsal"].rotation.z = 0.07 * sin(beat * 3.0)
	_parts["fin_l"].rotation = Vector3(0, flap * sin(beat * 7.0), -0.4 * flap * sin(beat * 7.0))
	_parts["fin_r"].rotation = Vector3(0, -flap * sin(beat * 7.0), 0.4 * flap * sin(beat * 7.0))
	match fish_id:
		"towel_stripe_darter":  # it props itself up and pads along on its fins
			_parts["fin_l"].rotation = Vector3(0.5 * sin(beat * 6.0), 0, 0)
			_parts["fin_r"].rotation = Vector3(-0.5 * sin(beat * 6.0), 0, 0)
			_fish.rotation.z = 0.04 * sin(beat * 6.0)
		"parasol_char":  # the parasol opens and shuts, slowly
			var open: float = smoothstep(0.0, 1.0, 0.5 + 0.5 * cos(beat))
			_parts["dorsal"].scale = Vector3(lerpf(0.3, 1.0, open), lerpf(0.92, 1.0, open), lerpf(0.3, 1.0, open))
		"rustwhisker_mudminnow":
			_parts["scarf"].rotation = Vector3(0.12 * sin(beat * 6.0), 0.30 * sin(beat * 4.0 + 1.0), 0.0)
			_parts["whisker_l"].rotation.z = 0.20 * sin(beat * 4.0)
			_parts["whisker_r"].rotation.z = 0.20 * sin(beat * 4.0 + PI)
		"dribble_goby":
			_drip("drip_a", 0.0, beat)
			_drip("drip_b", 0.5, beat)


## One drip: it swells on the belly, lets go, falls and is gone, then the next one swells.
func _drip(key: String, offset: float, beat: float) -> void:
	var drip: Node3D = _parts[key]
	var age: float = fposmod(beat / TAU * DRIP_EVERY_BEATS + offset, 1.0)
	if GameSettings.reduced_effects():
		age = 0.35 + offset * 0.3  # held still, hanging
	var home: Vector3 = _rest[key]
	var fall: float = maxf(age - 0.45, 0.0) / 0.55
	drip.visible = age < 0.97
	drip.scale = Vector3.ONE * (0.25 + 0.75 * smoothstep(0.0, 0.4, age))
	drip.position = home + Vector3(0, -0.14 * fall * fall, 0)


func _ready_parts() -> void:
	for id: String in parts_for(fish_id):
		assert(_parts.has(id), "fish part missing: " + id)
	for key: String in _parts:
		_rest[key] = _parts[key].position
	var lamps: Node3D = _parts.get("body__Lights")
	if lamps != null:
		_lamp_from(lamps)
		set_glow(glow)


## Gives the lamps a finish of their own, so that glow on one trout does not light the others.
func _lamp_from(lamps: Node3D) -> void:
	var piece := lamps as MeshInstance3D
	if piece.material_override != null:
		_lamp = (piece.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		piece.material_override = _lamp
	elif piece.mesh != null and piece.mesh.get_surface_count() > 0:
		_lamp = (piece.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
		piece.set_surface_override_material(0, _lamp)
	if _lamp != null and not _lamp.emission_enabled:  # the recovery body's lamps
		_lamp.emission_enabled = true
		_lamp.emission = Color("#8df3ff")


## Reads the model: one flat MeshInstance3D a part, each where the model has its joint.
func _modelled(path: String, id: String) -> bool:
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null:
		return false
	var model: Node = scene.instantiate()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		for surface: int in piece.mesh.get_surface_count():
			var finish := piece.mesh.surface_get_material(surface) as StandardMaterial3D
			if finish != null:
				if (piece.mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR:
					finish.vertex_color_use_as_albedo = true
					finish.vertex_color_is_srgb = true
				if finish.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
					OperatorArt.edged(finish)
		var piece_copy := MeshInstance3D.new()
		piece_copy.name = String(piece.name).get_slice("__", 1) if "__" in piece.name else String(piece.name).to_pascal_case()
		piece_copy.mesh = piece.mesh
		piece_copy.position = piece.position
		_fish.add_child(piece_copy)
		_parts[String(piece.name)] = piece_copy
	model.free()
	if _parts.has_all(parts_for(id)):
		_modelled_flag = true
		return true
	for piece: Node3D in _parts.values():
		piece.free()
	_parts.clear()
	return false


## Stands in for a model that cannot be read: the same fish in a few rounded pieces on the same joints.
func _recover() -> void:
	var shape: Array = RECOVERY[fish_id]
	var mid := Vector3(0, shape[0], 0)
	var r: Vector3 = shape[1]
	var fin: Color = shape[4]
	var eye: float = shape[5]
	var body := StoryClay.new()
	_blob(body, Vector3.ZERO, r * 2.0, shape[2], Vector3.ZERO, 12)
	_blob(body, Vector3(0, -0.30 * r.y, 0), Vector3(r.x * 1.7, r.y * 1.2, r.z * 1.8), shape[3], Vector3.ZERO, 10)
	_blob(body, Vector3(0, -r.y * 0.38, -r.z * 0.88), Vector3(r.x * 0.5, r.y * 0.14, 0.020), fin if fish_id == "pucker_dace" else INK)
	for side: float in NpcFigure.SIDES:
		var at := Vector3(side * r.x * 0.74, r.y * 0.30, -r.z * 0.70)
		if fish_id == "dribble_goby":  # frog eyes, up on the top
			at = Vector3(side * r.x * 0.62, r.y * 0.90, -r.z * 0.34)
		_blob(body, at, Vector3.ONE * eye * 2.0, INK, Vector3.ZERO, 10)
		_blob(body, at + Vector3(-side * 0.30, 0.35, -0.75) * eye, Vector3.ONE * eye * 0.8, Color.WHITE)
	match fish_id:
		"bathing_cap_bream":
			_blob(body, Vector3(0, r.y * 0.62, -r.z * 0.05), Vector3(r.x * 1.90, r.y * 0.92, r.z * 1.80), Color("#f6f4ee"), Vector3.ZERO, 12)
		"rustwhisker_mudminnow":  # its scarf, round the neck
			body.hoop(Vector3(0, 0, -0.2), Vector2(1.18, 1.42), 0.09, Color("#d0602e"), Vector3.ZERO, 12)
		"towel_stripe_darter":
			for i: int in 3:
				var z: float = -0.034 + 0.040 * i
				var wide: float = 2.08 * sqrt(1.0 - pow(z / r.z, 2.0))
				_blob(body, Vector3(0, 0, z), Vector3(r.x * wide, r.y * wide, 0.018), Color("#2fb6b0") if i == 1 else Color("#fff0d2"), Vector3.ZERO, 12)
	_rebuilt("body", body, mid)
	var dorsal := StoryClay.new()
	var high: float = shape[7]
	if fish_id == "parasol_char":
		dorsal.tube([Vector3.ZERO, Vector3(0, 0.64, 0)], [0.04, 0.04], Color("#c7a56a"), 6)
		_blob(dorsal, Vector3(0, 0.060, 0), Vector3(0.150, 0.050, 0.150), Color("#e24840"), Vector3.ZERO, 12)
		_blob(dorsal, Vector3(0, 0.078, 0), Vector3(0.080, 0.022, 0.080), Color("#fff3dc"), Vector3.ZERO, 10)
	else:
		for i: int in 2:
			_blob(dorsal, Vector3(0, high * (0.5 - 0.1 * i), high * (0.6 * i - 0.2)), Vector3(0.014, high * (1.0 - 0.2 * i), high * 0.6), fin, Vector3(0.3 * i, 0, 0))
	_rebuilt("dorsal", dorsal, mid + shape[6])
	var tail := StoryClay.new()
	var long: float = shape[9]
	for side: float in NpcFigure.SIDES:
		if fish_id != "pickle_eel":
			_blob(tail, Vector3(0, side * long * 0.28, long * 0.46), Vector3(0.014, long * 0.56, long * 0.92), fin, Vector3(-side * 0.6, 0, 0))
	if fish_id == "pickle_eel":  # a curl, like the stalk on a pickle
		tail.tube([Vector3.ZERO, Vector3(0, 0.12, 0.30), Vector3(0, 0.34, 0.48), Vector3(0, 0.58, 0.40), Vector3(0, 0.60, 0.16)], [0.28, 0.2, 0.15, 0.1, 0.07], shape[2], 8)
	_rebuilt("tail", tail, mid + Vector3(0, 0.004 if fish_id == "pickle_eel" else 0.0, shape[8]))
	for side: float in NpcFigure.SIDES:
		var flap := StoryClay.new()
		var reach: float = shape[11]
		match fish_id:
			"waterwing_sunfish":  # the arm floats stand in for its fins
				flap.hoop(Vector3(side * 0.16, 0, 0), Vector2(0.62, 0.62), 0.15, Color("#ff7a1c"), Vector3(0, PI / 2, 0), 12)
			"towel_stripe_darter":  # propped straight down
				_blob(flap, Vector3(side * 0.2, -0.45, 0.1) * reach, Vector3(reach * 0.5, reach, 0.014), fin, Vector3(0, side * 0.5, 0))
			_:
				_blob(flap, Vector3(side * 0.40, -0.10, 0.30) * reach, Vector3(reach * 0.95, reach * 0.62, 0.016), fin, Vector3(0, -side * 0.65, -side * 0.35))
		_rebuilt("fin_l" if side < 0.0 else "fin_r", flap, mid + Vector3(side, 1, 1) * (shape[10] as Vector3))
	_recover_extras(mid, r)


## The scarf and whiskers, the drips, and the lights, for the three fish that have them.
func _recover_extras(mid: Vector3, r: Vector3) -> void:
	match fish_id:
		"rustwhisker_mudminnow":
			var scarf := StoryClay.new()
			scarf.tube([Vector3.ZERO, Vector3(0.06, -0.20, 0.40), Vector3(0.10, -0.40, 1.0)], [0.14, 0.15, 0.17], Color("#ba4a20"), 8)
			_rebuilt("scarf", scarf, mid + Vector3(0.040, 0.020, -0.050))
			for side: float in NpcFigure.SIDES:
				var whisker := StoryClay.new()
				whisker.tube([Vector3.ZERO, Vector3(side * 0.56, -0.20, -0.04), Vector3(side * 0.70, -0.46, 0.20)], [0.06, 0.04, 0.03], Color("#ee8a2e"), 6)
				_rebuilt("whisker_l" if side < 0.0 else "whisker_r", whisker, mid + Vector3(side * 0.036, -0.022, -0.098))
		"dribble_goby":
			for key: String in ["drip_a", "drip_b"]:
				var drop := StoryClay.new()
				_blob(drop, Vector3.ZERO, Vector3(0.026, 0.036, 0.026), Color("#a9e6f7"))
				_rebuilt(key, drop, mid + (Vector3(-0.014, -0.070, -0.040) if key == "drip_a" else Vector3(0.016, -0.071, 0.030)))
				(_parts[key] as MeshInstance3D).material_override = StoryClay.glass()
		"blue_hour_trout":
			var lamps := StoryClay.new()
			lamps.shine = true
			for i: int in 10:
				_blob(lamps, Vector3((i % 2 * 2 - 1) * r.x * 0.95, -0.004, -0.056 + 0.028 * (i / 2)), Vector3.ONE * 0.018, Color("#8df3ff"), Vector3.ZERO, 6)
			_rebuilt("body__Lights", lamps, mid)


## A rounded blob placed and sized in metres.
static func _blob(clay: StoryClay, at: Vector3, size: Vector3, tint: Color, turn := Vector3.ZERO, sides: int = 8) -> void:
	clay.ball(at / StoryClay.UNIT_M, size / StoryClay.UNIT_M, tint, turn, sides)


func _rebuilt(key: String, clay: StoryClay, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.name = "Lights" if key == "body__Lights" else key.to_pascal_case()
	node.mesh = clay.mesh()
	node.position = at
	_fish.add_child(node)
	_parts[key] = node

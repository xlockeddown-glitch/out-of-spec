class_name PairingTank
extends Node3D
## The pairing tank in the dome, drawn from GameState.pairing_state alone: the mother, the male on
## loan while they court, her egg sac, and a tray of slings waiting for Kestrel. Built from models the dome
## already has and plain shapes. Its light goes by the calibration dates, never by the true climate.
## Sizes and places are [PLACEHOLDER].

signal clicked

const HINT: String = "Pairing tank"
const VERB: String = "Raise a clutch"
const TANK_MODEL: String = "res://assets/voxels/terrarium.glb"
const RIG: Script = preload("res://scripts/world/tarantula_rig.gd")
## The dome's own models for each species' tank; the rare ones have RareSpiderLook, the rest the rig.
const MODELS: Dictionary = {
	"curlyhair": "res://assets/voxels/curlyhair.glb",
	"tin_can_drifter": "res://assets/voxels/curlyhair.glb",
	"crystal_weaver": "res://assets/voxels/curlyhair.glb",
	"terracotta_knee": "res://assets/voxels/mexican_redknee.glb",
	"frostline_ember_knee": "res://assets/voxels/mexican_redknee.glb",
	"orbital_silk_spinner": "res://assets/voxels/brazilian_black.glb",
}
const STAND_SIZE := Vector3(1.7, 0.75, 0.8)
const TANK_SCALE: float = 0.075
## How far the dome's own tank model is stretched, so that she has room for three leg spans the way
## she lives (TankRoom): longer for one on or in the ground, taller for one that lives in trees.
const LONG := Vector3(1.2, 1.0, 1.0)
const TALL := Vector3(1.0, 1.35, 1.0)
## Where the Standard-Bearer's plinth stands, beside the stand.
const BEARER_AT := Vector3(1.3, 0.0, 0.1)
const BEARER_BAND := Color(0.96, 0.93, 0.82)
const BEARER_SCALE: float = 0.8
## The heights tried for the band, as parts of the model's height: the first where a front
## leg stands clear of the body gets it.
const BAND_AT: Array[float] = [0.3, 0.22, 0.15, 0.09]
## How thick the band is, as a part of the model's height, and its least and most in meters.
const BAND_THICK: float = 0.1
const BAND_THIN := Vector2(0.008, 0.028)
## How far out from the middle a front leg is, as a part of the widest reach.
const BAND_OUT: float = 0.2
## A front leg is ahead of this part of the way to the model's front.
const BAND_FRONT: float = 0.25
## A piece wider than this part of the model is the body, not a leg.
const BAND_MOST: float = 0.4
## How far the band stands out around the leg, in meters.
const BAND_PROUD: float = 0.004
## The most slings the tray shows.
const TRAY: int = 6
## A grown male is the slighter of the two.
const MALE_SCALE: float = 0.8
## Seconds between looks at the clock.
const LOOK_S: float = 0.5

var click: Clickable
var _tank := ModelSlot.new()
var _cork: Node3D
var _pair := Node3D.new()
var _sac := MeshInstance3D.new()
var _tray := Node3D.new()
var _led_mat := StandardMaterial3D.new()
var _shown: Array = []
var _until_look: float = 0.0
## The Standard-Bearer's own small tank beside the stand, once one is named (SpiderLine).
var _bearer := Node3D.new()
var _bearer_shown: int = 0


func _ready() -> void:
	var stand := CSGBox3D.new()
	stand.name = "Stand"
	stand.size = STAND_SIZE
	stand.position.y = STAND_SIZE.y / 2.0
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.16, 0.09)
	stand.material = wood
	add_child(stand)
	DomePropArt.hang(stand, "pairing_cabinet", [stand], 0.0, Vector3.DOWN * STAND_SIZE.y / 2.0)
	_tank.name = "TankModel"
	_tank.model_path = TANK_MODEL
	_tank.model_scale = TANK_SCALE
	_tank.emit_energy_overrides = { "emit_heat_lamp": 0.5 }
	_tank.position = Vector3(-0.2, STAND_SIZE.y, 0.0)
	_tank.scale = LONG
	add_child(_tank)
	_pair.name = "Pair"
	add_child(_pair)
	_sac.name = "EggSac"
	var ball := SphereMesh.new()
	ball.radius = 0.075
	ball.height = 0.13
	_sac.mesh = ball
	var silk := StandardMaterial3D.new()
	silk.albedo_color = Color(0.95, 0.93, 0.86)
	silk.roughness = 0.95
	_sac.material_override = silk
	add_child(_sac)
	_tray.name = "SlingTray"
	_tray.position = Vector3(0.68, STAND_SIZE.y, 0.12)
	add_child(_tray)
	var led := MeshInstance3D.new()
	led.name = "StatusLED"
	var bulb := SphereMesh.new()
	bulb.radius = 0.035
	bulb.height = 0.07
	led.mesh = bulb
	_led_mat.emission_enabled = true
	_led_mat.emission_energy_multiplier = ModelSlot.EMIT_ENERGY
	led.material_override = _led_mat
	led.position = Vector3(0.48, STAND_SIZE.y + 0.05, 0.36)
	add_child(led)
	var lamp := OmniLight3D.new()
	lamp.name = "HeatLamp"
	lamp.light_color = Terrarium.LAMP_WARM
	lamp.light_energy = 0.4
	lamp.omni_range = 1.4
	lamp.position = _tank.position + Vector3(0.0, 0.62, 0.14)
	add_child(lamp)
	# Over the sling tray: the stand's front is behind the bench from the dome's camera.
	var title: Label3D = LabFloor.station_sign("PAIRING TANK", Vector3(1.25, STAND_SIZE.y + 0.2, -0.3), Color(1.0, 0.86, 0.62))
	title.name = "Title"
	add_child(title)
	click = Clickable.new()
	click.name = "PairingTankClick"
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = HINT
	click.verb = VERB
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(STAND_SIZE.x, 1.5, STAND_SIZE.z)
	shape.shape = box
	shape.position.y = 0.75
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	_bearer.name = "StandardBearer"
	_bearer.position = BEARER_AT
	add_child(_bearer)
	GameState.line_changed.connect(_show_bearer)
	_show_bearer()
	GameState.pairing_changed.connect(refresh)
	GameState.calibration_recorded.connect(refresh.unbind(1))
	refresh()


## The days left and the due dates move with the clock, on a guest's screen too.
func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = LOOK_S
		_show_time()


func _show_time() -> void:
	var progress: String = Pairing.progress_text(GameState)
	click.hint = HINT if progress == "" else "%s: %s" % [HINT, progress]
	var in_date: bool = Pairing.judged(GameState).all(func(quantity: String) -> bool: return Pairing.instrument_problem(GameState, quantity) == "")
	var color: Color = DriftingSensor.COLOR_IN_BAND if in_date else DriftingSensor.COLOR_GUARDBAND
	_led_mat.albedo_color = color
	_led_mat.emission = color


func refresh() -> void:
	var state: Dictionary = GameState.pairing_state
	_sac.visible = state["stage"] == Pairing.SAC
	_show_time()
	var babies: Array[String] = []
	for key: Variant in state["slings"]:
		var line_of: PackedStringArray = str(key).split("+")
		for i: int in int(state["slings"][key]):
			if babies.size() < TRAY:
				babies.append(line_of[i % line_of.size()])
	var courting: bool = state["stage"] == Pairing.COURTING
	var now: Array = [state["parents"].duplicate(), courting, babies]
	if now == _shown:
		return
	_shown = now
	for old: Node in _pair.get_children() + _tray.get_children():
		old.get_parent().remove_child(old)
		old.queue_free()
	var mother: String = "" if (state["parents"] as Array).is_empty() else str(state["parents"][0])
	var climbs: bool = TankRoom.habit_of(mother) == TankRoom.Habit.TREE
	_furnish(climbs)
	if mother != "":
		for i: int in 2 if courting else 1:
			var one: Node3D = spider(mother, PlushLooks.Form.MALE if i == 1 else PlushLooks.Form.ADULT)
			_pair.add_child(one)
			TankRoom.settle(one, _tank, mother)
			if i == 1:
				one.scale *= MALE_SCALE
			var feet: float = _low(one)
			if climbs and i == 0:
				# Flat on the cork, head up, as in her own tank.
				one.rotation.x = PI / 2.0
				one.position = TankRoom.home(_tank, mother) - _pair.position + Vector3(0.0, 0.0, -feet)
				continue
			# Clear of the rocks on the left. Side by side and turned toward each other while they
			# court (he waits at the foot of a climber's cork); then she has it to herself.
			one.rotation.y = PI + ((-0.5 if i == 0 else 0.5) if courting else -0.3)
			one.position = Vector3((-0.06 if i == 0 else 0.32) if courting else 0.06, -feet, 0.0)
	for i: int in babies.size():
		var baby: Node3D = spider(babies[i], PlushLooks.Form.YOUNG)
		@warning_ignore("integer_division")
		baby.position = Vector3(-0.09 + 0.18 * (i % 2), 0.01, -0.2 + 0.19 * (i / 2))
		baby.rotation.y = PI + 0.7 * (i - 2)
		baby.scale *= 0.22 if MODELS.has(babies[i]) and not baby is PlushSpider else 0.33
		_tray.add_child(baby)


## The named spider of the players' own line in a glass case on a plinth, a pale band on each
## front leg, and its name plate. All plain shapes and the species' own model.
func _show_bearer() -> void:
	var state: Dictionary = GameState.line_state
	var id: int = state["bearer"]
	if id == _bearer_shown:
		return
	_bearer_shown = id
	for old: Node in _bearer.get_children():
		_bearer.remove_child(old)
		old.queue_free()
	if id <= 0:
		return
	var top: float = STAND_SIZE.y
	var plinth := CSGBox3D.new()
	plinth.name = "Plinth"
	plinth.size = Vector3(0.5, top, 0.5)
	plinth.position.y = top / 2.0
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.2, 0.11)
	plinth.material = wood
	_bearer.add_child(plinth)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Moss"
	var pad := BoxMesh.new()
	pad.size = Vector3(0.42, 0.03, 0.42)
	floor_mesh.mesh = pad
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.33, 0.42, 0.2)
	moss.roughness = 1.0
	floor_mesh.material_override = moss
	floor_mesh.position.y = top + 0.015
	_bearer.add_child(floor_mesh)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	var pane := BoxMesh.new()
	pane.size = Vector3(0.44, 0.3, 0.44)
	glass.mesh = pane
	var clear := StandardMaterial3D.new()
	clear.albedo_color = Color(0.8, 0.95, 1.0, 0.14)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.material_override = clear
	glass.position.y = top + 0.15
	_bearer.add_child(glass)
	var holder := Node3D.new()
	holder.name = "Spider"
	holder.position.y = top + 0.03
	holder.rotation.y = PI - 0.35
	_bearer.add_child(holder)
	var one: Node3D = spider(str(state["species"]))
	holder.add_child(one)
	one.scale *= BEARER_SCALE
	one.position.y = -_low(one)
	# The pale band on each front leg: how a keeper tells this one from across the dome.
	var paint := StandardMaterial3D.new()
	paint.albedo_color = BEARER_BAND
	paint.emission_enabled = true
	paint.emission = BEARER_BAND
	paint.emission_energy_multiplier = 0.2
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: float in ([] if PlushSpider.band_legs(holder, paint) else [-1.0, 1.0]):
		var skin: ArrayMesh = _front_leg(holder, side)
		if skin == null:
			continue
		var band := MeshInstance3D.new()
		band.name = "LegBandLeft" if side < 0.0 else "LegBandRight"
		band.mesh = skin
		band.material_override = paint
		holder.add_child(band)
	for row: Array in [[SpiderLine.line("plate"), 40, 0.93], [SpiderLine.line("plate_under") % [SpiderLine.name_of(state, id), SP811.integer(int(SpiderLine.card(state, id)["g"]))], 28, 0.82]]:
		var plate := Label3D.new()
		plate.name = "Plate" if row[1] == 40 else "PlateUnder"
		plate.text = row[0]
		plate.pixel_size = 0.003
		plate.font_size = row[1]
		plate.outline_size = 10
		plate.modulate = BEARER_BAND
		plate.position = Vector3(0.0, top + float(row[2]), 0.0)
		_bearer.add_child(plate)


## A slim band around one front leg (side -1 or 1), in `holder`'s own space, or null. The
## model is cut by a thin level slab above the foot, and the band is that leg's own faces
## inside the slab, a hair proud of them: so it wraps the leg whatever its shape or slant,
## and never stands beside it. The models face -z.
static func _front_leg(holder: Node3D, side: float) -> ArrayMesh:
	var points: PackedVector3Array = []
	var back: Transform3D = holder.global_transform.affine_inverse()
	for part: Node in holder.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh.mesh != null:
			var into: Transform3D = back * mesh.global_transform
			for corner: Vector3 in mesh.mesh.get_faces():
				points.append(into * corner)
	var front: float = 0.0
	var wide: float = 0.0
	var tall: float = 0.0
	for at: Vector3 in points:
		tall = maxf(tall, at.y)
		front = minf(front, at.z)
		wide = maxf(wide, at.x * side)
	var thick: float = clampf(tall * BAND_THICK, BAND_THIN.x, BAND_THIN.y)
	for part: float in BAND_AT:
		var best := AABB()
		var low: float = tall * part - thick / 2.0
		for piece: AABB in _cut(points, low, low + thick):
			var middle: Vector3 = piece.get_center()
			# A front leg: out from the middle where the palps are, in the front half, and
			# a leg's width, not the body.
			if middle.x * side <= wide * BAND_OUT or middle.z > front * BAND_FRONT \
					or maxf(piece.size.x, piece.size.z) > maxf(wide, -front) * BAND_MOST:
				continue
			if best.size == Vector3.ZERO or middle.z < best.get_center().z:
				best = piece
		if best.size != Vector3.ZERO:
			return _skin(points, best.grow(0.0005))
	return null


## The faces of a model inside `box`, cut to it at top and bottom and lifted BAND_PROUD off
## the surface, both ways since the hidden side costs nothing. `points` as for `_cut`.
static func _skin(points: PackedVector3Array, box: AABB) -> ArrayMesh:
	var out: PackedVector3Array = []
	for i: int in range(0, points.size() - 2, 3):
		var shape: Array[Vector3] = [points[i], points[i + 1], points[i + 2]]
		var lift: Vector3 = (shape[1] - shape[0]).cross(shape[2] - shape[0])
		if lift.length_squared() < 1e-12:
			continue
		lift = lift.normalized() * BAND_PROUD
		for level: Array in [[box.position.y, 1.0], [box.end.y, -1.0]]:
			var kept: Array[Vector3] = []
			for k: int in shape.size():
				var a: Vector3 = shape[k]
				var b: Vector3 = shape[(k + 1) % shape.size()]
				var a_in: bool = (a.y - float(level[0])) * float(level[1]) >= 0.0
				if a_in:
					kept.append(a)
				if a_in != ((b.y - float(level[0])) * float(level[1]) >= 0.0):
					kept.append(a.lerp(b, (float(level[0]) - a.y) / (b.y - a.y)))
			shape = kept
		var inside: bool = shape.size() >= 3
		for at: Vector3 in shape:
			inside = inside and at.x >= box.position.x and at.x <= box.end.x and at.z >= box.position.z and at.z <= box.end.z
		if not inside:
			continue
		for way: float in [1.0, -1.0]:
			for k: int in range(1, shape.size() - 1):
				for at: Vector3 in [shape[0], shape[k], shape[k + 1]]:
					out.append(at + lift * way)
	if out.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The separate pieces of a model between two heights: the box of each. `points` are the
## corners of its triangles, three by three.
static func _cut(points: PackedVector3Array, low: float, high: float) -> Array[AABB]:
	var group_of: Dictionary = {}
	var parent: Array[int] = []
	var boxes: Array[AABB] = []
	for i: int in range(0, points.size() - 2, 3):
		var found: Array[Vector3] = []
		for k: int in 3:
			var a: Vector3 = points[i + k]
			var b: Vector3 = points[i + (k + 1) % 3]
			if a.y >= low and a.y <= high:
				found.append(a)
			for level: float in [low, high]:
				if (a.y - level) * (b.y - level) < 0.0:
					found.append(a.lerp(b, (level - a.y) / (b.y - a.y)))
		var mine: int = -1
		for at: Vector3 in found:
			var key := Vector2i(roundi(at.x * 1000.0), roundi(at.z * 1000.0))
			var group: int
			if group_of.has(key):
				group = group_of[key]
				while parent[group] != group:
					group = parent[group]
			else:
				group = parent.size()
				parent.append(group)
				boxes.append(AABB(at, Vector3.ZERO))
				group_of[key] = group
			boxes[group] = boxes[group].expand(at)
			if mine == -1:
				mine = group
			elif mine != group:
				parent[group] = mine
				boxes[mine] = boxes[mine].merge(boxes[group])
	var out: Array[AABB] = []
	for group: int in parent.size():
		if parent[group] == group and boxes[group].size.x > 0.0 and boxes[group].size.z > 0.0:
			out.append(AABB(Vector3(boxes[group].position.x, low, boxes[group].position.z), Vector3(boxes[group].size.x, high - low, boxes[group].size.z)))
	return out


## A long tank for one that lives on the ground or in it, a tall one with cork for a climber.
func _furnish(tall: bool) -> void:
	_tank.scale = TALL if tall else LONG
	_pair.position = _tank.position + Vector3(0.0, TankRoom.floor_y(_tank), 0.04)
	_sac.position = _pair.position + Vector3(0.2, 0.05, 0.17)
	if _cork != null:
		_cork.free()
		_cork = null
	if tall:
		_cork = TankRoom.cork(_tank)
		add_child(_cork)
		# Up beside her: a climber doesn't keep her sac on the floor.
		_sac.position = _cork.position + Vector3(0.05, 0.19, 0.06)


## How far under its own spot a spider's feet are: some of the models have their middle there.
static func _low(look: Node3D) -> float:
	var low: float = INF
	for part: Node in look.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh.mesh != null:
			for corner: Vector3 in mesh.mesh.get_faces():
				low = minf(low, (mesh.global_transform * corner).y)
	return low - look.global_position.y if is_finite(low) else 0.0


## A species as its own tank shows it. The cute look's spiders differ by `form` too.
static func spider(species_id: String, form: PlushLooks.Form = PlushLooks.Form.ADULT) -> Node3D:
	if CuteLook.enabled():
		return PlushSpider.make(species_id, form)
	if RareSpiderLook.has_look(species_id):
		return RareSpiderLook.build(species_id)
	if not MODELS.has(species_id):
		var rig: Node3D = RIG.new()
		rig.scale = Vector3.ONE * 0.75
		return rig
	var slot := ModelSlot.new()
	slot.model_path = MODELS[species_id]
	slot.model_scale = 0.05
	return slot

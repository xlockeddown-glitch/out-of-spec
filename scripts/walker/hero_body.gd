class_name HeroBody
extends Node3D
## One of the three main characters as a WalkerModel wears it: the sculpted parts on the
## walker's own joints, legs with knees, hands that close, and hair, ears, scarf and tail that
## swing. The walker's poses stay the boss. This node runs after them and makes the legs,
## hands and loose parts follow, so every pose made for the old body works on these too.
## Each part's place comes from the model and each character's numbers from hero_bodies.json.

const TABLE: StringName = &"hero_bodies"
const SIDES: Array[String] = ["_l", "_r"]
const AHEAD := Vector3(0, 0, -1)
## The gray the suit's plain shade is sculpted in. The dye makes it the suit's own color.
const SHADE := Color("#d9d9d9")
const SUIT_SURFACE: String = "suit"
const BOOT_SURFACE: String = "boot"
## What a piece of clothing's leg says about which joint it hangs on.
const LEG_PIECES: Array[String] = ["", "_shin", "_foot"]
const RUN_MPS: float = 4.5
## A loose part that jumps this far in a frame was moved there, not swung.
const MOVED_M: float = 1.5
## Sitting: how much nearer the feet come than straight legs, so the knees bend up.
const SIT_REACH: float = 0.86
const SIT_ANKLE_M: float = 0.05
## How far a lifted foot stays under the hip, in thighs. Beside the hip, the knee would have no way to bend but out.
const FOOT_UNDER: float = 0.9
## Where a hand lies on the knee under it.
const LAP := Vector3(0.0, 0.075, 0.03)
## The steepest it stands on its toes, before the feet leave the ground.
const TIPTOE_RAD: float = 1.1
const LOOSE := { "hz": 2.5, "damp": 0.25, "most": 30.0, "inward": 6.0, "spin": 0.0, "wind": 0.3 }

static var _ids: Array[String] = []
static var _models: Dictionary[String, Dictionary] = {}

var id: String
var tune: Dictionary
## The material every part in the suit's color wears.
var suit: StandardMaterial3D
## The leather of the boots. A body with bare feet has its wraps in the suit's color instead.
var boots: StandardMaterial3D
## The arms and forearms as they hang, [side * 2 + part]: sleeves lie along them.
var sleeves: Array[Node3D] = []
var hips: Array[Vector3] = []
var thighs: Array[Node3D] = []
var shins: Array[Node3D] = []
var feet: Array[Node3D] = []
var wrists: Array[Node3D] = []
var torso: MeshInstance3D
## Moves the lower half of a lab coat with the thighs.
var coat_bones: HeroCoat
## How far out its arms hang when a pose says straight down.
var arm_out: float
## A pose from outside moved the hips, so the heels may have to follow them up.
var tiptoes: bool = false
## Wants the hands closed though nothing hangs in them, for a wheel or a handlebar.
var closed: Array[bool] = [false, false]
var loose: Array[Loose] = []
## The height over the seat of a flat floor for the feet. NAN is a plain chair, where they stick out.
var floor_y: float = NAN

var _awake_s: float = 0.0
var _model: WalkerModel
var _open_hands: Array[MeshInstance3D] = []
var _fists: Array[MeshInstance3D] = []
var _straps: MeshInstance3D
var _foot_from_leg: Array[Vector3] = []
var _long: Array[Vector2] = []
var _rest_ways: Array[Basis] = []
var _named: Dictionary[String, Node3D] = {}


## A part that swings on a spring. It follows the point `tip`, which trails behind the move.
class Loose:
	var node: Node3D
	var tip: Vector3
	var inward: Vector3
	var hz: float
	var damp: float
	var most: float
	var inward_sin: float
	var wind: float
	## How fast the air turns it round, standing still and at a full run.
	var spin: float
	var at := Vector3.INF
	var going: Vector3
	var was: Vector3


static func has(body: String) -> bool:
	return body != "" and DataManager.has_record(TABLE, StringName(body), "bodies")


## In the order of the data. Kept, because every walker asks for its character each frame.
static func ids() -> Array[String]:
	if not _ids.is_empty():
		return _ids
	var all: Array[String] = []
	for row: Dictionary in DataManager.get_records(TABLE, "bodies"):
		all.append(str(row.id))
	all.make_read_only()
	_ids = all
	return _ids


## What a character is called.
static func called(body: String) -> String:
	return str(DataManager.get_record(TABLE, StringName(body), "bodies").get("name", ""))


## Part name -> its mesh and its joint, for the body, the clothes cut for it, and what it swaps when it sits.
static func parts(body: String) -> Dictionary:
	if not _models.has(body):
		var found := {}
		for path: String in ["res://assets/voxels_cute/hero_%s.glb" % body, "res://assets/voxels_cute/hero_%s_wear.glb" % body,
				"res://assets/voxels_cute/hero_%s_sat.glb" % body]:
			if not ResourceLoader.exists(path):
				continue
			var model: Node = (load(path) as PackedScene).instantiate()
			for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				for surface: int in piece.mesh.get_surface_count():
					var material := OperatorArt.edged(piece.mesh.surface_get_material(surface) as StandardMaterial3D)
					material.vertex_color_use_as_albedo = true
					material.vertex_color_is_srgb = true
				found[String(piece.name)] = { "mesh": piece.mesh, "at": piece.position }
			model.free()
		_models[body] = found
	return _models[body]


func _init(model: WalkerModel, body: String) -> void:
	_model = model
	id = body
	name = "Hero"
	# After the walker and after everything that poses it from outside.
	process_priority = 50
	tune = DataManager.get_record(TABLE, StringName(body), "bodies")
	arm_out = deg_to_rad(number("arm_out"))
	suit = _gray(0.86)
	boots = _gray(0.55)
	paint_boots("")


func at(part: String) -> Vector3:
	return parts(id)[part].at


func has_part(part: String) -> bool:
	return parts(id).has(part)


## A new instance of a part, standing at its joint less `from`.
func made(part: String, from: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = part.replace("__", "_").to_pascal_case()
	piece.mesh = parts(id)[part].mesh
	piece.position = at(part) - from
	for surface: int in piece.mesh.get_surface_count():
		if piece.mesh.surface_get_material(surface).resource_name == SUIT_SURFACE:
			piece.set_surface_override_material(surface, suit)
		elif piece.mesh.surface_get_material(surface).resource_name == BOOT_SURFACE:
			piece.set_surface_override_material(surface, boots)
	return piece


func number(key: String) -> float:
	return float(tune[key])


func place(key: String) -> Vector3:
	var row: Array = tune[key]
	return Vector3(row[0], row[1], row[2])


## The suit in `color`. The sculpted shades stay lighter and darker than it.
func dye(color: Color) -> void:
	_tint(suit, color)


## The boots in `color` (html), or in their own one for "".
func paint_boots(color: String) -> void:
	var own: String = str(tune.boot)
	if own != "":
		_tint(boots, Color(own if color == "" else color))
		return
	for foot: Node3D in feet:
		var skin := foot.get_child(0) as MeshInstance3D
		for surface: int in skin.mesh.get_surface_count():
			if skin.mesh.surface_get_material(surface).resource_name == SUIT_SURFACE:
				skin.set_surface_override_material(surface, suit if color == "" else boots)
	if color != "":
		_tint(boots, Color(color))


static func _gray(rough: float) -> StandardMaterial3D:
	var cloth := OperatorArt.edged(StandardMaterial3D.new())
	cloth.roughness = rough
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	return cloth


## The sculpt is gray, so that its plain shade comes out as `color`.
static func _tint(cloth: StandardMaterial3D, color: Color) -> void:
	var deep: Color = color.srgb_to_linear() * (1.0 / SHADE.srgb_to_linear().r)
	cloth.albedo_color = Color(deep.r, deep.g, deep.b).linear_to_srgb()


## The joint of a part of leg `side`: `leg`, `shin` or `foot`.
func leg_part(part: String, side: int) -> Node3D:
	return { "leg": thighs, "shin": shins, "foot": feet }[part][side]


## Where the band of a suit finish goes on its joint: round the leg, across its bone.
func band_at(side: int) -> Transform3D:
	var row: Array = tune.band
	var way: Vector3 = at(("shin" if row[0] == "leg" else "foot") + SIDES[side]) - at(row[0] + SIDES[side])
	return Transform3D(Basis(Quaternion(Vector3.DOWN, way.normalized())), way.normalized() * -float(row[1]))


## Hangs the piece of clothing `part`, if one is cut for this body, and returns what it hung: a trouser
## leg is a thigh, a shin and maybe a foot.
func wear(part: String) -> Array[MeshInstance3D]:
	var hung: Array[MeshInstance3D] = []
	var side: int = SIDES.find(part.right(2))
	if side >= 0 and has_part(part.left(-2) + LEG_PIECES[1] + SIDES[side]):
		for i: int in LEG_PIECES.size():
			var piece: String = part.left(-2) + LEG_PIECES[i] + SIDES[side]
			if has_part(piece):
				hung.append(_hang([thighs, shins, feet][i][side], piece, at(piece)))
	elif has_part(part):
		if side >= 0:
			hung.append(_hang(sleeves[side * 2 + int("cuff" in part)], part, at(part)))
		elif at(part).is_equal_approx(at("head")):
			hung.append(_hang(_model._head, part, at(part)))
			# A brim's shadow makes the whole face dark, and the game looks down on it.
			hung[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif HeroCoat.moves(parts(id)[part].mesh):
			hung.append(_hang(_model._upper, part, -_model._upper_from_ground()))
			coat_bones.hold(hung[-1])
		else:
			hung.append(_hang(_model._hem, part, -_model._upper_from_ground()))
	return hung


func _hang(joint: Node3D, part: String, from: Vector3) -> MeshInstance3D:
	var piece := made(part, from)
	joint.add_child(piece)
	return piece


## Puts away the parts of the body that what it wears (`hat`, `coat`, `trousers`, `poncho`) would cut through.
func tuck(worn: Array[String]) -> void:
	for look: String in tune.under:
		for part: String in tune.under[look]:
			_named[part].visible = true
	for look: String in worn:
		for part: String in tune.under.get(look, []):
			_named[part].visible = false
	# A wide trouser leg swings out through the side of a long coat.
	var long: bool = _model._dressing.any(
		func(piece: MeshInstance3D) -> bool: return piece.mesh != null and HeroCoat.moves(piece.mesh))
	var slim: float = float(tune.coat_thigh) if long or _model._coat_color_id != "" else 1.0
	for joint: Node3D in thighs + shins:
		for cloth: Node in joint.get_children():
			if cloth is MeshInstance3D:
				(cloth as MeshInstance3D).scale = Vector3(slim, 1.0, slim)
	# A boot of the clothes goes over the whole foot, over a shin that is wider than it is (`boots`) and over the trim of the boot under it.
	for side: int in feet.size():
		var bare: bool = not _model._dressing.any(
			func(piece: MeshInstance3D) -> bool: return piece.get_parent() == feet[side])
		(feet[side].get_child(0) as MeshInstance3D).visible = bare
		_named["shin" + SIDES[side]].visible = bare or not tune.under.has("boots")
		if side < _model._boot_trims.size():
			_model._boot_trims[side].visible = bare


## The box of the foot of leg `side`, round its ankle.
func sole(side: int) -> AABB:
	return (feet[side].get_child(0) as MeshInstance3D).get_aabb()


func own_suit() -> Color:
	return Color(str(tune.suit))


## Moves the walker's joints to this body's places and hangs its parts on them. Returns what
## it hung outside itself, for the walker to take off again.
func put_on() -> Array[Node]:
	var hung: Array[Node] = []
	var ground: Vector3 = _model._upper_from_ground()
	for side: int in 2:
		var end: String = SIDES[side]
		var hip: Vector3 = at("leg" + end)
		var knee: Vector3 = at("shin" + end)
		var ankle: Vector3 = at("foot" + end)
		hips.append(hip)
		_long.append(Vector2((knee - hip).length(), (ankle - knee).length()))
		_rest_ways.append(frame(knee - hip, AHEAD).transposed())
		_rest_ways.append(frame(ankle - knee, AHEAD).transposed())
		thighs.append(_joint(self, "Thigh" + end, hip))
		shins.append(_joint(self, "Shin" + end, knee))
		feet.append(_joint(self, "Foot" + end, ankle))
		thighs[side].add_child(made("leg" + end, hip))
		_named["leg" + end] = thighs[side].get_child(0)
		shins[side].add_child(made("shin" + end, knee))
		_named["shin" + end] = shins[side].get_child(0)
		feet[side].add_child(made("foot" + end, ankle))
		# The walker turns a leg about its middle. The foot hangs on that, the knee follows.
		var leg: Node3D = _model._legs[side]
		leg.transform = Transform3D(Basis.IDENTITY, Vector3(hip.x, hip.y * 0.5, 0.0))
		_foot_from_leg.append(ankle - leg.position)
		var sole: MeshInstance3D = feet[side].get_child(0)
		_model._soles.append(Transform3D(Basis.IDENTITY, _foot_from_leg[side]) * sole.get_aabb())
		# The arms are sculpted a little way out. At rest the joints let them hang straight.
		var shoulder: Vector3 = at("arm" + end)
		var bend: Vector3 = at("fore" + end)
		var wrist: Vector3 = at("hand" + end)
		var upper := Basis(Quaternion((bend - shoulder).normalized(), Vector3.DOWN))
		var lower := Basis(Quaternion((wrist - bend).normalized(), Vector3.DOWN))
		_model._arms[side].position = shoulder + ground
		_model._elbows[side].position = Vector3.DOWN * (bend - shoulder).length()
		var arm := made("arm" + end, shoulder)
		arm.basis = upper
		var fore := made("fore" + end, bend)
		fore.basis = lower
		wrists.append(Node3D.new())
		wrists[side].name = "Wrist" + end
		wrists[side].position = Vector3.DOWN * (wrist - bend).length()
		_open_hands.append(made("hand" + end, wrist))
		_fists.append(made("grip" + end, wrist))
		for hand: MeshInstance3D in [_open_hands[side], _fists[side]]:
			hand.basis = lower
			wrists[side].add_child(hand)
		_model._arms[side].add_child(arm)
		_model._elbows[side].add_child(fore)
		_model._elbows[side].add_child(wrists[side])
		sleeves.append_array([arm, fore])
		hung.append_array([arm, fore, wrists[side]])
		var palm: Vector3 = place("palm")
		_model._hands[side].position = wrists[side].position + Vector3(palm.x * (1.0 if side == 0 else -1.0), palm.y, palm.z)
	var neck: Vector3 = at("head")
	_model._head.position = neck + ground
	torso = made("torso", -ground)
	_model._upper.add_child(torso)
	hung.append(torso)
	for look: String in ["head", "eyes", "eyes_shut"]:
		var piece := made(look, neck)
		_model._head.add_child(piece)
		hung.append(piece)
		if look != "head":
			_model._eyes.append(piece)
	coat_bones = HeroCoat.new(self)
	_model._upper.add_child(coat_bones)
	hung.append(coat_bones)
	_straps = made("straps", -ground)
	_model._upper.add_child(_straps)
	hung.append(_straps)
	var on := { "head": _model._head, "torso": _model._upper, "leg_l": thighs[0], "leg_r": thighs[1] }
	var from := { "head": neck, "torso": -ground, "leg_l": hips[0], "leg_r": hips[1] }
	# A tip hangs on its scarf, so the scarf comes first.
	for pass_two: bool in [false, true]:
		for part: String in parts(id):
			var names: PackedStringArray = part.split("__")
			if names.size() < 2 or on.has(names[1].trim_prefix("loose_")) or not on.has(names[0]):
				continue
			if pass_two == (names[0] in ["head", "torso", "leg_l", "leg_r"]):
				continue
			var piece: Node3D = made(part, from[names[0]])
			if names[1].begins_with("loose_"):
				piece = _swinging(piece as MeshInstance3D, names[1].substr(6), from[names[0]])
				on[names[1].substr(6)] = piece
				from[names[1].substr(6)] = at(part)
			on[names[0]].add_child(piece)
			_named[names[1].trim_prefix("loose_")] = piece
			hung.append(piece)
	_model._pack.position = place("pack") + ground
	_lay_tail(false)
	return hung


func _swinging(mesh: MeshInstance3D, part: String, from: Vector3) -> Node3D:
	var bit := Loose.new()
	bit.node = Node3D.new()
	bit.node.name = part
	bit.node.position = mesh.position
	var place_at: Vector3 = mesh.position + from
	mesh.position = Vector3.ZERO
	bit.node.add_child(mesh)
	var row: Dictionary = LOOSE.merged((tune.loose as Dictionary).get(part, {}), true)
	bit.hz = TAU * float(row.hz)
	bit.damp = float(row.damp)
	bit.most = deg_to_rad(float(row.most))
	bit.inward_sin = sin(deg_to_rad(float(row.inward)))
	bit.wind = float(row.wind)
	bit.spin = TAU * float(row.spin)
	var middle: Vector3 = mesh.mesh.get_aabb().get_center()
	bit.tip = middle * 2.0 if middle.length() > 0.02 else Vector3(0, -0.12, 0)
	var beside: Vector3 = (place_at + bit.tip - from) * Vector3(1, 0, 1)
	bit.inward = -beside.normalized() if beside.length() > 0.05 else Vector3.ZERO
	loose.append(bit)
	return bit.node


func _process(delta: float) -> void:
	if is_visible_in_tree():
		# Nothing else moves one that sits, so it blinks by itself.
		if _model.is_seated() and not GameSettings.reduced_effects():
			_awake_s += delta
			_model.pose_eyes(HeroMotion.blinks(_awake_s + get_instance_id() % 7))
		settle(delta)


## Makes the legs, the hands and the loose parts follow the walker's pose.
func settle(delta: float = 0.0) -> void:
	var upper: Basis = _model._upper.transform.basis
	for side: int in 2:
		_stand(side)
		coat_bones.follow(side, thighs[side].basis, upper, _model.is_seated() or _model._mounted)
		var held: bool = holds(side)
		_open_hands[side].visible = not held
		_fists[side].visible = held
		if held:
			wrists[side].rotation = Vector3.ZERO
	# Under a coat the straps of the pack don't show.
	_straps.visible = _model._pack.visible and not in_coat()
	if is_inside_tree():
		_swing(delta)


## Whether this hand has something in it.
func holds(side: int) -> bool:
	if closed[side]:
		return true
	for thing: Node3D in _model._hands[side].get_children():
		if thing.visible:
			return true
	return false


## Where the foot is, and the knee between it and the hip.
func _stand(side: int) -> void:
	var leg: Transform3D = _model._legs[side].transform
	var foot := Transform3D(leg.basis.orthonormalized(), leg * _foot_from_leg[side])
	var hip: Vector3 = _model._upper.transform * (hips[side] + _model._upper_from_ground())
	var pole := Vector3(hips[side].x * 1.2, 0.0, -1.0)
	if not _model.is_seated() and not _model._mounted and foot.origin.z > hip.z:
		foot.origin.y = minf(foot.origin.y, maxf(hip.y - _long[side].x * FOOT_UNDER, _touching(foot, side)))
	if _model.is_seated():
		pole = Vector3(hips[side].x * 1.6, 1.0, 0.0)
	else:
		pole = (foot.basis * Vector3(0, 0.35, -1.0) + pole).normalized()
	if tiptoes and not _model.is_seated():
		foot = _on_its_toes(foot, hip, side)
	var found: Array[Vector3] = bend_to(hip, foot.origin, _long[side].x, _long[side].y, pole)
	thighs[side].transform = Transform3D(frame(found[0] - hip, found[1]) * _rest_ways[side * 2], hip)
	shins[side].transform = Transform3D(frame(found[2] - found[0], found[1]) * _rest_ways[side * 2 + 1], found[0])
	feet[side].transform = Transform3D(foot.basis, found[2])


## The height of a foot that only just touches the ground, tipped as it is.
func _touching(foot: Transform3D, side: int) -> float:
	return -((Transform3D(foot.basis, Vector3.ZERO)) * sole(side)).position.y


## A hip higher than the leg is long lifts the heel. The toe stays where the pose put it.
func _on_its_toes(foot: Transform3D, hip: Vector3, side: int) -> Transform3D:
	var long: float = (_long[side].x + _long[side].y) * 0.998
	var box: AABB = sole(side)
	var toe := Vector3(0.0, box.position.y, box.position.z * 0.8)
	var stands_on: Vector3 = foot * toe
	for step: int in 8:
		if foot.origin.distance_to(hip) <= long:
			break
		foot.basis *= Basis(Vector3.RIGHT, -TIPTOE_RAD / 8.0)
		foot.origin = stands_on - foot.basis * toe
	return foot


func _swing(delta: float) -> void:
	var still: bool = GameSettings.reduced_effects() or delta <= 0.0
	var pace: Vector3 = Vector3.ZERO
	if not still:
		pace = _model.global_transform.basis.orthonormalized() * (AHEAD * _model.speed_mps) / RUN_MPS
	for bit: Loose in loose:
		if still:
			bit.node.quaternion = Quaternion.IDENTITY
			bit.at = Vector3.INF
			continue
		if bit.spin > 0.0:
			(bit.node.get_child(0) as Node3D).rotation.y += bit.spin * (0.15 + absf(_model.speed_mps) / RUN_MPS) * delta
		var here: Transform3D = (bit.node.get_parent() as Node3D).global_transform * Transform3D(Basis.IDENTITY, bit.node.position)
		var rest: Vector3 = here * bit.tip
		if not bit.at.is_finite() or rest.distance_squared_to(bit.was) > MOVED_M * MOVED_M:
			bit.at = rest
			bit.was = rest
			bit.going = Vector3.ZERO
			continue
		# A long frame is walked in short steps, so the spring cannot overshoot.
		var long: float = bit.tip.length()
		var rest_going: Vector3 = (rest - bit.was) / delta
		var k: float = bit.hz * bit.hz * delta
		var calm: float = 2.0 * bit.damp * bit.hz * delta
		bit.going = (bit.going + k * (rest - pace * (bit.wind * long) - bit.at) + calm * rest_going) / (1.0 + calm + k * delta)
		bit.at += bit.going * delta
		bit.was = rest
		var off: Vector3 = here.basis.inverse() * (bit.at - rest)
		var toward: float = off.dot(bit.inward)
		if toward > bit.inward_sin * long:
			off -= bit.inward * (toward - bit.inward_sin * long)
		var turned := Quaternion(bit.tip.normalized(), (bit.tip + off).normalized())
		var angle: float = turned.get_angle()
		if angle > bit.most:
			turned = Quaternion(turned.get_axis(), bit.most * (1.0 + 0.15 * tanh(angle - bit.most)))
			bit.at = here * (turned * bit.tip)
		bit.node.quaternion = turned


## Ears that go up for a moment, for those that have some.
func prick_ears(mps: float) -> void:
	for bit: Loose in loose:
		if bit.node.name.begins_with("Ear") and bit.at.is_finite():
			bit.going += _model.global_transform.basis * Vector3(0.0, mps, -mps * 0.5)


## Settles on a seat, or gets up from it. Both feet go out in front with the knees bent up a little:
## flat on a floor, or up in the air on a chair.
func sit(on: bool) -> void:
	_lay_tail(on)
	if not on:
		closed = [false, false]
		floor_y = NAN
		tiptoes = false
		for side: int in 2:
			_put_foot(side, at("foot" + SIDES[side]), 0.0)
		return
	var up: float = number("sit_up")
	_model._upper.position.y += up
	for side: int in 2:
		var ankle := Vector3(hips[side].x, up + SIT_ANKLE_M, -(_long[side].x + _long[side].y) * SIT_REACH)
		_put_foot(side, ankle, deg_to_rad(number("sit_toes")))


func _put_foot(side: int, ankle: Vector3, toes: float) -> void:
	var tipped := Basis(Vector3.RIGHT, toes)
	_model._legs[side].transform = Transform3D(tipped, ankle - tipped * _foot_from_leg[side])


## Puts the feet of a seated one flat on a floor `low` over the seat, or as near it as they come.
func rest_feet(low: float) -> void:
	floor_y = low
	var up: float = number("sit_up")
	for side: int in 2:
		var long: float = (_long[side].x + _long[side].y) * SIT_REACH
		var down: float = minf(up - low + sole(side).position.y, long)
		var ankle := Vector3(at("foot" + SIDES[side]).x, up - down, -sqrt(long * long - down * down))
		_put_foot(side, ankle, 0.0)


## Where a hand lies in the lap of a seated one. The skirt of a coat lies between them.
func lap(side: int) -> Vector3:
	_stand(side)
	return shins[side].position + LAP + (place("coat_lap") if in_coat() else Vector3.ZERO)


## Whether it wears a lab coat where it can be seen.
func in_coat() -> bool:
	if _model._coat_root != null and _model._coat_root.visible:
		return true
	for piece: MeshInstance3D in _model._dressing:
		if piece.skin != null and piece.visible:
			return true
	return false


## A tail has no room behind it on a seat, so it lies round the hip.
func _lay_tail(sat: bool) -> void:
	if _named.has("TailSat"):
		_named["TailSat"].visible = sat
		_named["Tail"].visible = not sat


## Shorter legs carry a smaller can, so it never drags. Its handle stays in the palm.
func fit_can(can: Node3D) -> void:
	var size: float = number("can")
	can.scale = Vector3.ONE * size
	can.position = Vector3(0.0, can.position.y * size, 0.03)


## The axes of a limb that runs along `way`, with its front side toward `front`.
static func frame(way: Vector3, front: Vector3) -> Basis:
	var y: Vector3 = -way.normalized()
	var z: Vector3 = -(front - y * front.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


## Two links of `a` and `b` from `from` toward `to`, bent toward `pole`: the joint between
## them, the way it sticks out, and the end.
static func bend_to(from: Vector3, to: Vector3, a: float, b: float, pole: Vector3) -> Array[Vector3]:
	var way: Vector3 = to - from
	var far: float = clampf(way.length(), absf(a - b) + 0.005, (a + b) * 0.9995)
	way = way.normalized()
	var side: Vector3 = (pole - way * pole.dot(way)).normalized()
	var c: float = (a * a + far * far - b * b) / (2.0 * a * far)
	return [from + way * (a * c) + side * (a * sqrt(maxf(0.0, 1.0 - c * c))), side, from + way * far]


static func _joint(parent: Node3D, joint_name: String, place_at: Vector3) -> Node3D:
	var made_joint := Node3D.new()
	made_joint.name = joint_name
	made_joint.position = place_at
	parent.add_child(made_joint)
	return made_joint

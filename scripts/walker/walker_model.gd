class_name WalkerModel
extends Node3D
## The Remote Operator on foot: a scruffy field tech with a hood, goggles, a scarf and a big
## pack with a gauge (OperatorArt). Faces -Z with the origin at the feet when standing and
## at the hips when seated. WalkerMotion moves its joints.

## Match the median adult at the crown. Keep the feet or seated hips at the origin.
const FIGURE_SCALE: float = 1.12
const VOXEL_M: float = 0.2
## The host's suit, and the solo one: blue, the opposite of the orange ground of Mars.
const SUIT := Color("#4a86dc")
## Guests' suits, in order of preference [PLACEHOLDER]. They differ in lightness
## as well as hue, and none is teal, amber or red, which the HUD uses.
const GUEST_SUITS: Array[Color] = [Color("#a62f78"), Color("#d9b8f2"), Color("#2f7a3a"), Color("#e8e6df")]
## The two legs swap this often, in meters walked [PLACEHOLDER].
const STEP_M: float = 0.7
const SWING_M: float = 0.2
## Arms swing against the legs, this many radians at most [PLACEHOLDER].
const ARM_SWING: float = 0.45

## Every size and angle from here to METER_LEAN_RAD is a [PLACEHOLDER].
## Standing hip height in voxels (upper body frame and cute leg height) and seated joint angles.
const HIP_VOXELS: float = 3.0
const CUTE_HIP_VOXELS: float = 2.3
const CUTE_BOOT := Color("#7d5540")
## The middle of a glove, down from the elbow in voxels.
const CUTE_PALM := Vector3(0.0, -1.2, 0.0)
## The name tag's height (NameTag), the same on the farm, in a cave and on a moon: between the
## tallest hat and a signal (PingMarkers.HEAD_M). It never bobs [PLACEHOLDER].
const NAME_TAG_M: float = 2.3
## The same for somebody in the dome, seen from a few metres off.
const NAME_TAG_CLOSE_M: float = 2.1
## The size of the pack on a seat, so it fits between the deck, the backrest and the fuel can.
const SEATED_PACK := Vector3(0.49 / FIGURE_SCALE, 0.58, 0.54)
## How much of their length coats keep on a seat, so the hem clears it, and the height they hang from.
const SEATED_HEM: float = 0.72
const COLLAR_M: float = 0.9
## A driver's thighs lift the poncho's front, which is drawn up a little to clear the dashboard.
const SAT_ON_HEM: float = 0.93
## The mine cart's tub closes around the driver, so the front ends above its rim.
const CART_HEM: float = 0.62
## So short a front folds less over the thighs, or it swallows the badge.
const CART_FOLD: float = 0.4
## The big round boots would sink into a seat by this much.
const SEATED_BOOT_LIFT_M: float = 0.07
const SEATED_LEG_RAD: float = PI / 2.0
const SEATED_ARM_RAD: float = 0.35
## The bend of the cute figure's elbows at rest, and more of it on a steering wheel.
const ELBOW_RAD: float = 0.16
const SEATED_ELBOW_RAD: float = 0.75
## The meter leans back this much from upright, so its screen faces the reader.
const METER_LEAN_RAD: float = 0.35
## The dial on the pack leans back to face the high camera, as it is drawn in the model.
const DIAL_TILT_RAD: float = 0.3
## A suit this bright counts as pale.
const PALE: float = 0.55
## The knee bands of a finish on the cute legs, and the pack's rolled blanket by its material.
const KNEE_M: float = 0.13
## How far below the top of a painted boot its wave runs.
const BOOT_TRIM_M: float = 0.02
const KNEE_RADIUS_M: float = 0.15
const KNEE_HIGH_M: float = 0.09
const PACK_ROLL: String = "7E8757"
## A reading of any of these counts raises the meter (GameState.action_counts).
const READINGS: Array[String] = [GameState.READ_PROBE_COUNT, GameState.BATTERY_CHECK_COUNT, GameState.FUEL_DIP_COUNT]
## The hand takes this long to leave the walk for the cup, and to go back to it [PLACEHOLDER].
const SIP_EASE_MS: float = 250.0

var speed_mps: float = 0.0

var _seated: bool = false
var _hip_voxels: float = CUTE_HIP_VOXELS
var _leg_y: float
var _shadow: Node3D
var _figure := Node3D.new()
var _soles: Array[AABB] = []
var _upper: Node3D = Node3D.new()
var _legs: Array[MeshInstance3D] = []
var _boot_paint: String = ""
var _boot_trims: Array[MeshInstance3D] = []
var _arms: Array[Node3D] = []
var _suit_materials: Array[StandardMaterial3D] = []
var _suit: Color = SUIT
## The finish over the suit (FinishLook), with its bands at the knees. The player's own color
## then stays on the pack, so friends still tell each other apart.
var _finish: String = ""
var _bands: Array[MeshInstance3D] = []
var _own_mark: StandardMaterial3D = null
## The picker's parts, and the boxes they add (Loadout). The defaults add none.
var _parts: Dictionary = Loadout.default_parts()
var _dressing: Array[MeshInstance3D] = []
var _poncho_id: String = ""
var _poncho_parts: Array[MeshInstance3D] = []
var _under_poncho: Array[MeshInstance3D] = []
var _coat_color_id: String = ""
var _coat_root: Node3D = null
## The sleeves of the coat in a personal color, on the arms of the cute figure.
var _coat_sleeves: Array[MeshInstance3D] = []
var _name_tag: NameTag = null
var _seen_close: bool = false
var _petting: bool
var _carrier: String
var _fuel_can: Node3D
var _shovel: MeshInstance3D
var _clod: MeshInstance3D
var _crumbs: MeshInstance3D
var _digging: Dictionary = {}
var _pick: MeshInstance3D
var _mining := false
var _tool: HandTool
## Something outside the model has both gloves, such as the zip line's bar.
var both_hands_held := false
var _find_piece: MeshInstance3D
var _fluff: MeshInstance3D
var bath_at := Vector3.INF
var _laundry: MeshInstance3D
var marble_turn: Dictionary = {}
var _gather: Dictionary = {}
var _pole: Node3D
var _shaft: MeshInstance3D
var _loaner: Mesh
var _straight: Mesh
var _bent: ArrayMesh
var _prize: MeshInstance3D
var _school: MeshInstance3D
var _ripples: MeshInstance3D
var _spray: MeshInstance3D
var _stars: MeshInstance3D
var _line: MeshInstance3D
var _float: Node3D
var _cup: Node3D
## The sip lies over the pose of the walk: how far the right hand has left that pose, how high
## the cup is, and the last pose of the head and the right arm without it.
var _sip_hold: float = 0.0
var _sip_lift: float = 0.0
var _head_pose := Vector3.ZERO
var _arm_pose := Vector3.ZERO
var _elbow_pose: float = ELBOW_RAD
## The start of the sips this view stopped showing, because its hands were busy.
var _stopped_sips: int = -1
var _motion := WalkerMotion.new()
## The body a model is made with when nobody names one: "" is the old operator. Tests and
## pictures set it. Nothing in the game does until players can choose.
static var try_body: String = ""
## One of the three main characters, or null for the old operator.
var _hero: HeroBody = null
## The parts of the body it has now, and everything that came with them.
var _body_parts: Array[Node] = []
## Joints of the figure: the head turns on the neck, and the pack rocks on the shoulders with a
## wrench loose in its holster.
var _head: Node3D = null
var _pack: Node3D = null
var _pin_owner: String = ""
var _pins: Array[Node3D] = []
## Holds the coat, coverall or vest.
var _hem: Node3D = null
var _elbows: Array[Node3D] = []
var _wrench: Node3D = null
## The needle of the dial on the pack.
var _needle: Node3D = null
var _eyes: Array[MeshInstance3D] = []
## The goggles and the hair that blows out of the hood. Hats cover both.
var _under_hats: Array[MeshInstance3D] = []
## What the hands hold hangs here, in the middle of each glove.
var _hands: Array[Node3D] = []
## The meter it reads, in its left hand. Made when it is first shown.
var _meter: Node3D = null
var _readings: int = 0


func _init(player_id: String = "", body_id: String = "") -> void:
	_figure.scale = Vector3.ONE * FIGURE_SCALE
	add_child(_figure)
	_figure.add_child(_upper)
	_build_joints()
	_put_on_body(body_id if body_id != "" else try_body)
	GameState.skill_picks_changed.connect(_stitch_pins)
	_pin_owner = player_id
	_stitch_pins()
	# Only walkers have a carrier. Seated passengers and picker previews do not.
	if player_id != "":
		_carrier = player_id
		GameState.gem_pouch_changed.connect(_refresh_tool)
		GameState.farm_loaded.connect(_refresh_tool)
		_refresh_tool()
		GameState.fuel_changed.connect(_refresh_can)
		GameState.farm_loaded.connect(_refresh_can)
		GameState.farm_loaded.connect(_forget_readings)
		_refresh_can()
		_forget_readings()


## The joints stay for good, whatever body hangs on them, so a tool in the hand stays there.
func _build_joints() -> void:
	for side: int in 2:
		var end: String = OperatorArt.SIDES[side]
		_legs.append(MeshInstance3D.new())
		_legs[side].name = ("leg%s_suit" % end).to_pascal_case()
		_figure.add_child(_legs[side])
		_arms.append(_joint(_upper, "Arm" + end, Vector3.ZERO))
		_elbows.append(_joint(_arms[side], "Elbow" + end, Vector3.ZERO))
		_elbows[side].rotation.x = ELBOW_RAD
		_hands.append(_joint(_elbows[side], "Hand" + end, Vector3.ZERO))
	_head = _joint(_upper, "Head", Vector3.ZERO)
	_hem = _joint(_upper, "Hem", Vector3.ZERO)
	_pack = _joint(_upper, "Pack", Vector3.ZERO)
	var hook: Vector3 = OperatorArt.at("pack")
	_pack.add_child(OperatorArt.made("pack", hook))
	_wrench = OperatorArt.made("wrench", hook)
	_pack.add_child(_wrench)
	_needle = OperatorArt.made("needle", hook)
	_pack.add_child(_needle)
	# Soft contact shadow, a little wider than the boots so they sit in it.
	_shadow = CuteLook.add_blob_shadow(_figure, Vector2(0.62, 0.62), 0.6)


## Hangs a body on the joints: one of the main characters, or the old operator for "" and for
## a name nobody has.
func _put_on_body(body_id: String) -> void:
	if HeroBody.has(body_id):
		_hero = HeroBody.new(self, body_id)
		_motion = HeroMotion.new()
		_hip_voxels = _hero.at("leg_l").y / VOXEL_M
		_leg_y = _hero.at("leg_l").y * 0.5
		_upper.position.y = _upper_rest_y()
		_figure.add_child(_hero)
		_body_parts = _hero.put_on()
		_suit_materials.append(OperatorArt.edged(_material(SUIT)))
	else:
		_motion = WalkerMotion.new()
		_hip_voxels = CUTE_HIP_VOXELS
		_upper.position.y = _upper_rest_y()
		_hang_operator()
	_pack.scale = _pack_scale()
	pose_eyes(false)
	pose_needle(0.0)
	set_suit(_suit)


## Which body it has: "mika", "timo", "tuss", or "" for the old operator.
func body() -> String:
	return _hero.id if _hero != null else ""


## Changes the body of a model that is already standing. Whatever it wears and holds stays on.
func set_body(body_id: String) -> void:
	if not HeroBody.has(body_id):
		body_id = ""
	if body_id == body():
		return
	var seated: bool = _seated
	set_seated(false)
	shovel_pose({}, null)
	put_away_pick()
	_drop_find()
	_put_away_pole()
	_put_away_cup()
	_figure.transform = Transform3D(Basis.from_scale(Vector3.ONE * FIGURE_SCALE), Vector3.ZERO)
	# The clothes are cut for the body, so they come off before it goes.
	var worn := { "parts": _parts, "finish": _finish, "boots": _boot_paint, "coat": _coat_color_id, "poncho": _poncho_id }
	set_suit_finish("")
	set_boots("")
	set_coat_color("")
	set_poncho("")
	set_loadout({})
	for list: Array in [_soles, _eyes, _under_hats, _under_poncho, _suit_materials]:
		list.clear()
	if _hero != null:
		_hero.free()
		_hero = null
	for part: Node in _body_parts:
		if is_instance_valid(part):
			part.free()
	_body_parts.clear()
	for leg: MeshInstance3D in _legs:
		# The old operator's trousers hang on the joint itself.
		leg.mesh = null
		leg.material_override = null
	# The can is made in the size that fits the body, and each body turns the pick its own way.
	if _fuel_can != null:
		_fuel_can.free()
		_fuel_can = null
	if _pick != null:
		_pick.basis = Basis.IDENTITY
	_put_on_body(body_id)
	for side: int in 2:
		_legs[side].transform = Transform3D(Basis.IDENTITY, _leg_joint(side))
		_arms[side].basis = Basis.IDENTITY
		_elbows[side].basis = Basis.IDENTITY
	_rest()
	set_loadout(worn.parts)
	set_suit_finish(worn.finish)
	set_boots(worn.boots)
	set_coat_color(worn.coat)
	set_poncho(worn.poncho)
	if _carrier != "":
		_refresh_can()
	_place_name_tag()
	set_seated(seated)


## Hangs the old operator's parts on the joints they move with. A part stands at its own joint,
## measured from the ground, and the upper body's voxels sit lower on the short legs.
func _hang_operator() -> void:
	for side: int in 2:
		var end: String = OperatorArt.SIDES[side]
		var leg: MeshInstance3D = _legs[side]
		var whole: MeshInstance3D = OperatorArt.made("leg%s_suit" % end)
		leg.mesh = whole.mesh
		leg.position = whole.position
		whole.free()
		_dyed(leg)
		_leg_y = leg.position.y
		for piece: String in ["boot%s", "boot%s_detail", "leg%s_detail"]:
			_hang(leg, OperatorArt.made(piece % end, leg.position))
		var sole := leg.get_child(1) as MeshInstance3D
		_soles.append(sole.transform * sole.get_aabb())
		var shoulder: Vector3 = _shoulder(side)
		_arms[side].position = shoulder + _upper_from_ground()
		_hang(_arms[side], _dyed(OperatorArt.made("arm%s_suit" % end, shoulder)))
		_hang(_arms[side], OperatorArt.made("arm%s_detail" % end, shoulder))
		var bend: Vector3 = _bend(side)
		_elbows[side].position = bend - shoulder
		_hang(_elbows[side], _dyed(OperatorArt.made("forearm%s_suit" % end, bend)))
		_hang(_elbows[side], OperatorArt.made("forearm%s_detail" % end, bend))
		_hands[side].position = CUTE_PALM * VOXEL_M
	var trunk: Vector3 = -_upper_from_ground()
	_hang(_upper, _dyed(OperatorArt.made("torso_suit", trunk)))
	for piece: String in ["torso_detail", "scarf"]:
		_under_poncho.append(_hang(_upper, OperatorArt.made(piece, trunk)))
	var neck: Vector3 = OperatorArt.at("hood_suit")
	_head.position = neck - trunk
	_hang(_head, _dyed(OperatorArt.made("hood_suit", neck)))
	_hang(_head, OperatorArt.made("head_detail", neck))
	for bare: String in ["goggles", "hair_out"]:
		_under_hats.append(_hang(_head, OperatorArt.made(bare, neck)))
	for look: String in ["eyes", "eyes_shut"]:
		_eyes.append(_hang(_head, OperatorArt.made(look, neck)))
	_pack.position = OperatorArt.at("pack") - trunk


func _hang(joint: Node3D, part: MeshInstance3D) -> MeshInstance3D:
	joint.add_child(part)
	_body_parts.append(part)
	return part


func _pack_scale() -> Vector3:
	return Vector3.ONE * (_hero.number("pack_scale") if _hero != null else 1.0)


var _finder: MeshInstance3D
var _ride_slot: ModelSlot
const ATV_MODEL := "res://assets/voxels_cute/atv.glb"
const RIDE_MODELS := {
	FirstWheels.TRAIL: "res://assets/voxels_cute/trail_board.glb",
	FirstWheels.ATV: ATV_MODEL,
	FirstWheels.MOTORCYCLE: Motorcycle.MODEL,
	FirstWheels.MINE_CART: MineCart.MODEL,
	FirstWheels.BOARD: "res://assets/voxels_cute/skateboard.glb",
	FirstWheels.SCOOTER: "res://assets/voxels_cute/kick_scooter.glb",
	FirstWheels.ELECTRIC: "res://assets/voxels_cute/electric_scooter.glb",
}
var _ride_kind: String
var _lying := false
var _snow_fade: Array[GeometryInstance3D] = []
var _mounted: bool
var _wheels: Array[Node3D] = []
var _stem: Node3D


func _exit_tree() -> void:
	for who: String in CoopWalkers.bike_nodes.keys():
		_forget_bike(who)


## A newer figure's entry is left alone.
func _forget_bike(who: String) -> void:
	if CoopWalkers.bike_nodes.get(who) == self:
		CoopWalkers.bike_nodes.erase(who)


## Only farm figures carry wheels. A friend uses the same joints and deck as this player.
func show_gear(who: String) -> void:
	var held: bool = CoopWalkers.finders.has(who)
	show_finder(held)
	var kind: String = CoopWalkers.rolling.get(who, CoopWalkers.last_ride.get(who, ""))
	var mounted: bool = CoopWalkers.rolling.has(who)
	if mounted and kind == FirstWheels.MOTORCYCLE:
		CoopWalkers.bike_nodes[who] = self
	else:
		_forget_bike(who)
	if mounted != _mounted or kind != _ride_kind:
		_figure.rotation = Vector3.ZERO
		for side: int in 2:
			_legs[side].position = _leg_joint(side)
			_legs[side].rotation = Vector3.ZERO
			_arms[side].basis = Basis.IDENTITY
			_elbows[side].basis = Basis.IDENTITY
		_rest()
		_mounted = mounted
	if kind == "":
		_place_poncho()
		if _ride_slot != null:
			_ride_slot.hide()
		return
	if kind != _ride_kind:
		if _ride_slot != null:
			_ride_slot.hide()
			_ride_slot.queue_free()
		_ride_kind = kind
		_ride_slot = ModelSlot.new()
		_ride_slot.model_path = RIDE_MODELS[kind]
		_ride_slot.model_scale = MineCart.MODEL_SCALE if kind == FirstWheels.MINE_CART else 0.1
		add_child(_ride_slot)
		_wheels.clear()
		for part: Node3D in _ride_slot.find_children("wheel_*", "MeshInstance3D", true, false):
			_wheels.append(part)
		_stem = _ride_slot.find_child("stem", true, false) as Node3D
	_place_poncho()
	_ride_slot.visible = not held and not CoopWalkers.hands_busy(who) and not _seated and (_mounted or kind not in WalkerMotion.SAT_ON)
	if _mounted:
		_ride_slot.transform = Transform3D.IDENTITY
	else:
		# Fold the handle down and strap the last deck to the outside of the pack.
		if _stem != null:
			_stem.rotation = Vector3(PI / 2.0, 0, 0)
		var turn := Basis(Vector3.BACK, -0.38) * Basis(Vector3.RIGHT, -PI / 2.0)
		var powered: bool = FirstWheels.powered(kind)
		var strap: float = 0.65 if powered else 0.78
		_ride_slot.transform = Transform3D(turn.scaled(Vector3.ONE * strap), Vector3(0, 0.77 if powered else 0.91, 0.88))


func show_finder(held: bool) -> void:
	if held and _finder == null:
		_finder = RoundKit.node(_hands[0], "Finder", "survey_finder", SurveyNailsArt.finder)
	if _finder != null:
		_finder.visible = held


## Only a carried tool needs to follow the wrist. The child runs after the walker's pose.
class HandTool extends SmithToolModel:
	const TOOL_CLEAR_M: float = 0.03
	## About how far a turn of the elbow moves the tool up.
	const TOOL_ARM_M: float = 0.2
	var walker: WalkerModel
	var id: int
	var hand: Dictionary = Smithing.numbers().hand
	var hold: Basis

	func _init(owner_model: WalkerModel, row: Dictionary) -> void:
		super(row.kind, row.get("gem", {}).get("gem", ""))
		walker = owner_model
		id = row.id
		tool.position = -grip
		var angles: Dictionary = hand.angles[kind]
		hold = Basis(Vector3.RIGHT, angles.get("lean", 0.0)) * Basis(Vector3.BACK, angles.get("tilt", 0.0)) \
			* Basis(Vector3.UP, angles.yaw) * float(hand.scale)

	func _process(_delta: float) -> void:
		pose()

	func pose() -> void:
		if walker._mining:
			visible = kind == "pickaxe"
			if visible:
				# The plain pick's crossbar runs along Z. Keep its wrist angle and reach.
				basis = walker._pick.basis * Basis(Vector3.UP, PI / 2) * float(hand.mining_scale)
			return
		visible = walker._free_glove()
		if not visible:
			return
		# Hold the elbow out from the coat and counter the arm swing at the wrist.
		var arm := walker._arms[1]
		var elbow := walker._elbows[1]
		arm.rotation = Vector3(hand.lift + walker._arm_pose.x * hand.swing, 0, hand.outward)
		elbow.rotation.x = hand.bend
		basis = (arm.basis * elbow.basis).inverse() * hold
		if walker._hero == null:
			return
		# These three lean further into a run. The elbow lifts what would touch the ground.
		for _again: int in 3:
			var held: Transform3D = walker._figure.transform * walker._upper.transform * arm.transform \
				* elbow.transform * walker._hands[1].transform * transform * tool.transform
			var short: float = TOOL_CLEAR_M - (held * bounds).position.y
			if short <= 0.0:
				return
			elbow.rotation.x += short / TOOL_ARM_M
			basis = (arm.basis * elbow.basis).inverse() * hold


func _free_glove() -> bool:
	return not (both_hands_held or _seated or _mounted or _lying or _petting or _motion.shows_meter() or _motion.carries
		or not _digging.is_empty() or not _gather.is_empty() or not marble_turn.is_empty()
		or (_cup and _cup.visible) or (_pole and _pole.visible) or (_finder and _finder.visible)
		or _carrier in CoopBeds.in_bed or _carrier in CoopWalkers.driving or _carrier in CoopWalkers.riding
		or _carrier in CoopWalkers.rolling or _carrier in CoopWalkers.gathering or _carrier in CoopWalkers.bath_poses
		or GameState.kite_air.has(_carrier) or GameState.gnat_jars.has(_carrier) or CoopWalkers.hands_busy(_carrier))


func _refresh_tool() -> void:
	var id := SmithToolModel.carried_id(_carrier)
	var chosen := {}
	if id != 0:
		for row: Dictionary in Smithing.rows(GameState, _carrier):
			if row.id == id:
				chosen = row
				break
	if _tool:
		if _tool.id == id and _tool.kind == chosen.get("kind") and _tool.gem == chosen.get("gem", {}).get("gem", ""):
			return
		_tool.free()
		_tool = null
	if not chosen.is_empty():
		_tool = HandTool.new(self, chosen)
		_hands[1].add_child(_tool)
		_tool.pose()
	if _mining:
		_pick.visible = not _tool or _tool.kind != "pickaxe"


func _refresh_can() -> void:
	var carried: bool = not _seated and GameState.fuel_can_in_hand(_carrier) > 0.0
	_motion.carries = carried
	if carried or _seated:
		_stop_sipping()
	if carried and _fuel_can == null:
		_fuel_can = RoverFuel.make_can()
		# Turn the narrow edge towards the leg and put the handle in the glove.
		_fuel_can.rotation.y = PI / 2.0
		_fuel_can.position = Vector3(0.05, -0.49, 0.075)
		if _hero != null:
			_hero.fit_can(_fuel_can)
		_hands[1].add_child(_fuel_can)
	if _fuel_can != null:
		_fuel_can.visible = carried and _digging.is_empty()
	if _tool:
		_tool.pose()


func _forget_readings() -> void:
	_readings = _readings_taken()


## How many times this walker has read its probe, a battery or a tank. The counts rise only when
## the player reads one of these by hand. Loading or joining a farm starts them over with
## farm_loaded. The host's later copies of the farm don't send that, so guests see the meter.
func _readings_taken() -> int:
	if not GameState.action_counts.has(_carrier):
		return 0
	var taken: int = 0
	var counts: Dictionary = GameState.action_counts[_carrier]
	for reading: String in READINGS:
		if counts.has(reading):
			taken += int(counts[reading].get("count", 0))
	return taken


func _process(delta: float) -> void:
	if _carrier != "" and is_inside_tree():
		_helmet_puff()
	if _mining:
		return
	var read_one: bool = false
	if _carrier != "":
		var taken: int = _readings_taken()
		read_one = taken > _readings
		_readings = taken
	if _lying and (_seated or not CoopWalkers.angels.has(_carrier)):
		_lying = false
		_end_snow_fade()
		_figure.rotation = Vector3.ZERO
		_figure.position = Vector3.ZERO
		for leg: MeshInstance3D in _legs:
			leg.rotation.z = 0
		if _shadow:
			_shadow.visible = not _seated
		if not _seated:
			_rest()
	# A walker in a menu, another level or a vehicle is hidden, and rests until it shows again.
	if _seated or (is_inside_tree() and not is_visible_in_tree()):
		return
	if _carrier in CoopWalkers.angels and is_inside_tree():
		_snow_pose((Time.get_ticks_msec() - CoopWalkers.angels[_carrier].start) * 0.001)
		return
	if bath_at.is_finite() and CoopWalkers.bath_poses.has(_carrier) and is_inside_tree():
		_bath_pose(CoopWalkers.bath_poses[_carrier])
		return
	if not marble_turn.is_empty():
		_gather_pose(marble_turn)
		return
	if _laundry or CoopWalkers.gathering.has(_carrier):
		_helmet()
	if CoopWalkers.gathering.has(_carrier) and is_inside_tree():
		_gather_pose(CoopWalkers.gathering[_carrier], delta)
		return
	if not _gather.is_empty():
		_drop_find()
	if CoopWalkers.pet_poses.has(_carrier) and is_inside_tree():
		if not _petting:
			_put_away_pole()
			_put_away_cup()
			_rest()
			_petting = true
		CoopWalkers.pet_poses[_carrier].pose(self)
		return
	if _petting:
		_petting = false
		_figure.rotation.y = 0
		_rest()
	if CoopWalkers.lines.has(_carrier) and is_inside_tree():
		var line: Dictionary = CoopWalkers.lines[_carrier]
		if _pole == null or not _pole.visible:
			_put_away_cup()
			_rest()
		_motion.fish(self, line.water, line.phase, (Time.get_ticks_msec() - int(line.start)) * 0.001)
		return
	_put_away_pole()
	if _mounted:
		_put_away_cup()
		_motion.ride(self, _ride_kind, delta)
		return
	if not _digging.is_empty():
		if _digging.phase == "hold":
			_motion.advance(self, delta, true)  # both hands are full: no idle meter
		_motion.shovel(self, _digging)
		return
	if read_one:
		_stop_sipping()
		_motion.read()
	var drinking: bool = _carrier != "" and CoopWalkers.has_coffee(_carrier) and not _has_stopped()
	_motion.advance(self, delta, drinking)
	if _ride_slot != null and _motion.shows_meter():
		_ride_slot.hide()
	if drinking or (_cup != null and _cup.visible):
		_show_coffee(Time.get_ticks_msec())
	if _sip_hold > 0.0 and not _cup.visible:
		_sip_hold = move_toward(_sip_hold, 0.0, delta * 1000.0 / SIP_EASE_MS)
		_pose_sip()


func _put_away_pole() -> void:
	if _pole != null and _pole.visible:
		_pole.hide()
		_line.hide()
		_float.hide()
		_prize.hide()
		_school.hide()
		_ripples.hide()
		_spray.hide()
		_stars.hide()
		if _carrier == GameState.local_player_id:
			rotation.y = 0.0
		_refresh_can()


func _fit_pole() -> void:
	var pole: Dictionary = GameState.fishing_poles.get(_carrier, {})
	var mesh: Mesh = _loaner
	if pole.get("kind") == "own":
		var worst: int = pole.parts.values().min()
		var rings: int = maxi(1, Fishing.rank_of(worst))
		mesh = RoundKit.made("pole_%s_%d" % [pole.color, rings], RiverLook.own_pole.bind(Color(Fishing.PAINT[pole.color]), rings))
	if mesh != _straight:
		var bent: bool = _bent != null and _shaft.mesh == _bent
		_straight = mesh
		_bent = null
		_bend_pole(bent)


func _bend_pole(bent: bool) -> void:
	if bent and _bent == null:
		# Curve the painted tip once. Leave the shared mesh untouched.
		var arrays: Array = _straight.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i: int in points.size():
			points[i].z -= 0.32 * pow(points[i].y / 2.06, 3)
		arrays[Mesh.ARRAY_VERTEX] = points
		_bent = ArrayMesh.new()
		_bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_shaft.mesh = _bent if bent else _straight


func place_line(water: Vector3, tilt: float, flight: float, dip: float, bent: bool = false) -> void:
	if _pole == null:
		_pole = RiverLook.fishing_gear("pole")
		_hands[1].add_child(_pole)
		_shaft = _pole.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_loaner = _shaft.mesh
		GameState.fishing_poles_changed.connect(_fit_pole)
		GameState.farm_loaded.connect(_put_away_pole)
		_fit_pole()
		_prize = RoundKit.node(self, "Catch", "rod_catch", _draw_prize)
		_school = RoundKit.node(self, "Shadow", "rod_shadow", _draw_shadow)
		_ripples = RoundKit.node(self, "Ripples", "rod_ring", _draw_ring)
		_spray = RoundKit.node(self, "Splash", "rod_splash", _draw_splash)
		_stars = RoundKit.node(self, "Stars", "rod_stars", _draw_stars)
		for part: MeshInstance3D in [_school, _ripples, _spray, _stars]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_line = TunnelLook.part(TunnelLook.box(Vector3(0.016, 1, 0.016)), Vector3.ZERO, TunnelLook.flat_mat(Color("#f4e6c4")))
		add_child(_line)
		_float = TunnelLook.part(TunnelLook.sphere(0.13), Vector3.ZERO, TunnelLook.flat_mat(Color("#de5846")))
		_float.add_child(TunnelLook.part(TunnelLook.sphere(0.085), Vector3.UP * 0.12, TunnelLook.flat_mat(Color("#fff0ce"))))
		add_child(_float)
	if _fuel_can != null:
		_fuel_can.hide()
	_pole.show()
	_line.show()
	_float.show()
	var toward: Vector3 = water - global_position
	global_rotation.y = atan2(-toward.x, -toward.z)
	var pole_basis := global_basis * Basis(Vector3.RIGHT, tilt)
	_pole.global_transform = Transform3D(pole_basis, _hands[1].global_position - pole_basis.y * 0.23)
	_bend_pole(bent)
	var tip := _pole.global_position + pole_basis.y * 2.06 - pole_basis.z * (0.32 if bent else 0.0)
	var end := (tip + Vector3.DOWN * 0.45).lerp(water, flight)
	end.y += 2.0 * flight * (1.0 - flight) - 0.15 * dip
	_float.global_position = end
	var span: Vector3 = end - tip
	var turn := Basis(Quaternion(Vector3.DOWN, span.normalized()))
	_line.global_transform = Transform3D(turn.scaled_local(Vector3(1, span.length(), 1)), (tip + end) * 0.5)


func fishing_effects(water: Vector3, phase: String, hot: bool, age: float, still: bool) -> void:
	var prize: bool = phase == "prize"
	_school.visible = phase == "strike" and age < FishingBar.HINT
	_school.global_position = water + global_basis * Vector3(0.05, 0.04, -0.45)
	_school.rotation.y = 0.0 if still else 0.32 * sin(age * 3)
	_ripples.visible = hot
	_ripples.global_position = water + Vector3.UP * 0.025
	_ripples.scale = Vector3.ONE * (1.0 if still else 1.0 + 0.06 * sin(age * 3))
	_prize.visible = prize and (still or age >= 0.32)
	_prize.global_position = _hands[0].global_position + global_basis * Vector3(-0.14, 0.24, -0.12)
	_stars.visible = _prize.visible and (still or age < 1.25)
	_stars.position = _prize.position
	_stars.scale = Vector3.ONE * (1.0 if still else smoothstep(0.32, 0.85, age))
	_spray.visible = prize and not still and age < 0.55
	var t: float = clampf(age / 0.55, 0.0, 1.0)
	_spray.global_position = water + Vector3.UP * 2.4 * t * (1.0 - t)
	_spray.scale = Vector3.ONE * (0.25 + t)
	if prize:
		_line.hide()
		_float.hide()


static func _draw_prize(kit: RoundKit) -> void:
	kit.box(Vector3(0.6, 0.3, 0.2), Color("#ffae56"))
	kit.box(Vector3(0.4, 0.1, 0.2), Color("#fff2cb"), Vector3.DOWN * 0.15)
	kit.box(Vector3(0.2, 0.4, 0.1), Color("#f07450"), Vector3.RIGHT * 0.38)
	kit.box(Vector3(0.3, 0.1, 0.1), Color("#f07450"), Vector3.UP * 0.18)
	kit.box(Vector3(0.1, 0.1, 0.22), Color("#382e47"), Vector3(-0.18, 0.04, 0))


static func _draw_shadow(kit: RoundKit) -> void:
	kit.box(Vector3(1.5, 0.04, 0.6), Color("#275661"), Vector3.ZERO, Vector3.ZERO, 0.28)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.5, 0.04, 0.22), Color("#275661"), Vector3(0.81, 0, 0.13 * side), Vector3(0, -35 * side, 0))
	for i: int in 4:
		kit.lathe([Vector2(0.08, 0), Vector2(0.1, 0.05), Vector2(0.04, 0.12)], [Color("#cef9ed")], Vector3(i * 0.25 - 0.5, 0.05, 0.24 * cos(i * 3)))


static func _draw_ring(kit: RoundKit) -> void:
	for r: float in [1.1, 1.4]:
		kit.lathe([Vector2(r, 0), Vector2(r + 0.05, 0.02), Vector2(r + 0.1, 0)], [Color("#93f1ce")])


static func _draw_splash(kit: RoundKit) -> void:
	for i: int in 9:
		kit.box(Vector3(0.1, 0.2, 0.1), Color("#b9eff7"), Vector3(0.5, 0.06 * (i % 3), 0).rotated(Vector3.UP, i * TAU / 9))


static func _draw_stars(kit: RoundKit) -> void:
	for at: Vector3 in [Vector3(-0.5, 0.1, 0), Vector3(0.15, 0.43, 0), Vector3(0.6, 0.26, 0)]:
		kit.square_box(Vector3(0.06, 0.22, 0.06), Color("#ffda73"), at)
		kit.square_box(Vector3(0.19, 0.06, 0.06), Color("#fff1ae"), at)


## Busy hands put the cup away. Only this player's own walker gives the cup up: a friend's is
## a view of what the host sold.
func _stop_sipping() -> void:
	if _carrier == GameState.local_player_id:
		CoopWalkers.drop_cup(_carrier)
	elif CoopWalkers.has_coffee(_carrier):
		_stopped_sips = CoopWalkers.sips_started(_carrier)
	_put_away_cup()


func _has_stopped() -> bool:
	return _stopped_sips >= 0 and _stopped_sips == CoopWalkers.sips_started(_carrier)


func _put_away_cup() -> void:
	if _cup != null and _cup.visible:
		_cup.hide()
		if GameSettings.reduced_effects():
			_sip_hold = 0.0
			_pose_sip()


func _show_coffee(now: int) -> void:
	if _motion.carries or _motion.shows_meter() or _seated:
		_stop_sipping()
		return
	if _has_stopped():
		_put_away_cup()
		return
	if _carrier == GameState.local_player_id and is_visible_in_tree() and not get_tree().has_group(CoffeeTruckUI.GROUP):
		CoopWalkers.coffee_ready(_carrier)
	var age: int = CoopWalkers.cup_age(_carrier, now)
	if age < 0:
		_put_away_cup()
		return
	if _cup == null:
		var scene := load(CuteLook.model_path(CoffeeTruckView.CUP_MODEL)) as PackedScene
		_cup = scene.instantiate() as Node3D
		_hands[1].add_child(_cup)
	_cup.show()
	# Three lifts with a pause at the chin and a longer rest at the bottom.
	var phase: float = fmod(3.0 * age / CoopWalkers.CUP_MS, 1.0)
	var still: bool = GameSettings.reduced_effects()
	var lift: float = 0.0 if still else smoothstep(0.08, 0.42, phase) * (1.0 - smoothstep(0.57, 0.91, phase))
	_sip_lift = lift
	_sip_hold = 1.0 if still else smoothstep(0.0, SIP_EASE_MS, age) * (1.0 - smoothstep(CoopWalkers.CUP_MS - SIP_EASE_MS, CoopWalkers.CUP_MS, age))
	_pose_sip()
	if _hero != null:
		_cup.transform = (_motion as HeroMotion).cup_in_hand(self, lift)
		return
	var hood: bool = _wears_hood()
	# Keep the rim ahead of the glove. Turn the cup's bent straw toward the chin.
	var upright: Basis = (_arms[1].basis * _elbows[1].basis).inverse()
	var grip := Vector3(-0.069, -0.046, -0.066) if hood else Vector3(-0.075, -0.088, -0.098)
	var tilt := Basis(Vector3.RIGHT, (0.017 if hood else 0.28) * lift) * Basis(Vector3.UP, -PI if hood else -2.75)
	_cup.transform = Transform3D(upright * tilt * 0.042, upright * grip)


func _wears_hood() -> bool:
	return _parts[Loadout.HEAD] == &"canyon_respirator_hood"


## Lays the sip over the last pose of the walk. Doing it twice changes nothing.
func _pose_sip() -> void:
	_head.rotation = _head_pose + Vector3(0.15 * _sip_lift * _sip_hold, 0.0, 0.0)
	if _hero != null:
		(_motion as HeroMotion).sip(self, _sip_lift, _sip_hold)
		return
	# Lower the shoulder to clear even a coat sleeve under the respirator.
	_arms[1].position = _shoulder(1) + _upper_from_ground() + Vector3(0.015, -0.09, 0.0) * _sip_hold
	_arms[1].rotation = _arm_pose.lerp(Vector3(0.32 + 0.63 * _sip_lift, 0.0, 0.0), _sip_hold)
	_elbows[1].rotation.x = lerpf(_elbow_pose, 0.83 + (0.30 if _wears_hood() else 0.48) * _sip_lift, _sip_hold)


## Turns leg `side` (0 left, 1 right) about its hip, forward for a positive angle, with the
## foot `lift_m` off the ground.
func pose_leg(side: int, angle: float, lift_m: float) -> void:
	var leg: MeshInstance3D = _legs[side]
	fold_poncho(side, angle)
	leg.rotation.x = angle
	leg.position.y = _leg_y + lift_m
	leg.position.z = 0.0
	if not is_zero_approx(angle):
		# Roll onto the toe or heel without pushing it through the floor.
		var sole: AABB = _soles[side]
		var turned: AABB = leg.transform * sole
		leg.position.y += lift_m - turned.position.y
		leg.position.z = sole.get_center().z - turned.get_center().z - sin(angle) * _leg_y * 2.0


## Lifts the wool's front or back out of the way of leg `side`, turned by `angle`.
func fold_poncho(side: int, angle: float) -> void:
	if not _poncho_parts.is_empty():
		# Both folds relax as the foot passes under the hip.
		var stride := clampf(sin(angle) * 4.0 * _leg_y / STEP_M, -1.0, 1.0)
		_poncho_parts[0].set_blend_shape_value(side, maxf(stride, 0.0) * (CART_FOLD if _in_cart() else 1.0))
		_poncho_parts[2].set_blend_shape_value(side, maxf(-stride, 0.0))


## Swings arm `side` forward by `angle` and away from the body by `outward`, with the elbow
## bent by `bend` more than the `rest` share of its natural bend.
func pose_arm(side: int, angle: float, outward: float, bend: float = 0.0, rest: float = 1.0) -> void:
	if _hero != null:
		# Its arms hang from narrower shoulders, so they stay a little further out.
		outward += _hero.arm_out
		_elbows[side].rotation = Vector3.ZERO
		_hero.wrists[side].rotation = Vector3.ZERO
	_elbows[side].rotation.x = ELBOW_RAD * rest + bend
	_arms[side].rotation = Vector3(angle, 0.0, outward * (-1.0 if side == 0 else 1.0))
	if side == 1:
		_arm_pose = _arms[1].rotation
		_elbow_pose = _elbows[1].rotation.x


## Leans, squashes and lifts everything above the hips, about the hips. `sway_m` is sideways.
func pose_upper(lift_m: float, turn: Vector3, stretch: Vector3, sway_m: float = 0.0) -> void:
	if _hero != null and _motion is HeroMotion:
		# Legs of one length can rise onto the toes and no higher.
		lift_m = minf(lift_m, (_motion as HeroMotion).most_rise(_hero))
	var hips := Vector3(0.0, HIP_VOXELS * VOXEL_M, 0.0)
	var pose := Basis.from_euler(turn).scaled_local(stretch)
	_upper.transform = Transform3D(pose, Vector3(sway_m, _upper_rest_y() + lift_m, 0.0) + hips - pose * hips)
	_place_coat()


## The dyed coat panels follow the body, and the coat they lie on.
func _place_coat() -> void:
	if _coat_root != null:
		# The coat of a main character sits down by its own bones, so the hem is not pushed up.
		_coat_root.transform = _figure.transform * _upper.transform * (_hem.transform if _hem != null and _hero == null else Transform3D.IDENTITY)


func pose_head(turn: Vector3) -> void:
	_head_pose = turn
	if _head != null:
		_head.rotation = turn


func pose_pack(turn: Vector3) -> void:
	if _pack != null:
		_pack.rotation = turn


## Tips the wrench sideways in its holster.
func pose_wrench(sideways: float) -> void:
	if _wrench != null:
		_wrench.rotation.z = sideways


## Turns the needle over the face of the dial, which leans back.
func pose_needle(turn: float) -> void:
	if _needle != null:
		_needle.basis = Basis(Vector3.RIGHT, -DIAL_TILT_RAD) * Basis(Vector3.BACK, turn)


func pose_eyes(shut: bool) -> void:
	if not _eyes.is_empty():
		_eyes[0].visible = not shut
		_eyes[1].visible = shut


## Shows the meter in the left hand, upright however far the hand is raised.
func show_meter(on: bool) -> void:
	if on and _carrier != "":
		_stop_sipping()
	if on and _meter == null:
		_meter = OperatorArt.made("meter")
		_hands[0].add_child(_meter)
	if _meter == null:
		return
	_meter.visible = on
	if on:
		var raised: float = _arms[0].rotation.x + _elbows[0].rotation.x
		_meter.rotation.x = -raised - METER_LEAN_RAD


func _upper_rest_y() -> float:
	return (_hip_voxels - HIP_VOXELS) * VOXEL_M


## From a point measured from the ground to the same point in _upper.
func _upper_from_ground() -> Vector3:
	return Vector3(0.0, -_upper_rest_y(), 0.0)


## Puts every joint back as it was built.
func _rest() -> void:
	_motion.reset()
	pose_upper(0.0, Vector3.ZERO, Vector3.ONE)
	pose_head(Vector3.ZERO)
	pose_pack(Vector3.ZERO)
	pose_wrench(0.0)
	pose_needle(0.0)
	pose_eyes(false)
	show_meter(false)
	for side: int in 2:
		pose_leg(side, 0.0, 0.0)
		pose_arm(side, 0.0, 0.0)
	_sip_hold = 0.0
	_pose_sip()


## Place the hips at the seat surface and rotate the legs forward about them.
func set_seated(on: bool) -> void:
	if _seated == on:
		return
	shovel_pose({}, null)
	_seated = on
	_place_poncho()
	_drop_find()
	_put_away_pole()
	_rest()
	if _carrier != "":
		_refresh_can()
	var hip_height: float = _hip_voxels * VOXEL_M
	var half_leg: Vector3 = Vector3.DOWN * (hip_height / 2.0)
	var seated_center: Vector3 = half_leg.rotated(Vector3.RIGHT, SEATED_LEG_RAD)
	_upper.position.y = _upper_rest_y() - (hip_height if on else 0.0)
	seated_center.y += SEATED_BOOT_LIFT_M
	if _shadow != null:
		_shadow.visible = not on
	if _hem != null:
		var kept: float = SEATED_HEM if on else 1.0
		_hem.transform = Transform3D(Basis.from_scale(Vector3(1.0, kept, 1.0)), Vector3(0.0, COLLAR_M * (1.0 - kept), 0.0))
	_place_coat()
	for leg: MeshInstance3D in _legs:
		# A positive X rotation takes the downward leg toward -Z.
		leg.rotation.x = SEATED_LEG_RAD if on else 0.0
		# Keep the thickness of the greaves over a chair cushion.
		leg.scale.z = 1.0 / FIGURE_SCALE if on else 1.0
		leg.position.y = seated_center.y if on else _leg_y
		leg.position.z = seated_center.z if on else 0.0
	if _hero != null:
		_hero.sit(on)
		_place_coat()
	if _pack != null:
		_pack.scale = _pack_scale() * (SEATED_PACK if on else Vector3.ONE)
		# The deck beside the seat leaves no room for the wrench.
		_wrench.visible = not on
	for side: int in 2:
		pose_arm(side, SEATED_ARM_RAD if on else 0.0, 0.0)
		if on:
			_elbows[side].rotation.x = SEATED_ELBOW_RAD
	_lay_hands()
	_place_name_tag()


## The hands of a seated main character lie on what it wears.
func _lay_hands() -> void:
	if _seated and _hero != null:
		for side: int in 2:
			(_motion as HeroMotion).lay_hand(self, side, _hero.lap(side))


func is_seated() -> bool:
	return _seated


## Dresses the model in `color`.
func set_suit(color: Color) -> void:
	_suit = color
	if _own_mark != null:
		_own_mark.albedo_color = _cloth(color)
	var finish: Dictionary = FinishLook.entry(_finish).get("cloth", {})
	color = Color(str(finish["color"])) if finish.has("color") else _cloth(color)
	for material: StandardMaterial3D in _suit_materials:
		material.albedo_color = color
	if _hero != null:
		_hero.dye(color)


## Puts a suit finish over the suit, or takes it off for the plain or an unknown one.
func set_suit_finish(id: String) -> void:
	if FinishLook.kind_of(id) != FinishLook.SUIT or FinishLook.entry(id).is_empty():
		id = ""
	if id == _finish:
		return
	_finish = id
	for band: MeshInstance3D in _bands:
		band.get_parent().remove_child(band)
		band.free()
	_bands.clear()
	_mark_pack(id != "")
	set_suit(_suit)
	if not FinishLook.entry(id).has("bands"):
		return
	var tint := Color(str(FinishLook.entry(id)["bands"]["color"]))
	for side: int in 2:
		var leg: Node3D = _legs[side] if _hero == null else _hero.leg_part(_hero.tune.band[0], side)
		var band := MeshInstance3D.new()
		var ring := CylinderMesh.new()
		ring.top_radius = KNEE_RADIUS_M if _hero == null else float(_hero.tune.band[2])
		ring.bottom_radius = ring.top_radius
		ring.height = KNEE_HIGH_M
		ring.material = OperatorArt.edged(_material(tint))
		band.mesh = ring
		band.transform = Transform3D(Basis.IDENTITY, Vector3.UP * KNEE_M) if _hero == null else _hero.band_at(side)
		leg.add_child(band)
		_bands.append(band)


## Paint on both boots, with a cream wave round the top. "" is the plain leather.
func set_boots(paint_id: String) -> void:
	var clean: String = paint_id if TowerTop.is_paint(paint_id) else ""
	if clean == _boot_paint:
		return
	_boot_paint = clean
	for trim: MeshInstance3D in _boot_trims:
		trim.free()
	_boot_trims.clear()
	if _hero != null:
		_hero.paint_boots("" if clean == "" else "#" + TowerTop.paint(clean).to_html(false))
		for side: int in 2 if clean != "" else 0:
			var row: Array = _hero.tune.boot_trim
			_boot_trims.append(RoundKit.node(_hero.leg_part(row[0], side), "BootTrim", "boot_trim_" + _hero.id,
				_boot_wave.bind(Vector2(row[2], row[3])), Vector3(0.0, row[1], row[4])))
		_hero.tuck(_worn())
		return
	var coat: StandardMaterial3D = null if clean == "" else OperatorArt.edged(_material(TowerTop.paint(clean)))
	for leg: MeshInstance3D in _legs:
		var boot := leg.get_child(0) as MeshInstance3D
		boot.material_override = coat
		if clean == "":
			continue
		var top: AABB = boot.transform * boot.get_aabb()
		_boot_trims.append(RoundKit.node(leg, "BootTrim", "boot_trim", _boot_wave.bind(Vector2(top.size.x, top.size.z) * 0.5),
			Vector3(top.get_center().x, top.end.y - BOOT_TRIM_M, top.get_center().z)))


static func _boot_wave(kit: RoundKit, half: Vector2) -> void:
	var path: Array[Vector3] = []
	for i: int in 33:
		var way: float = TAU * i / 32.0
		path.append(Vector3(cos(way) * half.x, sin(way * 6.0) * 0.008, sin(way) * half.y) )
	kit.tube(path, 0.013, HairbreadthArt.CREAM, 6)


func suit_finish() -> String:
	return _finish


## The suit of `player_id` as everybody sees it: their own color, and the finish they wear.
func dress_suit(player_id: String) -> void:
	if player_id != _pin_owner:
		_pin_owner = player_id
		_stitch_pins()
	set_suit(suit_for(player_id, CoopSession.players))
	set_suit_finish(GameState.finish_worn(FinishLook.SUIT, player_id))
	set_poncho(GameState.poncho(player_id))
	set_boots(GameState.boots(player_id))


## Wears the finished-path pins of `player_id` and leaves the suit as it is (the picker's preview).
func wear_pins_of(player_id: String) -> void:
	if player_id != _pin_owner:
		_pin_owner = player_id
		_stitch_pins()


## The pins sit on the blanket roll. Only the last step of a path wears one.
func _stitch_pins() -> void:
	for old: Node3D in _pins:
		old.free()
	_pins.clear()
	if not GameState.skill_picks.has(_pin_owner):
		return
	for path: Dictionary in SkillPaths.book().paths:
		if path.steps.back() not in GameState.skill_picks[_pin_owner]:
			continue
		var pin := Node3D.new()
		pin.name = path.pin
		_pack.add_child(pin)
		_pins.append(pin)
		var stitch := BoxMesh.new()
		stitch.size = Vector3(0.05, 0.05, 0.07)
		stitch.material = OperatorArt.edged(_material(Color(path.color)))
		for y: int in path.shape.size():
			for x: int in 3:
				if path.shape[y][x] == "1":
					var bit := MeshInstance3D.new()
					bit.mesh = stitch
					bit.position = Vector3(x - 1, 1 - y, 0) * 0.05
					pin.add_child(bit)
	for i: int in _pins.size():
		_pins[i].position = Vector3((i - (_pins.size() - 1) * 0.5) * 0.18, 0.02, 0.345)


## The player's own color on the pack: the rolled blanket.
func _mark_pack(on: bool) -> void:
	if _own_mark == null:
		if not on:
			return
		_own_mark = OperatorArt.edged(_material(_cloth(_suit)))
	if _pack != null:
		var body := _pack.get_child(0) as MeshInstance3D
		for surface: int in body.mesh.get_surface_count():
			if body.mesh.surface_get_material(surface).resource_name == PACK_ROLL:
				body.set_surface_override_material(surface, _own_mark if on else null)


## Dresses the model in `parts` (Loadout): the head wear, upper body and lower body add
## their fitted pieces to the suit. The same parts again change nothing.
func set_loadout(parts: Dictionary) -> void:
	var cleaned: Dictionary = Loadout.clean(parts)
	if cleaned == _parts:
		return
	_parts = cleaned
	for old: MeshInstance3D in _dressing:
		old.get_parent().remove_child(old)
		old.free()
	_dressing.clear()
	for slot: StringName in [Loadout.HEAD, Loadout.UPPER, Loadout.LOWER]:
		_wear_cute(slot, cleaned[slot])
	_dressed()


## The kinds of clothing it has on, for the parts of the body that have to make room.
func _worn() -> Array[String]:
	var on: Array[String] = []
	if OperatorArt.has(_parts.get(Loadout.HEAD, "")):
		on.append("hat")
		if str(_parts[Loadout.HEAD]).ends_with("_hood"):
			on.append("hood")
	if OperatorArt.has(_parts.get(Loadout.UPPER, "")) or _coat_color_id != "":
		on.append("coat")
	if OperatorArt.has(str(_parts.get(Loadout.LOWER, "")) + "_l"):
		on.append("trousers")
	if _poncho_id != "":
		on.append("poncho")
	return on


## The fitted pieces of a part: one on the head; one on the body with its sleeves on the arms
## and its blanket on the pack; or one on each leg.
func _wear_cute(slot: StringName, part_id: StringName) -> void:
	if slot == Loadout.HEAD:
		for bare: MeshInstance3D in _under_hats:
			bare.visible = not OperatorArt.has(part_id)
		_put_on(_head, part_id, OperatorArt.at("hood_suit"))
	elif slot == Loadout.UPPER:
		_put_on(_hem, part_id, -_upper_from_ground())
		_put_on(_pack, part_id + "_roll", OperatorArt.at("pack"))
		for side: int in 2:
			_put_on(_arms[side], part_id + "_sleeve" + OperatorArt.SIDES[side], _shoulder(side))
			_put_on(_elbows[side], part_id + "_cuff" + OperatorArt.SIDES[side], _bend(side))
	else:
		for side: int in 2:
			_put_on(_legs[side], part_id + OperatorArt.SIDES[side], _leg_joint(side))


func _put_on(joint: Node3D, piece: String, from: Vector3) -> void:
	if _hero != null and not piece.ends_with("_roll"):
		_dressing.append_array(_hero.wear(piece))
	elif OperatorArt.has(piece):
		_dressing.append(OperatorArt.made(piece, from))
		joint.add_child(_dressing[-1])


func _leg_joint(side: int) -> Vector3:
	if _hero != null:
		return Vector3(_hero.hips[side].x, _leg_y, 0.0)
	return OperatorArt.at("leg%s_suit" % OperatorArt.SIDES[side])


func _shoulder(side: int) -> Vector3:
	if _hero != null:
		return _hero.at("arm" + OperatorArt.SIDES[side])
	return OperatorArt.at("arm%s_suit" % OperatorArt.SIDES[side])


func _bend(side: int) -> Vector3:
	if _hero != null:
		return _hero.at("fore" + OperatorArt.SIDES[side])
	return OperatorArt.at("forearm%s_suit" % OperatorArt.SIDES[side])


func loadout() -> Dictionary:
	return _parts


func suit() -> Color:
	return _suit


## Applies a personal lab coat color (Cosmetics.COAT_COLORS, unlocked at any skill 50).
## Built as an open-front coat (back panel + left/right panels) leaving at least a
## 1-voxel vertical chest stripe of the suit color visible so co-op players stay distinct,
## while keeping the DARK back pack visible behind the back panel.
## Empty string clears the custom coat mesh.
func set_coat_color(color_id: String) -> void:
	var clean: String = color_id if Cosmetics.is_coat_color(color_id) else ""
	if clean == _coat_color_id:
		return
	_coat_color_id = clean
	if _coat_root != null:
		if _coat_root.get_parent() != null:
			_coat_root.get_parent().remove_child(_coat_root)
		_coat_root.free()
		_coat_root = null
	for sleeve: MeshInstance3D in _coat_sleeves:
		sleeve.free()
	_coat_sleeves.clear()
	_dressed()
	if clean == "":
		return
	var tint: Color = Cosmetics.coat_color(clean)
	_coat_root = Node3D.new()
	_coat_root.name = "LabCoatColor"
	_place_coat()
	add_child(_coat_root)
	var dye := OperatorArt.edged(_material(tint))
	for panel: String in ["back_panel", "left_panel", "right_panel"]:
		var cloth: MeshInstance3D = OperatorArt.made(panel, -_upper_from_ground()) if _hero == null else _hero.made(panel, -_upper_from_ground())
		cloth.material_override = dye
		_coat_root.add_child(cloth)
		if _hero != null:
			_hero.coat_bones.hold(cloth)
	for side: int in 2:
		var end: String = OperatorArt.SIDES[side]
		if _hero != null:
			_coat_sleeves.append_array(_hero.wear("sleeve" + end) + _hero.wear("cuff" + end))
			continue
		_arms[side].add_child(OperatorArt.made("sleeve" + end, _shoulder(side)))
		_elbows[side].add_child(OperatorArt.made("cuff" + end, _bend(side)))
		_coat_sleeves.append_array([_arms[side].get_child(-1), _elbows[side].get_child(-1)])
	for sleeve: MeshInstance3D in _coat_sleeves:
		sleeve.material_override = dye
	_dressed()


func coat_color() -> String:
	return _coat_color_id


func poncho() -> String:
	return _poncho_id


func set_poncho(color_id: String) -> void:
	var clean: String = color_id if Cosmetics.is_poncho(color_id) else ""
	if clean == _poncho_id:
		return
	_poncho_id = clean
	_dressed()
	if clean == "":
		for part: MeshInstance3D in _poncho_parts:
			part.free()
		_poncho_parts.clear()
		return
	if _poncho_parts.is_empty():
		# The lap has its own cut, so it follows the body without the coat's seated squash.
		for piece: String in ["poncho_front", "poncho_lap", "poncho_back"]:
			_poncho_parts.append((OperatorArt.made(piece, -_upper_from_ground())) if _hero == null else _hero.made(piece, -_upper_from_ground()))
			_upper.add_child(_poncho_parts[-1])
		for side: int in 2:
			if _hero != null:
				_poncho_parts.append_array(_hero.wear("poncho" + OperatorArt.SIDES[side]))
				continue
			_poncho_parts.append(OperatorArt.made("poncho" + OperatorArt.SIDES[side], _shoulder(side)))
			_arms[side].add_child(_poncho_parts[-1])
		_place_poncho()
	var tint: Color = UmbraPeople.PONCHOS[clean]
	var wool := OperatorArt.edged(_material(tint))
	var binding := OperatorArt.edged(_material(tint.darkened(0.3)))
	for part: MeshInstance3D in _poncho_parts:
		for surface: int in part.mesh.get_surface_count():
			match part.mesh.surface_get_material(surface).resource_name:
				"FFFFFF": part.set_surface_override_material(surface, wool)
				"B3B3B3": part.set_surface_override_material(surface, binding)


func _in_cart() -> bool:
	return _mounted and _ride_kind == FirstWheels.MINE_CART


func _place_poncho() -> void:
	if not _poncho_parts.is_empty():
		var front: MeshInstance3D = _poncho_parts[0]
		# The lap cut is for the passenger's level thighs. On a driver it sinks into the belly.
		front.visible = not _seated
		_poncho_parts[1].visible = _seated
		var kept: float = 1.0
		if _mounted and _ride_kind in WalkerMotion.SAT_ON:
			kept = CART_HEM if _in_cart() else SAT_ON_HEM
		front.scale.y = kept
		# The front hangs at the body's joint, so its collar is measured from there.
		var at: Vector3 = OperatorArt.at("poncho_front") if _hero == null else _hero.at("poncho_front")
		front.position = at + _upper_from_ground() + Vector3(0.0, (COLLAR_M - at.y) * (1.0 - kept), 0.0)


func _dressed() -> void:
	if _hero != null:
		_hero.tuck(_worn())
	_cover_clothes()


func _cover_clothes() -> void:
	var show_under: bool = _poncho_id == ""
	for piece: MeshInstance3D in _under_poncho:
		piece.visible = show_under
	for piece: MeshInstance3D in _dressing:
		var joint: Node = piece.get_parent()
		if joint == _hem or joint == _upper or joint in _arms or joint in _elbows or (_hero != null and joint in _hero.sleeves):
			piece.visible = show_under
	if _coat_root != null:
		_coat_root.visible = show_under
	for piece: MeshInstance3D in _coat_sleeves:
		piece.visible = show_under
	_lay_hands()


## Sets the floating co-op name tag above the character (name + total-level title).
## Empty string hides it. `close` is for the dome's view, where the farm's size is far too big.
## `rider_id` is whose it is, for a passenger: this model doesn't know them.
func set_name_tag(text: String, close: bool = false, rider_id: String = "") -> void:
	if text == "":
		if _name_tag != null:
			_name_tag.visible = false
		return
	if _name_tag == null:
		_seen_close = close
		_name_tag = NameTag.make(text, close)
		_name_tag.player_id = _carrier
		add_child(_name_tag)
		_place_name_tag()
	if _name_tag.words != text:
		_name_tag.words = text
	_name_tag.rider_id = rider_id
	_name_tag.visible = true


## Above the head, standing or seated. It hangs on the model itself, so it never bobs.
func _place_name_tag() -> void:
	if _name_tag != null:
		_name_tag.position.y = (NAME_TAG_CLOSE_M if _seen_close else NAME_TAG_M) - (_hip_voxels * VOXEL_M * FIGURE_SCALE if _seated else 0.0) + _name_tag.lift_m


func name_tag_text() -> String:
	return _name_tag.text if _name_tag != null and _name_tag.visible else ""


## The suit for a player, from the roster as every screen has it (the host first,
## the others in the order they joined). The host is blue. A guest has a
## preferred color from the number in its id, and when an earlier player already
## has that one it takes the next free one. So a leaver changes nobody's color
## unless two had shared a preference.
static func suit_for(player_id: String, roster: Array[String]) -> Color:
	if roster.is_empty() or roster[0] == player_id or not player_id in roster:
		return SUIT
	var taken: Array[int] = []
	for other: String in roster.slice(1):
		var at: int = _preferred(other)
		while at in taken and taken.size() < GUEST_SUITS.size():
			at = (at + 1) % GUEST_SUITS.size()
		if other == player_id:
			return GUEST_SUITS[at]
		taken.append(at)
	return SUIT


static func _preferred(player_id: String) -> int:
	var number: String = player_id.trim_prefix("player_")
	var n: int = number.to_int() if number.is_valid_int() else player_id.hash()
	# player_2, the first guest, gets the first suit.
	return posmod(n - 2, GUEST_SUITS.size())


func _joint(parent: Node3D, joint_name: String, at: Vector3) -> Node3D:
	var made := Node3D.new()
	made.name = joint_name
	made.position = at
	parent.add_child(made)
	return made


## Makes a modelled part take the suit's color.
func _dyed(part: MeshInstance3D) -> MeshInstance3D:
	if _suit_materials.is_empty():
		_suit_materials.append(OperatorArt.edged(_material(SUIT)))
	part.material_override = _suit_materials[0]
	return part


## The suit's color as the modelled clothes wear it: a pale suit is a shade deeper, or the
## sun would bleach it and its cream trim into one.
func _cloth(color: Color) -> Color:
	if color.get_luminance() < PALE:
		return color
	return Color.from_hsv(color.h, minf(color.s * 1.3 + 0.02, 1.0), color.v * 0.9)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	return material


static func soil_clod(parent: Node3D) -> MeshInstance3D:
	return RoundKit.node(parent, "Clod", "shovel_soil", func(k: RoundKit) -> void:
		k.ball(Vector3(0.38, 0.27, 0.24), Color.WHITE)
		k.ball(Vector3.ONE * 0.17, Color.WHITE, Vector3(0.14, 0.08, 0)))


static func soil_crumbs(parent: Node3D) -> MeshInstance3D:
	return RoundKit.node(parent, "Crumbs", "shovel_crumbs", func(k: RoundKit) -> void:
		k.ball(Vector3.ONE * 0.11, Color.WHITE, Vector3(0.18, 0.12, 0))
		k.ball(Vector3.ONE * 0.09, Color.WHITE, Vector3(-0.16, 0.04, -0.12))
		k.ball(Vector3.ONE * 0.13, Color.WHITE, Vector3(-0.09, -0.08, 0.08)))


func shovel_pose(play: Dictionary, ground: TerrainGround) -> void:
	if play.is_empty() or _seated or _mounted:
		if not _digging.is_empty():
			_digging = {}
			_shovel.hide()
			_clod.hide()
			_crumbs.hide()
			_figure.rotation.y = 0.0
			for side: int in 2:
				_arms[side].basis = Basis.IDENTITY
				_elbows[side].basis = Basis.IDENTITY
			_rest()
			_refresh_can()
		return
	if _shovel == null:
		_shovel = RoundKit.node(_figure, "Shovel", "farm_shovel", func(k: RoundKit) -> void:
			var steel := Color("#8094ac")
			var edge := Color("#bed3df")
			# A plump leaf of a blade, with a rolled step for the boot.
			k.ball(Vector3(0.44, 0.46, 0.12), steel, Vector3(0, -0.77, 0))
			k.ball(Vector3(0.33, 0.24, 0.1), edge, Vector3(0, -0.9, 0))
			for side: int in [-1, 1]:
				k.rod(Vector3(0, -0.59, 0), Vector3(side * 0.17, -0.61, 0), 0.045, edge)
				k.ball(Vector3.ONE * 0.1, edge, Vector3(side * 0.18, -0.61, 0))
			k.rod(Vector3.DOWN * 0.62, Vector3.DOWN * 0.15, 0.055, Color("#de9150"))
			k.rod(Vector3.DOWN * 0.78, Vector3.DOWN * 0.5, 0.073, Color("#536580"))
			for side: int in [-1, 1]:
				k.rod(Vector3.DOWN * 0.2, Vector3(side * 0.15, 0, 0), 0.045, Color("#c34637"))
			k.rod(Vector3.LEFT * 0.15, Vector3.RIGHT * 0.15, 0.052, Color("#ff6944"))
			for side: int in [-1, 1]:
				k.ball(Vector3.ONE * 0.11, Color("#ff6944"), Vector3(side * 0.16, 0, 0)))
		_clod = soil_clod(_figure)
		_crumbs = soil_crumbs(_figure)
		_clod.material_override = _material(Color.WHITE)
		_crumbs.material_override = _clod.material_override
		_crumbs.hide()
		_clod.hide()
	if _digging.is_empty():
		put_away_pick()
		_put_away_cup()
		_put_away_pole()
		if _fuel_can != null:
			_fuel_can.hide()
		_rest()
		_shovel.show()
	if play.phase != "hold" and not is_same(play, _digging):
		var at := (Vector2(play.cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
		(_clod.material_override as StandardMaterial3D).albedo_color = (ground.surface_colour(at) * TerrainGround.GROUND_BASE).linear_to_srgb()
	_digging = play
	if _tool:
		_tool.hide()


func mine_pose(phase: String, age: float, at: Vector3) -> void:
	if _pick == null:
		_pick = RoundKit.node(_hands[1], "Pickaxe", "hand_pick", func(k: RoundKit) -> void:
			k.box(Vector3(0.1, 1.1, 0.1), Color("#bf724b"), Vector3.UP * 0.3)
			k.box(Vector3(0.2, 0.2, 0.8), Color("#63718b"), Vector3.UP * 0.8)
			for end: int in [-1, 1]:
				k.box(Vector3(0.1, 0.1, 0.3), Color("#bad2dd"), Vector3(0, 0.7, end * 0.45), Vector3(25 * end, 0, 0))
			k.box(Vector3(0.22, 0.24, 0.22), Color("#ffb558"), Vector3.UP * 0.8))
		_pick.hide()
	if not _mining:
		_mining = true
		_put_away_cup()
		_put_away_pole()
		_rest()
		if _fuel_can != null:
			_fuel_can.hide()
		_pick.visible = not _tool or _tool.kind != "pickaxe"
	var toward: Vector3 = to_local(at)
	_figure.rotation.y = atan2(-toward.x, -toward.z)
	_motion.mine(self, phase, age)
	if _tool:
		_tool.pose()


func put_away_pick() -> void:
	if _mining:
		_mining = false
		_pick.hide()
		_figure.rotation.y = 0
		_rest()
		_refresh_can()


func _drop_find() -> void:
	if _gather.is_empty():
		return
	_gather = {}
	if _find_piece != null:
		_find_piece.queue_free()
		_find_piece = null
	_figure.rotation.y = 0
	_rest()
	_refresh_can()


func _end_snow_fade() -> void:
	for part: GeometryInstance3D in _snow_fade:
		if is_instance_valid(part):
			part.transparency = 0
	_snow_fade.clear()


func _snow_pose(age: float) -> void:
	if not _lying:
		_lying = true
		_rest()
		_put_away_pole()
		_put_away_cup()
		if _shadow:
			_shadow.hide()
	var still := GameSettings.reduced_effects()
	if still and _snow_fade.is_empty():
		_snow_fade.assign(_figure.find_children("*", "GeometryInstance3D", true, false))
	elif not still and not _snow_fade.is_empty():
		_end_snow_fade()
	for part: GeometryInstance3D in _snow_fade:
		if is_instance_valid(part):
			part.transparency = 0.55 * (1 - smoothstep(0, 0.2, age) + smoothstep(2.8, 3, age))
	var down := 1.0 if still else smoothstep(0, 0.35, age) * (1 - smoothstep(2.65, 3, age))
	var sweep := 0.65 if still else 0.5 + 0.5 * cos(age * TAU * 1.25)
	_figure.rotation.x = down * PI / 2
	_figure.position = Vector3(0, 0.43, -0.83) * down
	for i: int in 2:
		pose_arm(i, 0, down * (0.55 + sweep * 1.55), 0, 0)
		_legs[i].rotation.z = (1 if i else -1) * down * (0.1 + sweep * 0.52)
	_place_coat()

# Keep the cloth on the head joint through a nod. If the friend leaves the
# line before the next press, the wind returns it to its owner.
func _helmet() -> void:
	var kind := -1
	for who: String in CoopWalkers.gathering:
		var find: Dictionary = CoopWalkers.gathering[who].find
		if find.get("hat", "") == "":
			continue
		var friend: Dictionary = CoopWalkers.gathering.get(find.hat, {}).get("find", {})
		var wearer: String = find.hat if friend.has("wash") and friend.at == find.at else who
		if wearer == _carrier:
			kind = find.kind
			break
	if _laundry and _laundry.get_meta("kind") != kind:
		_laundry.hide()
		_laundry.queue_free()
		_laundry = null
	if not _laundry and kind >= 0:
		_laundry = RoundKit.node(_head, "Laundry", "wash_%d" % kind, WashLineView.garment.bind(kind),
			Vector3(0, 0.61, 0.05), Vector3(63, -13, 0))
		_laundry.scale = Vector3.ONE * 1.42
		_laundry.set_meta("kind", kind)

func _helmet_puff() -> void:
	var age := (Time.get_ticks_msec() - CoopWalkers.pollen_shower) * 0.001
	if age > 2.8 or not CoopWalkers.on_farm(_carrier):
		if _fluff:
			_fluff.hide()
		return
	if not _fluff:
		_fluff = MeshInstance3D.new()
		_fluff.mesh = PollenPuffsView.cluster(false)
		_fluff.scale *= 0.65
		_head.add_child(_fluff)
	_fluff.show()
	var fall := 0.0 if GameSettings.reduced_effects() else 1.0 - smoothstep(0, 0.5, age)
	_fluff.position = Vector3(0.09, 0.64 + fall * 0.65, 0)


func _bath_pose(play: Dictionary) -> void:
	if not is_same(_gather, play):
		_drop_find()
		_rest()
		_gather = play
		_find_piece = RoundKit.node(_hands[1], "Sponge", "bath_sponge", func(k: RoundKit) -> void:
			k.box(Vector3(0.28, 0.18, 0.18), BotBathView.HONEY, Vector3(0, -0.08, -0.09))
			for i: int in 3:
				k.ball(Vector3.ONE * 0.094, BotBathView.FOAM, Vector3((i - 1) * 0.073, 0.005, -0.14)))
	var toward := to_local(bath_at)
	_figure.rotation.y = atan2(-toward.x, -toward.z)
	var shake := 0.0 if GameSettings.reduced_effects() else sin((Time.get_ticks_msec() - int(play.start)) * 0.01)
	var wet: bool = play.phase == "cheer"
	pose_upper(0 if wet else -0.15, Vector3(0.15 if wet else -0.48, 0, 0), Vector3.ONE)
	pose_head(Vector3(-0.28, 0, 0.1 * shake))
	pose_arm(0, 2.2 if wet else 0.4, 0.29)
	pose_arm(1, 2.1 if wet else 1.05 + 0.23 * shake, 0.28, 0.34)


func _gather_pose(play: Dictionary, delta: float = 0.0) -> void:
	var cheer: bool = play.phase == "cheer"
	var kneel: bool = play.find.has("marble") or play.find.has("egg") or play.find.has("rabbit") or play.find.has("tortoise")
	var lift: bool = (cheer or play.phase == "pick") and not kneel and not play.find.has("asterisk") and not play.find.has("radio") and not play.find.has("wash") and not play.find.has("wobble") and not play.find.has("puff")
	if not is_same(_gather, play):
		_drop_find()
		_put_away_cup()
		_put_away_pole()
		_rest()
		_gather = play
		var toward: Vector3 = to_local(play.find.at if play.find.has("marble") or play.find.has("wobble") else ForageView._ground(play.find.at))
		_figure.rotation.y = atan2(-toward.x, -toward.z)
		if lift and play.find.has("display"):
			_find_piece = RoundKit.node(self, "Find", "display_turnip_%s" % play.find.display, LinsDisplayView.turnip.bind(Vector3.ZERO, play.find.display))
		elif play.find.has("grit"):
			if cheer:
				_find_piece = RoundKit.node(self, "Star", "grit_star%d" % play.find.grit, GritSieveView.star.bind(play.find.grit))
			else:
				_find_piece = RoundKit.node(self, "Sieve", "grit_pan", GritSieveView.pan)
				_find_piece.scale = Vector3.ONE * 0.72
		elif play.find.has("pollen"):
			_figure.rotation.y = 0
			_find_piece = RoundKit.node(self, "Paddle", "soft_paddle", PollenPuffsView.paddle)
			if play.phase == "carry":
				var load_puff := MeshInstance3D.new()
				load_puff.mesh = PollenPuffsView.cluster(play.find.pollen)
				load_puff.scale *= 0.72 if play.find.pollen else 0.55
				load_puff.position = Vector3(0, 0.24, -0.5)
				_find_piece.add_child(load_puff)
		elif lift and play.find.has("mug"):
			var row := DataManager.get_record(&"mug_cases", play.find.mug)
			_find_piece = MugTraysView.make(self, row, int(row.calls[-1].right) - 1 if cheer else 0)
		elif lift and play.find.has("core"):
			_find_piece = RoundKit.node(self, "Find", "core_prize%d" % play.find.core, CoreHalvesView.prize.bind(play.find.core))
		elif lift and play.find.has("frost"):
			_find_piece = RoundKit.node(self, "Find", "frost_curl_" + play.find.frost, FrostZippersView.curl.bind(Vector3.ZERO, play.find.frost))
		elif lift and play.find.has("dew"):
			_find_piece = RoundKit.node(self, "Find", "dew_bottle", DewTraysView.bottle)
		elif lift and play.find.has("knock"):
			_find_piece = RoundKit.node(self, "Find", "knock_prize%d" % play.find.knock, KnockStonesView.crystal.bind(play.find.knock, Vector3.ZERO))
		elif lift and play.find.has("shape"):
			_find_piece = RoundKit.node(self, "Find", "shape%d" % play.find.shape, OldShapesView.stone.bind(play.find.shape))
			_find_piece.rotation.x = PI / 2
		elif lift:
			var shape: String = Forage.KINDS[play.find.kind].get("shape", play.find.kind)
			_find_piece = RoundKit.node(self, "Find", "forage_" + shape, ForageView._draw_piece.bind(shape))
			_find_piece.scale = Vector3.ONE * 0.64
	var still: bool = GameSettings.reduced_effects()
	var age: float = (Time.get_ticks_msec() - int(play.start)) * 0.001
	var t: float = 1.0 if still else age
	var rise: float = smoothstep(0.16, 0.75 if cheer else 0.55, t) if lift else 0
	var bend: float = (1 - rise) * (smoothstep(0, 0.16, t) if lift else 1.0)
	var sweep: float = 0
	if not still and play.phase in ["brush", "dig", "lucky"]:
		sweep = sin(t * 6.6 * MinigameSettings.speed_factor(play.mode))
	if play.find.has("puff"):
		var squeeze := 0.0 if still else 0.24 * cos(t * 8)
		pose_leg(1, -bend, 0)
		pose_upper(-0.23 * bend, Vector3(-0.44 * bend, 0, 0), Vector3.ONE)
		pose_head(Vector3(-0.14, 0, 0.1))
		for i: int in 2:
			pose_arm(i, 2.3 if cheer else 1.08 + squeeze, 0.24, 0.31)
		return
	if play.find.has("wobble"):
		var lean: float = play.find.lean * (0.22 if still else 0.22 + 0.09 * sin(age * 12))
		pose_upper(0, Vector3(0 if cheer else -0.48, 0, lean), Vector3.ONE)
		pose_head(Vector3(-0.18, 0, -lean))
		for i: int in 2:
			pose_arm(i, 2.4 if cheer else (1.35 if play.phase == "hand" else 1.04), 0.25, lean)
		return
	if play.find.has("wash"):
		var side := int(play.find.reverse)
		var reach := 0.0 if still else maxf(0, sin(t * 4)) * 0.42
		pose_upper(0, Vector3(-0.26 if not cheer else 0, 0, 0), Vector3.ONE)
		pose_head(Vector3(0.18 if _laundry else -0.17, 0, 0.18))
		pose_arm(side, 2.3 if cheer or _laundry else 1.4 + reach, 0.25)
		pose_arm(1 - side, 2.3 if cheer else 0.72, 0.31)
		return
	if play.find.has("pollen"):
		if not still:
			_motion.advance(self, delta, true)
		var tip := 0.0
		if play.phase == "carry" and not still:
			tip = 1.0 - smoothstep(0.65, 1.05, GolfCart.flat(global_position).distance_to(play.find.at))
		pose_arm(1, 2.1 if cheer else 1.2 - tip * 0.32, 0.28, 0.21)
		_find_piece.global_position = _hands[1].global_position
		_find_piece.rotation.x = rise * 0.58 - tip * 0.83
		return
	if play.find.has("dew") and not cheer:
		var tilt := 0.0 if still else sin(t * 3.2) * 0.23
		pose_upper(-0.08, Vector3(-0.34, 0, tilt * 0.45), Vector3.ONE)
		pose_head(Vector3(-0.31, 0, -tilt))
		for side: int in 2:
			pose_arm(side, 1.05 + (tilt if side else -tilt), 0.33, 0.48)
		return
	if play.find.has("asterisk"):
		var beat := t / GoatSteps.beat(play.mode)
		var pulse := 0.0 if still or cheer else sin(PI * fmod(beat, 1.0))
		var move := int(beat) % 3
		var stamp := pulse if move == 0 else 0.0
		var dip := pulse if move == 2 else 0.0
		pose_leg(0, 0.47 * stamp, 0.13 * stamp)
		pose_upper(-0.12 * dip, Vector3(-0.52 * dip, 1.41 * pulse if move == 1 else 0.0, 0), Vector3.ONE)
		pose_head(Vector3(-0.26 * dip, 0, 0.12))
		for side: int in 2:
			pose_arm(side, 2.24 if cheer else 0.38 + 0.52 * pulse, 0.49)
		return
	if play.find.has("grit") and not cheer:
		var rock := 0.0 if still else sin(t * 3.5)
		pose_upper(-0.05, Vector3(-0.24, 0, -0.06 * rock), Vector3.ONE)
		pose_head(Vector3(-0.3, 0, 0))
		for i: int in 2:
			pose_arm(i, 1.12 + (0.14 if i else -0.14) * rock, 0.1, 0.32)
		_find_piece.global_position = _hands[0].global_position.lerp(_hands[1].global_position, 0.5)
		_find_piece.rotation = Vector3(0, _figure.rotation.y, rock * 0.18)
		return
	if play.find.has("radio"):
		var twist := 0.0 if still or cheer else sin(t * 4)
		pose_upper(0, Vector3(0 if cheer else -0.18, 0, 0), Vector3.ONE)
		pose_head(Vector3(0.18 if cheer else -0.13, 0, 0.17))
		pose_arm(0, 0.28 if cheer else 1.03, 0.38, 1.12 if not cheer else 0)
		pose_arm(1, 2.48 if cheer else 1.24, 0.23 + 0.12 * twist, 0.25 + 0.21 * twist)
		return
	if kneel:
		var twist := 0.0 if still else sin(t * 5)
		bend = 0.0 if cheer else 1.0
		pose_leg(1, -1.1 * bend, 0)
		pose_upper(-0.25 * bend, Vector3(-0.53 * bend, 0, 0), Vector3.ONE)
		pose_head(Vector3(-0.25, 0, 0.12))
		pose_arm(0, 0.67 * bend, 0.25)
		pose_arm(1, 2.18 if cheer else 1.18 + 0.21 * twist, 0.19, 0.42 + 0.3 * twist)
		return
	if play.find.has("core") and not cheer and not still:
		sweep = sin(t * 4)
	if play.find.has("shape") or play.find.has("knock") or play.find.has("core") or play.find.has("frost"):
		pose_leg(1, -1.2 * bend, 0)
	pose_upper(0.1 * rise - 0.15 * bend, Vector3(-0.68 * bend, sweep * 0.23, 0), Vector3.ONE)
	pose_head(Vector3(-0.24 * bend + 0.3 * rise, 0, 0.1 * rise))
	for side: int in 2:
		var tap := maxf(0, sin(age * 7)) * 0.54 if side == 1 and play.phase == "tap" and not still else 0.0
		if side == 1 and play.phase == "peel":
			tap = 0.4 if still else 0.4 + 0.38 * sin(age * 3)
		pose_arm(side, tap + 0.94 * bend + (2.48 if cheer else 1.12) * rise, 0.33 + 0.24 * sweep, 0.28, 0)
	if lift:
		var hand: Vector3 = _hands[1].global_position
		var goal: Vector3 = hand + Vector3.UP * (0.36 if cheer else 0.05)
		_find_piece.global_position = ForageView._ground(play.find.at).lerp(goal, rise) + Vector3.UP * sin(PI * rise) * 0.65
		_find_piece.rotation.y = TAU * rise if cheer and not still else 0
		if play.find.has("display") and not cheer:
			_find_piece.rotation.z = 0.0 if still else sin(t * 3.0) * 0.64
		if play.find.has("mug"):
			_find_piece.rotation.y += 0.8
			_find_piece.rotation.x = 0.0 if still or cheer else -0.8 * (1 - cos(t * 2.5))

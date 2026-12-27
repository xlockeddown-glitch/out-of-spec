class_name WellSite
extends Node3D
## The drill rig on the Marmalade Patch seam (slice 384): its base plate, the rig, the pipes,
## the well gauge with a needle that follows the dial, and the wellhead cap when done. The
## rules are WellRig's; this only stands them up and says what E does there. Missing art
## falls back to boxes (ClaimPatch.model). Sizes, colours and timings are [PLACEHOLDER].

const RIG_SIZE := Vector3(3.0, 3.4, 3.0)
const PIPE_SIZE := Vector3(0.3, 1.0, 0.3)
const GAUGE_SIZE := Vector3(0.8, 1.5, 0.5)
const SOLID_SIZE := Vector3(1.6, 3.0, 1.6)
const PLATE_SIZE := Vector3(3.6, 0.12, 3.6)
## The gauge stands beside the rig; its dial face is centred here on the gauge, facing -Z.
const GAUGE_AT := Vector3(2.3, 0.0, -0.6)
const DIAL_AT := Vector3(0.0, 1.1, -0.2)
const NEEDLE_SIZE := Vector3(0.2, 0.025, 0.02)
## The string sinks into the well as it grows: its top stands this high with no pipe, and this much
## higher with each. All three on end would run through the derrick's crown.
const STRING_M: float = 0.6
const STRING_STEP_M: float = 0.3
## How far the bit rod drops for a section drilled but not piped.
const ROD_DROP_M: float = 0.3
## The rod from its top down: a six-sided kelly, a grip with a bar through it that shows the rod turn
## and drop, and a stem that fits the pipes' bore. The grip stays between the pipes' top and the
## derrick's tie, in every state. Each piece: radius, length, sides, middle, colour.
const ROD_Y: float = 1.61
const ROD_PIECES: Dictionary[String, Array] = {
	"Kelly": [0.1, 1.24, 6, 0.62, STEEL], "Grip": [0.14, 0.12, 16, 0.0, ORANGE],
	"Bar": [0.04, 0.46, 10, 0.0, STEEL], "Stem": [0.05, 1.2, 10, -0.6, STEEL] }
## A rig not bolted down leans a little.
const LOOSE_TILT_DEG: float = 4.0
const SPRAY_S: float = 1.2
## A crewed section under way: the rod sinks half as far as a drilled one and turns this fast.
const ROD_TURN_RAD_S: float = 6.0
const RING_S: float = 1.6
const ORANGE := Color("#e8891c")
const MUD := Color("#3a2414")
const STEEL := Color("#8a8f94")
const PLATE := Color("#5b5248")

var _root: Node3D
var _plate: MeshInstance3D
var _rig: Node3D
var _bolts: Node3D
var _pipes: Array[Node3D] = []
var _rod: Node3D
## The derrick's own drill string: its auger works with the rod, and its still rod shows only at rest.
var _auger: Node3D
var _still_rod: Node3D
var _cap: MeshInstance3D
var _gauge: Node3D
var _needle: Node3D
var _solid: StaticBody3D
## Tries seen at the last refresh (-1 before the first), so only a new push sprays.
var _seen_tries: int = -1


static func build() -> WellSite:
	var site := WellSite.new()
	site.name = "WellSite"
	site._root = Node3D.new()
	site._root.name = "Rig"
	site._root.rotation.y = ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG)
	site.add_child(site._root)
	site._plate = TunnelLook.part(TunnelLook.box(PLATE_SIZE), Vector3(0, PLATE_SIZE.y * 0.5, 0), TunnelLook.flat_mat(PLATE))
	site._plate.name = "BasePlate"
	site._root.add_child(site._plate)
	site._rig = Node3D.new()
	site._rig.name = "Derrick"
	site._rig.position.y = PLATE_SIZE.y
	site._root.add_child(site._rig)
	var derrick: Node3D = ClaimPatch.model(site._rig, "well_rig", 0.05, RIG_SIZE)
	site._auger = derrick.find_child("bit", true, false) as Node3D
	site._still_rod = derrick.find_child("rod", true, false) as Node3D
	site._bolts = Node3D.new()
	site._bolts.name = "Bolts"
	site._root.add_child(site._bolts)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := Vector3(corner.x * 1.5, PLATE_SIZE.y + 0.08, corner.y * 1.5)
		site._bolts.add_child(TunnelLook.part(TunnelLook.cylinder(0.08, 0.16), at, TunnelLook.flat_mat(STEEL)))
	for i: int in 3:
		var pipe := Node3D.new()
		pipe.name = "Pipe%d" % i
		ClaimPatch.model(pipe, "well_pipe", 0.05, PIPE_SIZE)
		site._root.add_child(pipe)
		site._pipes.append(pipe)
	site._rod = Node3D.new()
	site._rod.name = "BitRod"
	site._rod.position.y = ROD_Y
	for key: String in ROD_PIECES:
		var row: Array = ROD_PIECES[key]
		var tube := TunnelLook.cylinder(row[0], row[1])
		tube.radial_segments = row[2]
		tube.rings = 0
		var piece := TunnelLook.part(tube, Vector3(0, row[3], 0), TunnelLook.flat_mat(row[4]))
		piece.name = key
		if key == "Bar":
			piece.rotation.x = PI * 0.5
		site._rod.add_child(piece)
	site._root.add_child(site._rod)
	site._cap = TunnelLook.part(TunnelLook.cylinder(0.35, 0.5), Vector3(0, PLATE_SIZE.y + 0.25, 0), TunnelLook.flat_mat(ORANGE))
	site._cap.name = "Wellhead"
	site._root.add_child(site._cap)
	site._gauge = Node3D.new()
	site._gauge.name = "WellGauge"
	site._gauge.position = GAUGE_AT
	site._root.add_child(site._gauge)
	ClaimPatch.model(site._gauge, "well_gauge", 0.05, GAUGE_SIZE)
	# The pivot turns to face -Z, so its +X is the viewer's right and +Y is up.
	site._needle = Node3D.new()
	site._needle.name = "Needle"
	site._needle.position = DIAL_AT + Vector3(0, 0, -0.03)
	site._needle.rotation.y = PI
	site._gauge.add_child(site._needle)
	var stick := TunnelLook.part(TunnelLook.box(NEEDLE_SIZE), Vector3(NEEDLE_SIZE.x * 0.5, 0, 0), TunnelLook.flat_mat(Color("#943e2b")))
	stick.name = "NeedleStick"
	site._needle.add_child(stick)
	site.visible = false
	site.set_process(false)
	return site


func _process(delta: float) -> void:
	if GameClock.paused or GameSettings.reduced_effects():
		return
	_rod.rotation.y = wrapf(_rod.rotation.y + ROD_TURN_RAD_S * delta, 0.0, TAU)
	if _auger != null:
		_auger.rotation.y = _rod.rotation.y


## How high the top of a string of `pipes` stands.
static func string_top(pipes: int) -> float:
	return STRING_M + STRING_STEP_M * pipes


func _ready() -> void:
	GameState.well_changed.connect(_on_changed)
	GameState.marmalade_changed.connect(_on_changed)
	GameState.claim_changed.connect(_on_changed)
	_on_changed()


func _on_changed() -> void:
	refresh(GameState.well_state, GameState.claim_state, GameState.well_crew)
	if not GameState.marmalade_state.is_empty():
		_needle.rotation.z = needle_roll(GameState.marmalade_state.dial)


## The needle's roll for a dial reading: the screen angle as seen from in front of the face.
static func needle_roll(dial: float) -> float:
	return -PressureDial.angle_for(dial)


func refresh(state: Dictionary, _claim_state: Dictionary = {}, crew: Dictionary = {}) -> void:
	var rig: bool = WellRig.has_rig(state)
	visible = rig
	var run: bool = rig and bool(crew.get("run", false))
	set_process(run)
	if not run:
		_rod.rotation.y = 0.0
	if not rig:
		_seen_tries = -1
		if is_instance_valid(_solid):
			_solid.free()
		return
	var site := Vector2(float(state.site[0]), float(state.site[1]))
	position = ClaimPatch.ground(site)
	var stage: String = str(state.stage)
	var done: bool = stage == "done"
	_bolts.visible = stage != "set"
	_rig.rotation.x = deg_to_rad(LOOSE_TILT_DEG) if stage == "set" else 0.0
	_rig.visible = not done
	_cap.visible = done
	var pipes: int = int(state.pipes)
	for i: int in _pipes.size():
		_pipes[i].visible = i < pipes and not done
		_pipes[i].position.y = string_top(pipes) + (i - pipes) * PIPE_SIZE.y
	_rod.visible = not done and stage != "set"
	var drop: float = ROD_DROP_M if int(state.depth) > pipes else ROD_DROP_M * 0.5 if run else 0.0
	_rod.position.y = ROD_Y - drop
	if _still_rod != null:
		_still_rod.visible = not _rod.visible
	if _auger != null:
		_auger.visible = pipes == 0  # Later it is down the pipes.
		_auger.position.y = -drop / 0.05
		_auger.rotation.y = _rod.rotation.y
	_needle.rotation.z = needle_roll(float(crew.dial) if run else float(state.dial))
	# The derrick is the solid: it goes when the rig is done (the derrick is hidden) and returns with it.
	if done and is_instance_valid(_solid):
		_solid.free()
	elif not done and not is_instance_valid(_solid):
		_solid = ClaimPatch.solid(_root, SOLID_SIZE)
		_solid.name = "RigSolid"
	var tries: int = int(state.tries)
	if _seen_tries >= 0 and tries > _seen_tries:
		var last: String = str(state.last)
		if last.begins_with("burp"):
			_spray()
		elif last in ["crack", "ruined"]:
			_mud_ring()
	_seen_tries = tries


## A short orange fountain from the hole.
func _spray() -> void:
	var jet := TunnelLook.part(TunnelLook.cylinder(0.25, 0.2), Vector3(0, 0.3, 0), TunnelLook.flat_mat(ORANGE))
	jet.name = "Burp"
	_root.add_child(jet)
	if not is_inside_tree():
		return
	var tween := create_tween()
	tween.tween_property(jet, "scale", Vector3(1.6, 18.0, 1.6), SPRAY_S * 0.4)
	tween.tween_property(jet, "scale", Vector3(0.2, 0.1, 0.2), SPRAY_S * 0.6)
	tween.tween_callback(jet.queue_free)


## A dark ring of mud round the hole that sinks away.
func _mud_ring() -> void:
	var ring := TunnelLook.part(TunnelLook.cylinder(1.2, 0.05), Vector3(0, PLATE_SIZE.y + 0.03, 0), TunnelLook.flat_mat(MUD))
	ring.name = "MudRing"
	_root.add_child(ring)
	if not is_inside_tree():
		return
	var tween := create_tween()
	tween.tween_property(ring, "position:y", -0.4, RING_S)
	tween.tween_callback(ring.queue_free)


# --- What E does here, on foot -------------------------------------------------

## The use on foot at `at`: { well, at, verb } (at is a Vector2), or {}. "setup" by the staked
## seam before there is a rig; "rig" by a rig that is not done.
static func use_at(state: Dictionary, at: Vector2, claim_state: Dictionary = {}) -> Dictionary:
	if not WellRig.has_rig(state):
		if not ClaimCase.is_good(claim_state):
			return {}
		var seam := Vector2(float(claim_state.stake.seam[0]), float(claim_state.stake.seam[1]))
		if at.distance_to(seam) > WellRig.REACH_M:
			return {}
		return { "well": "setup", "at": seam, "verb": WellRig.line("verb_setup") }
	if str(state.stage) == "done":
		return {}
	var site := Vector2(float(state.site[0]), float(state.site[1]))
	if at.distance_to(site) > WellRig.REACH_M:
		return {}
	return { "well": "rig", "at": site, "verb": WellRig.line("verb_rig") }

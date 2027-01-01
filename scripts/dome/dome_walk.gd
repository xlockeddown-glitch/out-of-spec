class_name DomeWalk
extends Node3D
## A flat floor in this view only. The outdoor Walker reports positions and steps off
## vehicles, so share its body dimensions, pace and clothes, never its physics tick.

signal measured

const ARRIVAL := Vector3(0, 0, -2.75)
const FLOOR := Rect2(-6.85, -3.85, 13.7, 9.85)
const FOLLOW: float = 7.0
## The arch leans in: at the shoulders its ribs stand 6.4 m from the middle, and the pack
## reaches 0.8 m from the feet whichever way the walker turns.
const WALL_X: float = 5.55
## The grid that finds a free spot, m.
const CELL: float = 0.15
## The lens in the back of the room, and how much it rises and tips down as the walker comes to
## the front, so the picture ends at the shell and not in the grey around it.
const LENS_TALL_M: float = 4.2
const LENS_RISE_M: float = 0.9
const LENS_BACK_M: float = 2.0
const LENS_NEAREST_Z: float = 7.35
const LENS_PITCH: float = -25.0
const LENS_TIP: float = -23.0
const TIP_FROM_Z: float = -0.5
const TIP_TO_Z: float = 4.5
## The lens goes sideways with this share of the walker's way, and further only to keep the
## walker inside this share of the picture.
const LENS_SIDE: float = 0.2
const LENS_KEEP: float = 0.88
const HALF_BODY_M: float = 0.45
const HEAD_M: float = 2.0
## How far a boot comes to the lens in a stride, and the share of the picture's height that it keeps.
const TOE_M: float = 0.6
const LENS_LOW: float = 0.98
## The old hygrometer panel counts as this much closer, so the sets shelf above it does not take its place, m [PLACEHOLDER].
const PANEL_FORWARD_M: float = 0.5
var model := WalkerModel.new(GameState.local_player_id)
var friends: Dictionary[String, WalkerModel] = {}
var waves: PingMarkers
var _listener := Node3D.new()
var camera: Camera3D
var closeup: TankCloseup
var facing := Vector2.DOWN
var _pending: bool = false
var _rest: bool = true
## The floor may have changed: see once whether there is still a way out from here.
var _check_floor: bool = true
var hint_left: float = 0.0
var _low_parts: Array[Rect2] = []
var _solids: Dictionary[Node3D, Rect2] = {}
var _cover: Dictionary[GeometryInstance3D, AABB] = {}
var _faded: Dictionary[GeometryInstance3D, float] = {}


func _ready() -> void:
	name = "DomeWalk"
	camera = get_parent().get_node("Camera3D")
	closeup = get_parent().get_node("TankCloseup")
	add_child(model)
	_listener.top_level = true
	_listener.position = Vector3(GameState.DOME_LISTENER.x, 0, GameState.DOME_LISTENER.y)
	add_child(_listener)
	waves = PingMarkers.make(ZonePresence.DOME, 0, camera, _waving)
	add_child(waves)
	# The dome already handles the wave key and has no ground pings.
	waves.set_process_unhandled_input(false)
	GameState.loadouts_changed.connect(_dress)
	GameState.skill_leveled.connect(_retag.unbind(3))
	CoopSession.player_joined.connect(_retag.unbind(1))
	CoopSession.player_left.connect(_retag.unbind(1))
	GameState.farm_loaded.connect(_arrive)
	# Keep hearing pause even when the rest of the scene stops.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The room projects the station name and the verb onto this frame's view.
	process_priority = get_parent().process_priority - 1
	model.process_mode = Node.PROCESS_MODE_PAUSABLE
	_measure()
	get_tree().node_removed.connect(_forget)
	get_parent().get_node("LabFloor").child_entered_tree.connect(_changed)
	get_parent().get_node("CertificateWall").child_entered_tree.connect(_changed)
	_arrive()
	_stations()
	if GameSettings.first_dome_visit(GameState.local_player_id):
		hint_left = 7.0


func _exit_tree() -> void:
	CoopWalkers.dome_left()


func _changed(_node: Node) -> void:
	if not _pending:
		_pending = true
		_measure.call_deferred()


func _forget(node: Node) -> void:
	if node is Label3D:
		_cards.erase(node)
	if node is GeometryInstance3D:
		_solids.erase(node)
		_cover.erase(node)
		_faded.erase(node)
	if node is Clickable:
		stations.erase(node)
		_marks.erase(node)
		if node == target:
			target = null
		if node == named:
			named = null


func _dress() -> void:
	dress(model, GameState.local_player_id)
	_retag()


func dress(actor: WalkerModel, who: String) -> void:
	actor.dress_suit(who)
	actor.set_loadout(GameState.loadout_of(who)["parts"])
	actor.set_coat_color(GameState.lab_coat_color(who))
	if who != GameState.local_player_id:
		actor.set_name_tag(Cosmetics.name_tag_text(GameState, who), true)
		# Finish lifting the tag before the room checks it against the sign.
		actor._name_tag.process_priority = process_priority


func _retag() -> void:
	for who: String in friends:
		dress(friends[who], who)


func _waving(who: String) -> Node3D:
	if GameState.place_of(who) != ZonePresence.DOME:
		return null
	if who == GameState.local_player_id:
		return model
	return friends[who] if friends.has(who) else _listener


func _drop_friend(who: String) -> void:
	friends[who].hide()
	friends[who].queue_free()
	friends.erase(who)


## Whether this player sits with an animal in this room. The others are greeted out on the farm.
func seated(who: String) -> bool:
	var moment: PetMoment = CoopWalkers.pet_poses.get(who)
	return moment != null and GameState.place_of(who) == ZonePresence.DOME \
		and (not moment.courting() or moment.species == "cobalt_sentinel")


## A friend's one figure in the room. A pet visit also needs it when no step has come,
## as from someone who looks into the house.
func friend(who: String) -> WalkerModel:
	if not friends.has(who):
		var actor := WalkerModel.new(who)
		actor.top_level = true
		actor.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(actor)
		friends[who] = actor
		dress(actor, who)
	return friends[who]


## Top-level children travel independently of this walker. They have no body,
## click shape or station, and _measure skips this whole branch.
func _show_friends(delta: float) -> void:
	waves.visible = camera.current and not closeup.is_away()
	if friends.is_empty() and CoopWalkers.in_dome.is_empty():
		return
	for who: String in friends.keys():
		if who == GameState.local_player_id or GameState.place_of(who) != ZonePresence.DOME \
				or not (CoopWalkers.in_dome.has(who) or seated(who)):
			_drop_friend(who)
	for who: String in CoopWalkers.in_dome:
		if who == GameState.local_player_id or GameState.place_of(who) != ZonePresence.DOME:
			continue
		var pose: Array = CoopWalkers.in_dome[who].pose
		var at: Vector3 = CoopWalkers.spot(pose)
		var known: bool = friends.has(who)
		var actor: WalkerModel = friend(who)
		if not known:
			actor.position = at
			actor.rotation.y = pose[3]
		actor.visible = waves.visible
		# The pet visit seats this same figure. Ease back from the tank even
		# when the last walking pose was at the far end of the room.
		if CoopWalkers.pet_poses.has(who):
			continue
		var share: float = 1.0 - exp(-FarmWalkers.SMOOTH_PER_S * delta)
		var next: Vector3 = actor.position.lerp(at, share)
		actor.position = actor.position.move_toward(next, Walker.RADIUS_M)
		actor.rotation.y = lerp_angle(actor.rotation.y, pose[3], share)
		actor.speed_mps = pose[4]


## Use the final projected sign and verb, including their shifts around the card.
func clear_station_name(prompt: VerbPrompt) -> void:
	if friends.is_empty():
		return
	var taken: Rect2 = sign.box_on(camera) if sign.visible else Rect2()
	if prompt.visible:
		taken = taken.merge(prompt.get_global_rect()) if sign.visible else prompt.get_global_rect()
	for actor: WalkerModel in friends.values():
		var tag: NameTag = actor._name_tag
		var at: Vector3 = tag.global_position
		var per_m: float = get_viewport().get_visible_rect().size.y / ZoomLabel.view_height_m(camera, at)
		var size: Vector2 = Vector2(tag.get_aabb().size.x, NameTag.ROW_M) * per_m
		var box := Rect2(camera.unproject_position(at) - size * 0.5, size)
		tag.visible = not taken.intersects(box.grow(6.0))


func _arrive() -> void:
	for who: String in friends.keys():
		_drop_friend(who)
	position = ARRIVAL
	facing = Vector2.DOWN
	model.rotation.y = PI
	_rest = true
	_check_floor = true
	mouse = false
	_mouse_travel = 0.0
	_dress()
	follow(0.0)


## Read the actual drawn bases once. A hidden stand comes back at the same place
## when its spider comes home. Nothing here participates in mouse or NPC physics.
func _measure() -> void:
	_pending = false
	_check_floor = true
	_restore()
	_solids.clear()
	_low_parts.clear()
	_cover.clear()
	for child: Node in get_parent().get_children():
		var root: Node = child
		if root == self or not root is Node3D or root is NpcView or root is WalkerModel:
			continue
		if root is HouseWing:
			root = root.get_node("HouseDoor")
		if root.name == &"Room":
			root = root.get_node("RoomModel/AirlockArt") if root.has_node("RoomModel/AirlockArt") else get_parent().get_node("Airlock")
		var parts: Array[Node] = root.find_children("*", "GeometryInstance3D", true, false)
		if root is GeometryInstance3D:
			parts.append(root)
		for node: Node in parts:
			var part := node as GeometryInstance3D
			if part.layers == 0 or part.is_queued_for_deletion() or part is Label3D:
				continue
			if root is TransferSpot and not (root as TransferSpot)._tray.is_ancestor_of(part):
				continue
			var box: AABB = part.global_transform * part.get_aabb()
			if part is CSGBox3D:
				var size_m: Vector3 = (part as CSGBox3D).size
				box = part.global_transform * AABB(-size_m / 2.0, size_m)
			if box.size.x > FLOOR.size.x or box.end.y < 0.1:
				continue
			if box.position.y < 1.0:
				_low_parts.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
			if box.end.y > 1.1 and box.size.length() > 0.2:
				_cover[part] = box.grow(0.16)
			if box.position.y < 0.35 and box.size.y > 0.1:
				_solids[part] = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
				if not part.visibility_changed.is_connected(_floor_changed):
					part.visibility_changed.connect(_floor_changed)
	measured.emit()


func _floor_changed() -> void:
	_check_floor = true


func clear_at(at: Vector2, radius: float = Walker.RADIUS_M) -> bool:
	if absf(at.x) > WALL_X or not FLOOR.grow(-radius).has_point(at):
		return false
	for part: Node3D in _solids:
		if is_instance_valid(part) and part.is_visible_in_tree():
			var box: Rect2 = _solids[part]
			if at.distance_squared_to(at.clamp(box.position, box.end)) < radius * radius:
				return false
	return true


func blocked() -> bool:
	return not camera.current or closeup.is_away() or PlaytestNotes.is_typing() or RoverController.input_blocked \
		or VerbPrompt.screen_held(get_tree()) or SceneSwitcher.is_airlock_pending() or FastTravel.pending


func _physics_process(delta: float) -> void:
	_step(delta)
	if camera.current:
		CoopWalkers.dome_moved(position, model.rotation.y, model.speed_mps)
	else:
		CoopWalkers.dome_left()


func _step(delta: float) -> void:
	model.speed_mps = 0.0
	if blocked():
		_rest = true
		return
	var keys: Vector2 = Pads.walk_axes()
	if _rest:
		_rest = not keys.is_zero_approx()
		return
	var to: Vector3 = Walker.heading(keys, camera.global_basis)
	var here := Vector2(position.x, position.z)
	# A cabinet, crate or tank can appear where we were standing, or shut us in.
	var clear: bool = clear_at(here)
	if _check_floor or not clear:
		_check_floor = false
		var spot: Vector2 = _free_spot(here)
		if not clear or _shut_off(here, spot):
			here = spot
	if to != Vector3.ZERO:
		mouse = false
		_mouse_travel = 0.0
		facing = Vector2(to.x, to.z).normalized()
		model.rotation.y = atan2(-to.x, -to.z)
		var speed: float = Walker.speed_for(Pads.running()) * MealBuffs.factor(MealBuffs.MOVE_SPEED, GameState.local_player_id)
		var step := Vector2(to.x, to.z) * speed * delta
		var count: int = maxi(1, ceili(step.length() / 0.1))
		for i: int in count:
			for along: Vector2 in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
				var next: Vector2 = here + along / count
				if clear_at(next):
					here = next
		model.speed_mps = here.distance_to(Vector2(position.x, position.z)) / delta
	position = Vector3(here.x, 0.0, here.y)


func room_cells() -> Array[Vector2i]:
	var free: Dictionary[Vector2i, bool] = {}
	var size_cells := Vector2i((FLOOR.size / CELL).floor())
	var room_floor: Rect2 = FLOOR.grow(-Walker.RADIUS_M)
	for x: int in size_cells.x + 1:
		for y: int in size_cells.y + 1:
			var at: Vector2 = FLOOR.position + Vector2(x, y) * CELL
			if absf(at.x) <= WALL_X and room_floor.has_point(at):
				free[Vector2i(x, y)] = true
	# As clear_at, but each thing only asks the cells around it: this is one frame's work.
	for part: Node3D in _solids:
		if not is_instance_valid(part) or not part.is_visible_in_tree():
			continue
		var box: Rect2 = _solids[part]
		var near: Rect2 = box.grow(Walker.RADIUS_M)
		var first := Vector2i(((near.position - FLOOR.position) / CELL).floor())
		var last := Vector2i(((near.end - FLOOR.position) / CELL).ceil())
		for x: int in range(maxi(first.x, 0), mini(last.x, size_cells.x) + 1):
			for y: int in range(maxi(first.y, 0), mini(last.y, size_cells.y) + 1):
				var at: Vector2 = FLOOR.position + Vector2(x, y) * CELL
				if at.distance_squared_to(at.clamp(box.position, box.end)) < Walker.RADIUS_M * Walker.RADIUS_M:
					free.erase(Vector2i(x, y))
	var room: Array[Vector2i] = []
	while not free.is_empty():
		var part: Array[Vector2i] = _joined(free.keys()[0], free)
		if part.size() > room.size():
			room = part
	return room


## The nearest spot to `here` on the widest floor one can walk. Never a pocket behind the furniture.
func _free_spot(here: Vector2) -> Vector2:
	var room := room_cells()
	var best: Vector2 = here
	var far: float = INF
	for cell: Vector2i in room:
		var spot: Vector2 = FLOOR.position + Vector2(cell) * CELL
		if spot.distance_squared_to(here) < far:
			far = spot.distance_squared_to(here)
			best = spot
	return best


## True when no way leads from one clear spot to the other, however narrow. Exact, where the cells of
## _free_spot miss a gap that is just wide enough. The walker's middle stays RADIUS_M from every
## thing, so two things closer than twice that are one barrier. A barrier shuts a spot off when it
## closes a ring with one of the spots inside: a line round the ring then crosses the ray up
## from that spot an odd number of times.
func _shut_off(here: Vector2, there: Vector2) -> bool:
	const FAR: float = 100.0
	var edge: float = WALL_X + Walker.RADIUS_M
	var things: Array[Rect2] = [
		Rect2(-FAR, -FAR, FAR - edge, FAR * 2.0), Rect2(edge, -FAR, FAR - edge, FAR * 2.0),
		Rect2(-FAR, -FAR, FAR * 2.0, FAR + FLOOR.position.y), Rect2(-FAR, FLOOR.end.y, FAR * 2.0, FAR)]
	for part: Node3D in _solids:
		if is_instance_valid(part) and part.is_visible_in_tree():
			things.append(_solids[part])
	# For each thing reached: whether the line to it has crossed an odd number of times.
	var odd: Dictionary[int, bool] = {}
	for start: int in things.size():
		if odd.has(start):
			continue
		odd[start] = false
		var line: Array[int] = [start]
		for i: int in line:
			var a: Rect2 = things[i]
			for j: int in things.size():
				var b: Rect2 = things[j]
				var low: Vector2 = a.position.max(b.position)
				var high: Vector2 = a.end.min(b.end)
				# Touching is not closed: clear_at lets the walker through.
				if j == i or (low - high).max(Vector2.ZERO).length() > Walker.RADIUS_M * 2.0 - 0.001:
					continue
				var between: Vector2 = (low + high) / 2.0
				var now: bool = odd[i]
				for spot: Vector2 in [here, there]:
					now = now != (_crosses(spot, a.get_center(), between) != _crosses(spot, between, b.get_center()))
				if not odd.has(j):
					odd[j] = now
					line.append(j)
				elif odd[j] != now:
					return true
	return false


## Whether the line from `a` to `b` crosses the ray that goes up from `spot`.
static func _crosses(spot: Vector2, a: Vector2, b: Vector2) -> bool:
	return (a.x > spot.x) != (b.x > spot.x) and lerpf(a.y, b.y, (spot.x - a.x) / (b.x - a.x)) > spot.y


## Takes out of `free` every cell that can be walked to from `start`.
static func _joined(start: Vector2i, free: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	var room: Array[Vector2i] = []
	if free.erase(start):
		room.append(start)
	for cell: Vector2i in room:
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if free.erase(cell + step):
				room.append(cell + step)
	return room


func _process(delta: float) -> void:
	if get_tree().paused:
		sign.hide()
		_rest = true
		return
	if not blocked():
		hint_left = maxf(0.0, hint_left - delta)
	_attention(delta)
	var tank: Clickable = closeup.tank_shown()
	if tank != _reading:
		_reading = tank
		for line: Label3D in _cards:
			line.layers = 1 if tank != null and line.get_parent() == tank.get_parent() else 0
	model.visible = not closeup.is_away() and not CoopWalkers.pet_poses.has(GameState.local_player_id)
	follow(delta)
	_show_friends(delta)


func follow(delta: float) -> void:
	if closeup.is_away() or not camera.current:
		_restore()
		return
	# Look through the open end of the arch.
	var tip: float = clampf(inverse_lerp(TIP_FROM_Z, TIP_TO_Z, position.z), 0.0, 1.0)
	var pitch: float = deg_to_rad(LENS_PITCH + LENS_TIP * tip)
	var goal := Vector3(0.0, LENS_TALL_M + LENS_RISE_M * tip, maxf(LENS_NEAREST_Z, position.z + LENS_BACK_M))
	# How far the walker's head is in front of the lens, and half the picture's width there.
	var ahead: float = (goal.z - position.z) * cos(pitch) - (goal.y - HEAD_M) * sin(pitch)
	var picture: Vector2 = get_viewport().get_visible_rect().size
	var half: float = tan(deg_to_rad(camera.fov) / 2.0) * picture.aspect() * ahead
	goal.x = signf(position.x) * maxf(absf(position.x) * LENS_SIDE, absf(position.x) + HALF_BODY_M - LENS_KEEP * half)
	var weight: float = 1.0 if delta == 0.0 or GameSettings.reduced_effects() else 1.0 - exp(-FOLLOW * delta)
	camera.position = camera.position.lerp(goal, weight)
	# A lens at rest keeps its transform to the last digit.
	if absf(angle_difference(camera.rotation.x, pitch)) > 0.00001:
		camera.rotation.x = lerp_angle(camera.rotation.x, pitch, weight)
	_keep_walker_in(goal, pitch)
	var head: Vector3 = global_position + Vector3.UP * 1.38
	for part: GeometryInstance3D in _cover:
		if not is_instance_valid(part):
			continue
		var box: AABB = _cover[part]
		if box.intersects_segment(head, camera.global_position) and part.is_visible_in_tree():
			if not _faded.has(part):
				_faded[part] = part.transparency
				part.transparency = 0.84
		elif _faded.has(part):
			part.transparency = _faded[part]
			_faded.erase(part)


## The lens lags behind a walker who comes to the front, and would cut off the feet. Then it goes
## just as much further to its goal as brings the whole walker into the picture.
func _keep_walker_in(goal: Vector3, pitch: float) -> void:
	var from: Vector3 = camera.position
	var tilt: float = camera.rotation.x
	if _in_picture(from, tilt):
		return
	var short: float = 0.0
	var enough: float = 1.0
	for i: int in 10:
		var share: float = (short + enough) / 2.0
		if _in_picture(from.lerp(goal, share), lerp_angle(tilt, pitch, share)):
			enough = share
		else:
			short = share
	camera.position = from.lerp(goal, enough)
	camera.rotation.x = lerp_angle(tilt, pitch, enough)


## Whether a lens at `from` sees the walker from the boots to the head.
func _in_picture(from: Vector3, tilt: float) -> bool:
	var lens := Transform3D(Basis(Vector3.RIGHT, tilt), from)
	var tall: float = tan(deg_to_rad(camera.fov) / 2.0)
	var wide: float = tall * get_viewport().get_visible_rect().size.aspect()
	for side: float in [-HALF_BODY_M, HALF_BODY_M]:
		for spot: Vector3 in [Vector3(side, 0.0, TOE_M), Vector3(side, HEAD_M, 0.0)]:
			var at: Vector3 = (position + spot) * lens
			if at.z >= 0.0 or at.y > -at.z * tall or at.y < at.z * tall * LENS_LOW or absf(at.x) > -at.z * wide:
				return false
	return true


func _restore() -> void:
	for part: GeometryInstance3D in _faded:
		if is_instance_valid(part):
			part.transparency = _faded[part]
	_faded.clear()


# --- One name above the action ------------------------------------------------

var stations: Array[Clickable] = []
var sign := ZoomLabel.new()
var target: Clickable
## What the sign names, and what the action key uses.
var named: Clickable
## The mouse has the sign: it moved DomePadPointer.MOUSE_TAKEOVER_PX in all since the last step or key.
var mouse: bool = false
var _mouse_travel: float = 0.0
var _marks: Dictionary[Clickable, Label3D] = {}
var _mark_wait: float = 0.0
var _cards: Array[Label3D] = []
var _reading: Clickable


func _stations() -> void:
	get_parent().get_node("Kestrel/Label").hide()
	get_parent().get_node("PlanBoard/Sub").hide()
	LabFloor.dress(sign, ScopeTheme.INK)
	sign.hide()
	add_child(sign)
	for node: Node in get_parent().find_children("*", "Clickable", true, false):
		_track(node)
	for node: Node in get_parent().find_children("*", "Label3D", true, false):
		_track(node)
	get_tree().node_added.connect(_track)
	var feeder: FeederBox = get_parent().get_node("FeederBox")
	var board: CorkBoard = get_parent().get_node("CorkBoard")
	_mark(feeder.box_click)
	_mark(feeder.tap_click)
	_mark(get_parent().get_node("TransferSpot").tray_click)
	_mark(board.click, 0.55)
	# The status card already announces this spool. Its click appears with it.
	_mark(get_parent().get_node("%SpoolPickup"), 0.45).show()


func _mark(item: Clickable, height: float = 1.12) -> Label3D:
	var mark := Label3D.new()
	mark.text = "!"
	mark.font_size = 42
	mark.position = Vector3.UP * height
	ZoomLabel.dress(mark, ScopeTheme.AMBER)
	mark.hide()
	item.add_child(mark)
	_marks[item] = mark
	return mark


func _track(node: Node) -> void:
	if not (node is Clickable or node is Label3D) or not get_parent().is_ancestor_of(node):
		return
	if node is Clickable:
		stations.append(node)
	elif node is GuestTanks.CardLine or node.get_parent().get_parent() is ShowTanks:
		# Let the letters fit their boards as the lens moves. Read them up close.
		_cards.append(node)
		(node as Label3D).layers = 0
	elif node != sign and node is ZoomLabel and node.is_in_group(ZoomLabel.GROUP):
		var label := node as Label3D
		label.hide()
		label.visibility_changed.connect(label.hide)


func _attention(delta: float) -> void:
	_mark_wait -= delta
	if _mark_wait > 0.0:
		return
	_mark_wait = FeederBox.LOOK_S
	var feeder: FeederBox = get_parent().get_node("FeederBox")
	_marks[feeder.box_click].visible = not SpiderCare.hungry(GameState).is_empty()
	_marks[feeder.tap_click].visible = SpiderCare.water_is_due(GameState)
	_marks[get_parent().get_node("TransferSpot").tray_click].visible = GameState.transfer_stage in ["draft", "case"]
	var board: CorkBoard = get_parent().get_node("CorkBoard")
	_marks[board.click].visible = GameState.credential_stage == FormC1.POSTED


## Use the center of the first hit shape, including those whose parent is the
## room itself. Stacked shelves and frames have separate rows on the floor.
func point(item: Clickable) -> Vector3:
	var at: Vector3 = closeup.pointer.pick_point(item)
	if item.get_parent() is Terrarium and at.y > 2.5:
		at.z -= (at.y - 3.0) * 0.48
	elif item.get_parent().get_parent() is CertificateWall:
		at.z -= (at.y - 2.25) * 0.75
	elif item.get_parent() is HygrometerPanel:
		at.z += PANEL_FORWARD_M
	return at


## Aiming along a row should pick the thing straight ahead. The small advantage
## for a standing pick keeps two equally close things from trading places.
func nearest(here: Vector2, way: Vector2, keep: Clickable = null) -> Clickable:
	var best: Clickable
	var cost: float = INF
	for item: Clickable in stations:
		if not item.enabled or not item.is_visible_in_tree() or not item.input_ray_pickable:
			continue
		var at: Vector3 = point(item)
		var offset := Vector2(at.x, at.z) - here
		var distance: float = offset.length()
		if distance > WalkArea.REACH_M or way.dot(offset) < distance * 0.9:
			continue
		var score: float = distance + 4.0 * absf(way.cross(offset.normalized()))
		if item == keep:
			score -= 0.04
		if score < cost:
			cost = score
			best = item
	return best


func pick() -> Clickable:
	if blocked():
		_rest = true
		target = null
	else:
		target = nearest(Vector2(position.x, position.z), facing, target)
	return target


func mouse_moved(pixels: float) -> void:
	_mouse_travel += pixels
	if _mouse_travel >= DomePadPointer.MOUSE_TAKEOVER_PX:
		mouse = true


func _usable(item: Clickable) -> bool:
	return item != null and item in stations and item.enabled and item.is_visible_in_tree()


## The station under the mouse, while the mouse has the sign.
func hovered() -> Clickable:
	return Clickable.hovered if mouse and not blocked() and _usable(Clickable.hovered) else null


## The action key: the station named on screen, or null. A click still waiting for this physics
## step is dropped, so one tick never opens two screens.
func use_named() -> Clickable:
	if blocked() or not _usable(named):
		return null
	_mouse_travel = 0.0
	Clickable.hold_clicks()
	return named


func hide_name() -> void:
	named = null
	sign.hide()


func station_name(item: Clickable) -> String:
	if item.name == &"SpoolPickup":
		return "SILK SPOOL"
	if item.name == &"FishTankClick":
		return "FISH TANK"
	if item.name == &"FabricationBench":
		return "FAB"
	if item.name == &"HydroponicTrays":
		return "TRAYS"
	if item.get_parent() is FastTravelConsole:
		return "FAST TRAVEL"
	if item.get_parent() is LoomConsole:
		return "LOOM"
	if item.get_parent() is ChetRadio:
		return "RADIO"
	if item.get_parent() is Terrarium and item.name != &"SpoolPickup" and item.hint != "Empty tank":
		var id: String = (item.get_parent() as Terrarium).species_id
		return SpiderCare.name_of(GameState, id if id != "" else SpiderCare.MAIN).to_upper()
	if item.get_parent() is HygrometerPanel:
		return "WALL HYGROMETER"
	if item.get_parent() is RefractometerStand:
		return "REFRACTOMETER"
	if item.get_parent() is CaratBalanceStand:
		return "CARAT BALANCE"
	if item.get_parent() is SmithStand:
		return (item.get_parent() as SmithStand).sign_words()
	if item.get_parent() is GemWheelStand:
		return GemWheelStand.sign_words()
	if item.get_parent() is GemCaseStand:
		return GemCaseStand.SIGN
	if item.get_parent() is OldStandardsStand:
		return "OLD STANDARDS"
	if item.name == &"TrayClick":
		return item.hint.to_upper()
	var words: String = item.hint.get_slice(":", 0).trim_prefix("Look at the ").trim_prefix("Inspect the ").strip_edges()
	return (words if words != "" else VerbPrompt.verb_of(item)).to_upper()


## `words` broken at the space nearest to their middle, or as they are when there is none.
static func _two_lines(words: String) -> String:
	var middle: int = words.length() / 2
	var at: int = -1
	for i: int in words.length():
		if words[i] == " " and (at < 0 or absi(i - middle) < absi(at - middle)):
			at = i
	return words if at < 0 else words.left(at) + "\n" + words.substr(at + 1)


func show_target(prompt: VerbPrompt, card: Control, silk: Callable) -> void:
	var item: Clickable = hovered()
	if item == null:
		item = target
	named = item
	sign.visible = item != null
	if item == null:
		prompt.clear()
		return
	var at: Vector3 = closeup.pointer.pick_point(item)
	var pixel: Vector2 = camera.unproject_position(at)
	var area: Rect2 = get_viewport().get_visible_rect().grow(-VerbPrompt.EDGE_PX)
	sign.text = station_name(item)
	sign.global_position = camera.project_position(pixel, 4.0)
	sign._fit(camera)
	var half: Vector2 = sign.box_on(camera).size * 0.5
	if PhoneZoom.is_small() and (pixel.x - half.x < area.position.x or pixel.x + half.x > area.end.x):
		# Large words pushed in from the edge of a small screen end up over the next stand. Two lines stay beside it.
		sign.text = _two_lines(sign.text)
		half = sign.box_on(camera).size * 0.5
	var verb: String = silk.call(item)
	prompt.point_at(pixel, verb if verb != "" else VerbPrompt.verb_of(item))
	var below: float = prompt.size.y + 12.0 if prompt.visible else 0.0
	area.end.y -= 96.0 + below
	pixel.y -= VerbPrompt.LIFT_PX + below + half.y
	pixel = pixel.clamp(area.position + half, area.end - half)
	var group := Rect2(pixel - half, 2.0 * half + Vector2.DOWN * below)
	var head: Vector2 = camera.unproject_position(global_position + Vector3.UP * 1.8)
	if group.grow(80.0).has_point(head):
		pixel.y = maxf(area.position.y + half.y, head.y - 64.0 - below - half.y)
		group.position = pixel - half
	var cover: Rect2 = card.get_global_rect().grow(12.0)
	if group.grow(20.0).intersects(cover) or (prompt.visible and Rect2(pixel - Vector2(prompt.size.x / 2.0, 0), prompt.size).intersects(cover)):
		pixel.y = cover.end.y + half.y
	sign.global_position = camera.project_position(pixel, 4.0)
	if prompt.visible:
		prompt.position = Vector2(clampf(pixel.x - prompt.size.x * 0.5, area.position.x, area.end.x - prompt.size.x), pixel.y + half.y + 12.0)

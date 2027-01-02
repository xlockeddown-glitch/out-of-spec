class_name DriftField
extends Node3D
## The day's dusty lumps (DriftFinds) floating around an outpost, and the rack with one of everything this player
## has found. A lump that is grabbed comes up over the walker, the dust flies off, and there it is.
## What the finds of another place look like and do is for a class built from this one (IceBubbleField, TopHatField, MoonFindField).

const Art: GDScript = preload("res://scripts/world/drift_find_models.gd")
const REACH_M: float = 2.3
const RACK_REACH_M: float = 3.0
## How far from the middle they float, and from each other.
const FIELD_M: float = 19.0
const APART_M: float = 5.0
const HEIGHT_M: float = 1.0
const WANDER_M: float = 0.45
## The show, in seconds from the grab: over the walker, the dust off, and into the bag.
const UP_S: float = 0.45
const SHAKE_S: float = 0.95
const KEEP_S: float = 2.9
const DONE_S: float = 3.2
const OVER_M: float = 3.0
const RACK_LOOK_S: float = 0.5
## Something that stands on the ground only gets solid when the walker is this far from its middle, so nobody gets stuck in it.
const ROOM_M: float = 1.1


class Lump:
	var id: String
	var kind: String
	var root: Node3D
	var body: Node3D
	var dust: Node3D
	var find: Node3D
	var shadow: Node3D
	var click: Clickable
	## Only what stands on the ground has one (_add_solid).
	var solid: CollisionShape3D
	var home: Vector3
	## Seconds since it was grabbed here, or below zero while it floats. `mine` from the moment one asks for it.
	var show_s: float = -1.0
	var mine: bool = false
	var gone: bool = false
	var placed: bool = true  # false: today has no free spot for it
	var from: Vector3
	var line: String


var hub: PhobosHub
var place: String
var lumps: Array[Lump] = []
var rack_click: Clickable
var day: int = -1
var _rack: Node3D
var _shown: Array[String] = []
var _life: float = 0.0
var _rack_in: float = 0.0


func _init(in_hub: PhobosHub, of_place: String, rack_at: Vector3) -> void:
	hub = in_hub
	place = of_place
	name = "DriftField"
	_rack = Node3D.new()
	_rack.name = "FindsRack"
	_rack.position = rack_at


## Adds it to its hub, with its rack. The finds come with scatter(), once the hub's trail is laid: the trail goes
## round the rack, and the finds keep off the trail.
func settle(solid_rack: bool = true) -> void:
	hub.add_child(self)
	add_child(_rack)
	_build_rack()
	CuteLook.add_blob_shadow(_rack, Vector2(_rack_wide() * 0.5 + 0.35, 0.6), 0.4)
	if solid_rack:
		_rack.add_child(hub._unseen(hub._part("Solid", Vector3(0, 0.95, 0), Vector3(_rack_wide(), 1.9, 0.6), Color.GRAY, true)))
	_rack.add_child(hub._label(_word("rack_sign"), Vector3(0, 3.5, 0)))
	rack_click = hub._clickable(Clickable.new(), _rack.position + Vector3.UP * 0.6, Vector3(_rack_wide() + 0.1, 3.2, 1.0),
			_word("rack_hint"), _word("rack_verb"), func() -> bool: return pick() == rack_click)
	rack_click.name = "RackClick"
	rack_click.rotation.y = _rack.rotation.y
	rack_click.clicked.connect(_look_at_rack)


func scatter() -> void:
	for i: int in DriftFinds.per_day(place):
		_add_lump(i)
	GameState.belt_finds_changed.connect(refresh)
	GameState.farm_loaded.connect(lay_out)
	lay_out()


func _word(key: String) -> String:
	return DriftFinds.word(key, place)


## How many boxes there are in a row. There are two rows, with one box for each kind.
func _columns() -> int:
	return 5


func _rack_wide() -> float:
	return Art.rack_wide(_columns())


func _build_rack() -> void:
	Art.piece(_rack, "Frame", Art.rack)


## What a find is in until somebody takes it.
func _cover(parent: Node3D, index: int) -> Node3D:
	return Art.piece(parent, "Dust", [Art.dust_round, Art.dust_long, Art.dust_lobes][index % 3])


func _find(parent: Node3D, kind: String) -> Node3D:
	return Art.find(parent, kind)


## Where its middle is, above the ground.
func _height() -> float:
	return HEIGHT_M


func _burst(at: Vector3) -> void:
	Art.puff(self, at)


## Whether one can see what is inside before taking it.
func _clear() -> bool:
	return false


func _add_lump(index: int) -> void:
	var lump := Lump.new()
	lump.id = DriftFinds.find_id(place, index)
	lump.root = Node3D.new()
	lump.root.name = "Lump%d" % index
	lump.root.set_meta(ZoneTrailsOpen.DAILY_META, true)
	add_child(lump.root)
	lump.shadow = CuteLook.add_blob_shadow(lump.root, Vector2(0.5, 0.5), 0.5)
	lump.body = Node3D.new()
	lump.body.name = "Body"
	lump.root.add_child(lump.body)
	lump.dust = _cover(lump.body, index)
	lump.click = hub._clickable(Clickable.new(), Vector3.ZERO, Vector3(1.3, 1.6, 1.3), _word("hint"), _word("verb"),
			_works.bind(lump))
	lump.click.name = "LumpClick%d" % index
	lump.click.clicked.connect(grab.bind(lump))
	lumps.append(lump)


## Not a lambda in _add_lump: one that holds on to `lump` keeps a class built from this one from loading (Godot 4.7).
func _works(lump: Lump) -> bool:
	return pick() == lump.click


## How far from the middle of the place they are.
func _field_m() -> float:
	return FIELD_M


## Says of a spot (world x and z) whether a find may be there.
func free_ground() -> Callable:
	return (hub as BeltHub).free_ground()


## Where the lumps of `on_day` are, with `free` from free_ground().
func spots_on(on_day: int, free: Callable) -> Array[Vector2]:
	return DriftFinds.spots(GameState.world_seed, place, on_day, _field_m(), APART_M, free)


## For a find that stands on the ground: one walks round it, not through it.
func _add_solid(lump: Lump, high_m: float) -> void:
	var solid := StaticBody3D.new()
	solid.name = "Solid"
	lump.solid = CollisionShape3D.new()
	lump.solid.name = "Shape"
	lump.solid.shape = CylinderShape3D.new()
	lump.solid.shape.radius = 0.5
	lump.solid.shape.height = high_m
	lump.solid.position.y = high_m * 0.5
	lump.solid.disabled = true
	solid.add_child(lump.solid)
	lump.root.add_child(solid)


## Solid while it is `whole`, once the walker is out of it.
func _keep_solid(lump: Lump, whole: bool) -> void:
	if lump.solid.disabled == whole and (not whole or hub.walker != null and _distance(lump.home) > ROOM_M):
		lump.solid.set_deferred(&"disabled", not whole)


func _home(at: Vector2) -> Vector3:
	return Vector3(at.x, 0, at.y)


## Puts today's lumps in their places.
func lay_out() -> void:
	day = GameClock.get_day_index()
	var deal := DriftFinds.deal(GameState.world_seed, place, day)
	var spots := spots_on(day, free_ground())
	for i: int in lumps.size():
		var lump := lumps[i]
		lump.kind = deal[i]
		lump.placed = i < spots.size()
		lump.home = _home(spots[i]) if lump.placed else Vector3.ZERO
		lump.show_s = -1.0
		lump.mine = false
		lump.gone = false
		lump.click.position = lump.home + Vector3.UP * _height()
		if lump.find != null:
			lump.find.free()
		lump.find = _find(lump.body, lump.kind)
		lump.find.visible = _clear()
		lump.dust.visible = true
		lump.shadow.visible = true
		lump.body.scale = Vector3.ONE
		if lump.solid != null:
			lump.solid.set_deferred(&"disabled", true)
	refresh(false)
	_float()


## Takes away what somebody has grabbed.
func refresh(seen: bool = true) -> void:
	var taken := PhobosDepth.taken_today(GameState.belt_finds_taken, GameClock.get_day_index())
	for lump: Lump in lumps:
		if lump.mine:
			continue
		var gone: bool = not lump.placed or lump.id in taken
		if gone and lump.placed and not lump.gone and seen and is_inside_tree():
			_burst(lump.body.global_position)
		lump.gone = gone
		lump.root.visible = not gone
		lump.click.enabled = not gone


func _distance(at: Vector3) -> float:
	var off := hub.walker.global_position - at
	return Vector2(off.x, off.z).length()


func is_free() -> bool:
	return hub.walker != null and not hub._leaving and not hub._busy and not BeltHub.hatch_pending and not hub.walker.asleep \
			and not CoopBeds.in_bed.has(GameState.local_player_id) and not RoverController.input_blocked \
			and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree()) and hub._has_trip()


## What the key works on now: the nearest lump, or the rack. Null when there is nothing here.
func pick() -> Clickable:
	if not is_free():
		return null
	var best: Clickable = null
	var near := REACH_M
	for lump: Lump in lumps:
		var away := _distance(lump.home)
		if lump.click.enabled and away <= near:
			near = away
			best = lump.click
			if Clickable.hovered == lump.click:
				break
	if best == null and _distance(_rack.position) <= RACK_REACH_M:
		best = rack_click
	return best if Clickable.hovered in [null, best] else null


func grab(lump: Lump) -> void:
	if lump.gone or lump.mine or not is_free():
		return
	if _distance(lump.home) > REACH_M:
		hub._toast(Shuttle.text("hub_too_far"))
		return
	var asked := day
	var kind := lump.kind # a new day gives this lump another one
	var is_new: bool = not lump.kind in DriftFinds.found(GameState, place, GameState.local_player_id)
	lump.mine = true
	lump.click.enabled = false
	hub._busy = true
	var said: String = await FarmCommands.request(&"grab_drifter", [lump.id, asked])
	if not is_inside_tree():
		return
	hub._busy = false
	if day != asked:
		# These are new lumps by now, so there is nothing to show, only to say.
		hub._toast(DriftFinds.line(kind, is_new, place) if said == "" else said)
		return
	if said != "":
		lump.mine = false
		refresh(false)
		hub._toast(said)
		return
	lump.line = DriftFinds.line(kind, is_new, place)
	lump.from = lump.body.global_position
	lump.show_s = 0.0
	lump.shadow.visible = false


func _look_at_rack() -> void:
	if not is_free():
		return
	if _distance(_rack.position) > RACK_REACH_M:
		hub._toast(Shuttle.text("hub_too_far"))
		return
	hub._toast(DriftFinds.rack_text(GameState, place, GameState.local_player_id))


func _process(delta: float) -> void:
	_life += delta
	if day != GameClock.get_day_index():
		lay_out()
	for lump: Lump in lumps:
		if lump.show_s >= 0.0:
			_show(lump, delta)
	_float()
	_rack_in -= delta
	if _rack_in <= 0.0:
		_rack_in = RACK_LOOK_S
		_fill_rack()


## They wander a little and tumble slowly, each at its own pace.
func _float() -> void:
	var still := GameSettings.reduced_effects()
	for i: int in lumps.size():
		var lump := lumps[i]
		if lump.gone or lump.show_s >= 0.0:
			continue
		var t: float = 0.0 if still else _life * (0.8 + i * 0.05)
		lump.root.position = lump.home + Vector3(sin(t * 0.37 + i), 0, cos(t * 0.29 + i * 2.0)) * WANDER_M
		lump.body.position.y = HEIGHT_M + 0.14 * sin(t * 0.9 + i * 1.7)
		lump.body.rotation = Vector3(t * 0.31 + i, t * 0.43 + i * 2.0, 0)


func _show(lump: Lump, delta: float) -> void:
	var was := lump.show_s
	lump.show_s += delta
	var now := lump.show_s
	var calm := GameSettings.reduced_effects()
	var over := hub.walker.global_position + Vector3.UP * OVER_M
	var up := 1.0 if calm else smoothstep(0.0, 1.0, MoonAnimal.beat(now, 0.0, UP_S))
	lump.body.global_position = lump.from.lerp(over, up)
	if now < SHAKE_S:
		if not calm:
			lump.body.rotation.z = sin(now * 46.0) * 0.16 * MoonAnimal.beat(now, UP_S * 0.6, UP_S)
		return
	if was < SHAKE_S:
		lump.dust.visible = false
		lump.find.visible = true
		_burst(lump.body.global_position)
		hub._toast(lump.line)
	_hold(lump, now)


## The find over the walker for all to see, until it goes into the bag.
func _hold(lump: Lump, now: float) -> void:
	var calm := GameSettings.reduced_effects()
	# It turns a little to each side, with its front to the camera.
	lump.body.global_rotation = Vector3(0, Art.FRONT_TURN + (0.0 if calm else sin((now - SHAKE_S) * 2.2) * 0.45), 0)
	var grown := 1.0 if calm else 1.0 + 0.35 * sin(MoonAnimal.beat(now, SHAKE_S, SHAKE_S + 0.3) * PI)
	lump.body.scale = Vector3.ONE * maxf(Art.SHOW_SIZE * grown * (1.0 - MoonAnimal.beat(now, KEEP_S, DONE_S)), 0.01)
	if now >= DONE_S:
		lump.show_s = -1.0
		lump.gone = true
		lump.root.visible = false


## One of every kind this player has, each in its own box.
func _fill_rack() -> void:
	var have := DriftFinds.found(GameState, place, GameState.local_player_id)
	if have == _shown:
		return
	_shown = have
	for old: Node in _rack.find_children("Kept_*", "", false, false):
		old.free()
	var all := DriftFinds.kinds(place)
	for i: int in all.size():
		if all[i] in have:
			var kept: Node3D = _find(_rack, all[i])
			kept.name = "Kept_" + all[i]
			kept.position = Art.box_at(i, _columns())
			kept.scale = Vector3.ONE * Art.KEPT_SIZE
			# A bit toward the camera, unless the whole rack is turned to it.
			kept.rotation.y = Art.KEPT_TURN if _rack.rotation.y == 0.0 else 0.0

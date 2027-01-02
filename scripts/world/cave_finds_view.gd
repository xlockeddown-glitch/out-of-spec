class_name CaveFindsView
extends Node3D
## Shows the day's finds of a far cave (CaveFinds) and lets the player open them: a knock, a push, a sweep or a brush at
## a time. The walk scene keeps it with its other helpers (cave_jobs) and asks it what the key does. How far a cover is
## open is only on this screen; the host gives the find to whoever opens it first.

const Models: GDScript = preload("res://scripts/world/cave_find_models.gd")
const TEACH_M: float = 7.0
## A press counts once the one before it has been seen.
const PRESS_S: float = 0.3
const SHOW_S: float = 2.6
const SHOW_HIGH_M: float = 1.35
const SHOW_SIZE: float = 0.85
const TINTS: Dictionary[String, Color] = {"bubble": Color("#9a6a72"), "slab": Color("#f0b184"), "ash": Color("#b9b4c6"),
	"snow": Color("#f4fbff"), "bucket": Models.ICE, "window": Models.SNOW}


class Find:
	extends RefCounted
	var id: String
	var kind: String
	var at: Vector3
	var root: Node3D
	## What moves of its cover, and what only shows at the right moment.
	var cover: Node3D
	var mark: Node3D
	var frost: MeshInstance3D
	var click: Clickable
	var done: int = 0
	var pressed_s: float = 9.0
	var mine: bool = false
	var gone: bool = false
	var thing: Node3D
	var show_s: float = -1.0


var scene: WalkAreaScene
var place: String
var day: int = -1
var seed_now: int = 0
var finds: Array[Find] = []
var _own: Dictionary
var _life: float = 0.0
var _taught: bool = false
var _empty: Find
var _rubbing: Find
var _turn: float = 0.0


func _init(in_scene: WalkAreaScene) -> void:
	scene = in_scene
	place = in_scene.area.id
	_own = CaveFinds.of(place)
	name = "CaveFinds"
	in_scene.add_child(self)


func _ready() -> void:
	GameState.world_seed_changed.connect(layout)
	GameState.farm_loaded.connect(layout)
	GameState.belt_finds_changed.connect(refresh)
	layout()


## Lays out the finds of a new day, or only takes away what is gone.
func layout() -> void:
	if day == GameClock.get_day_index() and seed_now == GameState.world_seed:
		refresh(false)
		return
	day = GameClock.get_day_index()
	seed_now = GameState.world_seed
	for old: Find in finds:
		old.click.enabled = false
		old.root.queue_free()
	finds.clear()
	_rubbing = null
	_put_away_empty()
	var dealt := CaveFinds.deal(seed_now, place, day)
	for one: Dictionary in dealt:
		finds.append(_build(one))
	if _own.cover == "bucket":
		_spare_bucket(dealt)
	refresh(false)


## Where there's room, give a hollow knock to compare with the rattle. It has no claim or reward.
func _spare_bucket(dealt: Array[Dictionary]) -> void:
	var free := CaveFinds.cells(place, true).filter(func(cell: Vector2i) -> bool:
		return not dealt.any(func(one: Dictionary) -> bool: return Vector2(one.cell - cell).length() < CaveFinds.APART))
	if free.is_empty():
		return
	var roll := ZoneDepth.stream(seed_now, "hollow_bucket", 0, day)
	var at := scene.area.cell_to_world(free[ZoneDepth.draw(roll, 0, free.size())])
	_empty = _build({"id": "", "kind": "", "at": at})


func _put_away_empty() -> void:
	if _empty != null:
		_empty.gone = true
		_empty.click.enabled = false
		_empty.root.queue_free()
		_empty = null


func _build(one: Dictionary) -> Find:
	var find := Find.new()
	find.id = one.id
	find.kind = one.kind
	find.at = one.at
	find.root = Node3D.new()
	find.root.name = "Find%d" % finds.size()
	find.root.position = one.at
	add_child(find.root)
	CuteLook.add_blob_shadow(find.root, Vector2(0.78, 0.72), 0.36)
	find.cover = Node3D.new()
	find.cover.name = "Cover"
	find.root.add_child(find.cover)
	match _own.cover:
		"bubble":
			Models.piece(find.root, "Rim", Models.bubble_rim)
			Models.piece(find.cover, "Bubble", Models.bubble)
			find.mark = Models.piece(find.cover, "Cracks", Models.bubble_cracks)
		"slab":
			# It looks at the camera, and leans away from there and back.
			find.root.rotation.y = PI / 4.0
			Models.piece(find.root, "Bed", Models.slab_bed)
			find.cover.position.y = 0.06
			Models.piece(find.cover, "Slab", Models.slab)
		"ash":
			Models.piece(find.cover, "Pile", Models.ash_pile)
		"snow":
			Models.piece(find.cover, "Mound", Models.snow_mound)
		"bucket":
			find.root.rotation.y = PI / 4.0
			Models.piece(find.cover, "Bucket", Models.bucket)
		"window":
			find.root.rotation.y = PI / 4.0
			Models.piece(find.cover, "Rim", Models.ice_rim)
			find.frost = MeshInstance3D.new()
			find.cover.add_child(find.frost)
			find.frost.rotation_degrees.x = -32.0
			find.frost.position = Vector3.UP * 0.53 + find.frost.basis.z * 0.16
			find.mark = Models.piece(find.frost, "Mitt", Models.wiping_mitt)
			_wipe(find)
	find.click = _click(find)
	return find


func _click(find: Find) -> Clickable:
	var made := Clickable.new()
	made.name = "Click"
	made.collision_layer = 8
	made.collision_mask = 0
	made.verb = _own.verb
	made.hint = _own.verb
	made.position = Vector3.UP * 0.45
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.3, 1.0, 1.3)
	form.shape = box
	made.add_child(form)
	find.root.add_child(made)
	made.clicked.connect(press.bind(find))
	return made


## Takes away what somebody has opened.
func refresh(seen: bool = true) -> void:
	var taken := PhobosDepth.taken_today(GameState.belt_finds_taken, day)
	for find: Find in finds:
		if find.mine:
			continue
		var gone: bool = find.id in taken
		if gone and _rubbing == find:
			_rubbing = null
			_turn = 0.0
		if gone and not find.gone and seen and is_inside_tree():
			Models.puff(self, find.at + Vector3.UP * 0.3, TINTS[_own.cover])
		find.gone = gone
		find.root.visible = not gone
		find.click.enabled = not gone
	if _empty != null and finds.all(func(f: Find) -> bool: return f.id in taken):
		_put_away_empty()
	scene._hint_dirty = true


func show_friend(_player_id: String) -> void:
	pass


func is_free() -> bool:
	return not scene._busy and not scene._leaving and not RoverController.input_blocked and not PlaytestNotes.is_typing() \
			and not QuestsUI.other_panel_open(get_tree())


func can_reach(find: Find) -> bool:
	if find.gone or find.mine or scene._dist(find.at) > WalkArea.REACH_M:
		return false
	var origin := scene.area.cell_to_world(Vector2i.ZERO)
	return HandMining.clear_segment(scene.area.rows, (scene.walker.global_position - origin) / WalkArea.CELL_M,
			(find.at - origin) / WalkArea.CELL_M, scene.state)


func nearest() -> Find:
	var best: Find = _empty if _empty != null and can_reach(_empty) else null
	for find: Find in finds:
		if can_reach(find) and (best == null or scene._dist(find.at) < scene._dist(best.at)):
			best = find
	return best


## What the key does here: {"at", "call", "hint"}, or empty.
func target() -> Dictionary:
	var find := nearest() if is_free() else null
	if find == null:
		return {}
	return {"at": find.at, "call": press.bind(find), "hint": "[%s] %s" % [Controls.prompt(&"interact"), _own.verb if find.done == 0 else _own.again]}


## Where the cover of `find` is in its own slow move, from -1 to 1. At 1 the bubble is at its biggest and the slab leans
## all the way back. They take turns, so that one can watch two of them.
func swing(find: Find) -> float:
	var period := float(_own.period_s)
	return sin(TAU * (_life / period + finds.find(find) * 0.37)) if period > 0.0 else 0.0


func press(find: Find) -> void:
	if find.gone or find.mine or find.pressed_s < PRESS_S or not is_free() or (find != _empty and find not in finds):
		return
	if not can_reach(find):
		scene._toast(CaveFinds.word("closer"))
		return
	if _own.cover == "bucket" and find.done == 0:
		var sounds := scene.get_node("PlaceSounds") as PlaceSounds
		sounds.ask(&"thump")
		if find == _empty:
			scene._toast(_own.empty)
			_put_away_empty()
			scene._hint_dirty = true
			return
		var rattle := find.root.create_tween()
		for delay: float in [0.08, 0.17]:
			rattle.tween_callback(sounds.ask.bind(&"chip")).set_delay(delay)
	find.done += CaveFinds.press_worth(place, swing(find), MinigameSettings.mode())
	find.pressed_s = 0.0
	scene._hint_dirty = true
	if find.done < int(_own.presses):
		if _own.cover in ["bucket", "window"]:
			find.click.verb = _own.again
			find.click.hint = _own.again
		if _own.cover == "bucket":
			scene._toast(_own.rattle)
			return
		if _own.cover == "window":
			_wipe(find)
			_rubbing = find
			_turn = 0.0
			return
		Models.puff(self, find.at + Vector3.UP * 0.35, TINTS[_own.cover], 3)
		return
	_rubbing = null
	_open(find)


func _wipe(find: Find) -> void:
	var share := float(find.done) / float(_own.presses)
	find.frost.mesh = RoundKit.made("ice_pane_%d_of_%d" % [find.done, int(_own.presses)], Models.pane_frost.bind(share))
	find.mark.visible = false
	if find.done > 0 and find.thing == null:
		find.thing = Models.find(find.root, find.kind)
		find.thing.position = Vector3.UP * 0.53
		find.thing.rotation.x = find.frost.rotation.x
		find.thing.scale = Vector3.ONE * 0.32


## A press wipes a circle. With a finger or mouse held down one can also trace the next circles.
func _unhandled_input(event: InputEvent) -> void:
	if _rubbing == null or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		_turn = 0.0
		return
	if not (event is InputEventScreenDrag or event is InputEventMouseMotion) or not is_free() or not can_reach(_rubbing):
		return
	if event is InputEventScreenDrag:
		_rub(event.position, event.relative)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_rub(event.position, event.relative)


func _rub(at: Vector2, motion: Vector2) -> void:
	var center := scene.camera.unproject_position(_rubbing.frost.global_position)
	var radius := center.distance_to(scene.camera.unproject_position(_rubbing.frost.global_position + scene.camera.global_basis.x))
	var off := at - center
	if off.length() > maxf(48.0, radius) or off.length() < 2.0:
		_turn = 0.0
		return
	var turn := (off - motion).angle_to(off)
	if absf(turn) < PI / 2.0:
		_turn += turn
	if absf(_turn) >= TAU and _rubbing.pressed_s >= PRESS_S:
		press(_rubbing)


func _open(find: Find) -> void:
	var is_new := not CaveFinds.has_found(GameState, find.kind, GameState.local_player_id)
	find.mine = true
	find.click.enabled = false
	scene._busy = true
	var said: String = await FarmCommands.request(&"grab_drifter", [find.id, day])
	if not is_inside_tree():
		return
	scene._busy = false
	scene._hint_dirty = true
	if said != "":
		scene._toast(said)
	elif find not in finds: # a new day came meanwhile: nothing to show, only to say
		scene._toast(CaveFinds.line(find.kind, is_new))
	if find not in finds:
		return
	if said != "":
		find.mine = false
		find.done = int(_own.presses) - 1
		if _own.cover == "window":
			_wipe(find)
			_rubbing = find
			_turn = 0.0
		refresh(false)
		return
	scene._toast(CaveFinds.line(find.kind, is_new))
	Models.puff(self, find.at + Vector3.UP * 0.35, TINTS[_own.cover])
	find.cover.visible = _own.cover == "bucket" and not GameSettings.reduced_effects()
	if find.thing == null:
		find.thing = Models.find(find.root, find.kind)
	find.thing.rotation.x = 0.0
	find.thing.rotation.y = PI / 4.0 - find.root.rotation.y
	find.show_s = 0.0
	_show(find)


func _process(delta: float) -> void:
	_life += delta
	if day != GameClock.get_day_index():
		layout()
	if not _taught:
		_teach()
	for find: Find in finds:
		find.pressed_s += delta
		if find.show_s >= 0.0:
			find.show_s += delta
			_show(find)
		elif not find.gone:
			_pose(find)


## The first time somebody comes near one, the cave says how it goes.
func _teach() -> void:
	if CaveFinds.is_known(GameState, place, GameState.local_player_id):
		_taught = true
		return
	if not is_free() or scene._toast_left > 0.0:
		return
	for find: Find in finds:
		if not find.gone and scene._dist(find.at) <= TEACH_M:
			_taught = true
			scene._toast(_own.teach)
			return


func _pose(find: Find) -> void:
	var at := swing(find)
	# A short jolt after a press.
	var jolt := 0.0 if GameSettings.reduced_effects() else maxf(0.0, 1.0 - find.pressed_s / PRESS_S) * sin(find.pressed_s * 42.0)
	var left := 1.0 - 0.27 * find.done
	match _own.cover:
		"bubble":
			find.cover.scale = Vector3(0.9 + at * 0.08, 0.8 + at * 0.2, 0.9 + at * 0.08) * (1.0 + jolt * 0.06)
			find.mark.visible = CaveFinds.is_sweet(place, at, MinigameSettings.mode())
		"slab":
			find.cover.rotation = Vector3(-0.2 - 0.26 * at - 0.05 * find.done, 0, jolt * 0.06)
		"bucket":
			find.cover.rotation.z = jolt * 0.14
		"window":
			find.mark.visible = find.done > 0 and find.pressed_s < PRESS_S and not GameSettings.reduced_effects()
			if find.mark.visible:
				var angle := TAU * find.pressed_s / PRESS_S
				var radius := 0.46 * find.done / float(_own.presses)
				find.mark.position = Vector3(cos(angle) * radius, sin(angle) * radius, 0.12)
		_:
			find.cover.scale = Vector3(lerpf(left, 1.0, 0.45), left, lerpf(left, 1.0, 0.45)) * (1.0 + jolt * 0.05)


## It comes up out of its cover, turns to the camera and goes into the pack.
func _show(find: Find) -> void:
	var s := find.show_s
	if s >= SHOW_S:
		find.show_s = -1.0
		find.mine = false
		find.thing.queue_free()
		find.gone = true
		find.root.visible = false
		return
	var up := smoothstep(0.0, 0.5, s)
	var away := smoothstep(SHOW_S - 0.35, SHOW_S, s)
	if _own.cover == "bucket" and find.cover.visible:
		find.cover.position = Vector3(-up * 0.75, up * 1.1, 0)
		find.cover.rotation.z = up * 0.6
		find.cover.scale = Vector3.ONE * maxf(0.01, 1.0 - smoothstep(0.2, 0.5, s))
		find.cover.visible = s < 0.5
	find.thing.position = Vector3.UP * lerpf(0.3, SHOW_HIGH_M, up)
	find.thing.scale = Vector3.ONE * SHOW_SIZE * maxf(0.02, lerpf(0.4, 1.0, up) * (1.0 - away))
	if not GameSettings.reduced_effects():
		find.thing.rotation.y = PI / 4.0 - find.root.rotation.y + sin(s * 2.2) * 0.35

class_name CircusTankRoom
extends Node3D
## Inside the circus tank (slices 1030 to 1035). Draws the room, and shows each new try to everybody in it:
## the saved book says which tries were watched, and CatchAct says what each one looks like.
## The act itself is only a picture. It ends or is skipped without changing anything.

const ACT_HEIGHT_M: float = 8.4
const ACT_CALM_HEIGHT_M: float = 10.0
const BAG_TRY: int = -1
const PAIR_YAW: float = 26.0
const AFTER_S: float = 0.5
## Slice 1033. Numbers from here on in a list of shows are catches that work, one for each of FLYERS.
const CATCH: int = 100
const FLYERS: Array[String] = ["flip", "dell", "zaza"]
const CATCH_HEIGHT_M: float = 11.0
## Gus's drum stands at the front of the ring, one side toward him.
const DRUM_AT := Vector3(4.86, 0, 2.0)
## While he shows what goes wrong, he plays two beats and then waits for Bruno to come back twice.
const SHOWS_SWINGS: float = 2.0
## A sign becomes a beat this much later: his arm has to get there.
const ARM_S: float = 0.16
## What the stopwatch's view shows: both swings above and the player on the floor below.
const WATCH_AT := Vector3(0, 3.7, -1.0)
const WATCH_PITCH: float = -14.0
const WATCH_HEIGHT_M: float = 11.5
## "Stand Up" needs more of the room in view: the winch's wheel is high up.
const ROPE_AT := Vector3(0, 5.0, -1.0)
const ROPE_HEIGHT_M: float = 14.0
## The lanterns hang further back and higher up. This leaves the floor in view, too.
const LANTERNS_AT := Vector3(0, 5.15, -2.0)
const LANTERNS_HEIGHT_M: float = 13.0
## On a phone the keys take more of the screen, so there the view shows more above the lanterns.
const LANTERNS_PHONE_AT := Vector3(0, 5.7, -2.0)
const LANTERNS_PHONE_HEIGHT_M: float = 14.6
## Where the rope for a lantern leaves the winch, and how high the player holds its end.
const PULLED_FROM_M: float = 0.95
const PULLED_TO_M: float = 0.75
## How fast the winch moves the bag.
const ROPE_M_S: float = 1.5
const TURN_S: float = 0.7
const WARM_S: float = 3.0

var stage := CatchStage.new()
var act: ActView
var watch: SwingWatch
var view: IsoCamera
var _scene: WalkAreaScene
var _zaza: NpcFigure
var drummer := GusAtDrum.new()
var lanterns := LanternRow.new()
## Everything of the last quest: seats, guests, the plank, and the player on the bar.
var opening := CircusOpening.new()
## The rope between the winch and the player who cuts one for a lantern.
var _pulled: Node3D
var _east: Array[Node3D] = []
var _time: float = 0.0
var _found: int = 0
var _was: String = ""
## What was last seen of Gus's quest: its stage and what is written down.
var _gus_was: Array = ["", 0.0]
## What was last seen of the lanterns' quest, as in _seen_lanterns.
var _lanterns_was: Array = ["", 0, 0]
## What is still to be shown, one after the other: [the tries, what follows them]. See _go_on.
var _waiting: Array[Array] = []
var _then := Callable()
## Seconds left to read what a friend's flyer said, before the next try hides it.
var _reading_s: float = 0.0
## How far the view has turned to the swings, from 0 to 1.
var _turned: float = 0.0
## When Gus hits his drum next, or INF.
var _beat_at: float = INF
## When each person who is being timed began to swing.
var _since: Dictionary[String, float] = {}
## How far below the wheel the test bag hangs now, on its way to where the winch was set, or 0 if it isn't there.
var _rope_m: float = 0.0
## Where the test bag is in its swing, in radians. It goes on evenly while the rope gets shorter or longer.
var _bag_turn: float = 0.0
## When Bruno stopped swinging for somebody's watch because of the lanterns. He comes to rest, too.
var _bruno_rests: float = -INF
var _view_at: Vector3 = WATCH_AT
var _view_height_m: float = WATCH_HEIGHT_M


## The screen while a try is shown: a caption and one button. It holds the walker still like any page.
class ActView extends CanvasLayer:
	signal over
	var shows: Array[int] = []
	var t: float = 0.0
	var landed: bool = false
	var camera: IsoCamera
	var skip: Button
	var caption: Label
	var _blocked: bool = false
	var _held_until: int = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS

	func _ready() -> void:
		layer = 80
		_blocked = RoverController.input_blocked
		RoverController.input_blocked = true
		var host := Control.new()
		host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(host)
		host.add_to_group(QuestsUI.MODAL_GROUP)
		var plate := PanelContainer.new()
		plate.add_theme_stylebox_override(&"panel", ScopeTheme.chip_box(ScopeTheme.GLASS_LINE))
		plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 20)
		plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
		host.add_child(plate)
		caption = ScopeTheme.label("", ScopeTheme.INK, SwingWatch.size_for(24))
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		plate.add_child(caption)
		skip = ScopeTheme.button(MindTheNetQuest.line("skip"), SwingWatch.size_for(24))
		skip.custom_minimum_size = Vector2(150, maxf(64.0, PhoneZoom.key_height()))
		skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
		skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
		skip.pressed.connect(next)
		host.add_child(skip)
		skip.grab_focus()
		show_name()

	func show_name() -> void:
		var attempt: int = shows[0]
		if attempt >= CircusOpening.TURN:
			return  # CircusOpening says it.
		if attempt >= CATCH:
			caption.text = GusWaitsQuest.line("catch_" + FLYERS[attempt - CATCH])
			return
		caption.text = MindTheNetQuest.line("dropping" if attempt == BAG_TRY else "try_name_%d" % attempt)

	func next() -> void:
		t = 0.0
		landed = false
		shows.pop_front()
		if shows.is_empty():
			over.emit()
		else:
			show_name()

	func _input(event: InputEvent) -> void:
		if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag or Controls.for_notes(event):
			return
		# The press that chose this try is often still down.
		if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"interact"):
			if Time.get_ticks_msec() >= _held_until and not event.is_echo():
				next()
		if is_inside_tree():
			get_viewport().set_input_as_handled()

	func _exit_tree() -> void:
		RoverController.input_blocked = _blocked


static func build(scene: WalkAreaScene) -> CircusTankRoom:
	var room := CircusTankRoom.new()
	room.name = "CircusTank"
	room._scene = scene
	scene._root.add_child(room)
	room._furnish()
	var area: WalkArea = scene.area
	for spot: String in CircusTank.CELLS:
		var hint: String = "[%s] %s" % [Controls.prompt(&"interact"), CircusTank.line(spot)]
		scene._click(area.cell_to_world(CircusTank.CELLS[spot]), hint, room.use.bind(spot), "circus:" + spot, true)
	scene._click(area.cell_to_world(CircusTank.WINCH), "[%s] %s" % [Controls.prompt(&"interact"), CircusTank.line("winch")], room.use.bind("winch"), "circus:winch", true)
	scene._click(area.cell_to_world(CircusTank.GUS), "", room.use.bind("gus"), "circus:gus", true)
	room.opening.build(room)
	GameState.side_changed.connect(room._changed)
	GameState.farm_loaded.connect(room._forget)
	room._forget()
	return room


func _furnish() -> void:
	var props := CircusTankProps
	RoundKit.node(self, "Ring", "circus_ring", props.ring)
	RoundKit.node(self, "Walls", "circus_walls", props.walls.bind(props.BACK))
	_east.append(RoundKit.node(self, "WallsEast", "circus_walls_east", props.walls.bind(props.EAST)))
	RoundKit.node(self, "Door", "circus_door", props.door, props.on_ring(props.DOOR_DEG, 9.1), props.inward(props.DOOR_DEG))
	RoundKit.node(self, "Trunk", "circus_trunk_a", props.trunk.bind(props.TEAL, Vector3(1.5, 0.9, 0.9)), Vector3(-3.4, 0, -6.4), Vector3(0, 8, 0))
	RoundKit.node(self, "TrunkSmall", "circus_trunk_b", props.trunk.bind(props.RED, Vector3(1.05, 0.62, 0.7)), Vector3(-3.3, 0.94, -6.4), Vector3(0, -7, 0))
	RoundKit.node(self, "Rail", "circus_rail", props.rail, Vector3(-0.5, 0, -7.0))
	RoundKit.node(self, "Mirror", "circus_mirror", props.mirror, Vector3(2.3, 0, -7.2), Vector3(0, -8, 0))
	RoundKit.node(self, "Tubs", "circus_tubs", props.tubs, Vector3(4.6, 0, -6.0))
	RoundKit.node(self, "Drum", "circus_drum", props.drum, DRUM_AT, Vector3(0, 90, 0))
	var posters: Array[float] = [201.0, 222.0, 292.0]
	for i: int in posters.size():
		RoundKit.node(self, "Poster%d" % i, "circus_poster_%d" % i, props.poster.bind([props.RED, props.GOLD, props.TEAL][i]),
			props.on_ring(posters[i], props.WALL_R - 0.12, 1.62), props.inward(posters[i]))
	for lamp: Array in [[Vector3(-3.5, 7.5, 2.5), 13.0, 1.5], [Vector3(4.5, 7.5, 2.0), 13.0, 1.3], [Vector3(0, 4.2, -5.5), 9.0, 0.9]]:
		var light := OmniLight3D.new()
		light.position = lamp[0]
		light.light_color = Color("#ffd89a")
		light.omni_range = lamp[1]
		light.light_energy = lamp[2]
		light.shadow_enabled = lamp[0].x < 0.0
		add_child(light)
	add_child(stage)
	stage.cast()
	add_child(lanterns)
	_pulled = RoundKit.node(self, "PulledRope", "lantern_rope", LanternRow._draw_rope)
	_pulled.visible = false
	_zaza = NpcFigure.make("zaza", true)
	_zaza.name = "FloorZaza"
	add_child(_zaza)
	_zaza.position = WalkArea.get_area(CircusTank.ID).cell_to_world(CircusTank.CELLS.zaza)
	_zaza.rotation.y = -PI * 0.75
	drummer.build(self, WalkArea.get_area(CircusTank.ID).cell_to_world(CircusTank.GUS), DRUM_AT)
	# The net's edge and Zaza are solid. The ground under the net is out of bounds anyway.
	_solid(Vector3(CatchAct.tune().net_x_m * 2.0 + 0.4, 2.0, 1.4), Vector3(0, 1.0, -0.55))
	_solid(Vector3(0.45, 1.4, 0.45), _zaza.position + Vector3.UP * 0.7)
	_solid(Vector3(0.72, 1.4, 1.3), DRUM_AT + Vector3.UP * 0.7)
	_solid(Vector3(0.8, 1.2, 0.62), CatchStage.WINCH + Vector3.UP * 0.6)
	for part: Node3D in _east:
		part.visible = false


## Something solid that isn't there yet.
func hidden_solid(size: Vector3, at: Vector3) -> CollisionShape3D:
	var shape: CollisionShape3D = _solid(size, at)
	shape.disabled = true
	return shape


func _solid(size: Vector3, at: Vector3) -> CollisionShape3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.input_ray_pickable = false
	body.add_child(shape)
	add_child(body)
	return shape


## Zaza's name and the key hint would lie across the net, so they go away while the act is on.
func _people_shown(shown: bool) -> void:
	_zaza.visible = shown
	drummer.show_tag(shown)
	_scene._hint.visible = shown
	for part: Node3D in _east:
		part.visible = not shown


func _gus() -> Dictionary:
	return GameState.side_state[GusWaitsQuest.ID]


## Whether Gus wants to talk, or is in the middle of something, so that the family's page is about him.
func _about_gus() -> bool:
	return GusWaitsQuest.offered(GameState)


func _gus_comes() -> void:
	var here: bool = GusWaitsQuest.here(GameState)
	drummer.come(here)
	_scene._interactions["circus:gus"][1].hint = "[%s] %s" % [Controls.prompt(&"interact"), CircusTank.line("gus" if here else "drum")]


func _row() -> Dictionary:
	return GameState.side_state[MindTheNetQuest.ID]


func _forget() -> void:
	_end()
	_put_away()
	_drop_view()
	_since.clear()
	_bruno_rests = -INF
	for who: String in _swingers():
		_since[who] = _time - WARM_S
	_rope_m = _rope_set_m()
	_waiting.clear()
	_then = Callable()
	_reading_s = 0.0
	_found = _row().found & MindTheNetQuest.SEEN
	_was = _row().stage
	_gus_was = [_gus().stage, _gus().value]
	_beat_at = INF
	_gus_comes()
	_lanterns_was = _seen_lanterns()
	lanterns.still()
	_hang_lanterns()
	_join_lanterns()
	opening.forget()


## A new try, or the bag, is shown to everybody here. Whoever asked gets the page back afterwards.
## A friend who is watching or reading something finishes that first.
func _changed() -> void:
	_gus_changed()
	_lanterns_changed()
	opening.changed()
	var row: Dictionary = _row()
	var shows: Array[int] = []
	if _was == "asked" and row.stage == "dropped":
		shows.append(BAG_TRY)
	for attempt: int in MindTheNetQuest.TRIES:
		if row.stage in ["safe", "seen"] and row.found & ~_found & (1 << attempt):
			shows.append(attempt)
	_found = row.found & MindTheNetQuest.SEEN
	_was = row.stage
	if shows.is_empty():
		return
	var mine: bool = row.by == GameState.local_player_id
	if mine:
		_close_page()
		_reading_s = 0.0
	play(shows, _shown.bind(shows.back(), mine))


## The first catch, and everyone after it, is shown to everybody here as well.
func _gus_changed() -> void:
	_gus_comes()
	var row: Dictionary = _gus()
	var was: Array = _gus_was
	_gus_was = [row.stage, row.value]
	if row.stage == "cut" and was[0] != "cut" and watch is RopeWatch and not watch is CutWatch:
		_put_away()  # The winch is needed for Gus now.
	var who: String = ""
	if was[0] == "ready" and row.stage == "caught":
		who = "dell"
	elif was[0] == "done" and row.stage == "done" and was[1] != row.value:
		who = GusWaitsQuest.flyer()
	if who == "":
		return
	var mine: bool = row.by == GameState.local_player_id
	if mine:
		_close_page(GusWaitsQuest.ID)
		_reading_s = 0.0
	var first: bool = row.stage == "caught"
	play([CATCH + FLYERS.find(who)], func() -> void:
		if mine:
			open_gus()
		elif first:
			_scene._toast(GusWaitsQuest.line("have_her")))


func _lantern_row() -> Dictionary:
	return GameState.side_state[FifteenSwingsQuest.ID]


func _about_lanterns() -> bool:
	return FifteenSwingsQuest.offered(GameState)


## [stage, how often they were let go, the signs Gus has]. The count only matters while it can change.
func _seen_lanterns() -> Array:
	var row: Dictionary = _lantern_row()
	var times: int = 0
	if row.stage in FifteenSwingsQuest.SIGNING:
		times = int(row.value) if row.stage == "all" else int(row.value) % FifteenSwingsQuest.TIMES
	return [row.stage, times, FifteenSwingsQuest.given(row)]


func _hang_lanterns() -> void:
	var row: Dictionary = _lantern_row()
	lanterns.hang(FifteenSwingsQuest.hung(row))
	var goes: bool = row.stage in FifteenSwingsQuest.SIGNING or (row.stage == "cut" and FifteenSwingsQuest.next_cut(row) == 0)
	var words: String = CircusTank.line("pole")
	if goes:
		words = FifteenSwingsQuest.line("pole")
	elif row.stage == "swing":
		words = FifteenSwingsQuest.line("pole_talk")
	_scene._interactions["circus:pole"][1].hint = "[%s] %s" % [Controls.prompt(&"interact"), words]


## Everybody in the tank sees the lanterns go, and hears Gus when a friend gives him a sign.
func _lanterns_changed() -> void:
	var was: Array = _lanterns_was
	var now: Array = _seen_lanterns()
	if now == was:
		_hang_lanterns()  # A rope may have been cut.
		return
	_lanterns_was = now
	var row: Dictionary = _lantern_row()
	var mine: bool = row.by == GameState.local_player_id
	if now[0] != was[0] and now[0] != "why":
		lanterns.still()
	_hang_lanterns()
	var lets_go: bool = (was[0] == "cut" and now[0] == "swing") or (now[0] == was[0] and now[1] != was[1])
	if lets_go:
		_let_lanterns_go()
		if now[0] == "swing" and mine:
			_close_page(FifteenSwingsQuest.ID)
			_put_away()
			_then = _hold_lanterns
		elif not mine and not watch is LanternWatch:
			_scene._toast(FifteenSwingsQuest.line("friends"))
	elif not mine and (now[0] == "why" or now[2] != was[2]) and lanterns.running():
		gus_hits()


func _let_lanterns_go() -> void:
	var run: Vector2 = FifteenSwingsQuest.run_of(_lantern_row())
	lanterns.go(run.x, run.y, _lantern_row().stage == "swing")


## Whoever comes in while the lanterns swing sees them where they are by now, and can help with the rest.
func _join_lanterns() -> void:
	var now_s: float = FifteenSwingsQuest.under_way_s(_lantern_row()) - LanternRow.HELD_S
	if now_s < INF:
		_let_lanterns_go()
		lanterns.time_s = now_s
		# Since then Gus may have got signs, and the run would begin later now.
		lanterns.begins_s = minf(lanterns.begins_s, now_s)


## Lets the three lanterns go at the pole.
func _start_lanterns() -> void:
	var answer: Variant = await FarmCommands.request(&"side_step", [FifteenSwingsQuest.ID, "play"])
	if is_inside_tree() and not (answer as Dictionary).get("ok", false):
		_scene._toast(WellUI.said_by(answer))


func _hold_lanterns() -> void:
	_hold(LanternWatch.new(), false)
	_view_at = LANTERNS_PHONE_AT if PhoneZoom.is_small() else LANTERNS_AT
	_view_height_m = LANTERNS_PHONE_HEIGHT_M if PhoneZoom.is_small() else LANTERNS_HEIGHT_M


## The page of the lanterns' quest. While three of them swing, there is more to see above than on it.
func open_lanterns() -> void:
	if not is_inside_tree():
		return
	if _lantern_row().stage == "swing" and lanterns.running():
		_hold_lanterns()
	else:
		SideCardUI.open_for(_scene, FifteenSwingsQuest.ID, lantern_page)


func lantern_page(row: Dictionary) -> Dictionary:
	var out: Dictionary = FifteenSwingsQuest.card(row)
	out.extra = {}
	if row.stage == "swing":
		out.extra[FifteenSwingsQuest.line("see_again")] = func(card: SideCardUI) -> void:
			card.queue_free()
			_let_lanterns_go()
			_then = _hold_lanterns
	elif row.stage in FifteenSwingsQuest.SIGNING:
		out.extra[FifteenSwingsQuest.line("pole")] = func(card: SideCardUI) -> void:
			card.queue_free()
			_then = _hold_lanterns
	return out


func tell(text: String) -> void:
	_scene._toast(text)


## How much rope is between the winch and the player.
func pulled_m() -> float:
	var to: Vector3 = _scene.walker.position - CatchStage.WINCH
	return Vector2(to.x, to.z).length()


func _pull_rope() -> void:
	_pulled.visible = watch is RopeCutWatch
	if not _pulled.visible:
		return
	_pulled.position = CatchStage.WINCH + Vector3.UP * PULLED_FROM_M
	var to: Vector3 = _scene.walker.position + Vector3.UP * PULLED_TO_M - _pulled.position
	_pulled.basis = Basis(Quaternion(Vector3.DOWN, to.normalized())) * Basis.from_scale(Vector3(1.6, maxf(to.length(), 0.05), 1.6))


func _close_page(quest: String = MindTheNetQuest.ID) -> void:
	for page: Node in _scene.find_children("*", "SideCardUI", false, false):
		if (page as SideCardUI).quest == quest:
			page.queue_free()


func _shown(attempt: int, mine: bool) -> void:
	if mine:
		open(attempt)
	elif attempt != BAG_TRY:
		_scene._toast(MindTheNetQuest.line("try_%d" % attempt))
		_reading_s = _scene._toast_left


func use(spot: String) -> void:
	if spot == "winch":
		_use_winch()
		return
	if spot == "gus":
		_put_away()
		if GusWaitsQuest.here(GameState):
			open_gus()
		else:
			_scene._toast(CircusTank.line("drum_idle"))
		return
	_put_away()
	if spot == "pole" and _use_lanterns():
		return
	var at: String = MindTheNetQuest.stage(GameState)
	if spot == "pole" and at not in ["asked", "dropped"]:
		_scene._toast(MindTheNetQuest.worded(CircusTank.line("pole_idle")))
	elif at == "" and not MindTheNetQuest.offered(GameState):
		_scene._toast(CircusTank.line("visit"))
	else:
		open()


## The pole lets the lanterns go, once there are any. Says whether it did anything.
func _use_lanterns() -> bool:
	var row: Dictionary = _lantern_row()
	if row.stage == "all":
		_then = _hold_lanterns
	elif row.stage == "cut" and FifteenSwingsQuest.next_cut(row) == 0:
		_start_lanterns()
	elif row.stage in ["swing", "done"]:
		open_lanterns()
	else:
		return false
	return true


func _use_winch() -> void:
	var row: Dictionary = GameState.side_state[StandUpQuest.ID]
	if watch is RopeWatch or watch is RopeCutWatch:
		return
	_put_away()
	if FifteenSwingsQuest.next_cut(_lantern_row()) != 0:
		_then = _hold_cutter
	elif _gus().stage == "cut":
		_then = _hold_gus
	elif row.stage in StandUpQuest.LOOSE:
		_then = _hold_watch.bind(true)
	elif StandUpQuest.hung(row):
		_scene._toast(CircusTank.line("winch_holds").format({"m": SP811.number(_rope_set_m(), 1)}))
	else:
		_scene._toast(CircusTank.line("winch_idle"))


## Opens the page. After a try, it starts with what the flyer says about it.
func open(after: int = BAG_TRY) -> void:
	if not is_inside_tree():
		return
	if CircusOpening.about():
		SideCardUI.open_for(_scene, OpeningNightQuest.ID, opening.page)
	elif _about_lanterns():
		open_lanterns()
	elif _about_gus():
		open_gus()
	elif StandUpQuest.stage(GameState) != "" or StandUpQuest.offered(GameState):
		SideCardUI.open_for(_scene, StandUpQuest.ID, stand_page)
	elif TenSwingsQuest.stage(GameState) != "" or TenSwingsQuest.offered(GameState):
		SideCardUI.open_for(_scene, TenSwingsQuest.ID, swing_page)
	else:
		SideCardUI.open_for(_scene, MindTheNetQuest.ID, page.bind(after))


func open_gus() -> void:
	if is_inside_tree():
		SideCardUI.open_for(_scene, GusWaitsQuest.ID, gus_page)


func swing_page(row: Dictionary) -> Dictionary:
	var out: Dictionary = TenSwingsQuest.card(row)
	if TenSwingsQuest.may_time(row):
		var done: bool = row.stage == "done"
		out.extra = {TenSwingsQuest.line("warm" if done else "take"): _take_watch}
		if SwingWatch.by_zaza():
			out.lines.append(TenSwingsQuest.line("zaza_times"))
	# A question has its answers on the page, and no room for more.
	if row.stage not in TenSwingsQuest.ASKING:
		var extra: Dictionary = out.get("extra", {})
		extra[MindTheNetQuest.line("again")] = _watch_again
		out.extra = extra
	return out


func stand_page(row: Dictionary) -> Dictionary:
	var out: Dictionary = StandUpQuest.card(row)
	out.extra = {}
	if row.stage in StandUpQuest.TIMING:
		out.extra[StandUpQuest.line("take")] = _take_watch.bind(true)
		if SwingWatch.by_zaza():
			out.lines.append(TenSwingsQuest.line("zaza_times"))
	if row.stage not in StandUpQuest.ASKING:
		out.extra[TenSwingsQuest.line("warm")] = _take_watch
		out.extra[MindTheNetQuest.line("again")] = _watch_again
	return out


func gus_page(row: Dictionary) -> Dictionary:
	var out: Dictionary = GusWaitsQuest.card(row)
	out.extra = {}
	if GusWaitsQuest.job(row) != "":
		out.extra[GusWaitsQuest.line("signs" if row.stage in GusWaitsQuest.SIGNING else "take")] = _take_gus
		if SwingWatch.by_zaza():
			out.lines.append(GusWaitsQuest.line("no_hands"))
	if row.stage in ["", "asked"]:
		out.extra[TenSwingsQuest.line("warm")] = _take_watch
		out.extra[MindTheNetQuest.line("again")] = _watch_again
	elif row.stage in ["caught", "done"]:
		out.extra[GusWaitsQuest.line("see_again")] = _catch_again
	return out


func _catch_again(card: SideCardUI) -> void:
	card.queue_free()
	var who: String = "dell" if _gus().stage == "caught" else GusWaitsQuest.flyer()
	play([CATCH + FLYERS.find(who)], open_gus)


func _take_gus(card: SideCardUI) -> void:
	card.queue_free()
	_then = _hold_gus


## The stopwatch for his drum, the winch, or the signs, whichever is wanted now.
func _hold_gus() -> void:
	if _gus().stage == "cut":
		_hold(CutWatch.new(), true)
	else:
		_hold(GusWatch.new(), false)


func _take_watch(card: SideCardUI, rope: bool = false) -> void:
	card.queue_free()
	_then = _hold_watch.bind(rope)


## The stopwatch for "Ten Swings", or with `rope` the one for "Stand Up".
func _hold_watch(rope: bool = false) -> void:
	_hold(RopeWatch.new() if rope else SwingWatch.new(), rope)


func _hold_cutter() -> void:
	_hold(RopeCutWatch.new(), false)


## `high` shows the winch's wheel as well.
func _hold(new_watch: SwingWatch, high: bool) -> void:
	watch = new_watch
	watch.room = self
	_view_at = ROPE_AT if high else WATCH_AT
	_view_height_m = ROPE_HEIGHT_M if high else WATCH_HEIGHT_M
	watch.finished.connect(func() -> void:
		_put_away()
		_then = open)
	watch.put_away.connect(_put_away)
	add_child(watch)
	# The key hint would offer the key that now works the stopwatch.
	_scene._hint.visible = false


func _put_away() -> void:
	if watch != null:
		watch.queue_free()
		watch = null
		opening.ends()
		_scene._hint.visible = true


## Turns the view to the swings while somebody holds the stopwatch, and back again afterwards.
func _look(delta: float) -> void:
	var to: float = 1.0 if watch != null else 0.0
	_turned = to if GameSettings.reduced_effects() else move_toward(_turned, to, delta / TURN_S)
	if _turned == 0.0:
		_drop_view()
		return
	var usual: IsoCamera = _scene.camera
	if view == null:
		view = IsoCamera.new()
		view.fade_occluders = false
		add_child(view)
		view.current = true
		_scene.walker.camera = view
	var k: float = smoothstep(0.0, 1.0, _turned)
	view.rotation_degrees = Vector3(lerpf(usual.pitch_deg, WATCH_PITCH, k), lerpf(usual.yaw_deg, 0.0, k), 0)
	view.show_height(lerpf(usual.ortho_size_m, _view_height_m, k))
	var from: Vector3 = usual.global_position - usual.global_basis.z * usual.distance_m
	view.global_position = from.lerp(to_global(_view_at), k) + view.global_basis.z * view.distance_m
	for part: Node3D in _east:
		part.visible = k > 0.7


func _drop_view() -> void:
	_turned = 0.0
	if view == null:
		return
	view.queue_free()
	view = null
	_scene.camera.current = true
	_scene.walker.camera = _scene.camera
	for part: Node3D in _east:
		part.visible = false


## Everybody who swings evenly now, so that they can be timed. Whoever times the warm-up goes on seeing it,
## whatever a friend starts meanwhile.
func _swingers() -> Array[String]:
	if watch != null and watch.quest() == TenSwingsQuest.ID:
		return TenSwingsQuest.swingers(GameState.side_state[TenSwingsQuest.ID])
	if _lanterns_only():
		return []  # Everybody is looking at the lanterns.
	if watch is GusWatch or (_about_gus() and _gus().stage in ["asked", "why", "choose", "beat"]):
		return ["bruno"]
	if _gus().stage == "cut":
		return ["bag"]
	var row: Dictionary = GameState.side_state[StandUpQuest.ID]
	if row.stage in ["asked", "why"]:
		return ["stand"]
	if row.stage in ["rope", "rule", "dream", "told"] or (row.stage == "done" and watch is RopeWatch):
		return ["bag"]
	return TenSwingsQuest.swingers(GameState.side_state[TenSwingsQuest.ID])


## Whether nobody swings because of the lanterns. Whoever times the bag or Bruno goes on seeing them.
func _lanterns_only() -> bool:
	return watch is LanternWatch or (_about_lanterns() and not watch is RopeWatch and not watch is GusWatch)


func _rope_set_m() -> float:
	if _gus().stage == "cut":
		return GusWaitsQuest.length_m(GusWaitsQuest.place_of(_gus()))
	var row: Dictionary = GameState.side_state[StandUpQuest.ID]
	return StandUpQuest.length_m(StandUpQuest.place_of(row)) if StandUpQuest.hung(row) else 0.0


func rope_settled() -> bool:
	return is_equal_approx(_rope_m, _rope_set_m())


## Whether this player is near enough to turn the winch's handle.
func at_winch() -> bool:
	var to: Vector3 = _scene.walker.position - _scene.area.cell_to_world(CircusTank.WINCH)
	return Vector2(to.x, to.z).length() <= WalkArea.REACH_M


## The winch moves the bag, and the bag goes on swinging.
func _wind(delta: float) -> void:
	var to: float = _rope_set_m()
	_rope_m = move_toward(_rope_m, to, ROPE_M_S * delta) if _rope_m > 0.0 and to > 0.0 else to
	if _rope_m > 0.0:
		_bag_turn = fposmod(_bag_turn + TAU * delta / StandUpQuest.period_s(_rope_m), TAU)


## How far everybody who can be timed swings now. Dell and Bruno keep the same time, so they stay side by side.
func _angles() -> Dictionary[String, float]:
	var out: Dictionary[String, float] = {}
	var now: Array[String] = _swingers()
	for who: String in _since.keys():
		if who not in now:
			_since.erase(who)
			if who == "bruno":
				_bruno_rests = _time
	for who: String in now:
		if not _since.has(who):
			_since[who] = _time
		out[who] = deg_to_rad(TenSwingsQuest.tune().gentle_deg) * smoothstep(0.0, WARM_S, _time - _since[who]) * cos(_turn_of(who))
	# Without any angle at all he would swing as in the act.
	if _lanterns_only():
		out["bruno"] = deg_to_rad(TenSwingsQuest.tune().gentle_deg) * (1.0 - smoothstep(0.0, WARM_S, _time - _bruno_rests)) * cos(_turn_of("bruno"))
	if opening.bruno_is_down():
		out["bruno"] = 0.0
	return out


func _turn_of(who: String) -> float:
	if who == "bag":
		return _bag_turn
	return TAU * _time / (StandUpQuest.standing_s() if who == "stand" else TenSwingsQuest.warm_s(GameState))


## Gus got a sign.
func gus_hits() -> void:
	_beat_at = _time + ARM_S


## When Gus hits his drum again by himself: while he shows his beat from Earth, and in the act.
## The first beat always comes when Bruno is nearest to the flyers.
func _next_beat() -> float:
	if act != null:
		if act.shows[0] < CATCH:
			return INF
		if act.shows[0] >= CircusOpening.TURN:
			return _time + opening.next_beat_s(act.shows[0], act.t) - act.t
		for beat: float in [CleanCatch.FIRST_S, CleanCatch.catch_s(stage.ropes)]:
			if beat > act.t:
				return _time + beat - act.t
		return INF
	if opening.turn != null:
		return _time + opening.turn.next_beat_s() - opening.turn.t
	var at: String = _gus().stage
	if at not in ["asked", "why"] or not _about_gus():
		return INF
	var swing: float = TenSwingsQuest.swing_s()
	if at == "asked" and _time - drummer.last_s < GusWaitsQuest.tune().drum_s:
		return drummer.last_s + GusWaitsQuest.tune().drum_s
	# In the room Bruno is nearest to them halfway through what _turn_of counts.
	var near: float = (ceilf(_time / swing - 0.5) + 0.5) * swing
	if at == "asked":
		return near
	var round_s: float = swing * SHOWS_SWINGS
	near = floorf((_time - swing * 0.5) / round_s) * round_s + swing * 0.5
	for beat: float in [near, near + GusWaitsQuest.tune().drum_s, near + round_s]:
		if beat > _time:
			return beat
	return INF


## Gus and his drum for one frame.
func _drum(delta: float) -> void:
	if not drummer.here:
		return
	if _beat_at == INF:
		_beat_at = _next_beat()
	if _time >= _beat_at:
		drummer.last_s = _beat_at
		drummer.lift = 0.0
		_beat_at = INF
		_sound(&"drum")
		_beat_at = _next_beat()
	var signing: bool = watch is GusWatch and (watch as GusWatch).signing()
	signing = signing or (watch is LanternWatch and (watch as LanternWatch).signing() and lanterns.running())
	drummer.pose(_time, delta, _beat_at, signing)


func _sound(what: StringName) -> void:
	var sounds := _scene.get_node_or_null(^"PlaceSounds") as PlaceSounds
	if sounds != null:
		sounds.ask(what)


func page(row: Dictionary, after: int = BAG_TRY) -> Dictionary:
	var out: Dictionary = MindTheNetQuest.card(row)
	if after != BAG_TRY and row.stage in ["safe", "seen"] and not row.found & MindTheNetQuest.HINT:
		out.lines[0] = MindTheNetQuest.line("try_%d" % after)
		if row.stage == "seen":
			out.lines.insert(1, MindTheNetQuest.line("blame"))
	if watched(row).size() > 0:
		out.extra = {MindTheNetQuest.line("again"): _watch_again}
	return out


## The tries that may be watched again: those seen so far, and all of them once the net is behind us.
static func watched(row: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for attempt: int in MindTheNetQuest.TRIES:
		if row.stage in ["told", "done"] or (row.stage in ["safe", "seen"] and row.found & (1 << attempt)):
			out.append(attempt)
	return out


func _watch_again(card: SideCardUI) -> void:
	card.queue_free()
	play(watched(_row()), open)


## `of` is what CircusOpening needs to know about its own shows.
func play(shows: Array[int], after: Callable, of: Dictionary = {}) -> void:
	_waiting.append([shows, after, of])


## Opens what comes next, once nothing holds the screen or the walker any more. A page or a try that is
## closing still does until it is really gone, and one opened before that would leave the walker
## standing still for good.
func _go_on(delta: float) -> void:
	if act != null or watch != null or RoverController.input_blocked or QuestsUI.other_panel_open(get_tree()):
		return
	_reading_s -= delta
	if _then.is_valid():
		var then: Callable = _then
		_then = Callable()
		then.call()
	elif not _waiting.is_empty() and _reading_s <= 0.0:
		_start(_waiting.pop_front())


func _start(next: Array) -> void:
	_drop_view()
	var view := ActView.new()
	act = view
	view.shows.assign(next[0])
	var show: int = view.shows[0]
	view.over.connect(func() -> void:
		_then = next[1]
		_end()
		if show >= CircusOpening.TURN:
			opening.over(show))
	add_child(view)
	if show >= CircusOpening.TURN:
		view.caption.text = opening.begins(show, next[2])
	var camera := IsoCamera.new()
	camera.pitch_deg = -10.0
	camera.yaw_deg = 0.0
	camera.fade_occluders = false
	view.add_child(camera)
	view.camera = camera
	camera.current = true
	_people_shown(false)
	_beat_at = INF
	_pose_act()


func _end() -> void:
	if act == null:
		return
	act.queue_free()
	act = null
	_beat_at = INF
	_scene.camera.current = true
	_people_shown(true)


func _process(delta: float) -> void:
	_time += delta
	_wind(delta)
	lanterns.tick(delta)
	_pull_rope()
	if watch != null:
		watch.tick(delta)
	_go_on(delta)
	opening.tick(delta)
	if act == null:
		_look(delta)
		_drum(delta)
		stage.hang_ropes(GusWaitsQuest.hung_short(_gus()))
		if not opening.pose():
			stage.rest(_time, MindTheNetQuest.dropped(GameState), _angles(), _rope_m)
		return
	act.t += delta
	var attempt: int = act.shows[0]
	var lands: float = _lands_s(attempt)
	if not act.landed and act.t >= lands:
		act.landed = true
		_sound(&"thump")
	if act.t >= _length_s(attempt) + AFTER_S:
		act.next()
		_beat_at = INF
		if act == null:
			return
	_drum(delta)
	_pose_act()


func _lands_s(attempt: int) -> float:
	if attempt >= CircusOpening.TURN:
		return INF  # CircusOpening hears it.
	if attempt >= CATCH:
		return CleanCatch.lands_s(stage.ropes)
	if attempt == BAG_TRY:
		return CatchAct.tune().wait_s + CatchAct.lowest_s()
	return CatchAct.tune().wait_s + CatchAct.swing_s(attempt) + CatchAct.air_s(attempt)


func _length_s(attempt: int) -> float:
	if attempt >= CircusOpening.TURN:
		return opening.length_s(attempt)
	if attempt >= CATCH:
		return CleanCatch.length_s(stage.ropes)
	return CatchAct.tune().wait_s + CatchAct.bag_s() if attempt == BAG_TRY else CatchAct.length_s(attempt)


func _pose_act() -> void:
	var attempt: int = act.shows[0]
	var wait: float = CatchAct.tune().wait_s
	act.camera.show_height(CATCH_HEIGHT_M if attempt >= CATCH else (ACT_CALM_HEIGHT_M if GameSettings.reduced_effects() else ACT_HEIGHT_M))
	if attempt >= CATCH:
		# The whole act and the drummer, without moving the view.
		stage.hang_ropes(GusWaitsQuest.hung_short(_gus()))
		if attempt >= CircusOpening.TURN:
			opening.pose_show(attempt, act.t)
		else:
			stage.show_catch(FLYERS[attempt - CATCH], minf(act.t, _length_s(attempt)))
		act.camera.rotation_degrees.y = 0.0
		act.camera.position = Vector3(0, 4.8, CatchAct.tune().row_z_m) + act.camera.basis.z * 40.0
		return
	if attempt == BAG_TRY:
		stage.rest(_time, false)
		stage.bag(act.t - wait)
	else:
		stage.show_try(attempt, minf(act.t, CatchAct.length_s(attempt)))
	# The view follows the flyer across and ends where the net and both swings are in it.
	var x: float = -1.6 if attempt == BAG_TRY else lerpf(-1.6, 0.9, smoothstep(wait, wait + 3.4, act.t))
	if GameSettings.reduced_effects():
		x = -0.4
	# The bag comes lowest, so its view does too. The others leave the people on the floor out.
	var y: float = 4.6 if attempt == BAG_TRY else 5.1
	# Two on one bar hide each other from straight on.
	act.camera.rotation_degrees.y = PAIR_YAW if attempt != BAG_TRY and CatchAct.tune().tries[attempt].who.size() > 1 else 0.0
	act.camera.position = Vector3(x, y, CatchAct.tune().row_z_m) + act.camera.basis.z * 40.0

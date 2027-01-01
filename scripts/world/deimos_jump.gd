class_name DeimosJump
extends Node3D
## The long jump on Deimos: an orange springboard, a white line, a sand pit and today's ring in it. Whoever jumps close
## to the line goes farther. Each screen watches its own walker; the host keeps the best jumps (MoonPlay.land).
## +X is along the lane, from the line.

const Models: GDScript = preload("res://scripts/world/moon_play_models.gd")
const BELOW_MPS: float = 0.5
const NEAR_M: float = 2.6
const POST_ALONG_M: float = -5.2
const POST_BESIDE_M: float = -2.3
const SNAIL_BESIDE_M: float = 2.35
const SNAIL_HOME_M: float = 0.9
const SNAIL_MPS: float = 4.5
const PEGS: Array[int] = [6, 8, 10, 12, 14]
## With the minigames off the board jumps by itself this far before the line.
const AUTO_M: float = 0.3

var hub: DeimosHub
var click: Clickable
var ring: Node3D
## The last jump that counted, past the line. -1 before the first one.
var last_cm: int = -1
var flying: bool = false
## With the minigames off: the flat velocity that the jump keeps until it lands.
var _carried := Vector3.ZERO
var flags: Dictionary[String, Node3D] = {}
var record_flag: Node3D
var _record_words: Label3D
var _was_down: bool = false
var _from := Vector2.INF
var _told: bool = false
var _day: int = -1
var _life: float = 0.0
var _give: float = 0.0
var _cushion: Node3D
var _coils: Array[Node3D] = []
var _snail: Node3D
var _tape: Node3D
var _snail_to: float = SNAIL_HOME_M


static func add(to_hub: DeimosHub) -> DeimosJump:
	var made := DeimosJump.new()
	made.name = "LongJump"
	made.hub = to_hub
	made.position = MoonPlay.lane_point(0.0)
	made.rotation.y = PI / 4
	to_hub.add_child(made)
	made._build()
	return made


## What has to stay clear of rocks: points along the lane, with what stands beside it.
static func clear_spots() -> Array[Vector3]:
	var out: Array[Vector3] = [MoonPlay.lane_point(POST_ALONG_M, POST_BESIDE_M)]
	var along := -MoonPlay.number("jump", "run_up_m")
	while along <= MoonPlay.number("jump", "pit_to_m") + 1.0:
		out.append(MoonPlay.lane_point(along))
		along += 1.5
	return out


## Whether a prop of ZoneScatter's list stands clear of the lane.
static func away(prop: Dictionary) -> bool:
	var at: Vector2 = MoonPlay.on_lane(ZoneScatter.transform_of(prop, ZoneScatter.MOON_GRID_SIZE).origin)
	return absf(at.y) > 4.2 or at.x < -MoonPlay.number("jump", "run_up_m") - 2.0 or at.x > MoonPlay.number("jump", "pit_to_m") + 2.0


func _build() -> void:
	Models.piece(self, "Board", Models.board)
	_cushion = Models.piece(self, "Cushion", Models.cushion)
	for at: Vector3 in [Vector3(-1.86, 0.08, -1.28), Vector3(-1.86, 0.08, 1.28), Vector3(0.02, 0.08, -1.28), Vector3(0.02, 0.08, 1.28)]:
		_coils.append(Models.piece(self, "Coil", Models.coil, at))
	Models.piece(self, "Pit", Models.pit)
	ring = _moving(Models.piece(self, "Ring", Models.ring))
	var half := MoonPlay.number("jump", "half_width_m") + 0.55
	for m: int in PEGS:
		Models.piece(self, "Peg%d" % m, Models.peg, Vector3(m, 0, -half))
		add_child(TunnelLook.label("%d m" % m, Vector3(m, 0.95, -half), MoonLook.SCREEN_GLOW))
	Models.piece(self, "Post", Models.post, Vector3(POST_ALONG_M, 0, POST_BESIDE_M))
	hub.add_child(hub._label(MoonPlay.word("jump_sign"), MoonPlay.lane_point(POST_ALONG_M, POST_BESIDE_M) + Vector3.UP * 2.25))
	click = hub._clickable(Clickable.new(), MoonPlay.lane_point(POST_ALONG_M, POST_BESIDE_M) + Vector3.UP * 0.9, Vector3(1.5, 1.8, 1.5), "", MoonPlay.word("jump_verb"), is_near)
	click.name = "LongJumpClick"
	click.clicked.connect(explain)
	_snail = Models.piece(self, "Snail", Models.snail, Vector3(SNAIL_HOME_M, 0, SNAIL_BESIDE_M))
	_tape = Models.piece(self, "Tape", Models.tape, Vector3(0, 0.25, SNAIL_BESIDE_M))
	Models.piece(self, "Hook", Models.hook, Vector3(0, 0.19, SNAIL_BESIDE_M))
	record_flag = _moving(Models.piece(self, "RecordFlag", Models.flag_best))
	_record_words = TunnelLook.label("", Vector3(0, 2.35, 0), Models.GOLD)
	record_flag.add_child(_record_words)
	GameState.stray_cases_changed.connect(refresh)
	refresh()


## The ring and the flags stand somewhere else every day, so the hub's trail must not go by them.
func _moving(piece: Node3D) -> Node3D:
	piece.set_meta(ZoneTrailsOpen.DAILY_META, true)
	return piece


func ring_m() -> float:
	return MoonPlay.ring_m(GameState.world_seed, GameClock.get_day_index())


## The flags and the ring as the record has them.
func refresh() -> void:
	_day = GameClock.get_day_index()
	var me: String = GameState.local_player_id
	var now := MoonPlay.today(GameState)
	click.hint = MoonPlay.word("jump_hint") % (SP811.number(ring_m(), 1) + " m")
	ring.position = Vector3(ring_m(), 0.13, 0)
	var far := MoonPlay.number("jump", "half_width_m") + 0.5
	for who: String in flags.keys():
		if not now.jumps.has(who):
			flags[who].queue_free()
			flags.erase(who)
	var best: Dictionary = now.record
	var row := 0
	for who: String in now.jumps:
		if not flags.has(who):
			flags[who] = _moving(Models.piece(self, "Flag", Models.flag))
			flags[who].add_child(TunnelLook.label("", Vector3.ZERO, MoonLook.SCREEN_GLOW))
		flags[who].position = Vector3(now.jumps[who] / 100.0, 0, far)
		var words := flags[who].get_child(0) as Label3D
		words.text = "%s, %s" % ["You" if who == me else CoopUI.player_name(who), MoonPlay.meters(now.jumps[who])]
		# In front of the flags, so that they don't lie over the sand. The record flag has the same words already.
		words.position = Vector3(0, 0.1, 0.75 + row * 0.6)
		words.visible = best.get("who") != who or best.get("cm") != now.jumps[who]
		row += int(words.visible)
	record_flag.visible = not best.is_empty()
	if not best.is_empty():
		record_flag.position = Vector3(best.cm / 100.0, 0, -far - 0.75)
		_record_words.text = MoonPlay.word("jump_record_gone") % MoonPlay.meters(best.cm) if best.who == "" \
				else MoonPlay.word("jump_record") % ["You" if best.who == me else CoopUI.player_name(best.who), MoonPlay.meters(best.cm)]


# --- The sign ---------------------------------------------------------------------

func is_near() -> bool:
	var walker: PhobosWalker = hub.walker
	return walker != null and Vector2(walker.global_position.x - click.position.x, walker.global_position.z - click.position.z).length() <= NEAR_M \
			and not hub._busy and not hub._leaving and not hub._entering_deep and hub._has_trip()


func pick() -> Clickable:
	return click if Clickable.hovered in [null, click] and is_near() and not hub.walker.asleep and not RoverController.input_blocked \
			and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree()) else null


func explain() -> void:
	if not is_near():
		hub._toast(Shuttle.text("hub_too_far"))
		return
	var far := SP811.number(ring_m(), 1) + " m"
	if MinigameSettings.mode() == MinigameSettings.Mode.OFF:
		hub._toast(MoonPlay.word("jump_how_off") % far)
	else:
		hub._toast(MoonPlay.word("jump_how") % [Controls.prompt(&"rover_till"), far])


# --- The jump ---------------------------------------------------------------------

func _on_board(at: Vector2) -> bool:
	return at.x >= -MoonPlay.number("jump", "board_m") - 0.1 and at.x <= 1.0 and absf(at.y) <= MoonPlay.number("jump", "half_width_m")


## The walker's tick comes after this one, so what is read here is where the last tick left it.
func _physics_process(_delta: float) -> void:
	var walker: PhobosWalker = hub.walker
	if walker == null:
		return
	var at := MoonPlay.on_lane(walker.global_position)
	var down: bool = walker.is_on_floor()
	var along: float = Vector2(walker.velocity.x, walker.velocity.z).dot(MoonPlay.ALONG)
	if flying:
		if down:
			flying = false
			_land(at)
		elif _carried != Vector3.ZERO:
			walker.velocity = Vector3(_carried.x, walker.velocity.y, _carried.z)
	elif _was_down and not down and walker.velocity.y > BELOW_MPS and along > BELOW_MPS and _on_board(_from):
		if _from.x > MoonPlay.number("jump", "over_m"):
			hub._toast(MoonPlay.word("jump_over"))
		else:
			_take_off(_from)
	elif down and _on_board(at):
		if walker.tethered:
			if not _told:
				_told = true
				hub._toast(MoonPlay.word("jump_tether") % Controls.prompt(&"moon_tether"))
		elif MinigameSettings.mode() == MinigameSettings.Mode.OFF and along > 1.0 and at.x >= -AUTO_M and at.x <= 0.1:
			walker.velocity.y = BELOW_MPS
			walker.move_and_slide()
			_take_off(at)
			down = false
	_was_down = down
	if down:
		_from = at


## The board gives the jump more, the closer to the line it began. With the minigames off it gives just what the ring takes,
## at full walking pace however far the stick is pushed, and carries the player all the way.
func _take_off(from: Vector2) -> void:
	var mode: int = MinigameSettings.mode()
	var up: float = MoonGravity.jump_mps(Shuttle.DEIMOS) + MoonPlay.number("jump", "spring_mps") * MoonPlay.spring(maxf(-from.x, 0.0), mode)
	_carried = Vector3.ZERO
	if mode == MinigameSettings.Mode.OFF:
		var way := MoonPlay.lane_point(ring_m()) - MoonPlay.lane_point(from.x, from.y)
		var pace := MoonGravity.speed_mps(Shuttle.DEIMOS)
		_carried = way.normalized() * pace
		up = way.length() / pace * MoonGravity.fall_mps2(Shuttle.DEIMOS) * 0.5
		hub.walker.velocity = _carried
	hub.walker.velocity.y = up
	flying = true
	_give = 1.0
	_sound(&"spool")


func _land(at: Vector2) -> void:
	var most := MoonPlay.number("jump", "most_m")
	if at.x < 0.01 or at.x > most:
		return
	if absf(at.y) > MoonPlay.number("jump", "half_width_m") + 1.2:
		hub._toast(MoonPlay.word("jump_beside"))
		return
	var me: String = GameState.local_player_id
	var day := GameClock.get_day_index()
	var cm := roundi(at.x * 100.0)
	last_cm = cm
	_snail_to = at.x
	_sound(&"thump")
	MeetingsView.puff(self, Vector3(at.x, 0.2, at.y))
	var now := MoonPlay.today(GameState)
	var best: int = now.jumps.get(me, 0)
	var in_ring: bool = Vector2(at.x - ring_m(), at.y).length() <= MoonPlay.ring_wide(MinigameSettings.mode())
	var first: bool = in_ring and me not in now.ring
	if cm > best or first:
		var problem: String = await FarmCommands.request(&"land_long_jump", [day, cm, in_ring])
		if not is_inside_tree():
			return
		if problem != "":
			hub._toast(problem)
			return
	var far := MoonPlay.meters(cm)
	if in_ring:
		hub._toast(MoonPlay.word("jump_ring") % far)
		_sound(&"stamp")
	elif cm > best:
		hub._toast(MoonPlay.word("jump_best") % far)
	else:
		hub._toast(MoonPlay.word("jump_plain") % [far, MoonPlay.meters(best)])


func _sound(what: StringName) -> void:
	var sounds := hub.get_node_or_null(^"PlaceSounds") as PlaceSounds
	if sounds != null:
		sounds.ask(what)


func _process(delta: float) -> void:
	_life += delta
	if GameClock.get_day_index() != _day:
		refresh()
	var still: bool = GameSettings.reduced_effects()
	var wide := MoonPlay.ring_wide(MinigameSettings.mode())
	ring.scale = Vector3(wide, 1.0, wide) * (1.0 if still else 1.0 + 0.03 * sin(_life * 3.0))
	# The board goes down and comes up again.
	_give = move_toward(_give, 0.0, delta * 1.6)
	var dip := 0.0 if still else sin(_give * PI * 5.0) * _give
	_cushion.position.y = dip * 0.05
	for spring: Node3D in _coils:
		spring.scale.y = 1.0 + dip * 0.22
	# The snail goes to where one came down, with the tape out behind it.
	var from: float = _snail.position.x
	_snail.position.x = _snail_to if still else move_toward(from, _snail_to, SNAIL_MPS * delta)
	var moved := _snail.position.x != from
	_snail.position.y = absf(sin(_life * 16.0)) * 0.025 if moved else 0.0
	_snail.rotation.z = sin(_life * 16.0) * 0.03 if moved else 0.0
	_snail.scale.y = 1.0 if moved or still else 1.0 + sin(_life * 2.2) * 0.015
	_tape.scale.x = maxf(_snail.position.x - 0.42, 0.01)

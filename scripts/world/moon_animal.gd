class_name MoonAnimal
extends Node3D
## An animal one can meet on a moon or in a room (MoonMeetings, RoomAnimal): it stands about, turns to whoever comes
## near, and has a small game. Each screen moves its own. The host says whether a try was right
## (GameState.meet_moon_animal). Whoever has met it today can go on playing, for nothing.

enum Stage { IDLE, READY, PLAY, CHOOSE, SHOW }

const Art: GDScript = preload("res://scripts/world/moon_animal_models.gd")
const NOTICE_M: float = 5.5
const FAR_M: float = 9.0
const TURN_RAD_S: float = 5.0
const CLOSER_PER_S: float = 1.7
## To the right in the picture, along the floor, and toward the camera.
const ACROSS := Vector3(0.7071, 0.0, -0.7071)
const TO_CAMERA := Vector3(0.7071, 0.0, 0.7071)

var hub: PhobosHub
var kind: String = ""
var click: Clickable
var stage: Stage = Stage.IDLE
var turn: int = 0
var day: int = -1
var plan: Dictionary = {}
var near_m: float = 3.2
var far_m: float = FAR_M
var good: bool = false
## Seconds in this stage, and since it was built.
var _clock: float = 0.0
var _life: float = 0.0
var _close: float = 0.0
var _wide_m: float = 0.0
var _answered: bool = false
var _reply: String = ""


func _init(in_hub: PhobosHub, of_kind: String, at: Vector3) -> void:
	add_to_group(HeroNotice.ALIVE)
	hub = in_hub
	kind = of_kind
	name = of_kind.to_pascal_case()
	position = at


## Adds it to its hub, with the box one clicks on.
func settle(size: Vector3) -> void:
	place().add_child(self)
	click = make_click(Vector3.UP * size.y * 0.5, size, words().verb)
	click.name = name + "Click"
	click.clicked.connect(use)


# --- The place it is in. RoomAnimal has its own answers. ---

func place() -> Node3D:
	return hub


func player() -> Node3D:
	return hub.walker


func lens() -> IsoCamera:
	return hub.camera


func tell(text: String) -> void:
	hub._toast(text)


func is_leaving() -> bool:
	return hub._leaving


func is_busy() -> bool:
	return hub._busy


func is_asleep() -> bool:
	return hub.walker.asleep


func too_far() -> String:
	return Shuttle.text("hub_too_far")


## Something else to click on, `at` from the animal. The words with the key hang over it while pick() names it.
func make_click(at: Vector3, size: Vector3, verb: String) -> Clickable:
	var made := Clickable.new()
	return hub._clickable(made, position + at, size, verb, verb, func() -> bool: return has_prompt() and pick() == made)


## Stops whoever walks into it, as a post `wide_m` across and as high as the walker.
func make_solid(wide_m: float, at: Vector3 = Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.input_ray_pickable = false
	body.collision_layer = 1
	body.position = at + Vector3.UP
	var shape := CollisionShape3D.new()
	var post := CylinderShape3D.new()
	post.radius = wide_m * 0.5
	post.height = 2.0
	shape.shape = post
	body.add_child(shape)
	add_child(body)


## Its place sign.
func make_sign(high_m: float) -> Label3D:
	var made := TunnelLook.label(words().sign, position + Vector3.UP * high_m, MoonLook.SCREEN_GLOW)
	place().add_child(made)
	return made


## The sign is gone while the key's own words hang there, and while it plays.
func shows_sign() -> bool:
	return stage == Stage.IDLE and not (hub._verb_prompt.visible and distance() <= near_m)


## Whether the words with the key hang over it.
func has_prompt() -> bool:
	return true


func words() -> Dictionary:
	return MoonMeetings.words(kind)


func distance() -> float:
	if player() == null:
		return INF
	var off := player().global_position - global_position
	return Vector2(off.x, off.z).length()


func is_playing() -> bool:
	return stage in [Stage.READY, Stage.PLAY, Stage.CHOOSE]


## Whether the key and the button are for it alone. Also while it shows how the try went, for somebody who still stands
## there: one press too many on the last card or lamp must not fly them home.
func holds_key() -> bool:
	return is_playing() or (stage == Stage.SHOW and distance() <= near_m)


## Another animal of the same hub that has a game on. None in a room, which has one animal.
func _other_playing() -> bool:
	return hub != null and hub._playing_animal() not in [null, self]


## Whether the player is free to do anything with it.
func is_free() -> bool:
	return not _other_playing() and not is_leaving() and not is_busy() and not is_asleep() and not RoverController.input_blocked \
			and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree())


## What the key works on now. Null when that is nothing of this animal's.
func pick() -> Clickable:
	if stage != Stage.IDLE or not is_free() or distance() > near_m or Clickable.hovered not in [null, click]:
		return null
	return click


## What the key works on when there is more than one thing to choose: the one under the mouse, or else the nearest.
func nearest_click(clicks: Array[Clickable]) -> Clickable:
	if not is_free() or distance() > near_m:
		return null
	if Clickable.hovered != null:
		return Clickable.hovered if Clickable.hovered in clicks else null
	var best: Clickable = null
	for one: Clickable in clicks:
		if best == null or one.position.distance_squared_to(player().position) < best.position.distance_squared_to(player().position):
			best = one
	return best


## The click, the key and the pad all end up here.
func use() -> void:
	if stage != Stage.IDLE or not is_free():
		return
	if distance() > near_m:
		tell(too_far())
		return
	make_plan()
	go(Stage.READY)
	tell(words().ready)


func make_plan() -> void:
	day = GameClock.get_day_index()
	plan = MoonMeetings.plan(GameState.world_seed, kind, day, turn)


func go(to: Stage) -> void:
	stage = to
	_clock = 0.0
	arm()


## Lets only that be clicked on which does something in this stage.
func arm() -> void:
	click.enabled = stage == Stage.IDLE


## Asks the host about `answer`. A second go on the same day is only for fun, so nobody is asked.
func ask(answer: int) -> void:
	_answered = false
	var hoped := MoonMeetings.reply(plan, answer)
	var said: String = hoped.line
	if not GameState.met_today(kind, GameState.local_player_id):
		said = await FarmCommands.request(&"meet_moon_animal", [kind, day, turn, answer])
	if not is_inside_tree() or not is_playing():
		return
	_reply = _as_seen(hoped.line, said)
	good = hoped.good and said.begins_with(hoped.line)
	_answered = true


## The words to show for what was said; `judged` is the line this screen expected. For games that send
## the host something other than what the player did.
func _as_seen(_judged: String, said: String) -> String:
	return said


func show_reply(puff_at: Vector3) -> void:
	tell(_reply)
	go(Stage.SHOW)
	if good:
		MeetingsView.puff(self, puff_at)


func finish() -> void:
	turn = (turn + 1) % (MoonMeetings.MOST_TURNS + 1)
	go(Stage.IDLE)


func give_up() -> void:
	tell(words().far)
	finish()


func _process(delta: float) -> void:
	_life += delta
	_clock += delta
	if is_playing() and distance() > far_m:
		give_up()
	_move(delta)
	_look(delta)


## What the animal does this frame.
func _move(_delta: float) -> void:
	pass


## The picture comes closer while one plays, and goes back after.
func _look(delta: float) -> void:
	var camera := lens()
	if camera == null:
		return
	if _wide_m == 0.0:
		_wide_m = camera.ortho_size_m
	if stage == Stage.IDLE and _other_playing():
		_close = 0.0  # the picture is for the other one now
		return
	var want := float(wants_close() and not is_leaving())
	var was := _close
	_close = want if GameSettings.reduced_effects() else move_toward(_close, want, delta * CLOSER_PER_S)
	if _close == 0.0 and was == 0.0:
		return
	var share := smoothstep(0.0, 1.0, _close)
	camera.show_height(lerpf(_wide_m, view_m(), share))
	_aim(camera, share)


func wants_close() -> bool:
	return stage != Stage.IDLE


func view_m() -> float:
	return 11.0


func _aim(_camera: IsoCamera, _share: float) -> void:
	pass


## The way it turns to: the player when they are near, or else wherever it likes to look.
func heading(from: Vector3, idle_turn: float) -> float:
	var off := player().global_position - from
	off.y = 0.0
	if off.length() > NOTICE_M or off.length() < 0.3:
		return idle_turn
	return atan2(-off.x, -off.z)


## True for a moment every few seconds.
func blinks(later_s: float = 0.0) -> bool:
	return fposmod(_life + later_s, 3.7) < 0.13 or fposmod(_life + later_s, 9.1) < 0.12


static func beat(at: float, from: float, to: float) -> float:
	return clampf((at - from) / (to - from), 0.0, 1.0)

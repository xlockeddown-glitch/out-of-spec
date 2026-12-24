class_name DipTest
extends Node3D
## The dip baths' stopwatch: a cold thermometer goes into the hot tub, and the player stops it at
## the right moment. It is only ever on this player's own screen. The host can't see it, so it
## checks the stage and the place alone; a stop costs nothing and pays nothing.

const NAME: String = "DipTest"
const SPEED: float = 10.0  ## [PLACEHOLDER] The right moment comes after 6 real seconds.
const FIRST_C: float = 68.0
const LAST_C: float = 73.0
const MISSES: int = 3  ## After these Tibby counts, and the next stop is always good.
const TUB_AT := Vector3(15.6, 0.0, -2.0)
const FRESHEN_S: float = 0.5

## Kept between visits, so walking out doesn't take Tibby's help away.
static var misses: int = 0

var running: bool = false
var seconds: float = 0.0
var _scene: WalkAreaScene
var _shown: Node3D
var _label: Label3D
var _fresh_in: float = 0.0


static func of(scene: WalkAreaScene) -> DipTest:
	return scene._root.get_node("MaybeYardRoom/" + NAME) as DipTest


static func put_in(room: Node3D, scene: WalkAreaScene) -> void:
	var made := DipTest.new()
	made.name = NAME
	made.position = TUB_AT
	made._scene = scene
	room.add_child(made)


func _ready() -> void:
	GameState.side_changed.connect(_freshen)


func _freshen() -> void:
	YardQuests.freshen(_scene)


static func value_at(after_s: float) -> float:
	return YardQuests.HOT_C - (YardQuests.HOT_C - YardQuests.COLD_C) * exp(-after_s / YardQuests.LAG_S)


func hint_key() -> String:
	if not running:
		return "dip"
	return "counted" if misses >= MISSES else "stop"


func press() -> void:
	if _scene.has_meta(&"yard_asking"):
		return
	if not running:
		_start()
		return
	var value: float = value_at(seconds)
	end()
	if misses >= MISSES or (value >= FIRST_C and value <= LAST_C):
		misses = 0
		await YardQuests.send(_scene, &"side_read", YardQuests.DIP)
		return
	misses += 1
	var said: String = YardQuests.line("again") % YardQuests.DIPPED_C
	_scene._toast(said if misses < MISSES else said + " " + YardQuests.line("helped"))


func _start() -> void:
	running = true
	seconds = 0.0
	_shown = Node3D.new()
	add_child(_shown)
	MaybeYardProps.drum(_shown, Vector3(0, 1.45, 0), 0.07, 1.7, MaybeYardProps.CREAM)
	MaybeYardProps.ball(_shown, Vector3(0, 2.35, 0), Vector3.ONE * 0.26, MaybeYardProps.RED)
	_label = MaybeYardProps.words(_shown, "", Vector3(0, 2.85, 0), MaybeYardProps.CREAM, 0.006)
	_label.outline_size = 12
	_label.outline_modulate = MaybeYardProps.INK
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_write()
	_scene._toast_left = 0.0  # An old line would hide what the next press does.
	YardQuests.freshen(_scene)


func end() -> void:
	if not running:
		return
	running = false
	_shown.queue_free()
	_shown = null
	YardQuests.freshen(_scene)


func _write() -> void:
	_label.text = "%.1f °C   %d s" % [value_at(seconds), floori(seconds)]


func _process(delta: float) -> void:
	_fresh_in -= delta
	if _fresh_in <= 0.0:  # The day can end while the oven still offers its choice.
		_fresh_in = FRESHEN_S
		YardQuests.freshen(_scene)
	if not running:
		return
	var at: Vector3 = _scene.area.cell_to_world(MaybeYard.CELLS.dip_baths)
	# _dist and not _near: walking away ends it without a word.
	if YardQuests.spot_act("dip_baths") != "dip" or _scene._dist(at) > WalkArea.REACH_M or QuestsUI.other_panel_open(get_tree()):
		end()
		return
	seconds += delta * SPEED
	_write()

class_name HostWaitSign
extends CanvasLayer
## On a friend's screen: nothing has come from the host for a while, so what stands still here is the line
## and not the farm. The same sign in every scene. It goes with the first word from the host. It never
## blinks, and the mouse goes through it. CoopScenes keeps it.

## [PLACEHOLDER] The words.
const WAITING: String = "WAITING FOR THE HOST"
## [PLACEHOLDER] A line that only loses a packet now and then is never this quiet (CoopSession.PULSE_MS).
const AFTER_MS: int = 2000
## Over the panels (90) and under SceneSwitcher's fade (100).
const LAYER: int = 95
## Below CoopUI's strip, which says who is in.
const TOP: float = 44.0
const WORDS: int = 22
## On a small window the words are at least this many pixels of the screen.
const SMALL_WORDS: float = 12.0

## Only tests set another.
var session: Node

var _chip: PanelContainer


func _init(with_session: Node = null) -> void:
	session = with_session
	name = "HostWaitSign"
	layer = LAYER
	# A paused game waits for the host too.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_top = TOP
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.theme = ScopeTheme.theme()
	add_child(row)
	_chip = ScopeTheme.chip(WAITING, ScopeTheme.ENAMEL_TOP, ScopeTheme.INK, WORDS)
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_chip)
	look()


func _process(_delta: float) -> void:
	look()


func look() -> void:
	visible = session.host_quiet_for() >= AFTER_MS
	var points: int = ceili(SMALL_WORDS / PhoneZoom.pixels()) if PhoneZoom.is_small() else WORDS
	(_chip.get_child(0) as Label).add_theme_font_size_override(&"font_size", points)


func words() -> String:
	return ScopeTheme.chip_text(_chip) if visible else ""

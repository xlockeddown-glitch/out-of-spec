class_name GuestWelcome
extends QuickStart
## Slice 1071: a guest's first visit to a farm. One short sheet says what the players share and what
## is the guest's own. Which farms have shown it is kept on this PC only, like QuestPin.

## Overridable so a test writes elsewhere.
static var told_path: String = "user://guest_welcome.cfg"
const ROWS: Array[Array] = [
	[&"house", "You share the farm: the field, the dome and the story quests. What one of you does there counts for everyone."],
	[&"heart", "You share one wallet. What you sell goes into it, and what you buy comes out of it."],
	[&"sock", "Your tractor, skills, clothes and pets are your own. Your skills go with you to other farms."],
	[&"lamp", "The day ends when everyone is in bed. The farm is saved on the host's computer, so you play here when the host does."],
]
## The guest must have had their hands free for this long first.
const CALM_S: float = 1.5

static var _told: Dictionary = {}


static func _key() -> String:
	return "%s/%s" % [GameState.world_seed, GameState.local_player_id]


## Whether this player has read it on this farm. The file is read once for each farm.
static func told() -> bool:
	var at: String = told_path + _key()
	if not _told.has(at):
		var file := ConfigFile.new()
		_told[at] = file.load(told_path) == OK and file.get_value("told", _key(), false) == true
	return _told[at]


static func due() -> bool:
	return FarmCommands.guest and FirstDays.is_newcomer(GameState, GameState.local_player_id) and not told()


static func welcome(guide: ControlsGuideUI) -> GuestWelcome:
	var sheet := GuestWelcome.new()
	guide.get_parent().add_child(sheet)
	return sheet


func _ready() -> void:
	var pictures: Array[StringName] = []
	for row: Array in ROWS:
		pictures.append(row[0])
	_build("Welcome to the farm", pictures)


func _refresh() -> void:
	_pad = Controls.shown_pad()
	for i: int in ROWS.size():
		_lines[i].text = ROWS[i][1]
	_close.text = "Close  [%s]" % Controls.prompt(&"ui_cancel")


func close() -> void:
	var file := ConfigFile.new()
	file.load(told_path)
	file.set_value("told", _key(), true)
	_told[told_path + _key()] = true
	if file.save(told_path + ".tmp") == OK:
		DirAccess.rename_absolute(told_path + ".tmp", told_path)
	_dismiss()

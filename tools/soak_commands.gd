extends "res://scripts/autoload/FarmCommands.gd"
## The game's own commands, with each action's record looked up once: the plain look-up lists all of
## GameState's methods several times a command. Same answers. Not needed once fix/quick-press is in.

var _records: Dictionary = {}


func _method(action: StringName) -> Dictionary:
	if not _records.has(action):
		_records[action] = super(action)
	return _records[action]

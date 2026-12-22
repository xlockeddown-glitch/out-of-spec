class_name TipReturn
extends RefCounted
## Keeps a hazard hint (HazardHints) from being lost to a toast that lands on it. A scene tells
## `shown(tip)` when a tip goes up, `replacing(...)` before any toast overwrites its line, and
## asks `due()` once the line is free again. A tip comes back once, then never again.

var _up: String = ""
var _back: String = ""


## A tip went up on the toast line.
func shown(tip: String) -> void:
	_up = tip
	_back = ""


## A toast is about to replace `line_text`, which still has `left_s` to run: if that is the tip
## still up, it is kept to come back.
func replacing(line_text: String, left_s: float, new_text: String) -> void:
	if _up != "" and left_s > 0.0 and line_text == _up and new_text != _up:
		_back = _up
	_up = ""


## The tip to show again now the line is free, or "". Taking it clears it.
func due() -> String:
	var tip: String = _back
	_back = ""
	return tip

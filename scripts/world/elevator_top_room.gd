class_name ElevatorTopRoom
extends RefCounted
## Stop six (slice 538a): the window's sky, the lamp after dark, the kettle and the written plate,
## from the shared clock and book. The furniture is the floor's set; nothing here adds or moves it.

var _things: ElevatorFloorProps
var _plate: Label3D
## What the room shows now, so that only what differs is touched.
var _sky: float = -1.0
var _boiling: bool = false
var _written: bool = false


func _init(things: ElevatorFloorProps, plate: Label3D) -> void:
	_things = things
	_plate = plate


func update(state: Dictionary) -> void:
	var sky: float = ElevatorTop.sky(GameClock.get_hour())
	if sky != _sky:
		_sky = sky
		_things.sky(sky)
		# [PLACEHOLDER] The lamp by the seat comes on as the window goes dark.
		_things.lit(1.0 - sky)
	var boiling: bool = int(state["tea_day"]) == GameClock.get_day_index()
	if boiling != _boiling:
		_boiling = boiling
		_things.steam(boiling)
	var written: bool = ElevatorTop.written(state)
	if written != _written:
		_written = written
		var words: String = ElevatorTop.line("written") if written else ElevatorRooms.word("plate")
		_plate.text = words.replace(" (", "\n(")
		_plate.font_size = 24 if written else 48

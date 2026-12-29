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
## [PLACEHOLDER] How long the kettle steams after somebody sat down to tea, s.
const STEAM_S: float = 60.0
## The day of the last tea this room knows of; -1 until it has looked.
var _tea_day: int = -1
var _steam_left: float = 0.0


func _init(things: ElevatorFloorProps, plate: Label3D) -> void:
	_things = things
	_plate = plate
	ElevatorTopArt.build(things)


func update(state: Dictionary, delta: float) -> void:
	var sky: float = ElevatorTop.sky(GameClock.get_hour())
	if sky != _sky:
		_sky = sky
		_things.sky(sky)
		# [PLACEHOLDER] The lamp by the seat comes on as the window goes dark.
		_things.lit(1.0 - sky)
	# Whoever comes in later finds the kettle quiet: only a tea made while they are here steams.
	_steam_left = maxf(0.0, _steam_left - delta)
	var tea_day: int = int(state["tea_day"])
	if tea_day != _tea_day:
		# An older save brings an older tea: its kettle has long gone cold.
		if _tea_day != -1 and tea_day == GameClock.get_day_index():
			_steam_left = STEAM_S
		_tea_day = tea_day
	var boiling: bool = _steam_left > 0.0
	if boiling != _boiling:
		_boiling = boiling
		_things.steam(boiling)
	var written: bool = ElevatorTop.written(state)
	if written != _written:
		_written = written
		var words: String = ElevatorTop.line("written") if written else ElevatorRooms.word("plate")
		_plate.text = words.replace(" (", "\n(")
		_plate.font_size = 24 if written else 48

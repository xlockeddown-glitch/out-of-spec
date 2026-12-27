class_name SnowStack
extends RefCounted

var elapsed := 0.0
var hits := 0
var landed := false
var sweet: float

func _init(mode: int) -> void:
	sweet = BenchGame.sweet_half_width(0, MinigameSettings.sweet_factor(mode)) * 12

func sway() -> float:
	return cos(PI * elapsed / 2)

func step(delta: float, press: bool) -> bool:
	var round_before := floori(elapsed / 2)
	var tap := press and not landed and fmod(elapsed, 2) > BenchGame.ARM_S
	if tap:
		hits += int(absf(sway()) <= sweet)
		landed = true
	elapsed += BenchGame.frame_step(delta)
	if floori(elapsed / 2) != round_before:
		tap = not landed
		landed = false
	return tap

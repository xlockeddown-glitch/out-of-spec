class_name DisplayTank
extends Node3D
## A tank whose spider is only there to look at. She is the size her tank has room for (TankRoom).

@export var species_id: String = ""


func _ready() -> void:
	var tank: ModelSlot = $TankModel
	var spider: Node3D = PlushSpider.instead_of($SpiderModel, species_id)
	TankRoom.settle(spider, tank, species_id)
	spider.position = TankRoom.home(tank, species_id)

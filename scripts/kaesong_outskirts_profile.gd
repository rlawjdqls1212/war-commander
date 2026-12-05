extends "res://scripts/operation_terrain_profile.gd"

const Data = preload("res://scripts/kaesong_map_data.gd")

func _init() -> void:
	super(Data.new(false))

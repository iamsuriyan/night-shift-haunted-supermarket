extends Node
## Player preferences, persisted to user://settings.cfg and applied immediately.

signal changed

const PATH := "user://settings.cfg"
const QUALITY_SCALE := [0.6, 0.75, 0.9] ## 3D render scale for Low / Medium / High

var look_sensitivity := 1.0 ## multiplier, 0.4..2.0
var left_handed := false
var fps_cap := 60 ## 30 or 60 (30 = battery saver, cooler phone on long nights)
var quality := 1 ## index into QUALITY_SCALE
var film_grain := true
var reduce_flashing := false
var master_volume := 0.8 ## 0..1


func _ready() -> void:
	load_settings()
	apply()


func apply() -> void:
	Engine.max_fps = fps_cap
	get_viewport().scaling_3d_scale = QUALITY_SCALE[clampi(quality, 0, QUALITY_SCALE.size() - 1)]
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))
	AudioServer.set_bus_mute(bus, master_volume <= 0.001)
	changed.emit()


func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in _keys():
		cf.set_value("prefs", k, get(k))
	cf.save(PATH)


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for k in _keys():
		set(k, cf.get_value("prefs", k, get(k)))


func _keys() -> Array:
	return ["look_sensitivity", "left_handed", "fps_cap", "quality", "film_grain", "reduce_flashing", "master_volume"]

class_name NightDirector
extends Node
## Runs one night from its JSON definition: prep phase, the 12:00–6:00 clock, and timed events.
## Events are dispatched as `event_fired(event: Dictionary)`; NightScene routes them to systems.
##
## Night file (data/nights/night_NNN.json):
## {
##   "night": 1, "quota": 6000 (cents), "prep_seconds": 90, "seconds_per_hour": 150,
##   "rules": ["monitors", "freezer"], "new_rules": ["monitors"],
##   "intro": "N1_INTRO", "stock": {"red_soda": 6, ...},
##   "events": [{"at": "0:20", "type": "customer", "id": "regular"}, ...]
## }
## "at" is in-game time after midnight (H:MM). Events also accept "if" conditions later.

signal phase_changed(phase: int)
signal clock_changed(minutes: int)
signal event_fired(event: Dictionary)
signal dawn

enum Phase { PREP, SHIFT, DAWN, ENDED }

const SHIFT_MINUTES := 360
const PREP_START_MINUTES := -10 ## prep runs 11:50 PM -> 12:00 AM

var def: Dictionary = {}
var phase := Phase.PREP
var minutes := float(PREP_START_MINUTES)
var _events: Array = []
var _next_event := 0
var time_scale := 1.0 ## debug/test fast-forward


static func load_def(night: int) -> Dictionary:
	var path := "res://data/nights/night_%03d.json" % night
	if not FileAccess.file_exists(path):
		# Past the last authored night (during development): replay the newest one.
		var n := night - 1
		while n > 0 and not FileAccess.file_exists("res://data/nights/night_%03d.json" % n):
			n -= 1
		push_warning("Missing night file %s, using night %d" % [path, n])
		if n <= 0:
			return {}
		path = "res://data/nights/night_%03d.json" % n
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("Bad JSON in " + path)
		return {}
	return parsed


static func parse_time(at: String) -> int:
	var parts := at.split(":")
	return int(parts[0]) * 60 + int(parts[1])


func setup(night_def: Dictionary) -> void:
	def = night_def
	_events = def.get("events", []).duplicate()
	for e in _events:
		e["_m"] = parse_time(e.get("at", "0:00"))
	_events.sort_custom(func(a, b): return a._m < b._m)
	_next_event = 0
	phase = Phase.PREP
	minutes = PREP_START_MINUTES


func start_shift() -> void:
	if phase != Phase.PREP:
		return
	phase = Phase.SHIFT
	minutes = 0.0
	phase_changed.emit(phase)
	clock_changed.emit(0)


func _process(delta: float) -> void:
	if phase == Phase.DAWN or phase == Phase.ENDED:
		return
	var prev := int(minutes)
	if phase == Phase.PREP:
		var prep_s: float = def.get("prep_seconds", 90)
		minutes = minf(minutes + delta * time_scale * absf(PREP_START_MINUTES) / prep_s, 0.0)
		if int(minutes) != prev:
			clock_changed.emit(int(minutes))
		if minutes >= 0.0:
			start_shift()
		return
	var sph: float = def.get("seconds_per_hour", 150)
	minutes += delta * time_scale * 60.0 / sph
	if int(minutes) != prev:
		clock_changed.emit(int(minutes))
	while _next_event < _events.size() and _events[_next_event]._m <= minutes:
		event_fired.emit(_events[_next_event])
		_next_event += 1
	if minutes >= SHIFT_MINUTES:
		phase = Phase.DAWN
		phase_changed.emit(phase)
		dawn.emit()


func end() -> void:
	phase = Phase.ENDED

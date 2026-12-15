class_name PerfProbe
extends Node
## Debug builds only: live render toggles for profiling on a phone without rebuilding.
## Push a file of key=value lines, e.g.
##   adb shell "run-as com.nightshift.hauntedsupermarket sh -c 'echo msaa=0 > files/perf.txt'"
## Keys: scale (float), msaa (0/1/2), fx, normals, fog, deband, lights, customers, vsync (0/1).
## Every change is printed as "PROBE ...", and the HUD's PERF line shows the result.

const PATH := "user://perf.txt"

var scene: Node3D
var _last := ""
var _t := 0.0
var _normals := {} ## material -> its normal texture, so normals can be restored


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	if not FileAccess.file_exists(PATH):
		return
	var text := FileAccess.get_file_as_string(PATH)
	if text == _last:
		return
	_last = text
	var cfg := {}
	for line in text.split("\n"):
		var kv := line.strip_edges().split("=")
		if kv.size() == 2:
			cfg[kv[0]] = kv[1]
	_apply(cfg)
	print("PROBE ", cfg)


func _apply(cfg: Dictionary) -> void:
	var vp := get_viewport()
	if cfg.has("scale"):
		vp.scaling_3d_scale = float(cfg.scale)
	if cfg.has("msaa"):
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][int(cfg.msaa)]
	if cfg.has("deband"):
		vp.use_debanding = cfg.deband == "1"
	if cfg.has("vsync"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if cfg.vsync == "1" else DisplayServer.VSYNC_DISABLED)
	if cfg.has("fx") and scene.get("fx"):
		scene.fx.visible = cfg.fx == "1"
	var store: Node = scene.get("store")
	if cfg.has("fog") and store:
		var we := store.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we:
			we.environment.fog_enabled = cfg.fog == "1"
	if cfg.has("lights") and store:
		var n := int(cfg.lights)
		for i in store.lights.size():
			store.lights[i].visible = i < n
	if cfg.has("ext_lights") and store:
		var n := int(cfg.ext_lights)
		for i in store.exterior.lights.size():
			store.exterior.lights[i].visible = i < n
	if cfg.has("ext") and store:
		store.exterior.visible = cfg.ext == "1"
	if cfg.has("feeds") and store:
		store.monitors.set_process(cfg.feeds == "1")
	if cfg.has("customers") and scene.get("customers"):
		scene.customers.visible = cfg.customers == "1"
	if cfg.has("normals"):
		_set_normals(scene, cfg.normals == "1")


func _set_normals(root: Node, on: bool) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for s in m3.mesh.get_surface_count():
			var m := m3.get_active_material(s) as StandardMaterial3D
			if m == null:
				continue
			if not on and m.normal_enabled:
				_normals[m] = true
				m.normal_enabled = false
			elif on and _normals.has(m):
				m.normal_enabled = true

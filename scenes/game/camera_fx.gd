class_name CameraFX
extends MeshInstance3D
## Grain/vignette/danger/blackout overlay rendered in the 3D pass. Attach under a Camera3D.

var mat: ShaderMaterial


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh = quad
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/camera_fx.gdshader")
	mat.render_priority = 127 # draw after everything else
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	position = Vector3(0, 0, -0.5)
	layers = 1 << (Monitors.FX_LAYER - 1) # the security cameras must not see this overlay


func set_param(name: String, value: float) -> void:
	mat.set_shader_parameter(name, value)

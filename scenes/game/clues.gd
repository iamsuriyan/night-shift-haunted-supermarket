class_name Clues
extends RefCounted
## Collectible lore: notes, letters, photos and receipts left around the store and the lot.
## Definitions in data/clues.json ({id: {night, kind, at, surface, rot}}); text in
## CLUE_<ID>_T (title) and CLUE_<ID> (body, may contain {name}). Art: clues.png cells.

const SHEET := preload("res://assets/models/fixtures/clues.png")
## Where each kind sits on the sheet (pixels) and how big it is in the world (metres, longest side).
const KINDS := {
	"note": [Rect2(10, 14, 236, 232), 0.2],
	"memo": [Rect2(276, 10, 216, 236), 0.28],
	"receipt": [Rect2(590, 4, 100, 248), 0.24],
	"letter": [Rect2(778, 50, 236, 156), 0.24],
	"photo": [Rect2(20, 272, 216, 224), 0.15],
	"tally": [Rect2(264, 336, 240, 96), 0.16],
	"drawing": [Rect2(522, 280, 236, 208), 0.3],
	"badge": [Rect2(808, 286, 176, 196), 0.1],
}

static var _defs: Dictionary


static func defs() -> Dictionary:
	if _defs.is_empty():
		_defs = JSON.parse_string(FileAccess.get_file_as_string("res://data/clues.json"))
	return _defs


static func for_night(n: int) -> Array:
	var out := []
	for id in defs():
		if int(defs()[id].night) == n:
			out.append(id)
	return out


static func title(id: String) -> String:
	return tr_("CLUE_%s_T" % id.to_upper())


static func body(id: String) -> String:
	return tr_("CLUE_" + id.to_upper()).replace("{name}", GameState.player_name.to_upper() if GameState.player_name != "" else "YOU")


static func tr_(key: String) -> String:
	return TranslationServer.translate(key)


static func image(id: String) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = SHEET
	t.region = KINDS[defs()[id].kind][0]
	return t


## The object in the world you tap to pick up.
class Item extends Interactable:
	signal picked(id: String)
	var id := ""

	func setup(clue_id: String) -> void:
		id = clue_id
		label_key = "OBJ_PICK_UP"
		collision_layer = 2
		var d: Dictionary = Clues.defs()[id]
		var k: Array = Clues.KINDS[d.kind]
		var rect: Rect2 = k[0]
		var longest: float = k[1]
		var size := rect.size / maxf(rect.size.x, rect.size.y) * longest
		var q := QuadMesh.new()
		q.size = size
		var m := StandardMaterial3D.new()
		m.albedo_texture = Clues.SHEET
		m.uv1_scale = Vector3(rect.size.x / 1024.0, rect.size.y / 512.0, 1)
		m.uv1_offset = Vector3(rect.position.x / 1024.0, rect.position.y / 512.0, 0)
		m.roughness = 0.85
		# A faint pale glow so paper catches the eye in the dark, as paper does.
		m.emission_enabled = true
		m.emission = Color(0.12, 0.12, 0.11)
		q.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1 | Exterior.LAYER # some are found outside, under the lot lights
		add_child(mi)
		var a: Array = d.at
		position = Vector3(a[0], a[1], a[2])
		var c := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		if d.surface == "wall":
			# Pinned to a wall, facing +z (into the store from the back wall).
			shape.size = Vector3(size.x + 0.1, size.y + 0.1, 0.08)
		else:
			mi.rotation_degrees.x = -90.0
			rotation_degrees.y = float(d.get("rot", 0))
			shape.size = Vector3(size.x + 0.16, 0.1, size.y + 0.16)
		c.shape = shape
		add_child(c)

	func interact(by: Player) -> void:
		Sfx.play("bag_rustle", -6.0, 1.4)
		picked.emit(id)
		queue_free()

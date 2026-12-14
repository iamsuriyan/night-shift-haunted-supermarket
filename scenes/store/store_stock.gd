class_name StoreStock
extends Node3D
## Shelf inventory. Each section (a stretch of one shelf face) holds one product type.
## Rendering: one MultiMeshInstance3D per product type across the whole store, so draw
## calls scale with the number of product types, not the number of items.

signal changed(section_index: int)

var sections: Array = []
var _mm := {} ## product id -> MultiMeshInstance3D


func setup(section_list: Array) -> void:
	sections = section_list


func capacity(section: Dictionary, product: String) -> int:
	return Store.TIER_Y.size() * _cols(section, product)


func _cols(section: Dictionary, product: String) -> int:
	var w := ProductDB.size_of(product).z + 0.04
	return clampi(int((section.z1 - section.z0) / w), 1, 8)


## Fill (or refill) a section with a product. Returns how many items were added.
func stock_section(index: int, product: String, amount := -1) -> int:
	var s: Dictionary = sections[index]
	if s.product != "" and s.product != product and s.count > 0:
		return 0
	var cap := capacity(s, product)
	var before: int = s.count if s.product == product else 0
	s.product = product
	s.count = cap if amount < 0 else mini(before + amount, cap)
	_rebuild(product)
	changed.emit(index)
	return s.count - before


## A customer takes one item. Returns false if the section is empty.
func take(index: int) -> bool:
	var s: Dictionary = sections[index]
	if s.count <= 0:
		return false
	s.count -= 1
	_rebuild(s.product)
	changed.emit(index)
	return true


func find_sections(product: String, need_stock := true) -> Array:
	var out := []
	for s in sections:
		if s.product == product and (s.count > 0 or not need_stock):
			out.append(s)
	return out


func count_of(product: String) -> int:
	var n := 0
	for s in sections:
		if s.product == product:
			n += s.count
	return n


func empty_sections() -> Array:
	return sections.filter(func(s): return s.count == 0)


## World position of slot i (0-based, filled tier by tier from the bottom).
func slot_position(section: Dictionary, i: int) -> Vector3:
	var cols := _cols(section, section.product)
	var tier := i / cols
	var col := i % cols
	var step: float = (section.z1 - section.z0) / cols
	var size := ProductDB.size_of(section.product)
	var x: float = section.x_face + section.side * (0.12 - size.x * 0.5)
	return Vector3(x, Store.TIER_Y[tier], section.z0 + step * (col + 0.5))


func _rebuild(product: String) -> void:
	var xforms: Array[Transform3D] = []
	for s in sections:
		if s.product != product:
			continue
		for i in s.count:
			var basis := Basis()
			if s.side < 0:
				basis = Basis(Vector3.UP, PI)
			xforms.append(Transform3D(basis, slot_position(s, i)))
	var mmi: MultiMeshInstance3D = _mm.get(product)
	if mmi == null:
		mmi = MultiMeshInstance3D.new()
		mmi.name = "MM_" + product
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ProductDB.mesh_for(product)
		mmi.multimesh = mm
		add_child(mmi)
		_mm[product] = mmi
	var m := mmi.multimesh
	m.instance_count = xforms.size()
	for i in xforms.size():
		m.set_instance_transform(i, xforms[i])

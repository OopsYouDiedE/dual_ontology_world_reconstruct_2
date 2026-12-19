@tool
extends "res://levels/prologue_imperial_tower/CityPiece.gd"
## Drop a baked hillside mesh here. Never persist the generated preview or physics core.
@export var model: ArrayMesh:
	set(value):
		model = value
		shape_changed()
var _body: StaticBody3D

func plan_kind() -> String:
	return "hillside_piece"

func shape_key() -> Array:
	return [model]

func rebuild() -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_body):
		_body.free()
		_body = null
	show_mesh(model)
	if not model:
		if is_instance_valid(_preview):
			_preview.name = "Preview"
		super()
		return
	var key := model.resource_name
	_bounds = model.get_aabb()
	var core := _bounds
	if key.begins_with("sapling"):
		core = AABB(Vector3(-.09,0,-.09), Vector3(.18,1.4,.18))
	elif not (key.begins_with("bench") or key.begins_with("cargo") or key.begins_with("planter")):
		_preview.name = "Foliage" # opt out of the prologue's fallback trimesh
		return
	_preview.name = "Preview"
	if Engine.is_editor_hint():
		return
	_body = StaticBody3D.new()
	_body.name = "HillsideCore"
	_body.set_meta(GENERATED_META, true)
	_body.collision_layer = 4
	_body.collision_mask = 0
	var block := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = core.size
	block.shape = box
	block.position = core.get_center()
	_body.add_child(block)
	add_child(_body)

func batch_hillside(target: SurfaceTool, inverse: Transform3D) -> void:
	if not model or not is_visible_in_tree():
		if is_instance_valid(_body):
			_body.free()
			_body = null
		return
	if not model.resource_path.begins_with("res://assets/architecture/hillside/"):
		return # Foreign meshes retain their own material and draw call.
	preload("res://world/structure/TeaForms.gd").append(target, model, inverse * global_transform)
	if is_instance_valid(_preview):
		_preview.free()

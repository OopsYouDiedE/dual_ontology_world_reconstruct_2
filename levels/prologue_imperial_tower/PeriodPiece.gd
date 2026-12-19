@tool
extends "res://levels/prologue_imperial_tower/CityPiece.gd"
## Stored design parameters only. Preview geometry and physics are derived on rebuild.
const Tea := preload("res://levels/prologue_imperial_tower/TeaPiece.gd")
const Joinery := preload("res://world/structure/PeriodJoinery.gd")
@export_enum("Lattice", "SlidingDoor", "Colonnade", "GableRoof", "Awning", "Balustrade", "Shelves", "Counter", "Bench", "PackingCase", "Signboard", "Shutters") var recipe := "Lattice":
	set(value):
		recipe = value
		notify_property_list_changed()
		shape_changed()
@export_range(.3,16,.01) var width := 1.6:
	set(value):
		width = clampf(value,.3,16)
		shape_changed()
@export_range(.2,8,.01) var height := 1.4:
	set(value):
		height = clampf(value,.2,8)
		shape_changed()
@export_range(.04,10,.01) var depth := .12:
	set(value):
		depth = clampf(value,.04,10)
		shape_changed()
@export_range(.012,.36,.002) var section := .08:
	set(value):
		section = clampf(value,.012,.36)
		shape_changed()
@export_range(1,32) var bays := 6:
	set(value):
		bays = clampi(value,1,32)
		shape_changed()
@export_range(1,24) var rows := 5:
	set(value):
		rows = clampi(value,1,24)
		shape_changed()
@export_range(0,1,.01) var opening := .6:
	set(value):
		opening = clampf(value,0,1)
		mesh_changed()
@export_color_no_alpha var timber := Color("703e33"):
	set(value):
		timber = value
		mesh_changed()
@export_color_no_alpha var infill := Color("eacb8b"):
	set(value):
		infill = value
		mesh_changed()
@export_range(0,1,.01) var stock_density := 0.0:
	set(value):
		stock_density = clampf(value,0,1)
		mesh_changed()
@export var stock_seed := 1900:
	set(value):
		stock_seed = value
		mesh_changed()
@export var solid := true:
	set(value):
		solid = value
		mesh_changed()
var _body: StaticBody3D

func _validate_property(property: Dictionary) -> void:
	if property.name in [&"stock_density", &"stock_seed"] and recipe != "Shelves":
		property.usage &= ~PROPERTY_USAGE_EDITOR
	if (property.name == &"opening" and recipe not in ["SlidingDoor", "Shutters"]) or (property.name == &"rows" and recipe == "Colonnade"):
		property.usage &= ~PROPERTY_USAGE_EDITOR

func plan_kind() -> String:
	return "period_piece"

func shape_key() -> Array:
	return [recipe,width,height,depth,section,bays,rows]

func rebuild() -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_body):
		_body.free()
	var generator := Joinery.new()
	var built: Mesh = generator.build(self)
	show_mesh(built)
	if built == null or not is_instance_valid(_preview) or _preview.mesh == null:
		_bounds = AABB()
		return
	_bounds = _preview.mesh.get_aabb()
	for child in get_children():
		if child is Tea:
			child.rebuild()
	if Engine.is_editor_hint() or not solid or not is_visible_in_tree():
		return
	_body = StaticBody3D.new()
	_body.name = "JoineryCore"
	_body.set_meta(GENERATED_META, true)
	_body.collision_layer = 4
	_body.collision_mask = 0
	for xf in generator.cores:
		var node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = xf.basis.get_scale()
		node.shape = shape
		node.transform = xf.orthonormalized()
		_body.add_child(node)
	add_child(_body)

func plan_handles() -> Array:
	return [{"id": &"size", "position": to_plan(Vector3(width*.5,0,depth*.5))},
		{"id": &"move", "position": to_plan(Vector3.ZERO)}]

func handle_height(id: StringName) -> float:
	return height + 0.05 if id == &"size" else height

func set_plan_handle(id: StringName, point: Vector2) -> void:
	if not point.is_finite() or absf(to_scope().basis.determinant()) < 1e-6:
		return
	var local := from_plan(point)
	if id == &"size":
		width = maxf(0.05, absf(local.x)*2.0)
		depth = maxf(0.05, absf(local.z)*2.0)
	else:
		var delta := point - to_plan(Vector3.ZERO)
		if absf(basis.determinant()) < 1e-6:
			return
		var parent_basis := to_scope().basis * basis.inverse()
		if absf(parent_basis.determinant()) < 1e-6:
			return
		position += parent_basis.inverse() * Vector3(delta.x, 0, delta.y)

func batch_hillside(target: SurfaceTool, inverse: Transform3D) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_preview) or _preview.mesh == null:
		return
	preload("res://world/structure/TeaForms.gd").append(target, _preview.mesh, inverse * global_transform)
	_preview.free()

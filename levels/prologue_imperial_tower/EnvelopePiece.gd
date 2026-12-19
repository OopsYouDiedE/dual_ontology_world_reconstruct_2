@tool
extends "res://levels/prologue_imperial_tower/CityPiece.gd"
## Non-solid dimensional study. The source envelope is not a semantic identification.
@export_enum("Block", "Plant", "Glow") var form := "Block":
	set(value):
		form = value
		mesh_changed()
@export_range(.001, 50000, .001, "or_greater") var width := 1.0:
	set(value):
		width = maxf(.001, value)
		shape_changed()
@export_range(.001, 50000, .001, "or_greater") var height := 1.0:
	set(value):
		height = maxf(.001, value)
		shape_changed()
@export_range(.001, 50000, .001, "or_greater") var depth := 1.0:
	set(value):
		depth = maxf(.001, value)
		shape_changed()
@export_enum("fern0", "fern1", "fern2", "reed0", "reed1", "reed2", "sapling0", "sapling1", "sapling2", "bloom0", "bloom1", "bloom2") var variant := "fern0":
	set(value):
		variant = value
		mesh_changed()
@export_color_no_alpha var tint := Color("b69574"):
	set(value):
		tint = value
		mesh_changed()

func plan_kind() -> String:
	return "envelope_piece"

func shape_key() -> Array:
	return [width, height, depth]

var _mat: StandardMaterial3D
var _box: BoxMesh

func rebuild() -> void:
	if not is_inside_tree():
		return
	var size := Vector3(width, height, depth)
	_bounds = AABB(Vector3(-width*.5, 0, -depth*.5), size)
	if _mat == null:
		_mat = StandardMaterial3D.new()
	_mat.albedo_color = tint
	_mat.vertex_color_use_as_albedo = false
	_mat.cull_mode = BaseMaterial3D.CULL_BACK
	_mat.emission_enabled = false
	var xf := Transform3D.IDENTITY
	if form == "Plant":
		var mesh_path := "res://assets/architecture/hillside/%s.res" % variant
		var mesh: ArrayMesh = load(mesh_path) as ArrayMesh if ResourceLoader.exists(mesh_path) else null
		if mesh == null:
			show_mesh(null)
			return
		var box := mesh.get_aabb()
		var safe_box := Vector3(maxf(box.size.x, 1e-4), maxf(box.size.y, 1e-4), maxf(box.size.z, 1e-4))
		xf.basis = Basis.from_scale(size / safe_box)
		xf.origin = _bounds.position - xf.basis * box.position
		_mat.vertex_color_use_as_albedo = true
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		show_mesh(mesh)
	else:
		if _box == null:
			_box = BoxMesh.new()
		_box.size = size
		xf.origin = _bounds.get_center()
		if form == "Glow":
			_mat.emission_enabled = true
			_mat.emission = tint
		show_mesh(_box)
	_preview.transform = xf
	_preview.material_override = _mat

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

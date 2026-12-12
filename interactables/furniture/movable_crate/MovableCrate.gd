@tool
class_name MovableCrateProp
extends "res://interactables/InteractablePropBase.gd"
## Minimalist blocking wooden crate (2 Meshes: colliding main box + single front cross-brace mesh).
## Supports configurable `crate_size` for both Level 1-1 and Level 1-3 footprints.
## States: "blocking" (warm orange-brown), "cleared" (muted grey).

@export var crate_size: Vector3 = Vector3(1.10, 1.05, 0.72):
	set(v):
		crate_size = Vector3(maxf(0.15, v.x), maxf(0.15, v.y), maxf(0.15, v.z))
		_update_crate_geometry()

var _body_mat: StandardMaterial3D = null
var _brace_mat: StandardMaterial3D = null
var _body_mesh_inst: MeshInstance3D = null
var _brace_mesh_inst: MeshInstance3D = null


func _build_visuals() -> void:
	_body_mat = _make_mat(Color(0.68, 0.42, 0.20), 0.0, 0.04, 0.78)
	_brace_mat = _make_mat(Color(0.84, 0.56, 0.26), 0.25, 0.06, 0.66)

	# 1. Main colliding crate box
	_body_mesh_inst = _add_box(self, "CrateBody", crate_size, Vector3(0.0, crate_size.y * 0.5, 0.0), _body_mat, true)

	# 2. Single combined cross-brace mesh on front (+Z) face
	_brace_mesh_inst = MeshInstance3D.new()
	_brace_mesh_inst.name = "FrontCrossBrace"
	_brace_mesh_inst.material_override = _brace_mat
	_brace_mesh_inst.mesh = _build_cross_brace_mesh(crate_size)
	_brace_mesh_inst.position = Vector3(0.0, crate_size.y * 0.5, crate_size.z * 0.5 + 0.014)
	add_child(_brace_mesh_inst)

	apply_visual_state("blocking")


func _update_crate_geometry() -> void:
	if is_instance_valid(_body_mesh_inst):
		if _body_mesh_inst.mesh is BoxMesh:
			(_body_mesh_inst.mesh as BoxMesh).size = crate_size
		_body_mesh_inst.position = Vector3(0.0, crate_size.y * 0.5, 0.0)
		for child in _body_mesh_inst.get_children():
			if child is StaticBody3D:
				for col in child.get_children():
					if col is CollisionShape3D and col.shape is BoxShape3D:
						(col.shape as BoxShape3D).size = crate_size
	if is_instance_valid(_brace_mesh_inst):
		_brace_mesh_inst.mesh = _build_cross_brace_mesh(crate_size)
		_brace_mesh_inst.position = Vector3(0.0, crate_size.y * 0.5, crate_size.z * 0.5 + 0.014)


static func _build_cross_brace_mesh(sz: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	var bar_w := minf(sz.x, sz.y) * 0.14
	var depth := 0.024

	var h_bar := BoxMesh.new()
	h_bar.size = Vector3(sz.x * 0.88, bar_w, depth)
	st.append_from(h_bar, 0, Transform3D.IDENTITY)

	var v_bar := BoxMesh.new()
	v_bar.size = Vector3(bar_w, sz.y * 0.88, depth)
	st.append_from(v_bar, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.002)))

	st.index()
	return st.commit()


func apply_visual_state(state: String) -> void:
	if _body_mat == null or _brace_mat == null:
		return
	match state:
		"blocking":
			_set_mat_color(_body_mat, Color(0.68, 0.42, 0.20), 0.0)
			_set_mat_color(_brace_mat, Color(0.88, 0.58, 0.24), 0.30)
		_:
			_set_mat_color(_body_mat, Color(0.42, 0.44, 0.46), 0.0)
			_set_mat_color(_brace_mat, Color(0.52, 0.54, 0.56), 0.0)

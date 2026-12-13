@tool
extends "res://interactables/FieldTool.gd"

@export_range(0.75, 5.0, 0.05, "suffix:m/s") var descent_speed := 1.9
@export_range(3.0, 11.0, 0.1, "suffix:m/s") var glide_speed := 7.8
var opened := false
var _canopy := Node3D.new()
var _lift_available := true
var _spread := 0.0

func _build_visuals() -> void:
	wrist_mounted = true
	grip_height = 0.38
	_add_cyl(model, "Shaft", 0.017, 0.017, 0.95, Vector3.UP * 0.555, Finish.hardware())
	_add_cyl(model, "Grip", 0.028, 0.034, 0.26, Vector3.UP * 0.28, Finish.wood(Finish.hide_color))
	_add_torus(model, "Loop", 0.052, 0.081, Vector3.UP * 0.09, Finish.hardware(), Vector3(90, 0, 0))
	model.add_child(_canopy)
	_canopy.position.y = 1.0
	var fabric := _make_mat(Finish.valid)
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_cyl(_canopy, "Crown", 0.035, 0.79, 0.18, Vector3.DOWN * 0.09, fabric, 12)
	_add_cyl(_canopy, "Skirt", 0.79, 1.13, 0.19, Vector3.DOWN * 0.275, fabric, 12)
	_add_cyl(_canopy, "Piping", 1.13, 1.14, 0.035, Vector3.DOWN * 0.385, Finish.hardware(), 12)
	for panel: MeshInstance3D in _canopy.get_children():
		panel.mesh.cap_bottom = false
		panel.mesh.cap_top = panel.name == "Crown"
	for i in 12:
		var rib := Node3D.new()
		_canopy.add_child(rib)
		rib.rotation.y = i * TAU / 12.0
		_add_box(rib, "Rib", Vector3(0.013, 0.018, 0.82), Vector3(0, -0.09, 0.395), Finish.hardware(), false, Vector3(13, 0, 0))
		_add_box(rib, "Tip", Vector3(0.018, 0.018, 0.41), Vector3(0, -0.275, 0.96), Finish.hardware(), false, Vector3(29, 0, 0))
	_canopy.scale = Vector3(0.09, 1.65, 0.09)

func primary() -> void:
	opened = not opened

func cancel() -> void:
	opened = false
	_spread = 0.0
	_canopy.scale = Vector3(0.09, 1.65, 0.09)

func update_tool(dt: float) -> void:
	_aim.hide()
	_spread = move_toward(_spread, float(opened), dt * 5.5)
	_canopy.scale = Vector3(0.09, 1.65, 0.09).lerp(Vector3.ONE, ease(_spread, 0.45))
	if _spread > 0:
		model.global_position = model.global_position.lerp(actor.global_position + model.global_basis * Vector3(-0.26, 1.31, -0.30), _spread)
		model.rotation.z = clampf(-actor.velocity.dot(actor.facing.global_basis.x) * 0.022, -0.2, 0.2) * _spread

func is_gliding() -> bool:
	return opened and held and model.visible

func assist_motion(wish: Vector3, dt: float) -> void:
	if actor.is_on_floor():
		_lift_available = true
		return
	if not opened:
		return
	# One soft opening impulse per flight. Folding repeatedly cannot add height.
	if _lift_available and actor.velocity.y < 0.0:
		actor.velocity.y = 3.65
		_lift_available = false
	actor.velocity.y = maxf(actor.velocity.y, -clampf(descent_speed, 0.75, 5.0))
	var flat := actor.velocity.slide(Vector3.UP).move_toward(wish * glide_speed, dt * 26.0)
	actor.velocity.x = flat.x
	actor.velocity.z = flat.z

func hint() -> String:
	return "WASD  滑翔     左键 / 右键  收伞" if opened else "左键  开伞     越过床垫滑向高台"

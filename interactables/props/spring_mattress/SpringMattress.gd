@tool
extends "res://interactables/LaunchSurface.gd"
@export_range(5, 9, 0.25, "suffix:m/s") var first_bounce := 8.25
@export_range(9, 14, 0.25, "suffix:m/s") var peak_bounce := 10.8
var chain := 0
var _window := 0.0
var _rider: ShoulderPlayer3D
var _pad := Node3D.new()
var _lights: Array[MeshInstance3D] = []

func _build_visuals() -> void:
	var steel := _make_mat(Finish.iron)
	var cream := _make_mat(Finish.porcelain)
	var pad := _add_box(self, "Bed", Vector3(2.8, TOP, 3.2), Vector3.UP*TOP*0.5, steel, true)
	surface_body = pad.get_parent()
	pad.hide()
	_add_box(self, "Plinth", Vector3(2.78, 0.08, 3.18), Vector3.UP*0.04, steel)
	add_child(_pad)
	_add_box(_pad, "Cushion", Vector3(2.8, 0.14, 3.2), Vector3.UP*0.24, cream)
	for i in 3:
		_lights.append(_add_box(_pad, "Charge", Vector3(0.58, 0.012, 0.12), Vector3(0, 0.313, 0.36-0.36*i), _make_mat(Finish.valid)))
	for side in [-1, 1]:
		_add_box(_pad, "Seam", Vector3(0.12, 0.15, 3.21), Vector3(side*1.32, 0.24, 0), _make_mat(Finish.valid))
		for i in 8:
			for j in 3:
				_add_torus(self, "Spring", 0.066, 0.085, Vector3(side*1.26, 0.094+0.035*j, i*0.4-1.4), Finish.hardware())
	sense(Vector3(2.62, 1.0, 3.03))

func impact(body: PhysicsBody3D, _at: Vector3, speed: float) -> bool:
	if body is ShoulderPlayer3D and body.crouching:
		chain = 0
		return false
	if body is RigidBody3D:
		if speed < 1.8:
			return false
		launch(body, clampf(speed*0.84, 3.8, 9.4))
		return true
	chain = mini(3, chain+1) if _window > 0.0 and _rider == body else 1
	_rider = body
	_window = 1.9
	launch(body, lerpf(first_bounce, peak_bounce, (chain-1)*0.5))
	return true

func animate(dt: float) -> void:
	_window = maxf(0.0, _window-dt)
	if is_instance_valid(_rider):
		var at := to_local(_rider.global_position)
		if absf(at.x)>1.85 or absf(at.z)>2.05 or (_rider.is_on_floor() and not contacts.has(_rider)):
			_window = 0.0
	if _window <= 0.0:
		chain = 0
	_pad.position.y = 0.09 * sin(pulse*TAU) * pulse
	for i in _lights.size():
		_set_mat_color(_lights[i].material_override, Finish.focus if i<chain else Finish.valid, 0.4 if i<chain else 0.0)

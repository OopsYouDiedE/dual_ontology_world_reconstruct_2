@tool
extends "res://interactables/LaunchSurface.gd"
@export_range(1.0, 6.0, 0.1, "suffix:m/s") var min_impact := 1.65
@export_range(7.0, 14.0, 0.25, "suffix:m/s") var launch_limit := 10.6
var _board := Node3D.new()
var _side := 1.0
var last_launch_speed := 0.0

func water() -> bool:
	return false

func _build_visuals() -> void:
	add_child(_board)
	var brass := Finish.hardware()
	var dark := _make_mat(Finish.iron)
	var deck := _add_box(self, "Landing", Vector3(5.4, TOP, 1.88), Vector3.UP*TOP*0.5, dark, true)
	surface_body = deck.get_parent()
	deck.hide()
	if water():
		_build_pool()
	else:
		_add_box(self, "Fulcrum", Vector3(0.45, 0.24, 1.72), Vector3.UP*0.12, dark)
		_add_cyl(self, "Axle", 0.118, 0.118, 1.96, Vector3.UP*0.15, brass, 24, Vector3(90, 0, 0))
		_add_box(_board, "Beam", Vector3(5.4, 0.14, 1.88), Vector3.UP*0.235, Finish.wood(Finish.board))
	for side in [-1, 1]:
		var paint := _make_mat(Finish.focus if side<0 else Finish.valid, 0.16)
		_add_torus(_board, "Target", 0.59, 0.67, Vector3(1.54*side, TOP, 0), paint)
		_add_box(_board, "Stripe", Vector3(0.1, 0.02, 1.85), Vector3(2.5*side, TOP, 0), paint)
	sense(Vector3(5.2, 1.1, 1.74))

func _build_pool() -> void:
	pass

func impact(body: PhysicsBody3D, at: Vector3, speed: float) -> bool:
	if absf(at.x)<0.4 or speed<min_impact:
		return false
	_side = signf(at.x)
	var mass_in: float = 65.0 if body is ShoulderPlayer3D else body.mass
	for other in contacts:
		if contacts[other].x*_side > -0.36:
			continue
		var mass_out: float = 65.0 if other is ShoulderPlayer3D else other.mass
		var ratio := clampf(sqrt(mass_in/mass_out), 0.4, 2.0)
		var gain := 1.34 if water() else 1.0
		last_launch_speed = minf(launch_limit, (4.5+speed*ratio*0.8)*gain)
		launch(other, last_launch_speed)
	return true

func animate(_dt: float) -> void:
	_board.rotation.z = -_side * sin(pulse*PI) * pulse * 0.12

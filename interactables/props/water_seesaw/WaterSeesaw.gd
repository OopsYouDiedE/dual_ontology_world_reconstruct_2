@tool
extends "res://interactables/props/seesaw/Seesaw.gd"
var _rings: Array[MeshInstance3D] = []
var _jets: Array[MeshInstance3D] = []

func water() -> bool:
	return true

func _build_pool() -> void:
	var rim := _make_mat(Finish.iron)
	var blue := _make_mat(Color("47a9bc"), 0.16, 0.33, 0.16)
	var foam := _make_mat(Color("b1f3ed"), 0.32)
	_add_box(self, "Basin", Vector3(5.42, 0.24, 1.9), Vector3.UP*0.12, rim)
	_add_box(self, "Water", Vector3(5.28, 0.07, 1.78), Vector3.UP*0.27, blue)
	for side in [-1, 1]:
		_add_box(self, "Lip", Vector3(5.42, 0.08, 0.075), Vector3(0, 0.27, 0.92*side), Finish.hardware())
	for i in 9:
		var ripple := _add_box(self, "Ripple", Vector3(0.06 + 0.12*(i%3), 0.004, 0.018), Vector3((i-4)*0.52, 0.307, sin(i*5.2)*0.63), foam)
		ripple.rotation.y = sin(i)*0.12
	for i in 3:
		_rings.append(_add_torus(self, "Wake", 0.48, 0.51, Vector3.ZERO, foam))
	for i in 12:
		_jets.append(_add_cyl(self, "Splash", 0.016, 0.047, 0.35, Vector3.ZERO, foam))
	animate(0.0)

func animate(_dt: float) -> void:
	for i in _rings.size():
		var t := clampf((1.0-pulse)*1.5-i*0.18, 0.0, 1.0)
		var ring := _rings[i]
		ring.visible = t>0 and t<1
		ring.position = Vector3(_side*1.54, 0.319, 0)
		ring.scale = Vector3.ONE*(0.12+t*1.5)
	for i in _jets.size():
		var angle := TAU*i/_jets.size()
		var drop := _jets[i]
		drop.visible = pulse>0
		drop.position = Vector3(-_side*1.54, 0.23+sin(pulse*PI)*(0.55+0.15*(i%3)), 0)+Vector3(cos(angle), 0, sin(angle))*(0.82-0.6*pulse)
		drop.scale.y = maxf(0.01, pulse)

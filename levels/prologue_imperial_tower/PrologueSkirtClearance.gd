extends Node
## On a floor, keep the skirt hem clear when the player enters a grounded crouch.
## Both garment and ink hull use the same low-hem deformation. No physics or rig overrides.
var _actor: ShoulderPlayer3D
var _garments: Array
var blend: float = 0.0


func configure(actor: ShoulderPlayer3D) -> void:
	_actor = actor
	_garments = actor.visual.get_meta("scholar_layers", [])
	process_priority = 80


func _process(delta: float) -> void:
	if not is_instance_valid(_actor):
		return
	var _target := 1.0 if _actor.crouching and _actor.is_on_floor() else 0.0
	var previous := blend
	# Follow the pose into and out of the crouch; never snap the fabric.
	blend = move_toward(blend, _target, delta * (11.0 if _target > blend else 5.0))
	if blend <= 0.0 and previous <= 0.0:
		return
	var clearance := Vector2(_actor.global_position.y, blend)
	for i in range(1, _garments.size()):
		var garment := _garments[i] as MeshInstance3D
		if garment != null:
			garment.set_instance_shader_parameter(&"hem_clearance", clearance)

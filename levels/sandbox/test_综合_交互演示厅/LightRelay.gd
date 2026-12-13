extends Node3D
## Collect reflected light where each beam actually terminates. Both mirrors
## can contribute, including after a player moves one or changes the source.
const Sounds := preload("res://framework/audio/InteractionCues.gd")
const PADS := [Vector3(9,0.018,-10.36), Vector3(10.36,0.018,-13.60)]
const LAUNCH := Vector3(10.56,0.26,-12.62)
const GOLD := Color("ffbe61")
const LIT := Color("91ffe6")
var charge := [0.0,0.0]
var prize: BallProp
var _mirrors: Array[Node]
var _rings: Array[MeshInstance3D]
var _signs: Array[Label3D]
var _audio := Sounds.new()
var _pulse: OmniLight3D
var _waiting := false


func _ready() -> void:
	_mirrors = [get_parent().get_node("Mirror1"),get_parent().get_node("Mirror2")]
	_audio.setup(self)
	for pos in PADS:
		_ring(pos,0.64,GOLD)
		_rings.append(_ring(pos,0.54,LIT))
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = 0.0035
		label.font_size = 32
		label.position = pos + Vector3.UP*0.34
		add_child(label)
		_signs.append(label)
	_ring(Vector3(LAUNCH.x,0.018,LAUNCH.z),0.31,Color.WHITE)


func _ring(point: Vector3, radius: float, tint: Color) -> MeshInstance3D:
	var rim := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.055
	mesh.outer_radius = radius
	rim.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint
	rim.material_override = paint
	rim.set_meta(&"whitebox_preserve",true)
	rim.position = point
	add_child(rim)
	return rim


func _physics_process(dt: float) -> void:
	if is_instance_valid(prize):
		_pulse.light_energy = move_toward(_pulse.light_energy, 2.1, dt*13)
		return
	var lit := [false,false]
	for mirror in _mirrors:
		if not mirror.is_reflecting():
			continue
		for beam in mirror.get_active_beams():
			var hit: Vector3 = beam.origin + beam.reflected_dir*beam.beam_length
			for i in PADS.size():
				if absf(hit.y-PADS[i].y) < 0.065 and hit.distance_to(PADS[i]) < 0.64:
					lit[i] = true
	for i in PADS.size():
		if charge[i] >= 1.0:
			continue
		charge[i] = move_toward(charge[i],1.0 if lit[i] else 0.0,dt*(1.65 if lit[i] else 2.6))
		_rings[i].scale = Vector3.ONE * maxf(0.04,charge[i])
		_signs[i].text = "引光入环" if charge[i] == 0 else "%d%%" % floori(charge[i]*100)
		if charge[i] >= 1.0:
			_signs[i].text = "已点亮"
			_signs[i].modulate = LIT
			_audio.play(Sounds.Cue.RING,PADS[i],0.88+i*0.22)
	if charge.min() >= 1.0:
		_release()


func _release() -> void:
	var clear := PhysicsShapeQueryParameters3D.new()
	var space := CapsuleShape3D.new()
	space.radius = 0.24
	space.height = 1.66
	clear.shape = space
	clear.transform.origin = LAUNCH + Vector3.UP*0.59
	clear.collision_mask = 7
	if get_world_3d().direct_space_state.intersect_shape(clear,1):
		if not _waiting:
			_waiting = true
			get_parent().runtime.toast("移开白圈上的障碍，释放光球")
		return
	prize = preload("res://interactables/props/ball/Ball.tscn").instantiate()
	prize.name = "LightBall"
	prize.position = LAUNCH
	get_parent().add_child(prize)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = GOLD
	paint.emission_enabled = true
	paint.emission = GOLD
	paint.emission_energy_multiplier = 2.1
	prize.find_child("SphereBody",true,false).material_override = paint
	_pulse = OmniLight3D.new()
	_pulse.light_color = GOLD
	_pulse.omni_range = 5.2
	prize.add_child(_pulse)
	prize.thrown_impacted.connect(_impact)
	prize.linear_velocity = Vector3(-1.28,4.75,-0.18)
	_impact(6.0,null)
	for label in _signs:
		label.hide()
	get_parent().runtime.toast("接住光球！带走照明，投出撞击时闪光")


func _impact(speed: float, _body: Node) -> void:
	_pulse.light_energy = clampf(speed*1.5,4,12)
	_audio.play(Sounds.Cue.RETURN,prize.global_position)

@tool
extends RefCounted
## The drum stays on the left forearm. The same folding claw is used at rest
## and during flight, with a single deformable cord between the two.
const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
const CORD := preload("GrappleCord.gdshader")
const GUIDE := Vector3(-0.067, 0.207, -0.084)
const STOW := Vector3(-0.067, 0.207, -0.215)
const AXLE := Vector3(0, 0, 90)
const ALONG := Vector3(90, 0, 0)
var drum := Node3D.new()
var claw := Node3D.new()
var line := MeshInstance3D.new()
var path := MultiMeshInstance3D.new()
var _fingers: Array[Node3D] = []
var _rope := ShaderMaterial.new()
var _out := 0.0
var _phase := 0.0
var _spread := 0.0


func build(prop: Node3D) -> void:
	var model: Node3D = prop.model
	var brass := Finish.hardware()
	var iron := Finish.finish(Finish.iron, 0.61, 0.34)
	var old := Finish.finish(Finish.antique, 0.67, 0.37)
	var fibre: Material = prop._make_mat(Finish.cord)
	var enamel: Material = prop._make_mat(Color("2b7469"), 0.04, 0.16)
	prop._add_cyl(model, "Grip", 0.034, 0.038, 0.195, Vector3(0,0.132,0), Finish.wood(Finish.hide_color))
	for y in [0.047, 0.20]:
		prop._add_cyl(model, "Band", 0.040, 0.040, 0.014, Vector3.UP*y, brass)
	prop._add_box(model, "Saddle", Vector3(0.12,0.065,0.17), Vector3(-0.038,0.15,0.061), iron)
	model.add_child(drum)
	drum.name = "CordDrum"
	drum.position = Vector3(-0.102,0.135,0.093)
	prop._add_cyl(drum, "Spindle", 0.081, 0.081, 0.108, Vector3.ZERO, iron, 32, AXLE)
	for i in 7:
		var x := (i-3.0)*0.013
		prop._add_torus(drum, "Wrap", 0.079, 0.095, Vector3.RIGHT*x, fibre if i != 2 else enamel, AXLE)
	for sign_x in [-1, 1]:
		var x: float = sign_x * 0.058
		var hub := Vector3.RIGHT*x
		prop._add_cyl(drum, "Shield", 0.116, 0.116, 0.013, hub, iron, 32, AXLE)
		prop._add_torus(drum, "Lip", 0.102, 0.125, hub, brass, AXLE)
		prop._add_torus(drum, "Enamel", 0.082, 0.094, hub + Vector3.RIGHT * sign_x * 0.007, enamel, AXLE)
		prop._add_cyl(drum, "Hub", 0.033, 0.036, 0.036, hub, brass, 12, AXLE)
		prop._add_cyl(drum, "Key", 0.018, 0.018, 0.045, hub, old, 6, AXLE)
		for i in 6:
			var spoke := Vector3.UP.rotated(Vector3.RIGHT, i * TAU / 6.0)
			prop._add_box(drum, "Spoke", Vector3(0.011,0.075,0.013), hub + Vector3.RIGHT * sign_x * 0.01 + spoke*0.061, brass, false, Vector3(i*60,0,0))
			if sign_x < 0:
				prop._add_cyl(drum, "Rivet", 0.009, 0.009, 0.017, hub - Vector3.RIGHT * 0.014 + spoke*0.095, old, 8, AXLE)
	prop._add_box(model, "Bridge", Vector3(0.12,0.034,0.059), Vector3(-0.045,0.186,-0.035), iron)
	prop._add_torus(model, "Fairlead", 0.033, 0.052, GUIDE, brass, ALONG)
	_build_claw(prop, brass, iron, enamel)
	_build_cord(prop)
	dock()


func _build_claw(prop: Node3D, brass: Material, iron: Material, enamel: Material) -> void:
	prop.model.add_child(claw)
	claw.name = "FoldingHook"
	prop._add_cyl(claw, "Shank", 0.029, 0.022, 0.16, Vector3.BACK*0.025, iron, 16, ALONG)
	prop._add_cyl(claw, "Collar", 0.046, 0.043, 0.042, Vector3.BACK*0.072, brass, 20, ALONG)
	prop._add_cyl(claw, "Inlay", 0.047, 0.047, 0.021, Vector3.BACK*0.072, enamel, 20, ALONG)
	prop._add_cyl(claw, "Knuckle", 0.045, 0.054, 0.052, Vector3.FORWARD*0.051, brass, 12, ALONG)
	var arc := _bend_mesh()
	for i in 3:
		var mount := Node3D.new()
		claw.add_child(mount)
		mount.rotation.z = i * TAU / 3.0
		var joint := Node3D.new()
		mount.add_child(joint)
		joint.position = Vector3(0.032, 0, -0.055)
		_fingers.append(joint)
		var hook := MeshInstance3D.new()
		hook.mesh = arc
		hook.material_override = brass
		hook.set_meta(&"whitebox_preserve", true)
		joint.add_child(hook)
		prop._add_cyl(joint, "Pin", 0.015, 0.015, 0.048, Vector3.ZERO, iron, 10)

func _bend_mesh() -> ArrayMesh:
	# A tapered curved hook, swept in the XZ plane. Duplicate at three angles.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COUNT := 14
	const SIDES := 8
	for i in COUNT + 1:
		var t := float(i) / COUNT
		var angle := lerpf(-1.9, 0.84, t)
		var normal := Vector3(cos(angle), 0, sin(angle))
		var center := (normal - Vector3(cos(-1.9), 0, sin(-1.9))) * 0.085
		center.x += t * 0.015
		var radius := 0.017 * (1.0 - 0.83 * t * t)
		for k in SIDES:
			var theta := TAU * k / SIDES
			var n := normal * cos(theta) + Vector3.UP * sin(theta)
			surface.set_normal(n)
			surface.add_vertex(center + n * radius)
			if i == 0:
				continue
			var a := (i-1)*SIDES+k
			var b := (i-1)*SIDES+(k+1)%SIDES
			for index in [a, b, a+SIDES, b, b+SIDES, a+SIDES]:
				surface.add_index(index)
	return surface.commit()


func _build_cord(prop: Node3D) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 36
	mesh.cap_top = false
	mesh.cap_bottom = false
	line.mesh = mesh
	line.name = "BraidedCord"
	_rope.shader = CORD
	line.material_override = _rope
	line.set_meta(&"whitebox_preserve", true)
	prop.add_child(line)
	line.top_level = true
	var bead := SphereMesh.new()
	bead.radius = 0.026
	bead.height = 0.052
	bead.radial_segments = 8
	bead.rings = 4
	path.name = "FlightGuide"
	path.multimesh = MultiMesh.new()
	path.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	path.multimesh.mesh = bead
	path.multimesh.instance_count = 16
	path.material_override = prop._make_mat(Finish.valid, 0.58)
	path.set_meta(&"whitebox_preserve", true)
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	path.layers = 1 << 19
	prop.add_child(path)
	path.top_level = true
	path.global_transform = Transform3D.IDENTITY
	path.hide()


func dock() -> void:
	path.hide()
	line.hide()
	_out = 0.0
	_spread = 0.0
	_rope.set_shader_parameter("tension", 0.0)
	claw.top_level = false
	claw.transform = Transform3D(Basis.IDENTITY, STOW)
	_pose()


func _pose() -> void:
	for finger in _fingers:
		finger.rotation.y = lerpf(-0.63, 0.19, _spread)


func deploy(at: Vector3, direction: Vector3, origin: Vector3, bow_y: float, pulse: float, dt: float, folding: bool, tension: float = 0.0) -> void:
	_spread = move_toward(_spread, 0.09 if folding else 1.0, dt*7.2)
	_pose()
	claw.top_level = true
	claw.global_position = at
	if not direction.is_zero_approx():
		claw.global_basis = Basis.looking_at(direction, Vector3.RIGHT if absf(direction.y) > 0.995 else Vector3.UP)
	var span := claw.to_global(Vector3.BACK*0.102) - origin
	var dist := span.length()
	drum.rotation.x += (dist - _out)/0.095
	_out = dist
	_phase += dt * (27.0 + tension * 18.0)
	line.visible = dist > 0.035
	if not line.visible:
		return
	line.global_transform = Transform3D(Basis.IDENTITY, origin)
	line.custom_aabb = AABB(Vector3.ZERO, span).abs().grow(1.0 + absf(bow_y))
	var dir := span.normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.97 else Vector3.RIGHT).normalized()
	_rope.set_shader_parameter("span", span)
	_rope.set_shader_parameter("side", side)
	_rope.set_shader_parameter("bow", Vector3.UP * bow_y)
	_rope.set_shader_parameter("wave", minf(dist*0.03, pulse))
	_rope.set_shader_parameter("phase", _phase)
	_rope.set_shader_parameter("turn", dist)
	_rope.set_shader_parameter("tension", clampf(tension, 0.0, 1.0))

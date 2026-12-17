@tool
extends RefCounted
## A folding parasol. The canopy, ribs and contact plane share the same crown.
const Finish := preload("res://framework/rendering/WhiteboxStyle.tres")
const Silk := preload("ParasolSilk.gdshader")
const RIBS := 12
const CROWN := 1.055
const RADIUS := 1.04
var crown := Node3D.new()
var silk := ShaderMaterial.new()
var _ribs: Array[MeshInstance3D] = []
var _runner: MeshInstance3D
var _last := Vector3(-1, -1, -1)


func build(prop: Node3D) -> void:
	var model: Node3D = prop.model
	var wood := Finish.wood(Finish.hide_color)
	var brass := Finish.hardware()
	var iron := Finish.finish(Finish.iron, 0.35, 0.4)
	prop._add_cyl(model, "Shaft", 0.014, 0.018, 0.86, Vector3.UP * 0.657, iron)
	prop._add_cyl(model, "Grip", 0.029, 0.035, 0.268, Vector3.UP * 0.288, wood)
	prop._add_torus(model, "Loop", 0.05, 0.078, Vector3.UP * 0.092, brass, Vector3(90, 0, 0))
	for y in [0.166, 0.198, 0.405]:
		prop._add_cyl(model, "GripBinding", 0.036, 0.036, 0.014, Vector3.UP * y, brass)
	_runner = prop._add_cyl(model, "Runner", 0.04, 0.025, 0.10, Vector3.UP * 0.53, brass)
	model.add_child(crown)
	crown.name = "Crown"
	crown.position.y = CROWN
	prop._add_cyl(crown, "Boss", 0.047, 0.067, 0.08, Vector3.ZERO, brass)
	prop._add_cyl(crown, "Ferrule", 0.015, 0.032, 0.115, Vector3.UP*0.079, wood)
	silk.shader = Silk
	var fabric := MeshInstance3D.new()
	fabric.name = "PleatedSilk"
	fabric.mesh = _tailor()
	fabric.material_override = silk
	fabric.set_meta(&"whitebox_preserve", true)
	fabric.extra_cull_margin = 1.0
	crown.add_child(fabric)
	for i in RIBS:
		for j in 3:
			var rod: MeshInstance3D = prop._add_cyl(crown, "Stay", 0.007, 0.009, 1.0, Vector3.ZERO, brass if j == 1 else iron, 6)
			_ribs.append(rod)
	pose(0, 0, 0, 0, false)


func _tailor() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := RIBS * 6
	for ring in 13:
		var r := maxf(0.005, ring/12.0)
		for slice in steps+1:
			var u := float(slice) / steps
			var radial := Vector3(sin(TAU*u), 0.0, cos(TAU*u))
			surface.set_normal((Vector3.UP + radial * (0.72*r)).normalized())
			surface.set_uv(Vector2(u, r))
			surface.add_vertex(radial*r)
			if ring > 0 and slice > 0:
				var end := ring * (steps+1) + slice
				for index in [end-steps-2, end-steps-1, end, end-steps-2, end, end-1]:
					surface.add_index(index)
	return surface.commit()


func pose(spread: float, guard: float, damage: int, flash: float, rebound: bool, wind_load: float = 0.0, wind_phase: float = 0.0) -> void:
	silk.set_shader_parameter("guard", guard)
	silk.set_shader_parameter("damage", float(damage))
	silk.set_shader_parameter("rebound", float(rebound))
	silk.set_shader_parameter("wind_load", wind_load)
	silk.set_shader_parameter("wind_phase", wind_phase)
	var quant_wind := snappedf(wind_load, 0.02)
	if _last == Vector3(spread, flash, quant_wind):
		return
	_last = Vector3(spread, flash, quant_wind)
	silk.set_shader_parameter("flash", flash)
	silk.set_shader_parameter("spread", spread)
	_runner.position.y = lerpf(0.525, 0.788, spread)
	var radius := lerpf(0.095, RADIUS, spread)
	var lift_tip := quant_wind * 0.055 * spread
	var lift_elbow := quant_wind * 0.022 * spread
	for i in RIBS:
		var dir := Vector3(sin(TAU*i/RIBS), 0, cos(TAU*i/RIBS))
		var elbow := dir * (0.52*radius) + Vector3.DOWN * (lerpf(0.395,0.10,spread) - 0.055*flash - lift_elbow)
		var tip := dir * radius + Vector3.DOWN * (lerpf(0.76,0.36,spread) - 0.105*flash - lift_tip)
		_rod(_ribs[3*i], Vector3.ZERO, elbow)
		_rod(_ribs[3*i+1], elbow, tip)
		_rod(_ribs[3*i+2], Vector3.UP*(_runner.position.y-CROWN), elbow)


func _rod(node: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var side := Vector3.UP.cross(b-a).normalized()
	node.transform = Transform3D(Basis(side, b-a, side.cross((b-a).normalized())), (a+b)*0.5)

@tool
extends InteractablePropBase
## Visuals for the recessed pool. WaterVolume3D owns all water behaviour.
const Water := preload("res://framework/interaction/WaterVolume3D.gd")
const SIZE := Vector2(6.0, 5.0)
const DEPTH := 1.7
var water: Water
var _surface := ShaderMaterial.new()
var _column: MeshInstance3D
var _spray: Array[MeshInstance3D] = []
var _foam: StandardMaterial3D
var _center := Vector3.ZERO
var _time := 3.0
var _strength := 0.0
var _is_jet := false

func _build_visuals() -> void:
	var stone := _make_mat(Color("235066"))
	var tile := _make_mat(Color("459798"))
	var rim := _make_mat(Finish.porcelain)
	var stripe := _make_mat(Finish.focus)
	for side in [-1,1]:
		_add_box(self, "Side", Vector3(0.1, DEPTH, SIZE.y), Vector3(side*3.05, -0.79, 0), stone, true)
		_add_box(self, "End", Vector3(SIZE.x+0.2, DEPTH, 0.1), Vector3(0, -0.79, 2.55*side), stone, true)
		_add_box(self, "Coping", Vector3(0.2,0.04,5.0), Vector3(side*3.1,0.065,0), rim)
		_add_box(self, "Coping", Vector3(6.4,0.04,0.2), Vector3(0,0.065,side*2.6), rim)
		for i in 11:
			_add_box(self, "Tile", Vector3(0.25,0.012,0.14), Vector3((i-5)*0.55,0.09,side*2.6), stripe if i==5 else tile)
		for i in 9:
			_add_box(self, "Tile", Vector3(0.14,0.012,0.25), Vector3(side*3.1,0.09,(i-4)*0.55), tile)
	for i in 11:
		_add_box(self, "Seam", Vector3(0.025,0.01,5), Vector3((i-5)*0.5,-1.615,0), tile)
	for i in 9:
		_add_box(self, "Seam", Vector3(6,0.01,0.025), Vector3(0,-1.615,(i-4)*0.5), tile)
	var sheet := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = SIZE
	plane.subdivide_width = 96
	plane.subdivide_depth = 80
	sheet.mesh = plane
	_surface.shader = preload("res://interactables/props/water_seesaw/Pool.gdshader")
	sheet.material_override = _surface
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.set_meta(&"whitebox_preserve", true)
	add_child(sheet)
	if Engine.is_editor_hint():
		return
	water = Water.new()
	water.name = "WaterVolume"
	water.size_m = SIZE
	add_child(water)
	water.splash.connect(_splash)
	water.jet.connect(_emit_jet)
	_foam = _make_mat(Color("9fe5eb"),0.22,0,0.18)
	_foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_column = _add_cyl(self,"Jet",0.09,0.31,1.0,Vector3.ZERO,_foam,24)
	_column.hide()
	for i in 32:
		var drop := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.026 + 0.01*(i%3)
		sphere.height = sphere.radius*2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		drop.mesh = sphere
		drop.material_override = _foam
		drop.set_meta(&"whitebox_preserve", true)
		drop.hide()
		add_child(drop)
		_spray.append(drop)

func _splash(point: Vector3, strength: float) -> void:
	_time = 0.0
	_center = to_local(point).slide(Vector3.UP)
	_is_jet = false
	_strength = strength
	_surface.set_shader_parameter("impact",Vector2(_center.x,_center.z))
	_surface.set_shader_parameter("force",strength)

func _emit_jet(point: Vector3, _speed: float) -> void:
	_splash(point,1.0)
	_is_jet = true

func _process(dt: float) -> void:
	if Engine.is_editor_hint() or _time > 1.6:
		return
	_time += dt
	_surface.set_shader_parameter("age",_time)
	_foam.albedo_color.a = 0.85*(1.0-smoothstep(0.36,0.86,_time))
	_column.visible = _is_jet and _time < 0.56
	if _column.visible:
		var h := maxf(0.02,3.5*(1.0-exp(-_time*16.0))*(1.0-smoothstep(0.12,0.56,_time)))
		_column.scale.y = h
		_column.position = _center + Vector3.UP*h*0.5
	for i in _spray.size():
		var drop := _spray[i]
		var v := Vector3.FORWARD.rotated(Vector3.UP,i*2.4)*(0.8+0.24*(i%6))
		v.y = (6.8 if _is_jet else 2.4)+0.45*(i%5)
		drop.position = _center + v*_time*_strength - Vector3.UP*8.0*_time*_time
		drop.visible = drop.position.y>0 and _time<0.86
		drop.scale.y = 1.0 + absf(v.y - 16.0*_time)*0.17

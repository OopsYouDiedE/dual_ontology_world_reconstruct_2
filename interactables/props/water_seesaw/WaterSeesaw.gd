@tool
extends InteractablePropBase
## Visuals for the recessed pool. WaterVolume3D owns all water behaviour.
const Water := preload("res://framework/interaction/WaterVolume3D.gd")
const Sounds := preload("res://framework/audio/WaterSounds.gd")
const Cues := preload("res://framework/audio/InteractionCues.gd")
const Current := preload("res://framework/interaction/PoolCurrent.gd")
const Cue := Sounds.Cue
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
var _voices: Array[AudioStreamPlayer3D] = []
var _cues := Cues.new()
var _wake_age := 3.0
var _trim: StandardMaterial3D
var _busy := false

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
	_build_return(tile, rim)
	if Engine.is_editor_hint():
		return
	water = Water.new()
	water.name = "WaterVolume"
	water.size_m = SIZE
	water.current = Current.new(water)
	add_child(water)
	water.current.stroke.connect(_stroke)
	water.current.skim.connect(_skim)
	water.current.lift.connect(_emit_jet.bind(10.0))
	water.current.delivered.connect(_delivered)
	_cues.setup(self)
	water.splash.connect(_splash)
	water.jet.connect(_emit_jet)
	if DisplayServer.get_name() != "headless":
		for cue in Cue.values():
			var speaker := Sounds.voice(cue)
			add_child(speaker)
			_voices.append(speaker)
		water.dive_started.connect(func(point: Vector3): _play(Cue.TAKEOFF, point, -9.0))
		water.surfaced.connect(func(point: Vector3): _play(Cue.BUBBLES, point, -5.0))
	_foam = _make_mat(Color("9fe5eb"),0.22,0,0.18)
	_foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_column = _add_cyl(self,"Jet",0.09,0.31,1.0,Vector3.ZERO,_foam,24)
	_column.hide()
	for i in 56:
		var drop := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.011 + 0.006*(i%5)
		sphere.height = sphere.radius*2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		drop.mesh = sphere
		drop.material_override = _foam
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drop.set_meta(&"whitebox_preserve", true)
		drop.hide()
		add_child(drop)
		_spray.append(drop)

func _build_return(tile: Material, rim: Material) -> void:
	_trim = _make_mat(Finish.focus, 0.79)
	var center := Current.INLET
	_surface.set_shader_parameter("inlet", Vector2(center.x, center.z))
	_add_torus(self, "Inlet", Current.RADIUS-0.05, Current.RADIUS, center+Vector3.UP*0.021, _trim)
	_add_torus(self, "Grate", 0.38, 0.45, center+Vector3.DOWN*1.59, rim)
	for i in 7:
		_add_box(self, "Drain", Vector3(0.029,0.045,sqrt(0.16-pow((i-3)*0.11,2))*2.0), center + Vector3(0.11*(i-3),-1.59,0), rim)
	for side in [-1,1]:
		_add_box(self, "CradleSide", Vector3(0.05,0.25,1.24), Current.CRADLE+Vector3(side*0.579,0.125,0), tile, true)
		_add_box(self, "CradleTrim", Vector3(0.056,0.026,1.24), Current.CRADLE+Vector3(side*0.579,0.253,0), _trim)
		var h := 0.31 if side>0 else 0.118
		_add_box(self, "CradleLip", Vector3(1.12,h,0.05), Current.CRADLE+Vector3(0,h*0.5,side*0.59), tile, true)
	_add_box(self, "LandingPad", Vector3(1.12,0.02,1.14), Current.CRADLE+Vector3.UP*0.012, rim)
	var label := Label3D.new()
	label.text = "回流  /  空格"
	label.pixel_size = 0.0024
	label.font_size = 74
	label.rotation.x = -PI/2
	label.modulate = Finish.iron
	label.position = center+Vector3(0,0.117,-1.23)
	label.outline_size = 0
	add_child(label)


func _stroke(point: Vector3, dir: Vector3) -> void:
	_wake_age = 0.0
	var p := to_local(point)
	var d := global_basis.inverse()*dir
	_surface.set_shader_parameter("wave_origin", Vector2(p.x,p.z))
	_surface.set_shader_parameter("wave_dir", Vector2(d.x,d.z))
	_play(Cue.IMPACT, point, -13.0)


func _skim(point: Vector3, count: int) -> void:
	_impact(point, 0.33, false)
	_cues.play(Cues.Cue.TOSS, point, 1.19+0.19*count)


func _delivered() -> void:
	_cues.play(Cues.Cue.RING, to_global(Current.CRADLE))


func _play(cue: int, point: Vector3, db: float) -> void:
	if _voices.is_empty():
		return
	var speaker := _voices[cue]
	speaker.global_position = point
	speaker.volume_db = db
	speaker.play()

func _splash(point: Vector3, strength: float) -> void:
	_play(Cue.IMPACT, point, lerpf(-21.0, -5.5, strength))
	_impact(point, strength, false)

func _impact(point: Vector3, strength: float, jet: bool) -> void:
	_time = 0.0
	_center = to_local(point).slide(Vector3.UP)
	_is_jet = jet
	_strength = strength
	_surface.set_shader_parameter("impact",Vector2(_center.x,_center.z))
	_surface.set_shader_parameter("force",strength)

func _emit_jet(point: Vector3, _speed: float) -> void:
	_play(Cue.JET, point, -6.0)
	_impact(point, 1.0, true)

func _process(dt: float) -> void:
	if Engine.is_editor_hint() or not water:
		return
	if _busy != water.current._full:
		_busy = water.current._full
		_set_mat_color(_trim, Color("cd6b43") if _busy else Finish.focus, 0.79)
		_surface.set_shader_parameter("blocked", _busy)
	if _wake_age < 1.5:
		_wake_age += dt
		_surface.set_shader_parameter("wave_age", _wake_age)
	if _time > 1.6:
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
		var out := Vector3.FORWARD.rotated(Vector3.UP, i * 2.4)
		var age := maxf(0, _time - (i%5) * 0.013)
		var v := out * (0.9 + 0.26*(i%6))
		v.y = (6.8 if _is_jet else 2.6) + 0.52*(i%7)
		v *= _strength
		drop.position = _center + out*0.24 + v*age - Vector3.UP*8.0*age*age
		drop.visible = drop.position.y > 0 and _time < 0.86
		drop.scale.y = 1.0 + absf(v.y - 16.0*age)*0.24

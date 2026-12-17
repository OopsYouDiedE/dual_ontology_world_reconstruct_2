extends Node3D
## Three fixed inspection angles. Geometry comes from the same kit as the trailer.
const S := preload("res://framework/rendering/WhiteboxStyle.tres")
const Stage := preload("res://framework/rendering/AcademyStage.gd")
const Edges := preload("res://framework/rendering/post/CoolDarkroomVisuals.gd")
const Lettering := preload("res://framework/rendering/StreetLettering3D.gd")
const KIT := preload("res://assets/architecture/StreetKit.glb")
var _parts: Node3D
var _paints := {}
var night := false
const Cast := preload("res://levels/sandbox/test_street_print/StreetCast.gd")
@export var inspect_cast := false
var cast: Cast

func _ready() -> void:
	Stage.apply_to_viewport(get_viewport(), $WorldEnvironment, true, false, self)
	_parts = KIT.instantiate()
	_build()
	_parts.free()
	view(0)
	if inspect_cast:
		_show_cast(KEY_4)

func view(index: int) -> void:
	if cast:
		cast.leave()
	var eye: Camera3D = $Eye
	eye.position = [Vector3(2.15,1.48,5.55), Vector3(0.6,1.51,2.47), Vector3(3,1.4,6.4)][index]
	eye.look_at([Vector3(0.13,2.28,0.5), Vector3(1.29,1.49,0.51), Vector3(1.1,6.1,0.0)][index])

func toggle_night() -> void:
	night = not night
	$Sun.light_energy = 0.065 if night else 1.6
	$Sun.light_color = S.night_fill if night else S.sun
	$WorldEnvironment.environment = Stage.environment()
	if night:
		Edges.apply_cool_darkroom_environment($WorldEnvironment.environment, {"ambient_light_energy":0.2})

func _show_cast(key: Key) -> void:
	if not cast:
		cast = Cast.new()
		add_child(cast)
		cast.setup($Eye)
	cast.handle(key)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_2, KEY_3: view(event.keycode-KEY_1)
			KEY_N: toggle_night()
			KEY_4, KEY_5, KEY_TAB: _show_cast(event.keycode)
			KEY_T, KEY_B, KEY_SPACE, KEY_6, KEY_7, KEY_8:
				if cast and cast.visible:
					cast.handle(event.keycode)

func _paint(color: Color, metal := false, glow := false) -> StandardMaterial3D:
	var key := Vector3i(color.to_rgba32(),int(metal),int(glow))
	if not _paints.has(key):
		var surface := S.finish(color,0.55 if metal else 0.01,0.41 if metal else 0.81)
		if glow:
			surface.emission_enabled = true
			surface.emission = color
			surface.emission_energy_multiplier = 1.65
		_paints[key] = surface
	return _paints[key]

func _module(id: int, at: Vector3) -> Node3D:
	var part := _parts.get_child(id-1).duplicate() as Node3D
	add_child(part)
	part.position = at
	for obj in part.get_children():
		var surface := obj as MeshInstance3D
		if not surface:
			continue
		if surface.name.ends_with("SignboardCalligraphy"):
			surface.visible = false
		for i in surface.mesh.get_surface_count():
			var slot := surface.mesh.surface_get_material(i)
			if slot == null:
				continue
			var key := slot.resource_name.trim_prefix("MAT_")
			var finish := S.architecture(key)
			if not finish.is_empty():
				surface.set_surface_override_material(i, _paint(finish[0],finish[1],finish[2]))
	return part

func _block(at: Vector3, size: Vector3, color: Color, metal := false) -> void:
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _paint(color,metal)
	body.mesh = mesh
	body.position = at
	add_child(body)

func _type(copy: String, role: String, at: Vector3, size: float, color: Color) -> void:
	var text := Lettering.new()
	text.role = role
	text.inscription = copy
	text.position = at
	text.font_size = 104
	text.pixel_size = size/104.0
	text.modulate = color
	text.shaded = color == S.lamplight
	text.line_spacing = -7 if role == "notice" else -16
	add_child(text)

func _lamp(at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = 3.6
	light.light_color = S.lamplight
	light.light_energy = 1.25
	add_child(light)

func _build() -> void:
	_block(Vector3(0,-0.23,0),Vector3(38,0.32,24),S.stone)
	for i in range(-4,6):
		for j in range(10):
			var at := Vector3(i*1.2+(j%2)*0.6,-0.04,j*0.67)
			_block(at,Vector3(1.19,0.08,0.66),S.stone.darkened(0.13+0.035*((i+j+6)%4)))
	# Close the return walls behind the shopfronts and the upper landing.
	_block(Vector3(-1.95,4.4,-2.75), Vector3(8.08,10.0,1.72),S.frame)
	_block(Vector3(3.92,1.91,-4.27),Vector3(4.45,4.0,1.67),S.stone.darkened(0.38))
	_block(Vector3(2.052,2.5,-1.88),Vector3(0.18,5.0,4.06),S.frame)
	for x in [-10.2,-6.1,-2.0,6.25]:
		_module(2,Vector3(x,0,0))
		_module(3,Vector3(x,3.46,-0.34))
		_module(1,Vector3(x,7.16,-0.55))
	_module(8, Vector3(2.14,0,0.46))
	_module(7,Vector3(-7.94,0.55,1.59))
	_module(1,Vector3(-6.4,0.0,1.4)).rotation_degrees.y=90
	_module(3,Vector3(-6.4,4.0,1.4)).rotation_degrees.y=90
	_lamp(Vector3(-5.34,2.35,1.45))
	_lamp(Vector3(3.5,5.72,-3.76))
	# Lamps tint the windows above the sign and catch the edge of the eaves.
	_lamp(Vector3(-1.62,4.8,0.26))
	_lamp(Vector3(1.55,4.8,0.26))
	_module(4, Vector3(1.7,7.2,-5.1))
	_module(1, Vector3(2.14,3.96,-3.58))
	_module(7, Vector3(-4.15,0.35,1.77))
	_lamp(Vector3(-2.25,2.45,1.96))
	_lamp(Vector3(1.26,2.32,1.56))
	# The wooden fascia faces the street along +Z.
	_block(Vector3(0,3.0,0.91),Vector3(3.78,0.94,0.12),S.frame)
	_block(Vector3(0,3.0,0.98),Vector3(3.62,0.8,0.038),S.brass,true)
	_block(Vector3(0,3.0,1.01),Vector3(3.55,0.73,0.04),S.signboard)
	_type("江 海 印 社","shop",Vector3(0,3.02,1.041),0.56,S.lamplight)
	_type("新\n刊\n發\n售","sign",Vector3(-1.31,1.78,1.085),0.275,S.street_ink)
	_type("南\n北\n茶\n莊","sign",Vector3(-5.10,1.74,0.905),0.24,S.street_ink)
	_block(Vector3(1.29,1.48,0.45),Vector3(1.19,1.51,0.1),S.frame)
	_block(Vector3(1.29,1.48,0.512),Vector3(1.07,1.38,0.025),S.ivory)
	_type("本 社 敬 啟","sign",Vector3(1.29,1.98,0.53),0.151,S.cinnabar.darkened(0.24))
	_block(Vector3(1.29,1.84,0.53),Vector3(0.91,0.009,0.01),S.cinnabar)
	for column in 4:
		var line: String = ["本社承印書報","名片箋紙各件","來稿請留住址","夜間亦可收件"][column]
		_type("\n".join(line.split("")),"notice",Vector3(1.61-column*0.21,1.39,0.534),0.121,S.street_ink)
	_type("No. 27","roman",Vector3(1.29,0.938,0.534),0.093,S.street_ink)

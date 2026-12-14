@tool
extends Node3D
## Positions use the centre of the aisle as the origin. Bay numbers follow the walking route.
const BAYS := [
	["随身收纳", "INVENTORY", "戴上工具腰带解锁 3 个挂载点，再把黑马放进抽屉", "E  装备 / 拾取 / 开柜     I  背包"],
	["搬运与摆放", "PLACEMENT", "空手翻上大箱，再把小箱放到箱顶或网格桌上", "E  抱箱 / 桌面     左键  放置     空格  攀上大箱"],
	["坐姿与对局", "SEATING  /  CHESS", "连人带椅跳起来，起身后到棋桌前挑战残局", "E  入座 / 起身     R F  升降     空格  连椅跳"],
	["照明与反射", "LIGHT  /  OPTICS", "让反射光在两个金环内各停留片刻，释放光球", "E  转镜 / 开灯     F  调俯仰     J K  转灯     T  光路"],
	["载货与坡道", "TRANSPORT", "空车练装载，满车试急转、刹车与上坡", "E  抱箱 / 扶手     左键  装车     R  换格     空格  上车"],
	["滚动与平衡", "BALANCE", "推倒木桶，跳上横桶或大球保持平衡", "E  推倒 / 扶正 / 抱球     空格  骑乘"],
	["摆动与惯性", "MOMENTUM", "抱球入座，顺势交替按 W / S 荡高，右键抛物，空格跳离", "E  抱球 / 入座     F  20 米大秋千"],
	["滑轮与配重", "COUNTERWEIGHT", "向吊篮投球，观察配重变化，再拉杆解锁", "E  抱球 / 解锁     右键  蓄力投掷"],
	["攀爬与架桥", "TRAVERSAL", "左侧登上高台，右侧拿起折叠梯，面向沟沿架桥", "E  搬梯 / 攀爬     F  架设     R  收梯"],
	["弹跳与滑翔", "AIR TIME", "钩住管道荡向远台，或戴伞滑翔、到右侧圆圈回球", "E  佩戴     左键  发射 / 收回 · 开合伞     Ctrl  停弹"],
	["跳水与回流", "WATER JET", "抱球跳水，或冲游把浮物推入回流圈送回跳台", "空格  跳水     Q  入水弹射     Shift  冲游     圈内空格  回跳台"],
	["照片空间", "SCENE COPY", "自由拍黑白照，贴墙通往取景处，或到 09 铺桥过沟", "E  拿相机     R  自由取景     左键  拍照 / 放置     滚轮  门 / 桥"],
]
const STYLE := preload("res://framework/rendering/WhiteboxStyle.tres")
var _accents := [STYLE.tile, STYLE.antique, STYLE.indigo, STYLE.frame, STYLE.cinnabar]
var _ink := STYLE.signboard
var _ivory := STYLE.ivory
var _paints := {}

func _ready() -> void:
	if get_child_count():
		return
	# Continuous clerestory with a suspended spine and transverse light strips.
	# Open the roof over the indoor swing so a full revolution clears it.
	_beam(Vector3(0, 6.8, -7.5), Vector3(28.2, 0.2, 45.2), STYLE.plaster)
	_beam(Vector3(5, 6.8, -38.6), Vector3(18.2, 0.2, 17), STYLE.plaster)
	_beam(Vector3(-9.1, 6.8, -43.6), Vector3(10, 0.2, 7), STYLE.plaster)
	_swing_field()
	for side in [-1, 1]:
		_beam(Vector3(3.1 * side, 6.28, -16), Vector3(0.26, 0.8, 62), _ink)
		_box(self, Vector3(2.93 * side, 5.91, -16), Vector3(0.08, 0.09, 62), _ivory, true)
		_box(self, Vector3(2.8 * side, 0.003, -14.5), Vector3(0.054, 0.005, 50), _ink)
		for stripe in 5:
			_box(self, Vector3(13.9 * side, 5.45, 6.8 - stripe * 12), Vector3(0.16, 1.08, 11.65), _ivory, true)
	for cross in 11:
		var z := 11.0 - 5.5 * cross
		var cut := 5.0 if z < -30.0 and z > -40.0 else 0.0
		_beam(Vector3(cut, 6.12, z), Vector3(28 - cut * 2, 0.4, 0.4), _ink)
		_box(self, Vector3(cut, 5.91, z), Vector3(27 - cut * 2, 0.045, 0.18), _ivory, true)
	_header()
	_text(self, "10   –   12     ↶", Vector3(-1.6, 0.012, 7.1), 0.32, _ink, -90)
	for index in 3:
		var x: float = [-8.0,8.0,0.0][index]
		var frame := _frame(Vector3(x,0,24.9 if index == 2 else 32.8),180)
		if index == 2:
			for side in [-1,1]:
				_box(self,Vector3(2.85*side,6.42,24.9),Vector3(0.06,4.4,0.06),_ink)
		_wide_sign(frame,9+index,_accents[index],0.78)
		_text(_frame(Vector3(x,0.012,15),180),"%02d"%[index+10],Vector3.ZERO,0.68,_accents[index],-90)
		for side in [-1,1]:
			_box(self,Vector3(x+3.65*side,0.009,24),Vector3(0.06,0.012,17),_accents[index])
	# Leave the water court open above the launch and landing area.
	_beam(Vector3(-5,8.7,24),Vector3(18.2,0.2,18.0),STYLE.plaster)
	for z in [16.5,22.0,27.5,32.6]:
		_beam(Vector3(-5,8.02,z),Vector3(18,0.4,0.4),_ink)
		_box(self,Vector3(-5,7.81,z),Vector3(17,0.045,0.18),_ivory,true)
	for side in [-1, 1]:
		var line := _box(self, Vector3(-9.75, 0.416, -22 + 1.4 * side), Vector3(4.56, 0.012, 0.075), _accents[2], true)
		line.rotation.z = -atan2(0.8, 4.5)
	for i in 9:
		_bay(i)
	_box(self, Vector3(-0.5, 2.44, -43.97), Vector3(4.98, 0.1, 0.09), _accents[4], true)
	_text(self, "2.5 M", Vector3(0.64, 1.84, -43.975), 0.31, _ink)
	for x in [2.92, 5.08]:
		_box(self, Vector3(x, 0.006, -44.25), Vector3(0.11, 0.008, 5.45), _accents[4])
	_text(self, "2.0 M   /   BRIDGE", Vector3(4, -1.18, -44), 0.23, _ivory, -90)

func _swing_field() -> void:
	var center := get_parent().get_node("GiantSwing").position as Vector3
	_beam(center + Vector3.DOWN * 0.15, Vector3(128, 0.3, 260), STYLE.plaster)
	var field := _frame(center, 0)
	for distance in range(-120, 121, 5):
		var major := distance % 10 == 0
		var color := STYLE.cinnabar if abs(distance) == 20 else _ink
		_box(field, Vector3(0, 0.004, distance), Vector3(12 if major else 4, 0.008, 0.08), color)
		if major:
			for side in [-1, 1]:
				_text(field, "%d m" % abs(distance), Vector3(side * 7, 0.018, distance), 0.52, color, -90)
	for side in [-1, 1]:
		_box(field, Vector3(side * 5, 0.003, 0), Vector3(0.07, 0.005, 250), STYLE.cinnabar)


func _header() -> void:
	var sign := _frame(Vector3(0, 3.72, 2.6), 0)
	_box(sign, Vector3.ZERO, Vector3(8.6, 1.46, 0.22), _ink)
	for x in [-2.7, 2.7]:
		_box(sign, Vector3(x, 1.49, 0), Vector3(0.045, 1.55, 0.045), _ink)
	_box(sign, Vector3(-4.16, 0, 0.12), Vector3(0.24, 1.46, 0.04), _accents[0], true)
	_text(sign, "交 互 演 示 厅", Vector3(-1.89, 0, 0.128), 0.58, _ivory, 0, &"shop")
	_text(sign, "INTERACTION   GALLERY", Vector3(1.83, 0.18, 0.128), 0.25, _accents[0])
	_text(sign, "12   STATIONS     /     22   OBJECTS", Vector3(1.83, -0.24, 0.128), 0.157, _ivory)
	_text(self, "01   –   09", Vector3(1.3, 0.012, 7.1), 0.32, _ink, -90)
	for i in 5:
		for sign_x in [-1, 1]:
			var stripe := _box(self, Vector3(0.32 * sign_x, 0.006, 4.5 - i * 11), Vector3(0.73, 0.008, 0.1), _accents[i])
			stripe.rotation_degrees.y = -sign_x * 27.0

func _bay(i: int) -> void:
	var row := i >> 1
	var side := -1 if i % 2 == 0 else 1
	var accent: Color = _accents[row]
	var z := -11.0 * row
	var bay := _frame(Vector3(13.77 * side, 0, z), -90.0 * side) if i < 8 else _frame(Vector3(0, 0, -46.77), 0)
	if i in [6, 7]:
		# Keep tall moving exhibits clear of the instructions.
		var plaque := _frame(Vector3(13.77 * side, 0, z + side * -2.65), -90.0 * side)
		_box(plaque, Vector3(0, 2.78, 0), Vector3(4.2, 3.14, 0.18), _ink)
		_box(plaque, Vector3(0, 4.3, 0.1), Vector3(4.2, 0.11, 0.04), accent, true)
		_text(plaque, "%02d" % (i + 1), Vector3(-1.25, 3.45, 0.11), 0.78, accent)
		_text(plaque, BAYS[i][0], Vector3(0.65, 3.57, 0.11), 0.37, _ivory)
		_text(plaque, BAYS[i][1], Vector3(0.65, 3.1, 0.11), 0.165, accent)
		var lines := "抱球入座，右键抛物\nF  前往 20 米大秋千" if i == 6 else "向吊篮投球，观察配重\n再拉动立柱上的拉杆"
		_text(plaque, lines, Vector3(0, 2.11, 0.11), 0.29, _ivory, 0, &"notice")
	else:
		_wide_sign(bay, i, accent)
	if i == 8:
		return
	_floor_marks(bay, i, accent, side, z)

func _wide_sign(bay: Node3D, i: int, accent: Color, ratio := 1.0) -> void:
	bay.scale.x = ratio
	var y := 3.3 if i < 8 else 4.15
	_box(bay, Vector3(0, y, 0), Vector3(9.6, 1.98, 0.18), _ink)
	_box(bay, Vector3(-3.72, y, 0.105), Vector3(1.94, 1.8, 0.04), accent)
	_text(bay, "%02d" % (i + 1), Vector3(-3.72, y, 0.145), 0.95, _ivory)
	_text(bay, BAYS[i][0], Vector3(-1.02, y + 0.38, 0.11), 0.47, _ivory)
	_text(bay, BAYS[i][1], Vector3(2.57, y + 0.38, 0.11), 0.2, accent)
	_text(bay, BAYS[i][2], Vector3(0.96, y - 0.4, 0.11), 0.235, _ivory, 0, &"notice")

func _floor_marks(bay: Node3D, i: int, accent: Color, side: int, z: float) -> void:
	for x in [-5, 5]:
		_box(bay, Vector3(x, 2.4, 0), Vector3(0.12, 4.8, 0.2), accent, true)
		_box(bay, Vector3(x, 0.008, 5.1), Vector3(0.09, 0.009, 9.9), accent)
	_box(bay, Vector3(0, 0.008, 10.05), Vector3(10, 0.009, 0.09), accent)
	var marks := MultiMeshInstance3D.new()
	var ticks := MultiMesh.new()
	ticks.transform_format = MultiMesh.TRANSFORM_3D
	ticks.instance_count = 21
	ticks.mesh = BoxMesh.new()
	ticks.mesh.material = _paints[Vector2i(_ink.to_rgba32(), 0)]
	for tick in ticks.instance_count:
		var length := 0.36 if tick % 4 == 0 else 0.14
		var at := Vector3(tick * 0.45 - 4.5, 0.007, 9.96 - length * 0.5)
		ticks.set_instance_transform(tick, Transform3D(Basis.from_scale(Vector3(0.035, 0.006, length)), at))
	marks.multimesh = ticks
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bay.add_child(marks)
	# The angled blades face incoming visitors. Leave the entire aisle open to carts.
	var blade := _frame(Vector3(5.16 * side, 2.5, z + 4.99), -32 * side)
	_box(blade, Vector3.ZERO, Vector3(3.1, 1.17, 0.2), _ink)
	_box(blade, Vector3(-0.97, 0, 0.105), Vector3(1.08, 1.17, 0.035), accent)
	_text(blade, "%02d" % (i + 1), Vector3(-0.97, 0, 0.14), 0.58, _ivory)
	_text(blade, BAYS[i][0], Vector3(0.54, 0.13, 0.13), 0.29, _ivory)
	_text(blade, BAYS[i][1], Vector3(0.54, -0.24, 0.13), 0.106, accent)
	_box(blade, Vector3(1.4 * side, 1.75, 0), Vector3(0.075, 2.56, 0.075), _ink)
	_text(self, "%02d" % (i + 1), Vector3(3.25 * side, 0.012, z), 0.62, _ink, -90)

func _frame(at: Vector3, yaw: float) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	node.position = at
	node.rotation_degrees.y = yaw
	return node

func _beam(at: Vector3, size: Vector3, color: Color) -> void:
	# Visible girders and roof slabs are valid holds. Leave the pool skylight open.
	var body := StaticBody3D.new()
	body.position = at
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	_box(body, Vector3.ZERO, size, color)

func _box(frame: Node3D, at: Vector3, size: Vector3, color: Color, lit := false) -> MeshInstance3D:
	var key := Vector2i(color.to_rgba32(), int(lit))
	if not _paints.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		if lit:
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paints[key] = paint
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _paints[key]
	var node := MeshInstance3D.new()
	frame.add_child(node)
	node.position = at
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _text(frame: Node3D, copy: String, at: Vector3, height: float, color: Color, pitch := 0.0, role: StringName = &"sign") -> void:
	var label := Label3D.new()
	frame.add_child(label)
	label.position = at
	label.rotation_degrees.x = pitch
	if role == &"sign" and STYLE.covers(STYLE.roman, copy):
		role = &"roman"
	STYLE.letter(label, copy, role)
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.modulate = color.lightened(0.32) if role == &"roman" and color != _ivory and color != _ink else color
	label.outline_size = 0
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

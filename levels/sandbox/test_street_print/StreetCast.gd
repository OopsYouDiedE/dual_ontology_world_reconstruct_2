extends Node3D
## Static texture inspection in PrintStreet's main viewport.
const Paint := preload("res://tools/character_fit/PortraitMaterials.gd")
var models := {}
var materials := {}
var actor := ""
var original := true
var relief := true
var close := false
var status: Label
var camera: Camera3D


func setup(eye: Camera3D) -> void:
	camera = eye
	position = Vector3(0.2, 0.005, 2.25)
	status = Label.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("15212ee6")
	box.set_corner_radius_all(6)
	box.set_content_margin_all(14)
	status.add_theme_stylebox_override("normal", box)
	status.add_theme_font_size_override("font_size", 18)
	status.add_theme_color_override("font_color",Color("ffeaca"))
	status.add_theme_constant_override("outline_size",1)
	status.position = Vector2(22,18)
	add_child(status)


func load_model(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path,state) != OK:
		push_error("Cannot load " + path)
		return null
	return doc.generate_scene(state) as Node3D


func build(id: String) -> bool:
	var image := Image.load_from_file("res://docs/rendering/stepped_alley/" + id +
			("_body.png" if id == "quer" else "_body_v2.png"))
	if not image or image.is_empty():
		return false
	var body := load_model(Paint.DIR + id + "_sculpt.glb")
	if not body:
		return false
	var hair := load_model(Paint.DIR + id + "_locks.glb")
	if not hair:
		body.free()
		return false
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.add_child(body)
	var paint := Paint.new()
	image.generate_mipmaps()
	paint.body_sheet = ImageTexture.create_from_image(image)
	paint.direct = paint.direct_material(id)
	paint.hide_legacy(pivot)
	paint.shade(pivot,1.0)
	paint.paint_locks(hair,id)
	body.add_child(hair)
	if paint.body_materials.is_empty():
		pivot.queue_free()
		return false
	materials[id] = paint.body_materials
	models[id] = pivot
	return true


func _select(id: String) -> void:
	if not models.has(id) and not build(id):
		push_error("Missing study assets for " + id)
		return
	actor = id
	for key in models:
		models[key].visible = key == actor
	show()
	status.show()


func refresh() -> void:
	for mat in materials[actor]:
		mat.set_shader_parameter("use_sheet",original)
		mat.set_shader_parameter("relief_strength",1.0 if relief else 0.0)
	var aim := position + Vector3.UP * (1.27 if close else 0.90)
	if close and actor == "quer":
		aim.y -= 0.08
	camera.position = aim + Vector3.BACK * (1.4 if close else 2.52) + Vector3.UP * 0.22
	camera.look_at(aim)
	status.text = "%s    /    %s    /    法线 %s\n4 侦探    5 雀儿    Tab 切换    ← → 转身    空格 远近\n6 正面    7 侧面    8 背面    T 贴图    B 法线\nN 日夜    1–3 街景" % [
		"侦探" if actor == "detective" else "雀儿", "原画投影" if original else "UV 图集", "开" if relief else "关"]


func leave() -> void:
	hide()
	status.hide()


func _process(delta: float) -> void:
	if visible:
		var axis := float(Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_LEFT))
		rotate_y(axis*delta*1.65)


func handle(key: Key) -> void:
	match key:
		KEY_4: _select("detective")
		KEY_5: _select("quer")
		KEY_TAB: _select("quer" if actor == "detective" else "detective")
		KEY_T: original = not original
		KEY_B: relief = not relief
		KEY_SPACE: close = not close
		KEY_6: rotation.y = 0
		KEY_7: rotation.y = -PI/2
		KEY_8: rotation.y = PI
		_: return
	if not actor.is_empty():
		refresh()

extends SceneTree
## Run with -- --capture --no-mouse-capture to inspect the street and gallery.
const STYLE := preload("res://framework/rendering/WhiteboxStyle.tres")
const Stage := preload("res://framework/rendering/AcademyStage.gd")
const Edge := preload("res://framework/rendering/post/CoolDarkroomVisuals.gd")
const Gallery := preload("res://levels/sandbox/test_综合_交互演示厅/test_综合_交互演示厅.tscn")
const Street := preload("res://levels/sandbox/test_street_print/test_street_print.tscn")
const OUT := "res://.runtime/look-review"
var fails := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		push_error(what)

func labels(scene: Node) -> void:
	var found := 0
	for label: Label3D in scene.find_children("*","Label3D",true,false):
		if label.text.is_empty():
			continue
		found += 1
		check(label.font != null and not label.font is SystemFont, label.name)
		check(label.font != null and STYLE.covers(label.font,label.text), label.text)
	print(scene.name," boards: ",found)
	check(found>5,"expected scene lettering")

func snap(id: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args():
		return
	for n in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(OUT+"/"+id+".png")==OK,"save "+id)

func run() -> void:
	root.get_node("WindowFocusMouseGuard").disable_mouse_capture()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for face in [STYLE.shop, STYLE.roman, STYLE.sign_face, STYLE.notice, STYLE.interface_face.base_font]:
		check(not face.allow_system_fallback,face.resource_path)
	check(STYLE.type_for("江 海 印 社",&"shop")==STYLE.shop,"brush")
	check(STYLE.type_for("帝國鐵道",&"shop")==STYLE.sign_face,"entire title must change face")
	check(STYLE.type_for("新刊發售",&"notice")==STYLE.notice,"Fang")
	check(STYLE.type_for("No. 27",&"roman")==STYLE.roman,"Roman")
	check(STYLE.covers(STYLE.interface_face.base_font,"↶ ↻ ▸ ✓ ✗ 背包"),"HUD signs")
	check(STYLE.covers(STYLE.sign_face,"帝國郵務局　江海印社"),"traditional")
	check(preload("res://framework/ui/UiTheme.gd").make_font()==STYLE.interface_face,"UI type")
	var hud := Label.new()
	root.add_child(hud)
	# Godot loads the default theme before the scene's resource cache.
	var hud_font := hud.get_theme_font("font")
	check(hud_font.resource_path == STYLE.interface_face.resource_path and STYLE.covers(hud_font, "裝備"), "project default font")
	hud.free()
	var late := Label3D.new()
	late.text = "江海印社"
	root.add_child(late)
	check(late.font == STYLE.sign_face, "late board")
	late.free()
	var custom := Label3D.new()
	custom.font = STYLE.notice
	root.add_child(custom)
	check(custom.font == STYLE.notice, "preserve authored text")
	custom.free()
	var env := Stage.environment()
	Edge.apply_cool_darkroom_environment(env)
	check(env != STYLE.daylight and STYLE.daylight.background_mode==Environment.BG_SKY,"day isolated")
	check(env.tonemap_mode==Environment.TONE_MAPPER_AGX,"AgX")
	var street = Street.instantiate()
	root.add_child(street)
	current_scene = street
	for n in 4:
		await process_frame
	labels(street)
	var eye := street.get_node("Eye") as Camera3D
	if not Stage.is_render_lite():
		check(Edge.is_edge_enabled(eye),"active ink")
		check(Edge.attach_edge_pass(eye)==eye.get_node(Edge.EDGE_NODE_NAME),"single edge pass")
		var second := Camera3D.new()
		street.add_child(second)
		second.make_current()
		for frame in 2:
			await process_frame
		check(Edge.is_edge_enabled(second) and not Edge.is_edge_enabled(eye),"camera handoff")
		eye.make_current()
		for frame in 2:
			await process_frame
		check(Edge.is_edge_enabled(eye) and not Edge.is_edge_enabled(second),"camera return")
		second.queue_free()
	await snap("street")
	street.view(1)
	await snap("notice")
	street.view(2)
	await snap("sky")
	street.view(0)
	street.toggle_night()
	await snap("night")
	street.queue_free()
	await process_frame
	await process_frame
	var hall = Gallery.instantiate()
	root.add_child(hall)
	current_scene = hall
	for n in 12:
		await physics_frame
	labels(hall)
	await snap("gallery")
	hall._travel(1)
	await snap("sign")
	check(Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,"mouse")
	hall.queue_free()
	await process_frame
	await process_frame
	print("Project look: ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)

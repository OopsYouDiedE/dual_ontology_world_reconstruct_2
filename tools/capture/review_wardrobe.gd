extends SceneTree
## Standalone Forward+ wardrobe fitting. Never changes the production scene or GLB.
## --script res://tools/capture/review_wardrobe.gd -- <hero> <absolute-or-res-GLB> [--original <original.glb>] [--capture]
const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Lantern := preload("res://world/props/desk_kit/DeskLantern3D.gd")
const Watch := preload("res://world/props/desk_kit/PocketWatch3D.gd")
const HEROES := ["detective", "hale", "quer", "lucian"]
const OUTPUT := "res://.runtime/wardrobe_review"
var hero: String
var angle := 0.0
var camera: Camera3D
var actor: Node3D
var holder: Node3D
var light: Node3D
var watch: Node3D
var status: Label
var replacements: Array[MeshInstance3D] = []
var originals: Array[Mesh] = []
var variants: Array[Mesh] = []
var finished := true

func _initialize() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args[0] not in HEROES:
		printerr("Usage: -- <detective|hale|quer|lucian> <candidate.glb> [--original <original.glb>] [--capture]")
		quit(2)
		return
	hero = args[0]
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		printerr("Wardrobe fitting requires a visible Forward+ viewport.")
		quit(2)
		return
	root.title = "Wardrobe fitting — " + hero
	root.size = Vector2i(1240, 740)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("353b43")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("dce6e9")
	env.environment.ambient_light_energy = 0.56
	root.add_child(env)
	for lamp: Array in [[Vector3(1.3, 2.5, 3.0), 0.60], [Vector3(-1.4, 2.2, -2.8), 0.39]]:
		var sun := DirectionalLight3D.new()
		root.add_child(sun)
		sun.position = lamp[0]
		sun.look_at(Vector3(0.0, 1.03, 0.0))
		sun.light_energy = lamp[1]
	actor = Node3D.new()
	root.add_child(actor)
	if not Cast.attach_hero(actor, hero):
		quit(1)
		return
	if hero == "detective":
		var player := Player.new()
		root.add_child(player)
		player.set_physics_process(false)
		player.set_view(Player.VIEW_SHOULDER)
		player.controls = false
		player.spawn_at(Vector3.ZERO, PI)
		holder = player
		light = Lantern.new()
		root.add_child(light)
		player.hold_lantern(light)
		light.lit = false
		watch = Watch.new()
		root.add_child(watch)
		player.hold_watch(watch)
	var expected := actor.get_meta("skeleton") as Skeleton3D
	var replacement := _load_body_mesh(args[1], expected)
	if replacement == null:
		quit(1)
		return
	var original_path := args.find("--original")
	var baseline: Mesh
	if original_path != -1:
		if original_path + 1 >= args.size():
			quit(2)
			return
		baseline = _load_body_mesh(args[original_path + 1], expected)
		if baseline == null:
			quit(1)
			return
	for model: Node3D in [actor] if holder == null else [actor, holder.visual]:
		var source := _body(model)
		replacements.append(source)
		originals.append(source.mesh if baseline == null else baseline)
		variants.append(replacement)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.05
	camera.make_current()
	_turn(0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if "--capture" in args:
		await _capture()
		quit()
		return
	_controls()
	_show(true)
	_pose(&"carry" if holder != null else &"idle")
	root.window_input.connect(_input)

func _controls() -> void:
	var canvas := CanvasLayer.new()
	root.add_child(canvas)
	var panel := PanelContainer.new()
	panel.position = Vector2(22, 22)
	canvas.add_child(panel)
	var rows := VBoxContainer.new()
	panel.add_child(rows)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 18)
	rows.add_child(status)
	var bar := HBoxContainer.new()
	rows.add_child(bar)
	_button(bar, "Original / rebuilt · Space", func(): _show(not finished))
	_button(bar, "Front", _turn.bind(0.0))
	_button(bar, "Three-quarter", _turn.bind(0.68))
	_button(bar, "Back", _turn.bind(PI))
	_button(bar, "Idle · 1", _pose.bind(&"idle"))
	_button(bar, "Walk · 2", _pose.bind(&"walk"))
	_button(bar, "Interact · 3", _pose.bind(&"interact"))
	if holder != null:
		_button(bar, "Lantern · 4", _pose.bind(&"carry"))
		_button(bar, "Toggle light · L", func(): light.lit = not light.lit)
	var hint := Label.new()
	hint.text = "A / D: orbit     •     Esc: close fitting room"
	rows.add_child(hint)

func _button(row: HBoxContainer, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	row.add_child(button)

func _show(after: bool) -> void:
	finished = after
	for i in replacements.size():
		var part := replacements[i]
		for j in part.mesh.get_surface_count():
			part.set_surface_override_material(j, null)
		part.mesh = variants[i] if after else originals[i]
	Cast._apply_finish(actor, hero + "_fitting")
	if holder != null:
		Cast._apply_finish(holder.visual, hero + "_fitting")
	if status != null:
		status.text = hero.capitalize() + ("  —  Rebuilt wardrobe" if after else "  —  Original wardrobe")

func _pose(clip: StringName, fraction: float = -1.0) -> void:
	var carrying := clip == &"carry" and holder != null
	actor.visible = not carrying
	if holder != null:
		holder.visible = carrying
		light.visible = carrying
		watch.visible = carrying
	var animation := actor.get_meta("animation_player") as AnimationPlayer
	if not carrying and animation.has_animation(clip):
		animation.play(clip)
		if fraction >= 0.0:
			animation.pause()
			animation.seek(animation.get_animation(clip).length * fraction, true)

func _turn(to: float) -> void:
	angle = to
	camera.position = Vector3(sin(angle) * 3.0, 0.98, cos(angle) * 3.0)
	camera.look_at(Vector3(0.0, 0.98, 0.0))

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	match event.keycode:
		KEY_ESCAPE: quit()
		KEY_SPACE: _show(not finished)
		KEY_A: _turn(angle - 0.17)
		KEY_D: _turn(angle + 0.17)
		KEY_1: _pose(&"idle")
		KEY_2: _pose(&"walk")
		KEY_3: _pose(&"interact")
		KEY_4: _pose(&"carry")
		KEY_L:
			if light != null: light.lit = not light.lit

func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for after: bool in [false, true]:
		_show(after)
		var clips := [&"idle", &"walk", &"interact"]
		if holder != null: clips.push_front(&"carry")
		for clip: StringName in clips:
			var fractions := [0.25, 0.5, 0.75] if clip in [&"walk", &"interact"] and after else [0.5]
			for fraction: float in fractions:
				_pose(clip, fraction)
				for view: float in [0.0, 0.68, PI]:
					_turn(view)
					for frame in 3: await RenderingServer.frame_post_draw
					var file := "%s-%s-%s-%d-%d.png" % [hero, "rebuilt" if after else "original", clip, roundi(fraction * 100), roundi(rad_to_deg(view))]
					var err := root.get_texture().get_image().save_png(OUTPUT.path_join(file))
					if err != OK: push_error("Capture write failed: " + file)

func _load_body_mesh(path: String, expected: Skeleton3D) -> Mesh:
	var importer := GLTFDocument.new()
	var data := GLTFState.new()
	if importer.append_from_file(path, data) != OK:
		printerr("Unable to read fitting asset: ", path)
		return null
	var imported := importer.generate_scene(data)
	var skeletons := imported.find_children("*", "Skeleton3D", true, false)
	var candidate := skeletons[0] as Skeleton3D if skeletons.size() == 1 else null
	var result: Mesh
	if _same_skeleton(expected, candidate):
		var body := _body(imported)
		if body != null: result = body.mesh
	else:
		printerr("Fitting asset must retain the production skeleton and rest pose: ", path)
	imported.free()
	return result

func _same_skeleton(a: Skeleton3D, b: Skeleton3D) -> bool:
	if a == null or b == null or a.get_bone_count() != b.get_bone_count():
		return false
	for i in a.get_bone_count():
		if a.get_bone_name(i) != b.get_bone_name(i) or a.get_bone_parent(i) != b.get_bone_parent(i):
			return false
		if not a.get_bone_rest(i).is_equal_approx(b.get_bone_rest(i)):
			return false
	return true

func _body(tree: Node) -> MeshInstance3D:
	var best: MeshInstance3D
	var count := 0
	for part: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.skin == null: continue
		var n: int = part.mesh.surface_get_array_len(0)
		if n > count:
			count = n
			best = part
	return best

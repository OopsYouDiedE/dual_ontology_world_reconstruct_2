extends Node
## Global defaults also cover scenes run directly with F6. Never style secondary
## subviewports as a second level or rewrite a document's typeset page.
const STYLE := preload("res://framework/rendering/WhiteboxStyle.tres")
const Stage := preload("res://framework/rendering/AcademyStage.gd")
const Edges := preload("res://framework/rendering/post/CoolDarkroomVisuals.gd")

var _camera: Camera3D
var _edge: MeshInstance3D

func _ready() -> void:
	var root := get_tree().root
	# Apply after import so a fresh checkout can boot the editor before fontdata exists.
	var interface_theme := Theme.new()
	interface_theme.default_font = STYLE.interface_face
	root.theme = interface_theme
	var fallback := Stage.environment()
	if Stage.is_render_lite():
		fallback.glow_enabled = false
		fallback.ssao_enabled = false
	root.world_3d.fallback_environment = fallback
	get_tree().node_added.connect(_bind)
	if Stage.is_render_lite():
		set_process(false)
	else:
		RenderingServer.global_shader_parameter_set(&"look_shadow_tint", STYLE.shade)

func _bind(node: Node) -> void:
	if node is Label3D:
		var label := node as Label3D
		if label.font == null:
			var role: StringName = label.get_meta(&"lettering", &"sign")
			if role == &"sign" and not label.text.is_empty() and STYLE.covers(STYLE.roman, label.text):
				role = &"roman"
			STYLE.letter(label, label.text, role)
	elif node is WorldEnvironment and node.get_viewport() == get_tree().root:
		# Standalone scenes may supply their own night exposure or indoor background.
		var world := node as WorldEnvironment
		if world.environment == null or world.environment == STYLE.daylight:
			world.environment = Stage.environment()
		elif world.environment.tonemap_mode != STYLE.daylight.tonemap_mode:
			var env := world.environment.duplicate() as Environment
			env.tonemap_mode = STYLE.daylight.tonemap_mode as Environment.ToneMapper
			world.environment = env

func _process(_delta: float) -> void:
	var root := get_tree().root
	var active := root.get_camera_3d()
	if not root.get_meta(&"stage_ink", true):
		active = null
	if active == (_camera if is_instance_valid(_camera) else null) and (active == null or is_instance_valid(_edge)):
		return
	# Reuse a single edge-pass quad across camera switches instead of leaking hidden children.
	var prior_edge := _edge if is_instance_valid(_edge) else null
	var resume_visible := true
	if prior_edge != null:
		resume_visible = prior_edge.visible
		prior_edge.hide()
	_camera = active
	_edge = null
	if active != null:
		var existing := active.get_node_or_null(Edges.EDGE_NODE_NAME) as MeshInstance3D
		if existing == null and prior_edge != null and prior_edge.get_parent() != active:
			prior_edge.reparent(active, false)
		var ink_cfg: Dictionary = STYLE.ink_settings()
		var stage_ink: Variant = active.get_meta(&"stage_ink_settings", {})
		if stage_ink is Dictionary:
			ink_cfg.merge(stage_ink as Dictionary, true)
		_edge = Edges.attach_edge_pass(active, ink_cfg)
		if _edge != null:
			_edge.visible = resume_visible

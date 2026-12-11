extends Node3D
class_name AcademyLevelBase
## Non-bypassable Base Class for ALL future levels in The Sleeping Academy (Godot 4.7.2).
##
## How to build a new level (zero boilerplate, impossible to bypass unified systems):
##   1. `extends AcademyLevelBase`
##   2. Override `define_level_manifest() -> Dictionary` declaring:
##        - level_id, title, capabilities (AcademyLevelPipeline.capabilities_*())
##        - objects[]        -> auto-spawned via AcademyFurnitureCatalog (unified PBR materials)
##        - interactables[]  -> auto-wired to DualModeInteractionHud (C+ / Detroit 3-state)
##        - dialogues[]      -> auto-audited against Epistemic Firewall, played via UnifiedDialoguePresenter
##        - triggers[]       -> declarative trigger registry (E / proximity / zone / rule)
##        - ai_routes[]      -> autonomous teammate/NPC patrol & telegraph routes + 3D debug gizmos
##   3. Override `_on_level_action(action_id: String, ctx: Dictionary)` for level-specific effects.
##   4. Press F2 at runtime to toggle the live Visual Design Blueprint Overlay + 3D AI Route Gizmos.
##
## Resident world rules (framework/rules/WorldRuleHost.gd): every level gets a WorldRuleHost
## ("WorldRules", or one authored in the scene). It wakes the rules whose tagged nodes the level
## contains (quantum pieces, branch cuts…) once `_on_level_ready()` and anything it deferred have
## run; level actions go to the awake rules first (ctx.handled_by_rules = true when one answered)
## and then to `_on_level_action`. F2 shows the awake rules and their drawings and freezes them.

const LevelPipeline := preload("res://framework/level/AcademyLevelPipeline.gd")
const LevelRuntime := preload("res://framework/level/AcademyLevelRuntime.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const Hotspot := preload("res://framework/interaction/AcademyHotspot.gd")
const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")
const UiStyle := preload("res://framework/ui/UiTheme.gd")
const R18n := preload("res://framework/ui/R18n.gd")
const RuleHost := preload("res://framework/rules/WorldRuleHost.gd")
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")

var level_manifest: Dictionary = {}
var audit_report: Dictionary = {}
var level_capabilities: Dictionary = {}
## Environment audit (AcademyEnvironmentAudit: F1–F8, P5) of the live scene.
var env_audit_report: Dictionary = {}
var spawned_objects: Dictionary = {}   # object_id -> Node3D
var unlocked_flags: Dictionary = {}    # flag_name -> bool

var ui_layer: CanvasLayer
var runtime: AcademyLevelRuntime
var interactable_nodes: Dictionary = {}  # interactable id -> AcademyInteractable
var dual_ui
var dialogue_presenter
## The resident world rules of this level (attached after _on_level_ready()).
var world_rules: WorldRuleHost

const BLUEPRINT_MODAL_ID := &"blueprint_inspector"

var _objects_root: Node3D
var _gizmo_root: Node3D
var _inspector_panel: PanelContainer
var _inspector_text: RichTextLabel
var _inspector_visible := false

## Subclasses MUST override this method to declare their entire level design.
func define_level_manifest() -> Dictionary:
	return {}

## Subclasses override this to respond when any declared interactable/trigger fires.
func _on_level_action(_action_id: String, _ctx: Dictionary) -> void:
	pass

## Subclasses override this to provide the active Camera3D and player world position.
func get_level_camera() -> Camera3D:
	return get_viewport().get_camera_3d()

func get_player_position() -> Vector3:
	var cam := get_level_camera()
	return cam.global_position if is_instance_valid(cam) else Vector3.ZERO

## The body the world rules follow (branch cuts, seams, quantum pieces you stand in); null = the
## first node of the group "player" inside the level.
func get_level_player() -> Node3D:
	return null

## Optional hook invoked BEFORE viewport/whitebox lighting bootstrap (e.g. set_meta("disable_whitebox_studio_lights", true)).
func _configure_level_options() -> void:
	pass

func _ready() -> void:
	level_manifest = define_level_manifest()
	_merge_structure_triggers()
	_merge_scene_routes()
	audit_report = LevelAudit.validate_manifest(level_manifest)
	if not audit_report.ok:
		push_error("AcademyLevelBase manifest audit FAILED for '%s': %s" % [
			str(level_manifest.get("level_id", name)), str(audit_report.errors)
		])
		assert(false, "AcademyLevelBase manifest audit FAILED")
	level_capabilities = level_manifest.get("capabilities", LevelPipeline.capabilities_expedition())
	_configure_level_options()

	# 1. Unified rendering viewport contract
	var world_env := content_root().find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env == null:
		world_env = find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)
	LevelPipeline.bootstrap_viewport(get_viewport(), world_env, level_capabilities, self)

	# 2. Unified UI stack (DualModeInteractionHud + UnifiedDialoguePresenter; teammates are
	#    TeammateInteractable groups in the same HUD, Q calls the nearest one)
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UnifiedLevelUiLayer"
	ui_layer.layer = 10
	add_child(ui_layer)
	runtime = LevelRuntime.install(self, ui_layer, level_capabilities, {"mode_pill_y": 18.0, "caption_bottom": -72.0})
	dual_ui = runtime.dual_ui
	dialogue_presenter = runtime.dialogue
	runtime.set_view_provider(_runtime_view)
	runtime.interactions.flags = unlocked_flags  # shared by reference: set a flag, hotspots unlock
	runtime.interactions.action_requested.connect(_route_level_action)
	runtime.interactions.dialogue_requested.connect(func(dialogue_id: String): play_dialogue(dialogue_id))

	# 3. Auto-spawn all declared objects via unified AcademyFurnitureCatalog
	_objects_root = Node3D.new()
	_objects_root.name = "ManifestObjects"
	add_child(_objects_root)
	_spawn_manifest_objects()
	_spawn_manifest_interactables()

	# 4. Build live 3D AI Route & Trigger Gizmos + F2 Visual Design Inspector
	_gizmo_root = Node3D.new()
	_gizmo_root.name = "ManifestDebugGizmos"
	_gizmo_root.visible = false
	add_child(_gizmo_root)
	_build_3d_route_gizmos()

	env_audit_report = {"ok": true, "errors": PackedStringArray(), "checked": PackedStringArray()}
	_build_blueprint_inspector()
	_install_world_rules()

	_on_level_ready()
	# After the level's own deferred setup (players spawned, directors tuned): wake the rules.
	_attach_world_rules.call_deferred()

# ── resident world rules ─────────────────────────────────────────────────────

func _install_world_rules() -> void:
	for n in content_root().find_children("*", "Node", true, false):
		if n is WorldRuleHost:
			world_rules = n
			break
	if world_rules == null:
		world_rules = RuleHost.new()
		world_rules.name = "WorldRules"
		add_child(world_rules)
	world_rules.set_physics_process(false)

func _attach_world_rules() -> void:
	if not is_instance_valid(world_rules) or not is_inside_tree():
		return
	world_rules.save_key = str(level_manifest.get("level_id", name))
	if not world_rules.player_provider.is_valid():
		world_rules.player_provider = get_level_player
	if not world_rules.eye_provider.is_valid():
		world_rules.eye_provider = _level_eye
	world_rules.attach(content_root(), self, ui_layer)
	if WhiteboxRender.is_test_level(self):
		WhiteboxRender.apply_to_scene(content_root())
		if content_root() != self:
			WhiteboxRender.apply_to_scene(self)
	if not world_rules.shapes_changed.is_connected(runtime.refresh_interactions):
		world_rules.shapes_changed.connect(runtime.refresh_interactions)
	world_rules.set_suspended("blueprint", _inspector_visible)
	world_rules.set_debug_visible(_inspector_visible)
	_on_world_rules_attached()

## Optional hook: the resident rules are awake (world_rules.system("S-02")…).
func _on_world_rules_attached() -> void:
	pass

func _level_eye() -> Transform3D:
	var cam := get_level_camera()
	return cam.global_transform if is_instance_valid(cam) else Transform3D.IDENTITY

## Level actions go to the awake world rules first, then to the level.
func _route_level_action(action_id: String, ctx: Dictionary) -> void:
	var c := ctx
	if is_instance_valid(world_rules) and world_rules.is_attached and world_rules.handle_action(action_id):
		c = ctx.duplicate()
		c["handled_by_rules"] = true
		runtime.refresh_interactions()
	_on_level_action(action_id, c)

## Triggers placed as LevelTrigger3D nodes in the level's structure scenes join the manifest
## (audit, F2 blueprint) unless the manifest already declares the same id.
func _merge_structure_triggers() -> void:
	var declared := {}
	var list: Array = level_manifest.get("triggers", [])
	for trg in list:
		declared[str(trg.get("id", ""))] = true
	for structure in find_children("*", "Node3D", true, false):
		if not (structure is LevelStructure3D):
			continue
		for entry: Dictionary in structure.trigger_manifest():
			if not declared.has(entry.id):
				list.append(entry)
				declared[entry.id] = true
	if not list.is_empty():
		level_manifest["triggers"] = list

## The authored scene this level runs: its LevelStructure3D parent when the level node sits
## inside a structure scene (gallery, testbed), else the level itself.
func content_root() -> Node:
	var p := get_parent()
	return p if p is LevelStructure3D else self

## AI routes authored as ActorRoute3D nodes (with ActorBeat3D children) anywhere in the level
## join the manifest (audit incl. the ≥3.0 s telegraph floor, F2 blueprint, 3D route gizmos)
## unless the manifest already declares a route for the same actor.
func _merge_scene_routes() -> void:
	var list: Array = level_manifest.get("ai_routes", [])
	var declared := {}
	for r in list:
		declared[str(r.get("actor_id", ""))] = true
	for n in content_root().find_children("*", "Node3D", true, false):
		if n.has_method("route_manifest"):
			var entry: Dictionary = n.route_manifest()
			if not declared.has(str(entry.get("actor_id", ""))):
				list.append(entry)
				declared[str(entry.actor_id)] = true
	if not list.is_empty():
		level_manifest["ai_routes"] = list

## Optional hook for subclasses after unified bootstrap completes.
func _on_level_ready() -> void:
	pass

func _spawn_manifest_objects() -> void:
	for obj in level_manifest.get("objects", []):
		var oid := str(obj.get("id", ""))
		var kind := str(obj.get("kind", "glb"))
		var cid := str(obj.get("catalog_id", ""))
		var pos: Vector3 = obj.get("pos", Vector3.ZERO)
		var yaw := float(obj.get("yaw", 0.0))
		var preset := str(obj.get("material_preset", ""))
		var node: Node3D = null
		if kind == "glb":
			var sc := float(obj.get("scale", 1.0))
			node = FurnitureCatalog.spawn_glb(_objects_root, cid, pos, yaw, sc, preset)
		elif kind == "recipe":
			var params: Dictionary = obj.get("params", {})
			node = FurnitureCatalog.spawn_recipe(_objects_root, cid, pos, yaw, params, preset)
		if node != null:
			node.name = oid
			spawned_objects[oid] = node
			var spec := FurnitureCatalog.resolve_interaction(cid, obj.get("interaction", {}))
			if not spec.is_empty():
				spec["id"] = str(spec.get("id", oid))
				interactable_nodes[spec.id] = Interactable.attach_to(node, spec)

## Manifest `interactables[]` become AcademyInteractable scene nodes. The UI never reads the
## manifest: it only sees the descriptors those nodes publish through the runtime director.
## Optional `attach_to: <object id>` parents the interactable to a spawned object.
func _spawn_manifest_interactables() -> void:
	for grp in level_manifest.get("interactables", []):
		var gid := str(grp.get("id", ""))
		var it := Interactable.new()
		it.name = gid
		it.interactable_id = gid
		it.title_zh = str(grp.get("title", ""))
		it.title_en = str(grp.get("title_en", grp.get("title", "")))
		it.anchor_offset = Vector3.ZERO
		it.unlock_flag = str(grp.get("unlock_when", ""))
		for key in ["dist_selected", "dist_activatable", "dist_potential"]:
			if grp.has(key):
				it.set(key, float(grp[key]))
		var host: Node3D = spawned_objects.get(str(grp.get("attach_to", "")), _objects_root)
		host.add_child(it)
		it.global_position = grp.get("anchor_world", Vector3.ZERO)
		for h in grp.get("hotspots", []):
			var hs := Hotspot.new()
			hs.name = str(h.get("id", "hotspot"))
			hs.hotspot_id = str(h.get("id", ""))
			hs.part_zh = str(h.get("part_name", ""))
			hs.part_en = str(h.get("part_name_en", h.get("part_name", "")))
			hs.verb_zh = str(h.get("verb", ""))
			hs.verb_en = str(h.get("verb_en", h.get("verb", "")))
			hs.action_id = str(h.get("action_id", ""))
			hs.dialogue_id = str(h.get("dialogue_id", ""))
			hs.unlock_flag = str(h.get("unlock_when", ""))
			it.add_child(hs)
			hs.global_position = h.get("world_pos", it.global_position)
		interactable_nodes[gid] = it

func play_dialogue(dialogue_id: String) -> bool:
	for dlg in level_manifest.get("dialogues", []):
		if str(dlg.get("id", "")) == dialogue_id:
			var speaker := str(dlg.get("speaker", ""))
			var text := R18n.pick(str(dlg.get("text_zh", "")), str(dlg.get("text_en", "")))
			var vprof := str(dlg.get("voice_profile", "resident"))
			if is_instance_valid(dialogue_presenter):
				if speaker.is_empty():
					dialogue_presenter.thought(dialogue_id, text)
				else:
					dialogue_presenter.say(dialogue_id, speaker, text, vprof)
				return true
	return false

func _modal_guard() -> Node:
	return get_tree().root.get_node_or_null("WindowFocusMouseGuard") if is_inside_tree() else null

func _has_active_modal() -> bool:
	var guard := _modal_guard()
	return guard != null and bool(guard.call("has_modal"))

func _exit_tree() -> void:
	var guard := _modal_guard()
	if guard != null:
		guard.call("pop_modal", BLUEPRINT_MODAL_ID)

func _runtime_view() -> Dictionary:
	var cam := get_level_camera()
	var vp_rect := get_viewport().get_visible_rect()
	return {
		"camera": cam,
		"rect": vp_rect,
		"vp_size": vp_rect.size,
		"player_pos": get_player_position(),
		"can_show": not _has_active_modal(),
	}

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_F2:
			set_blueprint_inspector_visible(not _inspector_visible)
			get_viewport().set_input_as_handled()
			return
	if _has_active_modal():
		return
	if is_instance_valid(runtime) and runtime.handle_input(event):
		get_viewport().set_input_as_handled()

func set_blueprint_inspector_visible(visible_flag: bool) -> void:
	_inspector_visible = visible_flag
	var guard := _modal_guard()
	if guard != null:
		if _inspector_visible:
			guard.call("push_modal", BLUEPRINT_MODAL_ID, Callable(self, "set_blueprint_inspector_visible").bind(false))
		else:
			guard.call("pop_modal", BLUEPRINT_MODAL_ID)
	if is_instance_valid(_gizmo_root):
		_gizmo_root.visible = _inspector_visible
	# The blueprint is a menu: the resident rules freeze while it is open, their drawings show.
	if is_instance_valid(world_rules):
		world_rules.set_suspended("blueprint", visible_flag)
		world_rules.set_debug_visible(visible_flag)
	if is_instance_valid(_inspector_panel):
		if visible_flag and is_instance_valid(_inspector_text):
			_inspector_text.text = _format_inspector_bbcode()
		_inspector_panel.visible = _inspector_visible

func _build_3d_route_gizmos() -> void:
	# Render 3D AI route segments + waypoint spheres + 3D floating action tags
	var route_mat := StandardMaterial3D.new()
	route_mat.albedo_color = Color("5ec8e8")
	route_mat.emission_enabled = true
	route_mat.emission = Color("5ec8e8")
	route_mat.emission_energy_multiplier = 1.4

	var warn_mat := StandardMaterial3D.new()
	warn_mat.albedo_color = Color("f08a4b")
	warn_mat.emission_enabled = true
	warn_mat.emission = Color("f08a4b")
	warn_mat.emission_energy_multiplier = 1.8

	for route in level_manifest.get("ai_routes", []):
		var wps: Array = route.get("waypoints", [])
		var im := ImmediateMesh.new()
		if wps.size() >= 2:
			im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, route_mat)
			for wp in wps:
				var p: Vector3 = wp.get("pos", Vector3.ZERO) + Vector3.UP * 0.25
				im.surface_add_vertex(p)
			im.surface_end()
			var line_mi := MeshInstance3D.new()
			line_mi.mesh = im
			_gizmo_root.add_child(line_mi)
		for wi in wps.size():
			var wp: Dictionary = wps[wi]
			var p: Vector3 = wp.get("pos", Vector3.ZERO) + Vector3.UP * 0.25
			var sph := MeshInstance3D.new()
			var sm := SphereMesh.new(); sm.radius = 0.14; sm.height = 0.28
			sph.mesh = sm
			sph.material_override = warn_mat if bool(wp.get("is_rule_mistake", false)) else route_mat
			sph.position = p
			_gizmo_root.add_child(sph)
			var tag := Label3D.new()
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.pixel_size = 0.0028
			tag.position = p + Vector3.UP * 0.35
			tag.modulate = Color("ffd38a") if bool(wp.get("is_rule_mistake", false)) else Color("a8e6ff")
			tag.text = "#%d %s · %s" % [wi + 1, str(route.get("actor_name", "")), str(wp.get("action", ""))]
			_gizmo_root.add_child(tag)

func _build_blueprint_inspector() -> void:
	var font := UiStyle.make_font()
	_inspector_panel = PanelContainer.new()
	_inspector_panel.name = "LevelBlueprintInspector"
	_inspector_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_inspector_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_inspector_panel.offset_left = 18.0
	_inspector_panel.offset_top = 18.0
	_inspector_panel.offset_bottom = -18.0
	_inspector_panel.offset_right = 510.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.062, 0.088, 0.92)
	sb.border_color = Color("cfa04c")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 16; sb.content_margin_right = 16
	sb.content_margin_top = 14; sb.content_margin_bottom = 14
	_inspector_panel.add_theme_stylebox_override("panel", sb)
	ui_layer.add_child(_inspector_panel)

	_inspector_text = RichTextLabel.new()
	_inspector_text.bbcode_enabled = true
	_inspector_text.fit_content = false
	_inspector_text.add_theme_font_override("normal_font", font)
	_inspector_text.add_theme_font_size_override("normal_font_size", 13)
	_inspector_text.add_theme_color_override("default_color", Color("e9e5dc"))
	_inspector_panel.add_child(_inspector_text)
	_inspector_text.text = _format_inspector_bbcode()
	_inspector_panel.visible = false

func _format_inspector_bbcode() -> String:
	var b: PackedStringArray = []
	b.append("[color=#f0d394][b]关卡设计蓝图检视器 [F2][/b][/color]  ·  %s (`%s`)" % [str(level_manifest.get("title", "")), str(level_manifest.get("level_id", ""))])
	b.append("[color=#7ce0a3]✓ 认知防火墙 & 家具库 & AI 前摇校验：PASS[/color]" if bool(audit_report.get("ok", false)) else "[color=#ff6b6b]✗ 校验失败：%s[/color]" % str(audit_report.get("errors", [])))
	if not (env_audit_report.get("checked", PackedStringArray()) as PackedStringArray).is_empty():
		b.append("[color=#7ce0a3]✓ 环境场公平性 %s：PASS[/color]" % ", ".join(env_audit_report.checked) if bool(env_audit_report.ok) else "[color=#ff6b6b]✗ 环境场公平性：%s[/color]" % str(env_audit_report.errors))
	b.append("能力开关：跳=%s  灯=%s  跺=%s  轮盘=%s" % [
		str(level_capabilities.get("allow_jump", false)),
		str(level_capabilities.get("allow_lamp", false)),
		str(level_capabilities.get("allow_stomp", false)),
		str(level_capabilities.get("allow_teammate_call", true)),
	])
	b.append("\n[color=#f0d394][b]1. 场景物体 (%d)[/b][/color]" % level_manifest.get("objects", []).size())
	for obj in level_manifest.get("objects", []):
		var p: Vector3 = obj.get("pos", Vector3.ZERO)
		b.append("  • %s  [%s:%s]  @(%.1f, %.1f, %.1f)" % [str(obj.id), str(obj.kind), str(obj.catalog_id), p.x, p.y, p.z])
	b.append("\n[color=#f0d394][b]2. 可交互点 (%d 组)[/b][/color]" % interactable_nodes.size())
	for grp in level_manifest.get("interactables", []):
		for h in grp.get("hotspots", []):
			b.append("  • %s / %s → [E] %s  (条件:%s)" % [str(grp.title), str(h.part_name), str(h.verb), str(h.get("unlock_when", "默认"))])
	for obj in level_manifest.get("objects", []):
		var spec := FurnitureCatalog.resolve_interaction(str(obj.get("catalog_id", "")), obj.get("interaction", {}))
		if not spec.is_empty():
			b.append("  • %s（物品 %s）→ [E] %s  (动作:%s)" % [str(spec.get("title_zh", obj.id)), str(obj.id), str(spec.get("verb_zh", "")), str(spec.get("action_id", ""))])
	b.append("\n[color=#f0d394][b]3. 触发方式 (%d)[/b][/color]" % level_manifest.get("triggers", []).size())
	for trg in level_manifest.get("triggers", []):
		b.append("  • [%s] %s → %s" % [str(trg.how), str(trg.source_id), str(trg.get("effect", trg.get("dialogue_id", "-")))])
	b.append("\n[color=#f0d394][b]4. 台词清单 (%d)[/b][/color]" % level_manifest.get("dialogues", []).size())
	for dlg in level_manifest.get("dialogues", []):
		b.append("  • %s：%s" % [str(dlg.get("speaker", "独白")), str(dlg.get("text_zh", ""))])
	b.append("\n[color=#9bc4e6][b]5. AI 动作路线 (%d 条)[/b][/color]" % level_manifest.get("ai_routes", []).size())
	for route in level_manifest.get("ai_routes", []):
		b.append("  [b]%s[/b] (%s):" % [str(route.actor_name), str(route.get("role", "partner"))])
		var wps: Array = route.get("waypoints", [])
		for wi in wps.size():
			var wp: Dictionary = wps[wi]
			var p: Vector3 = wp.get("pos", Vector3.ZERO)
			var warn := " [color=#f08a4b][误踩前摇 %.1fs][/color]" % float(wp.get("foreshadow_sec", 0.0)) if bool(wp.get("is_rule_mistake", false)) else ""
			b.append("    %d) (%.1f,%.1f) %s [%s]%s" % [wi + 1, p.x, p.z, str(wp.action), str(wp.get("rule_tag", "-")), warn])
	b.append_array(_format_world_rules())
	return "\n".join(b)

func _format_world_rules() -> PackedStringArray:
	var b := PackedStringArray()
	if not is_instance_valid(world_rules) or not world_rules.is_attached:
		return b
	var sm := world_rules.summary()
	b.append("\n[color=#c58cff][b]6. 常驻规则 (%d 条生效)[/b][/color]" % (sm.awake as Array).size())
	for r in sm.awake:
		b.append("  • %s %s · %s" % [str(r.rule_id), str(r.title_zh), str(r.line)])
	if not (sm.dormant as PackedStringArray).is_empty():
		b.append("  [color=#8a8f98]休眠（本关没有其标签节点）：%s[/color]" % ", ".join(sm.dormant))
	var issues := world_rules.audit()
	if issues.is_empty():
		b.append("  [color=#7ce0a3]✓ 规则自检：不困死、割线有相位表、表达式可读[/color]")
	for it in issues:
		b.append("  [color=#ff6b6b]✗ %s[/color]" % it)
	var keys: Array = (sm.facts as Dictionary).keys()
	keys.sort()
	var shown := PackedStringArray()
	for k in keys:
		shown.append("%s=%s" % [k, str(sm.facts[k])])
	if not shown.is_empty():
		b.append("  事实：" + "  ".join(shown))
	return b

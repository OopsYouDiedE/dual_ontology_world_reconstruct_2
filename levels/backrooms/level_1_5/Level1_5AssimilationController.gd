extends Node
class_name Level1_5AssimilationController
## Backrooms Level 1.5 ("Inverted" / 反转地) — 3-Stage Signal Interference,
## Inverse-Attenuation Whisper, and Progressive Mental Assimilation ("She / Mother") Controller.
##
## Drives:
##   1. Fullscreen post-process shader (`NegativeFilmPostFX/NegativeFilmRect`) uniforms:
##      `interference_intensity` (0.15 -> 0.85), `assimilation_level` (0.0 -> 1.0), `glitch_burst`.
##   2. Dynamic in-scene CRT / radio relay screens and False Window panes.
##   3. Lightweight CanvasLayer cognitive overlay (`AssimilationHUD`):
##      - Stage 1 (Odd/Even Comm Glitch): `Log 1 / 3 / 5 / 7` parity dropouts & brief garbled text flicker.
##      - Stage 2 (Inverse-Attenuation Whisper): Wikidot paradox — whispers surface at distance
##        ("……别走……留下来……") and abruptly drop to zero silence when approaching the source.
##      - Stage 3 (Mental Assimilation Drift — "She / Mother"): Approaching `room_core_door_sanctum.tscn`,
##        rational survival warnings smoothly shift into calm, eerie assimilation phrasing.

@export var post_fx_rect_path: NodePath = NodePath("../NegativeFilmPostFX/NegativeFilmRect")
@export var entry_z: float = 5.0
@export var sanctum_z: float = -56.5
@export var core_door_world_pos: Vector3 = Vector3(0.0, 1.7, -57.2)
@export var enable_hud_overlay: bool = true

## False window world positions across Entry, Radio Logs, and Core Door Sanctum
const FALSE_WINDOW_POSITIONS: Array[Vector3] = [
	Vector3(3.95, 1.85, -2.02),
	Vector3(-5.78, 1.85, -38.0),
	Vector3(5.78, 1.85, -38.0),
	Vector3(-6.74, 2.15, -53.8),
	Vector3(6.74, 2.15, -53.8),
]

## Whisper emitters for the Wikidot inverse-attenuation paradox
## (audible from afar; drops abruptly to silence when walking close to the source)
const WHISPER_SOURCE_POSITIONS: Array[Vector3] = [
	Vector3(3.95, 1.85, -2.02),   # Entry false window
	Vector3(0.0, 3.1, -13.0),     # Upside-down living room ceiling
	Vector3(0.0, 1.35, -38.0),    # Radio logs relay console
	Vector3(0.0, 1.8, -56.8),     # Core door seam
]

const STAGE1_COMM_LINES: Array[String] = [
	"CH-1.5 // u/Chaosraider98 · LOG 1 [完整] · LOG 2 [缺失]",
	"CH-1.5 // 奇偶校验异常 · LOG 3 [已接收] · LOG 4 [信号丢失]",
	"CH-1.5 // 载波偏移 1.5MHz · LOG 5 [语序失真] · LOG 6 [无记录]",
	"CH-1.5 // 负片中继同步中 · 仅奇数日志可解码 (1/3/5/7)",
]

const STAGE2_WHISPER_LINES: Array[String] = [
	"“……别走……留下来……”",
	"“……你听见了吗……这里很安静……”",
	"“……别再找出口了……回头看看那扇窗……”",
	"“……她一直在走廊尽头等你……”",
]

const GLITCH_GLYPHS := "█▓▒░#@%!?/\\01"

var interference_intensity: float = 0.18
var assimilation_level: float = 0.0
var whisper_intensity: float = 0.0
var whisper_silenced_close: bool = false
var current_stage: int = 1
var glitch_burst: float = 0.0

var _post_fx_mat: ShaderMaterial
var _signal_materials: Array[ShaderMaterial] = []
var _hud_layer: CanvasLayer
var _comm_label: Label
var _whisper_label: Label
var _cognition_label: Label
var _telemetry_label: Label

var _elapsed: float = 0.0
var _glitch_timer: float = 2.2
var _comm_index: int = 0
var _whisper_index: int = 0
var _forced_observer_active: bool = false
var _forced_observer_pos: Vector3 = Vector3(0.0, 1.6, 4.2)


func _ready() -> void:
	_bind_post_fx_material()
	_collect_signal_surfaces()
	if enable_hud_overlay:
		_build_cognitive_hud()
	update_for_observer_position(_resolve_observer_position(), 0.0)


func _process(delta: float) -> void:
	_elapsed += delta
	var obs_pos := _forced_observer_pos if _forced_observer_active else _resolve_observer_position()
	update_for_observer_position(obs_pos, delta)


## External hook for preview cameras (e.g. Level1_5InvertedLevel.set_camera_view)
func set_observer_override(world_pos: Vector3) -> void:
	_forced_observer_active = true
	_forced_observer_pos = world_pos
	update_for_observer_position(world_pos, 0.0)


func clear_observer_override() -> void:
	_forced_observer_active = false
	update_for_observer_position(_resolve_observer_position(), 0.0)


func set_hud_visible(visible_flag: bool) -> void:
	if is_instance_valid(_hud_layer):
		_hud_layer.visible = visible_flag


func trigger_interference_spike(strength: float = 0.65) -> void:
	glitch_burst = clampf(maxf(glitch_burst, strength), 0.0, 1.0)
	_apply_shader_uniforms()


func get_signal_state() -> Dictionary:
	return {
		"stage": current_stage,
		"interference_intensity": interference_intensity,
		"assimilation_level": assimilation_level,
		"whisper_intensity": whisper_intensity,
		"whisper_silenced_close": whisper_silenced_close,
		"glitch_burst": glitch_burst,
	}


func update_for_observer_position(obs_pos: Vector3, delta: float) -> void:
	# 1. Depth progression along -Z from Inverted Entry (z ~ +5) to Core Door Sanctum (z ~ -56.5)
	var depth_t := clampf((entry_z - obs_pos.z) / maxf(entry_z - sanctum_z, 1.0), 0.0, 1.0)

	# 2. Proximity to False Windows and Core Door
	var min_window_dist := 999.0
	for wp in FALSE_WINDOW_POSITIONS:
		min_window_dist = minf(min_window_dist, obs_pos.distance_to(wp))
	var window_boost := clampf(1.0 - (min_window_dist / 6.5), 0.0, 1.0) * 0.22

	var core_dist := obs_pos.distance_to(core_door_world_pos)
	var core_boost := clampf(1.0 - (core_dist / 13.0), 0.0, 1.0) * 0.28

	# Real-time interference (0.15 -> 0.85) & assimilation (0.0 -> 1.0)
	interference_intensity = clampf(lerpf(0.15, 0.72, depth_t) + window_boost + core_boost * 0.55, 0.15, 0.85)
	assimilation_level = clampf(pow(depth_t, 1.25) * 0.82 + core_boost + window_boost * 0.25, 0.0, 1.0)

	# 3. Stage determination
	if assimilation_level >= 0.62 or core_dist < 11.5:
		current_stage = 3
	elif depth_t >= 0.28 or min_window_dist < 7.0:
		current_stage = 2
	else:
		current_stage = 1

	# 4. Stage 2 — Wikidot Inverse-Attenuation Whisper Paradox:
	# Audible at medium-far distance (6.0m .. 22.0m), abruptly drops to ZERO when approaching <= 3.4m
	var nearest_whisper := 999.0
	for sp in WHISPER_SOURCE_POSITIONS:
		nearest_whisper = minf(nearest_whisper, obs_pos.distance_to(sp))

	if nearest_whisper <= 3.4:
		whisper_intensity = 0.0
		whisper_silenced_close = true
	elif nearest_whisper < 6.0:
		# Sharp inverse drop-off as player walks closer
		whisper_intensity = clampf((nearest_whisper - 3.4) / 2.6, 0.0, 1.0) * 0.45
		whisper_silenced_close = nearest_whisper < 4.5
	elif nearest_whisper <= 22.0:
		# Peak eerie whisper zone at distance
		var far_fade := 1.0 - clampf((nearest_whisper - 14.0) / 8.0, 0.0, 1.0)
		whisper_intensity = clampf(0.45 + 0.50 * far_fade, 0.0, 0.95)
		whisper_silenced_close = false
	else:
		whisper_intensity = 0.0
		whisper_silenced_close = false

	# 5. Stage 1 — Periodic odd/even comm dropout flicker
	if delta > 0.0:
		glitch_burst = maxf(0.0, glitch_burst - delta * 2.4)
		_glitch_timer -= delta
		if _glitch_timer <= 0.0:
			_comm_index = (_comm_index + 1) % STAGE1_COMM_LINES.size()
			_whisper_index = (_whisper_index + 1) % STAGE2_WHISPER_LINES.size()
			glitch_burst = clampf(0.28 + interference_intensity * 0.48, 0.25, 0.78)
			_glitch_timer = lerpf(3.4, 1.6, interference_intensity)

	_apply_shader_uniforms()
	_update_cognitive_hud()


func _apply_shader_uniforms() -> void:
	if is_instance_valid(_post_fx_mat):
		_post_fx_mat.set_shader_parameter("interference_intensity", interference_intensity)
		_post_fx_mat.set_shader_parameter("assimilation_level", assimilation_level)
		_post_fx_mat.set_shader_parameter("glitch_burst", glitch_burst)

	var surface_static := clampf(0.32 + interference_intensity * 0.65 + glitch_burst * 0.25, 0.25, 1.0)
	for mat in _signal_materials:
		if is_instance_valid(mat):
			mat.set_shader_parameter("static_intensity", surface_static)


func _update_cognitive_hud() -> void:
	if not is_instance_valid(_hud_layer):
		return

	# Top-left: Stage 1 Odd/Even comm line (with transient character corruption during glitch_burst)
	if is_instance_valid(_comm_label):
		var base_comm := STAGE1_COMM_LINES[_comm_index]
		if glitch_burst > 0.18:
			_comm_label.text = _corrupt_string(base_comm, glitch_burst * 0.35)
		else:
			_comm_label.text = base_comm

	# Top-right: Minimal telemetry readout
	if is_instance_valid(_telemetry_label):
		_telemetry_label.text = "RF %.0f%% · 同化 %.0f%% · STAGE %d" % [
			interference_intensity * 100.0,
			assimilation_level * 100.0,
			current_stage,
		]

	# Lower-center: Stage 2 Inverse-Attenuation Whisper
	if is_instance_valid(_whisper_label):
		if whisper_silenced_close:
			_whisper_label.text = "…… [走近声源 · 低语骤然静音]"
			_whisper_label.modulate = Color(0.76, 0.80, 0.86, 0.42)
		elif whisper_intensity > 0.12:
			_whisper_label.text = STAGE2_WHISPER_LINES[_whisper_index]
			var alpha := clampf(whisper_intensity * 0.82, 0.15, 0.85)
			_whisper_label.modulate = Color(0.92, 0.95, 1.0, alpha)
		else:
			_whisper_label.text = ""

	# Bottom-edge: Stage 3 Mental Assimilation Drift ("She / Mother")
	if is_instance_valid(_cognition_label):
		if assimilation_level < 0.35:
			_cognition_label.text = "远离伪窗，寻找出口 · 谨防黑灯暗影与偶数日志缺失"
			_cognition_label.modulate = Color(0.84, 0.88, 0.94, 0.72)
		elif assimilation_level < 0.68:
			_cognition_label.text = "伪窗外没有路……但走廊尽头的门后似乎很安静……别靠近，或者进去看看？"
			_cognition_label.modulate = Color(0.90, 0.93, 0.98, 0.80)
		else:
			_cognition_label.text = "门后很温暖……进来吧……告诉其他人也进来"
			_cognition_label.modulate = Color(0.98, 0.99, 1.0, 0.90)


func _corrupt_string(src: String, ratio: float) -> String:
	var n := src.length()
	if n <= 4:
		return src
	var out := ""
	var seed_step := int(floor(_elapsed * 24.0))
	for i in n:
		var ch := src.substr(i, 1)
		if ch == " " or ch == "/" or ch == "·":
			out += ch
			continue
		var h := float((i * 37 + seed_step * 73) % 97) / 97.0
		if h < ratio:
			var g_idx := (i + seed_step * 5) % GLITCH_GLYPHS.length()
			out += GLITCH_GLYPHS.substr(g_idx, 1)
		else:
			out += ch
	return out


func _bind_post_fx_material() -> void:
	var rect := get_node_or_null(post_fx_rect_path) as ColorRect
	if rect == null:
		var root_node := get_parent()
		if root_node != null:
			rect = root_node.find_child("NegativeFilmRect", true, false) as ColorRect
	if rect != null and rect.material is ShaderMaterial:
		_post_fx_mat = rect.material as ShaderMaterial


func _collect_signal_surfaces() -> void:
	_signal_materials.clear()
	var root_node := get_parent()
	if root_node == null:
		return
	_scan_signal_materials(root_node)


func _scan_signal_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override is ShaderMaterial:
			var sm := mi.material_override as ShaderMaterial
			if sm.shader != null and sm.shader.resource_path.ends_with("level1_5_crt_static.gdshader"):
				_signal_materials.append(sm)
		elif mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var surf_mat := mi.get_active_material(s)
				if surf_mat is ShaderMaterial:
					var sm2 := surf_mat as ShaderMaterial
					if sm2.shader != null and sm2.shader.resource_path.ends_with("level1_5_crt_static.gdshader"):
						_signal_materials.append(sm2)
	for child in node.get_children():
		_scan_signal_materials(child)


func _resolve_observer_position() -> Vector3:
	var parent_node := get_parent()
	if parent_node != null:
		if parent_node.has_method("get_level_camera"):
			var cam = parent_node.call("get_level_camera")
			if cam is Camera3D and is_instance_valid(cam):
				return (cam as Camera3D).global_position
		if parent_node.has_method("get_player_position"):
			var p = parent_node.call("get_player_position")
			if p is Vector3:
				return p as Vector3
	var vp := get_viewport()
	if vp != null:
		var active_cam := vp.get_camera_3d()
		if active_cam != null:
			return active_cam.global_position
	return Vector3(0.0, 1.6, 4.2)


func _build_cognitive_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "AssimilationHUD"
	_hud_layer.layer = 2
	add_child(_hud_layer)

	var root_ctrl := Control.new()
	root_ctrl.name = "CognitiveOverlayRoot"
	root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root_ctrl)

	# Top-left Stage 1 Comm Glitch status
	_comm_label = Label.new()
	_comm_label.name = "CommGlitchLabel"
	_comm_label.position = Vector2(22, 18)
	_comm_label.size = Vector2(680, 28)
	_comm_label.add_theme_font_size_override("font_size", 14)
	_comm_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96, 0.78))
	_comm_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.03, 0.85))
	_comm_label.add_theme_constant_override("shadow_offset_x", 1)
	_comm_label.add_theme_constant_override("shadow_offset_y", 1)
	_comm_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_comm_label)

	# Top-right signal & assimilation telemetry
	_telemetry_label = Label.new()
	_telemetry_label.name = "SignalTelemetryLabel"
	_telemetry_label.anchor_left = 1.0
	_telemetry_label.anchor_right = 1.0
	_telemetry_label.offset_left = -310.0
	_telemetry_label.offset_top = 18.0
	_telemetry_label.offset_right = -22.0
	_telemetry_label.offset_bottom = 44.0
	_telemetry_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_telemetry_label.add_theme_font_size_override("font_size", 13)
	_telemetry_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92, 0.72))
	_telemetry_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.03, 0.85))
	_telemetry_label.add_theme_constant_override("shadow_offset_x", 1)
	_telemetry_label.add_theme_constant_override("shadow_offset_y", 1)
	_telemetry_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_telemetry_label)

	# Lower-center Stage 2 Inverse-Attenuation Whisper
	_whisper_label = Label.new()
	_whisper_label.name = "InverseWhisperLabel"
	_whisper_label.anchor_left = 0.15
	_whisper_label.anchor_right = 0.85
	_whisper_label.anchor_top = 1.0
	_whisper_label.anchor_bottom = 1.0
	_whisper_label.offset_top = -82.0
	_whisper_label.offset_bottom = -52.0
	_whisper_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_whisper_label.add_theme_font_size_override("font_size", 16)
	_whisper_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.03, 0.9))
	_whisper_label.add_theme_constant_override("shadow_offset_x", 1)
	_whisper_label.add_theme_constant_override("shadow_offset_y", 1)
	_whisper_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_whisper_label)

	# Bottom-edge Stage 3 Mental Assimilation Drift prompt
	_cognition_label = Label.new()
	_cognition_label.name = "AssimilationDriftLabel"
	_cognition_label.anchor_left = 0.12
	_cognition_label.anchor_right = 0.88
	_cognition_label.anchor_top = 1.0
	_cognition_label.anchor_bottom = 1.0
	_cognition_label.offset_top = -44.0
	_cognition_label.offset_bottom = -16.0
	_cognition_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cognition_label.add_theme_font_size_override("font_size", 15)
	_cognition_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.03, 0.92))
	_cognition_label.add_theme_constant_override("shadow_offset_x", 1)
	_cognition_label.add_theme_constant_override("shadow_offset_y", 1)
	_cognition_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_cognition_label)

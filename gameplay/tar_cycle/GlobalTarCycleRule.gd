class_name GlobalTarCycleRule
extends WorldRuleSystem

## 全局默认覆盖的「20分钟循环 + 末段5分钟熄灯与黑焦油上涨」常驻规则
## 既可由 WorldRuleHost 按 TAGS 唤醒，也可直接作为子节点挂入测试关运行

const RULE_ID := "T-04"
const TITLE_ZH := "黑焦油沉降与庇护循环"
const TITLE_EN := "Black Tar Subsidence & Shelter Cycle"
const TAGS := ["tar_exclusion", "tar_lights", "tar_surface"]
const INITIAL_ELAPSED_META := &"initial_tar_elapsed_sec"
const INITIAL_ELAPSED_METHOD := &"get_initial_tar_elapsed_sec"
const TAR_VFX_DIRECTOR_SCRIPT := preload("res://gameplay/tar_cycle/TarVfxDirector.gd")

signal phase_changed(phase_name: StringName, progress: float)
signal tar_mode_selected(mode: TarCycleConfig.TarMode)
signal player_submerged(safe_anchor: Transform3D, dropped_items: Array[StringName])

@export var config: TarCycleConfig = TarCycleConfig.new()
@export var tar_enabled: bool = true
@export var debug_hotkeys_enabled: bool = false
@export var standalone_process: bool = false

@export_group("Whitebox Shared Materials")
@export var whitebox_surface_material: ShaderMaterial
@export var tar_liquid_material: ShaderMaterial
@export var silver_halide_material: ShaderMaterial

@export_group("Bindings")
@export var player_node: Node3D
@export var tar_plane_node: Node3D
@export var droplet_particles: GPUParticles3D

var elapsed_sec: float = 0.0
var time_scale: float = 1.0
var active_mode: TarCycleConfig.TarMode = TarCycleConfig.TarMode.MODE_A_CONTINUOUS
var current_tar_height: float = -0.08
var active_reflection: SilverHalideReflection3D
var vfx_director: Node3D = null

var _exclusions: Array[TarExclusionVolume] = []
var _sorted_lights: Array[Light3D] = []
var _light_base_energies: Dictionary = {}
var _safe_anchor_ring: Array[Transform3D] = []
var _anchor_sample_timer: float = 0.0
var _last_phase: StringName = &"NORMAL"
var _submerged_triggered: bool = false

func phase_priority() -> int:
	return PHASE_WORLD

func _ensure_config() -> void:
	if config == null:
		config = TarCycleConfig.new()

func _ready() -> void:
	_ensure_config()
	_roll_mode()
	if standalone_process:
		_apply_initial_clock_offset()
		call_deferred("_finish_standalone_setup")

func _finish_standalone_setup() -> void:
	discover_scene_nodes()
	apply_state_for_current_time()

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	_ensure_config()
	discover_scene_nodes()
	_apply_initial_clock_offset()
	_attach_vfx_director()
	apply_state_for_current_time()


func _attach_vfx_director() -> void:
	var target_level: Node = null
	if host != null and is_instance_valid(host):
		if host.level != null and is_instance_valid(host.level):
			target_level = host.level
		elif host.scope != null and is_instance_valid(host.scope):
			target_level = host.scope
	if target_level == null and get_parent() != null and is_instance_valid(get_parent()):
		target_level = get_parent()
	if target_level == null and is_inside_tree():
		target_level = get_tree().current_scene
	if target_level == null:
		return

	var mount_parent: Node = host.scope if (host != null and is_instance_valid(host) and host.scope != null and is_instance_valid(host.scope)) else target_level
	if mount_parent == null or not is_instance_valid(mount_parent):
		return

	var existing := mount_parent.get_node_or_null("TarVfxDirector") as Node3D
	if existing != null and is_instance_valid(existing):
		vfx_director = existing
	else:
		vfx_director = TAR_VFX_DIRECTOR_SCRIPT.new() as Node3D
		vfx_director.name = "TarVfxDirector"
		mount_parent.add_child(vfx_director)
	vfx_director.call("setup", self, target_level)

func _roll_mode() -> void:
	_ensure_config()
	active_mode = TarCycleConfig.TarMode.MODE_B_FALSE_CALM if randf() < config.mode_b_probability else TarCycleConfig.TarMode.MODE_A_CONTINUOUS
	tar_mode_selected.emit(active_mode)

func set_elapsed_seconds(sec: float) -> void:
	_ensure_config()
	elapsed_sec = clampf(sec, 0.0, config.total_cycle_sec)
	apply_state_for_current_time()

func _apply_initial_clock_offset() -> void:
	var candidates: Array[Node] = []
	if host != null and is_instance_valid(host):
		if host.level != null and is_instance_valid(host.level):
			candidates.append(host.level)
		if host.scope != null and is_instance_valid(host.scope) and not candidates.has(host.scope):
			candidates.append(host.scope)
	var parent_node := get_parent()
	if parent_node != null and is_instance_valid(parent_node) and not candidates.has(parent_node):
		candidates.append(parent_node)
	if is_inside_tree() and get_tree().current_scene != null and not candidates.has(get_tree().current_scene):
		candidates.append(get_tree().current_scene)

	for root_node in candidates:
		if root_node.has_method(INITIAL_ELAPSED_METHOD):
			set_elapsed_seconds(float(root_node.call(INITIAL_ELAPSED_METHOD)))
			return
		if root_node.has_meta(INITIAL_ELAPSED_META):
			set_elapsed_seconds(float(root_node.get_meta(INITIAL_ELAPSED_META, 0.0)))
			return

func _in_active_scope(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if host != null and is_instance_valid(host) and host.scope != null and is_instance_valid(host.scope):
		return node == host.scope or host.scope.is_ancestor_of(node)
	return true

func _collect_exclusions_recursive(root_node: Node) -> void:
	if root_node == null or not is_instance_valid(root_node):
		return
	if root_node is TarExclusionVolume and not _exclusions.has(root_node):
		_exclusions.append(root_node)
	for child in root_node.get_children():
		_collect_exclusions_recursive(child)

func discover_scene_nodes() -> void:
	_exclusions.clear()
	_sorted_lights.clear()
	_light_base_energies.clear()

	for node in subjects:
		if is_instance_valid(node) and node is TarExclusionVolume and not _exclusions.has(node):
			_exclusions.append(node)

	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("tar_exclusion"):
			if node is TarExclusionVolume and _in_active_scope(node) and not _exclusions.has(node):
				_exclusions.append(node)

	var scan_root: Node = null
	if host != null and is_instance_valid(host) and host.scope != null and is_instance_valid(host.scope):
		scan_root = host.scope
	elif get_parent() != null and is_instance_valid(get_parent()):
		scan_root = get_parent()
	elif is_inside_tree():
		scan_root = get_tree().current_scene
	_collect_exclusions_recursive(scan_root)

	var anchor_pos := _get_primary_shelter_pos()
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("tar_lights"):
			if node is Light3D and _in_active_scope(node) and not _sorted_lights.has(node):
				_sorted_lights.append(node)
				_light_base_energies[node.get_instance_id()] = node.light_energy

	# 最远端的灯先熄灭，依次向庇护所退缩
	_sorted_lights.sort_custom(func(a: Light3D, b: Light3D) -> bool:
		var pa := a.global_position if a.is_inside_tree() else a.position
		var pb := b.global_position if b.is_inside_tree() else b.position
		return pa.distance_squared_to(anchor_pos) > pb.distance_squared_to(anchor_pos)
	)
	_push_exclusion_uniforms()

func get_exclusions() -> Array[TarExclusionVolume]:
	return _exclusions.duplicate()

func _get_primary_shelter() -> TarExclusionVolume:
	var fallback: TarExclusionVolume = null
	for ex in _exclusions:
		if not is_instance_valid(ex):
			continue
		if fallback == null:
			fallback = ex
		if ex.is_primary_shelter:
			return ex
	return fallback

func _get_primary_shelter_pos() -> Vector3:
	var primary := _get_primary_shelter()
	if primary == null:
		return Vector3.ZERO
	return primary.global_position if primary.is_inside_tree() else primary.position

func _resolve_player() -> Node3D:
	if player_node != null and is_instance_valid(player_node):
		return player_node
	if host != null and is_instance_valid(host):
		return host.player()
	return null

func _process(delta: float) -> void:
	if standalone_process:
		step(delta)

func step(delta: float) -> void:
	if suspended or not tar_enabled:
		return
	_ensure_config()
	elapsed_sec = clampf(elapsed_sec + delta * time_scale, 0.0, config.total_cycle_sec)
	_sample_safe_anchor(delta)
	apply_state_for_current_time()

func apply_state_for_current_time() -> void:
	_ensure_config()
	var p := config.get_endgame_progress(elapsed_sec)
	current_tar_height = config.evaluate_tar_height(p, active_mode)
	_update_phase_signal(p)
	_update_lights(p)
	_update_shaders(p)
	_update_particles(p)

	if tar_plane_node != null and is_instance_valid(tar_plane_node):
		tar_plane_node.visible = p >= config.flicker_start_ratio
		tar_plane_node.position.y = current_tar_height

	_check_submersion(p)

func _sample_safe_anchor(delta: float) -> void:
	var p_node := _resolve_player()
	if p_node == null or not p_node.is_inside_tree():
		return
	_anchor_sample_timer += delta
	if _anchor_sample_timer < 1.0:
		return
	_anchor_sample_timer = 0.0
	if is_point_excluded(p_node.global_position):
		return
	_safe_anchor_ring.append(p_node.global_transform)
	if _safe_anchor_ring.size() > 5:
		_safe_anchor_ring.pop_front()

func get_phase() -> StringName:
	return _last_phase

func get_stage() -> StringName:
	_ensure_config()
	var p := config.get_endgame_progress(elapsed_sec)
	if p <= 0.0:
		return &"NORMAL"
	if p < config.retreat_start_ratio:
		return &"DAMP"
	if p < config.mode_b_surge_ratio:
		return &"RISING"
	return &"CRITICAL"

func _update_phase_signal(p: float) -> void:
	var phase := &"NORMAL"
	if p >= config.mode_b_surge_ratio and active_mode == TarCycleConfig.TarMode.MODE_B_FALSE_CALM:
		phase = &"MODE_B_SURGE"
	elif p >= config.mode_b_droplet_ratio and active_mode == TarCycleConfig.TarMode.MODE_B_FALSE_CALM:
		phase = &"MODE_B_DROPLETS"
	elif p >= config.ankle_reach_ratio:
		phase = &"MODE_B_FALSE_CALM" if active_mode == TarCycleConfig.TarMode.MODE_B_FALSE_CALM else &"MODE_A_SURGE"
	elif p >= config.retreat_start_ratio:
		phase = &"LIGHT_RETREAT"
	elif p >= config.flicker_start_ratio:
		phase = &"POWER_FLICKER"
	elif p > 0.0:
		phase = &"SILENT_SEEP"

	if phase != _last_phase:
		_last_phase = phase
		phase_changed.emit(phase, p)

func _update_lights(p: float) -> void:
	var count := _sorted_lights.size()
	if count == 0:
		return
	var t_now := elapsed_sec
	for i in range(count):
		var light := _sorted_lights[i]
		if not is_instance_valid(light):
			continue
		var base_e: float = _light_base_energies.get(light.get_instance_id(), 1.8)
		if p < config.flicker_start_ratio:
			light.light_energy = base_e
		elif p < config.retreat_start_ratio:
			var flicker_amt := (p - config.flicker_start_ratio) / maxf(config.retreat_start_ratio - config.flicker_start_ratio, 0.001)
			var wave := sin(t_now * (17.0 + float(i) * 3.1)) * cos(t_now * 6.7 + float(i))
			light.light_energy = base_e * (1.0 - flicker_amt * 0.65 * maxf(0.0, wave))
		else:
			var retreat_p := (p - config.retreat_start_ratio) / maxf(1.0 - config.retreat_start_ratio, 0.001)
			var cutoff := float(i + 1) / float(count + 1)
			light.light_energy = 0.0 if retreat_p >= cutoff else base_e * 0.80

func _update_shaders(p: float) -> void:
	var is_calm_pause := 1.0 if (active_mode == TarCycleConfig.TarMode.MODE_B_FALSE_CALM and p >= config.ankle_reach_ratio and p < config.mode_b_surge_ratio) else 0.0
	var seep_strength := clampf(p / maxf(config.ankle_reach_ratio, 0.01), 0.0, 1.0)

	if whitebox_surface_material != null:
		whitebox_surface_material.set_shader_parameter(&"tar_height", current_tar_height)
		whitebox_surface_material.set_shader_parameter(&"seep_strength", seep_strength)
		whitebox_surface_material.set_shader_parameter(&"false_calm", is_calm_pause)

	if vfx_director != null and is_instance_valid(vfx_director):
		vfx_director.call("sync_visuals", 0.0)
	else:
		RenderingServer.global_shader_parameter_set(&"tar_progress", p)
		RenderingServer.global_shader_parameter_set(&"tar_seep_strength", seep_strength)
		RenderingServer.global_shader_parameter_set(&"tar_height", current_tar_height)
		RenderingServer.global_shader_parameter_set(&"tar_false_calm", is_calm_pause)

func _update_particles(p: float) -> void:
	if droplet_particles == null or not is_instance_valid(droplet_particles):
		return
	if p < config.flicker_start_ratio:
		droplet_particles.emitting = false
	elif active_mode == TarCycleConfig.TarMode.MODE_B_FALSE_CALM and p >= config.ankle_reach_ratio and p < config.mode_b_droplet_ratio:
		# 停滞假停期：空气焦油滴几乎静止，营造死寂
		droplet_particles.emitting = true
		droplet_particles.amount_ratio = 0.08
	elif active_mode == TarCycleConfig.TarMode.MODE_B_FALSE_CALM and p >= config.mode_b_droplet_ratio and p < config.mode_b_surge_ratio:
		# 19:20-19:30 最后 10 秒：粗大黑焦油滴密集砸落打破死寂
		droplet_particles.emitting = true
		droplet_particles.amount_ratio = 0.85
	else:
		droplet_particles.emitting = true
		droplet_particles.amount_ratio = clampf((p - config.flicker_start_ratio) / 0.60, 0.15, 1.0)

func _push_exclusion_uniforms() -> void:
	var primary := _get_primary_shelter()
	var aabb := primary.get_world_aabb() if primary != null else AABB(Vector3(-9999, -9999, -9999), Vector3.ONE)
	for mat in [whitebox_surface_material, tar_liquid_material]:
		if mat != null:
			mat.set_shader_parameter(&"exclusion_min", aabb.position)
			mat.set_shader_parameter(&"exclusion_max", aabb.end)
	if vfx_director != null and is_instance_valid(vfx_director):
		vfx_director.call("_refresh_exclusion_bounds")
		vfx_director.call("sync_visuals", 0.0)
	else:
		RenderingServer.global_shader_parameter_set(&"tar_exclusion_min", aabb.position)
		RenderingServer.global_shader_parameter_set(&"tar_exclusion_max", aabb.end)

func is_point_excluded(world_pos: Vector3) -> bool:
	for ex in _exclusions:
		if is_instance_valid(ex) and ex.contains_world_point(world_pos):
			return true
	return false

func _is_point_excluded(world_pos: Vector3) -> bool:
	return is_point_excluded(world_pos)

func _check_submersion(p: float) -> void:
	var p_node := _resolve_player()
	if _submerged_triggered or p_node == null or not p_node.is_inside_tree() or p < 0.98:
		return
	if is_point_excluded(p_node.global_position):
		return
	if current_tar_height - p_node.global_position.y >= 1.55:
		trigger_timeout_death([&"ceramic_fuse", &"brass_valve", &"blueprint_fragment"])

func trigger_timeout_death(carried_items: Array[StringName]) -> void:
	_submerged_triggered = true
	var p_node := _resolve_player()
	var fallback_xf := p_node.global_transform if (p_node != null and p_node.is_inside_tree()) else Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -5.5))
	var anchor: Transform3D = _safe_anchor_ring.back() if not _safe_anchor_ring.is_empty() else fallback_xf

	if active_reflection != null and is_instance_valid(active_reflection):
		active_reflection.queue_free()

	active_reflection = SilverHalideReflection3D.new()
	active_reflection.name = "PlayerSilverHalideReflection"
	var target_parent: Node = host.scope if (host != null and is_instance_valid(host) and host.scope != null and is_instance_valid(host.scope)) else get_parent()
	if target_parent != null:
		target_parent.add_child(active_reflection)
		active_reflection.setup(anchor, carried_items, silver_halide_material)
	player_submerged.emit(anchor, carried_items)

	if p_node != null and p_node.is_inside_tree():
		p_node.global_position = _get_primary_shelter_pos() + Vector3(0.0, 0.1, 0.0)
	_submerged_triggered = false

func facts() -> Dictionary:
	_ensure_config()
	return {
		"tar_progress": config.get_endgame_progress(elapsed_sec),
		"tar_height": current_tar_height,
		"tar_phase": String(_last_phase),
		"tar_stage": String(get_stage()),
		"tar_mode": int(active_mode),
	}

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"tar_progress", 0.0)
	RenderingServer.global_shader_parameter_set(&"tar_seep_strength", 0.0)
	RenderingServer.global_shader_parameter_set(&"tar_height", -0.08)
	RenderingServer.global_shader_parameter_set(&"tar_false_calm", 0.0)
	RenderingServer.global_shader_parameter_set(&"tar_exclusion_min", Vector3(-9999.0, -9999.0, -9999.0))
	RenderingServer.global_shader_parameter_set(&"tar_exclusion_max", Vector3(-9998.0, -9998.0, -9998.0))

func capture() -> Dictionary:
	var anchors: Array[Transform3D] = []
	for xf in _safe_anchor_ring:
		anchors.append(xf)
	return {
		"elapsed_sec": elapsed_sec,
		"active_mode": int(active_mode),
		"time_scale": time_scale,
		"last_phase": String(_last_phase),
		"submerged_triggered": _submerged_triggered,
		"safe_anchor_ring": anchors,
	}

func restore(snap: Dictionary) -> void:
	if snap.has("active_mode"):
		active_mode = int(snap["active_mode"]) as TarCycleConfig.TarMode
	if snap.has("time_scale"):
		time_scale = float(snap["time_scale"])
	if snap.has("last_phase"):
		_last_phase = StringName(str(snap["last_phase"]))
	if snap.has("submerged_triggered"):
		_submerged_triggered = bool(snap["submerged_triggered"])
	if snap.has("safe_anchor_ring") and snap["safe_anchor_ring"] is Array:
		_safe_anchor_ring.clear()
		for item in snap["safe_anchor_ring"]:
			if item is Transform3D:
				_safe_anchor_ring.append(item)
	if snap.has("elapsed_sec"):
		set_elapsed_seconds(float(snap["elapsed_sec"]))
	else:
		apply_state_for_current_time()

func describe() -> String:
	_ensure_config()
	var pct := config.get_endgame_progress(elapsed_sec) * 100.0
	return "%s (%s) %.1f%%, %.2fm, %d exclusions" % [String(get_stage()), String(_last_phase), pct, current_tar_height, _exclusions.size()]

func _unhandled_input(event: InputEvent) -> void:
	if not debug_hotkeys_enabled or not OS.is_debug_build() or not (event is InputEventKey) or not event.pressed:
		return
	match event.keycode:
		KEY_F5:
			set_elapsed_seconds(895.0)
		KEY_F6:
			set_elapsed_seconds(1075.0)
		KEY_F7:
			active_mode = TarCycleConfig.TarMode.MODE_B_FALSE_CALM if active_mode == TarCycleConfig.TarMode.MODE_A_CONTINUOUS else TarCycleConfig.TarMode.MODE_A_CONTINUOUS
			tar_mode_selected.emit(active_mode)
			apply_state_for_current_time()
		KEY_F8:
			time_scale = 5.0 if is_equal_approx(time_scale, 1.0) else (20.0 if is_equal_approx(time_scale, 5.0) else 1.0)
		KEY_F9:
			trigger_timeout_death([&"ceramic_fuse", &"brass_valve", &"blueprint_fragment"])

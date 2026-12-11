class_name TarVfxDirector
extends Node3D

## 黑焦油天气与流向过渡 VFX 导演（由 GlobalTarCycleRule.attach() 自动挂入关卡）
## 新架构铁律：
## 1. 固定场景 100% 干爽开局（零硬编码斑点贴片、零强抬渗油底线、零时钟劫持）。
## 2. 严格遵守 SceneTree.paused 与 WorldRuleHost.is_suspended()，暂停时绝不偷跑。
## 3. 接入全局 TarWeatherDirector：进入 PRE_RAIN_MOTES / RAIN_SWEEP（地面积水前）即驱动
##    跟随玩家的空气悬浮颗粒与雨幕 GPUParticles3D（仅调 amount_ratio，绝不动态改 amount），
##    并以 8 节点 CPUParticles3D(one_shot=true) 固定对象池响应 FootGrounding3D.foot_planted
##    （回退玩家 footstep 信号），在非庇护所地面激发踩水花。

const STRAND_SHADER := preload("res://gameplay/tar_cycle/shaders/chiral_air_strand.gdshader")
const LIQUID_SHADER := preload("res://gameplay/tar_cycle/shaders/tar_liquid_plane.gdshader")

const DEFAULT_EXCLUSION_MIN := Vector3(-9999.0, -9999.0, -9999.0)
const DEFAULT_EXCLUSION_MAX := Vector3(-9998.0, -9998.0, -9998.0)
const SPLASH_POOL_SIZE := 8
const MOTES_FIXED_AMOUNT := 48
const RAIN_FIXED_AMOUNT := 160

var rule: Node = null
var level_node: Node = null
var level_preset: StringName = &"default"

var effective_progress: float = 0.0
var effective_seep: float = 0.0
var effective_tar_height: float = -0.08
var effective_false_calm: float = 0.0
var active_exclusion_aabb: AABB = AABB(DEFAULT_EXCLUSION_MIN, Vector3.ONE)
var has_valid_exclusion: bool = false

var _director_elapsed: float = 0.0
var _exclusion_refresh_timer: float = 0.0
var _footstep_bind_timer: float = 0.0
var _vfx_built: bool = false

var _strand_multimesh: MultiMeshInstance3D = null
var _strand_material: ShaderMaterial = null
var _liquid_plane: MeshInstance3D = null
var _liquid_material: ShaderMaterial = null
var _cutoff_wall: MeshInstance3D = null
var _cutoff_material: ShaderMaterial = null

var _player_motes: GPUParticles3D = null
var _player_rain: GPUParticles3D = null
var _splash_pool: Array[CPUParticles3D] = []
var _splash_pool_index: int = 0

var _bound_player: Node3D = null
var _bound_foot_grounders: Array[Node] = []
var _bound_player_footstep_signal: bool = false
var _known_globals: Dictionary = {}


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func setup(tar_rule: Node, target_level: Node) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	rule = tar_rule
	level_node = target_level
	set_meta("whitebox_preserve", true)
	level_preset = _detect_level_preset(target_level)
	_refresh_exclusion_bounds()
	if not _vfx_built:
		_build_core_weather_vfx()
		if level_preset == &"1-3":
			_build_strands_for_1_3()
			_build_level_3_liquid_and_cutoff()
		_vfx_built = true
	_bind_footstep_sources()
	sync_visuals(0.0)


func _set_global_param(param_name: StringName, value: Variant) -> void:
	if not _known_globals.has(param_name):
		_known_globals[param_name] = ProjectSettings.has_setting("shader_globals/" + String(param_name))
	if bool(_known_globals[param_name]):
		RenderingServer.global_shader_parameter_set(param_name, value)


func _get_weather_director() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/TarWeatherDirector")


func _is_simulation_paused() -> bool:
	if is_inside_tree() and get_tree().paused:
		return true
	if rule != null and is_instance_valid(rule):
		var rule_susp: Variant = rule.get("suspended")
		if rule_susp is bool and bool(rule_susp):
			return true
		var rule_host: Variant = rule.get("host")
		if rule_host is Object and is_instance_valid(rule_host) and rule_host.has_method("is_suspended"):
			if bool(rule_host.call("is_suspended")):
				return true
	return false


func _detect_level_preset(target_level: Node) -> StringName:
	var hints: Array[String] = []
	if target_level != null and is_instance_valid(target_level):
		hints.append(target_level.scene_file_path.to_lower())
		hints.append(target_level.name.to_lower())
		var scr := target_level.get_script() as Script
		if scr != null:
			hints.append(scr.resource_path.to_lower())
	if is_inside_tree() and get_tree().current_scene != null:
		hints.append(get_tree().current_scene.scene_file_path.to_lower())
		hints.append(get_tree().current_scene.name.to_lower())

	var combined := " ".join(hints)
	if combined.contains("1-1") or combined.contains("wakelightanchortestbed"):
		return &"1-1"
	if combined.contains("1-2") or combined.contains("roompuzzlehub"):
		return &"1-2"
	if combined.contains("1-3") or combined.contains("commissaryblackout"):
		return &"1-3"
	return &"default"


func _process(delta: float) -> void:
	if _is_simulation_paused():
		return
	_director_elapsed += delta
	_exclusion_refresh_timer += delta
	_footstep_bind_timer += delta

	if not has_valid_exclusion and _exclusion_refresh_timer >= 0.25 and _director_elapsed < 5.0:
		_exclusion_refresh_timer = 0.0
		_refresh_exclusion_bounds()

	if (_bound_foot_grounders.is_empty() and not _bound_player_footstep_signal) and _footstep_bind_timer >= 0.5:
		_footstep_bind_timer = 0.0
		_bind_footstep_sources()

	_update_player_attached_emitters()
	sync_visuals(delta)


func _exit_tree() -> void:
	_unbind_footstep_sources()
	var wd := _get_weather_director()
	if wd != null and is_instance_valid(wd) and wd.has_method("clear_exclusions"):
		wd.call("clear_exclusions")
	_push_global_shader_params(0.0, 0.0, -0.08, 0.0, DEFAULT_EXCLUSION_MIN, DEFAULT_EXCLUSION_MAX)


func _refresh_exclusion_bounds() -> void:
	has_valid_exclusion = false
	var primary: TarExclusionVolume = null
	var all_aabbs: Array[AABB] = []

	if rule != null and is_instance_valid(rule) and rule.has_method("get_exclusions"):
		var exs: Array = rule.call("get_exclusions")
		if exs.is_empty() and rule.has_method("discover_scene_nodes"):
			rule.call("discover_scene_nodes")
			exs = rule.call("get_exclusions")
		for ex_raw in exs:
			if not (ex_raw is TarExclusionVolume) or not is_instance_valid(ex_raw):
				continue
			var ex := ex_raw as TarExclusionVolume
			all_aabbs.append(ex.get_world_aabb())
			if primary == null or ex.is_primary_shelter:
				primary = ex

	if primary == null and is_inside_tree():
		for n in get_tree().get_nodes_in_group("tar_exclusion"):
			if n is TarExclusionVolume and is_instance_valid(n):
				var tv := n as TarExclusionVolume
				all_aabbs.append(tv.get_world_aabb())
				if primary == null or tv.is_primary_shelter:
					primary = tv

	var wd := _get_weather_director()
	if wd != null and is_instance_valid(wd):
		if wd.has_method("clear_exclusions"):
			wd.call("clear_exclusions")
		if wd.has_method("register_exclusion_aabb"):
			for aabb in all_aabbs:
				wd.call("register_exclusion_aabb", aabb)

	if primary != null and is_instance_valid(primary):
		active_exclusion_aabb = primary.get_world_aabb()
		has_valid_exclusion = true
		return

	match level_preset:
		&"1-1":
			active_exclusion_aabb = AABB(Vector3(-3.24, -0.10, -3.24), Vector3(6.48, 4.0, 6.48))
		&"1-2":
			active_exclusion_aabb = AABB(Vector3(-6.0, 0.0, -6.0), Vector3(12.0, 3.6, 12.0))
		&"1-3":
			active_exclusion_aabb = AABB(Vector3(-6.10, 0.0, -2.05), Vector3(4.10, 3.60, 4.10))
		_:
			active_exclusion_aabb = AABB(DEFAULT_EXCLUSION_MIN, Vector3.ONE)

	if wd != null and is_instance_valid(wd) and wd.has_method("register_exclusion_aabb") and level_preset != &"default":
		wd.call("register_exclusion_aabb", active_exclusion_aabb)


func sync_visuals(_delta: float = 0.0) -> void:
	var rule_p := 0.0
	var rule_h := -0.08
	var rule_seep := 0.0
	var rule_calm := 0.0

	if rule != null and is_instance_valid(rule):
		var cfg := rule.get("config") as TarCycleConfig
		if cfg != null:
			var r_elapsed := float(rule.get("elapsed_sec"))
			var r_mode := int(rule.get("active_mode"))
			rule_p = cfg.get_endgame_progress(r_elapsed)
			rule_h = float(rule.get("current_tar_height"))
			rule_seep = clampf(rule_p / maxf(cfg.ankle_reach_ratio, 0.01), 0.0, 1.0)
			if r_mode == int(TarCycleConfig.TarMode.MODE_B_FALSE_CALM) \
					and rule_p >= cfg.ankle_reach_ratio \
					and rule_p < cfg.mode_b_surge_ratio:
				rule_calm = 1.0

	var wd_rain := 0.0
	var wd_flow := 0.0
	var wd_height := -0.08
	var wd_phase := 0
	var wd := _get_weather_director()
	if wd != null and is_instance_valid(wd):
		var ri: Variant = wd.get("rain_intensity")
		if ri is float or ri is int:
			wd_rain = clampf(float(ri), 0.0, 1.0)
		var fp: Variant = wd.get("flow_progress")
		if fp is float or fp is int:
			wd_flow = clampf(float(fp), 0.0, 1.0)
		var th: Variant = wd.get("tar_height")
		if th is float or th is int:
			wd_height = float(th)
		var ph: Variant = wd.get("phase")
		if ph is int:
			wd_phase = int(ph)

	# 默认 100% 干爽开局（0.0），仅由真实天气状态机或规则进度驱动，绝不强抬底线
	effective_progress = clampf(maxf(rule_p, wd_flow), 0.0, 1.0)
	effective_seep = clampf(maxf(rule_seep, wd_flow), 0.0, 1.0)
	effective_tar_height = maxf(rule_h, wd_height)
	effective_false_calm = rule_calm

	if level_preset == &"1-3":
		_suppress_legacy_1_3_tar_meshes()
		var blackout_active := false
		var blackout_t := 0.0
		var climax_state := 0
		var climax_t := 0.0
		var shelter_door_y := 2.55
		if level_node != null and is_instance_valid(level_node):
			var ba: Variant = level_node.get("blackout_active")
			if ba is bool:
				blackout_active = bool(ba)
			var bt: Variant = level_node.get("blackout_t")
			if bt is float or bt is int:
				blackout_t = float(bt)
			var cs: Variant = level_node.get("climax_state")
			if cs is int:
				climax_state = int(cs)
			var ct: Variant = level_node.get("climax_t")
			if ct is float or ct is int:
				climax_t = float(ct)
			var dy: Variant = level_node.get("shelter_door_y")
			if dy is float or dy is int:
				shelter_door_y = float(dy)

		var is_blackout_rising := (blackout_active and blackout_t >= 0.05) or climax_state != 0 or wd_flow > 0.01
		if not is_blackout_rising:
			_sync_level_3_fx(false, 0.0, 13.8, climax_state, shelter_door_y)
		else:
			var tide_t := clampf((blackout_t - 0.05) / 14.0, 0.0, 1.0) if blackout_active else 0.0
			var climax_u := clampf(climax_t / 3.2, 0.0, 1.0) if climax_state == 1 else (1.0 if climax_state >= 2 else 0.0)
			var concentration := maxf(maxf(tide_t, climax_u), wd_flow)

			effective_seep = clampf(maxf(effective_seep, concentration), 0.0, 1.0)
			effective_progress = clampf(maxf(effective_progress, concentration), 0.0, 1.0)
			var rise_curve := smoothstep(0.0, 1.0, concentration)
			effective_tar_height = maxf(effective_tar_height, lerpf(-0.08, 0.16, rise_curve))

			var spread_u := smoothstep(0.0, 1.0, clampf(concentration * 1.15, 0.0, 1.0))
			var spread_front_x := lerpf(12.6, active_exclusion_aabb.end.x + 0.18, spread_u)
			var strand_vis := smoothstep(0.08, 0.85, concentration)
			if climax_state >= 1:
				strand_vis = maxf(strand_vis, lerpf(0.75, 1.0, climax_u))
			_sync_level_3_fx(true, strand_vis, spread_front_x, climax_state, shelter_door_y)

	# 驱动玩家周围空气悬浮微粒与雨幕（仅调 amount_ratio，绝不动态改 amount）
	var active_rain := maxf(wd_rain, effective_progress * 0.85)
	var motes_active := (wd_phase != 0) or active_rain > 0.01 or effective_progress > 0.01
	if _player_motes != null and is_instance_valid(_player_motes):
		_player_motes.emitting = motes_active
		_player_motes.amount_ratio = clampf(maxf(active_rain, 0.35 if wd_phase == 1 else 0.0), 0.0, 1.0) if motes_active else 0.0

	var rain_active := active_rain > 0.02
	if _player_rain != null and is_instance_valid(_player_rain):
		_player_rain.emitting = rain_active
		_player_rain.amount_ratio = clampf(active_rain, 0.0, 1.0) if rain_active else 0.0

	_push_global_shader_params(
		effective_progress,
		effective_seep,
		effective_tar_height,
		effective_false_calm,
		active_exclusion_aabb.position,
		active_exclusion_aabb.end
	)


func _suppress_legacy_1_3_tar_meshes() -> void:
	var search_root: Node = null
	if level_node != null and is_instance_valid(level_node):
		var r: Variant = level_node.get("root")
		if r is Node and is_instance_valid(r):
			search_root = r as Node
		else:
			search_root = level_node
	if search_root == null:
		return
	var legacy := search_root.get_node_or_null("BlackoutTarFlood") as Node3D
	if legacy != null and is_instance_valid(legacy) and legacy.visible:
		legacy.visible = false


func _push_global_shader_params(
	p_progress: float,
	p_seep: float,
	p_height: float,
	p_false_calm: float,
	p_ex_min: Vector3,
	p_ex_max: Vector3
) -> void:
	_set_global_param(&"tar_progress", p_progress)
	_set_global_param(&"tar_seep_strength", p_seep)
	_set_global_param(&"tar_height", p_height)
	_set_global_param(&"tar_false_calm", p_false_calm)
	_set_global_param(&"tar_exclusion_min", p_ex_min)
	_set_global_param(&"tar_exclusion_max", p_ex_max)


func _build_core_weather_vfx() -> void:
	# 1. 跟随玩家的空气悬浮黑焦油微粒（固定 amount，仅用 amount_ratio 控制）
	_player_motes = _create_player_motes_particles()
	add_child(_player_motes)

	# 2. 跟随玩家的黑焦油雨幕（固定 amount，仅用 amount_ratio 控制）
	_player_rain = _create_player_rain_particles()
	add_child(_player_rain)

	# 3. 8 个 CPUParticles3D(one_shot=true) 踩水花固定对象池（使用 restart() 零分配复用）
	_splash_pool.clear()
	for i in range(SPLASH_POOL_SIZE):
		var sp := _create_footstep_splash_particle(i)
		add_child(sp)
		_splash_pool.append(sp)
	_splash_pool_index = 0


func _create_player_motes_particles() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "TarSuspendedMotes"
	p.amount = MOTES_FIXED_AMOUNT
	p.amount_ratio = 0.0
	p.lifetime = 5.2
	p.emitting = false
	p.trail_enabled = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-8.0, -2.0, -8.0), Vector3(16.0, 8.0, 16.0))
	p.set_meta("whitebox_preserve", true)

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(5.5, 1.8, 5.5)
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 85.0
	pmat.gravity = Vector3(0.0, 0.018, 0.0)
	pmat.initial_velocity_min = 0.03
	pmat.initial_velocity_max = 0.10
	pmat.damping_min = 0.10
	pmat.damping_max = 0.22
	pmat.scale_min = 0.70
	pmat.scale_max = 1.45
	p.process_material = pmat

	var speck := SphereMesh.new()
	speck.radius = 0.011
	speck.height = 0.022
	speck.radial_segments = 6
	speck.rings = 3

	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.010, 0.011, 0.014, 0.88)
	smat.roughness = 0.07
	smat.metallic = 0.02
	smat.clearcoat_enabled = true
	smat.clearcoat = 0.90
	smat.clearcoat_roughness = 0.06
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	speck.material = smat

	p.draw_pass_1 = speck
	return p


func _create_player_rain_particles() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "TarRainCurtain"
	p.amount = RAIN_FIXED_AMOUNT
	p.amount_ratio = 0.0
	p.lifetime = 1.15
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-10.0, -6.0, -10.0), Vector3(20.0, 12.0, 20.0))
	p.set_meta("whitebox_preserve", true)

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(7.0, 0.35, 7.0)
	pmat.direction = Vector3(0.0, -1.0, 0.0)
	pmat.spread = 2.5
	pmat.gravity = Vector3(0.0, -12.0, 0.0)
	pmat.initial_velocity_min = 4.2
	pmat.initial_velocity_max = 6.8
	pmat.scale_min = 0.75
	pmat.scale_max = 1.25
	p.process_material = pmat

	var drop := CapsuleMesh.new()
	drop.radius = 0.006
	drop.height = 0.14
	drop.radial_segments = 5
	drop.rings = 1

	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.010, 0.011, 0.015, 0.82)
	dmat.roughness = 0.05
	dmat.metallic = 0.02
	dmat.clearcoat_enabled = true
	dmat.clearcoat = 0.92
	dmat.clearcoat_roughness = 0.05
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.material = dmat

	p.draw_pass_1 = drop
	return p


func _create_footstep_splash_particle(pool_idx: int) -> CPUParticles3D:
	var sp := CPUParticles3D.new()
	sp.name = "TarFootSplash_%d" % pool_idx
	sp.one_shot = true
	sp.emitting = false
	sp.explosiveness = 0.92
	sp.amount = 14
	sp.lifetime = 0.42
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.direction = Vector3(0.0, 1.0, 0.0)
	sp.spread = 58.0
	sp.gravity = Vector3(0.0, -9.8, 0.0)
	sp.initial_velocity_min = 0.85
	sp.initial_velocity_max = 2.15
	sp.scale_amount_min = 0.65
	sp.scale_amount_max = 1.35
	sp.set_meta("whitebox_preserve", true)

	var droplet := SphereMesh.new()
	droplet.radius = 0.014
	droplet.height = 0.028
	droplet.radial_segments = 6
	droplet.rings = 3

	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.012, 0.013, 0.018, 0.92)
	dmat.roughness = 0.06
	dmat.metallic = 0.03
	dmat.clearcoat_enabled = true
	dmat.clearcoat = 0.95
	dmat.clearcoat_roughness = 0.04
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	droplet.material = dmat

	sp.mesh = droplet
	return sp


func _resolve_player() -> Node3D:
	if _bound_player != null and is_instance_valid(_bound_player) and _bound_player.is_inside_tree():
		return _bound_player
	if rule != null and is_instance_valid(rule):
		var p_node: Variant = rule.get("player_node")
		if p_node is Node3D and is_instance_valid(p_node):
			_bound_player = p_node as Node3D
			return _bound_player
		var rule_host: Variant = rule.get("host")
		if rule_host is Object and is_instance_valid(rule_host) and rule_host.has_method("player"):
			var hp: Variant = rule_host.call("player")
			if hp is Node3D and is_instance_valid(hp):
				_bound_player = hp as Node3D
				return _bound_player
	if is_inside_tree():
		var players := get_tree().get_nodes_in_group("player")
		for p in players:
			if p is Node3D and is_instance_valid(p):
				_bound_player = p as Node3D
				return _bound_player
	return null


func _update_player_attached_emitters() -> void:
	var p := _resolve_player()
	if p == null or not p.is_inside_tree():
		return
	var ppos := p.global_position
	if _player_motes != null and is_instance_valid(_player_motes):
		_player_motes.global_position = ppos + Vector3(0.0, 1.45, 0.0)
	if _player_rain != null and is_instance_valid(_player_rain):
		_player_rain.global_position = ppos + Vector3(0.0, 4.4, 0.0)


func _bind_footstep_sources() -> void:
	_unbind_footstep_sources()
	var search_roots: Array[Node] = []
	var player := _resolve_player()
	if player != null and is_instance_valid(player):
		search_roots.append(player)
	elif level_node != null and is_instance_valid(level_node):
		search_roots.append(level_node)
	elif is_inside_tree() and get_tree().current_scene != null:
		search_roots.append(get_tree().current_scene)

	for root in search_roots:
		var stack: Array[Node] = [root]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node == null or not is_instance_valid(node):
				continue
			if node.has_signal(&"foot_planted"):
				if not node.is_connected(&"foot_planted", _on_foot_planted):
					node.connect(&"foot_planted", _on_foot_planted)
				_bound_foot_grounders.append(node)
			for child in node.get_children():
				stack.append(child)

	# 回退：若场景/玩家未挂载 FootGrounding3D，则连接玩家 footstep 信号
	if _bound_foot_grounders.is_empty() and player != null and is_instance_valid(player):
		if player.has_signal(&"footstep"):
			if not player.is_connected(&"footstep", _on_player_footstep_fallback):
				player.connect(&"footstep", _on_player_footstep_fallback)
			_bound_player_footstep_signal = true


func _unbind_footstep_sources() -> void:
	for fg in _bound_foot_grounders:
		if fg != null and is_instance_valid(fg) and fg.is_connected(&"foot_planted", _on_foot_planted):
			fg.disconnect(&"foot_planted", _on_foot_planted)
	_bound_foot_grounders.clear()

	if _bound_player_footstep_signal and _bound_player != null and is_instance_valid(_bound_player):
		if _bound_player.is_connected(&"footstep", _on_player_footstep_fallback):
			_bound_player.disconnect(&"footstep", _on_player_footstep_fallback)
	_bound_player_footstep_signal = false


func _is_point_sheltered(world_pos: Vector3) -> bool:
	var wd := _get_weather_director()
	if wd != null and is_instance_valid(wd) and wd.has_method("is_point_sheltered"):
		if bool(wd.call("is_point_sheltered", world_pos)):
			return true
	if rule != null and is_instance_valid(rule) and rule.has_method("is_point_excluded"):
		if bool(rule.call("is_point_excluded", world_pos)):
			return true
	if has_valid_exclusion and active_exclusion_aabb.has_point(world_pos):
		return true
	return false


func _should_emit_foot_splash() -> bool:
	var wd := _get_weather_director()
	if wd != null and is_instance_valid(wd) and wd.has_method("is_splash_active"):
		if bool(wd.call("is_splash_active")):
			return true
	return effective_progress > 0.01 or effective_seep > 0.01 or effective_tar_height > 0.005


func _on_foot_planted(_foot_idx: int, world_pos: Vector3, _surface_collider: Object) -> void:
	if _is_simulation_paused():
		return
	if not _should_emit_foot_splash():
		return
	if _is_point_sheltered(world_pos):
		return
	trigger_foot_splash(world_pos)


func _on_player_footstep_fallback(arg0: Variant = null, _arg1: Variant = null) -> void:
	if _is_simulation_paused():
		return
	if not _should_emit_foot_splash():
		return
	var pos := Vector3.ZERO
	if arg0 is Vector3:
		pos = arg0 as Vector3
	else:
		var p := _resolve_player()
		if p == null or not p.is_inside_tree():
			return
		pos = p.global_position
	if _is_point_sheltered(pos):
		return
	trigger_foot_splash(pos)


func trigger_foot_splash(world_pos: Vector3) -> void:
	if _splash_pool.is_empty():
		return
	var sp := _splash_pool[_splash_pool_index]
	_splash_pool_index = (_splash_pool_index + 1) % _splash_pool.size()
	if sp == null or not is_instance_valid(sp):
		return
	sp.global_position = world_pos + Vector3(0.0, 0.02, 0.0)
	sp.restart()
	sp.emitting = true


func _create_strand_strip_mesh(segments_y: int = 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segments_y):
		var v0 := float(i) / float(segments_y)
		var v1 := float(i + 1) / float(segments_y)
		var p00 := Vector3(-0.5, v0, 0.0)
		var p10 := Vector3(0.5, v0, 0.0)
		var p01 := Vector3(-0.5, v1, 0.0)
		var p11 := Vector3(0.5, v1, 0.0)

		st.set_normal(Vector3(0.0, 0.0, 1.0))
		st.set_uv(Vector2(0.0, v0)); st.add_vertex(p00)
		st.set_uv(Vector2(1.0, v0)); st.add_vertex(p10)
		st.set_uv(Vector2(1.0, v1)); st.add_vertex(p11)

		st.set_uv(Vector2(0.0, v0)); st.add_vertex(p00)
		st.set_uv(Vector2(1.0, v1)); st.add_vertex(p11)
		st.set_uv(Vector2(0.0, v1)); st.add_vertex(p01)
	return st.commit()


func _make_strand_material(
	min_px: float,
	opacity: float,
	rim_emission: float,
	init_vis: float = 0.0,
	crimson_mix: float = 0.30
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = STRAND_SHADER
	mat.set_shader_parameter(&"min_pixel_width", min_px)
	mat.set_shader_parameter(&"strand_opacity", opacity)
	mat.set_shader_parameter(&"visibility_scale", init_vis)
	mat.set_shader_parameter(&"rim_emission_strength", rim_emission)
	mat.set_shader_parameter(&"bead_bulge_scale", 0.42)
	mat.set_shader_parameter(&"cam_fade_near", 1.50)
	mat.set_shader_parameter(&"cam_fade_far", 2.60)
	mat.set_shader_parameter(&"shelter_margin", 0.72)
	mat.set_shader_parameter(&"cold_silver_tint", Color(0.46, 0.56, 0.66, 1.0))
	mat.set_shader_parameter(&"crimson_rim_tint", Color(0.52, 0.12, 0.14, 1.0))
	mat.set_shader_parameter(&"crimson_mix", crimson_mix)
	return mat


func _spawn_strand_multimesh(
	node_name: String,
	entries: Array[Dictionary],
	min_px: float,
	opacity: float,
	rim_emission: float,
	init_vis: float = 0.0,
	crimson_mix: float = 0.30
) -> void:
	if entries.is_empty():
		return
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-56.0, -14.0, -56.0), Vector3(112.0, 68.0, 112.0))
	mmi.set_meta("whitebox_preserve", true)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _create_strand_strip_mesh(28)
	mm.instance_count = entries.size()

	for i in range(entries.size()):
		var e := entries[i]
		var pos: Vector3 = e["pos"]
		var phase: float = float(e["phase"])
		var height_m: float = float(e["height"])
		var width_m: float = minf(float(e["width"]), 0.018)
		var sway_amp: float = float(e["sway"])
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
		mm.set_instance_custom_data(i, Color(phase, height_m, width_m, sway_amp))

	_strand_material = _make_strand_material(min_px, opacity, rim_emission, init_vis, crimson_mix)
	mmi.multimesh = mm
	mmi.material_override = _strand_material
	add_child(mmi)
	_strand_multimesh = mmi


func _is_excluded_xz(pos: Vector3, margin: float = 0.65) -> bool:
	var ex_min := active_exclusion_aabb.position - Vector3(margin, 0.0, margin)
	var ex_max := active_exclusion_aabb.end + Vector3(margin, 0.0, margin)
	return pos.x >= ex_min.x and pos.x <= ex_max.x and pos.z >= ex_min.z and pos.z <= ex_max.z


func _build_strands_for_1_3() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13082026
	var entries: Array[Dictionary] = []
	var shelter_max_x := active_exclusion_aabb.end.x
	var shelter_center_z := active_exclusion_aabb.get_center().z

	var attempts := 0
	while entries.size() < 42 and attempts < 700:
		attempts += 1
		var x := rng.randf_range(shelter_max_x + 1.05, 13.2)
		var z := rng.randf_range(-9.6, 3.8)
		if x < shelter_max_x + 2.15 and absf(z - shelter_center_z) < 1.45:
			continue
		var pos := Vector3(x, rng.randf_range(-0.04, 0.30), z)
		if _is_excluded_xz(pos, 0.95):
			continue
		entries.append({
			"pos": pos,
			"phase": rng.randf_range(0.0, TAU),
			"height": rng.randf_range(3.1, 4.2),
			"width": rng.randf_range(0.009, 0.017),
			"sway": rng.randf_range(0.16, 0.30),
		})

	_spawn_strand_multimesh("ChiralAirStrands_1_3", entries, 1.05, 0.84, 0.18, 0.0, 0.36)


func _build_level_3_liquid_and_cutoff() -> void:
	_liquid_material = ShaderMaterial.new()
	_liquid_material.shader = LIQUID_SHADER
	_liquid_material.set_shader_parameter(&"use_global_exclusion", true)
	_liquid_material.set_shader_parameter(&"wave_amplitude", 0.022)
	_liquid_material.set_shader_parameter(&"rim_emission_strength", 0.025)
	_liquid_material.set_shader_parameter(&"is_vertical_cutoff", false)
	_liquid_material.set_shader_parameter(&"use_east_spread", true)
	_liquid_material.set_shader_parameter(&"spread_front_x", 13.8)

	var pmesh := PlaneMesh.new()
	pmesh.size = Vector2(16.6, 15.4)
	pmesh.subdivide_width = 56
	pmesh.subdivide_depth = 52

	_liquid_plane = MeshInstance3D.new()
	_liquid_plane.name = "DynamicTarLiquidPlane"
	_liquid_plane.mesh = pmesh
	_liquid_plane.material_override = _liquid_material
	_liquid_plane.position = Vector3(6.15, -0.08, -3.0)
	_liquid_plane.visible = false
	_liquid_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_liquid_plane.set_meta("whitebox_preserve", true)
	add_child(_liquid_plane)

	_cutoff_material = ShaderMaterial.new()
	_cutoff_material.shader = LIQUID_SHADER
	_cutoff_material.set_shader_parameter(&"use_global_exclusion", true)
	_cutoff_material.set_shader_parameter(&"wave_amplitude", 0.016)
	_cutoff_material.set_shader_parameter(&"rim_emission_strength", 0.025)
	_cutoff_material.set_shader_parameter(&"cutoff_alpha", 1.0)
	_cutoff_material.set_shader_parameter(&"is_vertical_cutoff", true)
	_cutoff_material.set_shader_parameter(&"use_east_spread", false)

	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(0.05, 1.0, 1.86)
	cmesh.subdivide_height = 12
	cmesh.subdivide_depth = 12

	_cutoff_wall = MeshInstance3D.new()
	_cutoff_wall.name = "ShelterDoorTarCutoffWall"
	_cutoff_wall.mesh = cmesh
	_cutoff_wall.material_override = _cutoff_material
	_cutoff_wall.visible = false
	_cutoff_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cutoff_wall.set_meta("whitebox_preserve", true)
	add_child(_cutoff_wall)


func _sync_level_3_fx(
	blackout_rising: bool,
	strand_vis: float,
	spread_front_x: float,
	climax_state: int,
	shelter_door_y: float
) -> void:
	if _strand_material != null:
		_strand_material.set_shader_parameter(&"visibility_scale", strand_vis)

	if _liquid_plane != null and is_instance_valid(_liquid_plane):
		_liquid_plane.visible = blackout_rising and effective_tar_height > 0.004
		_liquid_plane.position.y = effective_tar_height
		if _liquid_material != null:
			_liquid_material.set_shader_parameter(&"spread_front_x", spread_front_x)

	if _cutoff_wall != null and is_instance_valid(_cutoff_wall):
		var door_x := active_exclusion_aabb.end.x + 0.24
		var front_reached_door := spread_front_x <= door_x + 1.2
		var door_fade := clampf((shelter_door_y - 0.35) / 0.65, 0.0, 1.0)
		var show_cutoff := blackout_rising and front_reached_door and effective_tar_height > 0.02 and climax_state < 2 and door_fade > 0.01
		_cutoff_wall.visible = show_cutoff
		if show_cutoff:
			var wall_h := clampf(effective_tar_height + 0.10, 0.08, 0.34)
			var door_z := active_exclusion_aabb.get_center().z
			_cutoff_wall.scale = Vector3(1.0, wall_h, 1.0)
			_cutoff_wall.position = Vector3(door_x, wall_h * 0.5, door_z)
			if _cutoff_material != null:
				_cutoff_material.set_shader_parameter(&"cutoff_alpha", door_fade)

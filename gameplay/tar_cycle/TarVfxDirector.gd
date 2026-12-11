class_name TarVfxDirector
extends Node3D

## 物理级黑焦油与三关阶段递进 VFX 导演（由 GlobalTarCycleRule.attach() 自动挂入关卡）
## - 1-1（初期异变）：0 空中粗丝，仅地面/墙角 3-6 处有机湿润黑油渗迹 + 极少量微小悬浮暗色灰烬/焦油微粒 (0.015-0.035m)
## - 1-2（中期扩散）：中心测绘厅 100% 干燥洁净；外围禁生近/中景粗黑丝或直柱，仅墙根/排水缝有机黑油渗迹 + 少量缓慢升腾微粒，
##                    且仅在极远处深渊雾气中（距外围路径 > 18m）保留极细 (< 0.015m) 半透明低对比度雾中微丝
## - 1-3（末期黑潮爆发）：供电正常期 (blackout_t < 0.05) 仅东侧排水口/墙角零星油迹与少量微粒（无满屋黑丝、无全地积水）；
##                       停电黑潮期 (blackout_t: 0.05 -> 1.0+) 高黏度焦油液面从东侧缓慢漫延抬升 (0.01m -> 0.16m)，
##                       空气中随浓度逐步凝聚纤细柔韧黑丝 (<= 0.018m)，开启 < 1.5m 相机透明淡出与庇护所/门洞严格禁生区

const STRAND_SHADER := preload("res://gameplay/tar_cycle/shaders/chiral_air_strand.gdshader")
const LIQUID_SHADER := preload("res://gameplay/tar_cycle/shaders/tar_liquid_plane.gdshader")
const SEEP_BAND_SHADER := preload("res://gameplay/tar_cycle/shaders/tar_seep_band.gdshader")

const DEFAULT_EXCLUSION_MIN := Vector3(-9999.0, -9999.0, -9999.0)
const DEFAULT_EXCLUSION_MAX := Vector3(-9998.0, -9998.0, -9998.0)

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
var _vfx_built: bool = false

var _strand_multimesh: MultiMeshInstance3D = null
var _strand_material: ShaderMaterial = null
var _seep_material: ShaderMaterial = null
var _seep_band_root: Node3D = null
var _liquid_plane: MeshInstance3D = null
var _liquid_material: ShaderMaterial = null
var _cutoff_wall: MeshInstance3D = null
var _cutoff_material: ShaderMaterial = null
var _ambient_particles: Array[GPUParticles3D] = []
var _blackout_particles: Array[GPUParticles3D] = []
var _heavy_droplets: GPUParticles3D = null


func setup(tar_rule: Node, target_level: Node) -> void:
	rule = tar_rule
	level_node = target_level
	set_meta("whitebox_preserve", true)
	level_preset = _detect_level_preset(target_level)
	_refresh_exclusion_bounds()
	if level_preset != &"default" and not _vfx_built:
		_build_preset_vfx()
		_vfx_built = true
	sync_visuals(0.0)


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
	_director_elapsed += delta
	_exclusion_refresh_timer += delta
	if not has_valid_exclusion and _exclusion_refresh_timer >= 0.25 and _director_elapsed < 5.0:
		_exclusion_refresh_timer = 0.0
		var prev_valid := has_valid_exclusion
		_refresh_exclusion_bounds()
		if has_valid_exclusion and not prev_valid and level_preset != &"default":
			_rebuild_preset_vfx()
	sync_visuals(delta)


func _exit_tree() -> void:
	_push_global_shader_params(0.0, 0.0, -0.08, 0.0, DEFAULT_EXCLUSION_MIN, DEFAULT_EXCLUSION_MAX)


func _refresh_exclusion_bounds() -> void:
	has_valid_exclusion = false
	var primary: TarExclusionVolume = null
	if rule != null and is_instance_valid(rule) and rule.has_method("get_exclusions"):
		var exs: Array = rule.call("get_exclusions")
		if exs.is_empty() and rule.has_method("discover_scene_nodes"):
			rule.call("discover_scene_nodes")
			exs = rule.call("get_exclusions")
		for ex_raw in exs:
			if not (ex_raw is TarExclusionVolume) or not is_instance_valid(ex_raw):
				continue
			var ex := ex_raw as TarExclusionVolume
			if primary == null:
				primary = ex
			if ex.is_primary_shelter:
				primary = ex
				break

	if primary == null and is_inside_tree():
		for n in get_tree().get_nodes_in_group("tar_exclusion"):
			if n is TarExclusionVolume and is_instance_valid(n):
				var tv := n as TarExclusionVolume
				if primary == null or tv.is_primary_shelter:
					primary = tv
					if tv.is_primary_shelter:
						break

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

	match level_preset:
		&"1-1":
			# 1-1（初期异变）：地面/墙角零星轻微渗迹，卧室庇护所硬裁切为 0，空中 0 粗丝
			effective_seep = clampf(maxf(0.12, rule_seep), 0.0, 1.0)
			effective_progress = clampf(maxf(0.06, rule_p), 0.0, 1.0)
			effective_tar_height = rule_h
			effective_false_calm = rule_calm
		&"1-2":
			# 1-2（中期扩散）：外围墙根/排水缝有机黑油缓慢蔓延，中心测绘厅 100% 干燥洁净
			var time_creep := clampf(_director_elapsed / 240.0, 0.0, 0.14)
			effective_seep = clampf(maxf(0.28 + time_creep, rule_seep), 0.0, 1.0)
			effective_progress = clampf(maxf(0.18 + time_creep * 0.6, rule_p), 0.0, 1.0)
			effective_tar_height = rule_h
			effective_false_calm = rule_calm
		&"1-3":
			# 1-3（末期黑潮爆发）：供电正常期 (blackout_t < 0.05) 仅东侧零星油迹 + 少量微粒；
			# 停电黑潮期从东侧缓慢漫延抬升 (0.01m -> 0.16m)，并随浓度逐步凝聚纤细黑丝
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

			var is_blackout_rising := (blackout_active and blackout_t >= 0.05) or climax_state != 0
			if not is_blackout_rising:
				effective_seep = 0.08
				effective_progress = 0.02
				effective_tar_height = -0.08
				effective_false_calm = 0.0
				_sync_level_3_fx(false, 0.0, 13.8, climax_state, shelter_door_y)
			else:
				# 归一化黑潮进程 (支持 blackout_t 从 0.05s 递进至 14s，或外部以 0.05->1.0 驱动)
				var tide_t := clampf((blackout_t - 0.05) / 14.0, 0.0, 1.0)
				var climax_u := clampf(climax_t / 3.2, 0.0, 1.0) if climax_state == 1 else (1.0 if climax_state >= 2 else 0.0)
				var concentration := maxf(tide_t, climax_u)

				effective_seep = clampf(lerpf(0.28, 0.96, concentration), 0.0, 1.0)
				effective_progress = clampf(lerpf(0.20, 1.0, concentration), 0.0, 1.0)

				# 液面从东侧真实缓慢漫延抬升：0.01m -> 0.16m（深炭黑高光泽粘稠波纹）
				var rise_curve := smoothstep(0.0, 1.0, concentration)
				var liquid_h := lerpf(0.01, 0.16, rise_curve)
				effective_tar_height = liquid_h
				effective_false_calm = rule_calm

				# 东向西有机推进锋面：从东侧排水口 (x=12.6) 缓慢推进至庇护所门外 (shelter_max_x + 0.18)
				var spread_u := smoothstep(0.0, 1.0, clampf(concentration * 1.15, 0.0, 1.0))
				var spread_front_x := lerpf(12.6, active_exclusion_aabb.end.x + 0.18, spread_u)

				# 空气中随黑潮浓度升高才逐渐凝聚纤细黑丝（不瞬间突现）
				var strand_vis := smoothstep(0.08, 0.85, concentration)
				if climax_state >= 1:
					strand_vis = maxf(strand_vis, lerpf(0.75, 1.0, climax_u))
				_sync_level_3_fx(true, strand_vis, spread_front_x, climax_state, shelter_door_y)
		_:
			effective_progress = rule_p
			effective_seep = rule_seep
			effective_tar_height = rule_h
			effective_false_calm = rule_calm

	_push_global_shader_params(
		effective_progress,
		effective_seep,
		effective_tar_height,
		effective_false_calm,
		active_exclusion_aabb.position,
		active_exclusion_aabb.end
	)


func _suppress_legacy_1_3_tar_meshes() -> void:
	# 隐藏 CommissaryBlackoutLevel 旧版粗黑铁管柱与越界穿入庇护所室内的 TarSurgeWave 横条，
	# 统一由 TarVfxDirector 的庇护所严格裁切高黏度焦油液面、外置门框截断壁与柔韧细丝接管。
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
	RenderingServer.global_shader_parameter_set(&"tar_progress", p_progress)
	RenderingServer.global_shader_parameter_set(&"tar_seep_strength", p_seep)
	RenderingServer.global_shader_parameter_set(&"tar_height", p_height)
	RenderingServer.global_shader_parameter_set(&"tar_false_calm", p_false_calm)
	RenderingServer.global_shader_parameter_set(&"tar_exclusion_min", p_ex_min)
	RenderingServer.global_shader_parameter_set(&"tar_exclusion_max", p_ex_max)


func _rebuild_preset_vfx() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_strand_multimesh = null
	_strand_material = null
	_seep_band_root = null
	_liquid_plane = null
	_liquid_material = null
	_cutoff_wall = null
	_cutoff_material = null
	_ambient_particles.clear()
	_blackout_particles.clear()
	_heavy_droplets = null
	_build_preset_vfx()


func _build_preset_vfx() -> void:
	_seep_material = ShaderMaterial.new()
	_seep_material.shader = SEEP_BAND_SHADER
	_seep_material.set_shader_parameter(&"band_opacity", 0.96)
	_seep_material.set_shader_parameter(&"rim_strength", 0.02)
	_seep_material.set_shader_parameter(&"creep_speed", 0.05)
	_seep_material.set_shader_parameter(&"normal_strength", 0.34)
	_seep_material.set_shader_parameter(&"meniscus_strength", 0.54)

	match level_preset:
		&"1-1":
			# 1-1：严禁生成任何空中黑丝！仅地面/墙角 3-6 处有机油渍 + 极少量微小漂浮灰烬/焦油微粒
			_build_seep_patches_for_1_1()
			_build_micro_particles_for_1_1()
		&"1-2":
			# 1-2：中心测绘厅干燥洁净；外围零星有机油渍 + 少量缓慢升腾微粒 + 极远深渊雾中极细微丝 (>18m)
			_build_seep_patches_for_1_2()
			_build_distant_abyss_strands_for_1_2()
			_build_perimeter_micro_particles_1_2()
		&"1-3":
			# 1-3：正常供电期仅东侧排水口/墙角零星油渍与少量微粒；停电后东向西漫延抬升液面 + 逐步凝聚纤细黑丝
			_build_seep_patches_for_1_3()
			_build_strands_for_1_3()
			_build_level_3_liquid_and_cutoff()
			var amb := _build_suspended_micro_particles(
				"TarAmbientMicroParticles_1_3",
				18,
				Vector3(8.5, 1.35, -3.0),
				Vector3(4.2, 1.10, 5.2),
				0.06,
				0.015,
				0.032,
				true
			)
			_ambient_particles.append(amb)
			var rise := _build_suspended_micro_particles(
				"TarBlackoutRisingMicroParticles_1_3",
				30,
				Vector3(5.6, 0.55, -3.0),
				Vector3(6.8, 0.65, 6.2),
				0.26,
				0.016,
				0.034,
				false
			)
			rise.emitting = false
			_blackout_particles.append(rise)
			_build_heavy_droplets(36, Vector3(5.8, 3.55, -3.0), Vector3(6.8, 0.22, 6.2))
			if _heavy_droplets != null:
				_heavy_droplets.emitting = false


func _add_seep_patch(parent: Node3D, patch_name: String, pos: Vector3, size_xz: Vector2, rot_y_deg: float = 0.0) -> void:
	if _is_excluded_xz(pos, 0.20):
		return
	var mi := MeshInstance3D.new()
	mi.name = patch_name
	var pm := PlaneMesh.new()
	pm.size = size_xz
	pm.subdivide_width = 4
	pm.subdivide_depth = 4
	mi.mesh = pm
	mi.material_override = _seep_material
	mi.position = pos
	mi.rotation_degrees.y = rot_y_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("whitebox_preserve", true)
	parent.add_child(mi)


func _build_seep_patches_for_1_1() -> void:
	_seep_band_root = Node3D.new()
	_seep_band_root.name = "TarSeepPatches_1_1"
	_seep_band_root.set_meta("whitebox_preserve", true)
	add_child(_seep_band_root)

	# 1-1（初期异变）：仅 5 处零星有机形态湿润黑油渗迹/小滩污渍（卧室庇护所 [-3.24, 3.24] 严格排除）
	var specs: Array[Array] = [
		["SeepPatch_1_1_CorrN", Vector3(-5.1, 0.012, -1.55), Vector2(0.88, 0.64), 18.0],
		["SeepPatch_1_1_CorrS", Vector3(-6.9, 0.012, 1.52), Vector2(0.96, 0.70), -26.0],
		["SeepPatch_1_1_AbyssEdge", Vector3(-9.8, 0.012, -1.26), Vector2(1.08, 0.68), 9.0],
		["SeepPatch_1_1_ExitCornerN", Vector3(-13.6, 0.012, -1.56), Vector2(0.92, 0.72), -14.0],
		["SeepPatch_1_1_ExitEnd", Vector3(-15.8, 0.012, 0.65), Vector2(0.82, 0.66), 34.0],
	]
	for s in specs:
		_add_seep_patch(_seep_band_root, str(s[0]), s[1] as Vector3, s[2] as Vector2, float(s[3]))


func _build_micro_particles_for_1_1() -> void:
	# 极少量缓慢漂浮的微小暗色灰烬/焦油悬浮微粒 (0.015-0.035m，稀疏漂浮，严格位于走廊/深渊区)
	var p := _build_suspended_micro_particles(
		"TarMicroParticles_1_1",
		20,
		Vector3(-9.8, 1.45, 0.0),
		Vector3(5.6, 1.15, 2.2),
		0.055,
		0.015,
		0.035,
		true
	)
	_ambient_particles.append(p)


func _build_seep_patches_for_1_2() -> void:
	_seep_band_root = Node3D.new()
	_seep_band_root.name = "TarSeepPatches_1_2"
	_seep_band_root.set_meta("whitebox_preserve", true)
	add_child(_seep_band_root)

	# 1-2（中期扩散）：墙根与排水缝边缘零星蔓延的有机高黏度黑油渗迹，中心测绘厅 100% 干燥洁净
	var specs: Array[Array] = [
		# Y = 0.0m 南侧排水沟与外围墙根
		["SeepPatch_1_2_S_W", Vector3(-7.4, 0.014, 12.25), Vector2(1.55, 0.95), 14.0],
		["SeepPatch_1_2_S_E", Vector3(6.8, 0.014, 12.30), Vector2(1.65, 1.02), -19.0],
		["SeepPatch_1_2_OuterE", Vector3(8.55, 0.014, 3.20), Vector2(1.05, 1.48), 8.0],
		["SeepPatch_1_2_OuterW", Vector3(-8.55, 0.014, 1.80), Vector2(1.02, 1.40), -11.0],
		["SeepPatch_1_2_OuterN", Vector3(1.20, 0.014, -8.85), Vector2(1.45, 0.96), 22.0],
		# Y = 1.6m 东西中层夹廊墙根
		["SeepPatch_1_2_EMid", Vector3(12.35, 1.614, 6.45), Vector2(1.05, 1.38), -7.0],
		["SeepPatch_1_2_WMid", Vector3(-12.35, 1.614, 5.40), Vector2(1.08, 1.42), 16.0],
		# Y = 3.4m 北向天桥与外围高架排水缝
		["SeepPatch_1_2_Skywalk", Vector3(2.35, 3.414, -8.75), Vector2(1.02, 1.35), 5.0],
		["SeepPatch_1_2_PerimNW", Vector3(-7.2, 3.414, -12.35), Vector2(1.58, 1.04), -12.0],
		["SeepPatch_1_2_PerimNE", Vector3(7.1, 3.414, -12.35), Vector2(1.52, 0.98), 24.0],
		["SeepPatch_1_2_PerimE", Vector3(12.35, 3.414, -5.60), Vector2(1.05, 1.48), -15.0],
		["SeepPatch_1_2_PerimW", Vector3(-12.35, 3.414, -5.80), Vector2(1.05, 1.44), 19.0],
		# Y = 4.8m 顶层观测冠桥边角
		["SeepPatch_1_2_Crown", Vector3(-1.4, 4.814, -14.25), Vector2(1.38, 0.92), -9.0],
	]
	for s in specs:
		_add_seep_patch(_seep_band_root, str(s[0]), s[1] as Vector3, s[2] as Vector2, float(s[3]))


func _build_seep_patches_for_1_3() -> void:
	_seep_band_root = Node3D.new()
	_seep_band_root.name = "TarSeepPatches_1_3"
	_seep_band_root.set_meta("whitebox_preserve", true)
	add_child(_seep_band_root)

	# 1-3 供电正常期：仅东侧排水口与东侧墙角零星小滩黑油痕迹，保持全屋主体地面干爽
	var specs: Array[Array] = [
		["SeepPatch_1_3_EastDrain_SE", Vector3(12.1, 0.012, 2.85), Vector2(1.25, 0.88), 16.0],
		["SeepPatch_1_3_EastDrain_Mid", Vector3(12.4, 0.012, -2.40), Vector2(1.15, 0.82), -22.0],
		["SeepPatch_1_3_EastDrain_NE", Vector3(11.9, 0.012, -8.55), Vector2(1.30, 0.90), 11.0],
		["SeepPatch_1_3_CornerN", Vector3(6.8, 0.012, -9.35), Vector2(0.95, 0.72), -14.0],
	]
	for s in specs:
		_add_seep_patch(_seep_band_root, str(s[0]), s[1] as Vector3, s[2] as Vector2, float(s[3]))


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
	init_vis: float = 1.0,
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
	init_vis: float = 1.0,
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


func _build_distant_abyss_strands_for_1_2() -> void:
	# 1-2：严禁任何近/中景粗黑丝或直柱！仅在极远处深渊雾气中（距外围路径 > 18m，即距中心半径 34m-44m）
	# 生成少量极细 (< 0.015m)、半透明、低对比度的雾中微丝。
	var rng := RandomNumberGenerator.new()
	rng.seed = 12082026
	var entries: Array[Dictionary] = []
	var hub_center := active_exclusion_aabb.get_center()

	for i in range(16):
		var angle := (float(i) / 16.0) * TAU + rng.randf_range(-0.14, 0.14)
		var radius := rng.randf_range(34.0, 44.0) # 外围走道约 12.4-14.3m -> 距路径 > 19.7m
		var pos := Vector3(hub_center.x + cos(angle) * radius, rng.randf_range(-4.0, 1.5), hub_center.z + sin(angle) * radius)
		entries.append({
			"pos": pos,
			"phase": rng.randf_range(0.0, TAU),
			"height": rng.randf_range(18.0, 32.0),
			"width": rng.randf_range(0.008, 0.013), # 严格 < 0.015m
			"sway": rng.randf_range(0.32, 0.58),
		})

	_spawn_strand_multimesh("DistantAbyssMistStrands_1_2", entries, 0.85, 0.24, 0.07, 1.0, 0.15)


func _build_perimeter_micro_particles_1_2() -> void:
	# 1-2 外围四象限少量缓慢升腾的微小黑油颗粒 (0.016-0.032m)，严格避开中心测绘厅
	var sectors: Array[Array] = [
		["TarMicroParticles_1_2_N", Vector3(0.0, 3.6, -13.0), Vector3(10.5, 0.5, 1.6)],
		["TarMicroParticles_1_2_S", Vector3(0.0, 0.40, 12.6), Vector3(10.5, 0.5, 1.4)],
		["TarMicroParticles_1_2_E", Vector3(12.6, 2.2, -2.0), Vector3(1.4, 1.3, 9.0)],
		["TarMicroParticles_1_2_W", Vector3(-12.6, 2.2, -2.0), Vector3(1.4, 1.3, 9.0)],
	]
	for sec in sectors:
		var p := _build_suspended_micro_particles(
			str(sec[0]),
			10,
			sec[1] as Vector3,
			sec[2] as Vector3,
			0.20,
			0.016,
			0.032,
			false
		)
		_ambient_particles.append(p)


func _build_strands_for_1_3() -> void:
	# 1-3：纤细柔韧、缓慢飘动的黑丝 (直径 <= 0.018m)，供电正常期 visibility_scale = 0.0，
	# 停电黑潮期随浓度升高逐步凝聚；严格遵守 < 1.5m 相机透明淡出与庇护所室内/门洞禁生区。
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
		# 庇护所门洞正前方额外禁生缓冲区（杜绝任何黑丝贴脸或穿入庇护所门洞）
		if x < shelter_max_x + 2.15 and absf(z - shelter_center_z) < 1.45:
			continue
		var pos := Vector3(x, rng.randf_range(-0.04, 0.30), z)
		if _is_excluded_xz(pos, 0.95):
			continue
		entries.append({
			"pos": pos,
			"phase": rng.randf_range(0.0, TAU),
			"height": rng.randf_range(3.1, 4.2),
			"width": rng.randf_range(0.009, 0.017), # 严格 <= 0.018m
			"sway": rng.randf_range(0.16, 0.30),
		})

	# 初始 visibility_scale = 0.0（供电正常期彻底隐藏，停电后随黑潮浓度逐步凝聚）
	_spawn_strand_multimesh("ChiralAirStrands_1_3", entries, 1.05, 0.84, 0.18, 0.0, 0.36)


func _build_level_3_liquid_and_cutoff() -> void:
	# 1. 1-3 高黏度深炭黑焦油液面（从东侧缓慢漫延抬升 0.01m -> 0.16m，非蓝白积水）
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

	# 2. 庇护所门框垂直焦油截断壁：
	#    - 严格位于庇护所东侧外部 (X >= shelter_max_x + 0.24)
	#    - 宽度 1.86m 严格小于门洞净宽 2.10m (绝不刺穿左右墙体)
	#    - 门闭合时自然被门板遮挡并淡出隐藏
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

	for p in _blackout_particles:
		if p != null and is_instance_valid(p):
			p.emitting = blackout_rising
	if _heavy_droplets != null and is_instance_valid(_heavy_droplets):
		_heavy_droplets.emitting = blackout_rising and strand_vis > 0.20

	if _liquid_plane != null and is_instance_valid(_liquid_plane):
		_liquid_plane.visible = blackout_rising and effective_tar_height > 0.004
		_liquid_plane.position.y = effective_tar_height
		if _liquid_material != null:
			_liquid_material.set_shader_parameter(&"spread_front_x", spread_front_x)

	if _cutoff_wall != null and is_instance_valid(_cutoff_wall):
		# 仅当焦油锋面推进到门外附近且门尚未完全闭合时显示截断壁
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


func _build_suspended_micro_particles(
	node_name: String,
	count: int,
	center: Vector3,
	extents: Vector3,
	drift_speed: float,
	min_diam: float,
	max_diam: float,
	gentle_float: bool
) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.position = center
	p.amount = count
	p.lifetime = 6.5 if gentle_float else 4.8
	p.preprocess = 2.0
	p.trail_enabled = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(-extents - Vector3(2.0, 2.0, 2.0), extents * 2.0 + Vector3(4.0, 8.0, 4.0))
	p.set_meta("whitebox_preserve", true)

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = extents
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 75.0 if gentle_float else 18.0
	pmat.gravity = Vector3(0.0, 0.012 if gentle_float else 0.045, 0.0)
	pmat.initial_velocity_min = drift_speed * 0.45
	pmat.initial_velocity_max = drift_speed * 1.15
	pmat.damping_min = 0.08
	pmat.damping_max = 0.18
	var base_diam := clampf((min_diam + max_diam) * 0.5, 0.012, 0.035)
	pmat.scale_min = min_diam / base_diam
	pmat.scale_max = max_diam / base_diam
	p.process_material = pmat

	var speck_mesh := SphereMesh.new()
	speck_mesh.radius = base_diam * 0.5
	speck_mesh.height = base_diam
	speck_mesh.radial_segments = 6
	speck_mesh.rings = 3

	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.010, 0.011, 0.014, 0.88)
	smat.roughness = 0.07
	smat.metallic = 0.02
	smat.clearcoat_enabled = true
	smat.clearcoat = 0.90
	smat.clearcoat_roughness = 0.06
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	speck_mesh.material = smat

	p.draw_pass_1 = speck_mesh
	p.emitting = true
	add_child(p)
	return p


func _build_heavy_droplets(count: int, center: Vector3, extents: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.name = "HeavyTarDroplets"
	p.position = center
	p.amount = count
	p.lifetime = 1.65
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(-extents - Vector3(2.0, 5.0, 2.0), extents * 2.0 + Vector3(4.0, 6.0, 4.0))
	p.set_meta("whitebox_preserve", true)

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = extents
	pmat.direction = Vector3(0.0, -1.0, 0.0)
	pmat.spread = 3.0
	pmat.gravity = Vector3(0.0, -7.2, 0.0)
	pmat.initial_velocity_min = 0.35
	pmat.initial_velocity_max = 1.10
	pmat.scale_min = 0.70
	pmat.scale_max = 1.25
	p.process_material = pmat

	var drop_mesh := CapsuleMesh.new()
	drop_mesh.radius = 0.009
	drop_mesh.height = 0.075
	drop_mesh.radial_segments = 6
	drop_mesh.rings = 2

	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.008, 0.009, 0.012, 1.0)
	dmat.roughness = 0.055
	dmat.metallic = 0.02
	dmat.clearcoat_enabled = true
	dmat.clearcoat = 0.90
	dmat.clearcoat_roughness = 0.06
	drop_mesh.material = dmat

	p.draw_pass_1 = drop_mesh
	p.emitting = true
	add_child(p)
	_heavy_droplets = p

extends Node3D

## 动态拓扑黑焦油平台/机关控制器（Godot 4.8 Forward+ v3 重建版）
## 1. 真实 3D 顶面积水流体表面网格（_puddle_fluid_mesh）：积水厚时使用真实 3D 流体表面建模（带波纹与边缘深度淡出），绝不用平面贴图伪装厚积水
## 2. 倾斜排空无缝交接：3D 顶面流体随倾斜滑向最低边缘 -> 变薄并汇入“3D 弧形带厚度瀑布网格”倾泻 -> 平台表面仅留顺坡拉长粘稠细流与薄湿油膜缓慢风干
## 3. 机关升降纯净从上到下梯度滴落（Top-Down Drying）：当 retain_top_puddle=false 时严格解耦 residual_film，仅由 wet_memory_local_y 统一驱动顶面与四侧面，彻底消灭中段白带！
## 4. 根部 3D 半月板隆起裙边（Meniscus Skirt）+ 底缘 0..1.45m 粘稠拉丝与拉断回弹

const SURFACE_SHADER: Shader = preload("res://gameplay/tar_cycle/shaders/whitebox_tar_surface.gdshader")
const LIQUID_SHADER: Shader = preload("res://gameplay/tar_cycle/shaders/tar_liquid_plane.gdshader")
const CASCADE_SHADER: Shader = preload("res://gameplay/tar_cycle/shaders/tar_cascade_ribbon.gdshader")

@export var target_platform: Node3D
@export var platform_mesh_instance: MeshInstance3D
@export var ripple_sim: Node
@export var splash_system: Node
@export var cascade_shader_override: Shader

@export var perimeter_local_points: Array[Vector3] = []
@export var bottom_local_points: Array[Vector3] = []
@export var auto_generate_sockets_from_mesh: bool = true
@export var perimeter_subdivisions_per_edge: int = 2
@export var fallback_platform_extents: Vector3 = Vector3(2.2, 0.32, 2.2)

@export_range(0.0, 1.0) var current_puddle: float = 0.0
@export var retain_top_puddle: bool = true
@export var drain_rate: float = 0.42
@export var residual_dry_rate: float = 0.16
@export var submersion_refill_rate: float = 2.6
@export var retention_slope_min: float = 0.25
@export var retention_slope_max: float = 0.94
@export var drain_flux_threshold: float = 0.012

@export var cascade_lip_outset: float = 0.14
@export var cascade_ripple_interval: float = 0.08
@export var cascade_splash_interval: float = 0.20
@export var floor_fallback_y: float = 0.0

@export var global_tar_height: float = 0.0
@export var dry_rate: float = 0.24
@export var filament_snap_height: float = 1.45
@export var max_active_filaments: int = 8
@export var filament_base_radius: float = 0.056
@export var rise_velocity_threshold: float = 0.04
@export var contact_ring_interval: float = 0.10

var _platform: Node3D
var _surface_material: ShaderMaterial
var _fx_root: Node3D

# True 3D Fluid Surface Mesh mounted on top of horizontal/tilting platforms
var _puddle_fluid_mesh: MeshInstance3D
var _puddle_fluid_mat: ShaderMaterial

# Full-width 3D volumetric sheet cascade along lowest edge
var _sheet_cascade: MeshInstance3D
var _sheet_cascade_mat: ShaderMaterial
var _sheet_intensity: float = 0.0
var _sheet_fall_progress: float = 0.0
var _sheet_ripple_timer: float = 0.0
var _sheet_splash_timer: float = 0.0

# Root meniscus flared collar when emerging from tar
var _meniscus_skirt: MeshInstance3D
var _meniscus_mat: ShaderMaterial

# Bottom pull-up filaments
var _filament_meshes: Array[MeshInstance3D] = []
var _filament_materials: Array[ShaderMaterial] = []
var _filament_snapped: Array[bool] = []
var _filament_active: Array[bool] = []

var _top_corners_local: Array[Vector3] = []
var _local_aabb: AABB
var _initialized: bool = false
var _prev_center_y: float = 0.0
var _velocity_y: float = 0.0
var _drain_flux: float = 0.0
var _residual_film: float = 0.0
var _wet_local_y: float = -99.0
var _wet_memory_strength: float = 0.0
var _was_touching_tar: bool = false
var _contact_ring_timer: float = 0.0
var _flicker_intensity: float = 1.0


func _ready() -> void:
	_platform = target_platform if target_platform != null else self
	_setup_platform_mesh_and_material()
	_ensure_sockets()
	_build_fx_pools()

	_prev_center_y = _platform.global_position.y
	_residual_film = current_puddle if retain_top_puddle else 0.0
	_initialized = true


func set_global_tar_height(height_y: float) -> void:
	global_tar_height = height_y


func set_surface_puddle(amount: float) -> void:
	current_puddle = clampf(amount, 0.0, 1.0)
	if retain_top_puddle:
		_residual_film = maxf(_residual_film, current_puddle)


func force_submerged_wet_state() -> void:
	_wet_local_y = _local_aabb.end.y + 0.32
	_wet_memory_strength = 1.0
	if retain_top_puddle:
		current_puddle = 1.0
		_residual_film = 1.0
	else:
		current_puddle = 0.0
		_residual_film = 0.0


func set_flicker_intensity(val: float) -> void:
	_flicker_intensity = clampf(val, 0.05, 1.5)


func get_surface_material() -> ShaderMaterial:
	return _surface_material


func get_drain_flux() -> float:
	return _drain_flux


func step_controller(delta: float) -> void:
	if not _initialized or delta <= 0.00001:
		return

	var platform_xform: Transform3D = _platform.global_transform
	var center_y: float = platform_xform.origin.y
	_velocity_y = (center_y - _prev_center_y) / delta
	_prev_center_y = center_y

	var world_bounds: Vector2 = _compute_world_y_bounds(platform_xform)
	var lowest_y: float = world_bounds.x
	var highest_y: float = world_bounds.y

	_update_dual_layer_drainage(delta, platform_xform, highest_y)
	_update_3d_top_fluid_mesh(platform_xform)
	_update_sheet_edge_cascade(delta, platform_xform)
	_update_wet_memory_and_meniscus(delta, platform_xform, lowest_y, highest_y)
	_update_pull_up_filaments(platform_xform, lowest_y)
	_push_surface_shader_params()


func _update_dual_layer_drainage(delta: float, platform_xform: Transform3D, highest_y: float) -> void:
	if not retain_top_puddle:
		current_puddle = 0.0
		_residual_film = 0.0
		_drain_flux = 0.0
		return

	var local_up: Vector3 = platform_xform.basis.y.normalized()
	var up_dot: float = clampf(local_up.dot(Vector3.UP), 0.0, 1.0)
	var max_retention: float = smoothstep(retention_slope_min, retention_slope_max, up_dot)

	if highest_y <= global_tar_height + 0.02:
		current_puddle = minf(1.0, current_puddle + submersion_refill_rate * delta)
		_residual_film = 1.0
		_drain_flux = 0.0
		return

	var prev_puddle: float = current_puddle
	if current_puddle > max_retention:
		var excess: float = current_puddle - max_retention
		var effective_rate: float = drain_rate * clampf(0.45 + excess * 1.25, 0.45, 1.45)
		current_puddle = maxf(max_retention, current_puddle - effective_rate * delta)

	_drain_flux = maxf(0.0, (prev_puddle - current_puddle) / delta)

	# Layer 2: Anisotropic downhill viscous rivulets & damp sheen slowly dry over 4-5s
	if current_puddle > 0.12 or _drain_flux > 0.02:
		_residual_film = maxf(_residual_film, clampf(0.84 + current_puddle * 0.16, 0.0, 1.0))
	else:
		_residual_film = maxf(0.0, _residual_film - residual_dry_rate * delta)


func _update_3d_top_fluid_mesh(platform_xform: Transform3D) -> void:
	if _puddle_fluid_mesh == null:
		return
	if not retain_top_puddle or current_puddle <= 0.035:
		_puddle_fluid_mesh.visible = false
		return

	_puddle_fluid_mesh.visible = true
	var p: float = clampf(current_puddle, 0.0, 1.0)
	var top_y: float = _local_aabb.end.y
	# Smooth low-profile viscous fluid sheet (2.2cm when full -> 0.5cm as it thins out) so it blends naturally with edges instead of looking like a thick cookie disc
	var thickness_y: float = lerpf(0.005, 0.022, smoothstep(0.035, 0.85, p))

	# Slide & stretch the 3D fluid sheet all the way to the lowest pouring edge as the platform tilts,
	# eliminating any dry gap between the 3D puddle and the edge cascade!
	var local_gravity: Vector3 = platform_xform.basis.inverse() * Vector3.DOWN
	var slide_xz := Vector2(local_gravity.x, local_gravity.z)
	var tilt_mag: float = clampf(slide_xz.length(), 0.0, 1.0)
	var slide_dir := slide_xz.normalized() if tilt_mag > 0.01 else Vector2.ZERO
	var slide_fac: float = smoothstep(0.06, 0.65, tilt_mag)

	var base_shrink: float = lerpf(0.62, 0.99, smoothstep(0.04, 0.72, p))
	# When tilting, elongate slightly toward the lip and translate flush to the pouring edge
	var sx: float = base_shrink * (1.0 + absf(slide_dir.x) * slide_fac * 0.10)
	var sz: float = base_shrink * (1.0 + absf(slide_dir.y) * slide_fac * 0.10)
	var half_x: float = _local_aabb.size.x * 0.5
	var half_z: float = _local_aabb.size.z * 0.5
	var max_shift_x: float = maxf(0.0, half_x - (half_x * 0.96 * sx)) + slide_fac * 0.16
	var max_shift_z: float = maxf(0.0, half_z - (half_z * 0.96 * sz)) + slide_fac * 0.16

	_puddle_fluid_mesh.position = Vector3(
		clampf(slide_dir.x * max_shift_x * slide_fac, -half_x * 0.30, half_x * 0.30),
		top_y + 0.002,
		clampf(slide_dir.y * max_shift_z * slide_fac, -half_z * 0.30, half_z * 0.30)
	)
	_puddle_fluid_mesh.scale = Vector3(minf(sx, 1.06), thickness_y, minf(sz, 1.06))

	_puddle_fluid_mat.set_shader_parameter(&"plane_opacity", smoothstep(0.035, 0.22, p))
	_puddle_fluid_mat.set_shader_parameter(&"wave_amplitude", lerpf(0.003, 0.009, p))
	_puddle_fluid_mat.set_shader_parameter(&"ocean_swell_strength", lerpf(0.08, 0.26, p + _drain_flux * 0.45))
	_puddle_fluid_mat.set_shader_parameter(&"flicker_intensity", _flicker_intensity)


func _update_sheet_edge_cascade(delta: float, platform_xform: Transform3D) -> void:
	var has_active_drain: bool = retain_top_puddle and _drain_flux > drain_flux_threshold and current_puddle > 0.005
	var landing_y: float = maxf(global_tar_height, floor_fallback_y)

	if has_active_drain and _top_corners_local.size() == 4:
		var best_edge_idx: int = 0
		var best_avg_y: float = INF
		var wc: Array[Vector3] = []
		for c: Vector3 in _top_corners_local:
			wc.append(platform_xform * c)

		for e: int in range(4):
			var p0: Vector3 = wc[e]
			var p1: Vector3 = wc[(e + 1) % 4]
			var avg_y: float = (p0.y + p1.y) * 0.5
			if avg_y < best_avg_y:
				best_avg_y = avg_y
				best_edge_idx = e

		var edge_a: Vector3 = wc[best_edge_idx]
		var edge_b: Vector3 = wc[(best_edge_idx + 1) % 4]
		var mid_pt: Vector3 = (edge_a + edge_b) * 0.5
		var drop_h: float = maxf(0.0, mid_pt.y - landing_y)

		if drop_h > 0.06:
			var edge_vec: Vector3 = edge_b - edge_a
			var edge_horiz := Vector3(edge_vec.x, 0.0, edge_vec.z)
			var edge_len: float = maxf(edge_horiz.length(), 0.35)
			var right_dir: Vector3 = edge_horiz.normalized() if edge_horiz.length_squared() > 0.0001 else Vector3.RIGHT

			var outward: Vector3 = mid_pt - platform_xform.origin
			outward.y = 0.0
			outward = outward.normalized() if outward.length_squared() > 0.0001 else Vector3.FORWARD
			var fwd_dir: Vector3 = right_dir.cross(Vector3.UP).normalized()
			if fwd_dir.dot(outward) < 0.0:
				fwd_dir = -fwd_dir

			var norm_flux: float = clampf(_drain_flux / maxf(drain_rate, 0.01), 0.0, 1.4)
			var streak_fac: float = smoothstep(0.0, 0.22, current_puddle)
			_sheet_intensity = lerpf(_sheet_intensity, clampf(norm_flux, 0.0, 1.0), minf(1.0, delta * 9.0))
			_sheet_fall_progress = minf(1.0, _sheet_fall_progress + delta * 2.25)

			var sheet_width: float = edge_len * lerpf(0.38, 0.92, clampf(streak_fac * 0.65 + _sheet_intensity * 0.45, 0.0, 1.0))
			var plunged_drop_h: float = drop_h + 0.34
			_sheet_cascade.visible = true
			_sheet_cascade.global_transform = Transform3D(
				Basis(right_dir * sheet_width, Vector3.UP * plunged_drop_h, fwd_dir),
				mid_pt + fwd_dir * 0.04
			)
			_sheet_cascade_mat.set_shader_parameter(&"flow_intensity", _sheet_intensity)
			_sheet_cascade_mat.set_shader_parameter(&"fall_progress", _sheet_fall_progress)
			_sheet_cascade_mat.set_shader_parameter(&"streak_thinning", (1.0 - streak_fac) * 0.78)
			_sheet_cascade_mat.set_shader_parameter(&"drop_height", plunged_drop_h)
			_sheet_cascade_mat.set_shader_parameter(&"flicker_intensity", _flicker_intensity)

			if _sheet_fall_progress > 0.68:
				_sheet_ripple_timer -= delta
				if _sheet_ripple_timer <= 0.0:
					_sheet_ripple_timer = cascade_ripple_interval * 0.72
					for s: float in [-0.38, -0.13, 0.13, 0.38]:
						var lp: Vector3 = Vector3(mid_pt.x, landing_y, mid_pt.z) + right_dir * (s * sheet_width) + fwd_dir * (cascade_lip_outset + 0.06)
						_emit_ripple_impulse(lp, lerpf(0.28, 0.46, _sheet_intensity), 0.72 * _sheet_intensity)

				_sheet_splash_timer -= delta
				if _sheet_splash_timer <= 0.0:
					_sheet_splash_timer = cascade_splash_interval * lerpf(0.85, 0.48, _sheet_intensity)
					for _k: int in range(2):
						var r_off: float = randf_range(-0.42, 0.42) * sheet_width
						var sp: Vector3 = Vector3(mid_pt.x, landing_y, mid_pt.z) + right_dir * r_off + fwd_dir * (cascade_lip_outset + randf_range(0.02, 0.14))
						_emit_polymer_rebound(sp, 0.85 + 0.60 * _sheet_intensity)
			return

	_sheet_intensity = maxf(0.0, _sheet_intensity - delta * 2.2)
	if _sheet_intensity <= 0.01:
		_sheet_cascade.visible = false
		_sheet_fall_progress = 0.0
	else:
		_sheet_cascade_mat.set_shader_parameter(&"flow_intensity", _sheet_intensity)
		_sheet_cascade_mat.set_shader_parameter(&"fall_progress", _sheet_fall_progress)
		_sheet_cascade_mat.set_shader_parameter(&"streak_thinning", 0.92)


func _update_wet_memory_and_meniscus(
	delta: float,
	platform_xform: Transform3D,
	lowest_y: float,
	highest_y: float
) -> void:
	var is_submerged_any: bool = lowest_y < global_tar_height
	var is_crossing_surface: bool = lowest_y < global_tar_height and highest_y > global_tar_height

	if is_submerged_any:
		var local_water_y: float = platform_xform.affine_inverse().basis.y.dot(Vector3(0.0, global_tar_height - platform_xform.origin.y, 0.0))
		if highest_y <= global_tar_height + 0.06:
			_wet_local_y = _local_aabb.end.y + 0.32
		else:
			_wet_local_y = maxf(_wet_local_y, clampf(local_water_y + 0.20, _local_aabb.position.y, _local_aabb.end.y + 0.32))
		_wet_memory_strength = 1.0
	else:
		# Clean monotonic Top-Down Drying from top of cube down to bottom
		if _wet_local_y > _local_aabb.position.y - 0.25:
			_wet_local_y -= dry_rate * delta
		else:
			_wet_memory_strength = maxf(0.0, _wet_memory_strength - dry_rate * 0.55 * delta)

	# Flared 3D Root Meniscus Skirt when vertical rising mechanism crosses the tar surface
	var meniscus_active: bool = (not retain_top_puddle) and (lowest_y < global_tar_height + 0.42) and (highest_y > global_tar_height - 0.08)
	if meniscus_active:
		var lift_boost: float = clampf(_velocity_y * 0.45, 0.0, 0.26)
		var collar_h: float = clampf(0.16 + lift_boost, 0.14, 0.42) * smoothstep(0.42, 0.0, maxf(0.0, lowest_y - global_tar_height))
		if collar_h > 0.02:
			_meniscus_skirt.visible = true
			_meniscus_skirt.global_transform = Transform3D(
				Basis(
					Vector3(_local_aabb.size.x * 1.02, 0.0, 0.0),
					Vector3(0.0, collar_h, 0.0),
					Vector3(0.0, 0.0, _local_aabb.size.z * 1.02)
				),
				Vector3(platform_xform.origin.x, global_tar_height - 0.02, platform_xform.origin.z)
			)
			_meniscus_mat.set_shader_parameter(&"flow_intensity", clampf(0.85 + lift_boost, 0.0, 1.0))
			_meniscus_mat.set_shader_parameter(&"flicker_intensity", _flicker_intensity)
		else:
			_meniscus_skirt.visible = false
	else:
		_meniscus_skirt.visible = false

	_contact_ring_timer = maxf(0.0, _contact_ring_timer - delta)
	var entry_or_exit: bool = is_submerged_any != _was_touching_tar
	var moving_across: bool = is_crossing_surface and absf(_velocity_y) > 0.03 and _contact_ring_timer <= 0.0
	if entry_or_exit or moving_across:
		_contact_ring_timer = contact_ring_interval
		var spd_f: float = clampf(absf(_velocity_y) * 0.9, 0.4, 1.45)
		_emit_footprint_contact_ring(platform_xform, (0.78 if entry_or_exit else 0.46) * spd_f)

	_was_touching_tar = is_submerged_any


func _update_pull_up_filaments(platform_xform: Transform3D, lowest_y: float) -> void:
	if bottom_local_points.is_empty():
		return
	var count: int = mini(_filament_meshes.size(), bottom_local_points.size())
	var rising_out: bool = _velocity_y > rise_velocity_threshold

	for i: int in range(count):
		var mesh_inst: MeshInstance3D = _filament_meshes[i]
		var mat: ShaderMaterial = _filament_materials[i]
		var anchor_world: Vector3 = platform_xform * bottom_local_points[i]
		var clearance: float = anchor_world.y - global_tar_height

		if clearance <= 0.02:
			_filament_snapped[i] = false
			_filament_active[i] = false
			mesh_inst.visible = false
			continue
		if _filament_snapped[i]:
			mesh_inst.visible = false
			continue

		var strand_snap_h: float = filament_snap_height * (0.74 + fmod(float(i) * 0.37, 0.42))
		var should_attach: bool = (_filament_active[i] or (rising_out and lowest_y <= global_tar_height + strand_snap_h))
		if should_attach and clearance <= strand_snap_h:
			_filament_active[i] = true
			var stretch_ratio: float = clampf(clearance / maxf(strand_snap_h, 0.01), 0.0, 1.0)
			var neck_radius: float = filament_base_radius * lerpf(1.30, 0.22, stretch_ratio)

			mesh_inst.visible = true
			mesh_inst.global_transform = Transform3D(
				Basis(
					Vector3(neck_radius, 0.0, 0.0),
					Vector3(0.0, clearance, 0.0),
					Vector3(0.0, 0.0, neck_radius)
				),
				anchor_world
			)
			mat.set_shader_parameter(&"flow_intensity", 1.0 - stretch_ratio * 0.55)
			mat.set_shader_parameter(&"streak_thinning", stretch_ratio * 0.85)
			mat.set_shader_parameter(&"drop_height", clearance)
			mat.set_shader_parameter(&"flicker_intensity", _flicker_intensity)
		elif _filament_active[i] and clearance > strand_snap_h:
			_filament_active[i] = false
			_filament_snapped[i] = true
			mesh_inst.visible = false
			var snap_landing := Vector3(anchor_world.x, global_tar_height, anchor_world.z)
			_emit_ripple_impulse(snap_landing, 0.28, 0.52)
			_emit_polymer_rebound(snap_landing, 0.78)
		else:
			mesh_inst.visible = false


func _push_surface_shader_params() -> void:
	if _surface_material == null:
		return
	_surface_material.set_shader_parameter(&"use_dynamic_gravity", retain_top_puddle)
	_surface_material.set_shader_parameter(&"use_vertex_crevice", retain_top_puddle)
	_surface_material.set_shader_parameter(&"surface_puddle_amount", current_puddle if retain_top_puddle else 0.0)
	_surface_material.set_shader_parameter(&"residual_film_amount", _residual_film if retain_top_puddle else 0.0)
	_surface_material.set_shader_parameter(&"wet_memory_local_y", _wet_local_y)
	_surface_material.set_shader_parameter(&"wet_memory_strength", _wet_memory_strength)
	_surface_material.set_shader_parameter(&"tar_height", global_tar_height)
	_surface_material.set_shader_parameter(&"flicker_intensity", _flicker_intensity)


func _emit_footprint_contact_ring(platform_xform: Transform3D, strength: float) -> void:
	# Inject smooth, broad organic ripple impulses only at points actually near the waterline
	# (prevents sharp rectangular grid-ring aliasing in the 2D shallow-water heightfield)
	var ring_points: Array[Vector3] = bottom_local_points if not bottom_local_points.is_empty() else perimeter_local_points
	if ring_points.is_empty():
		_emit_ripple_impulse(Vector3(platform_xform.origin.x, global_tar_height, platform_xform.origin.z), 0.52, strength * 0.45)
		return
	var submerged_sum := Vector3.ZERO
	var submerged_cnt: int = 0
	for pt: Vector3 in ring_points:
		var wp: Vector3 = platform_xform * pt
		if wp.y <= global_tar_height + 0.18:
			submerged_sum += wp
			submerged_cnt += 1
	if submerged_cnt > 0:
		var avg_pt: Vector3 = submerged_sum / float(submerged_cnt)
		_emit_ripple_impulse(Vector3(avg_pt.x, global_tar_height, avg_pt.z), 0.56, clampf(strength * 0.42, 0.12, 0.45))


func _emit_ripple_impulse(world_pos: Vector3, radius_m: float, strength: float) -> void:
	if ripple_sim != null and ripple_sim.has_method("inject_impulse"):
		ripple_sim.call("inject_impulse", world_pos, radius_m, strength)


func _emit_polymer_rebound(world_pos: Vector3, intensity: float) -> void:
	if splash_system != null and splash_system.has_method("spawn_polymer_rebound"):
		splash_system.call("spawn_polymer_rebound", world_pos, intensity)


func _compute_world_y_bounds(platform_xform: Transform3D) -> Vector2:
	var min_y: float = INF
	var max_y: float = -INF
	for pt: Vector3 in perimeter_local_points:
		var wy: float = (platform_xform * pt).y
		min_y = minf(min_y, wy)
		max_y = maxf(max_y, wy)
	for pt: Vector3 in bottom_local_points:
		var wy: float = (platform_xform * pt).y
		min_y = minf(min_y, wy)
		max_y = maxf(max_y, wy)
	if min_y == INF:
		var half_y: float = fallback_platform_extents.y * 0.5
		min_y = platform_xform.origin.y - half_y
		max_y = platform_xform.origin.y + half_y
	return Vector2(min_y, max_y)


func _setup_platform_mesh_and_material() -> void:
	if platform_mesh_instance == null:
		if _platform is MeshInstance3D:
			platform_mesh_instance = _platform as MeshInstance3D
		else:
			for child: Node in _platform.get_children():
				if child is MeshInstance3D:
					platform_mesh_instance = child as MeshInstance3D
					break
	if platform_mesh_instance == null:
		return

	var mat: Material = platform_mesh_instance.material_override
	if mat == null:
		mat = platform_mesh_instance.get_active_material(0)
	if mat is ShaderMaterial:
		_surface_material = (mat as ShaderMaterial).duplicate() as ShaderMaterial
	else:
		_surface_material = ShaderMaterial.new()
		_surface_material.shader = SURFACE_SHADER
	platform_mesh_instance.material_override = _surface_material


func _ensure_sockets() -> void:
	if platform_mesh_instance != null and platform_mesh_instance.mesh != null:
		_local_aabb = platform_mesh_instance.mesh.get_aabb()
	else:
		_local_aabb = AABB(-fallback_platform_extents * 0.5, fallback_platform_extents)

	var p_min: Vector3 = _local_aabb.position
	var p_max: Vector3 = _local_aabb.end
	_top_corners_local = [
		Vector3(p_min.x, p_max.y, p_min.z),
		Vector3(p_max.x, p_max.y, p_min.z),
		Vector3(p_max.x, p_max.y, p_max.z),
		Vector3(p_min.x, p_max.y, p_max.z),
	]

	if not auto_generate_sockets_from_mesh:
		return
	var subdiv: int = maxi(1, perimeter_subdivisions_per_edge)
	if perimeter_local_points.is_empty():
		perimeter_local_points = _sample_rect_perimeter(p_min.x, p_max.x, p_min.z, p_max.z, p_max.y, subdiv)
	if bottom_local_points.is_empty():
		bottom_local_points = _sample_rect_perimeter(p_min.x, p_max.x, p_min.z, p_max.z, p_min.y, subdiv)


func _sample_rect_perimeter(min_x: float, max_x: float, min_z: float, max_z: float, y: float, subdiv: int) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var corners: Array[Vector3] = [
		Vector3(min_x, y, min_z),
		Vector3(max_x, y, min_z),
		Vector3(max_x, y, max_z),
		Vector3(min_x, y, max_z),
	]
	for edge_idx: int in range(4):
		var a: Vector3 = corners[edge_idx]
		var b: Vector3 = corners[(edge_idx + 1) % 4]
		for s: int in range(subdiv):
			pts.append(a.lerp(b, float(s) / float(subdiv)))
	return pts


func _build_fx_pools() -> void:
	# 0. True 3D Top Fluid Surface Mesh (edge-hugging organic viscous sheet child of _platform!)
	if retain_top_puddle:
		_puddle_fluid_mesh = MeshInstance3D.new()
		_puddle_fluid_mesh.name = "TopPuddle3DFluidMesh"
		_puddle_fluid_mesh.mesh = _build_puddle_dome_mesh(_local_aabb.size.x * 0.98, _local_aabb.size.z * 0.98, 24)
		_puddle_fluid_mesh.position = Vector3(0.0, _local_aabb.end.y + 0.002, 0.0)
		_puddle_fluid_mesh.scale = Vector3(1.0, 0.022, 1.0)
		_puddle_fluid_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		_puddle_fluid_mat = ShaderMaterial.new()
		_puddle_fluid_mat.shader = LIQUID_SHADER
		_puddle_fluid_mat.set_shader_parameter(&"use_global_exclusion", false)
		_puddle_fluid_mat.set_shader_parameter(&"exclusion_min", Vector3(-9999, -9999, -9999))
		_puddle_fluid_mat.set_shader_parameter(&"exclusion_max", Vector3(-9998, -9998, -9998))
		_puddle_fluid_mat.set_shader_parameter(&"wave_amplitude", 0.007)
		_puddle_fluid_mat.set_shader_parameter(&"ocean_swell_strength", 0.22)
		_puddle_fluid_mat.set_shader_parameter(&"use_depth_meniscus", true)
		_puddle_fluid_mat.set_shader_parameter(&"depth_fade_distance", 0.055)
		_puddle_fluid_mat.set_shader_parameter(&"emergence_blend", 1.0)
		_puddle_fluid_mat.set_shader_parameter(&"plane_opacity", 1.0)
		_puddle_fluid_mat.set_shader_parameter(&"rain_ripple_strength", 0.36)
		_puddle_fluid_mesh.material_override = _puddle_fluid_mat
		_platform.add_child(_puddle_fluid_mesh)

	_fx_root = Node3D.new()
	_fx_root.name = "TarDynamicFXPool"
	_fx_root.top_level = true
	add_child(_fx_root)

	var shader: Shader = cascade_shader_override if cascade_shader_override != null else CASCADE_SHADER

	# 1. Full-width 3D Volumetric Sheet Cascade
	_sheet_cascade = MeshInstance3D.new()
	_sheet_cascade.name = "FullWidthVolumetricCascade"
	_sheet_cascade.mesh = _build_volumetric_cascade_mesh(16, 20, cascade_lip_outset, 0.055)
	_sheet_cascade.visible = false
	_sheet_cascade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet_cascade_mat = ShaderMaterial.new()
	_sheet_cascade_mat.shader = shader
	_sheet_cascade_mat.set_shader_parameter(&"flow_intensity", 0.0)
	_sheet_cascade_mat.set_shader_parameter(&"fall_progress", 0.0)
	_sheet_cascade_mat.set_shader_parameter(&"streak_scale_x", 8.5)
	_sheet_cascade_mat.set_shader_parameter(&"edge_feather", 0.20)
	_sheet_cascade_mat.set_shader_parameter(&"bulge_amplitude", 0.045)
	_sheet_cascade.material_override = _sheet_cascade_mat
	_fx_root.add_child(_sheet_cascade)

	# 2. Root Meniscus Flared Collar Skirt
	_meniscus_skirt = MeshInstance3D.new()
	_meniscus_skirt.name = "RootMeniscusSkirt"
	_meniscus_skirt.mesh = _build_meniscus_collar_mesh(8)
	_meniscus_skirt.visible = false
	_meniscus_skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_meniscus_mat = ShaderMaterial.new()
	_meniscus_mat.shader = shader
	_meniscus_mat.set_shader_parameter(&"flow_intensity", 0.95)
	_meniscus_mat.set_shader_parameter(&"edge_feather", 0.02)
	_meniscus_mat.set_shader_parameter(&"bottom_feather", 0.12)
	_meniscus_mat.set_shader_parameter(&"sway_amplitude", 0.015)
	_meniscus_mat.set_shader_parameter(&"bulge_amplitude", 0.025)
	_meniscus_skirt.material_override = _meniscus_mat
	_fx_root.add_child(_meniscus_skirt)

	# 3. Bottom Pull-Up Filaments (organic swaying, beaded viscoelastic strands)
	var filament_mesh: ArrayMesh = _build_cross_filament_mesh(14)
	var pool_size: int = mini(max_active_filaments, maxi(1, bottom_local_points.size()))
	for i: int in range(pool_size):
		var inst := MeshInstance3D.new()
		inst.name = "PullUpFilament_%d" % i
		inst.mesh = filament_mesh
		inst.visible = false
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter(&"flow_intensity", 0.95)
		mat.set_shader_parameter(&"sway_amplitude", 0.14 + fmod(float(i) * 0.03, 0.08))
		mat.set_shader_parameter(&"bulge_amplitude", 0.11)
		mat.set_shader_parameter(&"bulge_frequency", 5.2 + fmod(float(i) * 1.1, 3.0))
		mat.set_shader_parameter(&"edge_feather", 0.14)
		inst.material_override = mat
		_fx_root.add_child(inst)
		_filament_meshes.append(inst)
		_filament_materials.append(mat)
		_filament_snapped.append(false)
		_filament_active.append(false)


func _build_puddle_dome_mesh(size_x: float, size_z: float, subdiv: int) -> ArrayMesh:
	# Rounded-contour 3D viscous puddle dome whose rim touches y=0 flush with the slab
	# and domes smoothly to y=1.0 in the interior (scaled by thickness_y)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var stride: int = subdiv + 1
	var hx: float = size_x * 0.5
	var hz: float = size_z * 0.5

	for r: int in range(subdiv + 1):
		var vz: float = float(r) / float(subdiv)
		var nz: float = vz * 2.0 - 1.0
		for c: int in range(subdiv + 1):
			var ux: float = float(c) / float(subdiv)
			var nx: float = ux * 2.0 - 1.0
			# Organic edge-hugging superellipse (p=4.6) + asymmetric lobes so the pooled sheet hugs platform borders/corners instead of forming a circular cookie disc
			var ang: float = atan2(nz, nx)
			var edge_wobble: float = 0.90 + 0.09 * sin(ang * 2.0 + 0.55) + 0.06 * cos(ang * 3.0 - 1.1) + 0.04 * sin(ang * 5.0 + 0.3)
			var r_super: float = pow(pow(absf(nx), 4.6) + pow(absf(nz), 4.6), 1.0 / 4.6)
			var radial: float = r_super / maxf(edge_wobble, 0.5)
			var clamped_scale: float = minf(1.0, 1.0 / maxf(radial, 1.0))
			var px: float = nx * clamped_scale * hx
			var pz: float = nz * clamped_scale * hz
			# Ultra-smooth feathered rim profile so the edge melts seamlessly into the wet platform surface
			var t_rim: float = clampf(1.0 - radial, 0.0, 1.0)
			var py: float = smoothstep(0.0, 0.45, t_rim)
			verts.append(Vector3(px, py, pz))
			var tilt_mag: float = (1.0 - py) * 0.38
			norms.append(Vector3(nx * tilt_mag, 1.0, nz * tilt_mag).normalized())
			uvs.append(Vector2(ux, vz))

	for r: int in range(subdiv):
		for c: int in range(subdiv):
			var i0: int = r * stride + c
			var i1: int = i0 + 1
			var i2: int = i0 + stride
			var i3: int = i2 + 1
			indices.append_array([i0, i1, i2, i1, i3, i2])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _build_volumetric_cascade_mesh(cols: int, rows: int, lip_outset: float, thickness: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var stride: int = cols + 1
	var face_verts: int = (rows + 1) * stride

	for side: int in range(2):
		var sign_z: float = 1.0 if side == 0 else -1.0
		for r: int in range(rows + 1):
			var v: float = float(r) / float(rows)
			var y: float = -v
			var z_arc: float = sin(minf(v * 2.2, 1.0) * PI * 0.5) * lip_outset
			var half_t: float = thickness * lerpf(1.0, 0.32, v) * 0.5
			for c: int in range(cols + 1):
				var u: float = float(c) / float(cols)
				var x: float = u - 0.5
				var edge_pinch: float = sin(u * PI)
				var z_off: float = z_arc + sign_z * half_t * (0.22 + 0.78 * edge_pinch)
				verts.append(Vector3(x, y, z_off))
				norms.append(Vector3((u - 0.5) * 0.35, 0.15 * (1.0 - v), sign_z).normalized())
				uvs.append(Vector2(u, v))

	for r: int in range(rows):
		for c: int in range(cols):
			var f0: int = r * stride + c
			var f1: int = f0 + 1
			var f2: int = f0 + stride
			var f3: int = f2 + 1
			indices.append_array([f0, f2, f1, f1, f2, f3])
			var b0: int = face_verts + f0
			var b1: int = face_verts + f1
			var b2: int = face_verts + f2
			var b3: int = face_verts + f3
			indices.append_array([b0, b1, b2, b1, b3, b2])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _build_meniscus_collar_mesh(rows: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var corners: Array[Vector2] = [
		Vector2(-0.5, -0.5),
		Vector2(0.5, -0.5),
		Vector2(0.5, 0.5),
		Vector2(-0.5, 0.5),
	]
	var face_norms: Array[Vector3] = [
		Vector3(0.0, 0.4, -0.9).normalized(),
		Vector3(0.9, 0.4, 0.0).normalized(),
		Vector3(0.0, 0.4, 0.9).normalized(),
		Vector3(-0.9, 0.4, 0.0).normalized(),
	]

	for side: int in range(4):
		var c0: Vector2 = corners[side]
		var c1: Vector2 = corners[(side + 1) % 4]
		var fn: Vector3 = face_norms[side]
		var base_idx: int = verts.size()
		for r: int in range(rows + 1):
			var v: float = float(r) / float(rows)
			var y: float = 1.0 - v
			var flare: float = 1.02 + pow(v, 2.2) * 0.34
			verts.append(Vector3(c0.x * flare, y, c0.y * flare))
			verts.append(Vector3(c1.x * flare, y, c1.y * flare))
			norms.append(fn)
			norms.append(fn)
			uvs.append(Vector2(0.15, v))
			uvs.append(Vector2(0.85, v))
		for r: int in range(rows):
			var i0: int = base_idx + r * 2
			var i1: int = i0 + 1
			var i2: int = i0 + 2
			var i3: int = i2 + 1
			indices.append_array([i0, i2, i1, i1, i2, i3])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func _build_cross_filament_mesh(rows: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var planes: Array[Vector3] = [Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0)]
	var plane_normals: Array[Vector3] = [Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0)]

	for p: int in range(2):
		var base_idx: int = verts.size()
		var axis: Vector3 = planes[p]
		var nrm: Vector3 = plane_normals[p]
		for r: int in range(rows + 1):
			var v: float = float(r) / float(rows)
			var y: float = -v
			var pinch: float = 0.32 + 0.68 * pow(absf(v * 2.0 - 1.0), 1.55)
			verts.append(-axis * pinch + Vector3(0.0, y, 0.0))
			verts.append(axis * pinch + Vector3(0.0, y, 0.0))
			norms.append(nrm)
			norms.append(nrm)
			uvs.append(Vector2(0.0, v))
			uvs.append(Vector2(1.0, v))
		for r: int in range(rows):
			var i0: int = base_idx + r * 2
			var i1: int = i0 + 1
			var i2: int = i0 + 2
			var i3: int = i2 + 1
			indices.append_array([i0, i2, i1, i1, i2, i3])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


static func build_vertex_colored_box(size: Vector3, crevice_border: float = 0.25) -> ArrayMesh:
	var bm := BoxMesh.new()
	bm.size = size
	bm.subdivide_width = 8
	bm.subdivide_height = 6
	bm.subdivide_depth = 8
	var arrays := bm.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors := PackedColorArray()
	colors.resize(verts.size())

	var hx: float = maxf(size.x * 0.5, 0.01)
	var hy: float = maxf(size.y * 0.5, 0.01)
	var hz: float = maxf(size.z * 0.5, 0.01)

	for i: int in range(verts.size()):
		var v: Vector3 = verts[i]
		var n: Vector3 = norms[i]
		var dx: float = hx - absf(v.x)
		var dz: float = hz - absf(v.z)
		var dy: float = hy - absf(v.y)
		var edge_dist: float = minf(minf(dx, dz), dy)
		var crevice_r: float = clampf(1.0 - edge_dist / maxf(crevice_border, 0.05), 0.0, 1.0)
		var center_r: float = clampf(1.0 - Vector2(v.x / hx, v.z / hz).length() * 0.72, 0.0, 1.0)
		var depression_g: float = center_r if n.y > 0.5 else 0.0
		colors[i] = Color(crevice_r, depression_g, 0.0, 1.0)

	arrays[Mesh.ARRAY_COLOR] = colors
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

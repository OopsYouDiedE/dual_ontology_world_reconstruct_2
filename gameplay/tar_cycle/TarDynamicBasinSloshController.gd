extends Node3D

## 可移动/可破堤凹陷黑焦油水池房间控制器（Godot 4.8 Forward+ v3 重建版）
## 1. 水平平移惯性晃荡（真实 3D 流体网格 + 弹簧阻尼倾角）
## 2. 侧墙滑开破堤泄洪（真实 3D 弧形带厚度瀑布网格，而非纸片面片）
## 3. 内壁与池底历史最高水位挂泥线（MaxLocalWaterZ）：破堤排空后，低于最高水位的内壁与池底保留鲜明深炭黑挂泥污渍与垂流挂丝，绝不被顶灯洗白

const WHITEBOX_SHADER: Shader = preload("res://gameplay/tar_cycle/shaders/whitebox_tar_surface.gdshader")
const LIQUID_SHADER: Shader = preload("res://gameplay/tar_cycle/shaders/tar_liquid_plane.gdshader")
const CASCADE_SHADER: Shader = preload("res://gameplay/tar_cycle/shaders/tar_cascade_ribbon.gdshader")

@export var basin_size: Vector3 = Vector3(3.4, 1.05, 3.0)
@export var wall_thickness: float = 0.20
@export var local_water_level: float = 0.78
@export var min_water_level: float = 0.16
@export var breach_drain_rate: float = 0.28
@export var slosh_stiffness: float = 16.0
@export var slosh_damping: float = 3.2
@export var max_slosh_rad: float = 0.14

@export var ripple_sim: Node
@export var splash_system: Node

var breach_ratio: float = 0.0
var floor_landing_y: float = 0.0
var _flicker_intensity: float = 1.0
var _max_local_water_level: float = 0.78
var _post_breach_dry: float = 0.0

var _basin_wall_mat: ShaderMaterial
var _basin_liquid: MeshInstance3D
var _basin_liquid_mat: ShaderMaterial
var _breach_wall: MeshInstance3D
var _breach_cascade: MeshInstance3D
var _breach_cascade_mat: ShaderMaterial

var _prev_pos: Vector3 = Vector3.ZERO
var _prev_vel: Vector3 = Vector3.ZERO
var _slosh_angle: Vector2 = Vector2.ZERO
var _slosh_vel: Vector2 = Vector2.ZERO
var _breach_fall_progress: float = 0.0
var _ripple_timer: float = 0.0
var _splash_timer: float = 0.0


func _ready() -> void:
	_max_local_water_level = local_water_level
	_init_basin_wall_material()
	_build_basin_geometry()
	_prev_pos = global_position


func set_breach_ratio(ratio: float) -> void:
	breach_ratio = clampf(ratio, 0.0, 1.0)


func set_floor_landing_y(y_val: float) -> void:
	floor_landing_y = y_val


func set_flicker_intensity(val: float) -> void:
	_flicker_intensity = clampf(val, 0.05, 1.5)


func _init_basin_wall_material() -> void:
	_basin_wall_mat = ShaderMaterial.new()
	_basin_wall_mat.shader = WHITEBOX_SHADER
	_basin_wall_mat.set_shader_parameter(&"whitebox_albedo", Color(0.84, 0.85, 0.87))
	_basin_wall_mat.set_shader_parameter(&"whitebox_roughness", 0.85)
	_basin_wall_mat.set_shader_parameter(&"exclusion_min", Vector3(-9999, -9999, -9999))
	_basin_wall_mat.set_shader_parameter(&"exclusion_max", Vector3(-9998, -9998, -9998))
	_basin_wall_mat.set_shader_parameter(&"use_flow_map", false)
	_basin_wall_mat.set_shader_parameter(&"cycle_progress", 0.0)
	_basin_wall_mat.set_shader_parameter(&"seep_strength", 0.0)
	_basin_wall_mat.set_shader_parameter(&"dry_progress", 0.0)


func _build_basin_geometry() -> void:
	var w: float = basin_size.x
	var h: float = basin_size.y
	var d: float = basin_size.z
	var t: float = wall_thickness

	_add_part("BasinFloor", Vector3(0.0, t * 0.5, 0.0), Vector3(w, t, d))
	_add_part("BasinWallBack", Vector3(0.0, h * 0.5, -d * 0.5 + t * 0.5), Vector3(w, h, t))
	_add_part("BasinWallLeft", Vector3(-w * 0.5 + t * 0.5, h * 0.5, 0.0), Vector3(t, h, d - t * 2.0))
	_add_part("BasinWallRight", Vector3(w * 0.5 - t * 0.5, h * 0.5, 0.0), Vector3(t, h, d - t * 2.0))
	_breach_wall = _add_part("BasinBreachGate", Vector3(0.0, h * 0.5, d * 0.5 - t * 0.5), Vector3(w - t * 2.0, h, t))

	_basin_liquid = MeshInstance3D.new()
	_basin_liquid.name = "BasinLocalTarPlane"
	var pm := PlaneMesh.new()
	pm.size = Vector2(w - t * 2.05, d - t * 2.05)
	pm.subdivide_width = 36
	pm.subdivide_depth = 36
	_basin_liquid.mesh = pm
	_basin_liquid.position = Vector3(0.0, local_water_level, 0.0)
	_basin_liquid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_basin_liquid_mat = ShaderMaterial.new()
	_basin_liquid_mat.shader = LIQUID_SHADER
	_basin_liquid_mat.set_shader_parameter(&"use_global_exclusion", false)
	_basin_liquid_mat.set_shader_parameter(&"exclusion_min", Vector3(-9999, -9999, -9999))
	_basin_liquid_mat.set_shader_parameter(&"exclusion_max", Vector3(-9998, -9998, -9998))
	_basin_liquid_mat.set_shader_parameter(&"ocean_swell_strength", 0.22)
	_basin_liquid_mat.set_shader_parameter(&"wave_amplitude", 0.016)
	_basin_liquid_mat.set_shader_parameter(&"emergence_blend", 1.0)
	_basin_liquid_mat.set_shader_parameter(&"plane_opacity", 1.0)
	_basin_liquid_mat.set_shader_parameter(&"use_depth_meniscus", true)
	_basin_liquid_mat.set_shader_parameter(&"depth_fade_distance", 0.12)
	_basin_liquid.material_override = _basin_liquid_mat
	add_child(_basin_liquid)

	_breach_cascade = MeshInstance3D.new()
	_breach_cascade.name = "FloodGateVolumetricCascade"
	_breach_cascade.mesh = _build_volumetric_cascade_mesh(14, 18, 0.26, 0.065)
	_breach_cascade.visible = false
	_breach_cascade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_breach_cascade_mat = ShaderMaterial.new()
	_breach_cascade_mat.shader = CASCADE_SHADER
	_breach_cascade_mat.set_shader_parameter(&"flow_intensity", 0.0)
	_breach_cascade_mat.set_shader_parameter(&"flow_speed", 2.45)
	_breach_cascade_mat.set_shader_parameter(&"bulge_amplitude", 0.075)
	_breach_cascade_mat.set_shader_parameter(&"streak_scale_x", 6.5)
	_breach_cascade.material_override = _breach_cascade_mat
	add_child(_breach_cascade)


func _add_part(part_name: String, pos: Vector3, size: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _basin_wall_mat
	add_child(mi)
	return mi


func step_basin(delta: float) -> void:
	if delta <= 0.00001:
		return

	var cur_pos: Vector3 = global_position
	var vel: Vector3 = (cur_pos - _prev_pos) / delta
	var accel: Vector3 = (vel - _prev_vel) / delta
	_prev_pos = cur_pos
	_prev_vel = vel

	var target_tilt := Vector2(
		clampf(accel.z * 0.032, -max_slosh_rad, max_slosh_rad),
		clampf(-accel.x * 0.032, -max_slosh_rad, max_slosh_rad)
	)
	var spring_force: Vector2 = (target_tilt - _slosh_angle) * slosh_stiffness - _slosh_vel * slosh_damping
	_slosh_vel += spring_force * delta
	_slosh_angle += _slosh_vel * delta
	var slosh_energy: float = clampf((_slosh_angle.length() + _slosh_vel.length() * 0.25) * 4.5, 0.0, 1.0)

	var gate_slide_x: float = breach_ratio * (basin_size.x - wall_thickness * 1.5)
	_breach_wall.position.x = gate_slide_x

	_max_local_water_level = maxf(_max_local_water_level, local_water_level)

	var drain_flux: float = 0.0
	if breach_ratio > 0.05 and local_water_level > min_water_level:
		var prev_level: float = local_water_level
		var rate: float = breach_drain_rate * smoothstep(0.05, 0.65, breach_ratio)
		local_water_level = maxf(min_water_level, local_water_level - rate * delta)
		drain_flux = (prev_level - local_water_level) / delta
		_post_breach_dry = minf(0.18, _post_breach_dry + delta * 0.04)

	# Push live & historical max waterline into the basin's dedicated interior wall material
	# Restrict staining strictly to the interior cavity so exterior dry walls stay pure whitebox!
	var world_cur_water_y: float = global_position.y + local_water_level
	var world_max_water_y: float = global_position.y + _max_local_water_level
	var half_inner_x: float = basin_size.x * 0.5 - wall_thickness + 0.015
	var half_inner_z: float = basin_size.z * 0.5 - wall_thickness + 0.015
	var inner_min := Vector3(global_position.x - half_inner_x, global_position.y + wall_thickness - 0.015, global_position.z - half_inner_z)
	var inner_max := Vector3(global_position.x + half_inner_x, global_position.y + basin_size.y + 0.08, global_position.z + half_inner_z - 0.03)
	_basin_wall_mat.set_shader_parameter(&"use_interior_bounds", true)
	_basin_wall_mat.set_shader_parameter(&"interior_min", inner_min)
	_basin_wall_mat.set_shader_parameter(&"interior_max", inner_max)
	_basin_wall_mat.set_shader_parameter(&"tar_height", world_cur_water_y)
	_basin_wall_mat.set_shader_parameter(&"tar_max_height", world_max_water_y)
	_basin_wall_mat.set_shader_parameter(&"dry_progress", _post_breach_dry)
	_basin_wall_mat.set_shader_parameter(&"flicker_intensity", _flicker_intensity)

	# Hide 3D liquid surface smoothly once drained below floor top (0.20m)
	var floor_top_y: float = wall_thickness
	_basin_liquid.visible = local_water_level > floor_top_y - 0.01
	_basin_liquid.position.y = maxf(local_water_level, floor_top_y + 0.005)
	_basin_liquid.rotation = Vector3(_slosh_angle.x, 0.0, _slosh_angle.y)
	_basin_liquid_mat.set_shader_parameter(&"ocean_swell_strength", lerpf(0.18, 0.72, slosh_energy))
	_basin_liquid_mat.set_shader_parameter(&"wave_amplitude", lerpf(0.014, 0.036, slosh_energy))
	_basin_liquid_mat.set_shader_parameter(&"flicker_intensity", _flicker_intensity)

	var flow_strength: float = clampf(drain_flux / maxf(breach_drain_rate, 0.01), 0.0, 1.0)
	if flow_strength > 0.02:
		_breach_fall_progress = minf(1.0, _breach_fall_progress + delta * 2.35)
		var inner_w: float = basin_size.x - wall_thickness * 2.0
		var lip_local := Vector3(
			-inner_w * 0.5 + inner_w * minf(breach_ratio, 1.0) * 0.5,
			maxf(local_water_level, floor_top_y + 0.02),
			basin_size.z * 0.5 - wall_thickness * 0.25
		)
		var lip_world: Vector3 = to_global(lip_local)
		var drop_h: float = maxf(0.15, lip_world.y - floor_landing_y)
		var plunged_drop_h: float = drop_h + 0.34
		var opening_w: float = maxf(0.45, inner_w * clampf(breach_ratio, 0.20, 0.96))

		_breach_cascade.visible = true
		_breach_cascade.position = lip_local
		_breach_cascade.scale = Vector3(opening_w, plunged_drop_h, 1.0)
		_breach_cascade_mat.set_shader_parameter(&"flow_intensity", flow_strength)
		_breach_cascade_mat.set_shader_parameter(&"fall_progress", _breach_fall_progress)
		_breach_cascade_mat.set_shader_parameter(&"streak_scale_x", 8.0)
		_breach_cascade_mat.set_shader_parameter(&"streak_thinning", 1.0 - smoothstep(min_water_level, min_water_level + 0.14, local_water_level))
		_breach_cascade_mat.set_shader_parameter(&"drop_height", plunged_drop_h)
		_breach_cascade_mat.set_shader_parameter(&"flicker_intensity", _flicker_intensity)

		if _breach_fall_progress > 0.68:
			var landing_world := Vector3(lip_world.x, floor_landing_y, lip_world.z + 0.26)
			_ripple_timer -= delta
			if _ripple_timer <= 0.0 and ripple_sim != null and ripple_sim.has_method("inject_impulse"):
				_ripple_timer = 0.055
				for s: float in [-0.35, 0.0, 0.35]:
					ripple_sim.call("inject_impulse", landing_world + Vector3(s * opening_w, 0.0, 0.0), 0.45, 0.82 * flow_strength)
			_splash_timer -= delta
			if _splash_timer <= 0.0 and splash_system != null and splash_system.has_method("spawn_polymer_rebound"):
				_splash_timer = 0.105
				for _k: int in range(2):
					splash_system.call("spawn_polymer_rebound", landing_world + Vector3(randf_range(-0.45, 0.45) * opening_w, 0.0, randf_range(-0.14, 0.22)), 1.05 * flow_strength)
	else:
		_breach_cascade.visible = false
		_breach_fall_progress = 0.0


func _build_volumetric_cascade_mesh(cols: int, rows: int, lip_outset: float, thickness: float) -> ArrayMesh:
	# 3D parabolic curved fluid sheet with front & back extruded faces (real volumetric thickness!)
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
			var z_arc: float = sin(minf(v * 2.1, 1.0) * PI * 0.5) * lip_outset
			var half_t: float = thickness * lerpf(1.0, 0.35, v) * 0.5
			for c: int in range(cols + 1):
				var u: float = float(c) / float(cols)
				var x: float = u - 0.5
				var edge_pinch: float = sin(u * PI)
				var z_off: float = z_arc + sign_z * half_t * (0.25 + 0.75 * edge_pinch)
				verts.append(Vector3(x, y, z_off))
				norms.append(Vector3((u - 0.5) * 0.35, 0.15 * (1.0 - v), sign_z).normalized())
				uvs.append(Vector2(u, v))

	for r: int in range(rows):
		for c: int in range(cols):
			# Front shell
			var f0: int = r * stride + c
			var f1: int = f0 + 1
			var f2: int = f0 + stride
			var f3: int = f2 + 1
			indices.append_array([f0, f2, f1, f1, f2, f3])
			# Back shell (reversed winding)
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

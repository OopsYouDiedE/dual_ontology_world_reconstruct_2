class_name TarFluidRippleSim
extends Node

## 2D Viscous Shallow-Water / Wave Equation Ping-Pong Heightfield Simulator
## Drives interactive ripples from footsteps, black tar rain, and Worthington rebound jets.
## Also provides CPU-side Gerstner wave height sampling matching tar_liquid_plane.gdshader.

const RIPPLE_SHADER := preload("res://gameplay/tar_cycle/shaders/tar_ripple_sim.gdshader")

@export var sim_resolution: int = 384
@export var world_size_m: float = 18.0
@export var world_center_xz: Vector2 = Vector2(0.0, -8.0)
@export var height_scale_m: float = 0.14
@export var wave_speed_sq: float = 0.095
@export var viscosity_damping: float = 0.958
@export var surface_tension_blur: float = 0.085

var _vp_a: SubViewport
var _vp_b: SubViewport
var _rect_a: ColorRect
var _rect_b: ColorRect
var _mat_a: ShaderMaterial
var _mat_b: ShaderMaterial
var _ping: bool = false
var _initialized_frames: int = 0
var _pending_impulses: Array[Vector4] = []
var _bound_materials: Array[ShaderMaterial] = []


func _ready() -> void:
	_build_viewports()


func _build_viewports() -> void:
	_vp_a = _create_sim_viewport("RippleSimViewportA")
	_vp_b = _create_sim_viewport("RippleSimViewportB")

	_mat_a = _create_sim_material()
	_mat_b = _create_sim_material()

	_rect_a = ColorRect.new()
	_rect_a.size = Vector2(sim_resolution, sim_resolution)
	_rect_a.color = Color(0.5, 0.5, 0.5, 1.0)
	_vp_a.add_child(_rect_a)

	_rect_b = ColorRect.new()
	_rect_b.size = Vector2(sim_resolution, sim_resolution)
	_rect_b.color = Color(0.5, 0.5, 0.5, 1.0)
	_vp_b.add_child(_rect_b)

	_vp_a.render_target_update_mode = SubViewport.UPDATE_ONCE
	_vp_b.render_target_update_mode = SubViewport.UPDATE_ONCE


func _create_sim_viewport(vp_name: String) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = vp_name
	vp.size = Vector2i(sim_resolution, sim_resolution)
	vp.use_hdr_2d = true
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	return vp


func _create_sim_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = RIPPLE_SHADER
	mat.set_shader_parameter(&"wave_speed_sq", wave_speed_sq)
	mat.set_shader_parameter(&"viscosity_damping", viscosity_damping)
	mat.set_shader_parameter(&"surface_tension_blur", surface_tension_blur)
	mat.set_shader_parameter(&"impulse_count", 0)
	return mat


func bind_liquid_material(mat: ShaderMaterial) -> void:
	if mat == null or _bound_materials.has(mat):
		return
	_bound_materials.append(mat)
	mat.set_shader_parameter(&"use_ripple_sim", true)
	mat.set_shader_parameter(&"ripple_tex_size", float(sim_resolution))
	mat.set_shader_parameter(&"ripple_bounds", Vector4(world_center_xz.x, world_center_xz.y, world_size_m, height_scale_m))
	if _vp_a != null:
		mat.set_shader_parameter(&"ripple_tex", _vp_a.get_texture())


func inject_impulse(world_pos: Vector3, radius_m: float = 0.28, strength: float = 0.65) -> void:
	if _pending_impulses.size() >= 16:
		return
	var uv := (Vector2(world_pos.x, world_pos.z) - world_center_xz) / maxf(world_size_m, 0.1) + Vector2(0.5, 0.5)
	if uv.x < 0.02 or uv.x > 0.98 or uv.y < 0.02 or uv.y > 0.98:
		return
	var r_uv := clampf(radius_m / maxf(world_size_m, 0.1), 0.005, 0.12)
	_pending_impulses.append(Vector4(uv.x, uv.y, r_uv, clampf(strength, -1.0, 1.0)))


func _process(_delta: float) -> void:
	step_sim()


func step_sim() -> void:
	if _vp_a == null or _vp_b == null:
		return

	# First 2 frames initialize both buffers to flat neutral 0.5 gray (height = 0.0)
	if _initialized_frames < 2:
		_rect_a.material = null
		_rect_b.material = null
		_vp_a.render_target_update_mode = SubViewport.UPDATE_ONCE
		_vp_b.render_target_update_mode = SubViewport.UPDATE_ONCE
		_initialized_frames += 1
		if _initialized_frames == 2:
			_rect_a.material = _mat_a
			_rect_b.material = _mat_b
		return

	var src_vp := _vp_a if not _ping else _vp_b
	var dst_vp := _vp_b if not _ping else _vp_a
	var dst_mat := _mat_b if not _ping else _mat_a

	dst_mat.set_shader_parameter(&"prev_state", src_vp.get_texture())
	dst_mat.set_shader_parameter(&"wave_speed_sq", wave_speed_sq)
	dst_mat.set_shader_parameter(&"viscosity_damping", viscosity_damping)
	dst_mat.set_shader_parameter(&"surface_tension_blur", surface_tension_blur)

	var count := mini(_pending_impulses.size(), 16)
	var arr: Array[Vector4] = []
	arr.resize(16)
	for i in range(16):
		arr[i] = _pending_impulses[i] if i < count else Vector4.ZERO
	dst_mat.set_shader_parameter(&"impulse_count", count)
	dst_mat.set_shader_parameter(&"impulses", arr)
	_pending_impulses.clear()

	dst_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	src_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

	var out_tex := dst_vp.get_texture()
	for mat in _bound_materials:
		if mat != null and is_instance_valid(mat):
			mat.set_shader_parameter(&"ripple_tex", out_tex)
			mat.set_shader_parameter(&"ripple_bounds", Vector4(world_center_xz.x, world_center_xz.y, world_size_m, height_scale_m))

	_ping = not _ping


static func sample_gerstner_height(world_xz: Vector2, base_y: float, swell_strength: float, time_sec: float) -> float:
	if swell_strength <= 0.005:
		return base_y
	var h := base_y
	# 6 non-orthogonal irrational-wavelength viscous Gerstner waves matching v2 tar_liquid_plane.gdshader
	var waves := [
		[Vector2(0.923, 0.385).normalized(), 0.20 * swell_strength, 9.17, 0.34, 0.37],
		[Vector2(-0.541, 0.841).normalized(), 0.16 * swell_strength, 6.43, 0.37, 2.19],
		[Vector2(0.289, -0.957).normalized(), 0.13 * swell_strength, 4.71, 0.39, 4.83],
		[Vector2(-0.876, -0.482).normalized(), 0.10 * swell_strength, 3.29, 0.41, 1.27],
		[Vector2(0.671, -0.741).normalized(), 0.08 * swell_strength, 2.37, 0.43, 5.61],
		[Vector2(-0.194, 0.981).normalized(), 0.06 * swell_strength, 1.63, 0.45, 3.41],
	]
	for w in waves:
		var dir: Vector2 = w[0]
		var steep: float = w[1]
		var wl: float = w[2]
		var spd: float = w[3]
		var seed: float = w[4]
		var k := TAU / wl
		var c := sqrt(9.8 / k) * spd
		var f := k * (dir.dot(world_xz) - c * time_sec) + seed
		h += (steep / k) * sin(f)
	return h

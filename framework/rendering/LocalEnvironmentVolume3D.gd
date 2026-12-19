@tool
extends Node3D
class_name LocalEnvironmentVolume3D
## UE / Unity PostProcessVolume-style local world-environment override box for Godot 4.
## Place one or more volumes in a level, set `box_size`, `priority`, and `blend_distance`,
## and call `LocalEnvironmentVolume3D.apply_at(get_tree(), world_env, probe_pos, delta)` each frame.
## Works cleanly under both GL Compatibility and Forward+ renderers without global side effects.

const GROUP_NAME := &"local_env_volume"
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")

@export var active := true
@export var priority := 0
## Full box extents (width, height, depth) centered on this node's origin.
@export var box_size := Vector3(6.0, 4.0, 6.0)
## Soft spatial fade distance outside the box (in meters), like UE PostProcessVolume Blend Radius.
@export_range(0.0, 10.0, 0.05) var blend_distance := 0.55
## Temporal smoothing rate when volumes switch on/off (e.g. room lights toggled).
@export_range(0.5, 30.0, 0.5) var blend_speed := 7.0

@export_group("Environment Overrides")
@export var ambient_light_color := Color(0.08, 0.10, 0.14)
@export_range(0.0, 2.0, 0.005) var ambient_light_energy := 0.05
@export var background_color := Color(0.015, 0.018, 0.025)
@export_range(0.2, 2.5, 0.05) var tonemap_exposure := 1.0
@export var fog_enabled := false
@export var fog_light_color := Color(0.0, 0.0, 0.0)
@export_range(0.0, 2.0, 0.05) var fog_light_energy := 0.0
@export_range(0.0, 0.5, 0.005) var fog_density := 0.02
## Scales WhiteboxClay.gdshader grazing fresnel emission (0.0 in pitch-dark rooms prevents grey rim glow).
@export_range(0.0, 0.12, 0.005) var whitebox_fresnel_strength := 0.06


func _enter_tree() -> void:
	add_to_group(GROUP_NAME)


## Returns spatial blend weight in [0.0, 1.0] for a world-space probe position.
func sample_weight(world_pos: Vector3) -> float:
	if not active or not is_inside_tree():
		return 0.0
	var local_p := to_local(world_pos)
	var half := box_size * 0.5
	var dx := maxf(0.0, absf(local_p.x) - half.x)
	var dy := maxf(0.0, absf(local_p.y) - half.y)
	var dz := maxf(0.0, absf(local_p.z) - half.z)
	var dist := Vector3(dx, dy, dz).length()
	if dist <= 0.0001:
		return 1.0
	if blend_distance <= 0.0001 or dist >= blend_distance:
		return 0.0
	var t := 1.0 - (dist / blend_distance)
	return t * t * (3.0 - 2.0 * t)


## Blends all active LocalEnvironmentVolume3D nodes at `probe_pos` (sorted by priority)
## and smoothly drives `world_env.environment` + WhiteboxClay fresnel strength.
static func apply_at(tree: SceneTree, world_env: WorldEnvironment, probe_pos: Vector3, delta: float) -> Dictionary:
	if tree == null or not is_instance_valid(world_env) or world_env.environment == null:
		return {}
	var vols: Array[LocalEnvironmentVolume3D] = []
	for n in tree.get_nodes_in_group(GROUP_NAME):
		if is_instance_valid(n) and n is LocalEnvironmentVolume3D and (n as LocalEnvironmentVolume3D).active:
			vols.append(n as LocalEnvironmentVolume3D)
	if vols.is_empty():
		return {}

	vols.sort_custom(func(a: LocalEnvironmentVolume3D, b: LocalEnvironmentVolume3D) -> bool:
		return a.priority < b.priority
	)

	var env := world_env.environment
	var amb_col := env.ambient_light_color
	var amb_e := env.ambient_light_energy
	var bg_col := env.background_color
	var exp_val := env.tonemap_exposure
	var fog_col := env.fog_light_color
	var fog_e := env.fog_light_energy
	var fog_d := env.fog_density if env.fog_enabled else 0.0
	var fresnel := 0.06
	var spd := 6.0
	var any_hit := false

	for v in vols:
		var w := v.sample_weight(probe_pos)
		if w <= 0.0001:
			continue
		if not any_hit:
			amb_col = v.ambient_light_color
			amb_e = v.ambient_light_energy
			bg_col = v.background_color
			exp_val = v.tonemap_exposure
			fog_col = v.fog_light_color
			fog_e = v.fog_light_energy
			fog_d = v.fog_density if v.fog_enabled else 0.0
			fresnel = v.whitebox_fresnel_strength
			spd = v.blend_speed
			any_hit = true
		else:
			amb_col = amb_col.lerp(v.ambient_light_color, w)
			amb_e = lerpf(amb_e, v.ambient_light_energy, w)
			bg_col = bg_col.lerp(v.background_color, w)
			exp_val = lerpf(exp_val, v.tonemap_exposure, w)
			fog_col = fog_col.lerp(v.fog_light_color, w)
			fog_e = lerpf(fog_e, v.fog_light_energy, w)
			fog_d = lerpf(fog_d, v.fog_density if v.fog_enabled else 0.0, w)
			fresnel = lerpf(fresnel, v.whitebox_fresnel_strength, w)
			spd = maxf(spd, v.blend_speed)

	if not any_hit:
		return {}

	# Ensure local color-based environment overrides are never polluted by a bright procedural sky.
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED

	var alpha := 1.0 if delta <= 0.0 else clampf(1.0 - exp(-spd * delta), 0.0, 1.0)
	env.ambient_light_color = env.ambient_light_color.lerp(amb_col, alpha)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, amb_e, alpha)
	env.background_color = env.background_color.lerp(bg_col, alpha)
	env.tonemap_exposure = lerpf(env.tonemap_exposure, exp_val, alpha)
	var cur_fog_d := env.fog_density if env.fog_enabled else 0.0
	var next_fog_d := lerpf(cur_fog_d, fog_d, alpha)
	env.fog_light_color = env.fog_light_color.lerp(fog_col, alpha)
	env.fog_light_energy = lerpf(env.fog_light_energy, fog_e, alpha)
	env.fog_density = next_fog_d
	env.fog_enabled = next_fog_d > 0.0005

	for role in ["floor", "wall", "ceiling", "door", "interactable", "prop", "character", "character_joint"]:
		var mat := WhiteboxRender.get_cached_material(role)
		if mat is ShaderMaterial:
			var cur_f := float((mat as ShaderMaterial).get_shader_parameter("fresnel_strength"))
			var next_f := lerpf(cur_f, fresnel, alpha)
			if not is_equal_approx(cur_f, next_f):
				(mat as ShaderMaterial).set_shader_parameter("fresnel_strength", next_f)

	return {
		"ambient_light_energy": env.ambient_light_energy,
		"tonemap_exposure": env.tonemap_exposure,
		"fog_density": next_fog_d,
		"fresnel": fresnel,
	}

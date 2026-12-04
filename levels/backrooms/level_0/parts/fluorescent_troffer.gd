@tool
class_name FluorescentTroffer
extends Node3D
## Editable 2x4ft recessed fluorescent troffer controller for Backrooms Level 0.
## Supports editor-time and runtime power switching plus optional ballast flicker.

@export var is_on: bool = true:
	set(value):
		is_on = value
		_apply_light_state(1.0 if is_on else 0.0)

@export var light_energy: float = 1.65:
	set(value):
		light_energy = maxf(value, 0.0)
		_apply_light_state(1.0 if is_on else 0.0)

@export var light_color: Color = Color(1.0, 0.955, 0.81):
	set(value):
		light_color = value
		_apply_light_state(1.0 if is_on else 0.0)

@export var flicker_enabled: bool = false
@export var flicker_speed: float = 11.0
@export var flicker_seed: float = 0.0

var _time: float = 0.0


func _ready() -> void:
	_apply_light_state(1.0 if is_on else 0.0)


func _process(delta: float) -> void:
	if not is_on or not flicker_enabled:
		return
	_time += delta * flicker_speed
	var s := sin(_time * 1.7 + flicker_seed) * 0.5 + sin(_time * 4.3 + flicker_seed * 2.1) * 0.35 + sin(_time * 11.3) * 0.15
	var factor := 1.0
	if s < -0.58:
		factor = 0.12
	elif s < -0.25:
		factor = 0.55
	_apply_light_state(factor)


func set_powered(enabled: bool) -> void:
	is_on = enabled


func toggle() -> void:
	is_on = not is_on


func _apply_light_state(factor: float) -> void:
	var clamped := clampf(factor, 0.0, 1.0)
	var omni := get_node_or_null("TrofferLight") as OmniLight3D
	if omni != null:
		omni.visible = is_on and clamped > 0.01
		omni.light_color = light_color
		omni.light_energy = light_energy * clamped

	var diffuser := get_node_or_null("DiffuserPanel") as MeshInstance3D
	if diffuser != null:
		var mat := _ensure_unique_std_mat(diffuser)
		if mat != null:
			mat.emission_enabled = is_on and clamped > 0.01
			mat.emission = light_color
			mat.emission_energy_multiplier = 1.85 * clamped

	for tube_name in ["TubeLeft", "TubeRight"]:
		var tube := get_node_or_null(tube_name) as MeshInstance3D
		if tube != null:
			var tmat := _ensure_unique_std_mat(tube)
			if tmat != null:
				tmat.emission_enabled = is_on and clamped > 0.01
				tmat.emission = Color(1.0, 0.98, 0.90)
				tmat.emission_energy_multiplier = 3.2 * clamped


func _ensure_unique_std_mat(mesh_node: MeshInstance3D) -> StandardMaterial3D:
	if mesh_node.material_override is StandardMaterial3D:
		return mesh_node.material_override as StandardMaterial3D
	if mesh_node.mesh != null and mesh_node.mesh.get_surface_count() > 0:
		var sm := mesh_node.mesh.surface_get_material(0)
		if sm is StandardMaterial3D:
			var dup := sm.duplicate() as StandardMaterial3D
			mesh_node.material_override = dup
			return dup
	return null

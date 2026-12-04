@tool
class_name CorridorWrithingDriver3D
extends Node3D
## Real-time peristaltic & writhing motion driver for Backrooms Level 1.1 Sectors 4 & 5.
## Drives child rib rings, fractured wall panels, floating debris, and looming silhouettes
## with smooth traveling-wave roll, pitch, heave, and peristaltic scale contraction/expansion.
##
## Physical Safety Invariant:
##   Walkable bridge decks and StaticBody3D colliders are NEVER animated by this driver.
##   Any child containing a StaticBody3D or matching bridge/floor/collider naming is skipped.

@export_range(0.0, 3.0, 0.05) var writhing_intensity: float = 1.0
@export_range(0.1, 4.0, 0.05) var wave_speed: float = 1.15
@export_range(0.04, 1.5, 0.01) var wave_frequency: float = 0.22
@export_range(0.0, 0.6, 0.01) var roll_amplitude_rad: float = 0.14
@export_range(0.0, 0.4, 0.01) var pitch_amplitude_rad: float = 0.08
@export_range(0.0, 0.45, 0.01) var peristaltic_scale_amp: float = 0.14
@export_range(0.0, 0.8, 0.01) var heave_amplitude: float = 0.16
@export var counter_rotate_alternating: bool = false
@export var initial_phase_seconds: float = 0.65
@export var animate_in_editor: bool = true

# Flat arrays for minimal per-frame overhead (zero Dictionary allocation in _process)
var _nodes: Array[Node3D] = []
var _base_pos: PackedVector3Array = PackedVector3Array()
var _base_rot: PackedVector3Array = PackedVector3Array()
var _base_scale: PackedVector3Array = PackedVector3Array()
var _phases: PackedFloat32Array = PackedFloat32Array()
var _signs: PackedFloat32Array = PackedFloat32Array()
var _roles: PackedInt32Array = PackedInt32Array()
# Role enum: 0 = rib/ring, 1 = wall/slab, 2 = debris, 3 = silhouette, 4 = portal_rib

var _elapsed: float = 0.0
var _cached: bool = false


func _ready() -> void:
	_elapsed = initial_phase_seconds
	_rebuild_cache()
	_apply_motion(_elapsed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_CHILD_ORDER_CHANGED and is_inside_tree():
		_cached = false


func _rebuild_cache() -> void:
	_nodes.clear()
	_base_pos.clear()
	_base_rot.clear()
	_base_scale.clear()
	_phases.clear()
	_signs.clear()
	_roles.clear()

	var idx := 0
	for child in get_children():
		if not (child is Node3D):
			continue
		var n := child as Node3D
		if _is_protected_walkable(n):
			continue

		var role := _classify_role(n)
		var base_p := n.position
		var phase := -base_p.z * wave_frequency
		if n.has_meta(&"writhing_phase"):
			phase += float(n.get_meta(&"writhing_phase"))
		var sign_val := 1.0
		if counter_rotate_alternating and (idx % 2 == 1):
			sign_val = -1.0

		_nodes.append(n)
		_base_pos.append(base_p)
		_base_rot.append(n.rotation)
		_base_scale.append(n.scale)
		_phases.append(phase)
		_signs.append(sign_val)
		_roles.append(role)
		idx += 1

	_cached = true


func _is_protected_walkable(node: Node3D) -> bool:
	if node is StaticBody3D:
		return true
	var lower := node.name.to_lower()
	if "bridge" in lower or "walkway" in lower or "collider" in lower or "floor" in lower:
		return true
	for c in node.get_children():
		if c is StaticBody3D:
			return true
	return false


func _classify_role(node: Node3D) -> int:
	if node.has_meta(&"writhing_role"):
		var r := str(node.get_meta(&"writhing_role"))
		match r:
			"rib":
				return 0
			"wall":
				return 1
			"debris":
				return 2
			"silhouette":
				return 3
			"portal_rib":
				return 4
	var lower := node.name.to_lower()
	if "portalrib" in lower or "portal_rib" in lower:
		return 4
	if "rib" in lower or "ring" in lower:
		return 0
	if "silhouette" in lower or "gazer" in lower or "monolith" in lower:
		return 3
	if "debris" in lower or "shard" in lower or "chunk" in lower:
		return 2
	return 1


func _process(delta: float) -> void:
	if Engine.is_editor_hint() and not animate_in_editor:
		return
	if not _cached:
		_rebuild_cache()
	_elapsed += delta
	_apply_motion(_elapsed)


func _apply_motion(t: float) -> void:
	var count := _nodes.size()
	if count == 0 or writhing_intensity <= 0.0001:
		return

	var wt := t * wave_speed
	var inten := writhing_intensity

	for i in count:
		var node := _nodes[i]
		if not is_instance_valid(node):
			continue

		var phase := _phases[i]
		var sgn := _signs[i]
		var role := _roles[i]
		var bp := _base_pos[i]
		var br := _base_rot[i]
		var bs := _base_scale[i]

		var w_primary := sin(phase - wt)
		var w_secondary := cos(phase * 1.63 - wt * 1.31)
		var w_gulp := sin(phase * 0.85 - wt * 1.45)

		match role:
			0:
				# Structural rib / crushing bone-ring: roll, pitch, peristaltic squeeze & heave
				var squeeze := 1.0 + w_gulp * peristaltic_scale_amp * inten
				var squeeze_y := 1.0 - w_gulp * (peristaltic_scale_amp * 0.72) * inten
				node.rotation = Vector3(
					br.x + w_secondary * pitch_amplitude_rad * inten,
					br.y + w_primary * (pitch_amplitude_rad * 0.45) * inten * sgn,
					br.z + w_primary * roll_amplitude_rad * inten * sgn
				)
				node.scale = Vector3(bs.x * squeeze, bs.y * squeeze_y, bs.z)
				node.position = Vector3(
					bp.x + w_secondary * heave_amplitude * 0.55 * inten * sgn,
					bp.y + w_primary * heave_amplitude * inten,
					bp.z
				)
			1:
				# Warped torn wall panel / inverted broken frame
				node.rotation = Vector3(
					br.x + w_secondary * (pitch_amplitude_rad * 0.75) * inten,
					br.y + w_primary * (pitch_amplitude_rad * 0.40) * inten,
					br.z + w_primary * (roll_amplitude_rad * 0.70) * inten * sgn
				)
				node.position = Vector3(
					bp.x + w_gulp * heave_amplitude * 0.65 * inten * sgn,
					bp.y + w_secondary * heave_amplitude * 0.85 * inten,
					bp.z
				)
			2:
				# Floating anti-gravity debris: slow eerie bob & tumble
				node.rotation = Vector3(
					br.x + sin(phase + wt * 0.75) * 0.24 * inten,
					br.y + cos(phase * 1.2 - wt * 0.62) * 0.28 * inten,
					br.z + w_primary * 0.22 * inten * sgn
				)
				node.position = Vector3(
					bp.x + w_secondary * heave_amplitude * 0.5 * inten,
					bp.y + sin(phase * 1.1 + wt * 0.88) * heave_amplitude * 1.35 * inten,
					bp.z
				)
			3:
				# Towering abyssal silhouette: subtle predatory lean & slow breathing sway
				node.rotation = Vector3(
					br.x + sin(phase - wt * 0.65) * 0.065 * inten,
					br.y,
					br.z + cos(phase * 0.9 - wt * 0.55) * 0.055 * inten * sgn
				)
				node.position = Vector3(
					bp.x,
					bp.y + sin(phase - wt * 0.7) * heave_amplitude * 0.45 * inten,
					bp.z
				)
			4:
				# Terminal portal halo ribs: violent counter-twisting peristaltic contraction
				var halo_sq := 1.0 + sin(phase - wt * 1.65) * (peristaltic_scale_amp * 1.15) * inten
				node.rotation = Vector3(
					br.x + w_secondary * (pitch_amplitude_rad * 0.85) * inten,
					br.y,
					br.z + w_primary * (roll_amplitude_rad * 1.25) * inten * sgn
				)
				node.scale = Vector3(bs.x * halo_sq, bs.y * (2.0 - halo_sq), bs.z)
				node.position = bp

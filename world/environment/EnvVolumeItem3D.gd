@tool
class_name EnvVolumeItem3D
extends Marker3D
## Volume class of a movable item (P-03): put it under any furniture or prop that can be
## picked up. small = 1 unit (one hand) · medium = 2 units (two hands) · large = 3 units (heavy).
## Compatible with both legacy EnvAnchorZone3D and World-OS VolumeConservationRule (P-03).

const GROUP := &"env_volume_item"

@export_enum("small", "medium", "large") var volume_class := "small"
@export_range(1, 5, 1) var tribute_value := 1

func _enter_tree() -> void:
	add_to_group(GROUP)
	gizmo_extents = 0.15

func volume_units() -> int:
	match volume_class:
		"medium": return 2
		"large": return 3
		_: return 1

## The item this tag measures (its parent), or the tag itself when placed alone.
func item() -> Node3D:
	var p := get_parent()
	return p as Node3D if p is Node3D and not (p.has_method("env_kind")) else self

func present() -> bool:
	var it := item()
	return is_instance_valid(it) and it.is_inside_tree() and it.is_visible_in_tree() and not bool(it.get_meta(&"carried", false))

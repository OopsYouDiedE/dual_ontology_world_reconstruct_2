@tool
class_name EnvVolumeItem3D
extends Marker3D
## Volume class of a movable item (H4, P2): put it under any furniture or prop that can be
## picked up. small = held in one hand (brass fitting, notebook) · medium = needs both hands
## (brick, instrument box) · large = two people or a trolley. Anchor zones keep a ledger of
## the classes in their slots; a taken item must be replaced by one of the same class.

const GROUP := &"env_volume_item"

@export_enum("small", "medium", "large") var volume_class := "small"

func _enter_tree() -> void:
	add_to_group(GROUP)
	gizmo_extents = 0.15

## The item this tag measures (its parent), or the tag itself when placed alone.
func item() -> Node3D:
	var p := get_parent()
	return p as Node3D if p is Node3D and not (p.has_method("env_kind")) else self

func present() -> bool:
	var it := item()
	return is_instance_valid(it) and it.is_inside_tree() and it.is_visible_in_tree() and not bool(it.get_meta(&"carried", false))

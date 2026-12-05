@tool
class_name LiminalPort3D
extends Marker3D
## 3D splice port & 4-bus coupling marker for F01-F64 liminal structures.
## Pure architectural / topology metadata (no gameplay dialogue or quest logic).

@export var port_id: String = ""
@export_enum("N", "S", "E", "W", "UP", "DOWN") var face: String = "N"
@export var elevation_tag: String = "E0"
@export var aperture_family: String = "AP_Gallery"
@export var aperture_size: Vector2 = Vector2(6.0, 4.0)
## 5-channel conductance vector: [nav, gas, los, aco, grav]
@export var conductance: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])
@export var buses: PackedStringArray = PackedStringArray()
@export var dynamic_note: String = ""

func _ready() -> void:
	add_to_group(&"liminal_port")
	gizmo_extents = 0.8

func to_port_dict() -> Dictionary:
	return {
		"port_id": port_id,
		"face": face,
		"elevation_tag": elevation_tag,
		"aperture_family": aperture_family,
		"aperture_size": aperture_size,
		"conductance": Array(conductance),
		"buses": Array(buses),
		"position": position,
		"dynamic_note": dynamic_note,
	}

@tool
extends "res://levels/prologue_imperial_tower/CityPiece.gd"

@export var city_seed := 190012:
	set(value):
		city_seed = value
		shape_changed()

func rebuild() -> void:
	if Engine.is_editor_hint() and (not _preview or _preview.get_meta(&"seed", -1) != city_seed):
		generate(false)
	super()

func generate(night: bool) -> void:
	show_mesh(null)
	if _preview == null:
		return
	preload("res://levels/prologue_imperial_tower/BasinDistrict.gd").new().build(_preview, night, city_seed)
	_preview.set_meta(&"seed", city_seed)
	if not Engine.is_editor_hint():
		set_meta(&"houses", _preview.get_meta(&"houses"))
	_bounds = _preview.get_aabb()

# Do not swallow empty-space marquee drags across the entire playable city.
func plan_open_path() -> bool:
	return true

func plan_outline() -> PackedVector2Array:
	var points := super()
	if not points.is_empty():
		points.append(points[0])
	return points

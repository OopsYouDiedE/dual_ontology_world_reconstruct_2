@tool
extends "res://levels/prologue_imperial_tower/CityPiece.gd"
## Local origin: top of landing or first post. Use yaw to turn a landing.
@export var landing := false:
	set(value):
		landing = value
		shape_changed()
@export var deck_size := Vector2(2, 2):
	set(value):
		deck_size = value.max(Vector2(0.05, 0.05))
		shape_changed()
@export var end_offset := Vector3(2, 0, 0):
	set(value):
		end_offset = value
		shape_changed()
@export var existing_guard := false:
	set(value):
		existing_guard = value
		shape_changed()

func emit_span(builder, xf: Transform3D) -> void:
	if not builder.add_span(self, xf):
		push_error("Invalid street span: %s" % get_path())

func rebuild() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var builder := preload("res://levels/prologue_imperial_tower/StreetClosures.gd").new()
	builder.begin()
	if builder.add_span(self, Transform3D.IDENTITY):
		builder.finish()
	if builder.root != null:
		show_mesh(builder.root.mesh)
	super()
	if builder.root != null:
		builder.root.free()
	update_configuration_warnings()

func _get_configuration_warnings() -> PackedStringArray:
	if not landing and Vector2(end_offset.x, end_offset.z).length() < 0.15:
		return ["Rail needs at least 0.15 m horizontal span."]
	return []

func shape_key() -> Array:
	return [landing, deck_size, end_offset, existing_guard]

func plan_outline() -> PackedVector2Array:
	if landing:
		var d := deck_size * 0.5
		return PackedVector2Array([to_plan(Vector3(-d.x,0,-d.y)), to_plan(Vector3(d.x,0,-d.y)),
			to_plan(Vector3(d.x,0,d.y)), to_plan(Vector3(-d.x,0,d.y))])
	var raw_edge := end_offset.cross(Vector3.UP)
	var edge := (raw_edge.normalized() if raw_edge.length_squared() > 1e-6 else Vector3.RIGHT) * 0.105
	return PackedVector2Array([to_plan(edge), to_plan(end_offset + edge),
		to_plan(end_offset - edge), to_plan(-edge)])

func plan_handles() -> Array:
	if landing:
		return [{"id": &"move", "position": to_plan(Vector3.ZERO)},
			{"id": &"size", "position": to_plan(Vector3(deck_size.x,0,deck_size.y) * 0.5)}]
	return [{"id": &"start", "position": to_plan(Vector3.ZERO)},
		{"id": &"end", "position": to_plan(end_offset)}]

func handle_height(id: StringName) -> float:
	return 0.0 if landing else 1.1 + (end_offset.y if id == &"end" else 0.0)

func set_plan_handle(id: StringName, point: Vector2) -> void:
	if not point.is_finite():
		return
	var local := from_plan(point)
	match id:
		&"size": deck_size = Vector2(absf(local.x), absf(local.z)) * 2
		&"move": position += basis * local
		&"start":
			position += basis * local
			end_offset -= local
		&"end": end_offset = Vector3(local.x, end_offset.y, local.z)

func snap_targets() -> PackedVector2Array:
	return plan_outline() if landing else PackedVector2Array([to_plan(Vector3.ZERO), to_plan(end_offset)])

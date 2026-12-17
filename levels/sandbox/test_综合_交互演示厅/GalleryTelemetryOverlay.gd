extends CanvasLayer
## Toggleable QA telemetry HUD (F3) showing live 3C movement, zone/bay, and tool state.

const Palette := preload("res://framework/ui/WhiteboxHudTheme.tres")
const Directory := preload("GalleryDirectory.gd")

var _gallery: Node
var _player: ShoulderPlayer3D
var _panel: PanelContainer
var _title_label: Label
var _body_label: Label
var _refresh_accum := 0.0


func setup(gallery: Node, player: ShoulderPlayer3D) -> void:
	_gallery = gallery
	_player = player


func _ready() -> void:
	layer = 90
	hide()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	margin.grow_vertical = Control.GROW_DIRECTION_END
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", Palette.box(Palette.background, Vector2(14, 10), 8, Palette.line))
	margin.add_child(_panel)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 4)
	_panel.add_child(col)

	_title_label = Palette.label("QA 遥测  [F3 关闭]", 13, Palette.mint)
	col.add_child(_title_label)

	_body_label = Palette.label("", 12, Palette.text)
	_body_label.custom_minimum_size.x = 300
	col.add_child(_body_label)


func toggle() -> bool:
	visible = not visible
	if visible:
		_update_readout()
	return visible


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_accum -= delta
	if _refresh_accum <= 0.0:
		_refresh_accum = 0.05
		_update_readout()


func _update_readout() -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_gallery):
		return
	var pos: Vector3 = _player.global_position
	var vel: Vector3 = _player.velocity
	var horiz_speed := Vector2(vel.x, vel.z).length()
	var vert_speed := vel.y
	var grounded := _player.is_on_floor()
	var coyote_ms := maxi(0, roundi(float(_player._coyote_timer) * 1000.0))
	var ground_state := "GROUND" if grounded else ("COYOTE %dms" % coyote_ms if coyote_ms > 0 else "AIR")
	if _player.is_diving():
		ground_state = "DIVE"
	elif _player.is_riding_ball():
		ground_state = "BALL_RIDE"

	var anim: Node = _player.visual.get_meta("character_animator", null) if is_instance_valid(_player.visual) else null
	var clip := str(anim.current_clip()) if anim != null and anim.has_method("current_clip") else "-"
	var foot_ik := "ON" if (anim != null and anim.has_method("is_feature_enabled") and anim.is_feature_enabled(&"foot_ik")) else "OFF"

	var station: int = int(_gallery._station)
	var outside := pos.x < -40.0
	var zone_text := Directory.zone_badge(station, outside)
	var tool_text := _describe_tool_state()
	var optics_dim := float(_gallery._optics_dim) if "_optics_dim" in _gallery else 0.0
	var fps := Engine.get_frames_per_second()

	_body_label.text = (
		"区域   %s\n"
		+ "坐标   (%.2f, %.2f, %.2f)   Yaw %d°\n"
		+ "速度   水平 %.2f m/s   垂直 %+.2f m/s\n"
		+ "地面   %s   IK %s   动作 %s\n"
		+ "状态   %s\n"
		+ "暗房   %.2f   FPS %d"
	) % [
		zone_text,
		pos.x, pos.y, pos.z, roundi(rad_to_deg(_player.yaw)),
		horiz_speed, vert_speed,
		ground_state, foot_ik, clip,
		tool_text,
		optics_dim, fps,
	]


func _describe_tool_state() -> String:
	var parts: PackedStringArray = []
	if is_instance_valid(_player.field_tool):
		parts.append("工具:" + str(_player.field_tool.name))
	if is_instance_valid(_player.held_two_handed):
		parts.append("搬运:" + str(_player.held_two_handed.name))
	if is_instance_valid(_player.held_lantern):
		parts.append("提灯:" + ("亮" if _player.held_lantern.is_on else "灭"))
	if is_instance_valid(_player.mounted_prop):
		parts.append("挂载:" + str(_player.mounted_prop.name))
	if parts.is_empty():
		return "空手 (EXPLORE)"
	return " · ".join(parts)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if key != KEY_F3:
		return
	if is_instance_valid(_gallery) and _gallery.has_method("_has_active_modal") and _gallery._has_active_modal():
		return
	if is_instance_valid(_gallery) and _gallery.has_method("toggle_telemetry"):
		_gallery.toggle_telemetry()
	else:
		toggle()
	get_viewport().set_input_as_handled()

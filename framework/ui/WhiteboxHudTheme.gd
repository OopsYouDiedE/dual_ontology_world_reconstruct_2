extends Resource
## Shared by gameplay, placement, inventory, controller and pause screens.
@export var background := Color("10212bf0")
@export var raised := Color("223944")
@export var well := Color("0b1921")
@export var line := Color("405966")
@export var accent := Color("ffca78")
@export var mint := Color("8ae1cb")
@export var danger := Color("ff9789")
@export var text := Color("f4f7f6")
@export var heading := Color("fff4dc")
@export var muted := Color("b0c6cf")
@export_range(12, 18) var font_size := 14
@export_range(8, 36) var margin := 20
var font := preload("res://framework/ui/UiTheme.gd").make_font()

func box(fill: Color, padding := Vector2(14, 10), radius := 9, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding.y)
	style.content_margin_left = padding.x
	style.content_margin_right = padding.x
	if edge.a > 0:
		style.set_border_width_all(1)
		style.border_color = edge
	if fill == background:
		style.shadow_size = 5
		style.shadow_offset.y = 2
		style.shadow_color = Color(0.0, 0.04, 0.06, 0.19)
	return style

func label(value: String, px: int, color: Color) -> Label:
	var node := Label.new()
	node.text = value
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_override("font", font)
	node.add_theme_font_size_override("font_size", px)
	node.add_theme_color_override("font_color", color)
	return node

func button(value: String, primary := false, px := 14) -> Button:
	var node := Button.new()
	node.text = value
	style_button(node, primary, px)
	return node

func style_button(node: Button, primary := false, px := 14) -> void:
	node.add_theme_font_override("font", font)
	node.add_theme_font_size_override("font_size", px)
	node.add_theme_color_override("font_color", well if primary else text)
	node.add_theme_color_override("font_focus_color", well if primary else text)
	node.add_theme_color_override("font_hover_color", well)
	node.add_theme_color_override("font_pressed_color", well)
	node.add_theme_stylebox_override("normal", box(accent if primary else raised, Vector2(13, 7), 6))
	node.add_theme_stylebox_override("hover", box(heading if primary else mint, Vector2(13, 7), 6))
	node.add_theme_stylebox_override("pressed", box(mint, Vector2(13, 7), 6))
	node.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, Vector2.ZERO, 6, mint))
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

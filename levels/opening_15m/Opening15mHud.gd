extends Control
## Opening 15 m HUD: vitals bars, causal-deficit pips, action progress bar, event toasts and
## screen-edge vignettes (cold / low HP / gas). Pure presentation: it reads the rule sim every frame
## and never writes back. Built in code because it lives in the level's `ui_layer`, not in the world.

const BAR_W := 168.0
const BAR_H := 9.0
const MAX_DEFICIT := 4

const TOAST_TEXT := {
	"b01_causal_deficit": "CAUSAL DEFICIT +1",
	"s02_gc_purge": "UNANCHORED - THE ROOM FORGETS YOU",
	"hp_damage": "YOU ARE HURT",
	"hale_injured": "HALE IS HURT",
	"s05_lift_displacement": "FREIGHT LIFT - DISPLACED",
	"s06_winding_loop": "WINDING STAIR - LOOPED",
	"c05_russell_paradox": "THE CATALOGUE CONTRADICTS ITSELF",
	"i02_grid_overload": "TELEGRAPH OVERLOAD",
}

var _sim
var _bars := {}
var _pips: Array[ColorRect] = []
var _action_box: Control
var _action_fill: ColorRect
var _action_label: Label
var _toast_box: VBoxContainer
var _vig_cold: TextureRect
var _vig_hurt: TextureRect
var _vig_gas: TextureRect
var _busy_total := 1.0
var _busy_id := ""
var _seen_losses := 0
var _seen_deficit := 0
var _seen_hp := 100.0
var _flash := 0.0
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_vig_cold = _vignette(Color(0.35, 0.65, 1.0))
	_vig_gas = _vignette(Color(0.1, 1.0, 0.7))
	_vig_hurt = _vignette(Color(0.9, 0.05, 0.05))
	_build_bars()
	_build_action_bar()
	_toast_box = VBoxContainer.new()
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_box.position = Vector2(-220, 64)
	_toast_box.custom_minimum_size = Vector2(440, 0)
	_toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(_toast_box)

func bind(sim) -> void:
	_sim = sim
	_seen_losses = sim.loss_reasons.size()
	_seen_deficit = sim.causal_deficit
	_seen_hp = sim.hp

func _vignette(col: Color) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.55, 1.0])
	g.colors = PackedColorArray([Color(col, 0.0), Color(col, 0.55)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 144
	var tr := TextureRect.new()
	tr.texture = tex
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.modulate.a = 0.0
	add_child(tr)
	return tr

func _build_bars() -> void:
	var host := VBoxContainer.new()
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.anchor_left = 1.0
	host.anchor_right = 1.0
	host.offset_left = -262.0
	host.offset_top = 12.0
	host.add_theme_constant_override("separation", 5)
	add_child(host)
	for spec in [["hp", "HP", Color(0.86, 0.25, 0.25)], ["warmth", "WARMTH", Color(1.0, 0.68, 0.28)], ["sanity", "SANITY", Color(0.55, 0.7, 1.0)]]:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		host.add_child(row)
		var lab := Label.new()
		lab.text = spec[1]
		lab.custom_minimum_size = Vector2(62, 0)
		lab.add_theme_font_size_override("font_size", 11)
		lab.add_theme_color_override("font_color", Color(0.92, 0.9, 0.82))
		lab.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		lab.add_theme_constant_override("outline_size", 4)
		row.add_child(lab)
		var back := ColorRect.new()
		back.color = Color(0, 0, 0, 0.55)
		back.custom_minimum_size = Vector2(BAR_W, BAR_H)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(back)
		var fill := ColorRect.new()
		fill.color = spec[2]
		fill.size = Vector2(BAR_W, BAR_H)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_child(fill)
		_bars[spec[0]] = {"fill": fill, "shown": 100.0, "color": spec[2]}
	var drow := HBoxContainer.new()
	drow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drow.add_theme_constant_override("separation", 5)
	host.add_child(drow)
	var dl := Label.new()
	dl.text = "DEFICIT"
	dl.custom_minimum_size = Vector2(62, 0)
	dl.add_theme_font_size_override("font_size", 11)
	dl.add_theme_color_override("font_color", Color(0.92, 0.9, 0.82))
	dl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	dl.add_theme_constant_override("outline_size", 4)
	drow.add_child(dl)
	for i in MAX_DEFICIT:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(14, 14)
		pip.color = Color(0.2, 0.2, 0.22, 0.8)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drow.add_child(pip)
		_pips.append(pip)

func _build_action_bar() -> void:
	_action_box = Control.new()
	_action_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_action_box.position = Vector2(-150, -150)
	_action_box.custom_minimum_size = Vector2(300, 32)
	_action_box.visible = false
	add_child(_action_box)
	_action_label = Label.new()
	_action_label.position = Vector2(0, 0)
	_action_label.add_theme_font_size_override("font_size", 13)
	_action_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8))
	_action_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_action_label.add_theme_constant_override("outline_size", 5)
	_action_box.add_child(_action_label)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.6)
	back.position = Vector2(0, 20)
	back.size = Vector2(300, 8)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_box.add_child(back)
	_action_fill = ColorRect.new()
	_action_fill.color = Color(1.0, 0.82, 0.4)
	_action_fill.size = Vector2(0, 8)
	_action_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(_action_fill)

func toast(text: String, col := Color(1.0, 0.9, 0.7)) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box.add_child(l)
	while _toast_box.get_child_count() > 3:
		_toast_box.get_child(0).queue_free()
		_toast_box.remove_child(_toast_box.get_child(0))
	var tw := create_tween()
	l.modulate.a = 0.0
	tw.tween_property(l, "modulate:a", 1.0, 0.18)
	tw.tween_interval(2.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)

func _process(delta: float) -> void:
	if _sim == null:
		return
	_t += delta
	_flash = maxf(0.0, _flash - delta * 1.6)
	# vitals
	var values := {"hp": _sim.hp, "warmth": _sim.warmth, "sanity": _sim.sanity}
	for k in _bars:
		var b: Dictionary = _bars[k]
		var v: float = clampf(float(values[k]), 0.0, 100.0)
		b.shown = lerpf(float(b.shown), v, minf(1.0, delta * 6.0))
		var fill: ColorRect = b.fill
		fill.size.x = BAR_W * float(b.shown) / 100.0
		var low := v < 25.0
		fill.color = (b.color as Color).lerp(Color(1, 1, 1), (0.5 + 0.5 * sin(_t * 9.0)) * 0.45) if low else b.color
	for i in _pips.size():
		_pips[i].color = Color(0.95, 0.3, 0.2, 1.0) if i < _sim.causal_deficit else Color(0.2, 0.2, 0.22, 0.8)
	# action progress
	if _sim.busy_action != _busy_id:
		_busy_id = _sim.busy_action
		_busy_total = maxf(0.01, _sim.busy_timer)
		_action_label.text = _busy_id.replace("_", " ").to_upper()
	_action_box.visible = not _busy_id.is_empty()
	if _action_box.visible:
		_action_fill.size.x = 300.0 * clampf(1.0 - _sim.busy_timer / _busy_total, 0.0, 1.0)
	# toasts for new losses / deficit / damage
	if _sim.loss_reasons.size() > _seen_losses:
		for i in range(_seen_losses, _sim.loss_reasons.size()):
			var key: String = _sim.loss_reasons[i]
			if TOAST_TEXT.has(key) and key != "b01_causal_deficit":
				toast(TOAST_TEXT[key], Color(1.0, 0.62, 0.5))
		_seen_losses = _sim.loss_reasons.size()
	if _sim.causal_deficit > _seen_deficit:
		toast("CAUSAL DEFICIT %d / %d" % [_sim.causal_deficit, MAX_DEFICIT], Color(1.0, 0.45, 0.35))
		_flash = 1.0
	_seen_deficit = _sim.causal_deficit
	if _sim.hp < _seen_hp - 1.0:
		_flash = maxf(_flash, 0.8)
	_seen_hp = _sim.hp
	# vignettes
	var cold := clampf((55.0 - _sim.warmth) / 45.0, 0.0, 1.0)
	_vig_cold.modulate.a = cold * (0.7 + 0.15 * sin(_t * 2.2))
	var hurt := clampf((35.0 - _sim.hp) / 35.0, 0.0, 1.0)
	_vig_hurt.modulate.a = clampf(hurt * (0.6 + 0.3 * sin(_t * 5.0)) + _flash * 0.6, 0.0, 1.0)
	_vig_gas.modulate.a = clampf(float(_sim._cyan_exposure) / 6.0, 0.0, 1.0) * 0.8

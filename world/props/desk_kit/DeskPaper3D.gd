@tool
class_name DeskPaper3D
extends DeskProp3D
## A prop made of real paper (the note, the folded letter): one subdivided sheet drawn by
## PaperSheet.gdshader, writing rendered once into a texture so it bends with the sheet, and a
## damped spring that makes the sheet flex from its own motion — it sags and flutters when lifted,
## bends against a quick turn, and settles flat with a small bounce when it is put down.
## Hand-feel numbers: docs/design/desk-calibration-level.md §2.1.

const PAPER := preload("res://world/props/desk_kit/PaperSheet.gdshader")
## Ink texture width in pixels (height follows the sheet's aspect).
const INK_WIDTH := 1536
## Spring of the flex (rad/s natural frequency ≈ 2.2 Hz, damping ratio 0.32): paper, not card.
const FLEX_W := 13.8
const FLEX_ZETA := 0.32
## Metres of flex per (m/s²) of acceleration through the sheet's face, and per rad/s of turn.
const FLEX_PER_ACCEL := 0.00055
const FLEX_PER_TURN := 0.0016
const FLEX_MAX := 0.014
## Held between finger and thumb at the side edges, the sheet stays nearly flat (2 mm bow).
const HELD_BOW := 0.0020

## Bow when held and share of the flex: a single leaf takes all of it, a folded letter little.
@export_range(0.0, 0.01, 0.0001) var held_bow := HELD_BOW
@export_range(0.0, 1.0, 0.01) var flex_scale := 1.0

var sheets: Array[MeshInstance3D] = []
var flex := 0.0
var _flex_v := 0.0
var _prev_pos := Vector3.ZERO
var _prev_vel := Vector3.ZERO
var _prev_basis := Basis()
var _bow := 0.0
var _track := false

func _rebuild() -> void:
	sheets.clear()
	super._rebuild()

## A sheet of `size` (x across, y along) lying in the local XZ plane, front face +Y.
func sheet(size: Vector2, mat: ShaderMaterial, pos := Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_width = 14
	pm.subdivide_depth = 20
	mat.set_shader_parameter("size", size)
	var mi := part(pm, mat, pos, Vector3.ZERO, parent, true)
	# Paper casts a soft contact shadow; the bend runs in the shader, so give culling room.
	mi.extra_cull_margin = 0.03
	sheets.append(mi)
	_toon.append(mat)
	return mi

func paper_material(albedo: Color, back: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAPER
	m.set_shader_parameter("albedo", albedo)
	m.set_shader_parameter("back_albedo", back)
	return m

## Renders `text` once into a transparent texture (alpha = ink): a SubViewport INK_WIDTH px across
## (1024 × 1446 for the 170 × 240 mm note), a MarginContainer holding the blank border, and the
## label centred inside it, word-wrapped — the writing can never run off the sheet.
## `margin` is the border as a fraction of the sheet's width / height (≥ 0.15 per spec v2).
func ink_texture(size: Vector2, text: String, line_mm: float, margin: Vector2, align := HORIZONTAL_ALIGNMENT_LEFT,
		v_align := VERTICAL_ALIGNMENT_CENTER, preface := "", preface_font: Font = null) -> Texture2D:
	var px_per_mm := INK_WIDTH / (size.x * 1000.0)
	var px := Vector2i(INK_WIDTH, roundi(size.y * 1000.0 * px_per_mm))
	var sv := SubViewport.new()
	sv.size = px
	sv.transparent_bg = true
	sv.disable_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	var box := MarginContainer.new()
	box.size = Vector2(px)
	var mx := roundi(px.x * margin.x)
	var my := roundi(px.y * margin.y)
	box.add_theme_constant_override("margin_left", mx)
	box.add_theme_constant_override("margin_right", mx)
	box.add_theme_constant_override("margin_top", my)
	box.add_theme_constant_override("margin_bottom", my)
	var line_px := line_mm * px_per_mm
	var l := _ink_block(text, ink_font(), line_px, align, v_align)
	l.name = "BodyInk"
	if preface.is_empty():
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(l)
	else:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", roundi(line_px * 0.65))
		var top := _ink_block(preface, preface_font, line_px * 1.06, align, VERTICAL_ALIGNMENT_TOP)
		top.name = "PrefaceInk"
		column.add_child(top)
		column.add_child(l)
		box.add_child(column)
	sv.add_child(box)
	gen(sv)
	return sv.get_texture()

func _ink_block(content: String, font: Font, line_px: float, align: HorizontalAlignment, v_align: VerticalAlignment) -> Label:
	var l := Label.new()
	l.text = content
	l.add_theme_font_override("font", font)
	# A line is approximately 1.3 em.
	l.add_theme_font_size_override("font_size", roundi(line_px / 1.3))
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_constant_override("line_spacing", roundi(line_px * 0.12))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = align
	l.vertical_alignment = v_align
	return l

func ink_font() -> Font:
	return Mats.pen_font()

func set_ink(mat: ShaderMaterial, tex: Texture2D, ink := Color("2a1e17")) -> void:
	mat.set_shader_parameter("ink_tex", tex)
	mat.set_shader_parameter("use_ink", true)
	mat.set_shader_parameter("ink_color", ink)

func _ready() -> void:
	super._ready()
	_prev_pos = global_position
	_prev_basis = global_basis
	_track = not Engine.is_editor_hint()

## The sheet is in the hand whenever it is off its spot on the desk.
func is_held() -> bool:
	return not is_home()

func _physics_process(delta: float) -> void:
	if not _track or delta <= 0.0 or not is_inside_tree():
		return
	var pos := global_position
	var vel := (pos - _prev_pos) / delta
	var acc := (vel - _prev_vel) / delta
	var up := global_basis.y.normalized()
	# Air pushes the face against the motion; a quick turn about the sheet's own x bends it too.
	var turn := (_prev_basis.inverse() * global_basis).get_euler()
	var target := clampf(-acc.dot(up) * FLEX_PER_ACCEL + turn.x / delta * FLEX_PER_TURN, -FLEX_MAX, FLEX_MAX)
	var acc_f := FLEX_W * FLEX_W * (target - flex) - 2.0 * FLEX_ZETA * FLEX_W * _flex_v
	_flex_v += acc_f * delta
	flex = clampf(flex + _flex_v * delta, -FLEX_MAX, FLEX_MAX)
	_bow = move_toward(_bow, held_bow if is_held() else 0.0, delta * HELD_BOW / 0.25)
	_prev_pos = pos
	_prev_vel = vel
	_prev_basis = global_basis
	_apply_shape()

func _apply_shape() -> void:
	for mi in sheets:
		if mi.has_meta(&"rigid"):
			continue
		var m := mi.material_override as ShaderMaterial
		m.set_shader_parameter("flex", flex * flex_scale)
		m.set_shader_parameter("bow", _bow)

## Settling onto the desk: give the sheet a small downward kick so it lands with a bounce.
func put_back() -> void:
	super.put_back()
	_flex_v -= 0.06
	_prev_pos = global_position
	_prev_vel = Vector3.ZERO
	_prev_basis = global_basis

@tool
class_name DeskNote3D
extends DeskPaper3D
## The sheet left on the desk: one leaf of laid paper 170 × 240 mm (spec v2), written in
## deep sepia ink #1A110B in a longhand face, 11.5 mm lines from the top margin down, warm matte (roughness 0.94, no specular). It was
## folded once across the middle and opened again, so its ends lift ≈ 3 mm off the crease and one
## corner curls; in the hand it bows and flutters (DeskPaper3D). Writing's top toward local −Z;
## the eye reads it from +Z.

const R18n := preload("res://framework/ui/R18n.gd")
const SIZE := Vector2(0.170, 0.240)
const THICK := 0.0008
## Blank border around the writing: 160 px of the 1024 px ink texture across (15.6 %), 15 %
## top and bottom — at least 15 % on every side per spec v2.
const MARGIN := Vector2(160.0 / 1024.0, 0.15)

@export_multiline var text_zh := "":
	set(v): text_zh = v; if _built: _rebuild()
@export_multiline var text_en := "":
	set(v): text_en = v; if _built: _rebuild()
## Line height of the hand (mm). 11.5 mm: a full, easy hand that fills the leaf from the top
## margin down (the reference paint-over), read at 0.34 m.
@export_range(3.0, 14.0, 0.1) var line_mm := 11.5
const INK := Color("1a110b")

var paper: ShaderMaterial

func _init() -> void:
	prop_id = "note"
	# At 0.34 m the 240 mm sheet fills ≈ 72 % of the 52° examine view's height (68–75 %).
	examine_distance = 0.34
	# Drag tilts the sheet a little to catch the light, never turns it away (±30°).
	turn_limit_deg = 30.0

func true_size() -> Vector3:
	return Vector3(SIZE.x, THICK, SIZE.y)

func text() -> String:
	return R18n.pick(text_zh, text_en)

func _build() -> void:
	paper = paper_material(Color("dccaa4"), Color("d3c19c"))
	# Opened fold: 2.5 % rise per metre from the crease (ends ≈ 3 mm up), one corner curling.
	paper.set_shader_parameter("fold_lift", 0.025)
	paper.set_shader_parameter("curl", 0.0035)
	sheet(SIZE, paper, Vector3(0, 0.0004, 0))
	set_ink(paper, ink_texture(SIZE, text(), line_mm, MARGIN, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP), INK)

func focus_point() -> Vector3:
	return global_transform * Vector3(0, 0.002, 0)

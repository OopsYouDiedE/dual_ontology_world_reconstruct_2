@tool
class_name DeskNote3D
extends DeskPaper3D
## The sheet left on the desk: one A5 leaf (148 × 210 mm) of laid paper, written in dark-brown
## ink in a longhand face. It was folded once across the middle and opened again, so it lies with
## its ends lifted off the crease and one corner curling; in the hand it bows and flutters
## (DeskPaper3D). Writing's top toward local −Z; the eye reads it from +Z.

const R18n := preload("res://framework/ui/R18n.gd")
const SIZE := Vector2(0.148, 0.210)
const THICK := 0.0008
## Blank border around the writing (fraction of the sheet) — at least 15 % per the review.
const MARGIN := Vector2(0.15, 0.15)

@export_multiline var text_zh := "":
	set(v): text_zh = v; if _built: _rebuild()
@export_multiline var text_en := "":
	set(v): text_en = v; if _built: _rebuild()
## Line height of the hand (mm). 8.7 mm (1.4 × 11 pt longhand): reads at 0.36 m in 1080p.
@export_range(3.0, 12.0, 0.1) var line_mm := 8.7

var paper: ShaderMaterial

func _init() -> void:
	prop_id = "note"
	# At 0.36 m the 210 mm sheet fills ≈ 72 % of the 44° examine view's height.
	examine_distance = 0.36

func true_size() -> Vector3:
	return Vector3(SIZE.x, THICK, SIZE.y)

func text() -> String:
	return R18n.pick(text_zh, text_en)

func _build() -> void:
	paper = paper_material(Color("eae1cc"), Color("e3d8c0"))
	# Opened fold: 2.5 % rise per metre from the crease (ends ≈ 2.6 mm up), one corner curling.
	paper.set_shader_parameter("fold_lift", 0.025)
	paper.set_shader_parameter("curl", 0.0035)
	sheet(SIZE, paper, Vector3(0, 0.0004, 0))
	set_ink(paper, ink_texture(SIZE, text(), line_mm, MARGIN))

func focus_point() -> Vector3:
	return global_transform * Vector3(0, 0.002, 0)

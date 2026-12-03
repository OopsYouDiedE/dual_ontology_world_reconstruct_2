@tool
class_name DeskNote3D
extends DeskPaper3D
## The sheet left on the desk: one leaf of laid paper 196 × 278 mm, written in
## deep sepia ink #1A110B in a longhand face, 11.5 mm lines from the top margin down, warm matte (roughness 0.94, no specular). It was
## folded once across the middle and opened again, so its ends lift ≈ 3 mm off the crease and one
## corner curls; in the hand it bows and flutters (DeskPaper3D). Writing's top toward local −Z;
## the eye reads it from +Z.

const R18n := preload("res://framework/ui/R18n.gd")
const SIZE := Vector2(0.196, 0.278)
const THICK := 0.0008
## Keep a wide blank border for the thumbs and the longhand signature.
const MARGIN := Vector2(0.15625, 0.15)

@export_multiline var text_zh := "":
	set(v): text_zh = v; if _built: _rebuild()
@export_multiline var text_en := "":
	set(v): text_en = v; if _built: _rebuild()
## Line height of the hand (mm). 11.5 mm: a full, easy hand that fills the leaf from the top
## margin down (the reference paint-over), read at arm’s length.
@export_range(3.0, 14.0, 0.1) var line_mm := 11.5
const INK := Color("1a110b")

var paper: ShaderMaterial

func _init() -> void:
	prop_id = "note"
	# At 0.359 m the 278 mm sheet fills about 80% of the 52° examine frame.
	examine_distance = 0.359
	# Drag tilts the sheet a little to catch the light, never turns it away (±30°).
	turn_limit_deg = 30.0
	# Keep the pinch stable. The paper still bows and flexes between the two contact regions.
	flex_scale = 0.12

func true_size() -> Vector3:
	return Vector3(SIZE.x, THICK, SIZE.y)

func text() -> String:
	return R18n.pick(text_zh, text_en)

func _build() -> void:
	paper = paper_material(Color("e0cea8"), Color("d4c096"))
	# Gentle, nearly flat sheet so held reading stays crisp and fingers never clip through.
	paper.set_shader_parameter("fold_lift", 0.012)
	paper.set_shader_parameter("curl", 0.0018)
	sheet(SIZE, paper, Vector3(0, 0.0004, 0))
	set_ink(paper, ink_texture(SIZE, text(), line_mm, MARGIN, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP), INK)
	_build_examine_hands()

func ink_font() -> Font:
	if not R18n.is_en():
		return super.ink_font()
	var handwriting := SystemFont.new()
	handwriting.font_names = PackedStringArray(["Segoe Print", "Bradley Hand", "Chalkboard SE", "Comic Sans MS", "Liberation Serif"])
	return handwriting

func focus_point() -> Vector3:
	return global_transform * Vector3(0, 0.002, 0)

var _hands: Node3D
const GRIP_FINISH := preload("res://framework/rendering/surfaces/LookToon.gdshader")
const LEFT_GRIP_MESH := preload("res://world/props/desk_kit/note_grip_left.res")
const RIGHT_GRIP_MESH := preload("res://world/props/desk_kit/note_grip_right.res")

const GRIP_SIDE := SIZE.x * 0.5 + 0.031
const GRIP_HEIGHT := -0.061
const GRIP_DOWN := 0.089

func _build_examine_hands() -> void:
	_hands = gen(Node3D.new()) as Node3D
	_hands.name = "ExamineHands"
	_hands.visible = false
	var skin := ShaderMaterial.new()
	skin.shader = GRIP_FINISH
	skin.set_shader_parameter("albedo", Color("b9866c"))
	skin.set_shader_parameter("roughness", 0.89)
	skin.set_shader_parameter("spec_intensity", 0.18)
	skin.set_shader_parameter("fresnel_strength", 0.07)
	skin.set_shader_parameter("fresnel_color", Color("d9ae97"))
	skin.set_shader_parameter("ramp_smoothness_scale", 2.1)
	skin.set_shader_parameter("shadow_floor_scale", 0.90)
	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = Color("2b3543")
	sleeve.roughness = 0.94
	for side: int in [-1, 1]:
		var key := "Left" if side < 0 else "Right"
		var m: ArrayMesh = LEFT_GRIP_MESH if side < 0 else RIGHT_GRIP_MESH
		var grip := Node3D.new()
		grip.name = key + "Grip"
		gen(grip, _hands)
		grip.position = Vector3(side * GRIP_SIDE, GRIP_HEIGHT, GRIP_DOWN)
		grip.rotation.y = side * deg_to_rad(24.0)
		grip.scale = Vector3.ONE * 0.83
		part(m, skin, Vector3.ZERO, Vector3.ZERO, grip, false)
		# The actual MPFB forearm remains exposed to the coat cuff. The sleeve
		# overlaps its cut by 12 mm and runs out of the bottom of the camera.
		var start := Vector3(-side * 0.014, 0.010, 0.088)
		var end := Vector3(-side * 0.033, -0.009, 0.36)
		_arm_segment(grip, sleeve, start, end, 0.049, 0.043)

func _arm_segment(parent: Node3D, mat: Material, start: Vector3, end: Vector3, end_r: float, start_r: float) -> void:
	var segment := part(cyl(end_r, start_r, start.distance_to(end), 16), mat, start.lerp(end, 0.5), Vector3.ZERO, parent, false)
	segment.basis = Basis(Quaternion(Vector3.UP, start.direction_to(end)))

## Hands approach the paper from below as it rises, then follow its grip points exactly.
func set_grip_reach(amount: float) -> void:
	if not is_instance_valid(_hands):
		return
	var reach := smoothstep(0.14, 0.78, amount)
	_hands.visible = amount > 0.10
	for grip in _hands.get_children(true):
		var g := grip as Node3D
		var sign_x := -1.0 if g.name == &"LeftGrip" else 1.0
		g.position = Vector3(sign_x * (GRIP_SIDE + 0.027 * (1.0 - reach)),
			GRIP_HEIGHT, GRIP_DOWN + 0.043 * (1.0 - reach))

func set_examine_layer(on: bool) -> void:
	super.set_examine_layer(on)
	if is_instance_valid(_hands):
		_hands.visible = on

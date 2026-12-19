@tool
class_name LevelNote3D
extends "res://world/structure/StructurePiece3D.gd"
## A note written into the level: a standing plaque in 3D (number, title, body) and a titled
## card on the 2D-tab plan. Designers use it for reminders; the demo gallery uses it for its
## numbered exhibit plaques. Editor only unless `show_in_game` is on; it never collides.

@export var number := "":
	set(v): number = v; mesh_changed()
@export var title := "注释":
	set(v): title = v; mesh_changed()
@export_multiline var body := "":
	set(v): body = v; mesh_changed()
## Plaque face (x = width, y = height, metres).
@export var plaque_size := Vector2(1.6, 1.1):
	set(v): plaque_size = Vector2(maxf(0.3, v.x), maxf(0.2, v.y)); shape_changed()
@export var accent := Color(1.0, 0.7, 0.28):
	set(v): accent = v; mesh_changed()
@export var show_in_game := false:
	set(v): show_in_game = v; mesh_changed()
## Height of the board's lower edge; low plaques leave the view over them free.
@export_range(0.1, 2.0, 0.01) var stand_height := 0.55:
	set(v): stand_height = v; mesh_changed()
## Lean of the board away from the reader (degrees from vertical).
@export_range(0.0, 80.0, 1.0) var tilt_degrees := 35.0:
	set(v): tilt_degrees = v; mesh_changed()

static var _wood_mat: StandardMaterial3D
static var _paper_mat: StandardMaterial3D

static func _shared_materials() -> Array[StandardMaterial3D]:
	if _wood_mat == null:
		_wood_mat = StandardMaterial3D.new()
		_wood_mat.albedo_color = Color(0.16, 0.13, 0.11)
		_wood_mat.roughness = 0.7
	if _paper_mat == null:
		_paper_mat = StandardMaterial3D.new()
		_paper_mat.albedo_color = Color(0.93, 0.9, 0.82)
		_paper_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return [_wood_mat, _paper_mat]

func plan_kind() -> String:
	return "note"

func shape_key() -> Array:
	return [plaque_size]

func plan_outline() -> PackedVector2Array:
	var h := Vector2(plaque_size.x * 0.5, 0.25)
	return PackedVector2Array([to_plan(Vector3(-h.x, 0, -h.y)), to_plan(Vector3(h.x, 0, -h.y)), to_plan(Vector3(h.x, 0, h.y)), to_plan(Vector3(-h.x, 0, h.y))])

## Card text on the plan.
func plan_label() -> String:
	return ("%s  %s" % [number, title]).strip_edges()

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()
	if not Engine.is_editor_hint() and not show_in_game:
		return
	# Lectern: a post and a board leaning back from the reader (who stands on local +Z).
	var tilt := deg_to_rad(-tilt_degrees)
	var board_y := stand_height + plaque_size.y * 0.5 * cos(tilt)
	var shared := _shared_materials()
	var wood := shared[0]
	var post := MeshInstance3D.new()
	post.name = "Post"
	var pm := BoxMesh.new()
	pm.size = Vector3(0.08, board_y, 0.08)
	post.mesh = pm
	post.material_override = wood
	post.position = Vector3(0, board_y * 0.5, -0.05)
	add_child(post)
	# Everything on the board hangs off one tilted pivot, so "in front of the board" stays
	# along the board's own normal.
	var page := Node3D.new()
	page.name = "Page"
	page.position = Vector3(0, board_y, -0.05)
	page.rotation.x = tilt
	add_child(page)
	var board := MeshInstance3D.new()
	board.name = "Board"
	var bm := BoxMesh.new()
	bm.size = Vector3(plaque_size.x + 0.08, plaque_size.y + 0.08, 0.04)
	board.mesh = bm
	board.material_override = wood
	page.add_child(board)
	var face := MeshInstance3D.new()
	face.name = "Face"
	var fm := QuadMesh.new()
	fm.size = plaque_size
	face.mesh = fm
	var paper := shared[1]
	face.material_override = paper
	face.position = Vector3(0, 0, 0.021)
	page.add_child(face)
	var stripe := MeshInstance3D.new()
	stripe.name = "Stripe"
	var sm := QuadMesh.new()
	sm.size = Vector2(plaque_size.x, 0.05)
	stripe.mesh = sm
	var ink := StandardMaterial3D.new()
	ink.albedo_color = accent
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stripe.material_override = ink
	stripe.position = Vector3(0, plaque_size.y * 0.5 - 0.025, 0.022)
	page.add_child(stripe)
	var head := _label("Title", ("%s  %s" % [number, title]).strip_edges(), 0.0034, 48, Color(0.1, 0.09, 0.08))
	head.position = Vector3(-plaque_size.x * 0.5 + 0.07, plaque_size.y * 0.5 - 0.08, 0.024)
	page.add_child(head)
	if body != "":
		var text := _label("Body", body, 0.0023, 32, Color(0.18, 0.16, 0.14))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.width = (plaque_size.x - 0.14) / text.pixel_size
		text.position = Vector3(-plaque_size.x * 0.5 + 0.07, plaque_size.y * 0.5 - 0.3, 0.024)
		page.add_child(text)

func _label(part: String, s: String, px: float, font_size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.name = part
	l.text = s
	l.pixel_size = px
	l.font_size = font_size
	l.modulate = color
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.line_spacing = 2.0
	l.render_priority = 110  # after full-screen passes (ink, essence): text stays legible
	return l

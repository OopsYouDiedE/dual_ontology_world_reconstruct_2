@tool
class_name EnvFieldPiece3D
extends "res://world/structure/StructurePiece3D.gd"
## Base of every authored environment-field source (world/environment/Env*3D). A source is a
## structure piece like a wall or a trigger: placed and resized in the 3D viewport or on the
## 2D-tab plan, tuned in the Inspector, saved in the level scene. It only answers the
## AcademyEnvironmentSystem's duck-typed queries for its `env_kind()`; instruments never read
## it directly. Editor markers are generated (never saved); `show_in_game` keeps them in play.

const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")

@export var enabled := true:
	set(v): enabled = v; _field_changed()
## Also draw the editor marker while the game runs (testbed, debug views).
@export var show_in_game := false:
	set(v): show_in_game = v; mesh_changed()

func _enter_tree() -> void:
	add_to_group(EnvSystem.SOURCE_GROUP)

func env_kind() -> String:
	return ""

func plan_kind() -> String:
	return "env"

## Short tag on the plan and over the 3D marker.
func plan_label() -> String:
	return str(name)

## Marker colour per family (phi orange, tide teal, metric violet, boundary blue, presence grey).
func env_color() -> Color:
	return Color(1.0, 0.55, 0.25)

func _field_changed() -> void:
	mesh_changed()
	if is_inside_tree():
		var sys := EnvSystem.of(self)
		if sys != null:
			sys.refresh()

func show_markers() -> bool:
	return Engine.is_editor_hint() or show_in_game

func clear_generated() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

## Mark a generated helper so the editor adopts clicks on it but never saves it.
func add_generated(node: Node) -> void:
	node.set_meta(GENERATED_META, true)
	add_child(node)

func marker_material(alpha := 0.22) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var c := env_color()
	mat.albedo_color = Color(c.r, c.g, c.b, alpha)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = alpha < 0.2
	return mat

func add_tag(text: String, height: float) -> Label3D:
	var tag := Label3D.new()
	tag.name = "EnvTag"
	tag.text = text
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.pixel_size = 0.0035
	tag.modulate = env_color().lightened(0.35)
	tag.position = Vector3(0, height, 0)
	add_generated(tag)
	return tag

func add_sphere_marker(radius: float, at := Vector3.ZERO, alpha := 0.16) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	mesh.material = marker_material(alpha)
	var mi := MeshInstance3D.new()
	mi.name = "EnvMarker"
	mi.set_meta(&"_editor_no_pick", true)
	mi.mesh = mesh
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_generated(mi)

## Circle outline on the plan around the node.
func circle_outline(radius: float, centre := Vector3.ZERO, segments := 20) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		out.append(to_plan(centre + Vector3(cos(a) * radius, 0, sin(a) * radius)))
	return out

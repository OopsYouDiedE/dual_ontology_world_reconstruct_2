extends RefCounted
class_name RuleGizmo
## Drawings shared by the world-rule nodes (branch cuts, ports, anchors, rule badges): made when
## the node enters the tree and never owned, so they are never saved into a scene. They show in
## the editor viewport; in the game they stay hidden until the F2 blueprint turns them on
## (WorldRuleHost.set_debug_visible).

const GROUP := &"rule_debug_visual"

static func material(color: Color, see_through := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.vertex_color_use_as_albedo = false
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = see_through
	m.render_priority = 2
	return m

## Line segments (pairs of points) in the owner's local space.
static func lines(points: PackedVector3Array, color: Color) -> MeshInstance3D:
	var im := ImmediateMesh.new()
	if points.size() >= 2:
		im.surface_begin(Mesh.PRIMITIVE_LINES, material(color))
		for p in points:
			im.surface_add_vertex(p)
		im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## A rectangle in the local XY plane (x centred, y from 0 up), filled faintly, with its outline and
## an arrow along local +Z from its centre (the "plus" way through it).
static func sheet(size: Vector2, color: Color, arrow := 0.8) -> Node3D:
	var root := Node3D.new()
	var quad := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	quad.mesh = q
	quad.position = Vector3(0, size.y * 0.5, 0)
	quad.material_override = material(Color(color, 0.16), false)
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(quad)
	var h := size.x * 0.5
	var c := Vector3(0, size.y * 0.5, 0)
	var pts := PackedVector3Array([
		Vector3(-h, 0, 0), Vector3(h, 0, 0), Vector3(h, 0, 0), Vector3(h, size.y, 0),
		Vector3(h, size.y, 0), Vector3(-h, size.y, 0), Vector3(-h, size.y, 0), Vector3(-h, 0, 0),
	])
	if arrow > 0.0:
		var tip := c + Vector3(0, 0, arrow)
		pts.append_array(PackedVector3Array([c, tip, tip, tip + Vector3(0.15, 0, -0.2), tip, tip + Vector3(-0.15, 0, -0.2)]))
	root.add_child(lines(pts, color))
	return root

## The twelve edges of a box (local, centred on `offset`).
static func box(size: Vector3, offset: Vector3, color: Color) -> MeshInstance3D:
	var h := size * 0.5
	var c := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z),
		Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z),
	]
	var pts := PackedVector3Array()
	for e in [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4], [0, 4], [1, 5], [2, 6], [3, 7]]:
		pts.append(offset + c[e[0]])
		pts.append(offset + c[e[1]])
	return lines(pts, color)

static func label(text: String, color: Color, pixel_size := 0.0035) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.outline_size = 10
	l.font_size = 40
	l.pixel_size = pixel_size
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.render_priority = 3
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

## Put `visual` under `host` as its (only) drawing called `node_name`: replaces an older one,
## never owned (never saved), visible in the editor, hidden in the game until debug is on.
static func attach(host: Node, visual: Node3D, node_name := "RuleGizmo") -> Node3D:
	var old := host.get_node_or_null(NodePath(node_name))
	if old != null:
		host.remove_child(old)
		old.free()
	visual.name = node_name
	visual.add_to_group(GROUP)
	host.add_child(visual, false, Node.INTERNAL_MODE_BACK)
	visual.visible = Engine.is_editor_hint() or _debug_on(host)
	return visual

static func _debug_on(host: Node) -> bool:
	return host.is_inside_tree() and bool(host.get_tree().get_meta(&"rule_debug_visible", false))

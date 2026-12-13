extends Node3D
## A physical print has no controller or live viewport. Only the captured texture
## and the position on its supporting wall survive placement.
const BORDER := 0.055
const HEIGHT := 1.08
var half_width := 0.0
var along := 0.0
var wall: SmartWall3D


func _init(paper: Material, aspect: float) -> void:
	half_width = HEIGHT * aspect * 0.5 + BORDER
	var back := StandardMaterial3D.new()
	back.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	back.albedo_color = Color("ededed")
	var wood := StandardMaterial3D.new()
	wood.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wood.albedo_color = Color("282828")
	_layer(Vector2(half_width*2 + 0.05, HEIGHT + 2*BORDER + 0.05), 0.0, wood)
	_layer(Vector2(half_width*2, HEIGHT + 2*BORDER), 0.005, back)
	_layer(Vector2(HEIGHT * aspect, HEIGHT), 0.01, paper)


func _layer(size: Vector2, offset: float, paint: Material) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var layer := MeshInstance3D.new()
	layer.mesh = quad
	layer.position.z = offset
	layer.material_override = paint
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.set_meta(&"whitebox_preserve", true)
	add_child(layer)


func hang(level: Node, site: Dictionary) -> void:
	name = "PhotoPrint"
	wall = site.wall
	along = site.along
	level.add_child(self, true)
	global_transform = site.pose
	add_to_group(&"photo_prints")
	show()


func overlaps(target: SmartWall3D, offset: float, margin: float) -> bool:
	return wall == target and absf(offset - along) < margin + half_width + 0.065

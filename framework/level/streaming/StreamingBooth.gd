extends Node3D
class_name StreamingBooth
## Sealed swap booth: a small closed room with one sliding door. Two booths built with identical shells and
## lighting are paired by StreamingWorld; when the player walks past the centre of one booth the world moves
## them to the same spot of its twin, turned 180 degrees. Both views are the same blank wall, so the jump is
## invisible -- this is how a non-Euclidean zone (the temporal fold) is entered without a cut or a black screen.
##
## Frame: origin at the floor centre; the door is on the +Z face, the player walks in along -Z.

const WALL_T: float = 0.14

var size: Vector3 = Vector3(2.4, 2.7, 2.6)       # inner clear width, height, length
var door_width: float = 1.6
var door_h: float = 2.3
var open_amount: float = 0.0                       # 0 closed .. 1 open
var target_open: float = 0.0
var hold_closed: float = 0.0                       # seconds the door is forced shut (after arriving)
var _leaf: AnimatableBody3D = null
var _leaf_col: CollisionShape3D = null
var _door_light: OmniLight3D = null


func build(wall_mat: Material, trim_mat: Material, light_color: Color) -> StreamingBooth:
	var w := size.x
	var h := size.y
	var l := size.z
	_box("Floor", Vector3(w + 2.0 * WALL_T, WALL_T, l + 2.0 * WALL_T), Vector3(0, -WALL_T * 0.5, 0), trim_mat)
	_box("Ceiling", Vector3(w + 2.0 * WALL_T, WALL_T, l + 2.0 * WALL_T), Vector3(0, h + WALL_T * 0.5, 0), wall_mat)
	_box("WallL", Vector3(WALL_T, h, l + 2.0 * WALL_T), Vector3(-(w + WALL_T) * 0.5, h * 0.5, 0), wall_mat)
	_box("WallR", Vector3(WALL_T, h, l + 2.0 * WALL_T), Vector3((w + WALL_T) * 0.5, h * 0.5, 0), wall_mat)
	_box("WallBack", Vector3(w, h, WALL_T), Vector3(0, h * 0.5, -(l + WALL_T) * 0.5), wall_mat)
	# front face: two jamb pillars + lintel around the sliding leaf
	var jamb_w := (w - door_width) * 0.5
	var fz := (l + WALL_T) * 0.5
	if jamb_w > 0.01:
		_box("JambL", Vector3(jamb_w, h, WALL_T), Vector3(-(door_width + jamb_w) * 0.5, h * 0.5, fz), wall_mat)
		_box("JambR", Vector3(jamb_w, h, WALL_T), Vector3((door_width + jamb_w) * 0.5, h * 0.5, fz), wall_mat)
	_box("Lintel", Vector3(door_width, h - door_h, WALL_T), Vector3(0, door_h + (h - door_h) * 0.5, fz), wall_mat)
	# leaf: same material as the walls so a closed booth reads as a blank room
	_leaf = AnimatableBody3D.new()
	_leaf.name = "DoorLeaf"
	_leaf.sync_to_physics = true
	_leaf.collision_layer = 1
	_leaf.collision_mask = 1
	_leaf.position = Vector3(0, door_h * 0.5, fz)
	add_child(_leaf)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(door_width, door_h, WALL_T)
	mi.mesh = bm
	mi.material_override = wall_mat
	_leaf.add_child(mi)
	_leaf_col = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	_leaf_col.shape = bs
	_leaf.add_child(_leaf_col)
	var lamp := OmniLight3D.new()
	lamp.name = "BoothLamp"
	lamp.position = Vector3(0, h - 0.35, 0)
	lamp.light_color = light_color
	lamp.light_energy = 1.4
	lamp.omni_range = 4.5
	lamp.shadow_enabled = false
	add_child(lamp)
	return self


func _box(node_name: String, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	body.add_child(cs)
	add_child(body)


func step(delta: float) -> void:
	hold_closed = maxf(0.0, hold_closed - delta)
	var goal := 0.0 if hold_closed > 0.0 else target_open
	open_amount = move_toward(open_amount, goal, delta * 2.6)
	if _leaf != null:
		# the leaf slides up into the lintel
		_leaf.position.y = door_h * 0.5 + open_amount * (door_h - 0.05)
		_leaf_col.disabled = open_amount > 0.6
		_leaf.visible = open_amount < 0.98


## Player position in the booth frame (x right, z toward the door).
func to_local_point(world_pos: Vector3) -> Vector3:
	return global_transform.affine_inverse() * world_pos

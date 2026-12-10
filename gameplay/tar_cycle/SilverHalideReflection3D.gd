class_name SilverHalideReflection3D
extends Node3D

## 超时/死亡后原地固化的「本人银盐倒影 + 全部遗落道具」
## 采用深水银核 + 亮银边负片剪影，配合地面浅暗银渍环，在亮白模与暗焦油下皆一眼可辨

signal items_reclaimed(item_ids: Array[StringName])

@export var dropped_item_ids: Array[StringName] = []
@export var reclaim_radius: float = 2.0

func setup(anchor_transform: Transform3D, items: Array[StringName], shader_mat: ShaderMaterial) -> void:
	global_transform = anchor_transform
	dropped_item_ids = items.duplicate()
	_build_whitebox_cast(shader_mat)

func _add_part(mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	add_child(mi)

func _build_whitebox_cast(shader_mat: ShaderMaterial) -> void:
	for c in get_children():
		c.queue_free()

	# 地面银盐定影接触环（锚定脚下位置，消除漂浮感）
	var ring := CylinderMesh.new()
	ring.top_radius = 0.95
	ring.bottom_radius = 0.95
	ring.height = 0.012
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.08, 0.085, 0.095, 0.72)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.roughness = 0.12
	_add_part(ring, Vector3(0.0, 0.008, 0.0), Vector3.ZERO, ring_mat)

	# 清晰可读的人形白模剪影（双腿 + 躯干 + 双肩手臂 + 微前倾头部，定格冲刺姿态）
	var leg := CapsuleMesh.new()
	leg.radius = 0.085
	leg.height = 0.76
	_add_part(leg, Vector3(-0.14, 0.38, 0.08), Vector3(14.0, 0.0, 0.0), shader_mat)
	_add_part(leg, Vector3(0.14, 0.38, -0.10), Vector3(-16.0, 0.0, 0.0), shader_mat)

	var torso := CapsuleMesh.new()
	torso.radius = 0.19
	torso.height = 0.72
	_add_part(torso, Vector3(0.0, 1.05, -0.04), Vector3(-14.0, 0.0, 0.0), shader_mat)

	var arm := CapsuleMesh.new()
	arm.radius = 0.065
	arm.height = 0.62
	_add_part(arm, Vector3(-0.28, 1.02, -0.16), Vector3(-38.0, 0.0, 12.0), shader_mat)
	_add_part(arm, Vector3(0.28, 0.96, 0.06), Vector3(22.0, 0.0, -10.0), shader_mat)

	var head := SphereMesh.new()
	head.radius = 0.155
	head.height = 0.31
	_add_part(head, Vector3(0.0, 1.56, -0.14), Vector3.ZERO, shader_mat)

	# 周边散落的全部遗落道具白模体（不同几何形状方便一眼看出是遗落物品）
	var count := maxi(dropped_item_ids.size(), 1)
	for i in range(mini(dropped_item_ids.size(), 6)):
		var mesh: Mesh
		if i % 2 == 0:
			var box := BoxMesh.new()
			box.size = Vector3(0.28, 0.18, 0.22)
			mesh = box
		else:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.09
			cyl.bottom_radius = 0.09
			cyl.height = 0.28
			mesh = cyl
		var angle := TAU * float(i) / float(count) + 0.45
		_add_part(mesh, Vector3(cos(angle) * 0.76, 0.12, sin(angle) * 0.76), Vector3(0.0, rad_to_deg(angle), 0.0), shader_mat)

func try_reclaim(player_pos: Vector3) -> Array[StringName]:
	if player_pos.distance_to(global_position) > reclaim_radius:
		return []
	var recovered := dropped_item_ids.duplicate()
	dropped_item_ids.clear()
	items_reclaimed.emit(recovered)
	queue_free()
	return recovered

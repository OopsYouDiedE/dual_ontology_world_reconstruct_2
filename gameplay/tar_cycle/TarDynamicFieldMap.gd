class_name TarDynamicFieldMap
extends RefCounted

## 高分辨率动态“厚度 + 流向 + 表面高度”脏矩形局部更新场贴图（Godot 4.8，默认 256×256）
## - R: wetness_potential ∈ [0, 1]（经 3×3 平滑滤波的墙角缝隙 + 低洼汇流权重，消除低分辨率块状锯齿）
## - G: flow_dir.x 编码为 0.5 + dir.x * 0.5（实时重力坡度 + 平地排水流向）
## - B: flow_dir.z 编码为 0.5 + dir.z * 0.5
## - A: world_surface_y（真实世界表面高度米数，严格排除高墙与天花板）
## 当拼图物块移动、旋转或机关升降时，仅在脏矩形内局部重算并上传纹理（单次 < 1.0ms）。

const _DX8: PackedInt32Array = [1, -1, 0, 0, 1, -1, 1, -1]
const _DZ8: PackedInt32Array = [0, 0, 1, -1, 1, 1, -1, -1]

var bounds_min_xz: Vector2 = Vector2(-9.0, -18.0)
var bounds_max_xz: Vector2 = Vector2(9.0, 4.0)
var resolution: int = 256
var ceiling_y: float = 4.8
var floor_min_y: float = -0.5

var _static_boxes: Array[AABB] = []
var _dynamic_boxes: Dictionary = {} # StringName -> { "aabb": AABB, "active": bool }
var _dirty_rects: Array[Rect2i] = []

var _heights: PackedFloat32Array = PackedFloat32Array()
var _wall_mask: PackedByteArray = PackedByteArray()
var _thickness_raw: PackedFloat32Array = PackedFloat32Array()
var _thickness: PackedFloat32Array = PackedFloat32Array()
var _flow_x: PackedFloat32Array = PackedFloat32Array()
var _flow_z: PackedFloat32Array = PackedFloat32Array()
var _pixel_bytes: PackedByteArray = PackedByteArray()

var _image: Image
var _texture: ImageTexture

var last_update_ms: float = 0.0
var last_dirty_cells: int = 0
var total_partial_updates: int = 0


func initialize(
	p_bounds_min: Vector2,
	p_bounds_max: Vector2,
	p_res: int = 256,
	p_ceiling_y: float = 4.8,
	p_floor_min_y: float = -0.5
) -> ImageTexture:
	bounds_min_xz = p_bounds_min
	bounds_max_xz = p_bounds_max
	resolution = maxi(p_res, 64)
	ceiling_y = p_ceiling_y
	floor_min_y = p_floor_min_y

	var total: int = resolution * resolution
	_heights.resize(total)
	_wall_mask.resize(total)
	_thickness_raw.resize(total)
	_thickness.resize(total)
	_flow_x.resize(total)
	_flow_z.resize(total)
	_pixel_bytes.resize(total * 4)

	_image = Image.create_from_data(resolution, resolution, false, Image.FORMAT_RGBA8, _pixel_bytes)
	_texture = ImageTexture.create_from_image(_image)
	return _texture


func get_texture() -> ImageTexture:
	return _texture


func get_bounds_vec4() -> Vector4:
	var c: Vector2 = (bounds_min_xz + bounds_max_xz) * 0.5
	var s: Vector2 = bounds_max_xz - bounds_min_xz
	return Vector4(c.x, c.y, s.x, s.y)


func register_static_meshes(root_node: Node3D) -> void:
	_static_boxes.clear()
	_collect_boxes_recursive(root_node, _static_boxes)
	mark_full_dirty()
	flush_dirty_rects()


func register_or_update_dynamic_box(id: StringName, new_aabb: AABB, active: bool = true) -> void:
	var dirty_aabb: AABB = new_aabb
	if _dynamic_boxes.has(id):
		var old_entry: Dictionary = _dynamic_boxes[id]
		var old_aabb: AABB = old_entry["aabb"]
		var old_active: bool = old_entry["active"]
		if old_active == active and old_aabb.position.distance_squared_to(new_aabb.position) < 0.0064 and old_aabb.size.distance_squared_to(new_aabb.size) < 0.0064:
			return
		dirty_aabb = old_aabb.merge(new_aabb)

	_dynamic_boxes[id] = { "aabb": new_aabb, "active": active }
	mark_dirty_world_aabb(dirty_aabb, 0.32)


func mark_full_dirty() -> void:
	_dirty_rects.clear()
	_dirty_rects.append(Rect2i(0, 0, resolution, resolution))


func mark_dirty_world_aabb(world_aabb: AABB, pad_m: float = 0.55) -> void:
	var min_x: float = world_aabb.position.x - pad_m
	var max_x: float = world_aabb.end.x + pad_m
	var min_z: float = world_aabb.position.z - pad_m
	var max_z: float = world_aabb.end.z + pad_m

	var size_xz: Vector2 = (bounds_max_xz - bounds_min_xz).max(Vector2(0.01, 0.01))
	var x0: int = clampi(int(floor((min_x - bounds_min_xz.x) / size_xz.x * float(resolution))), 0, resolution - 1)
	var x1: int = clampi(int(ceil((max_x - bounds_min_xz.x) / size_xz.x * float(resolution))), 0, resolution - 1)
	var z0: int = clampi(int(floor((min_z - bounds_min_xz.y) / size_xz.y * float(resolution))), 0, resolution - 1)
	var z1: int = clampi(int(ceil((max_z - bounds_min_xz.y) / size_xz.y * float(resolution))), 0, resolution - 1)

	_dirty_rects.append(Rect2i(x0, z0, maxi(1, x1 - x0 + 1), maxi(1, z1 - z0 + 1)))


func flush_dirty_rects() -> bool:
	if _dirty_rects.is_empty() or _image == null:
		last_dirty_cells = 0
		last_update_ms = 0.0
		return false

	var t0: int = Time.get_ticks_usec()

	var merged: Rect2i = _dirty_rects[0]
	for i: int in range(1, _dirty_rects.size()):
		merged = merged.merge(_dirty_rects[i])
	_dirty_rects.clear()

	# 3-cell halo guarantees seamless gradient & 3x3 smoothing continuity across dirty borders
	var rx0: int = maxi(0, merged.position.x - 3)
	var rz0: int = maxi(0, merged.position.y - 3)
	var rx1: int = mini(resolution - 1, merged.end.x + 2)
	var rz1: int = mini(resolution - 1, merged.end.y + 2)

	_rasterize_region(rx0, rz0, rx1, rz1)
	_solve_region(rx0, rz0, rx1, rz1)
	_smooth_thickness_region(rx0, rz0, rx1, rz1)

	for z: int in range(rz0, rz1 + 1):
		var row: int = z * resolution
		for x: int in range(rx0, rx1 + 1):
			var idx: int = row + x
			var off: int = idx * 4
			_pixel_bytes[off] = clampi(int(_thickness[idx] * 255.0), 0, 255)
			_pixel_bytes[off + 1] = clampi(int((0.5 + _flow_x[idx] * 0.5) * 255.0), 0, 255)
			_pixel_bytes[off + 2] = clampi(int((0.5 + _flow_z[idx] * 0.5) * 255.0), 0, 255)
			_pixel_bytes[off + 3] = clampi(int(clampf(_heights[idx] * 0.25, 0.0, 1.0) * 255.0), 0, 255)

	_image.set_data(resolution, resolution, false, Image.FORMAT_RGBA8, _pixel_bytes)
	_texture.update(_image)

	last_dirty_cells = (rx1 - rx0 + 1) * (rz1 - rz0 + 1)
	last_update_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	total_partial_updates += 1
	return true


func _rasterize_region(rx0: int, rz0: int, rx1: int, rz1: int) -> void:
	var size_x: float = maxf(bounds_max_xz.x - bounds_min_xz.x, 0.01)
	var size_z: float = maxf(bounds_max_xz.y - bounds_min_xz.y, 0.01)
	var cell_x: float = size_x / float(resolution)
	var cell_z: float = size_z / float(resolution)
	var ceil_limit: float = ceiling_y - 0.15

	for z: int in range(rz0, rz1 + 1):
		var row: int = z * resolution
		for x: int in range(rx0, rx1 + 1):
			var idx: int = row + x
			_heights[idx] = 0.0
			_wall_mask[idx] = 0

	var dirty_world_min := Vector2(bounds_min_xz.x + float(rx0) * cell_x, bounds_min_xz.y + float(rz0) * cell_z)
	var dirty_world_max := Vector2(bounds_min_xz.x + float(rx1 + 1) * cell_x, bounds_min_xz.y + float(rz1 + 1) * cell_z)

	for box: AABB in _static_boxes:
		_rasterize_single_box(box, dirty_world_min, dirty_world_max, rx0, rz0, rx1, rz1, cell_x, cell_z, ceil_limit)

	for key in _dynamic_boxes.keys():
		var entry: Dictionary = _dynamic_boxes[key]
		if bool(entry["active"]):
			var box: AABB = entry["aabb"]
			_rasterize_single_box(box, dirty_world_min, dirty_world_max, rx0, rz0, rx1, rz1, cell_x, cell_z, ceil_limit)


func _rasterize_single_box(
	box: AABB,
	d_min: Vector2,
	d_max: Vector2,
	rx0: int,
	rz0: int,
	rx1: int,
	rz1: int,
	cell_x: float,
	cell_z: float,
	ceil_limit: float
) -> void:
	if box.end.x < d_min.x or box.position.x > d_max.x or box.end.z < d_min.y or box.position.z > d_max.y:
		return
	if box.position.y >= ceil_limit:
		return

	var bx0: int = maxi(rx0, int(floor((box.position.x - bounds_min_xz.x) / cell_x)))
	var bx1: int = mini(rx1, int(ceil((box.end.x - bounds_min_xz.x) / cell_x)) - 1)
	var bz0: int = maxi(rz0, int(floor((box.position.z - bounds_min_xz.y) / cell_z)))
	var bz1: int = mini(rz1, int(ceil((box.end.z - bounds_min_xz.y) / cell_z)) - 1)

	var is_tall_wall: bool = box.size.y >= 2.2 and box.end.y >= 2.0
	var top_y: float = box.end.y

	for z: int in range(bz0, bz1 + 1):
		var row: int = z * resolution
		for x: int in range(bx0, bx1 + 1):
			var idx: int = row + x
			if is_tall_wall:
				_wall_mask[idx] = 1
			elif top_y > _heights[idx] and top_y < ceil_limit:
				_heights[idx] = top_y


func _solve_region(rx0: int, rz0: int, rx1: int, rz1: int) -> void:
	var res: int = resolution
	var step_stride: int = 2 # Check 2 cells out (~14cm) at 256x256 for crisp corner/step detection
	for z: int in range(rz0, rz1 + 1):
		var row: int = z * res
		for x: int in range(rx0, rx1 + 1):
			var idx: int = row + x
			var h_c: float = _heights[idx]

			var wall_adj: int = 0
			var step_adj: int = 0
			var avg_h: float = 0.0
			var cnt: int = 0
			for d: int in range(8):
				var nx: int = clampi(x + _DX8[d] * step_stride, 0, res - 1)
				var nz: int = clampi(z + _DZ8[d] * step_stride, 0, res - 1)
				var n_idx: int = nz * res + nx
				if _wall_mask[n_idx] == 1:
					wall_adj += 1
				else:
					var nh: float = _heights[n_idx]
					avg_h += nh
					cnt += 1
					if absf(nh - h_c) > 0.14:
						step_adj += 1

			var crevice: float = 0.0
			if wall_adj >= 3:
				crevice = 0.92
			elif wall_adj >= 1 or step_adj >= 2:
				crevice = 0.68
			elif step_adj >= 1:
				crevice = 0.38

			var local_dep: float = 0.0
			if cnt > 0:
				local_dep = clampf((avg_h / float(cnt) - h_c) * 1.5, 0.0, 0.50)
			var low_bonus: float = clampf(1.0 - h_c * 0.45, 0.10, 1.0) * 0.44

			_thickness_raw[idx] = clampf(crevice * 0.52 + local_dep + low_bonus, 0.04, 1.0)

			var xl: int = maxi(0, x - 1)
			var xr: int = mini(res - 1, x + 1)
			var zu: int = maxi(0, z - 1)
			var zd: int = mini(res - 1, z + 1)
			var hl: float = _heights[row + xl] if _wall_mask[row + xl] == 0 else h_c + 0.25
			var hr: float = _heights[row + xr] if _wall_mask[row + xr] == 0 else h_c + 0.25
			var hu: float = _heights[zu * res + x] if _wall_mask[zu * res + x] == 0 else h_c + 0.25
			var hd: float = _heights[zd * res + x] if _wall_mask[zd * res + x] == 0 else h_c + 0.25

			var gx: float = -(hr - hl)
			var gz: float = -(hd - hu)
			var glen: float = sqrt(gx * gx + gz * gz)
			if glen > 0.012:
				_flow_x[idx] = gx / glen
				_flow_z[idx] = gz / glen
			else:
				_flow_x[idx] = 0.0
				_flow_z[idx] = 0.25


func _smooth_thickness_region(rx0: int, rz0: int, rx1: int, rz1: int) -> void:
	var res: int = resolution
	for z: int in range(rz0, rz1 + 1):
		var zu: int = maxi(0, z - 1)
		var zd: int = mini(res - 1, z + 1)
		var row_u: int = zu * res
		var row_c: int = z * res
		var row_d: int = zd * res
		for x: int in range(rx0, rx1 + 1):
			var xl: int = maxi(0, x - 1)
			var xr: int = mini(res - 1, x + 1)
			# 3x3 Gaussian-weighted smoothing kernel (1-2-1 / 2-4-2 / 1-2-1) / 16
			var sum: float = (
				_thickness_raw[row_u + xl] + 2.0 * _thickness_raw[row_u + x] + _thickness_raw[row_u + xr] +
				2.0 * _thickness_raw[row_c + xl] + 4.0 * _thickness_raw[row_c + x] + 2.0 * _thickness_raw[row_c + xr] +
				_thickness_raw[row_d + xl] + 2.0 * _thickness_raw[row_d + x] + _thickness_raw[row_d + xr]
			)
			_thickness[row_c + x] = sum * 0.0625


func _collect_boxes_recursive(node: Node, out_boxes: Array[AABB]) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.visible:
			var local_aabb: AABB = mi.mesh.get_aabb()
			var world_aabb: AABB = mi.global_transform * local_aabb
			out_boxes.append(world_aabb)
	for child in node.get_children():
		_collect_boxes_recursive(child, out_boxes)

extends RefCounted

## 轻量级脏矩形局部更新黑焦油厚度与流向贴图（96×96 / 128×128 RGBA）
## - R 通道：thickness / wetness_weight ∈ [0, 1]（墙角缝隙 + 汇流厚度 + 局部低洼度）
## - G/B 通道：flow_dir.xz 编码为 0.5 + dir * 0.5（重力坡度 + 平地排水流向）
## - A 通道：elevation_norm ∈ [0, 1]（归一化表面高度）
## 当拼图物块移动、旋转或机关升降时，无需全图重烘，仅调用 mark_dirty_aabb() 标记旧/新包围盒，
## flush_dirty_rects() 仅重算受影响的少数像素并局部更新 ImageTexture（单次 < 0.3ms）。

const _DX4: PackedInt32Array = [1, -1, 0, 0]
const _DZ4: PackedInt32Array = [0, 0, 1, -1]

var bounds_min_xz: Vector2 = Vector2(-9.0, -18.0)
var bounds_max_xz: Vector2 = Vector2(9.0, 4.0)
var resolution: int = 96
var ceiling_y: float = 4.8
var floor_min_y: float = -0.5

var _heights: PackedFloat32Array = PackedFloat32Array()
var _wall_mask: PackedByteArray = PackedByteArray()
var _static_boxes: Array[AABB] = []
var _dynamic_boxes: Dictionary = {} # key -> AABB
var _dirty_rects: Array[Rect2i] = []

var _image: Image
var _texture: ImageTexture
var last_update_ms: float = 0.0
var last_dirty_cells: int = 0
var _min_h: float = 0.0
var _max_h: float = 1.6


func initialize_from_scene(static_root: Node3D, p_min_xz: Vector2, p_max_xz: Vector2, p_res: int = 96, p_ceil_y: float = 4.8) -> ImageTexture:
	bounds_min_xz = p_min_xz
	bounds_max_xz = p_max_xz
	resolution = maxi(p_res, 16)
	ceiling_y = p_ceil_y

	_static_boxes.clear()
	_collect_mesh_aabbs(static_root, _static_boxes)

	var total := resolution * resolution
	_heights.resize(total)
	_wall_mask.resize(total)

	_image = Image.create(resolution, resolution, false, Image.FORMAT_RGBAF)
	_texture = ImageTexture.create_from_image(_image)

	# Initial full-grid build
	_dirty_rects.clear()
	_dirty_rects.append(Rect2i(0, 0, resolution, resolution))
	flush_dirty_rects()
	return _texture


func get_texture() -> ImageTexture:
	return _texture


func update_dynamic_object(obj_id: StringName, new_aabb: AABB) -> void:
	if _dynamic_boxes.has(obj_id):
		var old_aabb: AABB = _dynamic_boxes[obj_id]
		if old_aabb.position.distance_squared_to(new_aabb.position) < 0.0004 and old_aabb.size.distance_squared_to(new_aabb.size) < 0.0004:
			return
		mark_dirty_aabb(old_aabb)
	_dynamic_boxes[obj_id] = new_aabb
	mark_dirty_aabb(new_aabb)


func remove_dynamic_object(obj_id: StringName) -> void:
	if _dynamic_boxes.has(obj_id):
		mark_dirty_aabb(_dynamic_boxes[obj_id])
		_dynamic_boxes.erase(obj_id)


func mark_dirty_aabb(aabb: AABB, pad_cells: int = 3) -> void:
	var size_xz := (bounds_max_xz - bounds_min_xz).max(Vector2(0.01, 0.01))
	var x0 := int(floor((aabb.position.x - bounds_min_xz.x) / size_xz.x * float(resolution))) - pad_cells
	var x1 := int(ceil((aabb.end.x - bounds_min_xz.x) / size_xz.x * float(resolution))) + pad_cells
	var z0 := int(floor((aabb.position.z - bounds_min_xz.y) / size_xz.y * float(resolution))) - pad_cells
	var z1 := int(ceil((aabb.end.z - bounds_min_xz.y) / size_xz.y * float(resolution))) + pad_cells

	x0 = clampi(x0, 0, resolution - 1)
	x1 = clampi(x1, 0, resolution - 1)
	z0 = clampi(z0, 0, resolution - 1)
	z1 = clampi(z1, 0, resolution - 1)
	if x1 >= x0 and z1 >= z0:
		_dirty_rects.append(Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1))


func flush_dirty_rects() -> bool:
	if _dirty_rects.is_empty() or _image == null:
		return false

	var t0 := Time.get_ticks_usec()

	# Merge dirty rects into a single tight bounding Rect2i for fast cache-local update
	var merged: Rect2i = _dirty_rects[0]
	for i in range(1, _dirty_rects.size()):
		merged = merged.merge(_dirty_rects[i])
	_dirty_rects.clear()

	var x0 := clampi(merged.position.x, 0, resolution - 1)
	var z0 := clampi(merged.position.y, 0, resolution - 1)
	var x1 := clampi(merged.end.x - 1, 0, resolution - 1)
	var z1 := clampi(merged.end.y - 1, 0, resolution - 1)

	# Gather active boxes overlapping the dirty region in XZ
	var size_xz := (bounds_max_xz - bounds_min_xz).max(Vector2(0.01, 0.01))
	var wx0 := bounds_min_xz.x + (float(x0) / float(resolution)) * size_xz.x
	var wx1 := bounds_min_xz.x + (float(x1 + 1) / float(resolution)) * size_xz.x
	var wz0 := bounds_min_xz.y + (float(z0) / float(resolution)) * size_xz.y
	var wz1 := bounds_min_xz.y + (float(z1 + 1) / float(resolution)) * size_xz.y

	var active_boxes: Array[AABB] = []
	for b in _static_boxes:
		if b.end.x >= wx0 and b.position.x <= wx1 and b.end.z >= wz0 and b.position.z <= wz1:
			active_boxes.append(b)
	for key in _dynamic_boxes.keys():
		var db: AABB = _dynamic_boxes[key]
		if db.end.x >= wx0 and db.position.x <= wx1 and db.end.z >= wz0 and db.position.z <= wz1:
			active_boxes.append(db)

	var cell_x := size_xz.x / float(resolution)
	var cell_z := size_xz.y / float(resolution)
	var ceil_limit := ceiling_y - 0.15

	# Pass 1: Rasterize heights & wall masks ONLY inside dirty rect
	for gz in range(z0, z1 + 1):
		var cz := bounds_min_xz.y + (float(gz) + 0.5) * cell_z
		var row_off := gz * resolution
		for gx in range(x0, x1 + 1):
			var cx := bounds_min_xz.x + (float(gx) + 0.5) * cell_x
			var h := 0.0
			var is_wall := 0
			for b in active_boxes:
				if cx >= b.position.x and cx <= b.end.x and cz >= b.position.z and cz <= b.end.z:
					if b.end.y >= ceil_limit:
						if b.position.y < ceil_limit - 0.5:
							is_wall = 1
					elif b.end.y > h and b.end.y >= floor_min_y:
						h = b.end.y
						if b.size.y >= 1.2 and (b.size.x <= 0.8 or b.size.z <= 0.8):
							is_wall = 1
			var idx := row_off + gx
			_heights[idx] = h
			_wall_mask[idx] = is_wall
			if is_wall == 0:
				_max_h = maxf(_max_h, h)

	var h_span := maxf(_max_h - _min_h, 0.05)

	# Pass 2: Compute crevice/thickness (R), gravity slope flow_dir (GB), elevation_norm (A) ONLY inside dirty rect
	for gz in range(z0, z1 + 1):
		var row_off := gz * resolution
		for gx in range(x0, x1 + 1):
			var idx := row_off + gx
			var h_c := _heights[idx]
			var wall_c := _wall_mask[idx]

			var xl := maxi(gx - 1, 0)
			var xr := mini(gx + 1, resolution - 1)
			var zd := maxi(gz - 1, 0)
			var zu := mini(gz + 1, resolution - 1)

			var hl := _heights[row_off + xl]
			var hr := _heights[row_off + xr]
			var hd := _heights[zd * resolution + gx]
			var hu := _heights[zu * resolution + gx]

			# Crevice detection: adjacent wall/pillar or sharp step jump
			var wall_adj := 0
			var step_jump := 0.0
			for k in range(4):
				var nx := clampi(gx + _DX4[k], 0, resolution - 1)
				var nz := clampi(gz + _DZ4[k], 0, resolution - 1)
				var nidx := nz * resolution + nx
				if _wall_mask[nidx] == 1:
					wall_adj += 1
				else:
					step_jump = maxf(step_jump, absf(_heights[nidx] - h_c))

			var crevice := 0.0
			if wall_c == 1:
				crevice = 0.95
			elif wall_adj >= 2:
				crevice = 1.0
			elif wall_adj == 1 or step_jump > 0.14:
				crevice = 0.82

			var avg_nb := (hl + hr + hd + hu) * 0.25
			var depression := clampf((avg_nb - h_c) * 2.5, 0.0, 1.0)
			var elev_norm := clampf((h_c - _min_h) / h_span, 0.0, 1.0)
			var thickness := clampf(crevice * 0.62 + (1.0 - elev_norm) * 0.34 + depression * 0.28, 0.0, 1.0)

			# Gravity downhill flow direction (-dH/dx, -dH/dz)
			var dhx := (hr - hl) / maxf(2.0 * cell_x, 0.01)
			var dhz := (hu - hd) / maxf(2.0 * cell_z, 0.01)
			var fdir := Vector2(-dhx, -dhz)
			if fdir.length_squared() > 0.0004:
				fdir = fdir.normalized() * clampf(fdir.length(), 0.25, 1.0)
			else:
				# Gentle drainage bias toward room center for flat floors
				var to_center := Vector2(0.0, -7.0) - Vector2(bounds_min_xz.x + (float(gx) + 0.5) * cell_x, bounds_min_xz.y + (float(gz) + 0.5) * cell_z)
				fdir = to_center.normalized() * 0.30 if to_center.length_squared() > 0.01 else Vector2(0.0, 0.25)

			_image.set_pixel(gx, gz, Color(thickness, 0.5 + fdir.x * 0.5, 0.5 + fdir.y * 0.5, elev_norm))

	_texture.update(_image)
	last_dirty_cells = (x1 - x0 + 1) * (z1 - z0 + 1)
	last_update_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	return true


func _collect_mesh_aabbs(node: Node, out_boxes: Array[AABB]) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.visible:
			var local_aabb := mi.mesh.get_aabb()
			var xf := mi.global_transform
			var corners := [
				Vector3(local_aabb.position.x, local_aabb.position.y, local_aabb.position.z),
				Vector3(local_aabb.end.x, local_aabb.position.y, local_aabb.position.z),
				Vector3(local_aabb.position.x, local_aabb.end.y, local_aabb.position.z),
				Vector3(local_aabb.end.x, local_aabb.end.y, local_aabb.position.z),
				Vector3(local_aabb.position.x, local_aabb.position.y, local_aabb.end.z),
				Vector3(local_aabb.end.x, local_aabb.position.y, local_aabb.end.z),
				Vector3(local_aabb.position.x, local_aabb.end.y, local_aabb.end.z),
				Vector3(local_aabb.end.x, local_aabb.end.y, local_aabb.end.z),
			]
			var wmin := xf * corners[0]
			var wmax := wmin
			for i in range(1, 8):
				var p := xf * corners[i]
				wmin = wmin.min(p)
				wmax = wmax.max(p)
			out_boxes.append(AABB(wmin, wmax - wmin))
	for c in node.get_children():
		_collect_mesh_aabbs(c, out_boxes)

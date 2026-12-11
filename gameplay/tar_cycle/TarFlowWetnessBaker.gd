class_name TarFlowWetnessBaker
extends RefCounted
## 黑焦油“一套流”室内多高低差场景自动化离线/启动期烘焙器（Godot 4.8 GDScript）
##
## 输出 4 通道 ImageTexture（UV 与 [bounds_min_xz, bounds_max_xz] 严格 1:1 对齐）：
## - R: wetness_weight ∈ [0, 1]（墙角/柱脚/台阶接缝 + 虚拟雨滴梯度下降汇流 + 局部低洼度，经 3x3 平滑）
## - G: flow_dir.x 编码为 0.5 + dir.x * 0.5（陡坡重力梯度 + 平地 BFS 排水场，无零向量停滞）
## - B: flow_dir.z 编码为 0.5 + dir.z * 0.5
## - A: elevation_norm ∈ [0, 1]（归一化地板高度 (h - min_h) / max(max_h - min_h, 0.01)）

const _INV_SQRT2: float = 0.70710678118
const _DX8: PackedInt32Array = [1, -1, 0, 0, 1, -1, 1, -1]
const _DZ8: PackedInt32Array = [0, 0, 1, -1, 1, 1, -1, -1]

var bounds_min_xz: Vector2 = Vector2(-8.0, -20.5)
var bounds_max_xz: Vector2 = Vector2(8.0, 3.5)
var ceiling_y: float = 4.2
var floor_min_y: float = -2.0
var resolution: int = 128
var image_format: Image.Format = Image.FORMAT_RGBAF

var ceiling_margin: float = 0.12
var crevice_height_jump: float = 0.15
var wall_height_threshold: float = 1.10
var crevice_edge_weight: float = 0.85
var crevice_corner_weight: float = 1.00
var crevice_spread_decay: float = 0.58

var crevice_mix_weight: float = 0.55
var flow_mix_weight: float = 0.42
var depression_mix_weight: float = 0.30
var flat_slope_epsilon: float = 0.02
var wetness_smooth_passes: int = 2
var flow_smooth_passes: int = 2

var last_bake_time_ms: float = 0.0
var last_min_height: float = 0.0
var last_max_height: float = 0.0


static func bake_from_boxes(
	boxes: Array[AABB],
	bounds_min: Vector2,
	bounds_max: Vector2,
	res: int = 128,
	p_ceiling_y: float = 4.2,
	p_floor_min_y: float = -2.0,
	format: Image.Format = Image.FORMAT_RGBAF
) -> ImageTexture:
	var baker = new()
	baker.bounds_min_xz = bounds_min
	baker.bounds_max_xz = bounds_max
	baker.resolution = maxi(res, 8)
	baker.ceiling_y = p_ceiling_y
	baker.floor_min_y = p_floor_min_y
	baker.image_format = format
	return baker.bake_boxes(boxes)


static func bake_from_scene_meshes(
	root_node: Node3D,
	bounds_min: Vector2,
	bounds_max: Vector2,
	res: int = 128,
	p_ceiling_y: float = 4.2,
	p_floor_min_y: float = -2.0,
	format: Image.Format = Image.FORMAT_RGBAF
) -> ImageTexture:
	var baker = new()
	baker.bounds_min_xz = bounds_min
	baker.bounds_max_xz = bounds_max
	baker.resolution = maxi(res, 8)
	baker.ceiling_y = p_ceiling_y
	baker.floor_min_y = p_floor_min_y
	baker.image_format = format
	return baker.bake_scene_meshes(root_node)


func bake_boxes(boxes: Array[AABB]) -> ImageTexture:
	var t0: int = Time.get_ticks_usec()
	var res: int = maxi(resolution, 8)
	var total: int = res * res

	var heights := PackedFloat32Array()
	heights.resize(total)
	heights.fill(-1e20)

	var valid := PackedByteArray()
	valid.resize(total)
	valid.fill(0)

	var wall_mask := PackedByteArray()
	wall_mask.resize(total)
	wall_mask.fill(0)

	var size_x: float = maxf(bounds_max_xz.x - bounds_min_xz.x, 0.001)
	var size_z: float = maxf(bounds_max_xz.y - bounds_min_xz.y, 0.001)
	var inv_cell_x: float = float(res) / size_x
	var inv_cell_z: float = float(res) / size_z
	var ceil_limit: float = ceiling_y - ceiling_margin

	for box in boxes:
		if box.size.x <= 0.0 or box.size.y <= 0.0 or box.size.z <= 0.0:
			continue
		var b_min: Vector3 = box.position
		var b_max: Vector3 = box.end
		if b_min.y >= ceil_limit or b_max.y < floor_min_y:
			continue
		if b_max.x < bounds_min_xz.x or b_min.x > bounds_max_xz.x:
			continue
		if b_max.z < bounds_min_xz.y or b_min.z > bounds_max_xz.y:
			continue

		var ix0: int = clampi(floori((b_min.x - bounds_min_xz.x) * inv_cell_x), 0, res - 1)
		var ix1: int = clampi(floori((b_max.x - bounds_min_xz.x) * inv_cell_x), 0, res - 1)
		var iz0: int = clampi(floori((b_min.z - bounds_min_xz.y) * inv_cell_z), 0, res - 1)
		var iz1: int = clampi(floori((b_max.z - bounds_min_xz.y) * inv_cell_z), 0, res - 1)

		var is_full_wall: bool = b_max.y >= ceil_limit
		var top_y: float = b_max.y

		for iz in range(iz0, iz1 + 1):
			var row_offset: int = iz * res
			for ix in range(ix0, ix1 + 1):
				var idx: int = row_offset + ix
				if is_full_wall:
					wall_mask[idx] = 1
					valid[idx] = 0
				elif wall_mask[idx] == 0:
					if valid[idx] == 0 or top_y > heights[idx]:
						heights[idx] = top_y
						valid[idx] = 1

	var tex: ImageTexture = _build_texture_from_heightfield(heights, valid, wall_mask, res)
	last_bake_time_ms = float(Time.get_ticks_usec() - t0) * 0.001
	return tex


func bake_scene_meshes(root_node: Node3D) -> ImageTexture:
	var boxes: Array[AABB] = []
	if root_node != null:
		var stack: Array[Node] = [root_node]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node is Node3D and not (node as Node3D).visible:
				continue
			if node is MeshInstance3D:
				var mi := node as MeshInstance3D
				if mi.mesh != null and not mi.name.begins_with("PrecursorTar") and not mi.name.begins_with("OceanicTar") and not mi.name.begins_with("HallLight"):
					boxes.append(_transform_aabb(mi.mesh.get_aabb(), mi.global_transform))
			for child in node.get_children():
				stack.append(child)
	return bake_boxes(boxes)


func _transform_aabb(local_aabb: AABB, xform: Transform3D) -> AABB:
	var p0: Vector3 = xform * local_aabb.get_endpoint(0)
	var out := AABB(p0, Vector3.ZERO)
	for i in range(1, 8):
		out = out.expand(xform * local_aabb.get_endpoint(i))
	return out


func _build_texture_from_heightfield(
	heights: PackedFloat32Array,
	valid: PackedByteArray,
	wall_mask: PackedByteArray,
	res: int
) -> ImageTexture:
	var total: int = res * res
	var size_x: float = maxf(bounds_max_xz.x - bounds_min_xz.x, 0.001)
	var size_z: float = maxf(bounds_max_xz.y - bounds_min_xz.y, 0.001)
	var cell_x: float = size_x / float(res)
	var cell_z: float = size_z / float(res)

	var min_h: float = 1e20
	var max_h: float = -1e20
	var valid_count: int = 0
	for i in range(total):
		if valid[i] == 1:
			var h: float = heights[i]
			if h < min_h:
				min_h = h
			if h > max_h:
				max_h = h
			valid_count += 1

	if valid_count == 0:
		last_min_height = floor_min_y
		last_max_height = floor_min_y + 1.0
		return _pack_fallback_texture(res)

	last_min_height = min_h
	last_max_height = max_h
	var h_span: float = maxf(max_h - min_h, 0.01)

	# 1. 墙角 / 柱脚 / 台阶接缝邻近度
	var crevice := _compute_crevice_mask(heights, valid, wall_mask, res)

	# 2. 虚拟雨滴梯度下降汇流 (D8 Flow Accumulation)
	var flow_norm := _compute_flow_accumulation(heights, valid, res, cell_x, cell_z)

	# 3. 局部低洼度加成
	var depression := _compute_depression_bonus(heights, valid, res)

	# 4. 融合 R 通道并平滑
	var wetness := PackedFloat32Array()
	wetness.resize(total)
	wetness.fill(0.0)
	for i in range(total):
		if valid[i] == 1:
			var w: float = (
				crevice[i] * crevice_mix_weight
				+ flow_norm[i] * flow_mix_weight
				+ depression[i] * depression_mix_weight
			)
			wetness[i] = clampf(maxf(w, crevice[i] * 0.92), 0.0, 1.0)

	for _p in range(wetness_smooth_passes):
		wetness = _smooth_scalar_3x3(wetness, valid, res)

	# 5. G/B 流向场（高度梯度 + 平地排水方向平滑）
	var dir_x := PackedFloat32Array()
	var dir_z := PackedFloat32Array()
	dir_x.resize(total)
	dir_z.resize(total)
	dir_x.fill(0.0)
	dir_z.fill(0.0)
	_compute_flow_direction_field(heights, valid, crevice, dir_x, dir_z, res, cell_x, cell_z)

	# 6. A 通道归一化高度
	var elev := PackedFloat32Array()
	elev.resize(total)
	elev.fill(1.0)
	var inv_span: float = 1.0 / h_span
	for i in range(total):
		if valid[i] == 1:
			elev[i] = clampf((heights[i] - min_h) * inv_span, 0.0, 1.0)

	# 7. 无效/墙体像素边缘外扩，防止双线性过滤黑边
	_dilate_invalid_cells(wetness, dir_x, dir_z, elev, valid, res, 2)

	return _pack_rgba_texture(wetness, dir_x, dir_z, elev, res)


func _compute_crevice_mask(
	heights: PackedFloat32Array,
	valid: PackedByteArray,
	wall_mask: PackedByteArray,
	res: int
) -> PackedFloat32Array:
	var total: int = res * res
	var raw := PackedFloat32Array()
	raw.resize(total)
	raw.fill(0.0)

	for iz in range(res):
		var row_offset: int = iz * res
		for ix in range(res):
			var idx: int = row_offset + ix
			if valid[idx] == 0:
				continue
			var h: float = heights[idx]
			var wall_hits: int = 0
			var seam_hits: int = 0
			if wall_mask[idx] == 1:
				wall_hits += 1

			for k in range(8):
				var nx: int = ix + _DX8[k]
				var nz: int = iz + _DZ8[k]
				if nx < 0 or nx >= res or nz < 0 or nz >= res:
					if k < 4:
						wall_hits += 1
					continue
				var nidx: int = nz * res + nx
				if valid[nidx] == 0 or wall_mask[nidx] == 1:
					if k < 4:
						wall_hits += 1
					else:
						seam_hits += 1
				else:
					var dh: float = heights[nidx] - h
					if dh > wall_height_threshold and k < 4:
						wall_hits += 1
					elif absf(dh) > crevice_height_jump:
						seam_hits += 1

			if wall_hits >= 2 or (wall_hits >= 1 and seam_hits >= 3):
				raw[idx] = crevice_corner_weight
			elif wall_hits >= 1:
				raw[idx] = lerpf(crevice_edge_weight, crevice_corner_weight, clampf(float(seam_hits) * 0.25, 0.0, 1.0))
			elif seam_hits >= 1:
				raw[idx] = lerpf(crevice_edge_weight * 0.85, crevice_corner_weight, clampf(float(seam_hits - 1) * 0.2, 0.0, 1.0))

	# 2 步柔和外扩，使墙根/柱脚渗迹平滑过渡到地面
	var cur := raw
	for _s in range(2):
		var nxt := PackedFloat32Array()
		nxt.resize(total)
		for iz in range(res):
			var row_offset: int = iz * res
			for ix in range(res):
				var idx: int = row_offset + ix
				var v: float = cur[idx]
				if valid[idx] == 1:
					for k in range(8):
						var nx: int = ix + _DX8[k]
						var nz: int = iz + _DZ8[k]
						if nx >= 0 and nx < res and nz >= 0 and nz < res:
							var nidx: int = nz * res + nx
							if valid[nidx] == 1:
								var atten: float = crevice_spread_decay if k < 4 else crevice_spread_decay * _INV_SQRT2
								v = maxf(v, cur[nidx] * atten)
				nxt[idx] = v
		cur = nxt
	return cur


func _compute_flow_accumulation(
	heights: PackedFloat32Array,
	valid: PackedByteArray,
	res: int,
	cell_x: float,
	cell_z: float
) -> PackedFloat32Array:
	var total: int = res * res
	var acc := PackedFloat32Array()
	acc.resize(total)
	acc.fill(1.0)

	var down_idx := PackedInt32Array()
	down_idx.resize(total)
	down_idx.fill(-1)

	var diag_len: float = sqrt(cell_x * cell_x + cell_z * cell_z)
	var step_lens: PackedFloat32Array = [cell_x, cell_x, cell_z, cell_z, diag_len, diag_len, diag_len, diag_len]

	for iz in range(res):
		var row_offset: int = iz * res
		for ix in range(res):
			var idx: int = row_offset + ix
			if valid[idx] == 0:
				continue
			var h: float = heights[idx]
			var best_slope: float = 0.005
			var best_n: int = -1
			for k in range(8):
				var nx: int = ix + _DX8[k]
				var nz: int = iz + _DZ8[k]
				if nx < 0 or nx >= res or nz < 0 or nz >= res:
					continue
				var nidx: int = nz * res + nx
				if valid[nidx] == 0:
					continue
				var slope: float = (h - heights[nidx]) / step_lens[k]
				if slope > best_slope:
					best_slope = slope
					best_n = nidx
			down_idx[idx] = best_n

	# 8 轮顺坡传递汇流（快速且无需复杂排序）
	for _iter in range(8):
		var next_acc := PackedFloat32Array()
		next_acc.resize(total)
		next_acc.fill(1.0)
		for i in range(total):
			if valid[i] == 0:
				continue
			var dst: int = down_idx[i]
			if dst >= 0:
				next_acc[dst] += acc[i] * 0.85
			else:
				next_acc[i] += acc[i] * 0.35
		acc = next_acc

	var max_log: float = 0.001
	for i in range(total):
		if valid[i] == 1:
			var lv: float = log(1.0 + acc[i])
			acc[i] = lv
			if lv > max_log:
				max_log = lv

	var inv_max: float = 1.0 / max_log
	for i in range(total):
		acc[i] = clampf(acc[i] * inv_max, 0.0, 1.0) if valid[i] == 1 else 0.0
	return acc


func _compute_depression_bonus(
	heights: PackedFloat32Array,
	valid: PackedByteArray,
	res: int
) -> PackedFloat32Array:
	var total: int = res * res
	var dep := PackedFloat32Array()
	dep.resize(total)
	dep.fill(0.0)
	for iz in range(res):
		for ix in range(res):
			var idx: int = iz * res + ix
			if valid[idx] == 0:
				continue
			var h: float = heights[idx]
			var sum_h: float = 0.0
			var cnt: int = 0
			for dz in range(-2, 3):
				var nz: int = iz + dz
				if nz < 0 or nz >= res:
					continue
				for dx in range(-2, 3):
					var nx: int = ix + dx
					if nx < 0 or nx >= res:
						continue
					var nidx: int = nz * res + nx
					if valid[nidx] == 1:
						sum_h += heights[nidx]
						cnt += 1
			if cnt > 0:
				var avg_h: float = sum_h / float(cnt)
				dep[idx] = clampf((avg_h - h) * 1.4, 0.0, 1.0)
	return dep


func _compute_flow_direction_field(
	heights: PackedFloat32Array,
	valid: PackedByteArray,
	crevice: PackedFloat32Array,
	dir_x: PackedFloat32Array,
	dir_z: PackedFloat32Array,
	res: int,
	cell_x: float,
	cell_z: float
) -> void:
	var total: int = res * res
	# 1. 有坡度区域：使用表面高度梯度 (-dH/dx, -dH/dz)
	# 2. 平地区域：使用指向附近低洼/墙角渗缝的柔和引流方向，避免零向量
	for iz in range(res):
		for ix in range(res):
			var idx: int = iz * res + ix
			if valid[idx] == 0:
				continue
			var h_c: float = heights[idx]
			var h_l: float = heights[iz * res + maxi(ix - 1, 0)] if valid[iz * res + maxi(ix - 1, 0)] == 1 else h_c
			var h_r: float = heights[iz * res + mini(ix + 1, res - 1)] if valid[iz * res + mini(ix + 1, res - 1)] == 1 else h_c
			var h_d: float = heights[maxi(iz - 1, 0) * res + ix] if valid[maxi(iz - 1, 0) * res + ix] == 1 else h_c
			var h_u: float = heights[mini(iz + 1, res - 1) * res + ix] if valid[mini(iz + 1, res - 1) * res + ix] == 1 else h_c

			var gx: float = -(h_r - h_l) / (2.0 * cell_x)
			var gz: float = -(h_u - h_d) / (2.0 * cell_z)
			var g_len: float = sqrt(gx * gx + gz * gz)
			if g_len > flat_slope_epsilon:
				dir_x[idx] = gx / g_len
				dir_z[idx] = gz / g_len
			else:
				# 平地：从墙角/缝隙向中心缓缓渗出，叠加轻微自然偏转避免死板平行
				var c_l: float = crevice[iz * res + maxi(ix - 1, 0)]
				var c_r: float = crevice[iz * res + mini(ix + 1, res - 1)]
				var c_d: float = crevice[maxi(iz - 1, 0) * res + ix]
				var c_u: float = crevice[mini(iz + 1, res - 1) * res + ix]
				var sx: float = -(c_r - c_l)
				var sz: float = -(c_u - c_d)
				var s_len: float = sqrt(sx * sx + sz * sz)
				if s_len > 0.005:
					dir_x[idx] = (sx / s_len) * 0.65
					dir_z[idx] = (sz / s_len) * 0.65
				else:
					# 温和指向房间纵深低洼中心
					var u_n: float = (float(ix) / float(res)) - 0.5
					var v_n: float = (float(iz) / float(res)) - 0.5
					var r_len: float = maxf(sqrt(u_n * u_n + v_n * v_n), 0.05)
					dir_x[idx] = (-u_n / r_len) * 0.45
					dir_z[idx] = (-v_n / r_len) * 0.45

	# 平滑流向场
	for _p in range(flow_smooth_passes):
		var nx_arr := _smooth_scalar_3x3(dir_x, valid, res)
		var nz_arr := _smooth_scalar_3x3(dir_z, valid, res)
		for i in range(total):
			dir_x[i] = nx_arr[i]
			dir_z[i] = nz_arr[i]


func _smooth_scalar_3x3(src: PackedFloat32Array, valid: PackedByteArray, res: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(res * res)
	for iz in range(res):
		for ix in range(res):
			var idx: int = iz * res + ix
			if valid[idx] == 0:
				out[idx] = src[idx]
				continue
			var sum_v: float = src[idx] * 2.0
			var w_sum: float = 2.0
			for k in range(8):
				var nx: int = ix + _DX8[k]
				var nz: int = iz + _DZ8[k]
				if nx >= 0 and nx < res and nz >= 0 and nz < res:
					var nidx: int = nz * res + nx
					if valid[nidx] == 1:
						var w: float = 1.0 if k < 4 else 0.5
						sum_v += src[nidx] * w
						w_sum += w
			out[idx] = sum_v / w_sum
	return out


func _dilate_invalid_cells(
	wetness: PackedFloat32Array,
	dir_x: PackedFloat32Array,
	dir_z: PackedFloat32Array,
	elev: PackedFloat32Array,
	valid: PackedByteArray,
	res: int,
	passes: int
) -> void:
	var cur_valid := valid.duplicate()
	for _p in range(passes):
		var next_valid := cur_valid.duplicate()
		for iz in range(res):
			for ix in range(res):
				var idx: int = iz * res + ix
				if cur_valid[idx] == 1:
					continue
				var sw: float = 0.0; var sdx: float = 0.0; var sdz: float = 0.0; var se: float = 0.0
				var cnt: int = 0
				for k in range(8):
					var nx: int = ix + _DX8[k]
					var nz: int = iz + _DZ8[k]
					if nx >= 0 and nx < res and nz >= 0 and nz < res:
						var nidx: int = nz * res + nx
						if cur_valid[nidx] == 1:
							sw += wetness[nidx]
							sdx += dir_x[nidx]
							sdz += dir_z[nidx]
							se += elev[nidx]
							cnt += 1
				if cnt > 0:
					var inv_c: float = 1.0 / float(cnt)
					wetness[idx] = sw * inv_c
					dir_x[idx] = sdx * inv_c
					dir_z[idx] = sdz * inv_c
					elev[idx] = se * inv_c
					next_valid[idx] = 1
		cur_valid = next_valid


func _pack_rgba_texture(
	wetness: PackedFloat32Array,
	dir_x: PackedFloat32Array,
	dir_z: PackedFloat32Array,
	elev: PackedFloat32Array,
	res: int
) -> ImageTexture:
	var total: int = res * res
	var img: Image
	if image_format == Image.FORMAT_RGBAF:
		var fdata := PackedFloat32Array()
		fdata.resize(total * 4)
		for i in range(total):
			var o: int = i * 4
			fdata[o] = clampf(wetness[i], 0.0, 1.0)
			fdata[o + 1] = clampf(0.5 + dir_x[i] * 0.5, 0.0, 1.0)
			fdata[o + 2] = clampf(0.5 + dir_z[i] * 0.5, 0.0, 1.0)
			fdata[o + 3] = clampf(elev[i], 0.0, 1.0)
		img = Image.create_from_data(res, res, false, Image.FORMAT_RGBAF, fdata.to_byte_array())
	elif image_format == Image.FORMAT_RGBAH:
		img = Image.create(res, res, false, Image.FORMAT_RGBAH)
		for iz in range(res):
			var row_offset: int = iz * res
			for ix in range(res):
				var i: int = row_offset + ix
				img.set_pixel(ix, iz, Color(
					clampf(wetness[i], 0.0, 1.0),
					clampf(0.5 + dir_x[i] * 0.5, 0.0, 1.0),
					clampf(0.5 + dir_z[i] * 0.5, 0.0, 1.0),
					clampf(elev[i], 0.0, 1.0)
				))
	else:
		var bdata := PackedByteArray()
		bdata.resize(total * 4)
		for i in range(total):
			var o: int = i * 4
			bdata[o] = int(roundf(clampf(wetness[i], 0.0, 1.0) * 255.0))
			bdata[o + 1] = int(roundf(clampf(0.5 + dir_x[i] * 0.5, 0.0, 1.0) * 255.0))
			bdata[o + 2] = int(roundf(clampf(0.5 + dir_z[i] * 0.5, 0.0, 1.0) * 255.0))
			bdata[o + 3] = int(roundf(clampf(elev[i], 0.0, 1.0) * 255.0))
		img = Image.create_from_data(res, res, false, Image.FORMAT_RGBA8, bdata)
	return ImageTexture.create_from_image(img)


static func bake_flow_arrival_map(
	boxes_or_root: Variant,
	source_points: Array[Vector3],
	bounds_min: Vector2,
	bounds_max: Vector2,
	res: int = 128,
	p_ceiling_y: float = 4.2,
	p_floor_min_y: float = -2.0,
	exclusion_aabbs: Array[AABB] = [],
	format: Image.Format = Image.FORMAT_RGBAH
) -> ImageTexture:
	var baker = new()
	baker.bounds_min_xz = bounds_min
	baker.bounds_max_xz = bounds_max
	baker.resolution = maxi(res, 8)
	baker.ceiling_y = p_ceiling_y
	baker.floor_min_y = p_floor_min_y
	baker.image_format = format
	if boxes_or_root is Node3D:
		return baker.bake_scene_flow_arrival(boxes_or_root as Node3D, source_points, exclusion_aabbs)
	var boxes: Array[AABB] = []
	if boxes_or_root is Array:
		for item in boxes_or_root:
			if item is AABB:
				boxes.append(item)
	return baker.bake_boxes_flow_arrival(boxes, source_points, exclusion_aabbs)


func bake_scene_flow_arrival(
	root_node: Node3D,
	source_points: Array[Vector3],
	exclusion_aabbs: Array[AABB] = []
) -> ImageTexture:
	var boxes: Array[AABB] = []
	if root_node != null:
		var stack: Array[Node] = [root_node]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node is Node3D and not (node as Node3D).visible:
				continue
			if node is MeshInstance3D:
				var mi := node as MeshInstance3D
				if mi.mesh != null and not mi.name.begins_with("PrecursorTar") and not mi.name.begins_with("OceanicTar") and not mi.name.begins_with("HallLight"):
					boxes.append(_transform_aabb(mi.mesh.get_aabb(), mi.global_transform))
			for child in node.get_children():
				stack.append(child)
	return bake_boxes_flow_arrival(boxes, source_points, exclusion_aabbs)


func bake_boxes_flow_arrival(
	boxes: Array[AABB],
	source_points: Array[Vector3],
	exclusion_aabbs: Array[AABB] = []
) -> ImageTexture:
	var t0: int = Time.get_ticks_usec()
	var res: int = maxi(resolution, 8)
	var total: int = res * res

	var heights := PackedFloat32Array()
	heights.resize(total)
	heights.fill(-1e20)

	var valid := PackedByteArray()
	valid.resize(total)
	valid.fill(0)

	var wall_mask := PackedByteArray()
	wall_mask.resize(total)
	wall_mask.fill(0)

	var roof_cover := PackedFloat32Array()
	roof_cover.resize(total)
	roof_cover.fill(0.0)

	var size_x: float = maxf(bounds_max_xz.x - bounds_min_xz.x, 0.001)
	var size_z: float = maxf(bounds_max_xz.y - bounds_min_xz.y, 0.001)
	var inv_cell_x: float = float(res) / size_x
	var inv_cell_z: float = float(res) / size_z
	var cell_x: float = size_x / float(res)
	var cell_z: float = size_z / float(res)
	var ceil_limit: float = ceiling_y - ceiling_margin

	for box in boxes:
		if box.size.x <= 0.0 or box.size.y <= 0.0 or box.size.z <= 0.0:
			continue
		var b_min: Vector3 = box.position
		var b_max: Vector3 = box.end
		if b_max.x < bounds_min_xz.x or b_min.x > bounds_max_xz.x:
			continue
		if b_max.z < bounds_min_xz.y or b_min.z > bounds_max_xz.y:
			continue

		var ix0: int = clampi(floori((b_min.x - bounds_min_xz.x) * inv_cell_x), 0, res - 1)
		var ix1: int = clampi(floori((b_max.x - bounds_min_xz.x) * inv_cell_x), 0, res - 1)
		var iz0: int = clampi(floori((b_min.z - bounds_min_xz.y) * inv_cell_z), 0, res - 1)
		var iz1: int = clampi(floori((b_max.z - bounds_min_xz.y) * inv_cell_z), 0, res - 1)

		if b_min.y >= ceil_limit:
			# 顶棚/遮雨檐口高度写入 A 通道遮挡权重
			var cover_w: float = clampf(1.0 - maxf(b_min.y - ceil_limit, 0.0) / 4.0, 0.35, 1.0)
			for iz in range(iz0, iz1 + 1):
				var row_offset: int = iz * res
				for ix in range(ix0, ix1 + 1):
					var idx: int = row_offset + ix
					roof_cover[idx] = maxf(roof_cover[idx], cover_w)
			continue

		if b_max.y < floor_min_y:
			continue

		var is_full_wall: bool = b_max.y >= ceil_limit
		var top_y: float = b_max.y
		for iz in range(iz0, iz1 + 1):
			var row_offset: int = iz * res
			for ix in range(ix0, ix1 + 1):
				var idx: int = row_offset + ix
				if is_full_wall:
					wall_mask[idx] = 1
					valid[idx] = 0
				elif wall_mask[idx] == 0:
					if valid[idx] == 0 or top_y > heights[idx]:
						heights[idx] = top_y
						valid[idx] = 1

	# 标记豁免庇护所干区（A 通道 = 1.0）
	for ex in exclusion_aabbs:
		if ex.size.x <= 0.0 or ex.size.z <= 0.0:
			continue
		var ix0: int = clampi(floori((ex.position.x - bounds_min_xz.x) * inv_cell_x), 0, res - 1)
		var ix1: int = clampi(floori((ex.end.x - bounds_min_xz.x) * inv_cell_x), 0, res - 1)
		var iz0: int = clampi(floori((ex.position.z - bounds_min_xz.y) * inv_cell_z), 0, res - 1)
		var iz1: int = clampi(floori((ex.end.z - bounds_min_xz.y) * inv_cell_z), 0, res - 1)
		for iz in range(iz0, iz1 + 1):
			var row_offset: int = iz * res
			for ix in range(ix0, ix1 + 1):
				roof_cover[row_offset + ix] = 1.0

	var valid_count: int = 0
	var min_h: float = 1e20
	var max_h: float = -1e20
	for i in range(total):
		if valid[i] == 1:
			valid_count += 1
			min_h = minf(min_h, heights[i])
			max_h = maxf(max_h, heights[i])

	if valid_count == 0:
		last_min_height = floor_min_y
		last_max_height = floor_min_y + 1.0
		last_bake_time_ms = float(Time.get_ticks_usec() - t0) * 0.001
		return _pack_fallback_texture(res)

	last_min_height = min_h
	last_max_height = max_h

	# 多源点 Dijkstra 沿可行走格子计算单调到达时间
	var dist := PackedFloat32Array()
	dist.resize(total)
	dist.fill(1e20)

	var heap_idx: Array[int] = []
	var heap_d: Array[float] = []

	for sp in source_points:
		var sx: int = clampi(floori((sp.x - bounds_min_xz.x) * inv_cell_x), 0, res - 1)
		var sz: int = clampi(floori((sp.z - bounds_min_xz.y) * inv_cell_z), 0, res - 1)
		var seed_idx: int = _find_nearest_valid_cell(sx, sz, valid, res)
		if seed_idx >= 0 and dist[seed_idx] > 0.0:
			dist[seed_idx] = 0.0
			_heap_push(heap_idx, heap_d, seed_idx, 0.0)

	# 若未提供源点，则默认以可行走外边界格子作为多源排水入口
	if heap_idx.is_empty():
		for iz in range(res):
			for ix in range(res):
				var idx: int = iz * res + ix
				if valid[idx] == 0:
					continue
				if ix == 0 or ix == res - 1 or iz == 0 or iz == res - 1:
					dist[idx] = 0.0
					_heap_push(heap_idx, heap_d, idx, 0.0)
	if heap_idx.is_empty():
		for i in range(total):
			if valid[i] == 1:
				dist[i] = 0.0
				_heap_push(heap_idx, heap_d, i, 0.0)
				break

	var diag_len: float = sqrt(cell_x * cell_x + cell_z * cell_z)
	var step_lens: PackedFloat32Array = [cell_x, cell_x, cell_z, cell_z, diag_len, diag_len, diag_len, diag_len]

	while not heap_idx.is_empty():
		var cur_d: float = heap_d[0]
		var cur_i: int = _heap_pop(heap_idx, heap_d)
		if cur_d > dist[cur_i] + 1e-5:
			continue
		var cx: int = cur_i % res
		var cz: int = cur_i / res
		var ch: float = heights[cur_i]

		for k in range(8):
			var nx: int = cx + _DX8[k]
			var nz: int = cz + _DZ8[k]
			if nx < 0 or nx >= res or nz < 0 or nz >= res:
				continue
			var nidx: int = nz * res + nx
			if valid[nidx] == 0:
				continue
			var dh: float = heights[nidx] - ch
			# 上坡增加阻力，下坡畅通，跨越高墙/大落差给予较高爬升代价但仍保持连通单调
			var slope_pen: float = 1.0 + maxf(dh, 0.0) * 2.2
			var nd: float = cur_d + step_lens[k] * slope_pen
			if nd < dist[nidx]:
				dist[nidx] = nd
				_heap_push(heap_idx, heap_d, nidx, nd)

	var max_d: float = 0.001
	for i in range(total):
		if valid[i] == 1 and dist[i] < 1e19:
			max_d = maxf(max_d, dist[i])

	var arrival := PackedFloat32Array()
	arrival.resize(total)
	arrival.fill(1.0)
	var inv_max_d: float = 1.0 / max_d
	for i in range(total):
		if valid[i] == 1 and dist[i] < 1e19:
			arrival[i] = clampf(dist[i] * inv_max_d, 0.0, 1.0)

	# 由到达时间梯度推导出水平流向向量（沿 arrival 增大方向推进）
	var dir_x := PackedFloat32Array()
	var dir_z := PackedFloat32Array()
	dir_x.resize(total)
	dir_z.resize(total)
	dir_x.fill(0.0)
	dir_z.fill(0.0)
	for iz in range(res):
		for ix in range(res):
			var idx: int = iz * res + ix
			if valid[idx] == 0:
				continue
			var a_c: float = arrival[idx]
			var il: int = iz * res + maxi(ix - 1, 0)
			var ir: int = iz * res + mini(ix + 1, res - 1)
			var id_n: int = maxi(iz - 1, 0) * res + ix
			var iu: int = mini(iz + 1, res - 1) * res + ix
			var a_l: float = arrival[il] if valid[il] == 1 else a_c
			var a_r: float = arrival[ir] if valid[ir] == 1 else a_c
			var a_d: float = arrival[id_n] if valid[id_n] == 1 else a_c
			var a_u: float = arrival[iu] if valid[iu] == 1 else a_c
			var gx: float = (a_r - a_l) / (2.0 * cell_x)
			var gz: float = (a_u - a_d) / (2.0 * cell_z)
			var glen: float = sqrt(gx * gx + gz * gz)
			if glen > 1e-5:
				dir_x[idx] = gx / glen
				dir_z[idx] = gz / glen

	for _p in range(flow_smooth_passes):
		var nx_arr := _smooth_scalar_3x3(dir_x, valid, res)
		var nz_arr := _smooth_scalar_3x3(dir_z, valid, res)
		for i in range(total):
			dir_x[i] = nx_arr[i]
			dir_z[i] = nz_arr[i]

	_dilate_invalid_cells(arrival, dir_x, dir_z, roof_cover, valid, res, 2)
	var tex: ImageTexture = _pack_rgba_texture(arrival, dir_x, dir_z, roof_cover, res)
	last_bake_time_ms = float(Time.get_ticks_usec() - t0) * 0.001
	return tex


func _find_nearest_valid_cell(sx: int, sz: int, valid: PackedByteArray, res: int) -> int:
	var idx0: int = sz * res + sx
	if valid[idx0] == 1:
		return idx0
	for radius in range(1, mini(res, 16)):
		for dz in range(-radius, radius + 1):
			var nz: int = sz + dz
			if nz < 0 or nz >= res:
				continue
			for dx in range(-radius, radius + 1):
				if abs(dx) != radius and abs(dz) != radius:
					continue
				var nx: int = sx + dx
				if nx < 0 or nx >= res:
					continue
				var nidx: int = nz * res + nx
				if valid[nidx] == 1:
					return nidx
	return -1


func _heap_push(heap_idx: Array[int], heap_d: Array[float], idx: int, d: float) -> void:
	heap_idx.append(idx)
	heap_d.append(d)
	var i: int = heap_idx.size() - 1
	while i > 0:
		var p: int = (i - 1) >> 1
		if heap_d[p] <= heap_d[i]:
			break
		var ti: int = heap_idx[p]; heap_idx[p] = heap_idx[i]; heap_idx[i] = ti
		var td: float = heap_d[p]; heap_d[p] = heap_d[i]; heap_d[i] = td
		i = p


func _heap_pop(heap_idx: Array[int], heap_d: Array[float]) -> int:
	var top: int = heap_idx[0]
	var last_i: int = heap_idx.pop_back()
	var last_d: float = heap_d.pop_back()
	var n: int = heap_idx.size()
	if n > 0:
		heap_idx[0] = last_i
		heap_d[0] = last_d
		var i: int = 0
		while true:
			var l: int = (i << 1) + 1
			var r: int = l + 1
			var smallest: int = i
			if l < n and heap_d[l] < heap_d[smallest]:
				smallest = l
			if r < n and heap_d[r] < heap_d[smallest]:
				smallest = r
			if smallest == i:
				break
			var ti: int = heap_idx[i]; heap_idx[i] = heap_idx[smallest]; heap_idx[smallest] = ti
			var td: float = heap_d[i]; heap_d[i] = heap_d[smallest]; heap_d[smallest] = td
			i = smallest
	return top


func _pack_fallback_texture(res: int) -> ImageTexture:
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 0.5, 0.0))
	return ImageTexture.create_from_image(img)

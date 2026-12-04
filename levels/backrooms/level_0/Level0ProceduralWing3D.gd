@tool
class_name Level0ProceduralWing3D
extends Node3D
## Editor-live & runtime deterministic multi-room procedural wing assembler for Backrooms Level 0.
## Scans `res://levels/backrooms/level_0/rooms/` for `.tscn` room prefabs, lays out a connected
## orthogonal grid deterministically from `seed`, instances rooms rotated to connect with neighbors,
## bridges any stride gaps, and seals all exposed outer edges with full-collision perimeter walls.

const GENERATED_CONTAINER_NAME := "_GeneratedWing"
const DEFAULT_ROOMS_DIR := "res://levels/backrooms/level_0/rooms"

const CARDINAL_DIRS: Array[Vector2i] = [
	Vector2i(0, -1), # North (-Z)
	Vector2i(1, 0),  # East  (+X)
	Vector2i(0, 1),  # South (+Z)
	Vector2i(-1, 0), # West  (-X)
]

@export var preview_in_editor: bool = true:
	set(v):
		if preview_in_editor == v:
			return
		preview_in_editor = v
		_schedule_rebuild()

@export var seed: int = 4096:
	set(v):
		if seed == v:
			return
		seed = v
		_schedule_rebuild()

@export_range(1, 64, 1) var room_count: int = 8:
	set(v):
		var clamped := maxi(1, v)
		if room_count == clamped:
			return
		room_count = clamped
		_schedule_rebuild()

@export_range(4.0, 32.0, 0.5) var cell_stride: float = 10.0:
	set(v):
		var clamped := maxf(4.0, v)
		if is_equal_approx(cell_stride, clamped):
			return
		cell_stride = clamped
		_schedule_rebuild()

@export_tool_button("Regenerate Wing", "Reload") var regenerate_btn := regenerate

@export_group("Assembly")
@export var rooms_dir: String = DEFAULT_ROOMS_DIR:
	set(v):
		if rooms_dir == v:
			return
		rooms_dir = v
		_schedule_rebuild()

@export_range(2.4, 6.0, 0.1) var wall_height: float = 3.0:
	set(v):
		var clamped := clampf(v, 2.4, 6.0)
		if is_equal_approx(wall_height, clamped):
			return
		wall_height = clamped
		_schedule_rebuild()

@export var seal_outer_edges: bool = true:
	set(v):
		if seal_outer_edges == v:
			return
		seal_outer_edges = v
		_schedule_rebuild()

var _rebuild_queued: bool = false
var _last_summary: Dictionary = {}
var _yellow_seal_mat: ShaderMaterial
var _crimson_seal_mat: ShaderMaterial
var _baseboard_mat: StandardMaterial3D
var _crimson_baseboard_mat: StandardMaterial3D
var _bridge_floor_mat: StandardMaterial3D
var _bridge_ceil_mat: StandardMaterial3D


func _ready() -> void:
	if Engine.is_editor_hint():
		if preview_in_editor:
			regenerate()
		else:
			clear_wing()
	else:
		regenerate()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_wing()
		return
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_run_queued_rebuild.call_deferred()


func _run_queued_rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_wing()
		return
	regenerate()


func clear_wing() -> void:
	var existing := get_node_or_null(GENERATED_CONTAINER_NAME)
	if existing != null:
		remove_child(existing)
		existing.queue_free()
	_last_summary = {
		"seed": seed,
		"room_count": room_count,
		"cell_stride": cell_stride,
		"placed_rooms": 0,
		"sealed_edges": 0,
		"bridges": 0,
		"cells": [],
		"room_scenes": [],
	}


func get_layout_summary() -> Dictionary:
	return _last_summary.duplicate(true)


func regenerate() -> void:
	clear_wing()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	var room_paths := _discover_room_paths()
	var packed_by_path: Dictionary = {}
	for path in room_paths:
		var res := ResourceLoader.load(path)
		if res is PackedScene:
			packed_by_path[path] = res

	var valid_paths: Array[String] = []
	for path in room_paths:
		if packed_by_path.has(path):
			valid_paths.append(path)

	var container := Node3D.new()
	container.name = GENERATED_CONTAINER_NAME
	container.set_meta(&"_structure_generated", true)
	add_child(container)

	var rooms_root := Node3D.new()
	rooms_root.name = "Rooms"
	rooms_root.set_meta(&"_structure_generated", true)
	container.add_child(rooms_root)

	var seals_root := Node3D.new()
	seals_root.name = "OuterSeals"
	seals_root.set_meta(&"_structure_generated", true)
	container.add_child(seals_root)

	var bridges_root := Node3D.new()
	bridges_root.name = "ConnectionBridges"
	bridges_root.set_meta(&"_structure_generated", true)
	container.add_child(bridges_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	var cells := _generate_connected_cells(rng, room_count)
	var occupied: Dictionary = {}
	for c in cells:
		occupied[c] = true

	var red_edge_paths: Array[String] = []
	var regular_paths: Array[String] = []
	for path in valid_paths:
		var lower := path.get_file().to_lower()
		if lower.contains("red_edge") or lower.contains("red_room"):
			red_edge_paths.append(path)
		else:
			regular_paths.append(path)

	var cell_room_kind: Dictionary = {}
	var placed_scenes: Array[String] = []
	var placed_count := 0

	for idx in cells.size():
		var cell: Vector2i = cells[idx]
		var neighbor_dirs := _neighbor_dirs_for(cell, occupied)
		var chosen_path := _choose_room_path(rng, idx, cells.size(), neighbor_dirs.size(), valid_paths, regular_paths, red_edge_paths)
		var is_red := chosen_path.get_file().to_lower().contains("red")
		cell_room_kind[cell] = "red" if is_red else "yellow"

		if chosen_path.is_empty():
			continue

		var packed: PackedScene = packed_by_path[chosen_path]
		var inst := packed.instantiate() as Node3D
		if inst == null:
			continue

		inst.name = "Room_%02d_%d_%d" % [idx, cell.x, cell.y]
		inst.position = _cell_to_local(cell)
		# Rooms with a South (+Z) entrance rotate to face one of their connected neighbors.
		if not neighbor_dirs.is_empty():
			var face_dir: Vector2i = neighbor_dirs[rng.randi_range(0, neighbor_dirs.size() - 1)]
			inst.rotation.y = _yaw_for_south_facing_dir(face_dir)
		else:
			inst.rotation.y = float(rng.randi_range(0, 3)) * (PI * 0.5)
		inst.set_meta(&"_structure_generated", true)
		rooms_root.add_child(inst)
		placed_count += 1
		placed_scenes.append(chosen_path)

	var bridge_count := _build_connection_bridges(bridges_root, cells, occupied)
	var sealed_count := 0
	if seal_outer_edges:
		sealed_count = _build_outer_seals(seals_root, cells, occupied, cell_room_kind)

	_last_summary = {
		"seed": seed,
		"room_count": room_count,
		"cell_stride": cell_stride,
		"placed_rooms": placed_count,
		"sealed_edges": sealed_count,
		"bridges": bridge_count,
		"cells": cells.duplicate(),
		"room_scenes": placed_scenes,
	}


func _discover_room_paths() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(rooms_dir)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and not fname.begins_with("."):
			var clean := fname
			if clean.ends_with(".tscn.remap"):
				clean = clean.trim_suffix(".remap")
			if clean.ends_with(".tscn"):
				var full_path := rooms_dir.path_join(clean)
				if not out.has(full_path):
					out.append(full_path)
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func _generate_connected_cells(rng: RandomNumberGenerator, target_count: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var occupied: Dictionary = {Vector2i.ZERO: true}
	var frontier: Array[Vector2i] = [Vector2i.ZERO]

	var guard := 0
	var max_guard := target_count * 16 + 32
	while cells.size() < target_count and not frontier.is_empty() and guard < max_guard:
		guard += 1
		# Bias toward newer frontier nodes for Backrooms-like corridor branches with occasional forks.
		var pick_idx := frontier.size() - 1 if rng.randf() < 0.65 else rng.randi_range(0, frontier.size() - 1)
		var base: Vector2i = frontier[pick_idx]

		var candidates: Array[Vector2i] = []
		for d in CARDINAL_DIRS:
			var next := base + d
			if not occupied.has(next):
				candidates.append(next)

		if candidates.is_empty():
			frontier.remove_at(pick_idx)
			continue

		var chosen: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
		occupied[chosen] = true
		cells.append(chosen)
		frontier.append(chosen)

	return cells


func _neighbor_dirs_for(cell: Vector2i, occupied: Dictionary) -> Array[Vector2i]:
	var dirs: Array[Vector2i] = []
	for d in CARDINAL_DIRS:
		if occupied.has(cell + d):
			dirs.append(d)
	return dirs


func _choose_room_path(
	rng: RandomNumberGenerator,
	idx: int,
	total: int,
	neighbor_count: int,
	all_paths: Array[String],
	regular_paths: Array[String],
	red_edge_paths: Array[String]
) -> String:
	if all_paths.is_empty():
		return ""
	if regular_paths.is_empty():
		return all_paths[rng.randi_range(0, all_paths.size() - 1)]
	# Place Red Rooms edge rooms preferentially on dead-end fringe cells (never at origin 0 when alternatives exist).
	if not red_edge_paths.is_empty() and idx > 0 and neighbor_count == 1:
		var is_last := idx == total - 1
		if is_last or rng.randf() < 0.35:
			return red_edge_paths[rng.randi_range(0, red_edge_paths.size() - 1)]
	return regular_paths[rng.randi_range(0, regular_paths.size() - 1)]


func _yaw_for_south_facing_dir(target_dir: Vector2i) -> float:
	# Local South is +Z (Vector2i(0, 1)). Rotate around +Y so +Z points toward target_dir.
	if target_dir == Vector2i(0, 1):
		return 0.0
	if target_dir == Vector2i(1, 0):
		return PI * 0.5
	if target_dir == Vector2i(0, -1):
		return PI
	if target_dir == Vector2i(-1, 0):
		return -PI * 0.5
	return 0.0


func _cell_to_local(cell: Vector2i) -> Vector3:
	return Vector3(float(cell.x) * cell_stride, 0.0, float(cell.y) * cell_stride)


func _build_connection_bridges(parent: Node3D, cells: Array[Vector2i], occupied: Dictionary) -> int:
	_ensure_materials()
	var count := 0
	var bridge_w := clampf(cell_stride * 0.36, 2.6, 4.2)
	var bridge_len := maxf(2.4, cell_stride * 0.35)

	for cell in cells:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var other: Vector2i = cell + d
			if not occupied.has(other):
				continue
			var mid := (_cell_to_local(cell) + _cell_to_local(other)) * 0.5
			var sz_floor := Vector3(bridge_len, 0.26, bridge_w) if d.x != 0 else Vector3(bridge_w, 0.26, bridge_len)
			var sz_ceil := Vector3(bridge_len, 0.10, bridge_w) if d.x != 0 else Vector3(bridge_w, 0.10, bridge_len)
			var sz_roof := Vector3(bridge_len + 0.12, 0.28, bridge_w + 0.12) if d.x != 0 else Vector3(bridge_w + 0.12, 0.28, bridge_len + 0.12)

			var b_root := Node3D.new()
			b_root.name = "Bridge_%d_%d_to_%d_%d" % [cell.x, cell.y, other.x, other.y]
			b_root.position = mid
			b_root.set_meta(&"_structure_generated", true)
			parent.add_child(b_root)

			_add_static_box(b_root, "FloorBridge", Vector3(0.0, -0.135, 0.0), sz_floor, _bridge_floor_mat)
			_add_static_box(b_root, "CeilingBridge", Vector3(0.0, wall_height + 0.055, 0.0), sz_ceil, _bridge_ceil_mat)
			_add_static_box(b_root, "RoofShell_Bridge", Vector3(0.0, wall_height + 0.15, 0.0), sz_roof, _bridge_ceil_mat)
			count += 1
	return count


func _build_outer_seals(parent: Node3D, cells: Array[Vector2i], occupied: Dictionary, cell_room_kind: Dictionary) -> int:
	_ensure_materials()
	const SEAL_THICK := 0.26
	var half := cell_stride * 0.5
	var span := cell_stride + SEAL_THICK
	var count := 0

	for cell in cells:
		var center := _cell_to_local(cell)
		var is_red := str(cell_room_kind.get(cell, "yellow")) == "red"
		var w_mat: Material = _crimson_seal_mat if is_red else _yellow_seal_mat
		var b_mat: Material = _crimson_baseboard_mat if is_red else _baseboard_mat

		for d in CARDINAL_DIRS:
			if occupied.has(cell + d):
				continue
			var edge_pos := center + Vector3(float(d.x) * half, 0.0, float(d.y) * half)
			var is_ns := d.y != 0
			var shell_h := wall_height + 0.56
			var wall_sz := Vector3(span, shell_h, SEAL_THICK) if is_ns else Vector3(SEAL_THICK, shell_h, span)
			var base_sz := Vector3(span + 0.02, 0.14, SEAL_THICK + 0.04) if is_ns else Vector3(SEAL_THICK + 0.04, 0.14, span + 0.02)

			var seal_node := Node3D.new()
			seal_node.name = "Seal_%d_%d_dir_%d_%d" % [cell.x, cell.y, d.x, d.y]
			seal_node.position = edge_pos
			seal_node.set_meta(&"_structure_generated", true)
			parent.add_child(seal_node)

			_add_static_box(seal_node, "Wall", Vector3(0.0, (wall_height + 0.02) * 0.5, 0.0), wall_sz, w_mat)
			_add_visual_box(seal_node, "Baseboard", Vector3(0.0, 0.07, 0.0), base_sz, b_mat)
			count += 1
	return count


func _add_static_box(parent: Node3D, node_name: String, local_pos: Vector3, sz: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = local_pos
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta(&"_structure_generated", true)

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	body.add_child(cs)

	parent.add_child(body)
	return body


func _add_visual_box(parent: Node3D, node_name: String, local_pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = local_pos
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.set_meta(&"_structure_generated", true)
	parent.add_child(mi)
	return mi


func _ensure_materials() -> void:
	if _yellow_seal_mat == null:
		_yellow_seal_mat = _make_wallpaper_shader_mat(Color("cfc064"), Color("a69642"), 0.36, 0.44)
	if _crimson_seal_mat == null:
		_crimson_seal_mat = _make_wallpaper_shader_mat(Color("5c1412"), Color("340807"), 0.56, 0.62)
	if _baseboard_mat == null:
		_baseboard_mat = StandardMaterial3D.new()
		_baseboard_mat.albedo_color = Color("4f4126")
		_baseboard_mat.roughness = 0.76
	if _crimson_baseboard_mat == null:
		_crimson_baseboard_mat = StandardMaterial3D.new()
		_crimson_baseboard_mat.albedo_color = Color("260908")
		_crimson_baseboard_mat.roughness = 0.78
	if _bridge_floor_mat == null:
		_bridge_floor_mat = StandardMaterial3D.new()
		_bridge_floor_mat.albedo_color = Color("7b6c3c")
		_bridge_floor_mat.roughness = 0.90
	if _bridge_ceil_mat == null:
		_bridge_ceil_mat = StandardMaterial3D.new()
		_bridge_ceil_mat.albedo_color = Color("b7b089")
		_bridge_ceil_mat.roughness = 0.92


func _make_wallpaper_shader_mat(base_col: Color, pattern_col: Color, stain_strength: float, damp_bottom: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.76, 0.70, 0.36);
uniform vec3 pattern_color : source_color = vec3(0.62, 0.56, 0.27);
uniform float stain_strength = 0.36;
uniform float damp_bottom = 0.44;

varying vec3 wpos;
varying vec3 wnrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = abs(wnrm.x) > abs(wnrm.z) ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);
	float stripe_x = fract(uv.x * 4.5);
	float stripe_band = smoothstep(0.04, 0.12, stripe_x) * (1.0 - smoothstep(0.42, 0.50, stripe_x));
	vec2 cell = fract(vec2(uv.x * 4.5, uv.y * 3.6)) - 0.5;
	float diamond = 1.0 - smoothstep(0.16, 0.21, abs(cell.x) + abs(cell.y) * 0.85);
	float chevron = 1.0 - smoothstep(0.03, 0.06, abs(abs(cell.x) * 1.15 - (cell.y + 0.18)));
	float motif = clamp(stripe_band * 0.35 + diamond * 0.45 + chevron * 0.35, 0.0, 1.0);
	float seam = 1.0 - smoothstep(0.0, 0.015, abs(fract(uv.x * 1.11) - 0.5) * 2.0);
	float n1 = noise(uv * 1.15 + vec2(3.1, 1.7));
	float n2 = noise(uv * 3.4 + vec2(7.3, 2.9));
	float grime = clamp((n1 * 0.65 + n2 * 0.35 - 0.42) * 2.1, 0.0, 1.0) * stain_strength;
	float bottom_damp = (1.0 - smoothstep(0.08, 0.85, wpos.y)) * damp_bottom * (0.55 + 0.45 * n2);
	vec3 col = mix(base_color, pattern_color, motif * 0.58);
	col *= (1.0 - seam * 0.12);
	col = mix(col, base_color * vec3(0.46, 0.42, 0.30), clamp(grime + bottom_damp, 0.0, 0.74));
	ALBEDO = col;
	ROUGHNESS = clamp(0.86 - bottom_damp * 0.22 + n2 * 0.08, 0.56, 0.95);
	METALLIC = 0.0;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("base_color", base_col)
	mat.set_shader_parameter("pattern_color", pattern_col)
	mat.set_shader_parameter("stain_strength", stain_strength)
	mat.set_shader_parameter("damp_bottom", damp_bottom)
	return mat

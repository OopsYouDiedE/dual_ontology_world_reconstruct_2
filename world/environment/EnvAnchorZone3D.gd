@tool
class_name EnvAnchorZone3D
extends "res://world/environment/EnvZonePiece3D.gd"
## An unanchored part of the building (axiom VII): its partitions, doorways and furniture are
## not hung on the four anchors, so each hourly chime rearranges them (`shuffle_nodes` trade
## places by the seed); only the bearing walls (`bearing_walls`) stay put, and whoever stands
## pressed to one rides the chime out unmoved (H6). Its volume is locked: every slot holding a
## tagged item (EnvVolumeItem3D) must stay filled with the same volume class (H4). An emptied
## slot opens a cavity — air shimmers and dust is drawn in for `cavity_grace` seconds; filling
## it settles everything, otherwise the zone collapses inward (doors slam, lanterns die).

signal cavity_opened(slot: int)
signal cavity_settled(slot: int)
signal cavity_collapsed(slot: int)
## Fired at a chime for each tracked body that was in the zone and not braced on a bearing wall.
signal swept(body: Node3D)
signal rearranged(hour: int)

@export var bearing_walls: Array[NodePath] = []
@export var shuffle_nodes: Array[NodePath] = []
@export var seed := 1
@export_range(1.0, 10.0, 0.1) var cavity_grace := 3.5
## Distance to a bearing wall that counts as pressed against it (m).
@export_range(0.2, 1.5, 0.05) var brace_distance := 0.6
## Editor preview of the rearrangement after the next chime; never saved.
@export var preview_chime := false:
	set(v):
		preview_chime = v
		_apply_preview()

## slot: {pos: Vector3 (world), volume: String, item: EnvVolumeItem3D, cavity: float (-1 = filled)}
const EnvAudio := preload("res://framework/environment/EnvAudioSynth.gd")

var slots: Array = []
var collapsed := false
var _preview_rest := {}
var _cavity_audio: AudioStreamPlayer3D

func env_kind() -> String:
	return "anchor"

func env_color() -> Color:
	return Color(0.95, 0.4, 0.55)

func plan_label() -> String:
	return "未锚定区 · 承重墙 %d · 重排 %d" % [bearing_walls.size(), shuffle_nodes.size()]

func env_anchor_contains(p: Vector3) -> bool:
	return contains_world(p)

func _ready() -> void:
	super._ready()
	if not Engine.is_editor_hint():
		_record_slots.call_deferred()

func _record_slots() -> void:
	slots.clear()
	for tag in get_tree().get_nodes_in_group(EnvVolumeItem3D.GROUP):
		if contains_world(tag.global_position, 1.5):
			slots.append({"pos": tag.global_position, "volume": tag.volume_class, "item": tag, "cavity": -1.0})

## True when the world point is pressed against one of the bearing walls.
func braced(p: Vector3) -> bool:
	for path in bearing_walls:
		var w := get_node_or_null(path)
		if w == null or not ("start_point" in w):
			continue
		var a: Vector3 = w.global_transform * w.start_point
		var b: Vector3 = w.global_transform * w.end_point
		var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		var half := float(w.get("wall_thickness")) * 0.5 if "wall_thickness" in w else 0.12
		if q.distance_to(Vector2(p.x, p.z)) <= brace_distance + half:
			return true
	return false

func _slot_filled(slot: Dictionary) -> bool:
	for tag in get_tree().get_nodes_in_group(EnvVolumeItem3D.GROUP):
		if tag.volume_class == slot.volume and tag.present() and tag.global_position.distance_to(slot.pos) <= 0.6:
			return true
	return false

func open_cavities() -> Array:
	var out: Array = []
	for i in slots.size():
		if float(slots[i].cavity) >= 0.0:
			out.append(i)
	return out

func env_tick(_sys, dt: float) -> void:
	if Engine.is_editor_hint() or collapsed or dt <= 0.0:
		return
	for i in slots.size():
		var slot: Dictionary = slots[i]
		var filled := _slot_filled(slot)
		if filled and slot.cavity >= 0.0:
			slot.cavity = -1.0
			_cavity_fx(i, false)
			cavity_settled.emit(i)
		elif not filled:
			if slot.cavity < 0.0:
				slot.cavity = 0.0
				_cavity_fx(i, true)
				cavity_opened.emit(i)
			slot.cavity += dt
			if slot.cavity >= cavity_grace:
				_collapse(i)
				return

func _collapse(slot_index: int) -> void:
	collapsed = true
	for s in slots:
		s.cavity = -1.0
	_cavity_fx(slot_index, false)
	if _cavity_audio != null and _cavity_audio.playing:
		_cavity_audio.stop()
	cavity_collapsed.emit(slot_index)

func reset_zone() -> void:
	collapsed = false
	for i in slots.size():
		slots[i].cavity = -1.0
		_cavity_fx(i, false)
	if _cavity_audio != null and _cavity_audio.playing:
		_cavity_audio.stop()
	for n in get_tree().get_nodes_in_group(&"env_sensor"):
		if contains_world(n.global_position) and n.has_method("extinguish"):
			n.extinguish()
	var root := EnvSystem.scene_root_of(self)
	for m in root.find_children("*", "Node3D", true, false):
		if m.has_method("plan_open_outline") and m.has_method("close") and contains_world(m.global_position, 1.0):
			m.close()

## Shimmering pocket of air over an empty slot (runtime only).
func _update_cavity_audio(pos: Vector3, on: bool) -> void:
	if Engine.is_editor_hint():
		return
	if _cavity_audio == null and on:
		_cavity_audio = AudioStreamPlayer3D.new()
		_cavity_audio.name = "CavitySuctionAudio"
		_cavity_audio.stream = EnvAudio.cavity_suction()
		_cavity_audio.unit_size = 3.5
		_cavity_audio.max_distance = 14.0
		_cavity_audio.volume_db = -10.0
		add_child(_cavity_audio)
	if _cavity_audio == null:
		return
	if on:
		_cavity_audio.global_position = pos
		if not _cavity_audio.playing:
			_cavity_audio.play()
	elif open_cavities().is_empty() and _cavity_audio.playing:
		_cavity_audio.stop()

func _cavity_fx(slot_index: int, on: bool) -> void:
	var fx_name := "Cavity%d" % slot_index
	var old := get_node_or_null(fx_name)
	if old != null:
		old.queue_free()
	if slot_index < slots.size():
		_update_cavity_audio(slots[slot_index].pos + Vector3(0, 0.3, 0), on)
	if not on:
		return
	var mesh := SphereMesh.new()
	mesh.radius = 0.45
	mesh.height = 0.9
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.9, 1.0, 0.12)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.refraction_enabled = true
	mat.refraction_scale = 0.12
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = fx_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_generated(mi)
	mi.global_position = slots[slot_index].pos + Vector3(0, 0.3, 0)
	var tw := mi.create_tween().set_loops()
	tw.tween_property(mi, "scale", Vector3.ONE * 1.15, 0.35)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.9, 0.35)

# ── hourly rearrangement ──────────────────────────────────────────────────────

func _shuffled() -> Array:
	var nodes: Array = []
	for path in shuffle_nodes:
		var n := get_node_or_null(path) as Node3D
		if n != null:
			nodes.append(n)
	return nodes

## Positions after the chime for `hour`: the nodes trade places in a seeded rotation.
func rearranged_transforms(hour: int) -> Dictionary:
	var nodes := _shuffled()
	var out := {}
	if nodes.size() < 2:
		return out
	var k := 1 + posmod(seed + hour, nodes.size() - 1)
	for i in nodes.size():
		var from: Node3D = nodes[i]
		var to: Node3D = nodes[(i + k) % nodes.size()]
		out[from] = to.global_transform
	return out

func env_on_chime(_sys, hour: int) -> void:
	if Engine.is_editor_hint():
		return
	for body in get_tree().get_nodes_in_group(&"env_tracked_body"):
		if body is Node3D and contains_world(body.global_position) and not braced(body.global_position):
			swept.emit(body)
	var next := rearranged_transforms(hour)
	for n: Node3D in next:
		n.global_transform = next[n]
	rearranged.emit(hour)

func _apply_preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if preview_chime:
		_preview_rest.clear()
		var next := rearranged_transforms(1)
		for n: Node3D in next:
			_preview_rest[n] = n.global_transform
		for n: Node3D in next:
			n.global_transform = next[n]
	else:
		for n in _preview_rest:
			if is_instance_valid(n):
				n.global_transform = _preview_rest[n]
		_preview_rest.clear()

func _notification(what: int) -> void:
	super._notification(what)
	if what == NOTIFICATION_EDITOR_PRE_SAVE and preview_chime:
		var keep := preview_chime
		preview_chime = false
		set_meta(&"_restore_preview", keep)
	elif what == NOTIFICATION_EDITOR_POST_SAVE and has_meta(&"_restore_preview"):
		remove_meta(&"_restore_preview")
		preview_chime = true

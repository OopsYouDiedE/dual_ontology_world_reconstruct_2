@tool
extends Node3D
class_name WaxCylinderPlayer3D
## I-03 3D phonograph & wax cylinder player.
## Progressive 4-tier replay model:
##   1st play: 70% noisy clue (safe)
##   2nd play: 100% clear truth (safe)
##   3rd play: critical stylus warning (last safe replay)
##   4th+ play: stylus cuts through wax -> `wax_polluted_<id> = true`, false clue spoken &
##              MisleadingSign3D plaques silently invert behind player's back.
##   Clean stylus (`clean_wax:<id>`): anti-softlock cleanse resets replay_count to 0.

const TAG := &"wax_cylinder"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_OCHRE := Color("d96b52")
const COLOR_CLEAN := Color("e8c468")
const COLOR_WARN := Color("f08c2e")
const COLOR_POLLUTED := Color("ef2b2b")

@export var cylinder_id := "archivist_tape_01":
	set(v):
		cylinder_id = v
		_sync_interactables()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(1, 5, 1) var safe_replay_limit := 3:
	set(v):
		safe_replay_limit = maxi(1, v)
		_redraw()

@export var clue_lines_clean := PackedStringArray([
	"……往……（爆音）……西侧……才是活路。",
	"听清了：西侧档案门才是真活路，莫信印刷墨线。",
	"……唱针发烫了，别再转了！西侧档案门才是活路（最后一次安全重播）。",
])

@export var clue_lines_polluted := PackedStringArray([
	"（唱针刻穿旧轨）……东门才是活路……别回头，快推东门……",
])

@export var can_cleanse_with_cloth := true
@export var auto_interactable := true

var replay_count := 0
var last_line := ""
var _status_lamp: MeshInstance3D

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		if auto_interactable:
			_ensure_interactables()
		_ensure_lamp()
		_sync_lamp()
	_sync_interactables()
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(cylinder_id if cylinder_id.strip_edges() != "" else str(name))

func is_polluted() -> bool:
	return replay_count > safe_replay_limit

func pollution_excess() -> int:
	return maxi(0, replay_count - safe_replay_limit)

func play_once() -> String:
	replay_count += 1
	if is_polluted():
		if not clue_lines_polluted.is_empty():
			last_line = clue_lines_polluted[mini(pollution_excess() - 1, clue_lines_polluted.size() - 1)]
		else:
			last_line = "(Polluted recording)"
	else:
		if not clue_lines_clean.is_empty():
			last_line = clue_lines_clean[mini(replay_count - 1, clue_lines_clean.size() - 1)]
		else:
			last_line = "(Clean recording)"
	_sync_lamp()
	return last_line

func cleanse() -> void:
	replay_count = 0
	last_line = ""
	_sync_lamp()

func published_facts() -> PackedStringArray:
	var id := fact_id()
	return PackedStringArray([
		"wax_replays_" + id,
		"wax_polluted_" + id,
		"media_pollution_level",
	])

func _ensure_interactables() -> void:
	if get_node_or_null("PlayInteractable") == null:
		var it := Interactable.new()
		it.name = "PlayInteractable"
		it.interactable_id = "i03_play_" + fact_id()
		it.title_zh = "旧蜡筒留声机"
		it.title_en = "Wax Cylinder Phonograph"
		it.verb_zh = "倒转重播蜡筒"
		it.verb_en = "Rewind & play wax cylinder"
		it.action_id = "play_wax:" + fact_id()
		it.anchor_offset = Vector3(-0.18, 0.28, 0.0)
		add_child(it)
	if can_cleanse_with_cloth and get_node_or_null("CleanInteractable") == null:
		var it2 := Interactable.new()
		it2.name = "CleanInteractable"
		it2.interactable_id = "i03_clean_" + fact_id()
		it2.title_zh = "湿绒布 / 校准筒"
		it2.title_en = "Damp Cloth (Clean Stylus)"
		it2.verb_zh = "净化唱针复位"
		it2.verb_en = "Clean stylus & reset"
		it2.action_id = "clean_wax:" + fact_id()
		it2.anchor_offset = Vector3(0.22, 0.22, 0.0)
		add_child(it2)

func _sync_interactables() -> void:
	var p := get_node_or_null("PlayInteractable")
	if p != null and p.get("action_id") != null:
		p.set("action_id", "play_wax:" + fact_id())
	var c := get_node_or_null("CleanInteractable")
	if c != null and c.get("action_id") != null:
		c.set("action_id", "clean_wax:" + fact_id())

func _ensure_lamp() -> void:
	if _status_lamp != null and is_instance_valid(_status_lamp):
		return
	_status_lamp = MeshInstance3D.new()
	_status_lamp.name = "StylusLamp"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.14, 0.14)
	_status_lamp.mesh = bm
	_status_lamp.position = Vector3(0.0, 0.34, 0.0)
	add_child(_status_lamp, false, Node.INTERNAL_MODE_BACK)

func _sync_lamp() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _status_lamp == null:
		_ensure_lamp()
	var col := COLOR_CLEAN
	if is_polluted():
		col = COLOR_POLLUTED
	elif replay_count >= safe_replay_limit:
		col = COLOR_WARN
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.2 if is_polluted() else (1.8 if replay_count >= safe_replay_limit else 0.7)
	_status_lamp.material_override = mat

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if cylinder_id.strip_edges() == "":
		out.append("WaxCylinderPlayer3D '%s': cylinder_id is empty." % name)
	if clue_lines_clean.is_empty():
		out.append("WaxCylinderPlayer3D '%s': clue_lines_clean is empty." % name)
	if clue_lines_polluted.is_empty():
		out.append("WaxCylinderPlayer3D '%s': clue_lines_polluted is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(0.46, 0.36, 0.36), Vector3(0.0, 0.18, 0.0), COLOR_OCHRE))
	var tag := Gizmo.label("I-03 Wax · %s\n(limit: %d)" % [fact_id(), safe_replay_limit], COLOR_OCHRE, 0.0026)
	tag.position = Vector3(0.0, 0.56, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)

@tool
extends Node3D
class_name TelegraphDesk3D
## I-02 diegetic telegraph desk with raw-syllable vs paraphrase-decoy keys and an emergency
## cut-off lever. Copying raw syllables verbatim (`telegraph_send:<id>:raw`) writes
## `command_fact_key = true`; paraphrasing (`telegraph_send:<id>:paraphrase`) or failing to pull
## the cut-off lever (`telegraph_abort:<id>`) within `abort_window_seconds` (2.5s) on a hijacked
## exchange triggers a `12.0s` regional grid overload blackout (`grid_overload_<zone>`).

const TAG := &"telegraph_desk"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

const COLOR_BRASS := Color("d19a47")
const COLOR_OK := Color("5cd69a")
const COLOR_BLANK := Color("f0e6d2")
const COLOR_OVERLOAD := Color("e84855")

@export var desk_id := "east_exchange":
	set(v):
		desk_id = v
		_sync_interactables()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var zone_id := "east_wing":
	set(v):
		zone_id = v
		_redraw()

@export var exchange_hijacked := false:
	set(v):
		exchange_hijacked = v
		_redraw()

@export var raw_syllables := PackedStringArray(["KHA", "RUL", "ZIN"]):
	set(v):
		raw_syllables = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var paraphrase_decoys := PackedStringArray(["OPEN", "GATE", "NOW"])

@export var command_fact_key := "tg_cmd_sluice_open":
	set(v):
		command_fact_key = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export_range(0.5, 6.0, 0.25) var abort_window_seconds := 2.5
@export_range(2.0, 30.0, 1.0) var overload_duration := 12.0

## Optional SwitchLamp3D NodePaths in this zone that are forced dark during grid overload.
@export var overload_lamp_paths: Array[NodePath] = []
@export var auto_interactable := true

var _vis_root: Node3D
var _lamp_mesh: MeshInstance3D
var _vis_state := "idle" # "idle" | "sent" | "blank_dots" | "aborted" | "overload"

func _enter_tree() -> void:
	add_to_group(TAG)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_rebuild_visuals()
		if auto_interactable:
			_ensure_interactables()
	_sync_interactables()
	_redraw()

func resolved_id() -> String:
	return desk_id.strip_edges() if desk_id.strip_edges() != "" else str(name).to_snake_case()

func fact_id() -> String:
	return Facts.sanitize_id(resolved_id())

func zone_key() -> String:
	return Facts.sanitize_id(zone_id if zone_id.strip_edges() != "" else "zone")

func command_key() -> String:
	return Facts.sanitize_id(command_fact_key) if command_fact_key.strip_edges() != "" else ""

func send_raw_action() -> String:
	return "telegraph_send:%s:raw" % fact_id()

func send_paraphrase_action() -> String:
	return "telegraph_send:%s:paraphrase" % fact_id()

func abort_action() -> String:
	return "telegraph_abort:%s" % fact_id()

func resolve_overload_lamps() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for np in overload_lamp_paths:
		if np.is_empty():
			continue
		var n := get_node_or_null(np)
		if n is Node3D:
			out.append(n as Node3D)
	return out

func set_visual_state(st: String) -> void:
	if st == _vis_state:
		return
	_vis_state = st
	_sync_visuals()

func published_facts() -> PackedStringArray:
	var out := PackedStringArray([
		"exchange_compromised_" + fact_id(),
		"grid_overload_" + zone_key(),
		"telegram_blank_dots",
	])
	var ck := command_key()
	if ck != "":
		out.append(ck)
	return out

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if desk_id.strip_edges() == "":
		out.append("TelegraphDesk3D '%s': desk_id is empty." % name)
	if command_fact_key.strip_edges() == "":
		out.append("TelegraphDesk3D '%s': command_fact_key is empty." % name)
	if raw_syllables.is_empty():
		out.append("TelegraphDesk3D '%s': raw_syllables is empty." % name)
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _ensure_interactables() -> void:
	var raw_label := "-".join(raw_syllables)
	var para_label := "-".join(paraphrase_decoys)
	_make_interactable("SendRawInteractable", "i02_raw_" + fact_id(), "逐音节照抄：" + raw_label, "Send Raw: " + raw_label, "按原始音节发报", "Transmit raw", send_raw_action(), Vector3(-0.70, 0.96, 0.14))
	_make_interactable("SendParaphraseInteractable", "i02_para_" + fact_id(), "白话意译：" + para_label, "Paraphrase: " + para_label, "按释义发报", "Transmit paraphrase", send_paraphrase_action(), Vector3(0.0, 0.96, 0.14))
	_make_interactable("AbortLeverInteractable", "i02_abort_" + fact_id(), "急停断电闸", "Emergency Cut-Off", "拉闸停发", "Pull cut-off", abort_action(), Vector3(0.70, 0.96, 0.14))

func _make_interactable(node_name: String, iid: String, t_zh: String, t_en: String, v_zh: String, v_en: String, act: String, pos: Vector3) -> void:
	if get_node_or_null(node_name) != null:
		return
	var it := Interactable.new()
	it.name = node_name
	it.interactable_id = iid
	it.title_zh = t_zh
	it.title_en = t_en
	it.verb_zh = v_zh
	it.verb_en = v_en
	it.action_id = act
	it.position = pos
	it.anchor_offset = Vector3(0.0, 0.18, 0.0)
	it.dist_activatable = 2.4
	add_child(it)

func _sync_interactables() -> void:
	for pair in [
		["SendRawInteractable", send_raw_action()],
		["SendParaphraseInteractable", send_paraphrase_action()],
		["AbortLeverInteractable", abort_action()],
	]:
		var it := get_node_or_null(pair[0])
		if it != null and it.get("action_id") != null:
			it.set("action_id", pair[1])

func _rebuild_visuals() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if _vis_root != null and is_instance_valid(_vis_root):
		_vis_root.queue_free()
	_vis_root = Node3D.new()
	_vis_root.name = "TelegraphVisuals"
	add_child(_vis_root, false, Node.INTERNAL_MODE_BACK)

	var desk := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(1.90, 0.88, 0.72)
	desk.mesh = dm
	desk.position = Vector3(0.0, 0.44, 0.0)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color("3a2f24")
	dmat.roughness = 0.72
	desk.material_override = dmat
	_vis_root.add_child(desk)

	# Three color-coded keycaps / cut-off lever spaced 0.70m apart
	for cfg in [
		[-0.70, Vector3(0.24, 0.12, 0.24), Color("48c98a"), 0.94],
		[0.0,   Vector3(0.24, 0.12, 0.24), Color("f0a836"), 0.94],
		[0.70,  Vector3(0.14, 0.28, 0.14), Color("ef3b3b"), 1.02],
	]:
		var cap := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = cfg[1]
		cap.mesh = cm
		cap.position = Vector3(float(cfg[0]), float(cfg[3]), 0.10)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = cfg[2]
		cmat.emission_enabled = true
		cmat.emission = cfg[2]
		cmat.emission_energy_multiplier = 1.0
		cap.material_override = cmat
		_vis_root.add_child(cap)

	_lamp_mesh = MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.09
	lm.height = 0.18
	_lamp_mesh.mesh = lm
	_lamp_mesh.position = Vector3(0.0, 1.06, -0.18)
	_vis_root.add_child(_lamp_mesh)
	_sync_visuals()

func _sync_visuals() -> void:
	if _lamp_mesh == null or not is_instance_valid(_lamp_mesh):
		return
	var mat := StandardMaterial3D.new()
	match _vis_state:
		"sent":
			mat.albedo_color = COLOR_OK
			mat.emission_enabled = true
			mat.emission = COLOR_OK
			mat.emission_energy_multiplier = 1.6
		"blank_dots":
			mat.albedo_color = COLOR_BLANK
			mat.emission_enabled = true
			mat.emission = COLOR_BLANK
			mat.emission_energy_multiplier = 2.4
		"overload":
			mat.albedo_color = COLOR_OVERLOAD
			mat.emission_enabled = true
			mat.emission = COLOR_OVERLOAD
			mat.emission_energy_multiplier = 2.6
		_:
			mat.albedo_color = COLOR_BRASS
			mat.emission_enabled = true
			mat.emission = COLOR_BRASS
			mat.emission_energy_multiplier = 0.7
	_lamp_mesh.material_override = mat

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(1.25, 1.0, 0.75), Vector3(0.0, 0.5, 0.0), COLOR_BRASS))
	var hj := " [总机失守·空点]" if exchange_hijacked else ""
	var tag := Gizmo.label("I-02 电报台 · %s%s\n-> %s (zone:%s)" % [fact_id(), hj, command_key(), zone_key()], COLOR_BRASS, 0.0032)
	tag.position = Vector3(0.0, 1.48, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)

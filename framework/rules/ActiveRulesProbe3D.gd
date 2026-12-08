@tool
extends Node3D
class_name ActiveRulesProbe3D
## Active-rules badge for one room: put it under the room's node. It lists the resident rules the
## room's subtree will wake (S-02 quantum, S-06 spin…) as a badge in the 3D viewport and as node
## warnings in the Scene dock, and it warns when one room piles up more than `max_rules` resident
## rules or when a rule's own check finds a problem in the room (a one-shot collapse that seals
## the way out, a safe exit inside a cycling door, a cut with no axis id…). Nothing to switch:
## move a tagged node in or out of the room and the badge follows.
## In the game it is hidden; the F2 blueprint shows it.

const Gizmo := preload("res://framework/rules/RuleGizmo.gd")

@export var zone_id := ""
## More resident rules than this in one room is a warning (they start to fight for the player's head).
@export_range(1, 8) var max_rules := 3
@export var badge_offset := Vector3(0, 2.8, 0):
	set(v):
		badge_offset = v
		if is_instance_valid(_label):
			_label.position = v

## Last scan: {rules: [{rule_id, title_zh, title_en, count}], warnings: PackedStringArray}.
var report := {"rules": [], "warnings": PackedStringArray()}
var _label: Label3D
var _t := 0.0

func _enter_tree() -> void:
	add_to_group(WorldRuleHost.PROBE_GROUP)

func _ready() -> void:
	_label = Gizmo.attach(self, Gizmo.label("", Color("f0d394"), 0.004), "Badge") as Label3D
	_label.position = badge_offset
	refresh()
	set_process(Engine.is_editor_hint())

func _process(delta: float) -> void:
	_t += delta
	if _t >= 1.5:
		_t = 0.0
		refresh()

## The room this badge speaks for: its parent.
func region() -> Node:
	return get_parent()

func refresh() -> Dictionary:
	var room := region()
	var rows := []
	var warnings := PackedStringArray()
	if room != null and room.is_inside_tree():
		for r in WorldRuleHost.rules_in(room):
			rows.append({"rule_id": r.rule_id, "title_zh": r.title_zh, "title_en": r.title_en, "count": r.count})
			for n in r.nodes:
				if is_instance_valid(n) and n.has_method(&"rule_warnings"):
					for w in n.rule_warnings():
						if not warnings.has(w):
							warnings.append(w)
		for reader in WorldRuleHost.tagged_in(room, PackedStringArray([WorldRuleHost.READER_GROUP])):
			if is_instance_valid(reader) and reader.has_method(&"rule_warnings"):
				for w in reader.rule_warnings():
					if not warnings.has(w):
						warnings.append(w)
	if rows.size() > max_rules:
		warnings.insert(0, "%d resident rules in one room (max %d): %s" % [rows.size(), max_rules,
			", ".join(PackedStringArray(rows.map(func(r): return str(r.rule_id))))])
	report = {"rules": rows, "warnings": warnings}
	if is_instance_valid(_label):
		_label.text = badge_text()
		_label.modulate = Color("ff8a6b") if not warnings.is_empty() else Color("f0d394")
	update_configuration_warnings()
	return report

func rule_ids() -> PackedStringArray:
	return PackedStringArray(report.rules.map(func(r): return str(r.rule_id)))

func badge_text() -> String:
	var head := zone_id if zone_id != "" else (str(region().name) if region() != null else "")
	var lines := PackedStringArray([head])
	if report.rules.is_empty():
		lines.append("no resident rule")
	for r in report.rules:
		lines.append("%s  %s ×%d" % [r.rule_id, r.title_en, r.count])
	if not report.warnings.is_empty():
		lines.append("⚠ %d" % report.warnings.size())
	return "\n".join(lines)

func _get_configuration_warnings() -> PackedStringArray:
	return report.get("warnings", PackedStringArray())

class_name ParityReenactmentScenario
extends Node3D
## Playable 4-stage Long Puzzle Flow scenario grounded in canonical Eastern Empire
## newspapers NP-04 (imperial_times_1922_4812) and NP-18 (delayed_gazette_1922_094).
##
## Stages:
##   1. stage_1_archive_clues        : Discover NP-04 (8.5% moisture counterweight) & NP-18 (17s relay).
##   2. stage_2_lamp_verification    : Verify clues under active light (Rule I-03).
##   3. stage_3_physical_reenactment : Place counterweight in 12.0..18.0 kg + activate relay within 17.0s.
##   4. stage_4_structural_mutation  : Shift corridor bulkhead, unlock next-district passage, publish solved fact.

signal stage_changed(old_stage_id: StringName, new_stage_id: StringName)
signal relay_window_armed(total_mass_kg: float, max_window_sec: float)
signal relay_window_expired(elapsed_sec: float)
signal scenario_solved(summary: Dictionary)
signal scenario_reset()

const CatalogScript := preload("res://framework/documents/NewspaperCatalog.gd")
const ControllerScript := preload("res://gameplay/puzzle/NewspaperReenactmentController.gd")
const MutationSeqScript := preload("res://gameplay/puzzle/StructuralMutationSequence.gd")

const SCENARIO_ID := "parity_reenactment_1922"
const ISSUE_NP04_ID := CatalogScript.ISSUE_IMPERIAL_TIMES_4812 # "imperial_times_1922_4812" (NP-04)
const ISSUE_NP18_ID := CatalogScript.ISSUE_DELAYED_GAZETTE_094 # "delayed_gazette_1922_094" (NP-18)

const CLUE_MOISTURE_PARITY := "clue_np04_moisture_8_5_counterweight"
const CLUE_RELAY_WINDOW := "clue_np18_relay_17s_window"

const STAGE_ARCHIVE_CLUES := &"stage_1_archive_clues"
const STAGE_LAMP_VERIFY := &"stage_2_lamp_verification"
const STAGE_PHYSICAL_REENACT := &"stage_3_physical_reenactment"
const STAGE_STRUCTURAL_MUTATION := &"stage_4_structural_mutation"

const COUNTERWEIGHT_MIN_KG := 12.0
const COUNTERWEIGHT_MAX_KG := 18.0
const RELAY_WINDOW_MAX_SEC := 17.0
const MOISTURE_PARITY_PERCENT := 8.5
const SOLVED_FACT_KEY := "puzzle_parity_solved"

@export var immediate_mutations: bool = false
@export var auto_build_chamber: bool = true

var controller: ControllerScript
var mutation_sequence: MutationSeqScript

var corridor_bulkhead: Node3D
var sealed_passage_gate: Node3D
var next_district_passage: Marker3D
var chamber_light: OmniLight3D

var is_lamp_active: bool = false
var active_light_source_id: String = "desk_lamp"
var placed_weights: Dictionary = {} # object_id -> mass_kg
var relay_window_open: bool = false
var relay_window_elapsed_sec: float = 0.0
var relay_window_timed_out: bool = false
var is_solved: bool = false

var _initialized: bool = false


func _ready() -> void:
	ensure_initialized()


func _process(delta: float) -> void:
	if relay_window_open and not is_solved:
		advance_relay_clock(delta)


## Safe to call manually in headless tests even before/after adding to SceneTree.
func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true

	controller = get_node_or_null("ReenactmentController") as ControllerScript
	if controller == null:
		controller = ControllerScript.new()
		controller.name = "ReenactmentController"
		add_child(controller)
	if not controller.stage_changed.is_connected(_on_controller_stage_changed):
		controller.stage_changed.connect(_on_controller_stage_changed)

	mutation_sequence = get_node_or_null("StructuralMutationSequence") as MutationSeqScript
	if mutation_sequence == null:
		mutation_sequence = MutationSeqScript.new()
		mutation_sequence.name = "StructuralMutationSequence"
		mutation_sequence.sequence_id = "parity_corridor_bulkhead_unlock"
		mutation_sequence.default_bulkhead_offset = Vector3(0.0, 3.2, 0.0)
		add_child(mutation_sequence)

	if auto_build_chamber:
		_ensure_default_chamber_nodes()

	_register_mutation_targets()
	mutation_sequence.capture_initial_state()
	_configure_controller_stages()


func _ensure_default_chamber_nodes() -> void:
	corridor_bulkhead = get_node_or_null("CorridorBulkhead") as Node3D
	if corridor_bulkhead == null:
		corridor_bulkhead = _make_solid_box("CorridorBulkhead", Vector3(0.0, 1.6, -4.0), Vector3(3.2, 3.2, 0.45))
		add_child(corridor_bulkhead)

	sealed_passage_gate = get_node_or_null("SealedPassageGate") as Node3D
	if sealed_passage_gate == null:
		sealed_passage_gate = _make_solid_box("SealedPassageGate", Vector3(0.0, 1.4, -4.6), Vector3(2.4, 2.8, 0.25))
		add_child(sealed_passage_gate)

	next_district_passage = get_node_or_null("NextDistrictPassage") as Marker3D
	if next_district_passage == null:
		next_district_passage = Marker3D.new()
		next_district_passage.name = "NextDistrictPassage"
		next_district_passage.position = Vector3(0.0, 0.0, -6.5)
		next_district_passage.visible = false
		next_district_passage.set_meta(&"passage_unlocked", false)
		add_child(next_district_passage)

	chamber_light = get_node_or_null("ChamberLight") as OmniLight3D
	if chamber_light == null:
		chamber_light = OmniLight3D.new()
		chamber_light.name = "ChamberLight"
		chamber_light.position = Vector3(0.0, 3.4, -2.0)
		chamber_light.light_energy = 0.65
		chamber_light.light_color = Color(0.95, 0.72, 0.45)
		chamber_light.shadow_enabled = false
		add_child(chamber_light)


func _register_mutation_targets() -> void:
	mutation_sequence.clear_registrations()
	if is_instance_valid(corridor_bulkhead):
		mutation_sequence.register_bulkhead(corridor_bulkhead, Vector3(0.0, 3.2, 0.0), "shift_corridor_bulkhead")
	if is_instance_valid(sealed_passage_gate):
		mutation_sequence.register_passage_blocker(sealed_passage_gate, "unseal_passage_gate")
	if is_instance_valid(next_district_passage):
		mutation_sequence.register_passage_marker(next_district_passage, "unlock_next_district_passage")
	if is_instance_valid(chamber_light):
		mutation_sequence.register_light(chamber_light, 1.45, Color(0.98, 0.91, 0.76), "restore_chamber_lighting")


func _configure_controller_stages() -> void:
	var stage_defs: Array[Dictionary] = [
		{
			"stage_id": STAGE_ARCHIVE_CLUES,
			"stage_kind": &"clue",
			"title_zh": "一、报刊互证：8.5%回潮配重与17秒中继窗",
			"title_en": "Stage 1: Archive Clues (NP-04 & NP-18)",
			"predicates": [
				{"id": "np04_read", "type": "issue_discovered", "issue_id": ISSUE_NP04_ID},
				{"id": "np18_read", "type": "issue_discovered", "issue_id": ISSUE_NP18_ID},
				{"id": "clue_moisture", "type": "clue_discovered", "clue_id": CLUE_MOISTURE_PARITY},
				{"id": "clue_relay", "type": "clue_discovered", "clue_id": CLUE_RELAY_WINDOW},
			],
		},
		{
			"stage_id": STAGE_LAMP_VERIFY,
			"stage_kind": &"lamp_verify",
			"title_zh": "二、规则 I-03：明灯核验伏字与重演图录",
			"title_en": "Stage 2: Lamp Verification (Rule I-03)",
			"predicates": [
				{"id": "lamp_on", "type": "light_beam_active", "fact": "lamp_active"},
				{"id": "verify_moisture", "type": "clue_verified", "clue_id": CLUE_MOISTURE_PARITY},
				{"id": "verify_relay", "type": "clue_verified", "clue_id": CLUE_RELAY_WINDOW},
			],
		},
		{
			"stage_id": STAGE_PHYSICAL_REENACT,
			"stage_kind": &"reenactment",
			"title_zh": "三、物理重演：12–18 kg 配重与 17 秒中继触发",
			"title_en": "Stage 3: Physical Re-enactment (12-18 kg + 17s Relay)",
			"predicates": [
				{
					"id": "counterweight_range",
					"type": "mass_on_plate_range",
					"fact": "counterweight_mass_kg",
					"min_kg": COUNTERWEIGHT_MIN_KG,
					"max_kg": COUNTERWEIGHT_MAX_KG,
				},
				{
					"id": "relay_17s_window",
					"type": "timing_window_sec",
					"triggered_fact": "relay_activated",
					"elapsed_fact": "relay_elapsed_sec",
					"min_sec": 0.0,
					"max_sec": RELAY_WINDOW_MAX_SEC,
				},
			],
		},
		{
			"stage_id": STAGE_STRUCTURAL_MUTATION,
			"stage_kind": &"mutation",
			"title_zh": "四、结构变形：廊道隔舱位移与城区通道开启",
			"title_en": "Stage 4: Structural Mutation & District Unlock",
			"predicates": [
				{
					"id": "mutation_done",
					"type": "rule_fact_equals",
					"fact": SOLVED_FACT_KEY,
					"expected": true,
				},
			],
		},
	]
	var clue_map := {
		ISSUE_NP04_ID: [CLUE_MOISTURE_PARITY],
		ISSUE_NP18_ID: [CLUE_RELAY_WINDOW],
	}
	controller.configure(SCENARIO_ID, stage_defs, clue_map)
	controller.set_fact("moisture_parity_pct", MOISTURE_PARITY_PERCENT)
	controller.set_fact("counterweight_mass_kg", 0.0)
	controller.set_fact("relay_activated", false)
	controller.set_fact("relay_elapsed_sec", 0.0)
	controller.set_fact("lamp_active", false)
	controller.set_fact(SOLVED_FACT_KEY, false)
	controller.set_fact("next_district_unlocked", false)


# ── Stage 1: Archive Clue Discovery ──────────────────────────────────────────

func inspect_newspaper(issue_id: String) -> Dictionary:
	ensure_initialized()
	return controller.discover_issue(issue_id)


# ── Stage 2: Lamp Verification (Rule I-03) ───────────────────────────────────

func set_lamp_active(lit: bool, source_id: String = "desk_lamp") -> void:
	ensure_initialized()
	is_lamp_active = lit
	active_light_source_id = source_id
	controller.set_fact("lamp_active", lit)


func verify_clue_under_lamp(clue_id: String) -> Dictionary:
	ensure_initialized()
	return controller.verify_clue_under_lamp(clue_id, is_lamp_active, active_light_source_id)


func verify_archive_clues_under_lamp() -> Dictionary:
	ensure_initialized()
	if not controller.has_clue(CLUE_MOISTURE_PARITY) or not controller.has_clue(CLUE_RELAY_WINDOW):
		return {
			"ok": false,
			"reason": "missing_archive_clues",
			"stage_id": String(get_current_stage_id()),
		}
	if not is_lamp_active:
		return {
			"ok": false,
			"reason": "darkness_unverified",
			"rule_id": "I-03",
			"stage_id": String(get_current_stage_id()),
		}
	var r1 := controller.verify_clue_under_lamp(CLUE_MOISTURE_PARITY, true, active_light_source_id)
	var r2 := controller.verify_clue_under_lamp(CLUE_RELAY_WINDOW, true, active_light_source_id)
	return {
		"ok": bool(r1.get("ok", false)) and bool(r2.get("ok", false)),
		"verified_clues": [CLUE_MOISTURE_PARITY, CLUE_RELAY_WINDOW],
		"light_source_id": active_light_source_id,
		"stage_id": String(get_current_stage_id()),
	}


# ── Stage 3: Physical Re-enactment (12..18 kg + 17s Relay Window) ────────────

func place_counterweight(object_id: String, mass_kg: float) -> Dictionary:
	ensure_initialized()
	if object_id.is_empty() or mass_kg <= 0.0:
		return {"ok": false, "reason": "invalid_weight_input"}
	placed_weights[object_id] = mass_kg
	return _recalculate_counterweight()


func remove_counterweight(object_id: String) -> Dictionary:
	ensure_initialized()
	placed_weights.erase(object_id)
	return _recalculate_counterweight()


func get_total_counterweight_kg() -> float:
	var total := 0.0
	for w in placed_weights.values():
		total += float(w)
	return total


func is_counterweight_in_range() -> bool:
	var total := get_total_counterweight_kg()
	return total >= COUNTERWEIGHT_MIN_KG and total <= COUNTERWEIGHT_MAX_KG


func rearm_relay_window() -> Dictionary:
	ensure_initialized()
	if not is_counterweight_in_range():
		relay_window_open = false
		return {
			"ok": false,
			"reason": "counterweight_out_of_range",
			"total_mass_kg": get_total_counterweight_kg(),
		}
	relay_window_open = true
	relay_window_elapsed_sec = 0.0
	relay_window_timed_out = false
	controller.set_fact("relay_activated", false)
	controller.set_fact("relay_elapsed_sec", 0.0)
	relay_window_armed.emit(get_total_counterweight_kg(), RELAY_WINDOW_MAX_SEC)
	return {
		"ok": true,
		"total_mass_kg": get_total_counterweight_kg(),
		"max_window_sec": RELAY_WINDOW_MAX_SEC,
	}


func advance_relay_clock(delta_sec: float) -> void:
	ensure_initialized()
	if not relay_window_open or delta_sec <= 0.0:
		return
	relay_window_elapsed_sec += delta_sec
	controller.set_fact("relay_elapsed_sec", relay_window_elapsed_sec)
	if relay_window_elapsed_sec > RELAY_WINDOW_MAX_SEC:
		relay_window_open = false
		relay_window_timed_out = true
		relay_window_expired.emit(relay_window_elapsed_sec)


func activate_relay() -> Dictionary:
	ensure_initialized()
	if is_solved:
		return {"ok": true, "already_solved": true, "stage_id": String(get_current_stage_id())}
	if get_current_stage_id() != STAGE_PHYSICAL_REENACT:
		return {
			"ok": false,
			"reason": "stage_not_ready",
			"stage_id": String(get_current_stage_id()),
		}
	var total_mass := get_total_counterweight_kg()
	if not is_counterweight_in_range():
		return {
			"ok": false,
			"reason": "counterweight_out_of_range",
			"total_mass_kg": total_mass,
			"required_range_kg": [COUNTERWEIGHT_MIN_KG, COUNTERWEIGHT_MAX_KG],
		}
	if relay_window_timed_out or not relay_window_open or relay_window_elapsed_sec > RELAY_WINDOW_MAX_SEC:
		return {
			"ok": false,
			"reason": "relay_window_expired",
			"elapsed_sec": relay_window_elapsed_sec,
			"max_window_sec": RELAY_WINDOW_MAX_SEC,
		}

	relay_window_open = false
	controller.set_fact("relay_elapsed_sec", relay_window_elapsed_sec)
	controller.set_fact("relay_activated", true)
	var prog := controller.evaluate_progression()

	# Stage 3 passed -> execute Stage 4 Structural Mutation immediately.
	var mutation_res := _execute_stage_4_mutation()
	return {
		"ok": bool(mutation_res.get("ok", false)),
		"stage_id": String(get_current_stage_id()),
		"total_mass_kg": total_mass,
		"elapsed_sec": relay_window_elapsed_sec,
		"progression": prog,
		"mutation": mutation_res,
		"solved": is_solved,
	}


# ── Stage 4: Structural Mutation & Rollback ──────────────────────────────────

func _execute_stage_4_mutation() -> Dictionary:
	var mut_res := mutation_sequence.apply_sequence(immediate_mutations)
	is_solved = true
	controller.set_fact("next_district_unlocked", true)
	controller.set_fact(SOLVED_FACT_KEY, true, true)
	var summary := get_summary()
	scenario_solved.emit(summary)
	return mut_res


func reset_scenario(immediate: bool = true) -> Dictionary:
	ensure_initialized()
	var rb := mutation_sequence.rollback_sequence(immediate)
	placed_weights.clear()
	is_lamp_active = false
	relay_window_open = false
	relay_window_elapsed_sec = 0.0
	relay_window_timed_out = false
	is_solved = false
	controller.reset()
	controller.set_fact("moisture_parity_pct", MOISTURE_PARITY_PERCENT)
	controller.set_fact("counterweight_mass_kg", 0.0)
	controller.set_fact("relay_activated", false)
	controller.set_fact("relay_elapsed_sec", 0.0)
	controller.set_fact("lamp_active", false)
	controller.set_fact(SOLVED_FACT_KEY, false)
	controller.set_fact("next_district_unlocked", false)
	scenario_reset.emit()
	return {
		"ok": bool(rb.get("ok", false)),
		"stage_id": String(get_current_stage_id()),
		"rollback": rb,
	}


func get_current_stage_id() -> StringName:
	ensure_initialized()
	return controller.get_current_stage_id()


func get_summary() -> Dictionary:
	ensure_initialized()
	return {
		"scenario_id": SCENARIO_ID,
		"stage_id": String(get_current_stage_id()),
		"is_solved": is_solved,
		"total_mass_kg": get_total_counterweight_kg(),
		"relay_elapsed_sec": relay_window_elapsed_sec,
		"bulkhead_position": corridor_bulkhead.position if is_instance_valid(corridor_bulkhead) else Vector3.ZERO,
		"passage_unlocked": bool(next_district_passage.get_meta(&"passage_unlocked", false)) if is_instance_valid(next_district_passage) else false,
		"controller": controller.get_state_snapshot(),
		"mutation": mutation_sequence.get_snapshot(),
	}


func _recalculate_counterweight() -> Dictionary:
	var total := get_total_counterweight_kg()
	controller.set_fact("counterweight_mass_kg", total)
	var in_range := is_counterweight_in_range()
	if in_range and not is_solved:
		relay_window_open = true
		relay_window_elapsed_sec = 0.0
		relay_window_timed_out = false
		controller.set_fact("relay_elapsed_sec", 0.0)
		relay_window_armed.emit(total, RELAY_WINDOW_MAX_SEC)
	else:
		relay_window_open = false
	return {
		"ok": true,
		"total_mass_kg": total,
		"in_range": in_range,
		"relay_window_open": relay_window_open,
	}


func _on_controller_stage_changed(old_id: StringName, new_id: StringName) -> void:
	stage_changed.emit(old_id, new_id)


static func _make_solid_box(node_name: String, pos: Vector3, box_size: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos

	var body := StaticBody3D.new()
	body.name = "CollisionRoot"
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	col.name = "Shape"
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)
	root.add_child(body)

	var mi := MeshInstance3D.new()
	mi.name = "Visual"
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	root.add_child(mi)
	return root

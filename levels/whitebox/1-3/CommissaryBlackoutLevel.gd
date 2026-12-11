extends AcademyLevelBase
class_name CommissaryBlackoutLevel
## Level 3 Whitebox (`levels/whitebox/1-3/1-3.tscn`, V2).
## Improvements:
## - Spawn oriented toward Shelter doorway + Ration #1 so exit landmark is clear on Frame 1.
## - Runtime ArrivalLiftGate behind spawn for visual continuity from 1-2's Survey Tower EXIT shaft.
## - Global Tar Cycle climax integration (`initial_tar_elapsed_sec = 900.0` + Shelter `TarExclusionVolume`).
## - Campaign carryover inventory support (`user://whitebox_campaign_carryover_inv.json` -> `SlotInventory`).
## - Level3NarratorController integration across all 6 gameplay VO beats.

const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")
const Level3NarratorScript := preload("res://levels/whitebox/1-3/Level3NarratorController.gd")
const TarExclusionScript := preload("res://gameplay/tar_cycle/TarExclusionVolume.gd")
const TarAudioDirectorScript := preload("res://framework/audio/TarAudioDirector.gd")

const SLOT_INVENTORY_SCRIPT_PATH := "res://framework/inventory/SlotInventory.gd"
const INVENTORY_HUD_SCRIPT_PATH := "res://framework/inventory/InventoryHud.gd"
const CARRYOVER_INVENTORY_PATH := "user://whitebox_campaign_carryover_inv.json"
const INITIAL_TAR_ELAPSED_SEC := 900.0

const FOOD_REQUIRED := 4
const Z3_DARK_SHIFT_SECONDS := 1.15
const FLICKER_TELEGRAPH := 2.0
const DARK_CRUSH_GRACE := 2.5

const T_Z4_FLICKER := 3.8
const T_Z3_FLICKER := 7.6
const T_Z2_FLICKER := 12.2
const T_Z1_FLICKER := 17.8

const DELAY_BONUS_SEC := 8.0
const DELAY_BOOST_DURATION := 5.0

const TAR_RETREAT_WALK_SPEED := 1.35
const TAR_RETREAT_MAX_SPEED := 2.05
const DELAY_BOOST_WALK_SPEED := 2.35
const DELAY_BOOST_MAX_SPEED := 3.25
const SHELTER_ENTRY_X := -2.0
const SHELTER_LATCH_MAX_X := -2.35

const CLIMAX_SEALING_DURATION := 3.2
const CLIMAX_HOLD_BREATH_DURATION := 2.2
const DOOR_OPEN_Y := 2.55
const DOOR_CLOSED_Y := 0.02
const GATE_CLOSED_Y := 0.02
const GATE_OPEN_Y := 2.52

enum ClimaxState {
	NONE,
	CLIMAX_SEALING,
	CLIMAX_HOLD_BREATH,
	CLIMAX_SETTLED,
}

var root: Node3D
var player: ShoulderPlayer3D
var world_env: WorldEnvironment

var narrator: Level3NarratorController
var shelter_tar_exclusion: TarExclusionVolume
var arrival_gate: Node3D
var _inventory: Node = null
var _inventory_hud: CanvasLayer = null
var _tar_audio: Node = null
var carryover_inventory_loaded: bool = false
var _tar_rule: Node = null
var _external_audio_ctrl: Node = null
var _vo_ducking: bool = false
var _tar_drag_active: bool = false

var shelter_light: OmniLight3D
var z1_light: OmniLight3D
var z2_light: OmniLight3D
var z3_light: OmniLight3D
var z4_light: OmniLight3D
var z3_door_fill_light: OmniLight3D

var env_lit: LocalEnvVol
var env_z1_dark: LocalEnvVol
var env_z2_dark: LocalEnvVol
var env_z3_dark: LocalEnvVol
var env_z4_dark: LocalEnvVol

var _emergency_lights: Array[OmniLight3D] = []
var _emergency_lamp_mats: Array[StandardMaterial3D] = []
var _emergency_light_zones: Array[int] = [4, 1, 1, 2]
var _delay_strip_lights: Array[OmniLight3D] = []
var _delay_strip_mats: Array[StandardMaterial3D] = []
var _arc_lights: Array[OmniLight3D] = []
var _arc_spark_meshes: Array[MeshInstance3D] = []
var _gate_unlock_lights: Array[OmniLight3D] = []
var _tar_root: Node3D
var _tar_plane: MeshInstance3D
var _tar_wave: MeshInstance3D
var _tar_seams: Array[MeshInstance3D] = []
var _tar_strands: Array[MeshInstance3D] = []
var _tar_strand_base_x: Array[float] = []
var _tar_mat: StandardMaterial3D

var _sfx_player: AudioStreamPlayer
var _alarm_player: AudioStreamPlayer
var _footstep_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}
var _alarm_cooldown: float = 0.0

var shelter_door_sealed: Node3D
var deep_pantry_gate_e: Node3D
var deep_pantry_gate_s: Node3D
var z3_dark_wall: Node3D
var z2_collapse_floor: Node3D
var z4_collapse_floor: Node3D
var z2_movable_clutter: Node3D
var z2_clutter_interact: Node
var aux_breaker_interact: Node
var aux_breaker_handle: Node3D
var shelter_seal_interact: Node
var shelter_valve_handle: Node3D
var delay_switch_interact: Node
var z3_switch_interact: Node
var z1_winch_interact: Node
var z2_valve_interact: Node
var z3_shaper_interact: Node
var z4_winch_interact: Node
var z3_light_shaper_cone: Node3D
var z1_winch_ind_mat: StandardMaterial3D
var z2_valve_ind_mat: StandardMaterial3D
var z3_shaper_ind_mat: StandardMaterial3D
var z4_winch_ind_mat: StandardMaterial3D

const RATION_START_POS: Dictionary = {
	"ration_1": Vector3(2.40, 2.75, -2.60),
	"ration_2": Vector3(12.60, 1.78, 3.00),
	"ration_3": Vector3(12.40, 1.35, -8.50),
	"ration_4": Vector3(3.00, 2.55, -7.20),
	"ration_5": Vector3(12.60, 1.78, -3.10),
	"ration_6": Vector3(3.60, 2.55, -7.20),
}
const RATION_DELIVERED_POS: Dictionary = {
	"ration_1": Vector3(2.40, 0.82, -2.60),
	"ration_2": Vector3(11.80, 0.80, 0.60),
	"ration_3": Vector3(10.30, 0.82, -8.50),
	"ration_4": Vector3(2.40, 0.08, -9.34),
	"ration_5": Vector3(11.80, 0.80, -0.10),
	"ration_6": Vector3(2.70, 0.08, -9.34),
}
var ration_delivered: Dictionary = {}
var _delivery_t: Dictionary = {}
var z3_shaper_on: bool = false

var ration_nodes: Dictionary = {}
var ration_interacts: Dictionary = {}
var shelter_pip_mats: Array[StandardMaterial3D] = []
var shelter_beacon_mat: StandardMaterial3D
var shelter_lock_ind_mat: StandardMaterial3D
var aux_breaker_ind_mat: StandardMaterial3D
var deep_gate_e_ind_mat: StandardMaterial3D
var deep_gate_s_ind_mat: StandardMaterial3D
var delay_ind_mat: StandardMaterial3D
var z3_sw_ind_mat: StandardMaterial3D

var food_count := 0
var collected_rations: Dictionary = {}
var aux_breaker_on := false
var deep_gate_open_t := 0.0
var z2_clutter_cleared := false
var z2_clutter_t := 0.0
var z3_light_on := true
var z3_dark_t := 0.0
var z3_wall_dissolved := false

var blackout_active := false
var blackout_t := 0.0
var delay_used := false
var delay_bonus := 0.0
var delay_boost_t := 0.0
var overload_arc_t := 0.0
var _tar_boost_mode := false

var z4_black := false
var z3_black := false
var z2_black := false
var z1_black := false
var dark_exposure_t := 0.0

var victory := false
var climax_state: int = ClimaxState.NONE
var climax_t := 0.0
var shelter_door_y := DOOR_OPEN_Y
var _climax_target_yaw := -PI * 0.5
var _climax_hold_flash_idx := 0
var _settled_vo_triggered := false
var _delay_flash_t := 0.0
var _delay_hud_t := 0.0
var _door_pound_shake_t := 0.0
var death_count := 0
var _pulse_t := 0.0
var _arrival_vo_fired := false
var _z43_flicker_vo_fired := false
var _z21_flicker_vo_fired := false

var _hud_panel: PanelContainer
var _hud_label: Label
var _delay_bonus_label: Label


func _ready() -> void:
	set_meta("disable_whitebox_studio_lights", true)
	set_meta("initial_tar_elapsed_sec", INITIAL_TAR_ELAPSED_SEC)
	super._ready()


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_commissary_blackout",
		"title": "Level 3: Commissary Blackout Survival Whitebox",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true,
			"allow_lamp": false,
			"allow_stomp": false,
			"allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [],
		"dialogues": [],
	}


func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()


func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return player


func get_blind_hud_state() -> Dictionary:
	return {
		"level_id": "test_commissary_blackout",
		"food_count": food_count,
		"food_required": FOOD_REQUIRED,
		"aux_breaker_on": aux_breaker_on,
		"blackout_active": blackout_active,
		"blackout_t": blackout_t,
		"delay_used": delay_used,
		"delay_bonus": delay_bonus,
		"delay_boost_t": delay_boost_t,
		"z3_wall_dissolved": z3_wall_dissolved,
		"zones_black": {"z1": z1_black, "z2": z2_black, "z3": z3_black, "z4": z4_black},
		"dark_exposure_t": dark_exposure_t,
		"death_count": death_count,
		"victory": victory,
		"climax_state": climax_state,
		"climax_t": climax_t,
		"shelter_door_y": shelter_door_y,
		"tar_drag_active": _tar_drag_active,
		"carryover_inventory_loaded": carryover_inventory_loaded,
	}


func _on_level_ready() -> void:
	set_meta("disable_whitebox_studio_lights", true)
	set_meta("initial_tar_elapsed_sec", INITIAL_TAR_ELAPSED_SEC)
	root = content_root() as Node3D
	_mount_shelter_tar_exclusion()
	_spawn_arrival_lift_gate()
	_init_carryover_inventory()
	_mount_narrator_controller()
	_setup.call_deferred()


func _on_world_rules_attached() -> void:
	if not is_instance_valid(world_rules) or not world_rules.has_method("system"):
		return
	var tar_rule: Variant = world_rules.call("system", "T-04")
	if tar_rule != null and is_instance_valid(tar_rule):
		_tar_rule = tar_rule as Node
		var cur_elapsed: Variant = tar_rule.get("elapsed_sec")
		if cur_elapsed is float or cur_elapsed is int:
			tar_rule.set("elapsed_sec", maxf(float(cur_elapsed), INITIAL_TAR_ELAPSED_SEC))
		if tar_rule.has_method("discover_scene_nodes"):
			tar_rule.call("discover_scene_nodes")


func _mount_shelter_tar_exclusion() -> void:
	var existing := get_node_or_null("ShelterTarExclusion")
	if not is_instance_valid(existing) and is_instance_valid(root):
		existing = root.find_child("ShelterTarExclusion", true, false)
	if is_instance_valid(existing) and existing is TarExclusionVolume:
		shelter_tar_exclusion = existing as TarExclusionVolume
		return
	var ex := TarExclusionScript.new() as TarExclusionVolume
	ex.name = "ShelterTarExclusion"
	# Shelter interior (Zone 0): x in [-6.00, -2.00], y in [0.00, 3.60], z in [-2.00, 2.00]
	# Eastern face sits crisply at x = -2.00 so the doorway acts as a dry refuge boundary.
	ex.position = Vector3(-4.05, 1.80, 0.0)
	ex.box_size = Vector3(4.10, 3.60, 4.10)
	ex.is_primary_shelter = true
	add_child(ex)
	shelter_tar_exclusion = ex


func _spawn_arrival_lift_gate() -> void:
	if not is_instance_valid(root):
		return
	var existing := root.find_child("ArrivalLiftGate", true, false) as Node3D
	if is_instance_valid(existing):
		arrival_gate = existing
		return

	var parent_node: Node = root.get_node_or_null("Props")
	if not is_instance_valid(parent_node):
		parent_node = self

	var gate := Node3D.new()
	gate.name = "ArrivalLiftGate"
	# Placed flush against Z1_Wall_S (z = 4.50) behind player spawn (1.40, 0.02, 1.50) facing NW (+52 deg)
	gate.position = Vector3(2.80, 0.0, 4.42)
	parent_node.add_child(gate)
	arrival_gate = gate

	var iron_mat := _make_prop_mat(Color(0.18, 0.21, 0.24), 0.52, 0.45)
	var shaft_dark_mat := _make_prop_mat(Color(0.05, 0.06, 0.08), 0.90, 0.08)
	var grate_mat := _make_prop_mat(Color(0.28, 0.31, 0.34), 0.46, 0.58)
	var brass_beacon_mat := _make_prop_mat(Color(0.86, 0.72, 0.38), 0.38, 0.35, Color(0.96, 0.82, 0.44), 1.45)

	# Recessed descent shaft backing + static frame collider
	_add_gate_box(gate, "ShaftBacking", Vector3(0.0, 1.32, 0.02), Vector3(1.56, 2.56, 0.06), shaft_dark_mat, true)
	# Heavy iron jambs, lintel, and threshold sill matching 1-2 EXIT descent shaft
	_add_gate_box(gate, "LeftJamb", Vector3(-0.84, 1.32, -0.06), Vector3(0.16, 2.64, 0.20), iron_mat, true)
	_add_gate_box(gate, "RightJamb", Vector3(0.84, 1.32, -0.06), Vector3(0.16, 2.64, 0.20), iron_mat, true)
	_add_gate_box(gate, "Lintel", Vector3(0.0, 2.58, -0.06), Vector3(1.84, 0.22, 0.22), iron_mat, false)
	_add_gate_box(gate, "ThresholdSill", Vector3(0.0, 0.05, -0.10), Vector3(1.82, 0.10, 0.28), grate_mat, false)
	# Overhead lift shaft collar extending to ceiling (conveys vertical descent from 1-2 Survey Tower)
	_add_gate_box(gate, "ShaftCollar", Vector3(0.0, 3.42, -0.05), Vector3(1.68, 1.48, 0.18), iron_mat, false)
	_add_gate_box(gate, "ArrivalBeacon", Vector3(0.0, 2.75, -0.17), Vector3(1.10, 0.10, 0.05), brass_beacon_mat, false)

	# Closed vertical iron grate bars + horizontal crossbars
	for i in range(5):
		var bx := -0.56 + float(i) * 0.28
		_add_gate_box(gate, "GrateBar_%d" % i, Vector3(bx, 1.32, -0.06), Vector3(0.045, 2.40, 0.045), grate_mat, false)
	_add_gate_box(gate, "CrossBarLow", Vector3(0.0, 0.88, -0.07), Vector3(1.54, 0.07, 0.06), iron_mat, false)
	_add_gate_box(gate, "CrossBarHigh", Vector3(0.0, 1.82, -0.07), Vector3(1.54, 0.07, 0.06), iron_mat, false)


func _make_prop_mat(
	albedo: Color,
	roughness: float = 0.72,
	metallic: float = 0.2,
	emission: Color = Color(0, 0, 0, 0),
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = roughness
	m.metallic = metallic
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


func _add_gate_box(parent: Node, box_name: String, center: Vector3, size: Vector3, mat: Material, with_collision: bool) -> Node3D:
	var bm := BoxMesh.new()
	bm.size = size
	if with_collision:
		var body := StaticBody3D.new()
		body.name = box_name
		body.position = center
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = bm
		mi.material_override = mat
		mi.set_meta("whitebox_preserve", true)
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Col"
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		body.set_meta("whitebox_preserve", true)
		parent.add_child(body)
		return body
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = box_name
	mesh_node.position = center
	mesh_node.mesh = bm
	mesh_node.material_override = mat
	mesh_node.set_meta("whitebox_preserve", true)
	parent.add_child(mesh_node)
	return mesh_node


func _parse_carryover_json(raw: String) -> Variant:
	var trimmed := raw.strip_edges()
	if trimmed.is_empty():
		return null
	var json := JSON.new()
	if json.parse(trimmed) == OK:
		return json.data
	# Support InventoryPersistence 2-part header + payload format (line 1: schema_version/sha256).
	var nl := trimmed.find("\n")
	if nl >= 0:
		var body := trimmed.substr(nl + 1).strip_edges()
		if not body.is_empty() and json.parse(body) == OK:
			return json.data
	return null


func _init_carryover_inventory() -> void:
	carryover_inventory_loaded = false
	var existing := get_node_or_null("SlotInventory")
	if is_instance_valid(existing):
		_inventory = existing
	elif ResourceLoader.exists(SLOT_INVENTORY_SCRIPT_PATH):
		var res := load(SLOT_INVENTORY_SCRIPT_PATH)
		if res is Script and (res as Script).can_instantiate():
			var inst: Variant = (res as Script).new()
			if inst is Node:
				_inventory = inst as Node
				_inventory.name = "SlotInventory"
				add_child(_inventory)

	if not is_instance_valid(_inventory):
		return
	if FileAccess.file_exists(CARRYOVER_INVENTORY_PATH):
		var raw := FileAccess.get_file_as_string(CARRYOVER_INVENTORY_PATH)
		var parsed: Variant = _parse_carryover_json(raw)
		if parsed is Dictionary:
			var d := parsed as Dictionary
			if d.has("player_state") and d["player_state"] is Dictionary and _inventory.has_method("deserialize_state"):
				_inventory.call("deserialize_state", d["player_state"] as Dictionary)
				carryover_inventory_loaded = true
			elif d.has("inventory_state") and d["inventory_state"] is Dictionary and _inventory.has_method("deserialize_state"):
				_inventory.call("deserialize_state", d["inventory_state"] as Dictionary)
				carryover_inventory_loaded = true
			elif (d.has("left_hand") or d.has("right_hand") or d.has("pocket") or d.has("strap") or d.has("bag")) and _inventory.has_method("deserialize_state"):
				_inventory.call("deserialize_state", d)
				carryover_inventory_loaded = true
			elif d.has("items") and d["items"] is Array and _inventory.has_method("add_item"):
				for item in (d["items"] as Array):
					if item is Dictionary:
						_inventory.call("add_item", item as Dictionary)
				carryover_inventory_loaded = true
		elif parsed is Array and _inventory.has_method("add_item"):
			for item in (parsed as Array):
				if item is Dictionary:
					_inventory.call("add_item", item as Dictionary)
			carryover_inventory_loaded = true
	_mount_inventory_hud()


func _mount_inventory_hud() -> void:
	if not is_instance_valid(_inventory):
		return
	var existing_hud := get_node_or_null("InventoryHud")
	if is_instance_valid(existing_hud) and existing_hud is CanvasLayer:
		_inventory_hud = existing_hud as CanvasLayer
	elif ResourceLoader.exists(INVENTORY_HUD_SCRIPT_PATH):
		var hud_res: Variant = load(INVENTORY_HUD_SCRIPT_PATH)
		if hud_res is Script and (hud_res as Script).can_instantiate():
			var hud_inst: Variant = (hud_res as Script).new()
			if hud_inst is CanvasLayer:
				_inventory_hud = hud_inst as CanvasLayer
				_inventory_hud.name = "InventoryHud"
				add_child(_inventory_hud)
	if is_instance_valid(_inventory_hud):
		if _inventory_hud.has_method("bind_inventory"):
			_inventory_hud.call("bind_inventory", _inventory)
		_inventory_hud.visible = true


func _resolve_external_audio_controller() -> Node:
	if is_instance_valid(_external_audio_ctrl):
		return _external_audio_ctrl
	for search_root in [self, root]:
		if not is_instance_valid(search_root):
			continue
		for child in search_root.find_children("*", "Node", true, false):
			if child != self and child != narrator and child.has_method("set_vo_ducking"):
				_external_audio_ctrl = child
				return _external_audio_ctrl
	return null


func set_vo_ducking(enabled: bool) -> void:
	_vo_ducking = enabled
	if is_instance_valid(_alarm_player) and _alarm_player.playing:
		_alarm_player.volume_db = -18.5 if enabled else -11.5
	var ext := _resolve_external_audio_controller()
	if is_instance_valid(ext) and ext.has_method("set_vo_ducking"):
		ext.call("set_vo_ducking", enabled)


func _mount_narrator_controller() -> void:
	var existing := get_node_or_null("Level3NarratorController")
	if is_instance_valid(existing) and existing is Level3NarratorController:
		narrator = existing as Level3NarratorController
	else:
		narrator = Level3NarratorScript.new() as Level3NarratorController
		narrator.name = "Level3NarratorController"
		add_child(narrator)
	if is_instance_valid(narrator):
		_resolve_external_audio_controller()
		narrator.setup(self, dialogue_presenter, self)


func _trigger_narrator(beat_id: StringName, delay_s: float = 0.0) -> void:
	if is_instance_valid(narrator):
		narrator.trigger_beat(beat_id, delay_s)


func _setup() -> void:
	root = content_root() as Node3D
	if not is_instance_valid(root):
		return

	for lname in ["WhiteboxKeyLight", "WhiteboxFillLight", "CompatibilityFillLight"]:
		var dl := get_node_or_null(lname) as Light3D
		if is_instance_valid(dl):
			dl.visible = false
			dl.queue_free()

	var vp := get_viewport()
	if vp != null:
		vp.positional_shadow_atlas_size = maxi(vp.positional_shadow_atlas_size, 2048)

	player = root.get_node_or_null("Player") as ShoulderPlayer3D
	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment

	shelter_light = root.get_node_or_null("Lighting/ShelterLight") as OmniLight3D
	z1_light = root.get_node_or_null("Lighting/Zone1Light") as OmniLight3D
	z2_light = root.get_node_or_null("Lighting/Zone2Light") as OmniLight3D
	z3_light = root.get_node_or_null("Lighting/Zone3Light") as OmniLight3D
	z4_light = root.get_node_or_null("Lighting/Zone4Light") as OmniLight3D
	z3_door_fill_light = root.get_node_or_null("Lighting/Z3DoorFillLight") as OmniLight3D

	env_lit = root.get_node_or_null("EnvironmentVolumes/EnvVol_Lit") as LocalEnvVol
	env_z1_dark = root.get_node_or_null("EnvironmentVolumes/EnvVol_Z1Dark") as LocalEnvVol
	env_z2_dark = root.get_node_or_null("EnvironmentVolumes/EnvVol_Z2Dark") as LocalEnvVol
	env_z3_dark = root.get_node_or_null("EnvironmentVolumes/EnvVol_Z3Dark") as LocalEnvVol
	env_z4_dark = root.get_node_or_null("EnvironmentVolumes/EnvVol_Z4Dark") as LocalEnvVol

	shelter_door_sealed = root.get_node_or_null("DynamicState/ShelterDoorSealed") as Node3D
	deep_pantry_gate_e = root.get_node_or_null("DynamicState/DeepPantryGate_E") as Node3D
	deep_pantry_gate_s = root.get_node_or_null("DynamicState/DeepPantryGate_S") as Node3D
	z3_dark_wall = root.get_node_or_null("DynamicState/Zone3_DarkWall") as Node3D
	z2_collapse_floor = root.get_node_or_null("DynamicState/Zone2_CollapseFloor") as Node3D
	z4_collapse_floor = root.get_node_or_null("DynamicState/Zone4_CollapseFloor") as Node3D
	z2_movable_clutter = root.get_node_or_null("DynamicState/Zone2_MovableClutter") as Node3D
	if is_instance_valid(z2_movable_clutter):
		z2_clutter_interact = z2_movable_clutter.get_node_or_null("Crate/Interactable")

	aux_breaker_interact = root.get_node_or_null("Props/AuxBreaker/Box/Interactable")
	aux_breaker_handle = root.get_node_or_null("Props/AuxBreaker/LeverHandle") as Node3D
	aux_breaker_ind_mat = _dup_mat(root.get_node_or_null("Props/AuxBreaker/Indicator") as MeshInstance3D)
	if is_instance_valid(deep_pantry_gate_e):
		deep_gate_e_ind_mat = _dup_mat(deep_pantry_gate_e.get_node_or_null("StatusBar") as MeshInstance3D)
	if is_instance_valid(deep_pantry_gate_s):
		deep_gate_s_ind_mat = _dup_mat(deep_pantry_gate_s.get_node_or_null("StatusBar") as MeshInstance3D)

	shelter_seal_interact = root.get_node_or_null("Props/ShelterLatch/Plate/Interactable")
	shelter_valve_handle = root.get_node_or_null("Props/ShelterLatch/ValveHandle") as Node3D
	shelter_lock_ind_mat = _dup_mat(root.get_node_or_null("Props/ShelterLatch/LockIndicator") as MeshInstance3D)
	if is_instance_valid(shelter_seal_interact):
		shelter_seal_interact.set("dist_selected", 1.2)
		shelter_seal_interact.set("dist_activatable", 1.5)
	delay_switch_interact = root.get_node_or_null("Props/DelaySwitch/Plate/Interactable")
	z3_switch_interact = root.get_node_or_null("Props/Zone3Switch/Plate/Interactable")
	z1_winch_interact = root.get_node_or_null("Props/Z1_WinchConsole/Plate/Interactable")
	z2_valve_interact = root.get_node_or_null("Props/Z2_PipeReleaseValve/Plate/Interactable")
	z3_shaper_interact = root.get_node_or_null("Props/Z3_LightShaperEmitter/Plate/Interactable")
	z4_winch_interact = root.get_node_or_null("Props/Z4_CounterweightWinch/Plate/Interactable")
	z3_light_shaper_cone = root.get_node_or_null("DynamicState/Z3_LightShaperCone") as Node3D

	delay_ind_mat = _dup_mat(root.get_node_or_null("Props/DelaySwitch/Indicator") as MeshInstance3D)
	z3_sw_ind_mat = _dup_mat(root.get_node_or_null("Props/Zone3Switch/Indicator") as MeshInstance3D)
	z1_winch_ind_mat = _dup_mat(root.get_node_or_null("Props/Z1_WinchConsole/Indicator") as MeshInstance3D)
	z2_valve_ind_mat = _dup_mat(root.get_node_or_null("Props/Z2_PipeReleaseValve/Indicator") as MeshInstance3D)
	z3_shaper_ind_mat = _dup_mat(root.get_node_or_null("Props/Z3_LightShaperEmitter/Indicator") as MeshInstance3D)
	z4_winch_ind_mat = _dup_mat(root.get_node_or_null("Props/Z4_CounterweightWinch/Indicator") as MeshInstance3D)
	shelter_beacon_mat = _dup_mat(root.get_node_or_null("Props/ShelterPips/BeaconBar") as MeshInstance3D)

	shelter_pip_mats.clear()
	for i in range(4):
		var pm := _dup_mat(root.get_node_or_null("Props/ShelterPips/Pip_%d" % i) as MeshInstance3D)
		if is_instance_valid(pm):
			shelter_pip_mats.append(pm)

	ration_nodes.clear()
	ration_interacts.clear()
	for i in range(1, 7):
		var key := "ration_%d" % i
		var rn := root.get_node_or_null("DynamicState/Ration_%d" % i) as Node3D
		if is_instance_valid(rn):
			ration_nodes[key] = rn
			var ri := rn.get_node_or_null("Interactable")
			if is_instance_valid(ri):
				ration_interacts[key] = ri

	_spawn_blackout_fx_and_tar()
	_init_procedural_sfx()
	_mount_tar_audio_director()
	if is_instance_valid(player) and player.has_signal("footstep"):
		if not player.is_connected("footstep", _on_player_footstep):
			player.connect("footstep", _on_player_footstep)
	_build_hud()
	WhiteboxRender.apply_to_scene(root)

	if is_instance_valid(runtime) and is_instance_valid(runtime.interactions):
		runtime.interactions.add_scan_root(root)

	_reset_cycle_state(false)

	if not _arrival_vo_fired:
		_arrival_vo_fired = true
		_trigger_narrator(Level3NarratorScript.BEAT_ARRIVAL_BLACKOUT)


func _dup_mat(mi: MeshInstance3D) -> StandardMaterial3D:
	if is_instance_valid(mi) and mi.material_override is StandardMaterial3D:
		var m := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		mi.material_override = m
		return m
	return null


func _build_hud() -> void:
	_hud_panel = PanelContainer.new()
	_hud_panel.name = "Level3StatusPanel"
	_hud_panel.position = Vector2(16, 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.75)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_hud_panel.add_theme_stylebox_override("panel", sb)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	_hud_panel.add_child(hbox)
	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 15)
	_hud_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	hbox.add_child(_hud_label)
	_delay_bonus_label = Label.new()
	_delay_bonus_label.add_theme_font_size_override("font_size", 16)
	_delay_bonus_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
	_delay_bonus_label.text = "+8.0s · 应急灯重启"
	_delay_bonus_label.visible = false
	hbox.add_child(_delay_bonus_label)
	ui_layer.add_child(_hud_panel)


func _update_hud() -> void:
	if not is_instance_valid(_hud_label):
		return
	var pips := ""
	for i in range(FOOD_REQUIRED):
		pips += "●" if i < food_count else "○"
	var tail := ""
	if victory or climax_state == ClimaxState.CLIMAX_SETTLED:
		tail = "  |  气闸已闭锁 · 熬过黑潮"
	elif climax_state == ClimaxState.CLIMAX_SEALING:
		tail = "  |  液压重门正在降落…"
	elif climax_state == ClimaxState.CLIMAX_HOLD_BREATH:
		tail = "  |  屏息等待锁闭确认…"
	elif blackout_active:
		var rem_z1 := maxf(0.0, (T_Z1_FLICKER + delay_bonus + FLICKER_TELEGRAPH) - blackout_t)
		_hud_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.58))
		_hud_label.text = "配给 %d/%d  |  停电 %.1fs · 撤回西侧气闸" % [food_count, FOOD_REQUIRED, rem_z1]
	elif aux_breaker_on:
		tail = "  |  深区已通电 · 电网超载警戒"
	else:
		tail = "  |  深区隔离栅已锁 · 先拉东区备用分闸"
	if not (blackout_active and climax_state == ClimaxState.NONE and not victory):
		_hud_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
		_hud_label.text = "配给: %s (%d/%d)%s" % [pips, food_count, FOOD_REQUIRED, tail]
	if is_instance_valid(_delay_bonus_label):
		if (_delay_hud_t > 0.0 or delay_boost_t > 0.0) and climax_state == ClimaxState.NONE:
			_delay_bonus_label.visible = true
			if delay_boost_t > 0.0:
				_delay_bonus_label.text = "+8.0s · 强光 %.1fs" % delay_boost_t
				_delay_bonus_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
			else:
				_delay_bonus_label.text = "+8.0s 延时"
				var alpha := clampf(_delay_hud_t / 0.8, 0.0, 1.0)
				_delay_bonus_label.modulate = Color(1.0, 1.0, 1.0, alpha)
		else:
			_delay_bonus_label.visible = false


func _set_subtree_enabled(node: Node, enabled: bool) -> void:
	if not is_instance_valid(node):
		return
	if node is Node3D:
		(node as Node3D).visible = enabled
	if node is CollisionObject3D:
		var co := node as CollisionObject3D
		co.collision_layer = 1 if enabled else 0
		co.collision_mask = 1 if enabled else 0
	for child in node.get_children():
		_set_subtree_enabled(child, enabled)


func _reset_cycle_state(count_death: bool) -> void:
	if count_death:
		death_count += 1
	food_count = 0
	collected_rations.clear()
	aux_breaker_on = false
	deep_gate_open_t = 0.0
	z2_clutter_cleared = false
	z2_clutter_t = 0.0
	if is_instance_valid(z2_movable_clutter):
		z2_movable_clutter.position = Vector3.ZERO
	if is_instance_valid(z2_clutter_interact):
		z2_clutter_interact.set("enabled", true)
	if is_instance_valid(aux_breaker_interact):
		aux_breaker_interact.set("enabled", true)
	if is_instance_valid(aux_breaker_handle):
		aux_breaker_handle.position.y = 0.04
	if is_instance_valid(shelter_valve_handle):
		shelter_valve_handle.rotation.z = 0.0

	z3_light_on = true
	z3_dark_t = 0.0
	z3_wall_dissolved = false

	blackout_active = false
	blackout_t = 0.0
	delay_used = false
	delay_bonus = 0.0
	delay_boost_t = 0.0
	overload_arc_t = 0.0
	_tar_boost_mode = false
	_z43_flicker_vo_fired = false
	_z21_flicker_vo_fired = false

	z4_black = false
	z3_black = false
	z2_black = false
	z1_black = false
	dark_exposure_t = 0.0

	victory = false
	climax_state = ClimaxState.NONE
	climax_t = 0.0
	shelter_door_y = DOOR_OPEN_Y
	_climax_hold_flash_idx = 0
	_settled_vo_triggered = false
	_delay_flash_t = 0.0
	_delay_hud_t = 0.0
	_door_pound_shake_t = 0.0
	_tar_drag_active = false
	if is_instance_valid(_hud_panel):
		_hud_panel.visible = true
		_hud_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if is_instance_valid(narrator):
		if narrator.has_method("reset"):
			narrator.call("reset")
		narrator.release_climax_mute()
	if is_instance_valid(_alarm_player):
		_alarm_player.stop()
	if is_instance_valid(_sfx_player):
		_sfx_player.stop()

	if is_instance_valid(shelter_door_sealed):
		shelter_door_sealed.position = Vector3(0.0, DOOR_OPEN_Y, 0.0)
	_set_subtree_enabled(shelter_door_sealed, false)
	if is_instance_valid(deep_pantry_gate_e):
		deep_pantry_gate_e.position = Vector3(0.0, GATE_CLOSED_Y, 0.0)
		_set_subtree_enabled(deep_pantry_gate_e, true)
	if is_instance_valid(deep_pantry_gate_s):
		deep_pantry_gate_s.position = Vector3(0.0, GATE_CLOSED_Y, 0.0)
		_set_subtree_enabled(deep_pantry_gate_s, true)
	for gmat in [deep_gate_e_ind_mat, deep_gate_s_ind_mat]:
		if is_instance_valid(gmat):
			gmat.emission = Color(0.95, 0.24, 0.18)
			gmat.emission_energy_multiplier = 1.5
	if is_instance_valid(shelter_lock_ind_mat):
		shelter_lock_ind_mat.emission = Color(0.35, 0.45, 0.55)
		shelter_lock_ind_mat.emission_energy_multiplier = 0.7
	_set_subtree_enabled(z3_dark_wall, true)
	_set_subtree_enabled(z2_collapse_floor, true)
	_set_subtree_enabled(z4_collapse_floor, true)

	if is_instance_valid(_tar_rule) and _tar_rule.has_method("set_elapsed_seconds"):
		_tar_rule.call("set_elapsed_seconds", INITIAL_TAR_ELAPSED_SEC)

	ration_delivered.clear()
	_delivery_t.clear()
	z3_shaper_on = false
	if is_instance_valid(z3_light_shaper_cone):
		z3_light_shaper_cone.visible = false
	for key in ration_nodes:
		var rn: Node3D = ration_nodes[key]
		if RATION_START_POS.has(key):
			rn.position = RATION_START_POS[key]
		_set_subtree_enabled(rn, true)
		ration_delivered[key] = false
		_delivery_t[key] = 0.0
		if ration_interacts.has(key):
			# Visible yet unreachable until delivered by its mechanism!
			ration_interacts[key].set("enabled", false)

	if is_instance_valid(shelter_seal_interact):
		shelter_seal_interact.set("enabled", false)
	if is_instance_valid(delay_switch_interact):
		delay_switch_interact.set("enabled", true)
	if is_instance_valid(z3_switch_interact):
		z3_switch_interact.set("enabled", true)
	if is_instance_valid(z1_winch_interact):
		z1_winch_interact.set("enabled", true)
	if is_instance_valid(z2_valve_interact):
		z2_valve_interact.set("enabled", true)
	if is_instance_valid(z3_shaper_interact):
		z3_shaper_interact.set("enabled", true)
	if is_instance_valid(z4_winch_interact):
		z4_winch_interact.set("enabled", true)

	_restore_zone_lights()
	_refresh_shelter_pips()
	_update_hud()

	# Spawn facing North-West so Shelter doorway + 4 pips + Ration #1 are all visible on Frame 1
	if is_instance_valid(player):
		player.controls = true
		player.set_two_speed_mode(false)
		player.shoulder_x_override = -1.0
		player.arm_length_override = -1.0
		player.ots_fov_override = -1.0
		player.spawn_at(Vector3(1.40, 0.02, 1.50), deg_to_rad(52.0))
		if is_instance_valid(world_env):
			LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, 0.0)
	if is_instance_valid(runtime):
		runtime.refresh_interactions()


func _restore_zone_lights() -> void:
	for l in [shelter_light, z1_light, z2_light, z3_light, z4_light, z3_door_fill_light]:
		if is_instance_valid(l):
			l.visible = true
	if is_instance_valid(shelter_light):
		shelter_light.light_color = Color(0.76, 0.96, 0.88)
		shelter_light.light_energy = 1.25
		shelter_light.omni_range = 7.5
	if is_instance_valid(z1_light):
		z1_light.light_energy = 1.15
	if is_instance_valid(z2_light):
		z2_light.light_energy = 1.10
	if is_instance_valid(z3_light):
		z3_light.light_energy = 1.05
	if is_instance_valid(z4_light):
		# Deep pantry starts on dim standby until AuxBreaker supplies main power
		z4_light.light_energy = 1.12 if aux_breaker_on else 0.28
	if is_instance_valid(z3_door_fill_light):
		z3_door_fill_light.light_energy = 0.42
	if is_instance_valid(env_lit):
		env_lit.ambient_light_color = Color(0.54, 0.60, 0.68)
		env_lit.ambient_light_energy = 0.20
		env_lit.tonemap_exposure = 0.88
		env_lit.fog_enabled = false
		env_lit.fog_density = 0.0
	for ev in [env_z1_dark, env_z2_dark, env_z3_dark, env_z4_dark]:
		if is_instance_valid(ev):
			ev.active = false
	for el in _emergency_lights:
		if is_instance_valid(el):
			el.visible = false
			el.light_energy = 0.0
	for em in _emergency_lamp_mats:
		if is_instance_valid(em):
			em.emission_energy_multiplier = 0.05
	for dl in _delay_strip_lights:
		if is_instance_valid(dl):
			dl.visible = false
			dl.light_energy = 0.0
	for dm in _delay_strip_mats:
		if is_instance_valid(dm):
			dm.emission_energy_multiplier = 0.04
	for al in _arc_lights:
		if is_instance_valid(al):
			al.visible = false
			al.light_energy = 0.0
	for am in _arc_spark_meshes:
		if is_instance_valid(am):
			am.visible = false
	for gl in _gate_unlock_lights:
		if is_instance_valid(gl):
			gl.visible = false
			gl.light_energy = 0.0
	if is_instance_valid(_tar_root):
		_tar_root.visible = false
	if is_instance_valid(_tar_plane):
		_tar_plane.position.y = -0.14
	if is_instance_valid(_tar_wave):
		_tar_wave.position = Vector3(7.5, -0.14, -3.0)
	for sm in _tar_seams:
		if is_instance_valid(sm):
			sm.position.y = -0.08
	for idx in range(_tar_strands.size()):
		var st := _tar_strands[idx]
		if is_instance_valid(st):
			st.scale = Vector3(1.0, 0.05, 1.0)
			if idx < _tar_strand_base_x.size():
				st.position.x = _tar_strand_base_x[idx]
	if is_instance_valid(_alarm_player):
		_alarm_player.stop()
	_alarm_cooldown = 0.0


func _refresh_shelter_pips() -> void:
	for i in range(shelter_pip_mats.size()):
		var m := shelter_pip_mats[i]
		if i < food_count:
			m.emission = Color(0.22, 0.96, 0.58)
			m.emission_energy_multiplier = 2.0
		else:
			m.emission = Color(0.92, 0.28, 0.20)
			m.emission_energy_multiplier = 1.0
	if is_instance_valid(shelter_beacon_mat):
		if food_count >= FOOD_REQUIRED:
			shelter_beacon_mat.emission = Color(0.18, 1.0, 0.62)
			shelter_beacon_mat.emission_energy_multiplier = 2.8
		else:
			shelter_beacon_mat.emission = Color(0.35, 0.45, 0.55)
			shelter_beacon_mat.emission_energy_multiplier = 0.6


func _zone_of(pos: Vector3) -> int:
	if pos.x < -2.0:
		return 0
	if pos.z < -4.5:
		return 4 if pos.x < 6.0 else 3
	return 2 if pos.x >= 6.0 else 1


func _process(delta: float) -> void:
	_pulse_t += delta
	if is_instance_valid(world_env) and is_instance_valid(player):
		LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, delta)

	# Smoothly slide Zone 2 crate cleanly south-east out of camera sightline
	if z2_clutter_cleared and z2_clutter_t < 1.0 and is_instance_valid(z2_movable_clutter):
		z2_clutter_t = minf(1.0, z2_clutter_t + delta * 1.6)
		var e := z2_clutter_t * z2_clutter_t * (3.0 - 2.0 * z2_clutter_t)
		z2_movable_clutter.position = Vector3(2.85 * e, 0.0, 0.0)

	# Smoothly deliver mechanism-driven rations from elevated/caged/chasm sightlines into reach
	for key in ration_delivered:
		if bool(ration_delivered[key]) and float(_delivery_t.get(key, 0.0)) < 1.0:
			var t_new := minf(1.0, float(_delivery_t.get(key, 0.0)) + delta * 0.85)
			_delivery_t[key] = t_new
			var ease_d := t_new * t_new * (3.0 - 2.0 * t_new)
			if ration_nodes.has(key) and RATION_START_POS.has(key) and RATION_DELIVERED_POS.has(key):
				var rn: Node3D = ration_nodes[key]
				rn.position = (RATION_START_POS[key] as Vector3).lerp(RATION_DELIVERED_POS[key] as Vector3, ease_d)
			if t_new >= 1.0 and ration_interacts.has(key) and not bool(collected_rations.get(key, false)):
				ration_interacts[key].set("enabled", true)
				if is_instance_valid(runtime):
					runtime.refresh_interactions()

	# Smoothly raise Deep Pantry electric security gates once AuxBreaker is engaged
	if aux_breaker_on and deep_gate_open_t < 1.0:
		deep_gate_open_t = minf(1.0, deep_gate_open_t + delta * 0.95)
		var eg := deep_gate_open_t * deep_gate_open_t * (3.0 - 2.0 * deep_gate_open_t)
		var gy := lerpf(GATE_CLOSED_Y, GATE_OPEN_Y, eg)
		if is_instance_valid(deep_pantry_gate_e):
			deep_pantry_gate_e.position.y = gy
		if is_instance_valid(deep_pantry_gate_s):
			deep_pantry_gate_s.position.y = gy
		for gmat in [deep_gate_e_ind_mat, deep_gate_s_ind_mat]:
			if is_instance_valid(gmat):
				gmat.emission = Color(0.16, 1.0, 0.52)
				gmat.emission_energy_multiplier = 3.4 + 1.4 * absf(sin(_pulse_t * 14.0))
		for gl in _gate_unlock_lights:
			if is_instance_valid(gl):
				gl.visible = true
				gl.light_energy = 2.8 * (1.0 - deep_gate_open_t * 0.65)
		if deep_gate_open_t >= 0.45:
			_set_subtree_collision_only(deep_pantry_gate_e, false)
			_set_subtree_collision_only(deep_pantry_gate_s, false)
		if deep_gate_open_t >= 1.0:
			_set_subtree_enabled(deep_pantry_gate_e, false)
			_set_subtree_enabled(deep_pantry_gate_s, false)
			for gl in _gate_unlock_lights:
				if is_instance_valid(gl):
					gl.visible = false
					gl.light_energy = 0.0

	# Update electrical arc spark flash (fires on AuxBreaker engage & overload blackout trip)
	_update_arc_sparks(delta)

	if is_instance_valid(aux_breaker_ind_mat):
		if blackout_active:
			aux_breaker_ind_mat.emission = Color(0.55, 0.08, 0.06)
			aux_breaker_ind_mat.emission_energy_multiplier = 0.25
		elif aux_breaker_on:
			aux_breaker_ind_mat.emission = Color(1.0, 0.36, 0.12)
			aux_breaker_ind_mat.emission_energy_multiplier = 1.6 + 1.2 * absf(sin(_pulse_t * 10.0))
		else:
			aux_breaker_ind_mat.emission = Color(1.0, 0.68, 0.18)
			aux_breaker_ind_mat.emission_energy_multiplier = 1.2 + 0.9 * absf(sin(_pulse_t * 4.5))

	if is_instance_valid(shelter_lock_ind_mat) and climax_state == ClimaxState.NONE:
		if food_count >= FOOD_REQUIRED:
			shelter_lock_ind_mat.emission = Color(0.20, 1.0, 0.60)
			shelter_lock_ind_mat.emission_energy_multiplier = 1.8 + 1.0 * absf(sin(_pulse_t * 6.0))
		else:
			shelter_lock_ind_mat.emission = Color(0.35, 0.45, 0.55)
			shelter_lock_ind_mat.emission_energy_multiplier = 0.7

	# Zone 3 local darkness puzzle (non-reverting)
	if not z3_light_on and not z3_wall_dissolved:
		z3_dark_t += delta
		if z3_dark_t >= Z3_DARK_SHIFT_SECONDS:
			z3_wall_dissolved = true
			_set_subtree_enabled(z3_dark_wall, false)

	if is_instance_valid(z3_sw_ind_mat):
		if z3_wall_dissolved:
			z3_sw_ind_mat.emission = Color(0.22, 0.96, 0.62)
			z3_sw_ind_mat.emission_energy_multiplier = 1.6
		elif not z3_light_on:
			z3_sw_ind_mat.emission = Color(1.0, 0.48, 0.16)
			z3_sw_ind_mat.emission_energy_multiplier = 1.2 + 1.0 * absf(sin(_pulse_t * 6.0))
		else:
			z3_sw_ind_mat.emission = Color(0.42, 0.16, 0.16)
			z3_sw_ind_mat.emission_energy_multiplier = 0.22

	if is_instance_valid(delay_ind_mat):
		if delay_boost_t > 0.0:
			delay_ind_mat.emission = Color(0.92, 0.98, 1.0)
			delay_ind_mat.emission_energy_multiplier = 2.8 + 0.8 * absf(sin(_pulse_t * 12.0))
		elif delay_used:
			delay_ind_mat.emission = Color(0.25, 0.95, 0.60)
			delay_ind_mat.emission_energy_multiplier = 1.8
		elif blackout_active:
			delay_ind_mat.emission = Color(1.0, 0.68, 0.16)
			delay_ind_mat.emission_energy_multiplier = 1.4 + 1.2 * absf(sin(_pulse_t * 8.0))
		else:
			delay_ind_mat.emission = Color(0.35, 0.55, 0.72)
			delay_ind_mat.emission_energy_multiplier = 0.7

	if climax_state != ClimaxState.NONE:
		_process_climax(delta)
		return

	if victory:
		_apply_settled_refuge_atmosphere(delta)
		return

	if blackout_active:
		blackout_t += delta
		if delay_boost_t > 0.0:
			delay_boost_t = maxf(0.0, delay_boost_t - delta)
		_update_retreat_tar_drag()
		_sync_global_tar_cycle(blackout_t, false)
		_update_blackout_atmosphere_and_tar(delta)
		_update_zone_blackout(4, T_Z4_FLICKER, z4_light, env_z4_dark, z4_collapse_floor)
		_update_zone_blackout(3, T_Z3_FLICKER, z3_light, env_z3_dark, null)
		_update_zone_blackout(2, T_Z2_FLICKER + delay_bonus, z2_light, env_z2_dark, z2_collapse_floor)
		_update_zone_blackout(1, T_Z1_FLICKER + delay_bonus, z1_light, env_z1_dark, null)
		_update_hud()
	elif _tar_drag_active and is_instance_valid(player):
		_tar_drag_active = false
		_tar_boost_mode = false
		player.set_two_speed_mode(false)

	if is_instance_valid(player):
		var pos := player.global_position
		if pos.y < -3.0:
			_reset_cycle_state(true)
			return
		var cur_z := _zone_of(pos)
		var in_lethal_dark := (
			(cur_z == 4 and z4_black)
			or (cur_z == 3 and z3_black)
			or (cur_z == 2 and z2_black)
			or (cur_z == 1 and z1_black)
		)
		if in_lethal_dark:
			dark_exposure_t += delta
			if dark_exposure_t >= DARK_CRUSH_GRACE:
				_reset_cycle_state(true)
				return
		else:
			dark_exposure_t = maxf(0.0, dark_exposure_t - delta * 2.0)


func _physics_process(_delta: float) -> void:
	if blackout_active and climax_state == ClimaxState.NONE:
		_update_retreat_tar_drag()


func _set_subtree_collision_only(node: Node, enabled: bool) -> void:
	if not is_instance_valid(node):
		return
	if node is CollisionObject3D:
		var co := node as CollisionObject3D
		co.collision_layer = 1 if enabled else 0
		co.collision_mask = 1 if enabled else 0
	for child in node.get_children():
		_set_subtree_collision_only(child, enabled)


func _update_arc_sparks(delta: float) -> void:
	if overload_arc_t > 0.0:
		overload_arc_t = maxf(0.0, overload_arc_t - delta)
		var active_flash := sin(_pulse_t * 74.0) > -0.15
		var decay := clampf(overload_arc_t / 0.85, 0.0, 1.0)
		for i in range(_arc_lights.size()):
			var al := _arc_lights[i]
			if is_instance_valid(al):
				var phase_on := sin(_pulse_t * (68.0 + float(i) * 19.0)) > -0.05
				al.visible = phase_on
				al.light_energy = (3.8 + 2.4 * absf(sin(_pulse_t * 53.0 + float(i)))) * decay if phase_on else 0.0
		for j in range(_arc_spark_meshes.size()):
			var sm := _arc_spark_meshes[j]
			if is_instance_valid(sm):
				sm.visible = active_flash and (sin(_pulse_t * (81.0 + float(j) * 23.0)) > 0.1)
				sm.scale = Vector3(1.0, 0.5 + 1.2 * absf(sin(_pulse_t * 60.0 + float(j))), 1.0)
	else:
		for al in _arc_lights:
			if is_instance_valid(al) and al.visible:
				al.visible = false
				al.light_energy = 0.0
		for sm in _arc_spark_meshes:
			if is_instance_valid(sm) and sm.visible:
				sm.visible = false


func _update_retreat_tar_drag() -> void:
	if not is_instance_valid(player):
		return
	var should_drag := blackout_active and climax_state == ClimaxState.NONE and player.global_position.x > SHELTER_ENTRY_X
	if should_drag:
		var boost_active := delay_boost_t > 0.0
		var walk_spd := DELAY_BOOST_WALK_SPEED if boost_active else TAR_RETREAT_WALK_SPEED
		var max_spd := DELAY_BOOST_MAX_SPEED if boost_active else TAR_RETREAT_MAX_SPEED
		if not _tar_drag_active or _tar_boost_mode != boost_active:
			_tar_drag_active = true
			_tar_boost_mode = boost_active
			player.set_two_speed_mode(true, walk_spd, max_spd)
		var planar := Vector2(player.velocity.x, player.velocity.z)
		if planar.length() > max_spd:
			var clamped := planar.normalized() * max_spd
			player.velocity.x = clamped.x
			player.velocity.z = clamped.y
	elif _tar_drag_active:
		_tar_drag_active = false
		_tar_boost_mode = false
		player.set_two_speed_mode(false)


func _sync_global_tar_cycle(t_blackout: float, climax_surge: bool) -> void:
	# Sync blackout/climax rain & flow state to TarWeatherDirector without mutating
	# GlobalTarCycleRule's master clock (prevents blackboard state tearing).
	var target_rain := 0.0
	var target_flow := 0.0
	if climax_surge:
		var u := clampf(climax_t / maxf(CLIMAX_SEALING_DURATION, 0.01), 0.0, 1.0)
		target_rain = 1.0
		target_flow = lerpf(0.82, 1.0, u)
	else:
		var frac := clampf(t_blackout / 16.0, 0.0, 1.0)
		target_rain = clampf(0.35 + 0.65 * clampf(t_blackout / 5.0, 0.0, 1.0), 0.0, 1.0)
		target_flow = lerpf(0.20, 0.85, frac)

	var wd := get_node_or_null("/root/TarWeatherDirector")
	if is_instance_valid(wd):
		if wd.has_method("set_climax_state"):
			wd.call("set_climax_state", target_rain, target_flow, climax_surge)
		elif wd.has_method("set_weather_state"):
			wd.call("set_weather_state", target_rain, target_flow)
		else:
			if "rain_intensity" in wd:
				wd.set("rain_intensity", target_rain)
			if "flow_progress" in wd:
				wd.set("flow_progress", target_flow)
	elif is_instance_valid(_tar_audio):
		var in_shelter := is_instance_valid(player) and player.global_position.x <= SHELTER_ENTRY_X
		_tar_audio.set_weather_override(target_rain, target_flow, in_shelter)


func _apply_settled_refuge_atmosphere(delta: float) -> void:
	if is_instance_valid(env_lit):
		env_lit.ambient_light_color = env_lit.ambient_light_color.lerp(Color(0.24, 0.36, 0.34), clampf(delta * 3.0, 0.0, 1.0))
		env_lit.ambient_light_energy = lerpf(env_lit.ambient_light_energy, 0.14, clampf(delta * 3.0, 0.0, 1.0))
		env_lit.tonemap_exposure = lerpf(env_lit.tonemap_exposure, 0.84, clampf(delta * 3.0, 0.0, 1.0))
		env_lit.fog_density = lerpf(env_lit.fog_density, 0.006, clampf(delta * 3.0, 0.0, 1.0))
	if is_instance_valid(shelter_light):
		shelter_light.visible = true
		shelter_light.light_color = shelter_light.light_color.lerp(Color(0.58, 0.96, 0.80), clampf(delta * 4.0, 0.0, 1.0))
		shelter_light.light_energy = lerpf(shelter_light.light_energy, 1.85, clampf(delta * 4.0, 0.0, 1.0))


func _begin_climax_sealing() -> void:
	climax_state = ClimaxState.CLIMAX_SEALING
	climax_t = 0.0
	_climax_hold_flash_idx = 0
	_settled_vo_triggered = false
	shelter_door_y = DOOR_OPEN_Y
	# Immediately flush & silence all residual narrator lines before sealing begins
	if is_instance_valid(narrator):
		narrator.flush_all_and_mute(0.15)
	if _tar_drag_active and is_instance_valid(player):
		_tar_drag_active = false
		_tar_boost_mode = false
		player.set_two_speed_mode(false)
	if is_instance_valid(shelter_valve_handle):
		shelter_valve_handle.rotation.z = deg_to_rad(-42.0)
	if is_instance_valid(shelter_lock_ind_mat):
		shelter_lock_ind_mat.emission = Color(1.0, 0.58, 0.14)
		shelter_lock_ind_mat.emission_energy_multiplier = 2.4
	if is_instance_valid(shelter_seal_interact):
		shelter_seal_interact.set("enabled", false)
	if is_instance_valid(shelter_door_sealed):
		shelter_door_sealed.position = Vector3(0.0, DOOR_OPEN_Y, 0.0)
		_set_subtree_enabled(shelter_door_sealed, true)
	if is_instance_valid(player):
		player.controls = false
		player.clear_ai_input()
		player.velocity = Vector3.ZERO
		# Right-shoulder over-the-shoulder framing looking east through the closing airlock doorway
		player.shoulder_sign = 1.0
		player.shoulder_x_override = 0.44
		player.arm_length_override = 1.42
		player.ots_fov_override = 64.0
		var to_hall := Vector3(1.80, 0.0, 0.05) - player.global_position
		_climax_target_yaw = atan2(-to_hall.x, -to_hall.z)
		player.ai_has_look_yaw = true
		player.ai_look_yaw = _climax_target_yaw
		player.trigger_controller_action(&"interact")
	_play_sfx("door_hydraulic", -4.0)
	_update_hud()
	if is_instance_valid(runtime):
		runtime.refresh_interactions()


func _process_climax(delta: float) -> void:
	climax_t += delta
	match climax_state:
		ClimaxState.CLIMAX_SEALING:
			# Smoothly fade out top-left ration HUD panel upon entering CLIMAX_SEALING
			if is_instance_valid(_hud_panel):
				var hud_a := clampf(1.0 - (climax_t / 0.55), 0.0, 1.0)
				_hud_panel.modulate = Color(1.0, 1.0, 1.0, hud_a)
				if hud_a <= 0.01:
					_hud_panel.visible = false
			if is_instance_valid(player):
				player.controls = false
				player.clear_ai_input()
				player.velocity = Vector3.ZERO
				var turn_a := clampf(delta * 4.4, 0.0, 1.0)
				player.yaw = lerp_angle(player.yaw, _climax_target_yaw, turn_a)
				player.body_yaw = lerp_angle(player.body_yaw, _climax_target_yaw, turn_a)
				player.pitch = lerpf(player.pitch, deg_to_rad(-3.0), clampf(delta * 3.0, 0.0, 1.0))
				player.ai_has_look_yaw = true
				player.ai_look_yaw = _climax_target_yaw

			# Heavy airlock door hydraulic descent (+2.55 -> +0.02, last 0.3s accelerated slam)
			var hyd_dur := CLIMAX_SEALING_DURATION - 0.3
			var jitter_z := 0.0
			if climax_t < hyd_dur:
				var u_hyd := clampf(climax_t / hyd_dur, 0.0, 1.0)
				shelter_door_y = lerpf(DOOR_OPEN_Y, 0.42, u_hyd) + sin(_pulse_t * 44.0) * 0.008
				jitter_z = sin(_pulse_t * 37.0) * 0.004
			else:
				var u_slam := clampf((climax_t - hyd_dur) / 0.3, 0.0, 1.0)
				shelter_door_y = lerpf(0.42, DOOR_CLOSED_Y, u_slam * u_slam)
				jitter_z = 0.0
			if is_instance_valid(shelter_door_sealed):
				shelter_door_sealed.position = Vector3(0.0, shelter_door_y, jitter_z)

			# Force Z1 hall light to violently strobe -> completely extinguish
			if climax_t < 2.35:
				if is_instance_valid(z1_light):
					z1_light.visible = true
					var strobe := 1.0 if sin(_pulse_t * 38.0) > -0.15 else 0.04
					z1_light.light_energy = 1.35 * strobe * (1.0 - 0.35 * (climax_t / 2.35))
			else:
				z1_black = true
				if is_instance_valid(z1_light):
					z1_light.visible = false
				if is_instance_valid(env_z1_dark):
					env_z1_dark.active = true

			# Surge exterior tar & aerial strands right up to the threshold line (x = -1.94)
			_sync_global_tar_cycle(blackout_t, true)
			_update_climax_exterior_tar(clampf(climax_t / CLIMAX_SEALING_DURATION, 0.0, 1.0))

			if climax_t >= CLIMAX_SEALING_DURATION:
				shelter_door_y = DOOR_CLOSED_Y
				if is_instance_valid(shelter_door_sealed):
					shelter_door_sealed.position = Vector3(0.0, DOOR_CLOSED_Y, 0.0)
				if is_instance_valid(_alarm_player):
					_alarm_player.stop()
				_play_sfx("door_seal", -1.5)
				if is_instance_valid(player):
					player.add_camera_trauma(0.45)
					player.kick_fov(-2.4)
				climax_state = ClimaxState.CLIMAX_HOLD_BREATH
				climax_t = 0.0
				_climax_hold_flash_idx = 0
				_update_hud()

		ClimaxState.CLIMAX_HOLD_BREATH:
			if is_instance_valid(player):
				player.controls = false
				player.clear_ai_input()
				player.velocity = Vector3.ZERO
				player.yaw = lerp_angle(player.yaw, _climax_target_yaw, clampf(delta * 4.0, 0.0, 1.0))
				player.body_yaw = lerp_angle(player.body_yaw, _climax_target_yaw, clampf(delta * 4.0, 0.0, 1.0))

			# Interior lamp drops to faint dark-red emergency residual flicker (never pitch black) while 3 heavy muffled door pounds rattle the slab
			if is_instance_valid(env_lit):
				env_lit.ambient_light_color = env_lit.ambient_light_color.lerp(Color(0.18, 0.06, 0.06), clampf(delta * 5.0, 0.0, 1.0))
				env_lit.ambient_light_energy = lerpf(env_lit.ambient_light_energy, 0.095, clampf(delta * 5.0, 0.0, 1.0))
				env_lit.tonemap_exposure = lerpf(env_lit.tonemap_exposure, 0.80, clampf(delta * 5.0, 0.0, 1.0))

			var flash_energy := 0.34 + 0.12 * absf(sin(_pulse_t * 17.0))
			if climax_t >= 0.50 and _climax_hold_flash_idx == 0:
				_climax_hold_flash_idx = 1
				_door_pound_shake_t = 0.25
				_play_sfx("door_thud", -1.6)
				if is_instance_valid(player):
					player.add_camera_trauma(0.34)
			elif climax_t >= 1.12 and _climax_hold_flash_idx == 1:
				_climax_hold_flash_idx = 2
				_door_pound_shake_t = 0.27
				_play_sfx("door_thud", -0.8)
				if is_instance_valid(player):
					player.add_camera_trauma(0.38)
			elif climax_t >= 1.70 and _climax_hold_flash_idx == 2:
				_climax_hold_flash_idx = 3
				_door_pound_shake_t = 0.22
				_play_sfx("door_thud", -2.2)
				if is_instance_valid(player):
					player.add_camera_trauma(0.28)

			if _door_pound_shake_t > 0.0:
				_door_pound_shake_t = maxf(0.0, _door_pound_shake_t - delta)
				if is_instance_valid(shelter_door_sealed):
					var amp := (_door_pound_shake_t / 0.27) * 0.026
					shelter_door_sealed.position = Vector3(-amp * absf(sin(_pulse_t * 62.0)), DOOR_CLOSED_Y, sin(_pulse_t * 48.0) * amp * 0.45)
			elif is_instance_valid(shelter_door_sealed):
				shelter_door_sealed.position = Vector3(0.0, DOOR_CLOSED_Y, 0.0)

			var impact_surge := (
				(climax_t >= 0.50 and climax_t <= 0.74)
				or (climax_t >= 1.12 and climax_t <= 1.36)
				or (climax_t >= 1.70 and climax_t <= 1.94)
			)
			if impact_surge:
				flash_energy = 0.52 if sin(_pulse_t * 52.0) > 0.0 else 0.96
			if is_instance_valid(shelter_light):
				shelter_light.visible = true
				shelter_light.light_color = Color(0.92, 0.28, 0.16) if impact_surge else Color(0.82, 0.20, 0.14)
				shelter_light.light_energy = flash_energy

			if climax_t >= CLIMAX_HOLD_BREATH_DURATION:
				if is_instance_valid(shelter_door_sealed):
					shelter_door_sealed.position = Vector3(0.0, DOOR_CLOSED_Y, 0.0)
				_play_sfx("bolt_lock", -2.5)
				if is_instance_valid(shelter_lock_ind_mat):
					shelter_lock_ind_mat.emission = Color(0.18, 1.0, 0.58)
					shelter_lock_ind_mat.emission_energy_multiplier = 2.6
				climax_state = ClimaxState.CLIMAX_SETTLED
				climax_t = 0.0
				_settled_vo_triggered = false
				victory = true
				if is_instance_valid(player):
					player.controls = true
					player.set_two_speed_mode(false)
				_update_hud()

		ClimaxState.CLIMAX_SETTLED:
			_apply_settled_refuge_atmosphere(delta)
			# Play P1 resolution narration 0.4s after lights begin to brighten back up
			if not _settled_vo_triggered and climax_t >= 0.4:
				_settled_vo_triggered = true
				if is_instance_valid(narrator):
					narrator.release_climax_mute()
				_trigger_narrator(Level3NarratorScript.BEAT_LATCH_SEALED)
			# Gentle cinematic slow pull-back & subtle pan so the closing shot breathes organically
			if is_instance_valid(player):
				var u_cam := clampf(climax_t / 14.0, 0.0, 1.0)
				var ease_u := u_cam * u_cam * (3.0 - 2.0 * u_cam)
				player.arm_length_override = lerpf(1.42, 1.82, ease_u)
				player.shoulder_x_override = lerpf(0.44, 0.50, ease_u)
				player.ots_fov_override = lerpf(64.0, 59.0, ease_u)
				var drift_yaw := _climax_target_yaw + sin(climax_t * 0.24) * deg_to_rad(5.0)
				player.yaw = lerp_angle(player.yaw, drift_yaw, clampf(delta * 1.4, 0.0, 1.0))
				player.pitch = lerpf(player.pitch, deg_to_rad(1.2), clampf(delta * 0.45, 0.0, 1.0))


func _update_climax_exterior_tar(_u: float) -> void:
	# Legacy BlackoutTarFlood disabled: unified tar shader/weather system owns exterior tar visuals.
	if is_instance_valid(_tar_root):
		_tar_root.visible = false


func _update_zone_blackout(z_idx: int, t_start: float, light: OmniLight3D, dark_vol: LocalEnvVol, collapse_floor: Node3D) -> void:
	if blackout_t < t_start:
		return
	if (z_idx == 4 or z_idx == 3) and not _z43_flicker_vo_fired and blackout_t >= 3.2:
		_z43_flicker_vo_fired = true
		_trigger_narrator(Level3NarratorScript.BEAT_TAR_RISING)
	elif (z_idx == 2 or z_idx == 1) and not _z21_flicker_vo_fired:
		_z21_flicker_vo_fired = true
		_trigger_narrator(Level3NarratorScript.BEAT_DEEP_DARK_FLICKER)

	var elapsed := blackout_t - t_start
	if elapsed < FLICKER_TELEGRAPH:
		if is_instance_valid(light):
			light.visible = true
			light.light_energy = 1.1 * (0.2 + 0.8 * absf(sin(_pulse_t * 22.0)))
	else:
		if is_instance_valid(light):
			light.visible = false
		if is_instance_valid(dark_vol):
			dark_vol.active = true
		if is_instance_valid(collapse_floor):
			_set_subtree_enabled(collapse_floor, false)
		match z_idx:
			4: z4_black = true
			3: z3_black = true
			2: z2_black = true
			1: z1_black = true


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if victory:
		return
	if action_id.begins_with("pickup_ration_"):
		var key := action_id.replace("pickup_", "")
		if not collected_rations.get(key, false):
			collected_rations[key] = true
			food_count += 1
			if ration_nodes.has(key):
				_set_subtree_enabled(ration_nodes[key], false)
			if ration_interacts.has(key):
				ration_interacts[key].set("enabled", false)
			_refresh_shelter_pips()
			_play_sfx("pickup", -5.0)
			if food_count == 1:
				_trigger_narrator(Level3NarratorScript.BEAT_FIRST_RATION)
			if food_count >= FOOD_REQUIRED and not blackout_active:
				blackout_active = true
				blackout_t = 0.0
				overload_arc_t = 1.25
				_alarm_cooldown = 1.45
				_update_retreat_tar_drag()
				if is_instance_valid(shelter_seal_interact):
					shelter_seal_interact.set("enabled", true)
				_play_sfx("breaker", -1.8)
				if is_instance_valid(player):
					player.add_camera_trauma(0.32)
					player.kick_fov(-2.0)
				# Immediately flush & preempt all P3 collection banter; dispatch P2 retreat alert within 0.15s
				if is_instance_valid(narrator):
					narrator.preempt_for_priority(Level3NarratorScript.PRIORITY_P2, 0.08)
				_trigger_narrator(Level3NarratorScript.BEAT_SHELTER_DASH, 0.15)
			_update_hud()
			if is_instance_valid(player):
				player.trigger_controller_action(&"interact")
			if is_instance_valid(runtime):
				runtime.refresh_interactions()
		return

	match action_id:
		"activate_aux_breaker":
			if not aux_breaker_on:
				aux_breaker_on = true
				deep_gate_open_t = 0.0
				overload_arc_t = 0.45
				_play_sfx("aux_breaker", -0.8)
				if is_instance_valid(aux_breaker_interact):
					aux_breaker_interact.set("enabled", false)
				if is_instance_valid(aux_breaker_handle):
					aux_breaker_handle.position.y = -0.10
				for gmat in [deep_gate_e_ind_mat, deep_gate_s_ind_mat]:
					if is_instance_valid(gmat):
						gmat.emission = Color(0.16, 1.0, 0.52)
						gmat.emission_energy_multiplier = 4.2
				for gl in _gate_unlock_lights:
					if is_instance_valid(gl):
						gl.visible = true
						gl.light_energy = 2.8
				if is_instance_valid(z4_light) and not z4_black:
					z4_light.visible = true
					z4_light.light_energy = 1.15
				if is_instance_valid(player):
					player.add_camera_trauma(0.16)
					player.kick_fov(1.4)
					player.trigger_controller_action(&"interact")
				_update_hud()
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"clear_z2_clutter":
			if not z2_clutter_cleared:
				z2_clutter_cleared = true
				z2_clutter_t = 0.0
				_play_sfx("crate", -6.0)
				if is_instance_valid(z2_clutter_interact):
					z2_clutter_interact.set("enabled", false)
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"toggle_z3_light":
			if not z3_black:
				z3_light_on = not z3_light_on
				_play_sfx("switch", -6.0)
				if is_instance_valid(z3_light):
					z3_light.visible = z3_light_on
				if is_instance_valid(env_z3_dark):
					env_z3_dark.active = not z3_light_on
				if not z3_light_on:
					z3_dark_t = 0.0
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
		"delay_blackout":
			if not delay_used:
				delay_used = true
				delay_bonus = DELAY_BONUS_SEC
				delay_boost_t = DELAY_BOOST_DURATION
				_delay_flash_t = 1.60
				_delay_hud_t = DELAY_BOOST_DURATION + 0.8
				_play_sfx("delay_breaker", -1.5)
				if is_instance_valid(delay_switch_interact):
					delay_switch_interact.set("enabled", false)
				_update_retreat_tar_drag()
				if is_instance_valid(player):
					player.add_camera_trauma(0.18)
					player.kick_fov(2.2)
					player.trigger_controller_action(&"interact")
				_update_hud()
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"deliver_ration_1":
			if not aux_breaker_on:
				_play_sfx("switch", -5.5)
				if is_instance_valid(_hud_label):
					_hud_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.34))
					_hud_label.text = "天车绞盘未通电：请先前往东区合上备用配电分闸！"
				return
			if not bool(ration_delivered.get("ration_1", false)):
				ration_delivered["ration_1"] = true
				_delivery_t["ration_1"] = 0.0
				_play_sfx("door_hydraulic", -6.0)
				if is_instance_valid(z1_winch_interact):
					z1_winch_interact.set("enabled", false)
				if is_instance_valid(z1_winch_ind_mat):
					z1_winch_ind_mat.emission = Color(0.22, 0.96, 0.58)
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
				_update_hud()
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"deliver_ration_2":
			if not aux_breaker_on:
				_play_sfx("switch", -5.5)
				if is_instance_valid(_hud_label):
					_hud_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.34))
					_hud_label.text = "水压放料阀未通电：请先前往东区合上备用配电分闸！"
				return
			if not bool(ration_delivered.get("ration_2", false)):
				ration_delivered["ration_2"] = true
				_delivery_t["ration_2"] = 0.0
				ration_delivered["ration_5"] = true
				_delivery_t["ration_5"] = 0.0
				_play_sfx("crate", -4.5)
				if is_instance_valid(z2_valve_interact):
					z2_valve_interact.set("enabled", false)
				if is_instance_valid(z2_valve_ind_mat):
					z2_valve_ind_mat.emission = Color(0.22, 0.96, 0.58)
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
				_update_hud()
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"engage_z3_light_shaper":
			if not aux_breaker_on:
				_play_sfx("switch", -5.5)
				if is_instance_valid(_hud_label):
					_hud_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.34))
					_hud_label.text = "光照定型台未通电：请先前往东区合上备用配电分闸！"
				return
			if not z3_wall_dissolved:
				_play_sfx("switch", -5.5)
				if is_instance_valid(_hud_label):
					_hud_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.34))
					_hud_label.text = "隔墙阻挡传送轨：请先关闭冷藏隔间灯以消融暗墙！"
				return
			if not z3_shaper_on:
				z3_shaper_on = true
				ration_delivered["ration_3"] = true
				_delivery_t["ration_3"] = 0.0
				if is_instance_valid(z3_light_shaper_cone):
					z3_light_shaper_cone.visible = true
				_play_sfx("aux_breaker", -3.0)
				if is_instance_valid(z3_shaper_interact):
					z3_shaper_interact.set("enabled", false)
				if is_instance_valid(z3_shaper_ind_mat):
					z3_shaper_ind_mat.emission = Color(0.22, 0.96, 0.58)
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
				_update_hud()
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"deliver_ration_4":
			if not aux_breaker_on:
				_play_sfx("switch", -5.5)
				if is_instance_valid(_hud_label):
					_hud_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.34))
					_hud_label.text = "深区绞盘未通电：请先前往东区合上备用配电分闸！"
				return
			if not bool(ration_delivered.get("ration_4", false)):
				ration_delivered["ration_4"] = true
				_delivery_t["ration_4"] = 0.0
				ration_delivered["ration_6"] = true
				_delivery_t["ration_6"] = 0.0
				_play_sfx("door_hydraulic", -4.5)
				if is_instance_valid(z4_winch_interact):
					z4_winch_interact.set("enabled", false)
				if is_instance_valid(z4_winch_ind_mat):
					z4_winch_ind_mat.emission = Color(0.22, 0.96, 0.58)
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
				_update_hud()
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"seal_shelter":
			if climax_state == ClimaxState.NONE and food_count >= FOOD_REQUIRED and is_instance_valid(player) and player.global_position.x < SHELTER_LATCH_MAX_X:
				_begin_climax_sealing()


func _exit_tree() -> void:
	if is_instance_valid(_sfx_player):
		_sfx_player.stop()
	if is_instance_valid(_alarm_player):
		_alarm_player.stop()
	_sfx_cache.clear()


func _spawn_blackout_fx_and_tar() -> void:
	if not is_instance_valid(root):
		return

	# 1. Emergency Red/Amber Strobe Beacons (hidden until blackout_active)
	_emergency_lights.clear()
	_emergency_lamp_mats.clear()
	var fx_parent: Node = root.get_node_or_null("Lighting")
	if not is_instance_valid(fx_parent):
		fx_parent = root
	var em_positions: Array[Vector3] = [
		Vector3(2.20, 3.62, -5.40),
		Vector3(2.40, 3.62, -1.60),
		Vector3(-1.35, 3.32, 0.00),
		Vector3(6.80, 3.62, 0.00),
	]
	for i in range(em_positions.size()):
		var pos := em_positions[i]
		var el := OmniLight3D.new()
		el.name = "EmergencyRedLight_%d" % i
		el.position = pos
		el.light_color = Color(1.0, 0.18, 0.06)
		el.light_energy = 0.0
		el.omni_range = 9.0
		el.omni_attenuation = 1.2
		el.shadow_enabled = false
		el.visible = false
		fx_parent.add_child(el)
		_emergency_lights.append(el)

		var housing := MeshInstance3D.new()
		housing.name = "EmergencyLampHousing_%d" % i
		housing.position = pos + Vector3(0.0, 0.14, 0.0)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.32, 0.12, 0.32)
		housing.mesh = bm
		var mat := _make_prop_mat(Color(0.32, 0.04, 0.02), 0.32, 0.25, Color(1.0, 0.16, 0.05), 0.05)
		housing.material_override = mat
		housing.set_meta("whitebox_preserve", true)
		fx_parent.add_child(housing)
		_emergency_lamp_mats.append(mat)

	# 1b. Corridor Emergency Floodlight Strips (restarted for 5.0s when DelaySwitch is thrown)
	_delay_strip_lights.clear()
	_delay_strip_mats.clear()
	var strip_positions: Array[Vector3] = [
		Vector3(5.20, 3.82, 1.40),
		Vector3(2.20, 3.82, 0.20),
		Vector3(-0.60, 3.82, 0.00),
	]
	for si in range(strip_positions.size()):
		var spos := strip_positions[si]
		var dl := OmniLight3D.new()
		dl.name = "DelayStripLight_%d" % si
		dl.position = spos
		dl.light_color = Color(0.92, 0.97, 1.0)
		dl.light_energy = 0.0
		dl.omni_range = 10.5
		dl.omni_attenuation = 1.05
		dl.shadow_enabled = false
		dl.visible = false
		fx_parent.add_child(dl)
		_delay_strip_lights.append(dl)

		var bar := MeshInstance3D.new()
		bar.name = "DelayStripBar_%d" % si
		bar.position = spos + Vector3(0.0, 0.16, 0.0)
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(1.60, 0.08, 0.18)
		bar.mesh = bmesh
		var smat := _make_prop_mat(Color(0.28, 0.34, 0.40), 0.25, 0.2, Color(0.92, 0.97, 1.0), 0.04)
		bar.material_override = smat
		bar.set_meta("whitebox_preserve", true)
		fx_parent.add_child(bar)
		_delay_strip_mats.append(smat)

	# 1c. Electrical Overload Arc Sparks (flash on AuxBreaker engage & overload blackout trip)
	_arc_lights.clear()
	_arc_spark_meshes.clear()
	var arc_positions: Array[Vector3] = [
		Vector3(7.10, 1.85, -4.10),
		Vector3(1.40, 3.30, -8.50),
		Vector3(9.20, 3.30, -4.60),
	]
	var arc_mat := _make_prop_mat(Color(0.75, 0.92, 1.0), 0.15, 0.0, Color(0.68, 0.90, 1.0), 4.5)
	for ai in range(arc_positions.size()):
		var apos := arc_positions[ai]
		var al := OmniLight3D.new()
		al.name = "OverloadArcLight_%d" % ai
		al.position = apos
		al.light_color = Color(0.72, 0.90, 1.0)
		al.light_energy = 0.0
		al.omni_range = 8.5
		al.shadow_enabled = false
		al.visible = false
		fx_parent.add_child(al)
		_arc_lights.append(al)

		var spark := MeshInstance3D.new()
		spark.name = "OverloadArcSpark_%d" % ai
		spark.position = apos
		var spm := BoxMesh.new()
		spm.size = Vector3(0.08, 0.42, 0.08)
		spark.mesh = spm
		spark.material_override = arc_mat
		spark.visible = false
		spark.set_meta("whitebox_preserve", true)
		fx_parent.add_child(spark)
		_arc_spark_meshes.append(spark)

	# 1d. Emerald Green Gate Unlock Wash Lights (brief visual feedback when AuxBreaker unlocks Deep Pantry gates)
	_gate_unlock_lights.clear()
	for gi_pos in [Vector3(6.12, 2.75, -7.30), Vector3(0.40, 2.75, -4.62)]:
		var gl := OmniLight3D.new()
		gl.name = "GateUnlockLight_%d" % _gate_unlock_lights.size()
		gl.position = gi_pos
		gl.light_color = Color(0.18, 1.0, 0.54)
		gl.light_energy = 0.0
		gl.omni_range = 6.5
		gl.shadow_enabled = false
		gl.visible = false
		fx_parent.add_child(gl)
		_gate_unlock_lights.append(gl)

	# 2. Visible Rising & Advancing Glossy Dark Tar Flood Surface (excludes West Shelter x < -2.0)
	_tar_root = Node3D.new()
	_tar_root.name = "BlackoutTarFlood"
	_tar_root.visible = false
	root.add_child(_tar_root)

	_tar_mat = StandardMaterial3D.new()
	_tar_mat.albedo_color = Color(0.012, 0.012, 0.018)
	_tar_mat.roughness = 0.07
	_tar_mat.metallic = 0.38
	_tar_mat.clearcoat_enabled = true
	_tar_mat.clearcoat = 1.0
	_tar_mat.clearcoat_roughness = 0.05
	_tar_mat.emission_enabled = true
	_tar_mat.emission = Color(0.045, 0.014, 0.018)
	_tar_mat.emission_energy_multiplier = 0.45

	_tar_plane = MeshInstance3D.new()
	_tar_plane.name = "TarFloodPlane"
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(15.96, 0.14, 15.0)
	_tar_plane.mesh = pmesh
	_tar_plane.position = Vector3(6.02, -0.14, -3.0)
	_tar_plane.material_override = _tar_mat
	_tar_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tar_plane.set_meta("whitebox_preserve", true)
	_tar_root.add_child(_tar_plane)

	_tar_wave = MeshInstance3D.new()
	_tar_wave.name = "TarSurgeWave"
	var wmesh := BoxMesh.new()
	wmesh.size = Vector3(1.25, 0.20, 14.8)
	_tar_wave.mesh = wmesh
	_tar_wave.position = Vector3(7.50, -0.14, -3.0)
	_tar_wave.material_override = _tar_mat
	_tar_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tar_wave.set_meta("whitebox_preserve", true)
	_tar_root.add_child(_tar_wave)

	_tar_seams.clear()
	var seam_coords: Array[Vector3] = [
		Vector3(1.80, -0.08, -7.80),
		Vector3(2.50, -0.08, -5.20),
		Vector3(2.40, -0.08, -2.40),
		Vector3(0.80, -0.08, -0.80),
		Vector3(-0.65, -0.08, 0.00),
	]
	for j in range(seam_coords.size()):
		var sm := MeshInstance3D.new()
		sm.name = "TarSeamMound_%d" % j
		var cm := CylinderMesh.new()
		cm.top_radius = 0.85
		cm.bottom_radius = 1.25
		cm.height = 0.16
		sm.mesh = cm
		sm.position = seam_coords[j]
		sm.material_override = _tar_mat
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sm.set_meta("whitebox_preserve", true)
		_tar_root.add_child(sm)
		_tar_seams.append(sm)

	# Aerial dripping / stretching glossy tar strands across Z1 & approaching the Shelter doorway
	_tar_strands.clear()
	_tar_strand_base_x.clear()
	var strand_coords: Array[Vector3] = [
		Vector3(-1.62, 2.05, -0.78),
		Vector3(-1.54, 2.05, 0.72),
		Vector3(-1.30, 2.05, -0.18),
		Vector3(-0.70, 2.05, 0.55),
		Vector3(0.45, 2.05, -1.10),
		Vector3(1.85, 2.05, 0.85),
		Vector3(3.40, 2.05, -0.65),
	]
	for k in range(strand_coords.size()):
		var st := MeshInstance3D.new()
		st.name = "TarAerialStrand_%d" % k
		var cy := CylinderMesh.new()
		cy.top_radius = 0.032
		cy.bottom_radius = 0.055
		cy.height = 4.10
		st.mesh = cy
		st.position = strand_coords[k]
		st.scale = Vector3(1.0, 0.05, 1.0)
		st.material_override = _tar_mat
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		st.set_meta("whitebox_preserve", true)
		_tar_root.add_child(st)
		_tar_strands.append(st)
		_tar_strand_base_x.append(strand_coords[k].x)


func _update_blackout_atmosphere_and_tar(delta: float) -> void:
	# 1. Compute rolling-cascade progression (Z4 -> Z3 -> Z2 -> Z1) instead of instant uniform red cut
	var z4_started := blackout_t >= T_Z4_FLICKER
	var z3_started := blackout_t >= T_Z3_FLICKER
	var z2_started := blackout_t >= (T_Z2_FLICKER + delay_bonus)
	var z1_started := blackout_t >= (T_Z1_FLICKER + delay_bonus)

	var cascade_score := 0.0
	cascade_score += 1.0 if z4_black else (0.45 if z4_started else 0.0)
	cascade_score += 1.0 if z3_black else (0.45 if z3_started else 0.0)
	cascade_score += 1.0 if z2_black else (0.45 if z2_started else 0.0)
	cascade_score += 1.0 if z1_black else (0.45 if z1_started else 0.0)
	var cascade_ratio := clampf(cascade_score / 4.0, 0.0, 1.0)

	var boost_active := delay_boost_t > 0.0
	var boost_strength := 0.0
	if boost_active:
		boost_strength = 1.0 if delay_boost_t > 1.2 else (0.45 + 0.55 * absf(sin(_pulse_t * 24.0)))

	if is_instance_valid(env_lit):
		var a := clampf(delta * 3.8, 0.0, 1.0)
		var target_amb_col := Color(0.46, 0.50, 0.56).lerp(Color(0.16, 0.05, 0.05), cascade_ratio)
		var target_amb_eng := lerpf(0.16, 0.045, cascade_ratio)
		var target_exp := lerpf(0.86, 0.72, cascade_ratio)
		if boost_active:
			target_amb_col = target_amb_col.lerp(Color(0.48, 0.56, 0.62), 0.55 * boost_strength)
			target_amb_eng = maxf(target_amb_eng, 0.14 * boost_strength)
			target_exp = maxf(target_exp, 0.85)
		env_lit.ambient_light_color = env_lit.ambient_light_color.lerp(target_amb_col, a)
		env_lit.ambient_light_energy = lerpf(env_lit.ambient_light_energy, target_amb_eng, a)
		env_lit.tonemap_exposure = lerpf(env_lit.tonemap_exposure, target_exp, a)
		env_lit.fog_enabled = true
		env_lit.fog_light_color = env_lit.fog_light_color.lerp(Color(0.14, 0.04, 0.035), a)
		env_lit.fog_light_energy = lerpf(env_lit.fog_light_energy, 0.14 + 0.18 * cascade_ratio, a)
		env_lit.fog_density = lerpf(env_lit.fog_density, 0.010 + 0.024 * cascade_ratio, a)

	if is_instance_valid(z3_door_fill_light) and z3_black:
		z3_door_fill_light.visible = false

	# 2. Overhead zone lights stay lit until the rolling blackout wave reaches their zone
	if _delay_flash_t > 0.0:
		_delay_flash_t = maxf(0.0, _delay_flash_t - delta)
	if _delay_hud_t > 0.0:
		_delay_hud_t = maxf(0.0, _delay_hud_t - delta)
	var delay_surge := clampf(_delay_flash_t / 1.60, 0.0, 1.0)
	var trip_sag := 0.22 if blackout_t < 0.32 else 1.0
	var grid_jitter := 0.90 + 0.10 * sin(_pulse_t * 27.0)
	if not z1_black and not z1_started and is_instance_valid(z1_light):
		z1_light.visible = true
		z1_light.light_energy = maxf(0.86 * trip_sag * grid_jitter, 1.18 * boost_strength)
	if not z2_black and not z2_started and is_instance_valid(z2_light):
		z2_light.visible = true
		z2_light.light_energy = maxf(0.76 * trip_sag * grid_jitter, 1.05 * boost_strength)
	if not z3_black and not z3_started and is_instance_valid(z3_light):
		z3_light.visible = true
		z3_light.light_energy = 0.72 * trip_sag * grid_jitter

	# 2b. Corridor Emergency Floodlight Strips (5.0s high-intensity light when DelaySwitch is thrown)
	for si in range(_delay_strip_lights.size()):
		var dl := _delay_strip_lights[si]
		if is_instance_valid(dl):
			dl.visible = boost_active
			dl.light_energy = (2.65 + 0.95 * delay_surge) * boost_strength if boost_active else 0.0
	for si in range(_delay_strip_mats.size()):
		var dm := _delay_strip_mats[si]
		if is_instance_valid(dm):
			dm.emission_energy_multiplier = (3.4 + 1.4 * delay_surge) * boost_strength if boost_active else 0.04

	# 3. Zone-gated crimson emergency lights (turn on per zone as blackout wave hits that zone)
	var pulse := 0.5 + 0.5 * sin(_pulse_t * 6.0)
	for i in range(_emergency_lights.size()):
		var el := _emergency_lights[i]
		var z_owner := _emergency_light_zones[i] if i < _emergency_light_zones.size() else 1
		var zone_tripped := (
			(z_owner == 4 and z4_started)
			or (z_owner == 3 and z3_started)
			or (z_owner == 2 and (z2_started or z3_black))
			or (z_owner == 1 and (z1_started or z2_started or z4_black))
		)
		var phase := 0.5 + 0.5 * sin(_pulse_t * 6.0 + float(i) * 0.85)
		if is_instance_valid(el):
			el.visible = zone_tripped
			if zone_tripped:
				el.light_color = Color(1.0, 0.18, 0.06).lerp(Color(1.0, 0.82, 0.34), delay_surge * 0.85)
				el.light_energy = (0.35 + 1.25 * phase) + delay_surge * 1.8
			else:
				el.light_energy = 0.0
		if i < _emergency_lamp_mats.size() and is_instance_valid(_emergency_lamp_mats[i]):
			_emergency_lamp_mats[i].emission_energy_multiplier = ((0.9 + 2.8 * phase) + delay_surge * 2.5) if zone_tripped else 0.05

	# 4. Keep West Shelter green beacon unmistakably bright as evacuation landmark
	if is_instance_valid(shelter_light):
		shelter_light.visible = true
		shelter_light.light_color = Color(0.28, 1.0, 0.66)
		shelter_light.light_energy = 2.15 + 0.35 * pulse
		shelter_light.omni_range = 10.5
	if is_instance_valid(shelter_beacon_mat):
		shelter_beacon_mat.emission = Color(0.18, 1.0, 0.62)
		shelter_beacon_mat.emission_energy_multiplier = 3.0 + 1.4 * pulse

	# 5. Legacy BlackoutTarFlood disabled so unified tar weather/shader visuals never clash
	if is_instance_valid(_tar_root):
		_tar_root.visible = false

	# 6. Periodic muffled emergency alarm pulse (ducked while narrator speaks)
	_alarm_cooldown -= delta
	if _alarm_cooldown <= 0.0:
		_alarm_cooldown = 2.1
		var vo_active := _vo_ducking or (is_instance_valid(narrator) and narrator.is_vo_playing())
		_play_alarm(-18.5 if vo_active else -11.5)


func _init_procedural_sfx() -> void:
	if not is_instance_valid(_sfx_player):
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.name = "Level3SfxPlayer"
		add_child(_sfx_player)
	if not is_instance_valid(_alarm_player):
		_alarm_player = AudioStreamPlayer.new()
		_alarm_player.name = "Level3AlarmPlayer"
		add_child(_alarm_player)
	if not is_instance_valid(_footstep_player):
		_footstep_player = AudioStreamPlayer.new()
		_footstep_player.name = "Level3FootstepPlayer"
		_footstep_player.volume_db = -9.0
		add_child(_footstep_player)
	_sfx_cache["footstep"] = _make_wav_stream("footstep", 0.12)
	_sfx_cache["pickup"] = _make_wav_stream("pickup", 0.24)
	_sfx_cache["crate"] = _make_wav_stream("crate", 0.50)
	_sfx_cache["switch"] = _make_wav_stream("switch", 0.20)
	_sfx_cache["aux_breaker"] = _make_wav_stream("aux_breaker", 1.35)
	_sfx_cache["delay_breaker"] = _make_wav_stream("delay_breaker", 0.72)
	_sfx_cache["breaker"] = _make_wav_stream("breaker", 1.10)
	_sfx_cache["alarm"] = _make_wav_stream("alarm", 0.52)
	_sfx_cache["door_hydraulic"] = _make_wav_stream("door_hydraulic", 2.95)
	_sfx_cache["door_seal"] = _make_wav_stream("door_seal", 0.78)
	_sfx_cache["door_thud"] = _make_wav_stream("door_thud", 0.54)
	_sfx_cache["bolt_lock"] = _make_wav_stream("bolt_lock", 0.42)


func _mount_tar_audio_director() -> void:
	var existing := get_node_or_null("TarAudioDirector")
	if is_instance_valid(existing) and existing.get_script() == TarAudioDirectorScript:
		_tar_audio = existing
	else:
		_tar_audio = TarAudioDirectorScript.new()
		_tar_audio.name = "TarAudioDirector"
		add_child(_tar_audio)
	if is_instance_valid(_tar_audio) and is_instance_valid(player):
		_tar_audio.call("set_player", player)


func _on_player_footstep(_side: int = 0, speed: float = 0.0) -> void:
	if not is_instance_valid(_footstep_player):
		return
	var stream: AudioStream = _sfx_cache.get("footstep", null) as AudioStream
	if stream == null:
		return
	var world_pos := Vector3.ZERO
	var eff_speed := speed
	if is_instance_valid(player):
		world_pos = player.global_position
		if eff_speed <= 0.01:
			eff_speed = Vector2(player.velocity.x, player.velocity.z).length()
	var speed_norm := clampf(eff_speed / 3.8, 0.0, 1.0)
	_footstep_player.stream = stream
	_footstep_player.pitch_scale = lerpf(0.88, 1.08, speed_norm) * randf_range(0.95, 1.05)
	_footstep_player.volume_db = (-10.0 if _tar_drag_active else -8.5) + lerpf(-3.5, 1.5, speed_norm)
	_footstep_player.play()
	if is_instance_valid(_tar_audio):
		_tar_audio.play_wet_footstep(eff_speed, world_pos)


func _play_sfx(kind: String, volume_db: float = -4.0) -> void:
	if not is_instance_valid(_sfx_player):
		return
	var stream: AudioStream = _sfx_cache.get(kind, null) as AudioStream
	if stream == null:
		return
	_sfx_player.stream = stream
	_sfx_player.volume_db = volume_db
	_sfx_player.play()


func _play_alarm(volume_db: float = -12.0) -> void:
	if not is_instance_valid(_alarm_player):
		return
	var stream: AudioStream = _sfx_cache.get("alarm", null) as AudioStream
	if stream == null:
		return
	_alarm_player.stream = stream
	_alarm_player.volume_db = volume_db
	_alarm_player.play()


func _make_wav_stream(kind: String, duration_s: float) -> AudioStreamWAV:
	var mix_rate := 22050
	var count := int(round(duration_s * float(mix_rate)))
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var prev_noise := 0.0
	var fm_phase := 0.0
	var fm_phase2 := 0.0
	for i in range(count):
		var t := float(i) / float(mix_rate)
		var u := t / maxf(duration_s, 0.001)
		var s := 0.0
		match kind:
			"footstep":
				var env := exp(-t * 36.0)
				var n := rng.randf_range(-1.0, 1.0)
				prev_noise = prev_noise * 0.65 + n * 0.35
				var step_f := maxf(45.0, 130.0 - 55.0 * t)
				fm_phase += TAU * step_f / float(mix_rate)
				s = (sin(fm_phase) * exp(-t * 40.0) * 0.60 + prev_noise * 0.45) * env * 0.85
			"pickup":
				var env := exp(-u * 6.5)
				var f := 540.0 if u < 0.35 else 810.0
				fm_phase += TAU * f / float(mix_rate)
				s = (sin(fm_phase) * 0.65 + sin(fm_phase * 2.0) * 0.25) * env
			"crate":
				var env := sin(PI * u) * (1.0 - 0.3 * u)
				var n := rng.randf_range(-1.0, 1.0)
				prev_noise = prev_noise * 0.82 + n * 0.18
				s = (prev_noise * 0.75 + sin(TAU * 88.0 * t) * 0.30) * env
			"switch":
				var click := exp(-u * 28.0) * sin(TAU * 1350.0 * t)
				var hum := exp(-u * 7.0) * sin(TAU * 220.0 * t) * 0.45
				s = click * 0.75 + hum
			"aux_breaker":
				var clunk := exp(-u * 14.0) * (sin(TAU * 84.0 * t) * 0.85 + rng.randf_range(-0.38, 0.38))
				var spin_f := lerpf(90.0, 260.0, clampf(u * 1.15, 0.0, 1.0))
				fm_phase += TAU * spin_f / float(mix_rate)
				var motor := sin(PI * clampf(u, 0.0, 1.0)) * (sin(fm_phase) * 0.44 + sin(fm_phase * 2.0) * 0.18)
				var spark := exp(-u * 22.0) * rng.randf_range(-0.6, 0.6) * sin(TAU * 2200.0 * t)
				# Crisp two-stage heavy gate bolt-unlock metallic clank + release resonance
				var lt1 := maxf(0.0, t - 0.22)
				var latch1 := (exp(-lt1 * 24.0) if t >= 0.22 else 0.0) * (sin(TAU * 620.0 * t) * 0.55 + sin(TAU * 1240.0 * t) * 0.35 + rng.randf_range(-0.22, 0.22))
				var lt2 := maxf(0.0, t - 0.44)
				var latch2 := (exp(-lt2 * 16.0) if t >= 0.44 else 0.0) * (sin(TAU * 480.0 * t) * 0.52 + sin(TAU * 960.0 * t) * 0.36 + sin(TAU * 1440.0 * t) * 0.20)
				s = clampf(clunk * 0.72 + motor + spark * 0.32 + latch1 * 0.68 + latch2 * 0.64, -1.0, 1.0)
			"delay_breaker":
				var clunk := exp(-u * 16.0) * (sin(TAU * 92.0 * t) * 0.80 + rng.randf_range(-0.35, 0.35))
				var snap := exp(-maxf(0.0, t - 0.04) * 32.0) * sin(TAU * 1480.0 * t) * (1.0 if t >= 0.04 else 0.0)
				var surge_f := lerpf(160.0, 480.0, clampf(u * 1.35, 0.0, 1.0))
				fm_phase += TAU * surge_f / float(mix_rate)
				var surge := exp(-u * 3.2) * sin(fm_phase) * 0.46
				s = clampf(clunk * 0.78 + snap * 0.55 + surge, -1.0, 1.0)
			"breaker":
				var arc := exp(-u * 9.5) * rng.randf_range(-0.85, 0.85) * (0.5 + 0.5 * sin(TAU * 1650.0 * t))
				var slam := exp(-u * 12.0) * (sin(TAU * 58.0 * t) + rng.randf_range(-0.42, 0.42))
				var whine_f := maxf(44.0, lerpf(340.0, 44.0, clampf(u * 1.15, 0.0, 1.0)))
				fm_phase += TAU * whine_f / float(mix_rate)
				var whine := exp(-u * 2.2) * sin(fm_phase) * 0.48
				s = clampf(arc * 0.55 + slam * 0.72 + whine, -1.0, 1.0)
			"bolt_lock":
				var b1 := exp(-u * 26.0) * (sin(TAU * 760.0 * t) * 0.55 + sin(TAU * 1420.0 * t) * 0.35)
				var t2 := maxf(0.0, t - 0.14)
				var b2 := (exp(-t2 * 20.0) if t >= 0.14 else 0.0) * (sin(TAU * 520.0 * t) * 0.65 + sin(TAU * 1040.0 * t) * 0.35)
				s = clampf(b1 + b2, -1.0, 1.0)
			"alarm":
				var env := sin(PI * clampf(u, 0.0, 1.0))
				var f := maxf(180.0, lerpf(460.0, 320.0, u))
				fm_phase += TAU * f / float(mix_rate)
				fm_phase2 += TAU * (f * 1.5) / float(mix_rate)
				s = (sin(fm_phase) * 0.65 + sin(fm_phase2) * 0.25) * env * 0.60
			"door_hydraulic":
				var env := clampf(u * 12.0, 0.0, 1.0) * (1.0 - 0.15 * u)
				var n := rng.randf_range(-1.0, 1.0)
				prev_noise = prev_noise * 0.88 + n * 0.12
				var grind_f := maxf(30.0, lerpf(64.0, 52.0, u))
				fm_phase += TAU * grind_f / float(mix_rate)
				var grind := sin(fm_phase) * 0.48 + sin(TAU * 128.0 * t) * 0.16
				s = (grind + prev_noise * 0.42) * env * 0.62
			"door_seal":
				var impact := exp(-u * 9.5) * (sin(TAU * 58.0 * t) * 0.85 + rng.randf_range(-0.35, 0.35))
				var bolt_t := maxf(0.0, t - 0.18)
				var bolt_env := exp(-bolt_t * 11.0) if t >= 0.18 else 0.0
				var bolt := bolt_env * (sin(TAU * 880.0 * t) * 0.45 + sin(TAU * 1320.0 * t) * 0.30)
				s = impact * 0.75 + bolt
			"door_thud":
				var env := exp(-u * 7.2)
				var sub_f := maxf(24.0, lerpf(64.0, 34.0, u))
				fm_phase += TAU * sub_f / float(mix_rate)
				var sub := sin(fm_phase) * 0.88
				var metal := exp(-u * 12.0) * (sin(TAU * 118.0 * t) * 0.34 + sin(TAU * 184.0 * t) * 0.18)
				var n := rng.randf_range(-1.0, 1.0)
				prev_noise = prev_noise * 0.88 + n * 0.12
				var impact := exp(-u * 22.0) * prev_noise * 0.55
				s = clampf((sub + metal + impact) * env * 0.92, -1.0, 1.0)
		var sample := int(clampf(s, -1.0, 1.0) * 30000.0)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav


func get_astg_definition() -> Dictionary:
	var Astg := preload("res://framework/level/LevelAstgNode.gd")
	return {
		"level_id": "1-3",
		"title": "断电配给室（1-3 集大成·机关运送物资）",
		"start_region": "z1_entry",
		"goal_region": "shelter_sealed",
		"goal_flags": {"shelter_sealed": true},
		"initial_flags": {
			"r1_delivered": false,
			"r1_collected": false,
			"z2_clutter_cleared": false,
			"r2_delivered": false,
			"r2_collected": false,
			"aux_breaker_on": false,
			"z3_wall_dissolved": false,
			"r3_delivered": false,
			"r3_collected": false,
			"r4_delivered": false,
			"r4_collected": false,
			"shelter_sealed": false,
		},
		"regions": [
			Astg.make_region("z1_entry", "一区入口配给厅", Vector3(1.40, 0.02, 1.50), 0.0, "hub", 4.0),
			Astg.make_region("z1_winch", "一区天车绞盘台", Vector3(4.85, 0.02, -2.60), 0.0, "sightline_sep", 3.5),
			Astg.make_region("z2_storage", "二区东侧仓储与水压阀", Vector3(7.15, 0.02, 2.95), 0.0, "persistent_medium", 3.5),
			Astg.make_region("z2_hopper", "二区接料斗与备用分闸", Vector3(11.80, 0.02, 0.60), 0.0, "persistent_medium", 3.2),
			Astg.make_region("z3_cold", "三区冷藏库与光照定型台", Vector3(9.20, 0.02, -7.20), 0.0, "morphing_arch", 3.0),
			Astg.make_region("z4_deep", "四区深库配重绞盘与北缘", Vector3(1.50, 0.02, -9.35), 0.0, "vertical_shaft", 2.8),
			Astg.make_region("shelter_refuge", "西侧液压气闸避难室", Vector3(-3.35, 0.02, -0.40), 0.0, "hub", 4.0),
			Astg.make_region("shelter_sealed", "气闸闭锁·熬过黑潮", Vector3(-6.80, 0.02, 0.00), 0.0, "hub", 4.0),
		],
		"edges": [
			Astg.make_edge("z1_entry", "z1_winch", 5.8, {}, {"bidirectional": true, "archetype": "corridor"}),
			Astg.make_edge("z1_entry", "z2_storage", 8.2, {}, {"bidirectional": true, "archetype": "corridor"}),
			Astg.make_edge("z2_storage", "z2_hopper", 6.5, {}, {"bidirectional": true, "archetype": "corridor"}),
			Astg.make_edge("z2_hopper", "z3_cold", 9.6, {"z2_clutter_cleared": true}, {"bidirectional": true, "archetype": "corridor"}),
			Astg.make_edge("z3_cold", "z4_deep", 9.8, {"aux_breaker_on": true}, {"bidirectional": true, "archetype": "corridor"}),
			Astg.make_edge("z4_deep", "z1_entry", 11.4, {"aux_breaker_on": true}, {"bidirectional": true, "is_shortcut": true, "archetype": "corridor"}),
			Astg.make_edge("z1_entry", "shelter_refuge", 6.2, {}, {"bidirectional": true, "archetype": "corridor"}),
			Astg.make_edge("shelter_refuge", "shelter_sealed", 1.5, {"shelter_sealed": true}, {"bidirectional": false, "archetype": "airlock"}),
		],
		"interactables": [
			Astg.make_interactable("activate_aux_breaker", "合上备用配电分闸（供电全区与深区）", "z2_hopper", {}, {"aux_breaker_on": true}, 45.0, {"causal_target_region": "z4_deep", "has_visual_conduit": true, "mechanism_type": "breaker"}),
			Astg.make_interactable("deliver_ration_1", "天车绞盘降下配给 #1", "z1_winch", {"aux_breaker_on": true}, {"r1_delivered": true}, 38.0, {"causal_target_region": "z1_entry", "has_visual_conduit": true, "mechanism_type": "winch"}),
			Astg.make_interactable("pickup_ration_1", "拾取配给 #1", "z1_entry", {"r1_delivered": true}, {"r1_collected": true}, 28.0, {"causal_target_region": "z1_entry", "has_visual_conduit": true, "mechanism_type": "ration"}),
			Astg.make_interactable("deliver_ration_2", "上层水压放料阀滑送配给 #2", "z2_storage", {"aux_breaker_on": true}, {"r2_delivered": true}, 46.0, {"causal_target_region": "z2_hopper", "has_visual_conduit": true, "mechanism_type": "water_valve"}),
			Astg.make_interactable("pickup_ration_2", "拾取接料斗配给 #2", "z2_hopper", {"r2_delivered": true}, {"r2_collected": true}, 32.0, {"causal_target_region": "z2_hopper", "has_visual_conduit": true, "mechanism_type": "ration"}),
			Astg.make_interactable("clear_z2_clutter", "推开二区挡路木箱", "z2_hopper", {}, {"z2_clutter_cleared": true}, 30.0, {"causal_target_region": "z3_cold", "has_visual_conduit": true, "mechanism_type": "crate"}),
			Astg.make_interactable("toggle_z3_light", "关闭冷藏隔间灯消融黑障墙", "z3_cold", {}, {"z3_wall_dissolved": true}, 44.0, {"causal_target_region": "z3_cold", "has_visual_conduit": true, "mechanism_type": "dark_shift"}),
			Astg.make_interactable("engage_z3_light_shaper", "冷藏库光照定型仪送出配给 #3", "z3_cold", {"aux_breaker_on": true, "z3_wall_dissolved": true}, {"r3_delivered": true}, 50.0, {"causal_target_region": "z3_cold", "has_visual_conduit": true, "mechanism_type": "light_solidification"}),
			Astg.make_interactable("pickup_ration_3", "拾取配给 #3", "z3_cold", {"r3_delivered": true}, {"r3_collected": true}, 28.0, {"causal_target_region": "z3_cold", "has_visual_conduit": true, "mechanism_type": "ration"}),
			Astg.make_interactable("deliver_ration_4", "深库配重绞盘降下配给托盘 #4", "z4_deep", {"aux_breaker_on": true}, {"r4_delivered": true}, 52.0, {"causal_target_region": "z4_deep", "has_visual_conduit": true, "mechanism_type": "winch"}),
			Astg.make_interactable("pickup_ration_4", "拾取配给 #4（触发停电黑潮撤离）", "z4_deep", {"r4_delivered": true}, {"r4_collected": true}, 36.0, {"causal_target_region": "shelter_refuge", "has_visual_conduit": true, "timing_window_s": 15.0, "mechanism_type": "ration"}),
			Astg.make_interactable("seal_shelter", "拉下液压气闸降门阀闭锁避难室", "shelter_refuge", {"r1_collected": true, "r2_collected": true, "r3_collected": true, "r4_collected": true}, {"shelter_sealed": true}, 54.0, {"causal_target_region": "shelter_sealed", "has_visual_conduit": true, "timing_window_s": 3.2, "mechanism_type": "airlock"}),
		],
	}

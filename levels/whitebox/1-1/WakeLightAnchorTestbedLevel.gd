extends AcademyLevelBase
class_name WakeLightAnchorTestbedLevel
## Whitebox Opening Testbed (`levels/whitebox/1-1/1-1.tscn`).
## Part 1 (Bedroom): Short automated doorway intro -> interactive pre-sleep exploration & bed sleep ->
## light-anchor wake-up reveal -> realistic vent escape.
## Part 2 (Suspended Blue-Green Cluttered Corridor): Anti-pop-in vent back-seal -> 3-Beat anti-phase
## light-anchor inversion puzzle (WorkLightAnchor blocked by MovableClutter; 2.3s darkness shift flips
## shadowed HeavyDebrisWall while warm-lit UncertainAbyssBridge holds) -> ExitDoor Chapter 2 cliffhanger.

const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")
const AUDIO_DIR := "res://levels/whitebox/1-1/audio/"
const NARRATOR_SCRIPT_PATH := "res://levels/whitebox/1-1/WakeNarratorController.gd"
const JUICE_SCRIPT_PATH := "res://levels/whitebox/1-1/WakeJuiceAudioController.gd"
const SLOT_INVENTORY_SCRIPT_PATH := "res://framework/inventory/SlotInventory.gd"
const INVENTORY_HUD_SCRIPT_PATH := "res://framework/inventory/InventoryHud.gd"
const WORLD_CONTAINER_SCRIPT_PATH := "res://framework/inventory/WorldContainer.gd"
const CHESS_MINIGAME_SCRIPT_PATH := "res://framework/minigames/ChessboardMiniGameController.gd"
const BLACK_KNIGHT_ITEM := {
	"id": "chess_knight",
	"name": "黑马棋子",
	"size_tag": "small",
	"grid_size": Vector2i(1, 1),
	"category": "key",
}
const ACADEMY_INTERACTABLE_SCRIPT := preload("res://framework/interaction/AcademyInteractable.gd")
const TAR_EXCLUSION_VOLUME_SCRIPT := preload("res://gameplay/tar_cycle/TarExclusionVolume.gd")
const INVENTORY_PERSISTENCE_SCRIPT := preload("res://framework/inventory/InventoryPersistence.gd")
const CAMPAIGN_CARRYOVER_INV_PATH := "user://whitebox_campaign_carryover_inv.json"

const WORK_LIGHT_OFF := 0
const WORK_LIGHT_WALL := 1
const WORK_LIGHT_BRIDGE := 2
const WORK_LIGHT_TARGET_WALL := Vector3(-8.16, 1.45, 0.0)
const WORK_LIGHT_TARGET_BRIDGE := Vector3(-9.80, 0.35, 0.0)
const EXIT_ALCOVE_TRIGGER_X := -17.5

enum Phase {
	INTRO_AUTO,
	PRE_SLEEP_EXPLORE,
	PRE_SLEEP_DARK_BEAT,
	SLEEP_TRANSITION,
	POST_WAKE,
	IN_CORRIDOR,
	EXIT_SEQUENCE,
	ESCAPED,
}

enum IntroStep {
	WALK_TO_DOOR,
	OPEN_DOOR,
	ENTER_ROOM,
	WALK_TO_BED,
}

@export var auto_transition_to_next_level: bool = true
@export var next_level_scene_path: String = "res://levels/whitebox/1-2/1-2.tscn"

var root: Node3D
var player: ShoulderPlayer3D

# Parallel controllers (instantiated and mounted in _ready)
var _narrator: Node
var _juice: Node
var _inventory: Node
var _inventory_hud: CanvasLayer
var _dresser_drawer_container: Node
var _chess_controller: Node

# Bedroom dynamic nodes
var door_group: Node3D
var door_hinge: Node3D
var door_sealed_wall: StaticBody3D
var window_group: Node3D
var window_sealed_wall: StaticBody3D
var dark_zone_props: Node3D
var dark_extra_props: Node3D
var vent_pre_sleep_grille: Node3D
var vent_dropped_grille: Node3D
var bed_interactable: Node
var chessboard_node: Node3D
var chessboard_interactable: Node

# Bedroom pickupable prop nodes
var pickup_chess_knight: Node3D
var pickup_newspaper: Node3D
var pickup_screwdriver: Node3D
var vent_unscrew_interactable: Node

# Light-Solidification (光照定型) & Exit Counterweight nodes
var shaper_cone: Node3D
var shaper_spot: SpotLight3D
var shaper_interactable: Node
var pit_relay_interactable: Node
var exit_counterweight_interactable: Node

# Corridor dynamic nodes
var corridor_vent_sealed_wall: StaticBody3D
var south_pit_return_gate: Node3D
var movable_clutter: Node3D
var movable_clutter_interactable: Node
var heavy_debris_wall: Node3D
var uncertain_bridge: Node3D
var corridor_switch_interactable: Node
var corridor_switch_toggle: MeshInstance3D
var corridor_switch_indicator: MeshInstance3D
var work_light_anchor: Node3D
var work_light_head: Node3D
var work_light_interactable: Node
var work_light_spot: SpotLight3D
var work_light_beam: Node3D
var work_light_beam_core: Node3D
var work_light_ground_pool: Node3D
var exit_door_hinge: Node3D
var exit_door_leaf: Node3D
var exit_door_interactable: Node
var exit_reveal_light: Light3D

# Lights & environment
var main_light: OmniLight3D
var main_bulb: MeshInstance3D
var switch_toggle: MeshInstance3D
var switch_indicator: MeshInstance3D
var switch_guide_light: OmniLight3D
var bedside_omni: OmniLight3D
var bedside_spot: SpotLight3D
var hallway_light: OmniLight3D
var night_well_light: OmniLight3D
var corridor_teal_light: OmniLight3D
var corridor_teal_bulb: MeshInstance3D
var corridor_switch_guide: OmniLight3D
var corridor_exit_light: OmniLight3D
var corridor_abyss_rim: OmniLight3D
var corridor_vent_spill: SpotLight3D
var world_env: WorldEnvironment
var env_vol_room_dark: LocalEnvVol
var env_vol_corr_dark: LocalEnvVol

# Cached baseline visuals for non-destructive flicker / blocking
var _main_light_base_energy := 1.20
var _teal_base_energy := 0.85
var _exit_reveal_base_energy := 1.45
var _work_spot_base_energy := 1.8
var _work_spot_base_range := 9.5
var _work_beam_base_scale := Vector3.ONE
var _work_beam_core_base_scale := Vector3.ONE
var _work_beam_base_pos := Vector3.ZERO
var _work_beam_core_base_pos := Vector3.ZERO
var _vent_spill_base_energy := 0.65
var _exit_leaf_base_xf := Transform3D.IDENTITY
var _exit_leaf_hinge_world := Vector3.ZERO
var _has_exit_leaf_base := false

# World & puzzle state
var _door_open := false
var _door_yaw := 0.0
var _door_target_yaw := 0.0
var _main_light_on := true
var _corridor_light_on := true
var _corridor_vent_sealed := false
var _clutter_cleared := false
var _clutter_push_delay := 0.0
var _clutter_slide_t := 0.0
var _clutter_slide_done := false
var _work_light_mode: int = WORK_LIGHT_WALL
var _work_light_target_basis: Basis = Basis.IDENTITY
var _work_light_has_target_basis := false
var _work_light_ray_clear := false
var _work_light_ray_dist := 0.0
var _work_light_ray_frac := 1.0
var _work_light_hit_pos := Vector3.ZERO
var _work_light_hit_normal := Vector3.UP
var _vent_spill_fade := 1.0
var _debris_present := true
var _bridge_present := true
var _corridor_solved := false
var _corridor_unanchored_flip_seen := false
var _corr_dark_t := 0.0
var _corr_dark_flipped_this_cycle := false
var _corr_dark_beat2_started := false
var _corr_dark_beat3_cut := false
var _chess_endgame_won := false
var _chess_knight_collected := false
var _chess_focus_active := false

# Sealed Vent + Screwdriver + Light-Solidification (光照定型) state
var _has_screwdriver := false
var _vent_unscrewed := false
var _vent_unscrew_t := -1.0
var _shaper_powered := false
var _bridge_solidified := false
var _exit_counterweight_released := false

# Exit door cliffhanger state
var _exit_opened := false
var _exit_reveal_t := 0.0
var _exit_door_yaw := 0.0
var _exit_door_target_yaw := 0.0
var _exit_seq_t := 0.0
var _exit_transition_started := false
var _chapter_banner_shown := false

# Phase & timing state
var _phase: int = Phase.INTRO_AUTO
var _intro_step: int = IntroStep.WALK_TO_DOOR
var _step_t := 0.0
var _phase_t := 0.0
var _elapsed_t := 0.0
var _step_action_fired := false

# Camera / immersion / flicker state
var _sleep_cam_from_xf := Transform3D.IDENTITY
var _wake_focus_t := -1.0
var _teal_surge_t := 0.0
var _abyss_respawn_t := -1.0
var _abyss_respawned := false

# Narrator behavioral trackers
var _sleep_intro_triggered := false
var _bedroom_dark_probe_t := 0.0
var _bedroom_dark_probe_fired := false
var _backseal_stare_t := 0.0
var _backseal_stare_fired := false
var _corridor_land_t := 0.0

# Audio & reveal timers
var _climb_sfx_cd := 0.0
var _bridge_reveal_played := false
var _wake_reveal_played := false
var _wake_sting_timer := -1.0
var _vent_exit_narrated := false
var _exit_vo_done_t := 0.0

# UI overlays
var _fade_rect: ColorRect
var _hint_panel: PanelContainer
var _hint_label: Label
var _status_toast_panel: PanelContainer
var _status_toast_label: Label
var _status_toast_t := 0.0
var _chapter_overlay: Control
var _chapter_title_label: Label
var _chapter_sub_label: Label

# Emissive material clones
var _switch_ind_mat: StandardMaterial3D
var _corr_sw_ind_mat: StandardMaterial3D
var _main_bulb_mat: StandardMaterial3D
var _corr_bulb_mat: StandardMaterial3D
var _pulse_t := 0.0


func _ready() -> void:
	R18n.set_locale("zh")
	_init_parallel_controllers()
	_init_inventory_system()
	super._ready()
	_apply_player_two_speed_mode()


func _init_parallel_controllers() -> void:
	if not is_instance_valid(_juice):
		_juice = _instantiate_optional_controller(JUICE_SCRIPT_PATH, "WakeJuiceAudioController")
		if is_instance_valid(_juice):
			_juice.name = "WakeJuiceAudioController"
			add_child(_juice)
	if not is_instance_valid(_narrator):
		_narrator = _instantiate_optional_controller(NARRATOR_SCRIPT_PATH, "WakeNarratorController")
		if is_instance_valid(_narrator):
			_narrator.name = "WakeNarratorController"
			add_child(_narrator)


func _init_inventory_system() -> void:
	if not is_instance_valid(_inventory):
		_inventory = _instantiate_optional_controller(SLOT_INVENTORY_SCRIPT_PATH, "SlotInventory")
		if is_instance_valid(_inventory):
			_inventory.name = "SlotInventory"
			add_child(_inventory)
	if not is_instance_valid(_inventory_hud):
		var hud_node := _instantiate_optional_controller(INVENTORY_HUD_SCRIPT_PATH, "InventoryHud")
		if is_instance_valid(hud_node) and hud_node is CanvasLayer:
			_inventory_hud = hud_node as CanvasLayer
			_inventory_hud.name = "InventoryHud"
			_inventory_hud.visible = false
			add_child(_inventory_hud)
	if is_instance_valid(_inventory_hud) and is_instance_valid(_inventory) and _inventory_hud.has_method("bind_inventory"):
		_inventory_hud.call("bind_inventory", _inventory)


func _apply_player_two_speed_mode() -> void:
	if is_instance_valid(player) and player.has_method("set_two_speed_mode"):
		player.call("set_two_speed_mode", true, 1.18, 3.20)


func _instantiate_optional_controller(script_path: String, fallback_name: String) -> Node:
	var existing := get_node_or_null(fallback_name)
	if is_instance_valid(existing):
		return existing
	if ResourceLoader.exists(script_path):
		var res := load(script_path)
		if res is Script and (res as Script).can_instantiate():
			var inst: Variant = (res as Script).new()
			if inst is Node:
				return inst as Node
	return null


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_wake_light_anchor",
		"title": "Opening Light Anchor Whitebox Testbed",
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
	if _is_chess_minigame_active():
		var chess_cam: Variant = _chess_controller.call("get_camera") if _chess_controller.has_method("get_camera") else _chess_controller.get("_board_camera")
		if chess_cam is Camera3D and is_instance_valid(chess_cam):
			return chess_cam as Camera3D
	return player.camera if is_instance_valid(player) else super.get_level_camera()


func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return player


func _on_level_ready() -> void:
	set_meta("disable_whitebox_studio_lights", true)
	set_meta("initial_tar_elapsed_sec", 0.0)
	_setup.call_deferred()


func _mount_bedroom_tar_exclusion() -> void:
	var target_parent: Node = content_root()
	if not is_instance_valid(target_parent):
		target_parent = self
	if target_parent.get_node_or_null("BedroomTarExclusion") != null:
		return
	var exclusion: Area3D = TAR_EXCLUSION_VOLUME_SCRIPT.new()
	exclusion.name = "BedroomTarExclusion"
	exclusion.position = Vector3(0.0, 1.9, 0.0)
	exclusion.set("box_size", Vector3(6.48, 4.0, 6.48))
	exclusion.set("is_primary_shelter", true)
	target_parent.add_child(exclusion)


func _find_node(node_name: String, preferred_path: String = "") -> Node:
	if not is_instance_valid(root):
		return null
	if not preferred_path.is_empty():
		var direct := root.get_node_or_null(preferred_path)
		if is_instance_valid(direct):
			return direct
	return root.find_child(node_name, true, false)


func _setup() -> void:
	root = content_root() as Node3D
	if not is_instance_valid(root):
		return
	_mount_bedroom_tar_exclusion()

	# Ensure no global studio DirectionalLights leak through walls into dark interiors
	for lname in ["WhiteboxKeyLight", "WhiteboxFillLight", "CompatibilityFillLight"]:
		var dl := get_node_or_null(lname) as Light3D
		if is_instance_valid(dl):
			dl.visible = false
			dl.queue_free()

	# Crisp shadows even in render-lite recording mode
	var vp := get_viewport()
	if vp != null:
		vp.positional_shadow_atlas_size = maxi(vp.positional_shadow_atlas_size, 2048)
		vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
		vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4

	player = _find_node("Player", "Player") as ShoulderPlayer3D
	_apply_player_two_speed_mode()
	door_group = _find_node("DoorOpenableGroup", "DynamicState/DoorOpenableGroup") as Node3D
	door_hinge = _find_node("DoorHinge", "DynamicState/DoorOpenableGroup/DoorHinge") as Node3D
	door_sealed_wall = _find_node("DoorSealedWall", "DynamicState/DoorSealedWall") as StaticBody3D
	window_group = _find_node("WindowOpenableGroup", "DynamicState/WindowOpenableGroup") as Node3D
	window_sealed_wall = _find_node("WindowSealedWall", "DynamicState/WindowSealedWall") as StaticBody3D
	dark_zone_props = _find_node("DarkZoneProps", "DynamicState/DarkZoneProps") as Node3D
	dark_extra_props = _find_node("DarkExtraProps", "DynamicState/DarkExtraProps") as Node3D
	vent_pre_sleep_grille = _find_node("VentPreSleepGrille", "DynamicState/VentPreSleepGrille") as Node3D
	vent_dropped_grille = _find_node("VentDroppedGrille", "DynamicState/VentDroppedGrille") as Node3D
	chessboard_node = _find_node("Chessboard", "Props/ChessboardEndgame/Chessboard") as Node3D
	chessboard_interactable = chessboard_node.get_node_or_null("Interactable") if is_instance_valid(chessboard_node) else null
	pickup_chess_knight = _find_node("PickupChessKnight") as Node3D
	pickup_newspaper = _find_node("PickupNewspaper") as Node3D
	pickup_screwdriver = _find_node("PickupScrewdriver") as Node3D
	var vent_plate := _find_node("VentCover_Plate")
	vent_unscrew_interactable = vent_plate.get_node_or_null("Interactable") if is_instance_valid(vent_plate) else null
	shaper_cone = _find_node("LightShaper_Cone") as Node3D
	shaper_spot = _find_node("LightShaper_Spot") as SpotLight3D
	var sh_ped := _find_node("Shaper_Pedestal")
	shaper_interactable = sh_ped.get_node_or_null("Interactable") if is_instance_valid(sh_ped) else null
	var pit_rel := _find_node("Relay_SouthPit_Base")
	pit_relay_interactable = pit_rel.get_node_or_null("Interactable") if is_instance_valid(pit_rel) else null
	var cw_latch := _find_node("ExitCounterweightLatch")
	exit_counterweight_interactable = cw_latch.get_node_or_null("Interactable") if is_instance_valid(cw_latch) else null
	_init_bedroom_world_containers()

	var bed_frame := _find_node("Bed_Frame", "Props/Bed/Bed_Frame")
	bed_interactable = bed_frame.get_node_or_null("Interactable") if is_instance_valid(bed_frame) else null

	corridor_vent_sealed_wall = _find_node("CorridorVentSealedWall", "DynamicState/CorridorVentSealedWall") as StaticBody3D
	south_pit_return_gate = _find_node("SouthPitReturnGate", "DynamicState/SouthPitReturnGate") as Node3D
	movable_clutter = _find_node("MovableClutter", "DynamicState/MovableClutter") as Node3D
	var mov_crate_bot := _find_node("MovCrate_Bottom", "DynamicState/MovableClutter/MovCrate_Bottom")
	movable_clutter_interactable = mov_crate_bot.get_node_or_null("Interactable") if is_instance_valid(mov_crate_bot) else null
	heavy_debris_wall = _find_node("HeavyDebrisWall", "DynamicState/HeavyDebrisWall") as Node3D
	uncertain_bridge = _find_node("UncertainAbyssBridge", "DynamicState/UncertainAbyssBridge") as Node3D

	var corr_sw_plate := _find_node("CorrSwitchPlate", "SuspendedCorridor/CorridorSwitch/CorrSwitchPlate")
	corridor_switch_interactable = corr_sw_plate.get_node_or_null("Interactable") if is_instance_valid(corr_sw_plate) else null
	corridor_switch_toggle = _find_node("CorrSwitchToggle", "SuspendedCorridor/CorridorSwitch/CorrSwitchToggle") as MeshInstance3D
	corridor_switch_indicator = _find_node("CorrSwitchIndicator", "SuspendedCorridor/CorridorSwitch/CorrSwitchIndicator") as MeshInstance3D

	# P2 WorkLightAnchor & P0 ExitDoor nodes (all looked up safely via find_child)
	work_light_anchor = _find_node("WorkLightAnchor") as Node3D
	work_light_head = _find_node("WorkLightHead") as Node3D
	work_light_spot = _find_node("WorkLightSpot") as SpotLight3D
	work_light_beam = _find_node("WorkLightBeam") as Node3D
	work_light_beam_core = _find_node("WorkLightBeamCore") as Node3D
	work_light_ground_pool = _find_node("WorkLightGroundPool") as Node3D
	if is_instance_valid(work_light_anchor):
		work_light_interactable = work_light_anchor.find_child("Interactable", true, false)
		if not is_instance_valid(work_light_interactable):
			var wl_inter := ACADEMY_INTERACTABLE_SCRIPT.new()
			wl_inter.name = "Interactable"
			wl_inter.position = Vector3(-6.28, 1.28, -1.60)
			wl_inter.set("interactable_id", "aim_work_light")
			wl_inter.set("title_zh", "施工工作灯")
			wl_inter.set("title_en", "Work Light")
			wl_inter.set("verb_zh", "调整灯光朝向")
			wl_inter.set("verb_en", "Aim Work Light")
			wl_inter.set("action_id", "aim_work_light")
			wl_inter.set("anchor_offset", Vector3(0.0, 0.15, 0.12))
			wl_inter.set("dist_selected", 1.5)
			wl_inter.set("dist_activatable", 2.2)
			wl_inter.set("dist_potential", 3.5)
			wl_inter.set("enabled", false)
			work_light_anchor.add_child(wl_inter)
			work_light_interactable = wl_inter
	exit_door_hinge = _find_node("ExitDoor_Hinge") as Node3D
	exit_door_leaf = _find_node("ExitDoor_Leaf", "SuspendedCorridor/ExitDoor_Leaf") as Node3D
	if is_instance_valid(exit_door_leaf):
		exit_door_interactable = exit_door_leaf.find_child("Interactable", true, false)
		_exit_leaf_base_xf = exit_door_leaf.global_transform
		# Pivot at west-north corner (-15.02, 1.11, -0.55) so -90 deg swing enters alcove cleanly with zero wall clipping
		_exit_leaf_hinge_world = _exit_leaf_base_xf.origin + Vector3(-0.04, 0.0, -0.55)
		_has_exit_leaf_base = true
	exit_reveal_light = _find_node("ExitRevealLight") as Light3D

	main_light = _find_node("MainCeilingLight", "Lighting/MainCeilingLight") as OmniLight3D
	main_bulb = _find_node("CeilingLamp_Bulb", "Lighting/CeilingLampFixture/CeilingLamp_Bulb") as MeshInstance3D
	switch_toggle = _find_node("SwitchToggle", "Props/MainSwitch/SwitchToggle") as MeshInstance3D
	switch_indicator = _find_node("SwitchIndicator", "Props/MainSwitch/SwitchIndicator") as MeshInstance3D
	switch_guide_light = _find_node("SwitchGuideLight", "Lighting/SwitchGuideLight") as OmniLight3D
	bedside_omni = _find_node("BedsideOmniLight", "Lighting/BedsideOmniLight") as OmniLight3D
	bedside_spot = _find_node("BedsideCliffSpot", "Lighting/BedsideCliffSpot") as SpotLight3D
	hallway_light = _find_node("HallwayCliffLight", "Lighting/HallwayCliffLight") as OmniLight3D
	night_well_light = _find_node("NightWellMoonLight", "Lighting/NightWellMoonLight") as OmniLight3D
	corridor_teal_light = _find_node("CorridorTealLight", "Lighting/CorridorTealLight") as OmniLight3D
	corridor_teal_bulb = _find_node("CorrLamp_Bulb", "Lighting/CorridorTealFixture/CorrLamp_Bulb") as MeshInstance3D
	corridor_switch_guide = _find_node("CorridorSwitchGuideLight", "Lighting/CorridorSwitchGuideLight") as OmniLight3D
	corridor_exit_light = _find_node("CorridorExitLight", "Lighting/CorridorExitLight") as OmniLight3D
	corridor_abyss_rim = _find_node("CorridorAbyssRimLight", "Lighting/CorridorAbyssRimLight") as OmniLight3D
	corridor_vent_spill = _find_node("CorridorVentSpillSpot", "Lighting/CorridorVentSpillSpot") as SpotLight3D
	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	env_vol_room_dark = _find_node("EnvVol_RoomDark", "EnvironmentVolumes/EnvVol_RoomDark") as LocalEnvVol
	env_vol_corr_dark = _find_node("EnvVol_CorridorDark", "EnvironmentVolumes/EnvVol_CorridorDark") as LocalEnvVol

	if is_instance_valid(main_light):
		_main_light_base_energy = main_light.light_energy
	if is_instance_valid(corridor_teal_light):
		_teal_base_energy = corridor_teal_light.light_energy
	if is_instance_valid(exit_reveal_light):
		_exit_reveal_base_energy = maxf(exit_reveal_light.light_energy, 0.85)
		exit_reveal_light.visible = false
	if is_instance_valid(work_light_spot):
		_work_spot_base_energy = work_light_spot.light_energy
		_work_spot_base_range = work_light_spot.spot_range
	if is_instance_valid(work_light_beam):
		_work_beam_base_scale = work_light_beam.scale
		_work_beam_base_pos = work_light_beam.position
	if is_instance_valid(work_light_beam_core):
		_work_beam_core_base_scale = work_light_beam_core.scale
		_work_beam_core_base_pos = work_light_beam_core.position
	if is_instance_valid(corridor_vent_spill):
		_vent_spill_base_energy = corridor_vent_spill.light_energy

	if is_instance_valid(main_bulb) and main_bulb.material_override is StandardMaterial3D:
		_main_bulb_mat = (main_bulb.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		main_bulb.material_override = _main_bulb_mat
	if is_instance_valid(switch_indicator) and switch_indicator.material_override is StandardMaterial3D:
		_switch_ind_mat = (switch_indicator.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		switch_indicator.material_override = _switch_ind_mat
	if is_instance_valid(corridor_switch_indicator) and corridor_switch_indicator.material_override is StandardMaterial3D:
		_corr_sw_ind_mat = (corridor_switch_indicator.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		corridor_switch_indicator.material_override = _corr_sw_ind_mat
	if is_instance_valid(corridor_teal_bulb) and corridor_teal_bulb.material_override is StandardMaterial3D:
		_corr_bulb_mat = (corridor_teal_bulb.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		corridor_teal_bulb.material_override = _corr_bulb_mat

	_connect_player_signals()
	_build_overlay()
	_setup_parallel_controllers()
	_ensure_chess_controller()
	WhiteboxRender.apply_to_scene(root)

	if is_instance_valid(runtime) and is_instance_valid(runtime.interactions):
		runtime.interactions.add_scan_root(root)

	_start_auto_intro()


func _setup_parallel_controllers() -> void:
	if is_instance_valid(_juice) and _juice.has_method("setup"):
		_juice.call("setup", self, player, AUDIO_DIR)
	if is_instance_valid(_narrator) and _narrator.has_method("setup"):
		var presenter: Node = dialogue_presenter if is_instance_valid(dialogue_presenter) else (runtime.dialogue if is_instance_valid(runtime) else null)
		_narrator.call("setup", self, presenter, _juice)
		if _narrator.has_method("set_speaker_label"):
			var cur_sp: Variant = _narrator.get("speaker_label")
			var cur_sp_str := String(cur_sp) if cur_sp != null else ""
			if cur_sp_str.is_empty() or cur_sp_str == "广播":
				_narrator.call("set_speaker_label", "旁白")


func _connect_player_signals() -> void:
	if not is_instance_valid(player):
		return
	if player.has_signal("footstep") and not player.is_connected("footstep", _on_player_footstep):
		player.connect("footstep", _on_player_footstep)
	if player.has_signal("ledge_climb_started") and not player.is_connected("ledge_climb_started", _on_player_ledge_climb):
		player.connect("ledge_climb_started", _on_player_ledge_climb)


func _build_overlay() -> void:
	_fade_rect = ColorRect.new()
	_fade_rect.name = "SleepFadeRect"
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(_fade_rect)

	_hint_panel = PanelContainer.new()
	_hint_panel.name = "MinimalControlHintPanel"
	_hint_panel.position = Vector2(16, 16)
	_hint_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.72)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	_hint_panel.add_theme_stylebox_override("panel", sb)

	_hint_label = Label.new()
	_hint_label.name = "MinimalControlHint"
	_hint_label.text = "WASD 慢走 · Shift 跑 · C 蹲伏 · Space 攀爬 · E 交互 · I 随身 · R 重置"
	UiStyle.style_label(_hint_label, UiStyle.make_font(), 13, Color(0.92, 0.94, 0.98, 0.94), 1)
	_hint_panel.add_child(_hint_label)
	ui_layer.add_child(_hint_panel)

	# Non-intrusive top-left status toast (NEVER clears or overwrites bottom VO narrator subtitles)
	_status_toast_panel = PanelContainer.new()
	_status_toast_panel.name = "StatusToastPanel"
	_status_toast_panel.position = Vector2(16, 54)
	_status_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_toast_panel.visible = false
	var toast_sb := StyleBoxFlat.new()
	toast_sb.bg_color = Color(0.06, 0.08, 0.11, 0.80)
	toast_sb.border_color = Color(0.96, 0.78, 0.42, 0.65)
	toast_sb.set_border_width_all(1)
	toast_sb.set_corner_radius_all(5)
	toast_sb.content_margin_left = 10
	toast_sb.content_margin_right = 10
	toast_sb.content_margin_top = 5
	toast_sb.content_margin_bottom = 5
	_status_toast_panel.add_theme_stylebox_override("panel", toast_sb)

	_status_toast_label = Label.new()
	_status_toast_label.name = "StatusToastLabel"
	_status_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.style_label(_status_toast_label, UiStyle.make_font(), 14, Color(0.98, 0.90, 0.72, 0.96), 1)
	_status_toast_panel.add_child(_status_toast_label)
	ui_layer.add_child(_status_toast_panel)

	# Chapter 2 cliffhanger banner (hidden until ExitDoor sequence finishes fade-to-black)
	_chapter_overlay = Control.new()
	_chapter_overlay.name = "Chapter2BannerOverlay"
	_chapter_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chapter_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chapter_overlay.visible = false
	_chapter_overlay.modulate.a = 0.0

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	vbox.add_theme_constant_override("separation", 18)

	_chapter_title_label = Label.new()
	_chapter_title_label.text = "第二章 · 中心拼图室（HB）"
	_chapter_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_label(_chapter_title_label, UiStyle.make_font(), 32, Color(0.84, 0.93, 1.0, 0.98), 2)
	vbox.add_child(_chapter_title_label)

	_chapter_sub_label = Label.new()
	_chapter_sub_label.text = "按 Enter / Space 继续探索  ·  按 R 从醒来重玩  ·  按 Shift+R 完整重来"
	_chapter_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_label(_chapter_sub_label, UiStyle.make_font(), 15, Color(0.68, 0.78, 0.88, 0.86), 1)
	vbox.add_child(_chapter_sub_label)

	_chapter_overlay.add_child(vbox)
	ui_layer.add_child(_chapter_overlay)


func _set_player_control_and_prompts(enabled: bool) -> void:
	if is_instance_valid(player):
		player.controls = enabled
		player.set_physics_process(true)
		player.set_process(true)
		if enabled:
			player.clear_ai_input()
		else:
			player.set_ai_input(Vector3.ZERO)
	if is_instance_valid(_hint_panel):
		_hint_panel.visible = enabled
	if is_instance_valid(_inventory_hud):
		_inventory_hud.visible = enabled
	if is_instance_valid(runtime):
		if is_instance_valid(runtime.dual_ui):
			runtime.dual_ui.active_enabled = enabled
			runtime.dual_ui.visible = enabled
		if enabled:
			runtime.refresh_interactions()


func _reset_common_state() -> void:
	if is_instance_valid(_juice) and _juice.has_method("reset"):
		_juice.call("reset")
	if is_instance_valid(_narrator) and _narrator.has_method("reset"):
		_narrator.call("reset")

	_bridge_reveal_played = false
	_wake_reveal_played = false
	_wake_sting_timer = -1.0
	_vent_exit_narrated = false
	_exit_vo_done_t = 0.0
	_status_toast_t = 0.0
	if is_instance_valid(_status_toast_panel):
		_status_toast_panel.visible = false
	_corridor_land_t = 0.0
	_climb_sfx_cd = 0.0
	_fade_rect.color.a = 0.0
	if is_instance_valid(_chapter_overlay):
		_chapter_overlay.visible = false
		_chapter_overlay.modulate.a = 0.0
	_chapter_banner_shown = false

	_step_t = 0.0
	_phase_t = 0.0
	_step_action_fired = false
	_door_open = false
	_door_yaw = 0.0
	_door_target_yaw = 0.0
	_corridor_vent_sealed = false
	_clutter_cleared = false
	_clutter_push_delay = 0.0
	_clutter_slide_t = 0.0
	_clutter_slide_done = false
	_work_light_mode = WORK_LIGHT_WALL
	_work_light_ray_clear = false
	_work_light_ray_dist = 0.0
	_work_light_ray_frac = 1.0
	_debris_present = true
	_bridge_present = true
	_corridor_solved = false
	_corridor_unanchored_flip_seen = false
	_corr_dark_t = 0.0
	_corr_dark_flipped_this_cycle = false
	_corr_dark_beat2_started = false
	_corr_dark_beat3_cut = false
	if _is_chess_minigame_active():
		for close_method in ["exit_game", "close", "cancel", "exit"]:
			if _chess_controller.has_method(close_method):
				_chess_controller.call(close_method)
				break
	if is_instance_valid(_chess_controller):
		if _chess_controller.has_method("reset_game"):
			_chess_controller.call("reset_game")
		elif _chess_controller.has_method("reset"):
			_chess_controller.call("reset")
	_chess_focus_active = false
	_chess_endgame_won = false
	_chess_knight_collected = false
	_has_screwdriver = false
	_vent_unscrewed = false
	_vent_unscrew_t = -1.0
	_shaper_powered = false
	_bridge_solidified = false
	_exit_counterweight_released = false
	if is_instance_valid(shaper_cone):
		shaper_cone.visible = false
	if is_instance_valid(shaper_spot):
		shaper_spot.visible = false
	if is_instance_valid(pit_relay_interactable):
		pit_relay_interactable.set("enabled", true)
	if is_instance_valid(shaper_interactable):
		shaper_interactable.set("enabled", true)
	if is_instance_valid(exit_counterweight_interactable):
		exit_counterweight_interactable.set("enabled", true)
	if is_instance_valid(pickup_screwdriver):
		_set_subtree_enabled(pickup_screwdriver, true)
		var sd_inter := pickup_screwdriver.get_node_or_null("Interactable")
		if is_instance_valid(sd_inter):
			sd_inter.set("enabled", true)
	if is_instance_valid(south_pit_return_gate):
		_set_subtree_enabled(south_pit_return_gate, true)
	if is_instance_valid(_inventory_hud) and _inventory_hud.has_method("set_menu_open"):
		_inventory_hud.call("set_menu_open", false)
	if is_instance_valid(world_rules) and world_rules.has_method("system"):
		var t04: Variant = world_rules.call("system", "T-04")
		if t04 != null and is_instance_valid(t04):
			if t04.has_method("set_elapsed_seconds"):
				t04.call("set_elapsed_seconds", 0.0)
			else:
				t04.set("elapsed_sec", 0.0)

	_exit_opened = false
	_exit_reveal_t = 0.0
	_exit_door_yaw = 0.0
	_exit_door_target_yaw = 0.0
	_exit_seq_t = 0.0
	_exit_transition_started = false
	_wake_focus_t = -1.0
	_teal_surge_t = 0.0
	_abyss_respawn_t = -1.0
	_abyss_respawned = false

	_sleep_intro_triggered = false
	_bedroom_dark_probe_t = 0.0
	_bedroom_dark_probe_fired = false
	_reset_inventory_and_pickups()
	_backseal_stare_t = 0.0
	_backseal_stare_fired = false

	if is_instance_valid(player):
		player.ots_fov_override = -1.0
		_set_player_breath(1.0)
	if is_instance_valid(door_hinge):
		door_hinge.rotation.y = 0.0
	if is_instance_valid(exit_door_hinge):
		exit_door_hinge.rotation.y = 0.0
	elif _has_exit_leaf_base and is_instance_valid(exit_door_leaf):
		exit_door_leaf.global_transform = _exit_leaf_base_xf
		_set_collision_enabled(exit_door_leaf, true)
	if is_instance_valid(exit_reveal_light):
		exit_reveal_light.visible = false
		exit_reveal_light.light_energy = 0.0
	if is_instance_valid(movable_clutter):
		movable_clutter.position = Vector3.ZERO
	if is_instance_valid(movable_clutter_interactable):
		movable_clutter_interactable.set("enabled", false)
	if is_instance_valid(corridor_switch_interactable):
		corridor_switch_interactable.set("enabled", false)
	if is_instance_valid(work_light_interactable):
		work_light_interactable.set("enabled", false)
	if is_instance_valid(exit_door_interactable):
		exit_door_interactable.set("enabled", false)

	_set_subtree_enabled(corridor_vent_sealed_wall, false)
	# P2 initial state: HeavyDebrisWall AND UncertainAbyssBridge are BOTH present!
	_set_subtree_enabled(heavy_debris_wall, true)
	_set_subtree_enabled(uncertain_bridge, true)
	_sync_work_light_aim(true)
	_update_work_light_visuals()


func _start_auto_intro() -> void:
	_reset_common_state()
	_phase = Phase.INTRO_AUTO
	_intro_step = IntroStep.WALK_TO_DOOR

	if is_instance_valid(hallway_light):
		hallway_light.visible = true
	if is_instance_valid(bed_interactable):
		bed_interactable.set("enabled", false)

	_apply_world_state(false)
	_set_main_light(true, false)
	_set_corridor_light(true, false)

	if is_instance_valid(player):
		player.rotation = Vector3.ZERO
		player.spawn_at(Vector3(5.80, 0.02, 0.0), deg_to_rad(90.0))
	_set_player_control_and_prompts(false)
	if is_instance_valid(world_env) and is_instance_valid(player):
		LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, 0.0)


func _reset_to_post_wake() -> void:
	_reset_common_state()
	_phase = Phase.POST_WAKE
	if is_instance_valid(hallway_light):
		hallway_light.visible = false
	if is_instance_valid(bed_interactable):
		bed_interactable.set("enabled", false)

	_apply_world_state(true)
	_set_main_light(false, false)
	_set_corridor_light(true, false)

	if is_instance_valid(player):
		player.rotation = Vector3.ZERO
		player.spawn_at(Vector3(-0.35, 0.02, 1.45), deg_to_rad(28.0))
	_set_player_control_and_prompts(true)
	_begin_wake_immersion()
	_narrate(&"wake_reveal", 0.0)
	if is_instance_valid(world_env) and is_instance_valid(player):
		LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, 0.0)


func _begin_wake_immersion() -> void:
	_wake_focus_t = 0.0
	_set_player_breath(2.2)


func _set_player_breath(intensity: float) -> void:
	if is_instance_valid(player) and player.has_method("set_breath_intensity"):
		player.call("set_breath_intensity", intensity)


func _narrate(beat_id: StringName, delay_s: float = 0.0) -> void:
	if is_instance_valid(_narrator) and _narrator.has_method("trigger_beat"):
		_narrator.call("trigger_beat", beat_id, delay_s)


func _narrator_call(method_name: String, args: Array = []) -> void:
	if is_instance_valid(_narrator) and _narrator.has_method(method_name):
		_narrator.callv(method_name, args)


func _play_2d_sfx(sfx_name: String, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	if is_instance_valid(_juice) and _juice.has_method("play_2d_sfx"):
		_juice.call("play_2d_sfx", sfx_name, volume_db, pitch)


func _play_3d_sfx(sfx_name: String, world_pos: Vector3, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	if is_instance_valid(_juice) and _juice.has_method("play_3d_sfx"):
		_juice.call("play_3d_sfx", sfx_name, world_pos, volume_db, pitch)


func _trigger_juice_beat(beat: StringName) -> void:
	if is_instance_valid(_juice) and _juice.has_method("trigger_beat_feedback"):
		_juice.call("trigger_beat_feedback", beat)


func _add_trauma(amount: float) -> void:
	if is_instance_valid(player) and player.has_method("add_camera_trauma"):
		player.call("add_camera_trauma", amount)


func _start_dark_rumble(volume_db: float = -6.0, fade_s: float = 0.15) -> void:
	if is_instance_valid(_juice) and _juice.has_method("start_dark_rumble"):
		_juice.call("start_dark_rumble", volume_db, fade_s)


func _stop_dark_rumble(fade_s: float = 0.20) -> void:
	if is_instance_valid(_juice) and _juice.has_method("stop_dark_rumble"):
		_juice.call("stop_dark_rumble", fade_s)


func _on_player_footstep(_side: int = 0, _speed: float = 1.0) -> void:
	if not is_instance_valid(player):
		return
	if _phase in [Phase.PRE_SLEEP_DARK_BEAT, Phase.SLEEP_TRANSITION, Phase.EXIT_SEQUENCE, Phase.ESCAPED]:
		return
	var cur_pos := player.global_position
	var in_vent_duct := (cur_pos.x <= -2.95 and cur_pos.x >= -5.50 and cur_pos.y > 1.45)
	var on_bridge := (_bridge_present and cur_pos.x <= -8.15 and cur_pos.x >= -11.45 and cur_pos.y > -0.5)
	var surf: StringName = &"tile"
	if on_bridge:
		surf = &"bridge"
	elif in_vent_duct:
		surf = &"metal"
	if is_instance_valid(_juice) and _juice.has_method("play_footstep"):
		_juice.call("play_footstep", surf)


func _on_player_ledge_climb(_arg0: Variant = null, _arg1: Variant = null) -> void:
	if _climb_sfx_cd > 0.0:
		return
	if _phase in [Phase.POST_WAKE, Phase.IN_CORRIDOR]:
		_play_2d_sfx("sfx_climb", -3.5, randf_range(0.95, 1.06))
		_add_trauma(0.08)
		_climb_sfx_cd = 0.48


func _unhandled_input(event: InputEvent) -> void:
	if _phase in [Phase.INTRO_AUTO, Phase.PRE_SLEEP_DARK_BEAT, Phase.SLEEP_TRANSITION] or _is_chess_minigame_active():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			if event.shift_pressed:
				_start_auto_intro()
			else:
				_reset_to_post_wake()
		elif _phase == Phase.ESCAPED and _chapter_banner_shown and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_reset_to_post_wake()


func _steer_ai_toward(target: Vector3, formal_walk := false) -> bool:
	if not is_instance_valid(player):
		return true
	var cur := player.global_position
	var diff := Vector3(target.x - cur.x, 0.0, target.z - cur.z)
	var dist := diff.length()
	if dist <= 0.14:
		player.set_ai_input(Vector3.ZERO)
		return true
	var dir := diff / dist
	var desired_yaw := atan2(-dir.x, -dir.z)
	player.set_ai_input(dir, desired_yaw, false, formal_walk)
	return false


func _physics_process(delta: float) -> void:
	if _phase != Phase.INTRO_AUTO:
		if is_instance_valid(_inventory) and is_instance_valid(player):
			if is_instance_valid(_dresser_drawer_container) and _dresser_drawer_container.has_method("check_proximity"):
				_dresser_drawer_container.call("check_proximity", player.global_position, _inventory)
		if _phase == Phase.IN_CORRIDOR:
			_refresh_work_light_raycast()
		return
	_step_t += delta
	match _intro_step:
		IntroStep.WALK_TO_DOOR:
			if not _sleep_intro_triggered and _step_t >= 0.35:
				_sleep_intro_triggered = true
				_narrate(&"sleep_intro", 0.0)
			if _steer_ai_toward(Vector3(3.72, 0.02, 0.0)):
				_intro_step = IntroStep.OPEN_DOOR
				_step_t = 0.0
				_step_action_fired = false
				if is_instance_valid(player):
					player.set_ai_input(Vector3.ZERO, deg_to_rad(90.0))
					player.trigger_controller_action(&"interact")
		IntroStep.OPEN_DOOR:
			if is_instance_valid(player):
				player.set_ai_input(Vector3.ZERO, deg_to_rad(90.0))
			if not _step_action_fired and _step_t >= 0.20:
				_step_action_fired = true
				_door_open = true
				_door_target_yaw = deg_to_rad(-94.0)
				_play_2d_sfx("sfx_door_open", -4.5, 1.0)
			if _step_t >= 0.60:
				_intro_step = IntroStep.ENTER_ROOM
				_step_t = 0.0
				_step_action_fired = false
		IntroStep.ENTER_ROOM:
			if _steer_ai_toward(Vector3(1.90, 0.02, 0.0)):
				_door_open = false
				_door_target_yaw = 0.0
				_play_2d_sfx("sfx_door_close", -4.2, 1.0)
				# Control handoff strictly AFTER wake-up: auto-walk to bed and sleep first!
				_intro_step = IntroStep.WALK_TO_BED
				_step_t = 0.0
				_step_action_fired = false
				if not _sleep_intro_triggered:
					_sleep_intro_triggered = true
					_narrate(&"sleep_intro", 0.0)
		IntroStep.WALK_TO_BED:
			if _steer_ai_toward(Vector3(-0.35, 0.02, 1.45)):
				if _main_light_on:
					_set_main_light(false, true)
				if is_instance_valid(bed_interactable):
					bed_interactable.set("enabled", false)
				if is_instance_valid(player):
					if is_instance_valid(player.camera):
						_sleep_cam_from_xf = player.camera.global_transform
					player.set_ai_input(Vector3.ZERO, deg_to_rad(180.0))
					player.set_physics_process(false)
					player.set_process(false)
				_set_player_control_and_prompts(false)
				_phase = Phase.PRE_SLEEP_DARK_BEAT
				_phase_t = 0.0
				_play_2d_sfx("sfx_bed_settle", -3.0, 1.0)


func _get_player_look_forward_xz() -> Vector3:
	var fwd := Vector3.LEFT
	if is_instance_valid(player):
		if is_instance_valid(player.camera):
			fwd = -player.camera.global_transform.basis.z
		else:
			fwd = Vector3(-sin(player.yaw), 0.0, -cos(player.yaw))
	fwd.y = 0.0
	if fwd.length_squared() > 0.0001:
		return fwd.normalized()
	return Vector3.LEFT


func _phase_name_for_juice() -> String:
	match _phase:
		Phase.INTRO_AUTO, Phase.PRE_SLEEP_EXPLORE:
			return "INTRO_AUTO"
		Phase.PRE_SLEEP_DARK_BEAT:
			return "PRE_SLEEP_DARK_BEAT"
		Phase.SLEEP_TRANSITION:
			return "SLEEP_TRANSITION"
		Phase.POST_WAKE:
			return "POST_WAKE"
		Phase.IN_CORRIDOR:
			return "IN_CORRIDOR"
		Phase.EXIT_SEQUENCE, Phase.ESCAPED:
			return "ESCAPED"
		_:
			return "INTRO_AUTO"


func _sync_work_light_aim(immediate: bool = false) -> void:
	if not is_instance_valid(work_light_head):
		return
	if _work_light_mode == WORK_LIGHT_OFF:
		return
	var target := WORK_LIGHT_TARGET_WALL if _work_light_mode == WORK_LIGHT_WALL else WORK_LIGHT_TARGET_BRIDGE
	var aim_dir := target - work_light_head.global_position
	if aim_dir.length_squared() <= 0.0001:
		return
	_work_light_target_basis = Basis.looking_at(aim_dir.normalized(), Vector3.UP)
	_work_light_has_target_basis = true
	if immediate:
		work_light_head.global_basis = _work_light_target_basis


func _update_work_light_aim(delta: float) -> void:
	if not _work_light_has_target_basis or not is_instance_valid(work_light_head):
		return
	var cur_q := work_light_head.global_basis.get_rotation_quaternion().normalized()
	var tgt_q := _work_light_target_basis.get_rotation_quaternion().normalized()
	if cur_q.angle_to(tgt_q) > 0.002:
		var next_q := cur_q.slerp(tgt_q, minf(1.0, delta * 9.5))
		work_light_head.global_basis = Basis(next_q)
	else:
		work_light_head.global_basis = _work_light_target_basis


func _apply_work_beam_length(beam_node: Node3D, base_scale: Vector3, base_pos: Vector3, len_frac: float, width_frac: float) -> void:
	if not is_instance_valid(beam_node):
		return
	beam_node.scale = Vector3(base_scale.x * width_frac, base_scale.y * len_frac, base_scale.z * width_frac)
	var anchor_z := -0.11
	beam_node.position = Vector3(base_pos.x, base_pos.y, anchor_z + (base_pos.z - anchor_z) * len_frac)


func _refresh_work_light_raycast() -> bool:
	if _work_light_mode == WORK_LIGHT_OFF or not is_instance_valid(work_light_head) or not is_instance_valid(root):
		_work_light_ray_clear = false
		_work_light_ray_dist = 0.0
		_work_light_ray_frac = 0.0
		_update_work_light_visuals()
		return false
	var from_pos := work_light_head.global_position
	var target_pos := WORK_LIGHT_TARGET_WALL if _work_light_mode == WORK_LIGHT_WALL else WORK_LIGHT_TARGET_BRIDGE
	var total_dist := from_pos.distance_to(target_pos)
	if total_dist <= 0.05:
		_work_light_ray_clear = true
		_work_light_ray_dist = total_dist
		_work_light_ray_frac = 1.0
		_update_work_light_visuals()
		return true
	var world3d := root.get_world_3d()
	if world3d == null or world3d.direct_space_state == null:
		return _work_light_ray_clear
	var dss := world3d.direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from_pos, target_pos)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var exclude_rids: Array[RID] = []
	if is_instance_valid(player):
		exclude_rids.append(player.get_rid())
	query.exclude = exclude_rids
	var hit := dss.intersect_ray(query)
	if hit.is_empty():
		_work_light_ray_clear = true
		_work_light_ray_dist = total_dist
		_work_light_ray_frac = 1.0
		_work_light_hit_pos = target_pos
		_work_light_hit_normal = Vector3.UP
	else:
		var hit_pos: Vector3 = hit.get("position", target_pos)
		var hit_normal: Vector3 = hit.get("normal", Vector3.UP)
		var hit_dist := from_pos.distance_to(hit_pos)
		var collider: Object = hit.get("collider", null)
		var reached_target := false
		if _work_light_mode == WORK_LIGHT_BRIDGE and collider is Node and is_instance_valid(uncertain_bridge):
			reached_target = (uncertain_bridge == collider or uncertain_bridge.is_ancestor_of(collider as Node))
		elif _work_light_mode == WORK_LIGHT_WALL and collider is Node and is_instance_valid(heavy_debris_wall):
			reached_target = (heavy_debris_wall == collider or heavy_debris_wall.is_ancestor_of(collider as Node))
		_work_light_ray_clear = reached_target
		_work_light_ray_dist = hit_dist
		_work_light_ray_frac = clampf(hit_dist / total_dist, 0.14, 1.0)
		_work_light_hit_pos = hit_pos
		_work_light_hit_normal = hit_normal.normalized() if hit_normal.length_squared() > 0.01 else Vector3.UP
	_update_work_light_visuals()
	return _work_light_ray_clear


func _update_work_light_visuals() -> void:
	if _work_light_mode == WORK_LIGHT_OFF:
		if is_instance_valid(work_light_spot):
			work_light_spot.visible = false
		if is_instance_valid(work_light_beam):
			work_light_beam.visible = false
		if is_instance_valid(work_light_beam_core):
			work_light_beam_core.visible = false
		if is_instance_valid(work_light_ground_pool):
			work_light_ground_pool.visible = false
		return

	var aiming_wall := (_work_light_mode == WORK_LIGHT_WALL)
	var bridge_clear := (_work_light_mode == WORK_LIGHT_BRIDGE and _work_light_ray_clear)
	var beam_frac := clampf(_work_light_ray_frac, 0.18, 1.0)

	if is_instance_valid(work_light_spot):
		work_light_spot.visible = true
		if aiming_wall:
			work_light_spot.light_energy = _work_spot_base_energy if _work_light_ray_clear else _work_spot_base_energy * 0.55
			work_light_spot.spot_range = clampf(_work_light_ray_dist + 0.85, 1.8, minf(_work_spot_base_range, 4.4))
		elif bridge_clear:
			work_light_spot.light_energy = _work_spot_base_energy
			work_light_spot.spot_range = _work_spot_base_range
		else:
			# Physically blocked by MovableClutter (detected via direct_space_state.intersect_ray)
			work_light_spot.light_energy = _work_spot_base_energy * 0.35
			work_light_spot.spot_range = clampf(_work_light_ray_dist + 0.45, 1.4, 2.5)

	if is_instance_valid(work_light_beam):
		work_light_beam.visible = true
		if aiming_wall:
			_apply_work_beam_length(work_light_beam, _work_beam_base_scale, _work_beam_base_pos, minf(0.62, beam_frac), 0.85)
		elif bridge_clear:
			_apply_work_beam_length(work_light_beam, _work_beam_base_scale, _work_beam_base_pos, 1.0, 1.0)
		else:
			_apply_work_beam_length(work_light_beam, _work_beam_base_scale, _work_beam_base_pos, minf(0.45, beam_frac), 0.68)

	if is_instance_valid(work_light_beam_core):
		if aiming_wall:
			work_light_beam_core.visible = true
			_apply_work_beam_length(work_light_beam_core, _work_beam_core_base_scale, _work_beam_core_base_pos, minf(0.62, beam_frac), 0.92)
		elif bridge_clear:
			work_light_beam_core.visible = true
			_apply_work_beam_length(work_light_beam_core, _work_beam_core_base_scale, _work_beam_core_base_pos, 1.0, 1.0)
		else:
			work_light_beam_core.visible = true
			_apply_work_beam_length(work_light_beam_core, _work_beam_core_base_scale, _work_beam_core_base_pos, minf(0.42, beam_frac), 0.60)

	if is_instance_valid(work_light_ground_pool):
		work_light_ground_pool.visible = true
		if bridge_clear:
			# Paint warm spotlight pool directly on the furniture bridge surface
			work_light_ground_pool.global_position = Vector3(WORK_LIGHT_TARGET_BRIDGE.x, 0.035, WORK_LIGHT_TARGET_BRIDGE.z)
			work_light_ground_pool.global_rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			work_light_ground_pool.scale = Vector3(1.25, 1.25, 1.0)
		else:
			var nrm := _work_light_hit_normal
			work_light_ground_pool.global_position = _work_light_hit_pos + nrm * 0.03
			if absf(nrm.dot(Vector3.UP)) > 0.92:
				work_light_ground_pool.global_rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			else:
				work_light_ground_pool.global_basis = Basis.looking_at(-nrm, Vector3.UP)
			work_light_ground_pool.scale = Vector3(0.68, 0.68, 1.0)


func _update_wake_fov_and_breath(delta: float) -> void:
	if not is_instance_valid(player) or _wake_focus_t < 0.0:
		return
	_wake_focus_t += delta
	var t_fov := clampf(_wake_focus_t / 1.8, 0.0, 1.0)
	var ease_fov := t_fov * t_fov * (3.0 - 2.0 * t_fov)
	var fov_offset := lerpf(-6.0, 0.0, ease_fov)
	player.ots_fov_override = ShoulderPlayer3D.OTS_FOV + fov_offset if absf(fov_offset) > 0.02 else -1.0

	var t_breath := clampf(_wake_focus_t / 2.5, 0.0, 1.0)
	_set_player_breath(lerpf(2.2, 1.0, t_breath))
	if _wake_focus_t >= 2.5:
		_wake_focus_t = -1.0
		player.ots_fov_override = -1.0
		_set_player_breath(1.0)


func _update_corridor_surge_flicker(delta: float) -> void:
	if _teal_surge_t <= 0.0 or not is_instance_valid(corridor_teal_light):
		return
	_teal_surge_t = maxf(0.0, _teal_surge_t - delta)
	if _corridor_light_on:
		var p := 1.0 - (_teal_surge_t / 0.18)
		var mult := 1.0
		if p < 0.28:
			mult = 0.08
		elif p < 0.56:
			mult = 1.45
		elif p < 0.80:
			mult = 0.14
		else:
			mult = 1.0
		corridor_teal_light.light_energy = _teal_base_energy * mult
		if is_instance_valid(_corr_bulb_mat):
			_corr_bulb_mat.emission_energy_multiplier = 2.2 * mult
	if _teal_surge_t <= 0.0:
		corridor_teal_light.light_energy = _teal_base_energy
		if is_instance_valid(_corr_bulb_mat):
			_corr_bulb_mat.emission_energy_multiplier = 2.2


func _update_abyss_respawn(delta: float) -> void:
	if _abyss_respawn_t < 0.0:
		return
	_abyss_respawn_t += delta
	# 0.35s sharp black flash-cut: 0..0.10 snap black, 0.10..0.22 respawn in black, 0.22..0.35 snap back
	if _abyss_respawn_t < 0.10:
		_fade_rect.color.a = clampf(_abyss_respawn_t / 0.10, 0.0, 1.0)
	elif _abyss_respawn_t < 0.22:
		_fade_rect.color.a = 1.0
		if not _abyss_respawned:
			_abyss_respawned = true
			if is_instance_valid(player):
				player.spawn_at(Vector3(-6.35, 0.02, 0.0), deg_to_rad(90.0))
			_play_2d_sfx("sfx_vent_land", -3.0, 0.88)
			_trigger_juice_beat(&"abyss_fall")
			_narrate(&"abyss_fall", 0.25)
	elif _abyss_respawn_t < 0.35:
		_fade_rect.color.a = 1.0 - clampf((_abyss_respawn_t - 0.22) / 0.13, 0.0, 1.0)
	else:
		_fade_rect.color.a = 0.0
		_abyss_respawn_t = -1.0
		_abyss_respawned = false


func _update_exit_door_swing(delta: float) -> void:
	if absf(_exit_door_yaw - _exit_door_target_yaw) <= 0.001:
		return
	_exit_door_yaw = move_toward(_exit_door_yaw, _exit_door_target_yaw, delta * 1.45)
	if is_instance_valid(exit_door_hinge):
		exit_door_hinge.rotation.y = _exit_door_yaw
	elif _has_exit_leaf_base and is_instance_valid(exit_door_leaf):
		var rot_basis := Basis(Vector3.UP, _exit_door_yaw)
		var offset := _exit_leaf_base_xf.origin - _exit_leaf_hinge_world
		exit_door_leaf.global_transform = Transform3D(rot_basis * _exit_leaf_base_xf.basis, _exit_leaf_hinge_world + rot_basis * offset)


func _process(delta: float) -> void:
	_pulse_t += delta
	_elapsed_t += delta
	if _climb_sfx_cd > 0.0:
		_climb_sfx_cd = maxf(0.0, _climb_sfx_cd - delta)
	if _wake_sting_timer >= 0.0:
		_wake_sting_timer -= delta
		if _wake_sting_timer <= 0.0:
			_wake_sting_timer = -1.0
			_play_2d_sfx("sfx_wake_reveal_sting", -2.5, 1.0)

	_update_wake_fov_and_breath(delta)
	_update_corridor_surge_flicker(delta)
	_update_abyss_respawn(delta)
	_update_exit_door_swing(delta)
	_update_work_light_aim(delta)

	# Continuous adaptive audio & vertigo/dark-shift juice
	if is_instance_valid(_juice) and _juice.has_method("update_continuous"):
		var dark_prog := 0.0
		var dark_elap := 0.0
		if _phase == Phase.IN_CORRIDOR and not _corridor_light_on and not _corr_dark_flipped_this_cycle:
			dark_elap = _corr_dark_t
			if _corr_dark_t >= 0.6 and _corr_dark_t < 1.9:
				dark_prog = clampf((_corr_dark_t - 0.6) / 1.3, 0.01, 0.99)
		_juice.call("update_continuous", delta, {
			"phase": _phase_name_for_juice(),
			"main_light_on": _main_light_on,
			"corridor_light_on": _corridor_light_on,
			"corridor_shifted": _corridor_solved,
			"player_pos": player.global_position if is_instance_valid(player) else Vector3.ZERO,
			"dark_shift_progress": dark_prog,
			"dark_shift_elapsed": dark_elap,
		})

	if is_instance_valid(world_env) and is_instance_valid(player):
		LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, delta)

	# Smooth bedroom door swing + extinguish hallway light once door is closed inside the room
	if is_instance_valid(door_hinge) and absf(_door_yaw - _door_target_yaw) > 0.001:
		_door_yaw = move_toward(_door_yaw, _door_target_yaw, delta * 3.8)
		door_hinge.rotation.y = _door_yaw
	if not _door_open and absf(_door_yaw) < 0.02 and is_instance_valid(player) and player.global_position.x < 2.9:
		if is_instance_valid(hallway_light) and hallway_light.visible:
			hallway_light.visible = false

	# P0: Crate push 0.18s startup exertion + jitter -> smooth weighty 1.15m +Z slide (~1.4s) -> physically clears north passage & ray
	if _clutter_cleared and not _clutter_slide_done and is_instance_valid(movable_clutter):
		if _clutter_push_delay > 0.0:
			_clutter_push_delay = maxf(0.0, _clutter_push_delay - delta)
			var jx := sin(_elapsed_t * 68.0) * 0.014
			var jz := cos(_elapsed_t * 54.0) * 0.010
			movable_clutter.position = Vector3(jx, 0.0, jz)
			if _clutter_push_delay <= 0.0:
				_trigger_juice_beat(&"clutter_push")
		elif _clutter_slide_t < 1.0:
			_clutter_slide_t = minf(1.0, _clutter_slide_t + delta * 0.72)
			var ease_c := _clutter_slide_t * _clutter_slide_t * (3.0 - 2.0 * _clutter_slide_t)
			movable_clutter.position = Vector3(0.0, 0.0, 1.50 * ease_c)
			if _clutter_slide_t >= 1.0:
				_clutter_slide_done = true
				_refresh_work_light_raycast()
				if is_instance_valid(corridor_switch_interactable):
					corridor_switch_interactable.set("enabled", true)
				if is_instance_valid(player) and player.get("_action_state") == &"pushing":
					player.trigger_controller_action(&"push")
				_narrator_call("notify_clutter_cleared")
				if is_instance_valid(runtime):
					runtime.refresh_interactions()

	# Tick non-intrusive status toast (independent of bottom VO subtitles)
	if _status_toast_t > 0.0:
		_status_toast_t = maxf(0.0, _status_toast_t - delta)
		if is_instance_valid(_status_toast_panel):
			if _status_toast_t <= 0.0:
				_status_toast_panel.visible = false
			elif _status_toast_t < 0.35:
				_status_toast_panel.modulate.a = clampf(_status_toast_t / 0.35, 0.0, 1.0)
			else:
				_status_toast_panel.modulate.a = 1.0

	# Sync board-bound chess minigame focus (freeze player/camera & hide prompts while active)
	var chess_active := _is_chess_minigame_active()
	if chess_active != _chess_focus_active:
		_set_chess_focus(chess_active)

	# Keep control prompts strictly hidden during non-interactive sequences or chess minigame
	if chess_active or _phase in [Phase.INTRO_AUTO, Phase.PRE_SLEEP_DARK_BEAT, Phase.SLEEP_TRANSITION, Phase.EXIT_SEQUENCE, Phase.ESCAPED]:
		if is_instance_valid(runtime) and is_instance_valid(runtime.dual_ui):
			runtime.dual_ui.visible = false

	# Bedroom switch indicator + guide halo when post-wake & main light off
	var show_dark_guide := (_phase == Phase.POST_WAKE and not _main_light_on)
	if is_instance_valid(_switch_ind_mat):
		if show_dark_guide:
			var pulse := 1.0 + 1.1 * (0.5 + 0.5 * sin(_pulse_t * 3.4))
			_switch_ind_mat.emission = Color(1.0, 0.42, 0.18)
			_switch_ind_mat.emission_energy_multiplier = pulse
		elif _main_light_on:
			_switch_ind_mat.emission = Color(0.28, 0.92, 0.52)
			_switch_ind_mat.emission_energy_multiplier = 1.1
		else:
			_switch_ind_mat.emission = Color(0.95, 0.30, 0.16)
			_switch_ind_mat.emission_energy_multiplier = 0.75
	if is_instance_valid(switch_guide_light):
		switch_guide_light.visible = show_dark_guide
		if show_dark_guide:
			switch_guide_light.light_energy = 0.03 + 0.03 * (0.5 + 0.5 * sin(_pulse_t * 3.4))

	# P2: Corridor switch indicator stays dim red slow breathing in dark (NO green spoiler!) + GuideLight ON in dark
	var show_corr_guide := (_phase == Phase.IN_CORRIDOR and not _corridor_light_on)
	if is_instance_valid(_corr_sw_ind_mat):
		if show_corr_guide:
			var cp := 0.85 + 0.75 * (0.5 + 0.5 * sin(_pulse_t * 2.4))
			_corr_sw_ind_mat.emission = Color(0.95, 0.22, 0.14)
			_corr_sw_ind_mat.emission_energy_multiplier = cp
		elif _corridor_light_on:
			_corr_sw_ind_mat.emission = Color(0.28, 0.92, 0.52)
			_corr_sw_ind_mat.emission_energy_multiplier = 1.1
	if is_instance_valid(corridor_switch_guide):
		corridor_switch_guide.visible = show_corr_guide
		if show_corr_guide:
			corridor_switch_guide.light_color = Color(0.95, 0.24, 0.14)
			corridor_switch_guide.light_energy = 0.14 + 0.10 * (0.5 + 0.5 * sin(_pulse_t * 2.4))

	# Auto-crouch assist when entering west vent mouth so standing collider never bounces back
	if _phase == Phase.POST_WAKE and is_instance_valid(player):
		var pp := player.global_position
		if pp.x < -2.65 and pp.y > 1.35 and absf(pp.z) < 0.65:
			if not bool(player.get("crouching")) and player.has_method("set_crouching"):
				player.call("set_crouching", true)

	# Phase state machine
	match _phase:
		Phase.PRE_SLEEP_DARK_BEAT:
			_phase_t += delta
			# P1: Smoothly interpolate from exact entry camera transform to bedside view (zero hard-cut)
			if is_instance_valid(player) and is_instance_valid(player.camera):
				var t := clampf(_phase_t / 1.25, 0.0, 1.0)
				var ease_t := t * t * (3.0 - 2.0 * t)
				var cam_to_pos := Vector3(-0.58, 1.12, 1.52)
				var look_target := Vector3(-2.25, 0.64, 2.32)
				var cam_to_xf := Transform3D(Basis.looking_at((look_target - cam_to_pos).normalized(), Vector3.UP), cam_to_pos)
				player.camera.global_transform = _sleep_cam_from_xf.interpolate_with(cam_to_xf, ease_t)
			if _phase_t >= 1.45:
				_phase = Phase.SLEEP_TRANSITION
				_phase_t = 0.0
				_start_dark_rumble(-6.0, 0.15)
		Phase.SLEEP_TRANSITION:
			_phase_t += delta
			var dur := 2.6
			if _phase_t < 0.7:
				_fade_rect.color.a = clampf(_phase_t / 0.7, 0.0, 1.0)
			elif _phase_t < 1.9:
				_fade_rect.color.a = 1.0
				if is_instance_valid(door_group) and door_group.visible:
					_apply_world_state(true)
					if is_instance_valid(player):
						player.set_physics_process(true)
						player.set_process(true)
						player.spawn_at(Vector3(-0.35, 0.02, 1.45), deg_to_rad(28.0))
						player.set_ai_input(Vector3.ZERO, deg_to_rad(28.0))
						if is_instance_valid(world_env):
							LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, 0.0)
			else:
				var out_t := clampf((_phase_t - 1.9) / (dur - 1.9), 0.0, 1.0)
				_fade_rect.color.a = 1.0 - out_t
				if _wake_focus_t < 0.0:
					_begin_wake_immersion()
			if _phase_t >= dur:
				_fade_rect.color.a = 0.0
				_stop_dark_rumble(0.25)
				_phase = Phase.POST_WAKE
				_set_player_control_and_prompts(true)
				_narrate(&"wake_reveal", 0.0)
		Phase.POST_WAKE:
			# P2 narrator beat: lingering in dark bedroom without turning on main light
			if not _main_light_on and not _bedroom_dark_probe_fired:
				_bedroom_dark_probe_t += delta
				if _bedroom_dark_probe_t >= 5.0:
					_bedroom_dark_probe_fired = true
					_narrate(&"bedroom_dark_probe", 0.0)

			# P1: Strong cyan vent spill lighting guides player immediately upon wake toward west vent & dresser steps
			if is_instance_valid(player) and is_instance_valid(corridor_vent_spill):
				corridor_vent_spill.visible = true
				corridor_vent_spill.light_energy = _vent_spill_base_energy * (1.25 if _wake_reveal_played else 1.05)

			# P1-2: Trigger vent-crawl narration early when climbing dresser / entering vent mouth (eliminates 3-4s lag)
			if not _vent_exit_narrated and is_instance_valid(player):
				var vpp := player.global_position
				if vpp.x < -2.15 and vpp.y > 0.75 and absf(vpp.z) < 0.80:
					_vent_exit_narrated = true
					_narrate(&"vent_exit", 0.0)

			# Detect drop from vent into the suspended blue-green corridor
			if is_instance_valid(player) and player.global_position.x < -5.85 and player.global_position.y < 0.75:
				_phase = Phase.IN_CORRIDOR
				# Auto-stand upon landing in corridor so player walks normally across the furniture bridge
				if bool(player.get("crouching")) and player.has_method("set_crouching"):
					player.call("set_crouching", false)
				_play_2d_sfx("sfx_vent_land", -3.8, 1.0)
				_add_trauma(0.18)
				_corridor_land_t = 0.0
				_phase_t = 0.0
				if is_instance_valid(movable_clutter_interactable) and not _clutter_cleared:
					movable_clutter_interactable.set("enabled", true)
				# P2: Corridor switch is available immediately so player can experience Beat 1 (unanchored flip)!
				if is_instance_valid(corridor_switch_interactable):
					corridor_switch_interactable.set("enabled", true)
				if is_instance_valid(work_light_interactable):
					work_light_interactable.set("enabled", true)
				if not _vent_exit_narrated:
					_vent_exit_narrated = true
					_narrate(&"vent_exit", 0.0)
				_update_exit_interactable()
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		Phase.IN_CORRIDOR:
			if is_instance_valid(player):
				_corridor_land_t += delta
				var fwd := _get_player_look_forward_xz()

				# Smoothly fade CorridorVentSpillSpot after back-seal instead of abruptly snapping off
				if _corridor_vent_sealed and is_instance_valid(corridor_vent_spill) and corridor_vent_spill.visible:
					_vent_spill_fade = maxf(0.0, _vent_spill_fade - delta * 2.5)
					corridor_vent_spill.light_energy = _vent_spill_base_energy * _vent_spill_fade
					if _vent_spill_fade <= 0.001:
						corridor_vent_spill.visible = false

				# P0: Anti-pop-in vent back-seal — strictly requires facing away from +X (dot < 0.2)
				if not _corridor_vent_sealed and player.global_position.x < -6.35 and _corridor_land_t >= 0.45:
					if fwd.dot(Vector3.RIGHT) < 0.2:
						_corridor_vent_sealed = true
						_vent_spill_fade = 1.0
						_set_subtree_enabled(corridor_vent_sealed_wall, true)
						_teal_surge_t = 0.18
						_trigger_juice_beat(&"vent_backseal")
						_narrate(&"vent_exit", 0.0)

				# Narrator trigger: turning back and staring at sealed vent wall for 0.8s
				if _corridor_vent_sealed and not _backseal_stare_fired:
					if fwd.dot(Vector3.RIGHT) > 0.65 and player.global_position.x > -7.9:
						_backseal_stare_t += delta
						if _backseal_stare_t >= 0.8:
							_backseal_stare_fired = true
							_narrate(&"look_back_seal", 0.0)
					else:
						_backseal_stare_t = maxf(0.0, _backseal_stare_t - delta * 2.0)

				# P2: 2.3s 3-Beat darkness shift when corridor light is OFF
				if not _corridor_light_on and not _corr_dark_flipped_this_cycle:
					_corr_dark_t += delta
					# Beat 1 (0.0..0.6s): dead silence & doubt
					# Beat 2 (0.6..1.9s): low-frequency rumble + pitched-down friction SFX + rising micro-tremor (via _juice)
					if _corr_dark_t >= 0.6 and _corr_dark_t < 1.9:
						if not _corr_dark_beat2_started:
							_corr_dark_beat2_started = true
							_start_dark_rumble(-5.5, 0.20)
					# Beat 3 (1.9..2.3s): abrupt silence (NO completion ding, NO green spoiler light!)
					elif _corr_dark_t >= 1.9 and not _corr_dark_beat3_cut:
						_corr_dark_beat3_cut = true
						_stop_dark_rumble(0.06)

					if _corr_dark_t >= 2.3:
						_corr_dark_flipped_this_cycle = true
						_apply_corridor_darkness_inversion()

				# Ramp cold-blue ExitRevealLight once ExitDoor is opened, and trigger real exit when player walks into ExitRevealAlcove (x < -17.5)
				if _exit_opened:
					_exit_reveal_t += delta
					if is_instance_valid(exit_reveal_light):
						var rlt := clampf(_exit_reveal_t / 1.4, 0.0, 1.0)
						exit_reveal_light.light_energy = lerpf(0.0, _exit_reveal_base_energy, rlt)
					if player.global_position.x < EXIT_ALCOVE_TRIGGER_X:
						_phase = Phase.EXIT_SEQUENCE
						_exit_seq_t = 0.0
						_exit_vo_done_t = 0.0
						_exit_transition_started = false
						_persist_campaign_inventory()
						_set_player_control_and_prompts(false)
						_start_dark_rumble(-4.2, 0.25)
						_add_trauma(0.20)

				# P0: Abyss fall -> 0.35s sharp black flash-cut + respawn + narrator abyss_fall
				if player.global_position.y < -3.5 and _abyss_respawn_t < 0.0:
					_abyss_respawn_t = 0.0
					_abyss_respawned = false
		Phase.EXIT_SEQUENCE:
			_exit_seq_t += delta
			# Ensure ExitRevealLight finishes ramping if player sprinted straight in
			if is_instance_valid(exit_reveal_light):
				_exit_reveal_t += delta
				var lt := clampf(_exit_reveal_t / 1.4, 0.0, 1.0)
				exit_reveal_light.light_energy = lerpf(0.0, _exit_reveal_base_energy, lt)
			var should_auto_transition := (
				auto_transition_to_next_level
				and DisplayServer.get_name() != "headless"
				and not next_level_scene_path.is_empty()
				and ResourceLoader.exists(next_level_scene_path)
			)
			var narrator_busy := false
			if is_instance_valid(_narrator) and _narrator.has_method("is_vo_playing"):
				narrator_busy = bool(_narrator.call("is_vo_playing"))
			if not narrator_busy:
				_exit_vo_done_t += delta
			if should_auto_transition:
				var exit_ready := _exit_seq_t >= 1.2 and ((not narrator_busy and _exit_vo_done_t >= 1.2) or _exit_seq_t >= 12.0)
				if exit_ready:
					var fade_t := clampf((_exit_vo_done_t - 1.2) / 1.0 if not narrator_busy else (_exit_seq_t - 12.0) / 1.0, 0.0, 1.0)
					_fade_rect.color.a = fade_t
					if fade_t >= 1.0 and not _exit_transition_started:
						_exit_transition_started = true
						_stop_dark_rumble(0.35)
						_phase = Phase.ESCAPED
						_phase_t = 0.0
						get_tree().change_scene_to_file(next_level_scene_path)
			else:
				if _exit_seq_t >= 1.5 and ((not narrator_busy and _exit_vo_done_t >= 1.2) or _exit_seq_t >= 12.0):
					var fade_t := clampf((_exit_vo_done_t - 1.2) / 1.15 if not narrator_busy else (_exit_seq_t - 12.0) / 1.15, 0.0, 1.0)
					_fade_rect.color.a = fade_t
					if fade_t >= 1.0:
						_stop_dark_rumble(0.35)
						_phase = Phase.ESCAPED
						_phase_t = 0.0
						if is_instance_valid(_chapter_overlay):
							_chapter_overlay.visible = true
							_chapter_overlay.modulate.a = 0.0
		Phase.ESCAPED:
			_phase_t += delta
			if is_instance_valid(_chapter_overlay):
				_chapter_overlay.modulate.a = clampf(_phase_t / 0.85, 0.0, 1.0)
				if _phase_t >= 0.45:
					_chapter_banner_shown = true


func _apply_corridor_darkness_inversion() -> void:
	# Light-Solidification (光照定型) law:
	# If Clerestory_LightShaper has solidified the bridge (or WorkLight ray anchors it), the bridge holds solid
	# while the shadowed HeavyDebrisWall dissolves in darkness!
	_refresh_work_light_raycast()
	if _bridge_solidified:
		_bridge_present = true
		_debris_present = false
		_show_status_toast("光照定型生效：废墟墙在暗中消融，定型光桥保持固态！")
	elif _work_light_mode == WORK_LIGHT_BRIDGE and _work_light_ray_clear:
		_bridge_present = true
		_debris_present = false
	else:
		_debris_present = not _debris_present
		_bridge_present = false
		_show_status_toast("未启动天窗光照定型：深渊桥无法在暗区维持实体！")

	_set_subtree_enabled(heavy_debris_wall, _debris_present)
	_set_subtree_enabled(uncertain_bridge, _bridge_present)
	if is_instance_valid(south_pit_return_gate):
		_set_subtree_enabled(south_pit_return_gate, _debris_present and not _shaper_powered)
	_update_exit_interactable()


func _update_exit_interactable() -> void:
	if is_instance_valid(exit_door_interactable):
		exit_door_interactable.set("enabled", _phase == Phase.IN_CORRIDOR and _corridor_light_on and _exit_counterweight_released)


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if _phase in [Phase.INTRO_AUTO, Phase.PRE_SLEEP_DARK_BEAT, Phase.SLEEP_TRANSITION, Phase.EXIT_SEQUENCE, Phase.ESCAPED] or _is_chess_minigame_active():
		return
	match action_id:
		"toggle_main_light":
			_narrator_call("notify_switch_flipped")
			_trigger_juice_beat(&"switch_flip")
			_set_main_light(not _main_light_on)
			if is_instance_valid(player):
				player.trigger_controller_action(&"interact")
		"sleep_bed":
			if _phase == Phase.PRE_SLEEP_EXPLORE:
				if _main_light_on:
					_set_main_light(false, true)
				if is_instance_valid(bed_interactable):
					bed_interactable.set("enabled", false)
				if is_instance_valid(player):
					if is_instance_valid(player.camera):
						_sleep_cam_from_xf = player.camera.global_transform
					player.set_ai_input(Vector3.ZERO, deg_to_rad(180.0))
					player.set_physics_process(false)
					player.set_process(false)
				_set_player_control_and_prompts(false)
				_phase = Phase.PRE_SLEEP_DARK_BEAT
				_phase_t = 0.0
				_play_2d_sfx("sfx_bed_settle", -3.0, 1.0)
		"clear_clutter":
			if _phase == Phase.IN_CORRIDOR and not _clutter_cleared:
				_clutter_cleared = true
				_clutter_slide_done = false
				_clutter_push_delay = 0.18
				_clutter_slide_t = 0.0
				if is_instance_valid(movable_clutter_interactable):
					movable_clutter_interactable.set("enabled", false)
				# Temporarily pause corridor switch until crate slide completes (_clutter_slide_t >= 1.0)
				if is_instance_valid(corridor_switch_interactable):
					corridor_switch_interactable.set("enabled", false)
				if is_instance_valid(player):
					if not player.trigger_controller_action(&"push"):
						player.trigger_controller_action(&"interact")
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"aim_work_light":
			if _phase == Phase.IN_CORRIDOR:
				match _work_light_mode:
					WORK_LIGHT_WALL:
						_work_light_mode = WORK_LIGHT_BRIDGE
					WORK_LIGHT_BRIDGE:
						_work_light_mode = WORK_LIGHT_OFF
					_:
						_work_light_mode = WORK_LIGHT_WALL
				var wl_pos := work_light_head.global_position if is_instance_valid(work_light_head) else Vector3(-6.28, 2.18, -1.52)
				_play_3d_sfx("sfx_switch_on" if _work_light_mode != WORK_LIGHT_OFF else "sfx_switch_off", wl_pos, -4.0, 1.28 if _work_light_mode != WORK_LIGHT_OFF else 0.92)
				_sync_work_light_aim(false)
				_refresh_work_light_raycast()
				match _work_light_mode:
					WORK_LIGHT_BRIDGE:
						_show_status_toast("工作灯：已对准深渊桥方向")
					WORK_LIGHT_OFF:
						_show_status_toast("工作灯：已关闭")
					_:
						_show_status_toast("工作灯：已对准废墟墙")
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"toggle_corridor_light":
			if _phase == Phase.IN_CORRIDOR:
				_narrator_call("notify_switch_flipped")
				_trigger_juice_beat(&"switch_flip")
				_set_corridor_light(not _corridor_light_on)
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"open_exit":
			# Real walk-through exit: swing door -92 deg, light ExitRevealAlcove, keep player controls until walking past x < -17.5!
			if _phase == Phase.IN_CORRIDOR and _corridor_light_on and not _exit_opened:
				_exit_opened = true
				_exit_reveal_t = 0.0
				_exit_door_target_yaw = deg_to_rad(-92.0)
				if is_instance_valid(exit_door_interactable):
					exit_door_interactable.set("enabled", false)
				if is_instance_valid(exit_door_leaf):
					_set_collision_enabled(exit_door_leaf, false)
				if is_instance_valid(exit_reveal_light):
					exit_reveal_light.visible = true
					exit_reveal_light.light_energy = 0.0
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
				_play_2d_sfx("sfx_exit_latch", -3.0, 1.0)
				_add_trauma(0.15)
				_narrate(&"exit_cliffhanger", 0.35)
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"inspect_chessboard", "play_chess_endgame":
			if _phase < Phase.POST_WAKE:
				return
			if _chess_endgame_won:
				if _chess_knight_collected:
					_show_subtitle("inspect_chessboard_done", "残局已破，黑马已经归你所有。")
				else:
					_show_subtitle("inspect_chessboard_claim", "残局已破，腾出空位后再从棋盘上拾取黑马。")
				return
			open_chess_endgame()
		"pickup_chess_knight":
			if _phase < Phase.POST_WAKE or not _chess_endgame_won or _chess_knight_collected:
				return
			if _try_pickup_item(BLACK_KNIGHT_ITEM.duplicate(true), pickup_chess_knight, 1.38):
				_chess_knight_collected = true
				_set_pickup_node_active(pickup_chess_knight, false)
		"pickup_newspaper":
			_try_pickup_item({"id": "newspaper", "name": "旧报纸", "size_tag": "small", "grid_size": Vector2i(1, 1)}, pickup_newspaper, 1.32)
		"pickup_screwdriver":
			if _phase < Phase.POST_WAKE or _has_screwdriver:
				return
			if _try_pickup_item({"id": "screwdriver", "name": "一字螺丝刀", "size_tag": "small", "grid_size": Vector2i(1, 1), "category": "tool"}, pickup_screwdriver, 1.35):
				_has_screwdriver = true
				_set_subtree_enabled(pickup_screwdriver, false)
				_show_status_toast("已拾取一字螺丝刀：可前往通风口卸下螺孔")
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"unscrew_vent_grille":
			if _phase != Phase.POST_WAKE or _vent_unscrewed:
				return
			if not _has_screwdriver:
				_play_2d_sfx("sfx_switch_off", -6.0, 0.72)
				_show_status_toast("通风口挡板被四颗螺栓锁死，需要先找到螺丝刀！")
				return
			_vent_unscrewed = true
			_play_2d_sfx("sfx_crate_slide", -3.0, 1.25)
			_add_trauma(0.10)
			_set_subtree_enabled(vent_pre_sleep_grille, false)
			_set_subtree_enabled(vent_dropped_grille, true)
			if is_instance_valid(vent_unscrew_interactable):
				vent_unscrew_interactable.set("enabled", false)
			_show_status_toast("四处螺孔已卸下，通风口挡板脱落！")
			if is_instance_valid(player):
				player.trigger_controller_action(&"interact")
			if is_instance_valid(runtime):
				runtime.refresh_interactions()
		"charge_light_shaper":
			if _phase != Phase.IN_CORRIDOR or _shaper_powered:
				return
			_shaper_powered = true
			if is_instance_valid(pit_relay_interactable):
				pit_relay_interactable.set("enabled", false)
			if is_instance_valid(south_pit_return_gate):
				_set_subtree_enabled(south_pit_return_gate, false)
			_play_2d_sfx("sfx_switch_on", -2.5, 0.92)
			_add_trauma(0.12)
			_show_status_toast("储能电容已供电！沿黑色扁平线前往北侧高空天窗启动光照定型。")
			if is_instance_valid(runtime):
				runtime.refresh_interactions()
		"engage_light_shaper":
			if _phase != Phase.IN_CORRIDOR or _bridge_solidified:
				return
			if not _shaper_powered:
				_play_2d_sfx("sfx_switch_off", -5.0, 0.78)
				_show_status_toast("光照定型投射台未通电：请先下至南侧维修坑启动光锚储能电容！")
				return
			_bridge_solidified = true
			_bridge_present = true
			_work_light_mode = WORK_LIGHT_BRIDGE
			if is_instance_valid(shaper_cone):
				shaper_cone.visible = true
			if is_instance_valid(shaper_spot):
				shaper_spot.visible = true
			if is_instance_valid(shaper_interactable):
				shaper_interactable.set("enabled", false)
			_set_subtree_enabled(uncertain_bridge, true)
			_play_2d_sfx("sfx_bridge_reveal", -2.5, 1.0)
			_add_trauma(0.16)
			_show_status_toast("光照定型已锁定深渊桥！返回主廊熄灯以消融废墟墙。")
			if is_instance_valid(runtime):
				runtime.refresh_interactions()
		"activate_exit_counterweight":
			if _phase != Phase.IN_CORRIDOR or _exit_counterweight_released:
				return
			if _debris_present or not (_bridge_solidified or _corridor_solved):
				_play_2d_sfx("sfx_switch_off", -5.0, 0.78)
				_show_status_toast("出口配重已锁定：请先在黑暗中消融废墟墙并完成深渊桥定型！")
				return
			_exit_counterweight_released = true
			if is_instance_valid(exit_counterweight_interactable):
				exit_counterweight_interactable.set("enabled", false)
			_play_2d_sfx("sfx_exit_latch", -3.0, 0.95)
			_add_trauma(0.14)
			_update_exit_interactable()
			_show_status_toast("出口配重闸门已释放！前往出口门进入第二关。")
			if is_instance_valid(runtime):
				runtime.refresh_interactions()
		"open_dresser_drawer":
			_open_level_world_container(_dresser_drawer_container)


func _set_main_light(on: bool, play_sfx: bool = true) -> void:
	_main_light_on = on
	_narrator_call("notify_main_light_changed", [on])
	if play_sfx:
		var sw_pos := switch_toggle.global_position if is_instance_valid(switch_toggle) else Vector3(2.97, 1.25, 1.15)
		_play_3d_sfx("sfx_switch_on" if on else "sfx_switch_off", sw_pos, -4.2, 1.0)
	if play_sfx and on and _phase == Phase.POST_WAKE and not _wake_reveal_played:
		_wake_reveal_played = true
		_wake_sting_timer = 0.16
		_trigger_juice_beat(&"wake_reveal")
		_narrate(&"wake_reveal", 0.0)
	if is_instance_valid(main_light):
		if play_sfx and is_instance_valid(_juice) and _juice.has_method("flicker_light"):
			_juice.call("flicker_light", main_light, _main_light_base_energy, on, false)
		else:
			main_light.visible = on
			main_light.light_energy = _main_light_base_energy if on else 0.0
	if is_instance_valid(env_vol_room_dark):
		env_vol_room_dark.active = not on
	if is_instance_valid(_main_bulb_mat):
		_main_bulb_mat.emission_enabled = on
		_main_bulb_mat.albedo_color = Color(0.98, 0.96, 0.88) if on else Color(0.28, 0.30, 0.32)
	if is_instance_valid(switch_toggle):
		switch_toggle.rotation_degrees.z = -18.0 if on else 18.0


func _set_corridor_light(on: bool, play_sfx: bool = true) -> void:
	_corridor_light_on = on
	if play_sfx:
		var csw_pos := corridor_switch_toggle.global_position if is_instance_valid(corridor_switch_toggle) else Vector3(-7.32, 1.25, -1.86)
		_play_3d_sfx("sfx_switch_on" if on else "sfx_switch_off", csw_pos, -4.2, 0.96)
	if is_instance_valid(corridor_teal_light):
		if play_sfx and is_instance_valid(_juice) and _juice.has_method("flicker_light"):
			_juice.call("flicker_light", corridor_teal_light, _teal_base_energy, on, true)
		else:
			corridor_teal_light.visible = on
			corridor_teal_light.light_energy = _teal_base_energy if on else 0.0
	if is_instance_valid(corridor_exit_light):
		corridor_exit_light.visible = on
	if is_instance_valid(corridor_abyss_rim):
		corridor_abyss_rim.visible = on
	if is_instance_valid(corridor_vent_spill):
		corridor_vent_spill.visible = on and not _corridor_vent_sealed
	if is_instance_valid(env_vol_corr_dark):
		env_vol_corr_dark.active = not on
	if is_instance_valid(_corr_bulb_mat):
		_corr_bulb_mat.emission_enabled = on
		_corr_bulb_mat.albedo_color = Color(0.28, 0.84, 0.86) if on else Color(0.18, 0.24, 0.25)
	if is_instance_valid(corridor_switch_toggle):
		corridor_switch_toggle.rotation_degrees.x = -18.0 if on else 18.0

	_update_exit_interactable()

	if not on:
		_corr_dark_t = 0.0
		_corr_dark_flipped_this_cycle = false
		_corr_dark_beat2_started = false
		_corr_dark_beat3_cut = false
		_stop_dark_rumble(0.05)
		_narrator_call("set_dark_shift_muted", [true])
	else:
		_stop_dark_rumble(0.12)
		_narrator_call("set_dark_shift_muted", [false])
		# Check for P2 Bridge Aha Climax (wall gone AND anchored bridge survived!)
		if not _debris_present and _bridge_present:
			_corridor_solved = true
			_narrator_call("notify_corridor_shifted")
			if play_sfx and not _bridge_reveal_played:
				_bridge_reveal_played = true
				_trigger_juice_beat(&"bridge_reveal")
				# Fire bridge_aha right as the player steps out and sees the bridge (zero 2-3s lag)
				_narrate(&"bridge_aha", 0.20)
		elif play_sfx and not _debris_present and not _bridge_present and not _corridor_unanchored_flip_seen:
			_corridor_unanchored_flip_seen = true
			_add_trauma(0.14)


func _set_collision_enabled(node: Node, enabled: bool) -> void:
	if not is_instance_valid(node):
		return
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = not enabled
	for c in node.get_children():
		_set_collision_enabled(c, enabled)


func _set_subtree_enabled(node: Node, enabled: bool) -> void:
	if not is_instance_valid(node):
		return
	if node is Node3D:
		(node as Node3D).visible = enabled
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = not enabled
	if node is Area3D:
		(node as Area3D).monitoring = enabled
		(node as Area3D).monitorable = enabled
	for c in node.get_children():
		_set_subtree_enabled(c, enabled)


func _apply_world_state(post_wake: bool) -> void:
	_set_subtree_enabled(door_group, not post_wake)
	_set_subtree_enabled(door_sealed_wall, post_wake)
	_set_subtree_enabled(window_group, not post_wake)
	_set_subtree_enabled(window_sealed_wall, post_wake)
	_set_subtree_enabled(dark_zone_props, not post_wake)
	_set_subtree_enabled(dark_extra_props, not post_wake)
	# Sealed vent stays bolted after wake-up until player unscrews the 4 bolts with the Screwdriver!
	var vent_open := post_wake and _vent_unscrewed
	_set_subtree_enabled(vent_pre_sleep_grille, not vent_open)
	_set_subtree_enabled(vent_dropped_grille, vent_open)
	if is_instance_valid(vent_unscrew_interactable):
		vent_unscrew_interactable.set("enabled", post_wake and not _vent_unscrewed)
	if is_instance_valid(pickup_screwdriver):
		_set_subtree_enabled(pickup_screwdriver, post_wake and not _has_screwdriver)
	if is_instance_valid(night_well_light):
		night_well_light.visible = not post_wake
	if is_instance_valid(hallway_light) and post_wake:
		hallway_light.visible = false
	_sync_chessboard_state(post_wake)


func _show_status_toast(text: String, duration_s: float = 2.6) -> void:
	if text.is_empty():
		return
	if is_instance_valid(_status_toast_label) and is_instance_valid(_status_toast_panel):
		_status_toast_label.text = text
		_status_toast_panel.modulate.a = 1.0
		_status_toast_panel.visible = true
		_status_toast_t = maxf(0.8, duration_s)


func _show_subtitle(caption_id: String, text: String, speaker: String = "") -> void:
	if text.is_empty():
		return
	# Never overwrite active bottom VO narrator subtitles with transient non-narrator system status lines
	var vo_busy := is_instance_valid(_narrator) and _narrator.has_method("is_vo_playing") and bool(_narrator.call("is_vo_playing"))
	if vo_busy and speaker.is_empty():
		_show_status_toast(text)
		return
	var presenter: Node = dialogue_presenter if is_instance_valid(dialogue_presenter) else (runtime.dialogue if is_instance_valid(runtime) else null)
	if not is_instance_valid(presenter):
		return
	var caps: Variant = presenter.get("captions")
	if caps != null and is_instance_valid(caps) and caps.has_method("post"):
		if caps.has_method("clear"):
			caps.call("clear")
		caps.call("post", caption_id, speaker, text)
	elif presenter.has_method("say"):
		presenter.call("say", caption_id, speaker, text, "resident")


func _set_pickup_node_active(node: Node3D, active: bool) -> void:
	if not is_instance_valid(node):
		return
	_set_subtree_enabled(node, active)
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.name == "Interactable" or cur.has_method("get_prompt_text"):
			cur.set("enabled", active)
		for child in cur.get_children():
			stack.append(child)


func _persist_campaign_inventory() -> void:
	if not is_instance_valid(_inventory) or not _inventory.has_method("serialize_state"):
		return
	var store := INVENTORY_PERSISTENCE_SCRIPT.new()
	var serialized: Variant = _inventory.call("serialize_state")
	if serialized is Dictionary:
		store.player_state = serialized as Dictionary
	store.save_to_file(CAMPAIGN_CARRYOVER_INV_PATH)


func _reset_inventory_and_pickups() -> void:
	if is_instance_valid(_inventory):
		if _inventory.has_method("clear_all"):
			_inventory.call("clear_all")
		elif _inventory.has_method("clear"):
			_inventory.call("clear")
	# Level 1 scarcity: start strictly with Right Hand, Left Hand, and 1x2 Pocket (zero bags/straps in 1-1).
	# Chess knight stays hidden/disabled until the post-wake chess endgame is won.
	_set_pickup_node_active(pickup_newspaper, true)
	_set_pickup_node_active(pickup_chess_knight, false)
	if is_instance_valid(_inventory_hud) and _inventory_hud.has_method("set_menu_open"):
		_inventory_hud.call("set_menu_open", false)
	_restock_bedroom_world_containers()


func _try_pickup_item(item: Dictionary, prop_node: Node3D, sfx_pitch: float = 1.35) -> bool:
	if not is_instance_valid(_inventory):
		_init_inventory_system()
	var added_slot: StringName = &""
	if is_instance_valid(_inventory) and _inventory.has_method("add_item"):
		var res: Variant = _inventory.call("add_item", item)
		if res is StringName:
			added_slot = res
		elif res is String:
			added_slot = StringName(res)
		elif res is bool and res:
			added_slot = &"ok"
	if added_slot == &"":
		_show_subtitle("inventory_full", "双手和裤兜都满了")
		_play_2d_sfx("sfx_switch_off", -8.0, 0.85)
		return false
	_set_pickup_node_active(prop_node, false)
	_play_2d_sfx("sfx_switch_on", -6.5, sfx_pitch)
	if is_instance_valid(player):
		player.trigger_controller_action(&"interact")
	if is_instance_valid(runtime):
		runtime.refresh_interactions()
	return true


func reset_testbed() -> void:
	_reset_to_post_wake()
	if is_instance_valid(runtime):
		runtime.refresh_interactions()


func _init_bedroom_world_containers() -> void:
	var drawer_mesh := _find_node("Dresser_Drawer1", "Props/WestDresser/Dresser_Drawer1") as Node3D
	if is_instance_valid(drawer_mesh) and not is_instance_valid(_dresser_drawer_container):
		var wc := _instantiate_optional_controller(WORLD_CONTAINER_SCRIPT_PATH, "DresserDrawerWorldContainer")
		if is_instance_valid(wc):
			wc.name = "DresserDrawerWorldContainer"
			drawer_mesh.add_child(wc)
			wc.call("configure", &"room302_dresser_drawer", &"drawer", "drawer_medium", "衣柜抽屉")
			wc.set("lid_or_drawer_node", drawer_mesh)
			_dresser_drawer_container = wc
			_attach_world_container_interactable(drawer_mesh, "open_dresser_drawer", "衣柜抽屉", "Dresser Drawer", "翻看抽屉", "Search Drawer", Vector3(0.24, 0.12, 0.0))

	_restock_bedroom_world_containers()


func _attach_world_container_interactable(parent_node: Node3D, action_id: String, title_zh: String, title_en: String, verb_zh: String, verb_en: String, offset: Vector3) -> void:
	if parent_node.get_node_or_null("Interactable") != null:
		return
	var inter := ACADEMY_INTERACTABLE_SCRIPT.new()
	inter.name = "Interactable"
	inter.position = offset
	inter.set("interactable_id", action_id)
	inter.set("title_zh", title_zh)
	inter.set("title_en", title_en)
	inter.set("verb_zh", verb_zh)
	inter.set("verb_en", verb_en)
	inter.set("action_id", action_id)
	inter.set("dist_selected", 1.8)
	inter.set("dist_activatable", 2.6)
	inter.set("dist_potential", 4.0)
	parent_node.add_child(inter)


func _restock_bedroom_world_containers() -> void:
	if is_instance_valid(_dresser_drawer_container):
		var c1: Variant = _dresser_drawer_container.call("get_container")
		if c1 != null:
			c1.call("clear")
		_dresser_drawer_container.call("add_item", {"id": "brass_key", "name": "黄铜钥匙", "grid_size": Vector2i(1, 1)})
		_dresser_drawer_container.call("add_item", {"id": "torch", "name": "手电筒", "grid_size": Vector2i(1, 2)})


func _open_level_world_container(wc: Node) -> void:
	if not is_instance_valid(wc) or not is_instance_valid(_inventory):
		return
	wc.call("open_for_inventory", _inventory)
	_play_2d_sfx("sfx_switch_on", -7.0, 0.92)
	if is_instance_valid(player):
		player.trigger_controller_action(&"interact")


func get_chess_controller() -> Node:
	return _chess_controller


func open_chess_endgame() -> void:
	if not is_instance_valid(chessboard_node) or not chessboard_node.visible:
		return
	var ctrl := _ensure_chess_controller()
	if not is_instance_valid(ctrl):
		_show_subtitle("inspect_chessboard", "棋盘上摆着一盘白方将死的残局——唯独黑马的位置透着古怪。")
		_play_2d_sfx("sfx_switch_on", -10.0, 1.25)
		if is_instance_valid(player):
			player.trigger_controller_action(&"interact")
		return
	if _is_chess_minigame_active():
		return
	_set_chess_focus(true)
	var opened := false
	for open_method in ["enter_game", "open", "start", "activate", "begin"]:
		if ctrl.has_method(open_method):
			opened = _call_chess_method_flex(ctrl, open_method)
			break
	if not opened or (ctrl.has_method("is_active") and not bool(ctrl.call("is_active"))):
		_set_chess_focus(false)


func _is_chess_minigame_active() -> bool:
	if is_instance_valid(_chess_controller) and _chess_controller.has_method("is_active"):
		return bool(_chess_controller.call("is_active"))
	return false


func _ensure_chess_controller() -> Node:
	if is_instance_valid(_chess_controller):
		return _chess_controller
	_chess_controller = _instantiate_optional_controller(CHESS_MINIGAME_SCRIPT_PATH, "ChessboardMiniGameController")
	if not is_instance_valid(_chess_controller):
		return null
	if _chess_controller.get_parent() == null:
		_chess_controller.name = "ChessboardMiniGameController"
		add_child(_chess_controller)
	if _chess_controller.has_signal("endgame_won") and not _chess_controller.is_connected("endgame_won", _on_chess_endgame_won):
		_chess_controller.connect("endgame_won", _on_chess_endgame_won)
	for close_sig in ["endgame_exited", "closed", "endgame_closed", "minigame_closed", "exited", "cancelled"]:
		if _chess_controller.has_signal(close_sig) and not _chess_controller.is_connected(close_sig, _on_chess_minigame_closed):
			_chess_controller.connect(close_sig, _on_chess_minigame_closed)
	if _chess_controller.has_method("setup"):
		var pcam := player.camera if is_instance_valid(player) else super.get_level_camera()
		_chess_controller.call("setup", chessboard_node, pcam, self)
	return _chess_controller


func _resolve_chess_arg(arg_info: Dictionary) -> Variant:
	var arg_name := String(arg_info.get("name", "")).to_lower()
	var arg_class := String(arg_info.get("class_name", ""))
	if arg_class == "Camera3D" or "cam" in arg_name:
		return player.camera if is_instance_valid(player) else super.get_level_camera()
	if "board" in arg_name or "chess" in arg_name:
		return chessboard_node
	if "knight" in arg_name:
		return pickup_chess_knight
	if "player" in arg_name:
		return player
	if "inventory" in arg_name or "inv" in arg_name:
		return _inventory
	if "ui" in arg_name or "layer" in arg_name or arg_class == "CanvasLayer":
		return ui_layer
	if "level" in arg_name or "host" in arg_name or "owner" in arg_name:
		return self
	if "root" in arg_name:
		return root
	return null


func _call_chess_method_flex(ctrl: Node, method_name: String) -> bool:
	if not is_instance_valid(ctrl) or not ctrl.has_method(method_name):
		return false
	for m in ctrl.get_method_list():
		if String(m.get("name", "")) != method_name:
			continue
		var all_args: Array = m.get("args", [])
		var default_args: Array = m.get("default_args", [])
		var required_count := all_args.size() - default_args.size()
		var call_args: Array = []
		for i in range(all_args.size()):
			var val: Variant = _resolve_chess_arg(all_args[i] as Dictionary)
			if val == null and i >= required_count:
				break
			call_args.append(val)
		ctrl.callv(method_name, call_args)
		return true
	ctrl.call(method_name)
	return true


func _set_chess_focus(active: bool) -> void:
	if active == _chess_focus_active:
		return
	_chess_focus_active = active
	if active:
		if is_instance_valid(_inventory_hud) and _inventory_hud.has_method("set_menu_open"):
			_inventory_hud.call("set_menu_open", false)
		_set_player_control_and_prompts(false)
	else:
		var interactive_phase := _phase in [Phase.PRE_SLEEP_EXPLORE, Phase.POST_WAKE, Phase.IN_CORRIDOR]
		if interactive_phase:
			_set_player_control_and_prompts(true)
			if is_instance_valid(player) and is_instance_valid(player.camera):
				player.camera.current = true
			_sync_chessboard_state(_phase >= Phase.POST_WAKE)
			if is_instance_valid(runtime):
				runtime.refresh_interactions()


func _sync_chessboard_state(post_wake: bool) -> void:
	if is_instance_valid(chessboard_node):
		_set_subtree_enabled(chessboard_node, post_wake)
	if is_instance_valid(chessboard_interactable):
		chessboard_interactable.set("enabled", post_wake and not _chess_endgame_won and not _is_chess_minigame_active())
	var show_knight_pickup := post_wake and _chess_endgame_won and not _chess_knight_collected
	_set_pickup_node_active(pickup_chess_knight, show_knight_pickup)


func _on_chess_endgame_won(_arg0: Variant = null, _arg1: Variant = null) -> void:
	if _chess_endgame_won:
		return
	_chess_endgame_won = true
	if not is_instance_valid(_inventory):
		_init_inventory_system()
	var added_slot: StringName = &""
	if is_instance_valid(_inventory) and _inventory.has_method("add_item"):
		var res: Variant = _inventory.call("add_item", BLACK_KNIGHT_ITEM.duplicate(true))
		if res is StringName:
			added_slot = res
		elif res is String:
			added_slot = StringName(res)
		elif res is bool and res:
			added_slot = &"ok"
	if added_slot != &"":
		_chess_knight_collected = true
		_set_pickup_node_active(pickup_chess_knight, false)
	else:
		_chess_knight_collected = false
		_set_pickup_node_active(pickup_chess_knight, true)
	if is_instance_valid(chessboard_interactable):
		chessboard_interactable.set("enabled", false)
	_play_2d_sfx("sfx_switch_on", -5.0, 1.38)
	_show_subtitle("chess_endgame_won", "将死。黑马从棋盘上松脱了下来。")
	if not _is_chess_minigame_active():
		_set_chess_focus(false)
	if is_instance_valid(runtime):
		runtime.refresh_interactions()


func _on_chess_minigame_closed(_arg0: Variant = null, _arg1: Variant = null) -> void:
	_set_chess_focus(false)
	_sync_chessboard_state(_phase >= Phase.POST_WAKE)
	if is_instance_valid(runtime):
		runtime.refresh_interactions()


func get_astg_definition() -> Dictionary:
	var Astg := preload("res://framework/level/LevelAstgNode.gd")
	return {
		"level_id": "1-1",
		"title": "卧房与悬空廊（醒后接管·螺孔通风口·天窗光照定型）",
		"start_region": "R_BEDROOM_WAKE",
		"goal_region": "R_EXIT_ALCOVE",
		"initial_flags": {
			"has_screwdriver": false,
			"vent_open": false,
			"shaper_powered": false,
			"bridge_solidified": false,
			"clutter_cleared": false,
			"debris_dissolved": false,
			"counterweight_released": false,
			"exit_open": false,
		},
		"goal_flags": {"exit_open": true},
		"max_sprint_speed_mps": 3.20,
		"mandatory_scripted_duration_s": 14.5,
		"pacing_scale_time_s": 435.0,
		"regions": [
			Astg.make_region("R_BEDROOM_WAKE", "卧房醒来区", Vector3(-0.35, 0.02, 1.45), 0.0, "hub", 4.5),
			Astg.make_region("R_VENT_DUCT", "封闭通风管道", Vector3(-4.20, 1.85, 0.0), 1.85, "vertical_shaft", 2.2),
			Astg.make_region("R_CORR_EAST", "悬空廊东段", Vector3(-6.80, 0.02, 0.0), 0.0, "hub", 3.8),
			Astg.make_region("R_SOUTH_PIT", "南侧维修坑(-2m)", Vector3(-9.85, -2.0, 7.30), -2.0, "vertical_shaft", 3.4),
			Astg.make_region("R_CLERESTORY", "北侧天窗定型台(+4m)", Vector3(-9.80, 4.0, 0.0), 4.0, "persistent_medium", 2.8),
			Astg.make_region("R_CORR_WEST", "定型光桥西岸", Vector3(-13.20, 0.02, 0.0), 0.0, "morphing_arch", 3.5),
			Astg.make_region("R_EXIT_ALCOVE", "第二关过渡玄关", Vector3(-18.0, 0.02, 0.0), 0.0, "exit", 4.0),
		],
		"interactables": [
			Astg.make_interactable("pickup_screwdriver", "拾取一字螺丝刀", "R_BEDROOM_WAKE", {}, {"has_screwdriver": true}, 3.0, {"causal_target_region": "R_VENT_DUCT", "has_visual_conduit": true}),
			Astg.make_interactable("unscrew_vent_grille", "用螺丝刀卸下通风口4颗螺孔", "R_BEDROOM_WAKE", {"has_screwdriver": true}, {"vent_open": true}, 6.5, {"causal_target_region": "R_VENT_DUCT", "has_visual_conduit": true}),
			Astg.make_interactable("pickup_newspaper", "翻阅旧报纸（干扰项）", "R_BEDROOM_WAKE", {}, {"read_news": true}, 2.0, {"is_critical": false, "is_distractor": true}),
			Astg.make_interactable("charge_light_shaper", "南坑启动光锚储能电容", "R_SOUTH_PIT", {}, {"shaper_powered": true}, 5.0, {"causal_target_region": "R_CLERESTORY", "has_visual_conduit": true}),
			Astg.make_interactable("engage_light_shaper", "天窗启动光照定型投射", "R_CLERESTORY", {"shaper_powered": true}, {"bridge_solidified": true}, 6.0, {"causal_target_region": "R_CORR_WEST", "has_visual_conduit": true}),
			Astg.make_interactable("clear_clutter", "推开挡路木箱", "R_CORR_EAST", {}, {"clutter_cleared": true}, 4.0, {"causal_target_region": "R_CORR_EAST", "has_visual_conduit": true}),
			Astg.make_interactable("darkness_shift", "拉闸熄灯消融废墟墙（光桥定型保持）", "R_CORR_EAST", {"bridge_solidified": true, "clutter_cleared": true}, {"debris_dissolved": true}, 5.5, {"causal_target_region": "R_CORR_WEST", "has_visual_conduit": true}),
			Astg.make_interactable("activate_exit_counterweight", "释放出口配重闸门", "R_CORR_WEST", {"debris_dissolved": true}, {"counterweight_released": true}, 4.5, {"causal_target_region": "R_EXIT_ALCOVE", "has_visual_conduit": true}),
			Astg.make_interactable("open_exit", "开启出口门", "R_CORR_WEST", {"counterweight_released": true}, {"exit_open": true}, 3.5, {"causal_target_region": "R_EXIT_ALCOVE", "has_visual_conduit": true}),
		],
		"edges": [
			Astg.make_edge("R_BEDROOM_WAKE", "R_VENT_DUCT", 4.5, {"vent_open": true}, {"vertical_delta_m": 1.85, "forced_traversal_s": 4.0}),
			Astg.make_edge("R_VENT_DUCT", "R_CORR_EAST", 3.2, {}, {"bidirectional": false, "vertical_delta_m": -1.85, "forced_traversal_s": 2.0}),
			Astg.make_edge("R_CORR_EAST", "R_SOUTH_PIT", 11.5, {}, {"vertical_delta_m": -2.0, "forced_traversal_s": 3.0}),
			Astg.make_edge("R_CORR_EAST", "R_CLERESTORY", 18.0, {}, {"vertical_delta_m": 4.0, "forced_traversal_s": 4.5}),
			Astg.make_edge("R_CORR_EAST", "R_CORR_WEST", 6.4, {"bridge_solidified": true, "debris_dissolved": true}, {"gap_m": 3.0, "forced_traversal_s": 2.0}),
			Astg.make_edge("R_CORR_WEST", "R_EXIT_ALCOVE", 4.8, {"exit_open": true}, {"forced_traversal_s": 2.5}),
		],
	}

extends AcademyLevelBase
class_name CommissaryBlackoutLevel
## Level 3 Whitebox (`levels/sandbox/test_commissary_blackout/test_commissary_blackout.tscn`, Round 2).
## Improvements:
## - Spawn oriented toward Shelter doorway + Ration #1 so exit landmark is clear on Frame 1.
## - Consistent EnvVol_Lit exposure + readable dark-zone ambient floor (no pure-black silhouette occlusion).
## - ShelterLatch placed on North interior wall so sealing door is clearly visible in camera frame.
## - Tighter blackout cascade + Emergency Delay Switch on natural return doorway.

const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")

const FOOD_REQUIRED := 4
const Z3_DARK_SHIFT_SECONDS := 1.15
const FLICKER_TELEGRAPH := 2.0
const DARK_CRUSH_GRACE := 2.5

const T_Z4_FLICKER := 0.0
const T_Z3_FLICKER := 6.5
const T_Z2_FLICKER := 12.5
const T_Z1_FLICKER := 19.0

var root: Node3D
var player: ShoulderPlayer3D
var world_env: WorldEnvironment

var shelter_light: OmniLight3D
var z1_light: OmniLight3D
var z2_light: OmniLight3D
var z3_light: OmniLight3D
var z4_light: OmniLight3D

var env_z1_dark: LocalEnvVol
var env_z2_dark: LocalEnvVol
var env_z3_dark: LocalEnvVol
var env_z4_dark: LocalEnvVol

var shelter_door_sealed: Node3D
var z3_dark_wall: Node3D
var z2_collapse_floor: Node3D
var z4_collapse_floor: Node3D
var z2_movable_clutter: Node3D
var z2_clutter_interact: Node
var shelter_seal_interact: Node
var delay_switch_interact: Node
var z3_switch_interact: Node

var ration_nodes: Dictionary = {}
var ration_interacts: Dictionary = {}
var shelter_pip_mats: Array[StandardMaterial3D] = []
var shelter_beacon_mat: StandardMaterial3D
var delay_ind_mat: StandardMaterial3D
var z3_sw_ind_mat: StandardMaterial3D

var food_count := 0
var collected_rations: Dictionary = {}
var z2_clutter_cleared := false
var z2_clutter_t := 0.0
var z3_light_on := true
var z3_dark_t := 0.0
var z3_wall_dissolved := false

var blackout_active := false
var blackout_t := 0.0
var delay_used := false
var delay_bonus := 0.0

var z4_black := false
var z3_black := false
var z2_black := false
var z1_black := false
var dark_exposure_t := 0.0

var victory := false
var death_count := 0
var _pulse_t := 0.0

var _hud_panel: PanelContainer
var _hud_label: Label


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
		"blackout_active": blackout_active,
		"blackout_t": blackout_t,
		"delay_used": delay_used,
		"z3_wall_dissolved": z3_wall_dissolved,
		"zones_black": {"z1": z1_black, "z2": z2_black, "z3": z3_black, "z4": z4_black},
		"dark_exposure_t": dark_exposure_t,
		"death_count": death_count,
		"victory": victory,
	}


func _on_level_ready() -> void:
	set_meta("disable_whitebox_studio_lights", true)
	_setup.call_deferred()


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

	env_z1_dark = root.get_node_or_null("EnvironmentVolumes/EnvVol_Z1Dark") as LocalEnvVol
	env_z2_dark = root.get_node_or_null("EnvironmentVolumes/EnvVol_Z2Dark") as LocalEnvVol
	env_z3_dark = root.get_node_or_null("EnvironmentVolumes/EnvVol_Z3Dark") as LocalEnvVol
	env_z4_dark = root.get_node_or_null("EnvironmentVolumes/EnvVol_Z4Dark") as LocalEnvVol

	shelter_door_sealed = root.get_node_or_null("DynamicState/ShelterDoorSealed") as Node3D
	z3_dark_wall = root.get_node_or_null("DynamicState/Zone3_DarkWall") as Node3D
	z2_collapse_floor = root.get_node_or_null("DynamicState/Zone2_CollapseFloor") as Node3D
	z4_collapse_floor = root.get_node_or_null("DynamicState/Zone4_CollapseFloor") as Node3D
	z2_movable_clutter = root.get_node_or_null("DynamicState/Zone2_MovableClutter") as Node3D
	if is_instance_valid(z2_movable_clutter):
		z2_clutter_interact = z2_movable_clutter.get_node_or_null("Crate/Interactable")

	shelter_seal_interact = root.get_node_or_null("Props/ShelterLatch/Plate/Interactable")
	delay_switch_interact = root.get_node_or_null("Props/DelaySwitch/Plate/Interactable")
	z3_switch_interact = root.get_node_or_null("Props/Zone3Switch/Plate/Interactable")

	delay_ind_mat = _dup_mat(root.get_node_or_null("Props/DelaySwitch/Indicator") as MeshInstance3D)
	z3_sw_ind_mat = _dup_mat(root.get_node_or_null("Props/Zone3Switch/Indicator") as MeshInstance3D)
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

	_build_hud()
	WhiteboxRender.apply_to_scene(root)

	if is_instance_valid(runtime) and is_instance_valid(runtime.interactions):
		runtime.interactions.add_scan_root(root)

	_reset_cycle_state(false)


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
	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 15)
	_hud_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	_hud_panel.add_child(_hud_label)
	ui_layer.add_child(_hud_panel)


func _update_hud() -> void:
	if not is_instance_valid(_hud_label):
		return
	var pips := ""
	for i in range(FOOD_REQUIRED):
		pips += "●" if i < food_count else "○"
	var tail := ""
	if victory:
		tail = "  |  SHELTER SEALED (SAFE)"
	elif blackout_active:
		var rem_z1 := maxf(0.0, (T_Z1_FLICKER + delay_bonus + FLICKER_TELEGRAPH) - blackout_t)
		tail = "  |  停电潮推进! 撤回西侧庇护所 (%.1fs)" % rem_z1
	_hud_label.text = "配给: %s (%d/%d)%s" % [pips, food_count, FOOD_REQUIRED, tail]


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
	z2_clutter_cleared = false
	z2_clutter_t = 0.0
	if is_instance_valid(z2_movable_clutter):
		z2_movable_clutter.position = Vector3.ZERO
	if is_instance_valid(z2_clutter_interact):
		z2_clutter_interact.set("enabled", true)

	z3_light_on = true
	z3_dark_t = 0.0
	z3_wall_dissolved = false

	blackout_active = false
	blackout_t = 0.0
	delay_used = false
	delay_bonus = 0.0

	z4_black = false
	z3_black = false
	z2_black = false
	z1_black = false
	dark_exposure_t = 0.0

	_set_subtree_enabled(shelter_door_sealed, false)
	_set_subtree_enabled(z3_dark_wall, true)
	_set_subtree_enabled(z2_collapse_floor, true)
	_set_subtree_enabled(z4_collapse_floor, true)

	for key in ration_nodes:
		_set_subtree_enabled(ration_nodes[key], true)
		if ration_interacts.has(key):
			ration_interacts[key].set("enabled", true)

	if is_instance_valid(shelter_seal_interact):
		shelter_seal_interact.set("enabled", false)
	if is_instance_valid(delay_switch_interact):
		delay_switch_interact.set("enabled", true)
	if is_instance_valid(z3_switch_interact):
		z3_switch_interact.set("enabled", true)

	_restore_zone_lights()
	_refresh_shelter_pips()
	_update_hud()

	# Spawn facing North-West so Shelter doorway + 4 pips + Ration #1 are all visible on Frame 1
	if is_instance_valid(player):
		player.spawn_at(Vector3(1.40, 0.02, 1.50), deg_to_rad(52.0))
		if is_instance_valid(world_env):
			LocalEnvVol.apply_at(get_tree(), world_env, player.global_position + Vector3.UP * 1.2, 0.0)
	if is_instance_valid(runtime):
		runtime.refresh_interactions()


func _restore_zone_lights() -> void:
	for l in [shelter_light, z1_light, z2_light, z3_light, z4_light]:
		if is_instance_valid(l):
			l.visible = true
	if is_instance_valid(z1_light):
		z1_light.light_energy = 1.15
	if is_instance_valid(z2_light):
		z2_light.light_energy = 1.10
	if is_instance_valid(z3_light):
		z3_light.light_energy = 1.05
	if is_instance_valid(z4_light):
		z4_light.light_energy = 1.05
	for ev in [env_z1_dark, env_z2_dark, env_z3_dark, env_z4_dark]:
		if is_instance_valid(ev):
			ev.active = false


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
		z2_movable_clutter.position = Vector3(0.0, 0.0, 1.85 * e)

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
			z3_sw_ind_mat.emission = Color(0.35, 0.78, 0.90)
			z3_sw_ind_mat.emission_energy_multiplier = 1.0

	if is_instance_valid(delay_ind_mat):
		if delay_used:
			delay_ind_mat.emission = Color(0.25, 0.95, 0.60)
			delay_ind_mat.emission_energy_multiplier = 1.8
		elif blackout_active:
			delay_ind_mat.emission = Color(1.0, 0.68, 0.16)
			delay_ind_mat.emission_energy_multiplier = 1.4 + 1.2 * absf(sin(_pulse_t * 8.0))
		else:
			delay_ind_mat.emission = Color(0.35, 0.55, 0.72)
			delay_ind_mat.emission_energy_multiplier = 0.7

	if victory:
		return

	if blackout_active:
		blackout_t += delta
		_update_zone_blackout(4, T_Z4_FLICKER, z4_light, env_z4_dark, z4_collapse_floor)
		_update_zone_blackout(3, T_Z3_FLICKER, z3_light, env_z3_dark, null)
		_update_zone_blackout(2, T_Z2_FLICKER + delay_bonus, z2_light, env_z2_dark, z2_collapse_floor)
		_update_zone_blackout(1, T_Z1_FLICKER + delay_bonus, z1_light, env_z1_dark, null)
		_update_hud()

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


func _update_zone_blackout(z_idx: int, t_start: float, light: OmniLight3D, dark_vol: LocalEnvVol, collapse_floor: Node3D) -> void:
	if blackout_t < t_start:
		return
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
			if food_count >= FOOD_REQUIRED and not blackout_active:
				blackout_active = true
				blackout_t = 0.0
				if is_instance_valid(shelter_seal_interact):
					shelter_seal_interact.set("enabled", true)
			_update_hud()
			if is_instance_valid(player):
				player.trigger_controller_action(&"interact")
			if is_instance_valid(runtime):
				runtime.refresh_interactions()
		return

	match action_id:
		"clear_z2_clutter":
			if not z2_clutter_cleared:
				z2_clutter_cleared = true
				z2_clutter_t = 0.0
				if is_instance_valid(z2_clutter_interact):
					z2_clutter_interact.set("enabled", false)
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"toggle_z3_light":
			if not z3_black:
				z3_light_on = not z3_light_on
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
				delay_bonus = 5.0
				if is_instance_valid(delay_switch_interact):
					delay_switch_interact.set("enabled", false)
				if is_instance_valid(player):
					player.trigger_controller_action(&"interact")
				if is_instance_valid(runtime):
					runtime.refresh_interactions()
		"seal_shelter":
			if food_count >= FOOD_REQUIRED and is_instance_valid(player) and player.global_position.x < -2.1:
				victory = true
				_set_subtree_enabled(shelter_door_sealed, true)
				if is_instance_valid(shelter_seal_interact):
					shelter_seal_interact.set("enabled", false)
				# Turn character & camera to face the closing Shelter blast door (East, x=-2.1, z=0)
				var to_door := Vector3(-2.10, 0.0, 0.0) - player.global_position
				var door_yaw := atan2(-to_door.x, -to_door.z)
				player.yaw = door_yaw
				player.body_yaw = door_yaw
				player.ai_has_look_yaw = true
				player.ai_look_yaw = door_yaw
				_update_hud()
				player.trigger_controller_action(&"interact")
				if is_instance_valid(runtime):
					runtime.refresh_interactions()

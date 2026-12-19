extends "res://interactables/InteractableTest.gd"
## F6-runnable Wave 4 Dream-City & Ecology Sandbox Showcase Hall.
## Integrates all 5 Wave 4 pillars into interconnected whitebox zones:
##   Zone 1: Press & Lamp Verification Kiosk (BroadsheetStack + DeskLamp + NewspaperInspectionBridge)
##   Zone 2: Unified Physics & Counterweight Lab (PhysicalObjectProfile + PhysicsCalculator)
##   Zone 3: Long Puzzle Re-enactment + Structural Mutation Chamber (ParityReenactmentScenario + F5 reset)
##   Zone 4: Rain World Ecology Terrarium (EcologyWorldState + PaperMoth / PipeCrawler / LanternSlug)
##   Zone 5: Wabi-Sabi Dream-City Terrace (DreamCityAtmosphere + 1/2/3 live preset switcher)

const DirectoryScript := preload("res://levels/sandbox/test_wave4_showcase/ShowcaseDirectory.gd")

const BroadsheetStackScript := preload("res://interactables/newspaper/broadsheet_stack/BroadsheetStack.gd")
const DeskLampScript := preload("res://interactables/lighting/desk_lamp/DeskLamp.gd")
const InspectionBridgeScript := preload("res://framework/ui/NewspaperInspectionBridge.gd")
const ReaderOverlayScript := preload("res://framework/ui/NewspaperReaderOverlay.gd")
const ArchiveLoaderScript := preload("res://framework/documents/NewspaperArchiveLoader.gd")
const SessionStateScript := preload("res://framework/documents/NewspaperSessionState.gd")

const ProfileScript := preload("res://framework/physics/PhysicalObjectProfile.gd")
const CalculatorScript := preload("res://framework/physics/PhysicsCalculator.gd")
const StrengthScript := preload("res://framework/physics/CharacterStrengthProfile.gd")
const PRESET_PAPER_BUNDLE: Resource = preload("res://framework/physics/presets/paper_bundle.tres")
const PRESET_OAK_DESK: Resource = preload("res://framework/physics/presets/oak_desk.tres")
const PRESET_IRON_HANDCART: Resource = preload("res://framework/physics/presets/iron_handcart.tres")

const ParityScenarioScript := preload("res://gameplay/puzzle/ParityReenactmentScenario.gd")

const EcologyWorldScript := preload("res://framework/ecology/EcologyWorldState.gd")
const PaperMothScene := preload("res://gameplay/creatures/paper_moth/PaperMoth.tscn")
const PipeCrawlerScene := preload("res://gameplay/creatures/pipe_crawler/PipeCrawler.tscn")
const LanternSlugScene := preload("res://gameplay/creatures/lantern_slug/LanternSlug.tscn")

const AtmosphereScript := preload("res://framework/rendering/wabi_sabi/DreamCityAtmosphere.gd")
const WabiSabiPresetScript := preload("res://framework/rendering/wabi_sabi/WabiSabiPreset.gd")
const PRESET_DUSK_RAIN: Resource = preload("res://framework/rendering/wabi_sabi/presets/DuskRainMist.tres")
const PRESET_MORNING_STEAM: Resource = preload("res://framework/rendering/wabi_sabi/presets/MorningSteamHaze.tres")
const PRESET_LANTERN_NIGHT: Resource = preload("res://framework/rendering/wabi_sabi/presets/LanternNightInk.tres")

const ZONE_SPAWNS := {
	0: {"pos": Vector3(0.0, 0.02, 7.2), "yaw": 0.0},
	1: {"pos": Vector3(-16.0, 0.02, 1.4), "yaw": 0.0},
	2: {"pos": Vector3(-8.0, 0.02, 1.4), "yaw": 0.0},
	3: {"pos": Vector3(0.0, 0.02, 1.8), "yaw": 0.0},
	4: {"pos": Vector3(8.0, 0.02, 1.8), "yaw": 0.0},
	5: {"pos": Vector3(16.0, 0.02, 1.8), "yaw": 0.0},
}

const ATMOSPHERE_PRESETS := [
	{"key": "1", "id": &"dusk_rain_mist", "label": "DuskRainMist", "res": PRESET_DUSK_RAIN},
	{"key": "2", "id": &"morning_steam_haze", "label": "MorningSteamHaze", "res": PRESET_MORNING_STEAM},
	{"key": "3", "id": &"lantern_night_ink", "label": "LanternNightInk", "res": PRESET_LANTERN_NIGHT},
]

@onready var _world_env: WorldEnvironment = $WorldEnvironment
@onready var _zone1_lamp: DeskLampScript = $Zone1PressKiosk/DeskLamp
@onready var _zone1_stack: BroadsheetStackScript = $Zone1PressKiosk/BroadsheetStack

var _directory: CanvasLayer
var _current_zone: int = 0

# Zone 1: Press & Lamp
var _reader: Node
var _bridge: Node
var _session_state: SessionStateScript

# Zone 2: Physics Lab
var _physics_profiles: Array[ProfileScript] = []
var _physics_names: PackedStringArray = PackedStringArray(["纸捆 (paper_bundle)", "橡木桌 (oak_desk)", "铁手推车 (iron_handcart)"])
var _physics_bodies: Array[RigidBody3D] = []
var _physics_selected_index: int = 0
var _physics_readout: Dictionary = {}
var _physics_label3d: Label3D

# Zone 3: Long Puzzle Re-enactment
var _parity_scenario: ParityScenarioScript
var _zone3_label3d: Label3D

# Zone 4: Ecology Terrarium
var _ecology_world: EcologyWorldScript
var _moth: Node3D
var _crawler: Node3D
var _slug: Node3D
var _ecology_light_key: StringName = &""
var _ecology_light_active: bool = false
var _ecology_light_node: OmniLight3D
var _ecology_bait_node: Node3D
var _ecology_bait_key: StringName = &""
var _ecology_last_event: String = "静息观察"
var _zone4_label3d: Label3D

# Zone 5: Wabi-Sabi Terrace
var _terrace_materials: Array[ShaderMaterial] = []
var _active_preset_index: int = 0
var _active_atmosphere_report: Dictionary = {}
var _zone5_label3d: Label3D


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_wave4_showcase",
		"title": "Wave 4 幻梦之城与生态演示厅",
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


func _on_level_ready() -> void:
	_directory = DirectoryScript.new()
	_directory.name = "ShowcaseDirectory"
	_directory.travel_zone.connect(travel_to_zone)
	_directory.reset_zone_requested.connect(reset_current_zone)
	add_child(_directory)

	_setup_zone1_press_kiosk()
	_setup_zone2_physics_lab()
	_setup_zone3_parity_chamber()
	_setup_zone4_ecology_terrarium()
	_setup_zone5_wabi_sabi_terrace()

	travel_to_zone(0)
	_update_hud()


func _exit_tree() -> void:
	if is_instance_valid(_bridge) and _bridge.has_method("close_active"):
		_bridge.call("close_active")
	if is_instance_valid(_directory) and _directory.has_method("close"):
		_directory.call("close")
	if is_instance_valid(_ecology_world):
		if _ecology_light_key != &"":
			_ecology_world.unregister_light(_ecology_light_key)
			_ecology_light_key = &""
		if _ecology_bait_key != &"":
			_ecology_world.unregister_food(_ecology_bait_key)
			_ecology_bait_key = &""
	super._exit_tree()


# ── Zone 1: Press & Lamp Verification Kiosk ──────────────────────────────────

func _setup_zone1_press_kiosk() -> void:
	_session_state = SessionStateScript.new()

	_reader = ReaderOverlayScript.new()
	_reader.name = "NewspaperReaderOverlay"
	add_child(_reader)

	_bridge = InspectionBridgeScript.new()
	_bridge.name = "NewspaperInspectionBridge"
	add_child(_bridge)
	_bridge.bind(_reader, get_inventory(), _session_state, null)
	_bridge.inspection_started.connect(_on_zone1_bridge_changed.unbind(3))
	_bridge.inspection_closed.connect(_on_zone1_bridge_changed.unbind(3))
	_bridge.issue_taken.connect(_on_zone1_bridge_changed.unbind(2))
	_bridge.issue_lamp_verified.connect(_on_zone1_bridge_changed.unbind(3))

	if is_instance_valid(_zone1_lamp):
		_zone1_lamp.configure_interactable("toggle_desk_lamp", _zone1_lamp.title_key, _zone1_lamp.verb_key, "desk_lamp", true, Vector3(0.0, 0.28, 0.0))
		_zone1_lamp.lit_targets_changed.connect(_on_zone1_bridge_changed.unbind(1))
		_zone1_lamp.force_rescan()

	_add_zone_sign($Zone1PressKiosk, Vector3(0.0, 2.75, -2.2), "Z1 报刊与明灯核验亭\n[E] 开关台灯 / 翻阅大报叠 (Rule I-03)")


func _on_zone1_bridge_changed() -> void:
	_update_hud()


func toggle_zone1_lamp() -> bool:
	if not is_instance_valid(_zone1_lamp):
		return false
	_zone1_lamp.toggle()
	_zone1_lamp.force_rescan()
	_update_hud()
	return _zone1_lamp.is_on


func inspect_zone1_broadsheet() -> bool:
	if not is_instance_valid(_bridge) or not is_instance_valid(_zone1_stack):
		return false
	var ok := bool(_bridge.inspect_prop(_zone1_stack))
	if ok:
		var issue := _zone1_stack.get_issue()
		if issue != null:
			_session_state.record_read(issue, _zone1_stack.is_lamp_lit())
	_update_hud()
	return ok


# ── Zone 2: Unified Physics & Counterweight Lab ──────────────────────────────

func _setup_zone2_physics_lab() -> void:
	var root := $Zone2PhysicsLab
	_physics_profiles = [
		PRESET_PAPER_BUNDLE as ProfileScript,
		PRESET_OAK_DESK as ProfileScript,
		PRESET_IRON_HANDCART as ProfileScript,
	]
	_physics_bodies.clear()

	var x_offsets := [-1.8, 0.0, 1.8]
	var colors := [Color(0.84, 0.80, 0.68), Color(0.55, 0.38, 0.24), Color(0.36, 0.40, 0.44)]

	for i in _physics_profiles.size():
		var prof := _physics_profiles[i]
		var dims := prof.dimensions_m if prof != null else Vector3(0.5, 0.4, 0.5)
		var visual_size := Vector3(
			clampf(dims.x, 0.35, 1.2),
			clampf(dims.y, 0.25, 0.9),
			clampf(dims.z, 0.35, 1.0)
		)

		var body := RigidBody3D.new()
		body.name = "PhysicsSpecimen_%d" % i
		body.position = Vector3(x_offsets[i], visual_size.y * 0.5 + 0.05, -2.0)
		body.freeze = true
		body.collision_layer = 4
		body.collision_mask = 5
		if prof != null:
			prof.apply_to_rigid_body(body)

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = visual_size
		col.shape = box
		body.add_child(col)

		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = visual_size
		mesh_inst.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colors[i]
		mat.roughness = 0.78
		mesh_inst.material_override = mat
		body.add_child(mesh_inst)

		root.add_child(body)
		_physics_bodies.append(body)

	_physics_label3d = _add_zone_sign(root, Vector3(0.0, 2.75, -2.6), "Z2 统一物理与配重实验室")
	evaluate_physics_specimen(0)


func evaluate_physics_specimen(index: int) -> Dictionary:
	if _physics_profiles.is_empty():
		return {}
	_physics_selected_index = posmod(index, _physics_profiles.size())
	var prof := _physics_profiles[_physics_selected_index]
	var strength := StrengthScript.default_detective()
	var handling := CalculatorScript.evaluate_handling(prof, strength, 0.0)
	var mass_kg: float = float(handling.get("total_mass_kg", prof.get_effective_mass_kg()))
	var vol_m3: float = prof.get_effective_volume_m3()
	var buoyancy_n: float = CalculatorScript.compute_buoyant_force(vol_m3 * prof.buoyancy_factor)
	var throw_v: float = CalculatorScript.compute_throw_velocity(mass_kg, strength.two_hand_lift_n, 0.85)
	var impulse_ns: float = CalculatorScript.compute_impact_impulse(mass_kg, 3.2, prof.bounce)
	var acoustic: Dictionary = CalculatorScript.compute_impact_acoustic_radius(prof, 3.2)
	var balance: Dictionary = CalculatorScript.compute_counterweight_balance(mass_kg, 1.0, 15.0, 1.0)

	_physics_readout = {
		"index": _physics_selected_index,
		"name": _physics_names[_physics_selected_index],
		"material_id": String(prof.material_id),
		"mass_kg": mass_kg,
		"carry_class": String(handling.get("carry_class", "")),
		"capability": String(handling.get("capability", "")),
		"has_wheels": prof.has_wheels,
		"breakaway_force_n": float(handling.get("breakaway_force_n", 0.0)),
		"buoyancy_n": buoyancy_n,
		"throw_velocity_mps": throw_v,
		"impact_impulse_ns": impulse_ns,
		"acoustic_radius_m": float(acoustic.get("alert_radius_m", 0.0)),
		"counterweight_vs_15kg": String(balance.get("heavier_side", "")),
	}

	if is_instance_valid(_physics_label3d):
		_physics_label3d.text = (
			"Z2 统一物理与配重实验室 ([P] 切换样本)\n"
			+ "%s | 质量 %.1f kg | 搬运: %s\n"
			+ "起推力 %.1f N | 浮力 %.1f N | 声学半径 %.1f m"
		) % [
			_physics_readout["name"],
			mass_kg,
			_physics_readout["capability"],
			_physics_readout["breakaway_force_n"],
			buoyancy_n,
			_physics_readout["acoustic_radius_m"],
		]
	_update_hud()
	return _physics_readout


func cycle_physics_specimen() -> Dictionary:
	return evaluate_physics_specimen(_physics_selected_index + 1)


# ── Zone 3: Long Puzzle Re-enactment + Structural Mutation Chamber ───────────

func _setup_zone3_parity_chamber() -> void:
	var root := $Zone3ParityChamber
	_parity_scenario = ParityScenarioScript.new()
	_parity_scenario.name = "ParityReenactmentScenario"
	_parity_scenario.position = Vector3(0.0, 0.0, -0.5)
	_parity_scenario.auto_build_chamber = true
	_parity_scenario.immediate_mutations = true
	root.add_child(_parity_scenario)
	_parity_scenario.ensure_initialized()
	_parity_scenario.stage_changed.connect(_on_zone3_updated.unbind(2))
	_parity_scenario.scenario_solved.connect(_on_zone3_updated.unbind(1))
	_parity_scenario.scenario_reset.connect(_on_zone3_updated)

	_zone3_label3d = _add_zone_sign(root, Vector3(0.0, 2.75, -2.6), "Z3 长链重演与结构变形室")
	_refresh_zone3_sign()


func _on_zone3_updated() -> void:
	_refresh_zone3_sign()
	_update_hud()


func _refresh_zone3_sign() -> void:
	if not is_instance_valid(_zone3_label3d) or not is_instance_valid(_parity_scenario):
		return
	var summary := _parity_scenario.get_summary()
	_zone3_label3d.text = (
		"Z3 长链重演与结构变形室 ([R] 执行重演 / [F5] 复位)\n"
		+ "阶段: %s | 隔舱 Y=%.2fm | 通关: %s"
	) % [
		String(summary.get("stage_id", "")),
		(summary.get("bulkhead_position", Vector3.ZERO) as Vector3).y,
		"已解锁" if bool(summary.get("is_solved", false)) else "未完成",
	]


func run_zone3_parity_reenactment() -> Dictionary:
	if not is_instance_valid(_parity_scenario):
		return {"ok": false}
	_parity_scenario.inspect_newspaper(ParityScenarioScript.ISSUE_NP04_ID)
	_parity_scenario.inspect_newspaper(ParityScenarioScript.ISSUE_NP18_ID)
	_parity_scenario.set_lamp_active(true, "zone3_chamber_lamp")
	_parity_scenario.verify_archive_clues_under_lamp()
	_parity_scenario.place_counterweight("brass_parity_weight", 15.0)
	_parity_scenario.advance_relay_clock(3.5)
	var result := _parity_scenario.activate_relay()
	_refresh_zone3_sign()
	_update_hud()
	return result


func reset_zone3_parity_chamber() -> Dictionary:
	if not is_instance_valid(_parity_scenario):
		return {"ok": false}
	var res := _parity_scenario.reset_scenario(true)
	_refresh_zone3_sign()
	_update_hud()
	return res


# ── Zone 4: Rain World Ecology Terrarium ─────────────────────────────────────

func _setup_zone4_ecology_terrarium() -> void:
	var root := $Zone4EcologyTerrarium
	_ecology_world = EcologyWorldScript.new()
	_ecology_world.name = "EcologyWorldState"
	root.add_child(_ecology_world)

	var base_global: Vector3 = root.global_position
	_ecology_world.register_shelter(base_global + Vector3(-2.6, 0.2, -3.2), 2.2, &"terrarium_pipe_shelter")

	_ecology_light_node = OmniLight3D.new()
	_ecology_light_node.name = "TerrariumBeaconLight"
	_ecology_light_node.position = Vector3(2.2, 1.8, -2.0)
	_ecology_light_node.light_color = Color(1.0, 0.86, 0.62)
	_ecology_light_node.light_energy = 0.0
	_ecology_light_node.omni_range = 8.0
	root.add_child(_ecology_light_node)

	_ecology_bait_node = Node3D.new()
	_ecology_bait_node.name = "PaperBaitMarker"
	_ecology_bait_node.position = Vector3(0.0, 0.25, -1.6)
	var bait_mesh := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(0.32, 0.14, 0.24)
	bait_mesh.mesh = b_box
	var bait_mat := StandardMaterial3D.new()
	bait_mat.albedo_color = Color(0.92, 0.87, 0.72)
	bait_mesh.material_override = bait_mat
	_ecology_bait_node.add_child(bait_mesh)
	_ecology_bait_node.visible = false
	root.add_child(_ecology_bait_node)

	_moth = PaperMothScene.instantiate() as Node3D
	_moth.name = "PaperMoth"
	_moth.position = Vector3(-1.2, 1.5, -2.0)
	if "auto_discover_scene_nodes" in _moth:
		_moth.set("auto_discover_scene_nodes", false)
	if _moth.has_method("set_ecology_world"):
		_moth.call("set_ecology_world", _ecology_world)
	root.add_child(_moth)

	_crawler = PipeCrawlerScene.instantiate() as Node3D
	_crawler.name = "PipeCrawler"
	_crawler.position = Vector3(-2.0, 0.35, -3.0)
	if "auto_discover_scene_nodes" in _crawler:
		_crawler.set("auto_discover_scene_nodes", false)
	if _crawler.has_method("set_ecology_world"):
		_crawler.call("set_ecology_world", _ecology_world)
	root.add_child(_crawler)

	_slug = LanternSlugScene.instantiate() as Node3D
	_slug.name = "LanternSlug"
	_slug.position = Vector3(1.4, 0.35, -2.8)
	if "auto_discover_scene_nodes" in _slug:
		_slug.set("auto_discover_scene_nodes", false)
	if _slug.has_method("set_ecology_world"):
		_slug.call("set_ecology_world", _ecology_world)
	root.add_child(_slug)

	_zone4_label3d = _add_zone_sign(root, Vector3(0.0, 2.75, -2.8), "Z4 雨世界生态缸\n[7] 声响脉冲 · [8] 引光灯 · [9] 纸饵")


func trigger_ecology_sound(intensity: float = 0.95) -> Dictionary:
	if not is_instance_valid(_ecology_world):
		return {}
	var pos := ($Zone4EcologyTerrarium as Node3D).global_position + Vector3(0.0, 0.4, -2.2)
	var ev := _ecology_world.emit_sound(pos, 12.0, intensity, &"showcase_chime")
	for c in [_moth, _crawler, _slug]:
		if is_instance_valid(c) and c.has_method("notify_sound"):
			c.call("notify_sound", pos, 12.0, intensity, self, 2.5)
	_ecology_last_event = "声响脉冲 (%.2f)" % intensity
	_update_hud()
	return ev


func toggle_ecology_light() -> bool:
	if not is_instance_valid(_ecology_world) or not is_instance_valid(_ecology_light_node):
		return false
	_ecology_light_active = not _ecology_light_active
	_ecology_light_node.light_energy = 2.0 if _ecology_light_active else 0.0
	if _ecology_light_active:
		_ecology_light_key = _ecology_world.register_light(_ecology_light_node.global_position, 10.0, 2.0, _ecology_light_node)
		_ecology_last_event = "引光灯开启"
	else:
		if _ecology_light_key != &"":
			_ecology_world.unregister_light(_ecology_light_key)
			_ecology_light_key = &""
		_ecology_last_event = "引光灯关闭"
	_update_hud()
	return _ecology_light_active


func drop_ecology_bait() -> StringName:
	if not is_instance_valid(_ecology_world) or not is_instance_valid(_ecology_bait_node):
		return &""
	_ecology_bait_node.visible = true
	_ecology_bait_key = _ecology_world.register_food(_ecology_bait_node, 1.0, _ecology_bait_node.global_position, &"terrarium_paper_bait")
	_ecology_last_event = "投放纸饵"
	_update_hud()
	return _ecology_bait_key


func reset_zone4_ecology_terrarium() -> void:
	if _ecology_light_active:
		toggle_ecology_light()
	if _ecology_bait_key != &"" and is_instance_valid(_ecology_world):
		_ecology_world.unregister_food(_ecology_bait_key)
		_ecology_bait_key = &""
	if is_instance_valid(_ecology_bait_node):
		_ecology_bait_node.visible = false
	if is_instance_valid(_moth):
		_moth.position = Vector3(-1.2, 1.5, -2.0)
	if is_instance_valid(_crawler):
		_crawler.position = Vector3(-2.0, 0.35, -3.0)
	if is_instance_valid(_slug):
		_slug.position = Vector3(1.4, 0.35, -2.8)
	_ecology_last_event = "已复位"
	_update_hud()


# ── Zone 5: Wabi-Sabi Dream-City Terrace ─────────────────────────────────────

func _setup_zone5_wabi_sabi_terrace() -> void:
	var root := $Zone5WabiSabiTerrace
	_terrace_materials.clear()

	var initial_preset := PRESET_DUSK_RAIN as WabiSabiPresetScript
	var sample_specs := [
		{"name": "PlasterArchPillar", "pos": Vector3(-2.0, 1.5, -2.5), "size": Vector3(0.9, 3.0, 0.9), "color": Color(0.68, 0.65, 0.58)},
		{"name": "BrickPlinth", "pos": Vector3(0.0, 0.75, -2.8), "size": Vector3(2.2, 1.5, 0.7), "color": Color(0.56, 0.33, 0.27)},
		{"name": "KintsugiSlab", "pos": Vector3(2.0, 1.2, -2.5), "size": Vector3(1.1, 2.4, 0.5), "color": Color(0.45, 0.47, 0.49)},
	]

	for spec in sample_specs:
		var mi := MeshInstance3D.new()
		mi.name = String(spec["name"])
		mi.position = spec["pos"] as Vector3
		var box := BoxMesh.new()
		box.size = spec["size"] as Vector3
		mi.mesh = box
		var mat := AtmosphereScript.make_surface_material(initial_preset, spec["color"] as Color)
		mi.material_override = mat
		_terrace_materials.append(mat)
		root.add_child(mi)

	_zone5_label3d = _add_zone_sign(root, Vector3(0.0, 2.9, -2.5), "Z5 侘寂幻梦之城露台\n[1] DuskRainMist · [2] MorningSteamHaze · [3] LanternNightInk")
	apply_atmosphere_preset_index(0)


func apply_atmosphere_preset_index(index: int) -> Dictionary:
	_active_preset_index = posmod(index, ATMOSPHERE_PRESETS.size())
	var entry: Dictionary = ATMOSPHERE_PRESETS[_active_preset_index]
	var preset := entry["res"] as WabiSabiPresetScript
	_active_atmosphere_report = AtmosphereScript.apply_preset(get_viewport(), _world_env, preset, self)
	for mat in _terrace_materials:
		AtmosphereScript.apply_material_preset(mat, preset)
	if is_instance_valid(_zone5_label3d):
		_zone5_label3d.text = (
			"Z5 侘寂幻梦之城露台 ([1/2/3] 实时切换)\n当前预设: [%s] %s"
		) % [String(entry["key"]), String(entry["label"])]
	_update_hud()
	return _active_atmosphere_report


func get_active_atmosphere_preset_id() -> StringName:
	return StringName(_active_atmosphere_report.get("preset_id", &""))


# ── Navigation, Input & Reset ────────────────────────────────────────────────

func travel_to_zone(zone_index: int) -> void:
	var target_idx := clampi(zone_index, 0, 5)
	_current_zone = target_idx
	var info: Dictionary = ZONE_SPAWNS[target_idx]
	var pos: Vector3 = info["pos"]
	var yaw: float = float(info["yaw"])
	if is_instance_valid(_player):
		if _player.has_method("fast_travel_to"):
			_player.fast_travel_to(pos, yaw, 0.0)
		else:
			_player.global_position = pos
			_player.rotation.y = yaw
	_update_hud()


func reset_current_zone() -> void:
	match _current_zone:
		1:
			if is_instance_valid(_bridge) and _bridge.has_method("close_active"):
				_bridge.call("close_active")
			if is_instance_valid(_zone1_lamp) and _zone1_lamp.is_on:
				toggle_zone1_lamp()
		2:
			evaluate_physics_specimen(0)
		3:
			reset_zone3_parity_chamber()
		4:
			reset_zone4_ecology_terrarium()
		5:
			apply_atmosphere_preset_index(0)
		_:
			travel_to_zone(0)
	_update_hud()


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"inspect_broadsheet":
			inspect_zone1_broadsheet()
		"toggle_desk_lamp":
			toggle_zone1_lamp()


func _input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_M:
			if is_instance_valid(_directory):
				if _directory.visible:
					_directory.close()
				elif not _has_active_modal():
					_directory.open(_current_zone)
				get_viewport().set_input_as_handled()
				return
		if not _has_active_modal():
			match key.keycode:
				KEY_F5:
					reset_current_zone()
					get_viewport().set_input_as_handled()
					return
				KEY_1:
					apply_atmosphere_preset_index(0)
					get_viewport().set_input_as_handled()
					return
				KEY_2:
					apply_atmosphere_preset_index(1)
					get_viewport().set_input_as_handled()
					return
				KEY_3:
					apply_atmosphere_preset_index(2)
					get_viewport().set_input_as_handled()
					return
				KEY_P:
					cycle_physics_specimen()
					get_viewport().set_input_as_handled()
					return
				KEY_R:
					run_zone3_parity_reenactment()
					get_viewport().set_input_as_handled()
					return
				KEY_7:
					trigger_ecology_sound()
					get_viewport().set_input_as_handled()
					return
				KEY_8:
					toggle_ecology_light()
					get_viewport().set_input_as_handled()
					return
				KEY_9:
					drop_ecology_bait()
					get_viewport().set_input_as_handled()
					return
	super._input(event)


func _add_zone_sign(parent: Node3D, pos: Vector3, text: String) -> Label3D:
	var lbl := Label3D.new()
	lbl.name = "ZoneSign"
	lbl.position = pos
	lbl.text = text
	lbl.font_size = 28
	lbl.pixel_size = 0.0065
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.modulate = Color(0.95, 0.92, 0.84)
	lbl.outline_size = 6
	parent.add_child(lbl)
	return lbl


func _update_hud() -> void:
	if not is_instance_valid(_status_label):
		return
	var z1_verified := is_instance_valid(_bridge) and is_instance_valid(_zone1_stack) and bool(_bridge.is_issue_verified(_zone1_stack.issue_id))
	var z3_solved := is_instance_valid(_parity_scenario) and _parity_scenario.is_solved
	var atm_label := String(ATMOSPHERE_PRESETS[_active_preset_index]["label"]) if _active_preset_index < ATMOSPHERE_PRESETS.size() else ""
	var lines := PackedStringArray([
		"Wave 4 幻梦之城与生态演示厅  |  当前: %s" % DirectoryScript.zone_badge(_current_zone),
		"导航: [M] 分区索引 | [F5] 复位本区 | [1/2/3] 切换侘寂氛围 (%s)" % atm_label,
		"Z1 报刊I-03: %s | Z2 物理: %s (%.1fkg) | Z3 重演: %s | Z4 生态: %s" % [
			"已核验" if z1_verified else "未核验",
			String(_physics_readout.get("name", "-")),
			float(_physics_readout.get("mass_kg", 0.0)),
			"已开舱" if z3_solved else "待重演",
			_ecology_last_event,
		],
	])
	_status_label.text = "\n".join(lines)

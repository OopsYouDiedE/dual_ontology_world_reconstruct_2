extends Node3D
## Master assembly script for the Chongqing V2.1 10-Segment Opening Prologue.
##
## Integrates all modular Chongqing V2.1 systems:
##   1. PrologueChongqingManifest: 13 primary historical GLBs + 6 hillside context
##      buildings + editable S10 ceremonial forecourt + 11-point 3D-SDF MemoryFade.
##   2. ProloguePropScatterManifest: 106 curated botanical & 1900s street props in
##      12 MultiMeshInstance3D batches from UrbanBotanicalPropsKit.glb.
##   3. PrologueEnvironmentPreset: Night / 16:30 Golden-Hour Ligne Claire + Retro Gouache
##      environment with dynamic T0->T4 altitude mood adaptation in _process().
##   4. PrologueAirshipFlightController + WingedAirshipAudioController: strictly
##      forward-only 4-state FSM from P0 (-2.5, 21.5, -42.0) with first-look-up
##      trigger wired to 3D steam whistle + Que'er airship lookup dialogue beat.
##   5. PrologueBgmController: 3-stem phase-locked equal-power adaptive BGM across S1..S10.
##   6. PrologueQueerBeats: 10-segment companion spine waypoints & story beat triggers.

signal prologue_beat_reached(beat_id: String)
signal memory_boundary_approached(zone_id: String, intensity: float)
signal queer_dialogue_triggered(beat: Dictionary)

const CityGouache := preload("res://framework/rendering/CityGouache.gd")
const District := preload("res://levels/prologue_imperial_tower/BasinDistrict.gd")
@export var painted_city := true
@export var night_city := true

const StagedCast := preload("res://gameplay/crossing/ProductionCast.gd")
const ChongqingManifest := preload("res://levels/prologue_imperial_tower/PrologueChongqingManifest.gd")
const PropScatterManifest := preload("res://levels/prologue_imperial_tower/ProloguePropScatterManifest.gd")
const EnvironmentPreset := preload("res://levels/prologue_imperial_tower/PrologueEnvironmentPreset.gd")
const AirshipFlightController := preload("res://levels/prologue_imperial_tower/PrologueAirshipFlightController.gd")
const AirshipAudioController := preload("res://levels/prologue_imperial_tower/WingedAirshipAudioController.gd")
const BgmController := preload("res://levels/prologue_imperial_tower/PrologueBgmController.gd")
const QueerBeats := preload("res://levels/prologue_imperial_tower/PrologueQueerBeats.gd")

# ShoulderPlayer3D uses physics layer 2. World props/default geometry use layer 1.
const PLAYER_COLLISION_MASK := 1 << 1

const MEMORY_FADE_SHADER_PATH := "res://levels/prologue_imperial_tower/MemoryFadeBoundary.gdshader"
const ARCH_DIR := "res://assets/architecture/prologue/"
const CHAR_DIR := "res://assets/characters/scholar/"
const URBAN_PROPS_KIT_PATH := ARCH_DIR + "UrbanBotanicalPropsKit.glb"

const MEMORY_FADE_PREFIX := "MemoryFade_"
const AVENUE_SPINE_Z := -36.0
const MEMORY_FADE_Z_MIN_OFFSET := 3.5
const MEMORY_FADE_Z_MAX_OFFSET := 6.5

# S1 spawn cleanly at (0, 0.1, -2.5) facing -Z toward the stepped alley & upward airship P0
const DETECTIVE_START_POS := Vector3(0.0, 0.1, -2.5)
const DETECTIVE_START_ROT_DEG := Vector3(0.0, 0.0, 0.0)
const DETECTIVE_LEDGE_POS := Vector3(0.65, 1.80, -15.48)
const DETECTIVE_LEDGE_ROT_DEG := Vector3(0.0, -42.0, 0.0)


## Non-solid decorative / emissive / transparent sub-mesh name fragments skipped if fallback trimesh is ever needed.
const NON_COLLIDABLE_MESH_KEYWORDS: PackedStringArray = [
	"airship",
	"lantern",
	"glow",
	"glass",
	"skylight",
	"lamp",
	"bulb",
	"flame",
	"banner",
	"flag",
	"tassel",
	"foliage",
	"vine",
	"memoryfade",
	"mist",
	"beacon",
	"brazier",
	"chandelier",
	"poster",
]

@export_range(1, 7) var active_audit_camera_index: int = 1:
	set(value):
		active_audit_camera_index = clampi(value, 1, 7)
		if is_inside_tree():
			switch_audit_camera(active_audit_camera_index)

@export var detective_start_at_ledge: bool = false
@export var animate_airships: bool = true

## Airborne landmarks: Hero Winged Steam Airship at P0 (-2.5, 21.5, -42.0) + distant horizon patrol.
const AIRSHIP_MANIFEST: Array[Dictionary] = [
	{
		"name": "WingedAirship_Hero",
		"file": ARCH_DIR + "WingedAirship.glb",
		"pos": Vector3(-2.5, 21.5, -42.0),
		"rot_deg": Vector3(0.0, -52.0, 0.0),
		"scale": Vector3.ONE,
	},
	{
		"name": "MemoryFade_WingedAirship_Distant",
		"file": ARCH_DIR + "WingedAirship.glb",
		"pos": Vector3(132.0, 72.0, -94.0),
		"rot_deg": Vector3(2.0, 35.0, 0.0),
		"scale": Vector3(1.35, 1.35, 1.35),
	},
]

## Duo staging for Detective & Que'er along S1.
const CHARACTER_MANIFEST: Array[Dictionary] = [
	{
		"name": "DetectiveRig",
		"file": CHAR_DIR + "DetectiveRig.glb",
		"pos": DETECTIVE_START_POS,
		"rot_deg": DETECTIVE_START_ROT_DEG,
		"scale": Vector3.ONE,
	},
	{
		"name": "QuerRig",
		"file": CHAR_DIR + "QuerRig.glb",
		"pos": Vector3(-1.25, 1.80, -15.48),
		"rot_deg": Vector3(0.0, 110.0, 0.0),
		"scale": Vector3.ONE,
	},
]

## Soft-turnback MemoryFadeBoundaryZone Area3D volumes along S8 Upper Imperial Avenue (Z = -36m).
const MEMORY_FADE_BOUNDARY_ZONES: Array[Dictionary] = [
	{"id": "MemoryFadeBoundaryZone_NW", "pos": Vector3(92.0, 20.0, -41.5), "size": Vector3(12.0, 6.0, 4.0)},
	{"id": "MemoryFadeBoundaryZone_NE", "pos": Vector3(112.0, 20.0, -41.5), "size": Vector3(12.0, 6.0, 4.0)},
	{"id": "MemoryFadeBoundaryZone_SW", "pos": Vector3(92.0, 20.0, -30.5), "size": Vector3(12.0, 6.0, 4.0)},
	{"id": "MemoryFadeBoundaryZone_SE", "pos": Vector3(112.0, 20.0, -30.5), "size": Vector3(12.0, 6.0, 4.0)},
]

# Keep overrides alive while cloud review swaps entire imported subtrees.
var _city_palette: CityGouache
var _memory_fade_shader: Shader = null
var _world_env: WorldEnvironment = null
var _key_sun: DirectionalLight3D = null
var _tracked_player: Node3D = null

var _airship_flight_controller: AirshipFlightController = null
var _airship_audio_controller: AirshipAudioController = null
var _bgm_controller: BgmController = null

var _queer_spine_waypoints: PackedVector3Array = PackedVector3Array()
var _queer_story_beats: Array[Dictionary] = []

var _loaded_assets: PackedStringArray = PackedStringArray()
var _skipped_assets: PackedStringArray = PackedStringArray()
var _audit_cameras: Array[Camera3D] = []
var _triggered_beats: Dictionary = {}
var _active_boundary_occupants: Dictionary = {}
var _generated_collision_count: int = 0
var _memory_fade_bound_count: int = 0
var _scattered_prop_count: int = 0
var _runtime_gltf_scene_cache: Dictionary = {}


func _ready() -> void:
	var options := OS.get_cmdline_user_args()
	painted_city = painted_city and not options.has("--plain-city") and not has_meta("cloud_review")
	night_city = painted_city and (night_city or options.has("--night-city")) and not options.has("--day-city")
	_memory_fade_shader = _load_shader_safe(MEMORY_FADE_SHADER_PATH)
	_queer_spine_waypoints = QueerBeats.get_spine_waypoints()
	_queer_story_beats = QueerBeats.get_story_beats()

	_configure_atmosphere_and_lighting()
	_build_three_layer_mist_sea()

	# 1. Assemble Chongqing V2.1 10-segment primary kits + hillside context + S10 forecourt + airships
	var arch_container := get_node_or_null("Architecture") as Node3D
	if not arch_container:
		arch_container = preload("res://levels/prologue_imperial_tower/CityStructure.tscn").instantiate()
		add_child(arch_container)
	# Keep public runtime paths used by capture, lighting and spatial diagnostics.
	for group in ["UrbanBotanicalProps", "AuditCameras", "WarmLightPools"]:
		var group_node := arch_container.get_node_or_null(group)
		if group_node != null:
			group_node.reparent(self, true)
	for group_name in ["AuditCameras", "WarmLightPools"]:
		var group := get_node_or_null(group_name)
		if group == null:
			continue
		for rig in group.get_children():
			var device := rig.get_node_or_null("Device") as Node3D
			if not device:
				continue
			var label: StringName = rig.name
			device.visible = device.visible and rig.visible
			device.reparent(group, true)
			rig.free()
			device.name = label
	for child in arch_container.get_children():
		if child.scene_file_path.ends_with(".glb"):
			_loaded_assets.append(child.scene_file_path)
	_batch_s10_forecourt_by_material(arch_container.get_node_or_null("S10_CeremonialForecourt"))
	_assemble_manifest_group("Architecture", AIRSHIP_MANIFEST)
	_collapse_distant_airship_to_proxy(arch_container.get_node_or_null("MemoryFade_WingedAirship_Distant") as Node3D)

	# Only synthesize fallback trimesh collisions on kits that lack baked -colonly colliders
	_generated_collision_count = _generate_fallback_architecture_collisions()

	# 2. Populate curated botanical & 1900s street props via MultiMeshInstance3D (<= 12 draw calls)
	_scattered_prop_count = _populate_botanical_and_street_props()

	# Preserve legacy cloud-review hook compatibility
	if OS.get_cmdline_user_args().has("--prologue-cloud-review"):
		preload("res://levels/prologue_imperial_tower/CloudPrologueReview.gd").apply(self)

	# 3. Assemble staged character rigs & ensure S1 spawn at (0, 0.1, -2.5) facing -Z
	_assemble_manifest_group("Characters", CHARACTER_MANIFEST)
	set_detective_at_window_ledge(detective_start_at_ledge)
	_tracked_player = _find_default_player_node()

	if not has_meta("cloud_review"):
		var basin := arch_container.get_node_or_null("BasinDistrict")
		if basin != null and basin.has_method("generate"):
			basin.generate(night_city)

	# 4. MemoryFade boundary silhouettes, 10-segment Que'er story beat triggers & avenue fade zones
	_build_memory_fade_silhouettes()
	_build_prologue_beat_triggers()
	_build_memory_fade_boundary_zones()
	_setup_audit_cameras()

	# 5. Wire forward-only Airship Flight FSM + 3D Steam Audio + 3-Stem Adaptive BGM
	_setup_airship_flight_and_audio()
	_setup_adaptive_bgm()

	# 6. Apply 11-point anisotropic 3D-SDF MemoryFade shader to MemoryFade_* nodes
	_memory_fade_bound_count = apply_memory_fade_to_prefixed_nodes(self)
	if painted_city:
		_city_palette = CityGouache.new()
		_city_palette.apply(self, _world_env.environment, night_city, _lamp_bounce_points())
		for camera in _audit_cameras:
			camera.set_meta(&"stage_ink_settings", CityGouache.INK)
	switch_audit_camera(active_audit_camera_index)
	_runtime_gltf_scene_cache.clear()

	print("[PrologueImperialTower] Chongqing V2.1 assembly complete: loaded=%d, skipped=%d, props=%d, fallback_cols=%d, memory_fade=%d, lights=%d, cameras=%d, beats=%d" % [
		_loaded_assets.size(),
		_skipped_assets.size(),
		_scattered_prop_count,
		_generated_collision_count,
		_memory_fade_bound_count,
		get_node_or_null("WarmLightPools").get_child_count() if get_node_or_null("WarmLightPools") != null else 0,
		_audit_cameras.size(),
		_queer_story_beats.size(),
	])


func _exit_tree() -> void:
	for bodies in _active_boundary_occupants.values():
		for body in bodies:
			if is_instance_valid(body) and body is ShoulderPlayer3D:
				(body as ShoulderPlayer3D).set_level_planar_modifier(Callable())
	_active_boundary_occupants.clear()
	if is_instance_valid(_airship_flight_controller) and _airship_flight_controller.airship_first_gaze_triggered.is_connected(_on_airship_first_gaze_triggered):
		_airship_flight_controller.airship_first_gaze_triggered.disconnect(_on_airship_first_gaze_triggered)
	_airship_flight_controller = null
	_airship_audio_controller = null
	_bgm_controller = null
	_tracked_player = null
	_world_env = null
	_key_sun = null
	_city_palette = null
	_audit_cameras.clear()
	_triggered_beats.clear()
	_runtime_gltf_scene_cache.clear()


func _process(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	if _world_env != null and _world_env.environment != null:
		var player_y := _get_tracked_player_position().y
		EnvironmentPreset.update_altitude_mood(_world_env.environment, player_y, delta, night_city)


func _physics_process(delta: float) -> void:
	if _active_boundary_occupants.is_empty() or not is_finite(delta) or delta <= 0.0:
		return
	var empty_zones = null
	for zone_id in _active_boundary_occupants:
		var bodies: Array = _active_boundary_occupants[zone_id]
		for i in range(bodies.size() - 1, -1, -1):
			var body = bodies[i]
			if not is_instance_valid(body) or not (body is CharacterBody3D):
				bodies.remove_at(i)
				continue
			var cb := body as CharacterBody3D
			var intensity := _compute_avenue_fade_intensity(cb.global_position)
			if intensity <= 0.0:
				continue
			if cb is ShoulderPlayer3D:
				memory_boundary_approached.emit(String(zone_id), intensity)
				continue
			var damp := maxf(0.35, exp(-intensity * 2.6 * delta))
			cb.velocity.x *= damp
			cb.velocity.z *= damp
			if intensity > 0.72:
				var back_dir_z := signf(AVENUE_SPINE_Z - cb.global_position.z)
				cb.velocity.z += back_dir_z * (intensity - 0.72) * 8.5 * delta
			memory_boundary_approached.emit(String(zone_id), intensity)
		if bodies.is_empty():
			if empty_zones == null:
				empty_zones = []
			empty_zones.append(zone_id)
	if empty_zones != null:
		for zone_id in empty_zones:
			_active_boundary_occupants.erase(zone_id)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		var idx := int(key_event.keycode) - KEY_1 + 1
		if idx >= 1 and idx <= _audit_cameras.size():
			active_audit_camera_index = idx


## Binds the live gameplay player & camera (for altitude mood, BGM spine tracking, and airship first-look-up trigger).
func bind_player_and_camera(player: Node3D, cam: Camera3D = null) -> void:
	if is_instance_valid(player):
		_tracked_player = player
		if is_instance_valid(_bgm_controller):
			_bgm_controller.set_player_node(player)
	if is_instance_valid(cam) and is_instance_valid(_airship_flight_controller):
		_airship_flight_controller.set_camera_override(cam)


func get_airship_flight_controller() -> AirshipFlightController:
	return _airship_flight_controller


func get_airship_audio_controller() -> AirshipAudioController:
	return _airship_audio_controller


func get_bgm_controller() -> BgmController:
	return _bgm_controller


func get_queer_spine_waypoints() -> PackedVector3Array:
	return _queer_spine_waypoints


func get_queer_story_beats() -> Array[Dictionary]:
	return _queer_story_beats


func switch_audit_camera(index: int) -> Camera3D:
	var clamped := clampi(index, 1, max(1, _audit_cameras.size()))
	if _audit_cameras.is_empty():
		return null
	var chosen: Camera3D = null
	for i in range(_audit_cameras.size()):
		var cam := _audit_cameras[i]
		if not is_instance_valid(cam):
			continue
		var is_target := (i == clamped - 1)
		cam.current = is_target
		if is_target:
			chosen = cam
	return chosen


func get_audit_camera(index: int) -> Camera3D:
	if index < 1 or index > _audit_cameras.size():
		return null
	var cam := _audit_cameras[index - 1]
	return cam if is_instance_valid(cam) else null


func set_detective_at_window_ledge(at_ledge: bool) -> void:
	var chars := get_node_or_null("Characters")
	if chars == null:
		return
	var detective := chars.get_node_or_null("DetectiveRig") as Node3D
	if detective == null:
		return
	if at_ledge:
		detective.position = DETECTIVE_LEDGE_POS
		detective.rotation_degrees = DETECTIVE_LEDGE_ROT_DEG
	else:
		detective.position = DETECTIVE_START_POS
		detective.rotation_degrees = DETECTIVE_START_ROT_DEG


func reset_beat_triggers() -> void:
	_triggered_beats.clear()


func evaluate_memory_boundary_intensity(world_pos: Vector3) -> Dictionary:
	var intensity := _compute_avenue_fade_intensity(world_pos)
	var zone_id := ""
	if intensity > 0.0 and world_pos.x >= 82.0 and world_pos.x <= 120.0:
		var ns := "N" if world_pos.z < AVENUE_SPINE_Z else "S"
		var ew := "W" if world_pos.x < 101.0 else "E"
		zone_id = "MemoryFadeBoundaryZone_%s%s" % [ns, ew]
	return {
		"zone_id": zone_id,
		"intensity": intensity,
		"speed_scale": lerpf(1.0, 0.42, intensity),
		"should_prompt_turnback": intensity >= 0.45,
	}


func get_assembly_report() -> Dictionary:
	return {
		"loaded": _loaded_assets,
		"skipped": _skipped_assets,
		"scattered_prop_count": _scattered_prop_count,
		"memory_fade_shader_ready": _memory_fade_shader != null,
		"generated_collision_count": _generated_collision_count,
		"memory_fade_bound_count": _memory_fade_bound_count,
		"warm_light_pool_count": get_node_or_null("WarmLightPools").get_child_count() if get_node_or_null("WarmLightPools") != null else 0,
		"audit_camera_count": _audit_cameras.size(),
		"airship_controller_ready": is_instance_valid(_airship_flight_controller),
		"airship_audio_ready": is_instance_valid(_airship_audio_controller),
		"bgm_controller_ready": is_instance_valid(_bgm_controller),
		"beat_trigger_count": _queer_story_beats.size(),
		"spine_waypoint_count": _queer_spine_waypoints.size(),
		"memory_boundary_zone_count": MEMORY_FADE_BOUNDARY_ZONES.size(),
	}


# ---------------------------------------------------------------------------
# Modular Chongqing System Wiring Helpers
# ---------------------------------------------------------------------------

func _populate_botanical_and_street_props() -> int:
	var kit_scene := _load_asset_packed_scene(URBAN_PROPS_KIT_PATH)
	if kit_scene == null:
		push_warning("[PrologueImperialTower] UrbanBotanicalPropsKit not found: %s" % URBAN_PROPS_KIT_PATH)
		return 0
	var props_root := get_node_or_null("UrbanBotanicalProps") as Node3D
	if props_root == null:
		return 0
	return PropScatterManifest.populate_multimeshes(props_root, kit_scene)


func _setup_airship_flight_and_audio() -> void:
	var arch := get_node_or_null("Architecture")
	var hero_ship := arch.get_node_or_null("WingedAirship_Hero") as Node3D if arch != null else null
	var distant_ship := arch.get_node_or_null("MemoryFade_WingedAirship_Distant") as Node3D if arch != null else null

	_airship_flight_controller = get_node_or_null("AirshipFlightController") as AirshipFlightController
	if _airship_flight_controller == null:
		_airship_flight_controller = AirshipFlightController.new()
		_airship_flight_controller.name = "AirshipFlightController"
		add_child(_airship_flight_controller)

	_airship_flight_controller.set_physics_process(animate_airships)
	_airship_flight_controller.bind_airships(hero_ship, distant_ship)
	if not _airship_flight_controller.airship_first_gaze_triggered.is_connected(_on_airship_first_gaze_triggered):
		_airship_flight_controller.airship_first_gaze_triggered.connect(_on_airship_first_gaze_triggered)

	# Wire active viewport camera if present (gameplay camera can override later via bind_player_and_camera)
	var vp := get_viewport()
	if vp != null and is_instance_valid(vp.get_camera_3d()):
		_airship_flight_controller.set_camera_override(vp.get_camera_3d())

	if is_instance_valid(hero_ship):
		_airship_audio_controller = hero_ship.get_node_or_null("AirshipAudioController") as AirshipAudioController
		if _airship_audio_controller == null:
			_airship_audio_controller = AirshipAudioController.new()
			_airship_audio_controller.name = "AirshipAudioController"
			hero_ship.add_child(_airship_audio_controller)
		_airship_audio_controller.bind_flight_controller(_airship_flight_controller)


func _on_airship_first_gaze_triggered() -> void:
	var beat: Dictionary = QueerBeats.get_airship_lookup_beat()
	var beat_id := String(beat.get("id", "airship_first_lookup"))
	if not _triggered_beats.has(beat_id):
		_triggered_beats[beat_id] = true
		prologue_beat_reached.emit(beat_id)
		queer_dialogue_triggered.emit(beat)


func _setup_adaptive_bgm() -> void:
	_bgm_controller = get_node_or_null("PrologueBgmController") as BgmController
	if _bgm_controller == null:
		_bgm_controller = BgmController.new()
		_bgm_controller.name = "PrologueBgmController"
		add_child(_bgm_controller)
	_bgm_controller.set_spine_waypoints(_queer_spine_waypoints)
	if is_instance_valid(_tracked_player):
		_bgm_controller.set_player_node(_tracked_player)


func _find_default_player_node() -> Node3D:
	var chars := get_node_or_null("Characters")
	if chars != null:
		var det := chars.get_node_or_null("DetectiveRig") as Node3D
		if det != null:
			return det
	return null


func _get_tracked_player_position() -> Vector3:
	if is_instance_valid(_tracked_player):
		return _tracked_player.global_position
	var vp := get_viewport()
	if vp != null:
		var cam := vp.get_camera_3d()
		if is_instance_valid(cam):
			return cam.global_position
	return DETECTIVE_START_POS


# ---------------------------------------------------------------------------
# Collision Generation (Respects Baked -colonly Colliders)
# ---------------------------------------------------------------------------

func _has_static_body_recursive(node: Node) -> bool:
	if node is StaticBody3D:
		return true
	for child in node.get_children():
		if _has_static_body_recursive(child):
			return true
	return false


func _generate_fallback_architecture_collisions() -> int:
	var arch := get_node_or_null("Architecture")
	if arch == null:
		return 0
	var created := 0
	for child in arch.get_children():
		var cname := String(child.name)
		if cname.begins_with(MEMORY_FADE_PREFIX) or "Airship" in cname:
			continue
		# Skip kits that already supply baked -colonly StaticBody3D colliders
		if _has_static_body_recursive(child):
			continue
		created += _create_trimesh_collisions_recursive(child)
	return created


func _create_trimesh_collisions_recursive(node: Node) -> int:
	if String(node.name).begins_with(MEMORY_FADE_PREFIX):
		return 0
	var created := 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if _should_generate_collision_for_mesh(mi):
			mi.create_trimesh_collision()
			created += 1
	for child in node.get_children():
		created += _create_trimesh_collisions_recursive(child)
	return created


func _should_generate_collision_for_mesh(mi: MeshInstance3D) -> bool:
	if mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return false
	for child in mi.get_children():
		if child is StaticBody3D:
			return false
	var lower_name := String(mi.name).to_lower()
	for kw in NON_COLLIDABLE_MESH_KEYWORDS:
		if kw in lower_name:
			return false
	var mat := mi.get_active_material(0)
	if mat is BaseMaterial3D:
		var bmat := mat as BaseMaterial3D
		if bmat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return false
		if bmat.emission_enabled and bmat.emission_energy_multiplier >= 1.5:
			return false
	return true


# ---------------------------------------------------------------------------
# Beats, MemoryFade Boundary Zones, Environment & Assembly Helpers
# ---------------------------------------------------------------------------

func _compute_avenue_fade_intensity(world_pos: Vector3) -> float:
	if not world_pos.is_finite():
		return 0.0
	var lateral := absf(world_pos.z - AVENUE_SPINE_Z)
	return clampf(
		(lateral - MEMORY_FADE_Z_MIN_OFFSET) / maxf(0.01, MEMORY_FADE_Z_MAX_OFFSET - MEMORY_FADE_Z_MIN_OFFSET),
		0.0,
		1.0
	)


func _build_prologue_beat_triggers() -> void:
	var root := _ensure_container("PrologueBeatTriggers")
	for beat in _queer_story_beats:
		var beat_id := String(beat["id"])
		if root.get_node_or_null(beat_id) != null:
			continue
		var area := Area3D.new()
		area.name = beat_id
		area.position = beat["trigger_pos"]
		area.monitoring = true
		area.monitorable = false
		area.collision_mask = PLAYER_COLLISION_MASK
		area.set_meta(&"beat_id", beat_id)
		area.set_meta(&"segment", String(beat.get("segment", "")))

		var shape_node := CollisionShape3D.new()
		shape_node.name = "CollisionShape3D"
		var sphere := SphereShape3D.new()
		sphere.radius = float(beat.get("radius", 4.5))
		shape_node.shape = sphere
		area.add_child(shape_node)

		area.body_entered.connect(_on_beat_trigger_body_entered.bind(beat))
		root.add_child(area)


func _on_beat_trigger_body_entered(body: Node3D, beat: Dictionary) -> void:
	var beat_id := String(beat["id"])
	if not is_instance_valid(body) or not body is CharacterBody3D or _triggered_beats.has(beat_id):
		return
	_triggered_beats[beat_id] = true
	prologue_beat_reached.emit(beat_id)
	queer_dialogue_triggered.emit(beat)


func _build_memory_fade_boundary_zones() -> void:
	var root := _ensure_container("MemoryFadeBoundaryZones")
	for spec in MEMORY_FADE_BOUNDARY_ZONES:
		var zone_id := String(spec["id"])
		if root.get_node_or_null(zone_id) != null:
			continue
		var area := Area3D.new()
		area.name = zone_id
		area.position = spec["pos"]
		area.monitoring = true
		area.monitorable = false
		area.collision_mask = PLAYER_COLLISION_MASK
		area.set_meta(&"zone_id", zone_id)
		area.set_meta(&"soft_turnback_cue", "记忆在此褪色为旧报线稿")

		var shape_node := CollisionShape3D.new()
		shape_node.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = spec["size"]
		shape_node.shape = box
		area.add_child(shape_node)

		area.body_entered.connect(_on_memory_boundary_body_entered.bind(zone_id))
		area.body_exited.connect(_on_memory_boundary_body_exited.bind(zone_id))
		root.add_child(area)


func _on_memory_boundary_body_entered(body: Node3D, zone_id: String) -> void:
	if not is_instance_valid(body) or not body is CharacterBody3D:
		return
	if not _active_boundary_occupants.has(zone_id):
		_active_boundary_occupants[zone_id] = []
	var occupants: Array = _active_boundary_occupants[zone_id]
	if body in occupants:
		return
	occupants.append(body)
	if body is ShoulderPlayer3D:
		(body as ShoulderPlayer3D).set_level_planar_modifier(_modify_fade_motion)
	var intensity := maxf(0.05, _compute_avenue_fade_intensity(body.global_position))
	memory_boundary_approached.emit(zone_id, intensity)


func _modify_fade_motion(body: ShoulderPlayer3D, target: Vector2) -> Vector2:
	if not is_instance_valid(body):
		return target
	for zone_id in _active_boundary_occupants:
		var occupants: Array = _active_boundary_occupants[zone_id]
		if body in occupants:
			var outward := signf(body.global_position.z - AVENUE_SPINE_Z)
			if outward * target.y > 0.0:
				var intensity := _compute_avenue_fade_intensity(body.global_position)
				target.y *= lerpf(1.0, 0.30, smoothstep(0.0, 1.0, intensity))
			break
	return target


func _on_memory_boundary_body_exited(body: Node3D, zone_id: String) -> void:
	if not _active_boundary_occupants.has(zone_id):
		return
	var occupants: Array = _active_boundary_occupants[zone_id]
	occupants.erase(body)
	if is_instance_valid(body) and body is ShoulderPlayer3D:
		var active_elsewhere := false
		for other_zone_id in _active_boundary_occupants:
			var occupants_in_zone: Array = _active_boundary_occupants[other_zone_id]
			if body in occupants_in_zone:
				active_elsewhere = true
				break
		if not active_elsewhere:
			(body as ShoulderPlayer3D).set_level_planar_modifier(Callable())
	if occupants.is_empty():
		_active_boundary_occupants.erase(zone_id)


func _load_shader_safe(path: String) -> Shader:
	if not ResourceLoader.exists(path):
		push_warning("[PrologueImperialTower] Shader not found: %s" % path)
		return null
	return load(path) as Shader


func _ensure_container(node_name: String) -> Node3D:
	var existing := get_node_or_null(node_name) as Node3D
	if existing != null:
		return existing
	var container := Node3D.new()
	container.name = node_name
	add_child(container)
	return container


# Reimporting unchanged settings can leave the .import timestamp behind the model.
# Check Godot's source fingerprint before falling back to parsing the raw glTF.
func _has_current_model_import(path: String) -> bool:
	var settings := path + ".import"
	if FileAccess.get_modified_time(path) <= FileAccess.get_modified_time(settings):
		return true
	var config := ConfigFile.new()
	if config.load(settings) != OK:
		return false
	var scene_path := str(config.get_value("remap", "path", ""))
	if scene_path.is_empty() or not FileAccess.file_exists(scene_path):
		return false
	var fingerprint := scene_path.get_basename() + ".md5"
	if not FileAccess.file_exists(fingerprint) or config.load(fingerprint) != OK:
		return false
	var expected := str(config.get_value("", "source_md5", ""))
	return not expected.is_empty() and expected == FileAccess.get_md5(path)


func _load_asset_packed_scene(asset_path: String) -> PackedScene:
	if _runtime_gltf_scene_cache.has(asset_path):
		return _runtime_gltf_scene_cache[asset_path] as PackedScene

	var lower_path := asset_path.to_lower()
	var is_gltf := lower_path.ends_with(".glb") or lower_path.ends_with(".gltf")
	var abs_path := ProjectSettings.globalize_path(asset_path)

	if is_gltf:
		var abs_import := abs_path + ".import"
		var has_fresh_import := (
			ResourceLoader.exists(asset_path)
			and FileAccess.file_exists(abs_import)
			and FileAccess.file_exists(abs_path)
			and _has_current_model_import(abs_path)
		)
		if has_fresh_import:
			var imported := load(asset_path) as PackedScene
			if imported != null:
				_runtime_gltf_scene_cache[asset_path] = imported
				return imported
		if FileAccess.file_exists(abs_path):
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			var err := doc.append_from_file(abs_path, state)
			if err == OK:
				var root := doc.generate_scene(state)
				if root is Node3D:
					_convert_gltf_colonly_nodes(root, false)
					_set_owner_recursive(root, root)
					var packed := PackedScene.new()
					if packed.pack(root) == OK:
						root.free()
						_runtime_gltf_scene_cache[asset_path] = packed
						return packed
					root.free()
				elif root != null:
					root.free()
		return null

	if not ResourceLoader.exists(asset_path):
		return null
	return load(asset_path) as PackedScene


func _convert_gltf_colonly_nodes(node: Node, inherited_colonly: bool) -> void:
	var is_colonly := inherited_colonly or String(node.name).to_lower().ends_with("-colonly")
	var children := node.get_children()
	for child in children:
		_convert_gltf_colonly_nodes(child, is_colonly)

	if is_colonly and node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var parent := mi.get_parent()
		if parent == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
			return
		var sb := StaticBody3D.new()
		sb.name = mi.name
		sb.transform = mi.transform
		sb.collision_layer = 1
		sb.collision_mask = 1
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		cs.shape = mi.mesh.create_trimesh_shape()
		sb.add_child(cs)
		for sub in mi.get_children():
			mi.remove_child(sub)
			sb.add_child(sub)
		var idx := mi.get_index()
		parent.remove_child(mi)
		parent.add_child(sb)
		parent.move_child(sb, idx)
		mi.free()


func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for child in node.get_children():
		child.owner = owner_root
		_set_owner_recursive(child, owner_root)


func _assemble_manifest_group(container_name: String, manifest: Array[Dictionary]) -> void:
	var container := _ensure_container(container_name)
	for entry in manifest:
		var node_name := String(entry["name"])
		if container.get_node_or_null(node_name) != null:
			continue
		var asset_path := String(entry["file"])
		var packed := _load_asset_packed_scene(asset_path)
		if packed == null:
			_skipped_assets.append(asset_path)
			print("[PrologueImperialTower] Pending asset (skipped): %s" % asset_path)
			continue
		var inst := packed.instantiate()
		if inst is Node3D:
			var inst3d := inst as Node3D
			inst3d.name = node_name
			inst3d.position = entry["pos"]
			inst3d.rotation_degrees = entry["rot_deg"]
			inst3d.scale = entry["scale"]
			if container_name == "Characters" and not StagedCast.dress_staged_actor(inst3d, 2, node_name == "DetectiveRig"):
				push_error("Invalid prologue cast wardrobe: %s" % asset_path)
			container.add_child(inst3d)
			_loaded_assets.append(asset_path)
		else:
			inst.queue_free()
			_skipped_assets.append(asset_path)


# Static bounce points below authored S2 lanterns, S6 cage lights, S9
# twin-globes and the actual street lamp instances. No extra shadow maps.
func _lamp_bounce_points() -> PackedVector3Array:
	var points := PackedVector3Array([
		Vector3(-0.85,3,-26), Vector3(-6.95,3.6,-26), Vector3(-14,3.6,-26),
		Vector3(-14,5.1,-18.95), Vector3(-14,6.6,-8.15),
	])
	for z: float in [-28,-36,-44,-52]:
		points.append(Vector3(54,16.8,z))
	for dx: float in [10.5,18.25,26.0,33.75,41.5]:
		for z: float in [-40.88,-31.12]:
			points.append(Vector3(120+dx,18+dx/26.0,z))
	var posts := get_node_or_null("UrbanBotanicalProps/MMI_CastIronGasLamp_1900") as MultiMeshInstance3D
	if posts != null and posts.multimesh != null and posts.multimesh.has_meta(&"placements"):
		for xf: Transform3D in posts.multimesh.get_meta(&"placements"):
			points.append(posts.global_transform * xf.origin)
	return points


func _configure_atmosphere_and_lighting() -> void:
	_world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if _world_env == null:
		_world_env = WorldEnvironment.new()
		_world_env.name = "WorldEnvironment"
		add_child(_world_env)

	_key_sun = get_node_or_null("KeySun") as DirectionalLight3D
	if _key_sun == null:
		_key_sun = DirectionalLight3D.new()
		_key_sun.name = "KeySun"
		add_child(_key_sun)

	EnvironmentPreset.apply_chongqing_environment(_world_env, _key_sun)


func _build_three_layer_mist_sea() -> void:
	var mist_root := _ensure_container("MistLayers")
	if mist_root.get_child_count() > 0:
		return

	var layers: Array[Dictionary] = [
		{"name": "MistLayer_DeepAbyss", "y": -13.5, "alpha": 0.94, "color": Color(0.86, 0.88, 0.89)},
		{"name": "MistLayer_MidSea", "y": -6.5, "alpha": 0.56, "color": Color(0.96, 0.90, 0.78)},
		{"name": "MistLayer_UpperVeil", "y": 1.4, "alpha": 0.24, "color": Color(0.99, 0.94, 0.83)},
	]

	for layer in layers:
		var mesh_inst := MeshInstance3D.new()
		mesh_inst.name = String(layer["name"])
		var plane := PlaneMesh.new()
		var is_upper_veil := mesh_inst.name == &"MistLayer_UpperVeil"
		plane.size = Vector2(280.0, 180.0) if is_upper_veil else Vector2(640.0, 460.0)
		mesh_inst.mesh = plane
		mesh_inst.position = Vector3(170.0 if is_upper_veil else 125.0, float(layer["y"]), -36.0)
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var c: Color = layer["color"]
		c.a = float(layer["alpha"])
		mat.albedo_color = c
		mesh_inst.material_override = mat
		mist_root.add_child(mesh_inst)


func _build_memory_fade_silhouettes() -> void:
	var fade_root := _ensure_container("MemoryFadeBoundary")
	if fade_root.get_child_count() > 0:
		return

	for item in District.MEMORY_FADE_SILHOUETTES:
		var mi := MeshInstance3D.new()
		mi.name = String(item["name"])
		mi.position = item["pos"]
		mi.mesh = District.boundary(item["size"],mi.position.y,fade_root.get_child_count())
		mi.set_meta(&"dwelling",true)
		fade_root.add_child(mi)


func _setup_audit_cameras() -> void:
	_audit_cameras.clear()
	var cam_root := get_node_or_null("AuditCameras")
	if cam_root == null:
		return
	for node in cam_root.get_children():
		var cam: Node = node if node is Camera3D else node.get_node_or_null("Device")
		if cam is Camera3D:
			_audit_cameras.append(cam)


func apply_memory_fade_to_prefixed_nodes(root: Node) -> int:
	if _memory_fade_shader == null:
		return 0
	var applied_count := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		var is_memory_fade := String(current.name).begins_with(MEMORY_FADE_PREFIX)
		if is_memory_fade:
			applied_count += _apply_memory_fade_recursive(current)
			continue
		for child in current.get_children():
			stack.append(child)
	return applied_count


func _apply_memory_fade_recursive(node: Node, is_distant_airship := false) -> int:
	var count := 0
	var distant_flag := is_distant_airship or String(node.name).contains("WingedAirship_Distant")
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var surf_count := mi.mesh.get_surface_count() if mi.mesh != null else 0
		if distant_flag and surf_count > 1:
			mi.material_override = null
			for s_idx in range(surf_count):
				var smat := ShaderMaterial.new()
				smat.shader = _memory_fade_shader
				ChongqingManifest.apply_chongqing_sdf_uniforms(smat)
				smat.set_shader_parameter(&"dwelling", mi.has_meta(&"dwelling"))
				smat.set_shader_parameter(&"night", night_city)
				var s_src: Material = mi.get_active_material(s_idx)
				if s_src is StandardMaterial3D:
					var s_std := s_src as StandardMaterial3D
					smat.set_shader_parameter(&"albedo_color", s_std.albedo_color)
					if s_std.albedo_texture != null:
						smat.set_shader_parameter(&"base_texture", s_std.albedo_texture)
					smat.set_shader_parameter(&"base_roughness", s_std.roughness)
					smat.set_shader_parameter(&"base_metallic", s_std.metallic)
				smat.set_shader_parameter(&"fade_cap", 0.28)
				smat.set_shader_parameter(&"mist_strength", 0.10)
				smat.set_shader_parameter(&"paper_unlit_lift", 0.04)
				smat.set_shader_parameter(&"ink_strength", 1.0)
				mi.set_surface_override_material(s_idx, smat)
			count += 1
		else:
			var mat := ShaderMaterial.new()
			mat.shader = _memory_fade_shader
			ChongqingManifest.apply_chongqing_sdf_uniforms(mat)
			mat.set_shader_parameter(&"dwelling",mi.has_meta(&"dwelling"))
			mat.set_shader_parameter(&"night",night_city)
			var source_mat: Material = mi.get_active_material(0)
			if source_mat is StandardMaterial3D:
				var std := source_mat as StandardMaterial3D
				mat.set_shader_parameter(&"albedo_color", std.albedo_color)
				if std.albedo_texture != null:
					mat.set_shader_parameter(&"base_texture", std.albedo_texture)
				mat.set_shader_parameter(&"base_roughness", std.roughness)
				mat.set_shader_parameter(&"base_metallic", std.metallic)
			if distant_flag:
				mat.set_shader_parameter(&"albedo_color", Color.WHITE)
				mat.set_shader_parameter(&"use_vertex_color", true)
				mat.set_shader_parameter(&"fade_cap", 0.28)
				mat.set_shader_parameter(&"mist_strength", 0.10)
				mat.set_shader_parameter(&"paper_unlit_lift", 0.04)
				mat.set_shader_parameter(&"ink_strength", 1.0)
			mi.material_override = mat
			count += 1
	for child in node.get_children():
		count += _apply_memory_fade_recursive(child, distant_flag)
	return count


# ---------------------------------------------------------------------------
# Draw-Call Optimization Helpers (S10 Forecourt Batching & Distant Proxy)
# ---------------------------------------------------------------------------

func _batch_s10_forecourt_by_material(forecourt: Node3D) -> void:
	if forecourt == null:
		return
	var mat_groups: Dictionary = {}
	var mat_order: Array[Material] = []
	var to_remove: Array[MeshInstance3D] = []

	for child in forecourt.get_children():
		if not (child is MeshInstance3D):
			continue
		var mi := child as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var mat: Material = mi.material_override if mi.material_override != null else mi.get_active_material(0)
		var key := mat.get_instance_id() if mat != null else 0
		if not mat_groups.has(key):
			mat_groups[key] = {"mat": mat, "items": []}
			mat_order.append(mat)
		(mat_groups[key]["items"] as Array).append(mi)
		to_remove.append(mi)

	if to_remove.size() <= mat_order.size():
		return

	var batch_idx := 0
	for mat in mat_order:
		var key := mat.get_instance_id() if mat != null else 0
		var items: Array = mat_groups[key]["items"]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var appended := false
		for entry in items:
			var mi := entry as MeshInstance3D
			for s_idx in range(mi.mesh.get_surface_count()):
				st.append_from(mi.mesh, s_idx, mi.transform)
				appended = true
		if not appended:
			continue
		var combined_mesh: ArrayMesh = st.commit()
		var batch_mi := MeshInstance3D.new()
		batch_mi.name = "S10_ForecourtBatch_%d" % batch_idx
		batch_mi.mesh = combined_mesh
		batch_mi.material_override = mat
		forecourt.add_child(batch_mi)
		batch_idx += 1

	for mi in to_remove:
		forecourt.remove_child(mi)
		mi.free()


func _collapse_distant_airship_to_proxy(distant_ship: Node3D) -> void:
	if distant_ship == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var appended := false
	var source_mat: Material = null

	var stack: Array = [[distant_ship, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var node: Node = pair[0]
		var accum_xform: Transform3D = pair[1]
		for child in node.get_children():
			var child_xform: Transform3D = accum_xform
			if child is Node3D:
				child_xform = accum_xform * (child as Node3D).transform
			if child is MeshInstance3D:
				var mi := child as MeshInstance3D
				if mi.mesh != null:
					if source_mat == null:
						source_mat = mi.get_active_material(0)
					for s_idx in range(mi.mesh.get_surface_count()):
						var arrays := mi.mesh.surface_get_arrays(s_idx)
						var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
						if verts.is_empty():
							continue
						var s_color := Color.WHITE
						var s_mat: Material = mi.get_active_material(s_idx)
						if s_mat is StandardMaterial3D:
							s_color = (s_mat as StandardMaterial3D).albedo_color
						var v_colors := PackedColorArray()
						v_colors.resize(verts.size())
						v_colors.fill(s_color)
						arrays[Mesh.ARRAY_COLOR] = v_colors
						var tinted := ArrayMesh.new()
						tinted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
						st.append_from(tinted, 0, child_xform)
						appended = true
			stack.append([child, child_xform])

	if not appended:
		return

	var proxy_mesh: ArrayMesh = st.commit()
	for child in distant_ship.get_children():
		distant_ship.remove_child(child)
		child.free()

	var proxy_mi := MeshInstance3D.new()
	proxy_mi.name = "MemoryFade_WingedAirship_Distant_Proxy"
	proxy_mi.mesh = proxy_mesh
	if source_mat != null:
		proxy_mi.set_surface_override_material(0, source_mat)
	distant_ship.add_child(proxy_mi)

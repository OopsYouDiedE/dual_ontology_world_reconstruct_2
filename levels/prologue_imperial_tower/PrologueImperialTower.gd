extends Node3D
## Master assembly script for the Opening Prologue — Stepped Alley to Imperial Tower.
## Assembles all 9 architectural GLBs and 2 character rigs along the 6-segment SCENE_SPEC.md
## coordinate contract, generates trimesh collisions for all walkable architecture and street
## walls, configures the peacock-blue sky, volumetric golden mist sea, soft glow, and 4 warm
## amber point-light pools (#FFB854), animates the hero & distant airships, exposes Cam1–Cam6
## debug preview switching, mounts 6 narrative beat Area3D triggers + 4 soft-slowdown
## MemoryFadeBoundaryZone side-street triggers, and binds MemoryFadeBoundary.gdshader to every
## node prefixed with "MemoryFade_".

signal prologue_beat_reached(beat_id: String)
signal memory_boundary_approached(zone_id: String, intensity: float)

const StagedCast := preload("res://gameplay/crossing/ProductionCast.gd")
# ShoulderPlayer3D uses physics layer 2. World props/default geometry use layer 1.
const PLAYER_COLLISION_MASK := 1 << 1

const MEMORY_FADE_SHADER_PATH := "res://levels/prologue_imperial_tower/MemoryFadeBoundary.gdshader"
const STREET_SKY_SHADER_PATH := "res://framework/rendering/surfaces/StreetSky.gdshader"
const ARCH_DIR := "res://assets/architecture/prologue/"
const CHAR_DIR := "res://assets/characters/scholar/"

const MEMORY_FADE_PREFIX := "MemoryFade_"
const AVENUE_SPINE_Z := -44.0
const MEMORY_FADE_Z_MIN_OFFSET := 10.0
const MEMORY_FADE_Z_MAX_OFFSET := 22.0

const DETECTIVE_START_POS := Vector3(0.2, 0.0, -2.5)
const DETECTIVE_START_ROT_DEG := Vector3(0.0, 0.0, 0.0)
const DETECTIVE_LEDGE_POS := Vector3(0.65, 2.4, -18.35)
const DETECTIVE_LEDGE_ROT_DEG := Vector3(0.0, -42.0, 0.0)

const WARM_POOL_COLOR := Color(1.0, 0.722, 0.329) # #FFB854

## 4 core warm amber point-light pools (#FFB854) synchronized with tools/prologue_modeling/render_audit.py.
const WARM_POINT_LIGHT_POOLS: Array[Dictionary] = [
	{"name": "WarmPool_QueerWindow", "pos": Vector3(-2.6, 3.9, -20.0), "energy": 2.4, "range": 7.5, "attenuation": 1.6},
	{"name": "WarmPool_ArchwayLantern", "pos": Vector3(2.2, 8.0, -44.0), "energy": 3.0, "range": 10.0, "attenuation": 1.5},
	{"name": "WarmPool_PavilionChandelier_W", "pos": Vector3(64.0, 9.8, -44.0), "energy": 3.4, "range": 14.0, "attenuation": 1.4},
	{"name": "WarmPool_PavilionChandelier_E", "pos": Vector3(72.0, 9.8, -44.0), "energy": 3.4, "range": 14.0, "attenuation": 1.4},
	{"name": "WarmPool_TowerBrazier_N", "pos": Vector3(146.0, 10.5, -49.0), "energy": 4.6, "range": 18.0, "attenuation": 1.35},
	{"name": "WarmPool_TowerBrazier_S", "pos": Vector3(146.0, 10.5, -39.0), "energy": 4.6, "range": 18.0, "attenuation": 1.35},
]

## Root architecture instances eligible for automatic trimesh physics collisions.
const COLLIDABLE_ARCHITECTURE_ROOTS: PackedStringArray = [
	"SteppedAlleyKit",
	"TimberInn_Lower",
	"TimberInn_Upper",
	"RedBrickTealBuilding_Lower",
	"RedBrickTealBuilding_Upper",
	"ArchwayGate",
	"ImperialAvenueKit",
	"PressPavilion",
	"CeremonialBridge",
	"ImperialTower",
]

## Non-solid decorative / emissive / transparent sub-mesh name fragments skipped during collision generation.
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

@export var detective_start_at_ledge: bool = true
@export var animate_airships: bool = true

## Declarative 6-segment architecture assembly table (Godot coordinates: +X right, +Y up, -Z forward).
## Kept strictly synchronized with tools/prologue_modeling/render_audit.py.
const ARCHITECTURE_MANIFEST: Array[Dictionary] = [
	# Segment 1 — Stepped Alley (Z = 0 -> -42m, Y = 0 -> +5.4m)
	{
		"name": "SteppedAlleyKit",
		"file": ARCH_DIR + "SteppedAlleyKit.glb",
		"pos": Vector3(0.0, 0.0, 0.0),
		"rot_deg": Vector3.ZERO,
		"scale": Vector3.ONE,
	},
	{
		"name": "TimberInn_Lower",
		"file": ARCH_DIR + "TimberInn.glb",
		"pos": Vector3(-7.4, 0.0, -12.0),
		"rot_deg": Vector3.ZERO,
		"scale": Vector3.ONE,
	},
	{
		"name": "TimberInn_Upper",
		"file": ARCH_DIR + "TimberInn.glb",
		"pos": Vector3(-7.4, 2.4, -28.0),
		"rot_deg": Vector3.ZERO,
		"scale": Vector3.ONE,
	},
	{
		"name": "RedBrickTealBuilding_Lower",
		"file": ARCH_DIR + "RedBrickTealBuilding.glb",
		"pos": Vector3(7.4, 0.0, -14.0),
		"rot_deg": Vector3.ZERO,
		"scale": Vector3.ONE,
	},
	{
		"name": "RedBrickTealBuilding_Upper",
		"file": ARCH_DIR + "RedBrickTealBuilding.glb",
		"pos": Vector3(7.4, 2.4, -30.0),
		"rot_deg": Vector3.ZERO,
		"scale": Vector3.ONE,
	},
	# Segment 2 — Low Brick Arch & 90° Right Turn aligned to Imperial Avenue Z = -44m
	{
		"name": "ArchwayGate",
		"file": ARCH_DIR + "ArchwayGate.glb",
		"pos": Vector3(0.0, 5.4, -44.0),
		"rot_deg": Vector3.ZERO,
		"scale": Vector3.ONE,
	},
	# Segment 3 — Imperial Avenue Front (west-end local origin at X = 0 -> spans X = +4..+59m)
	{
		"name": "ImperialAvenueKit",
		"file": ARCH_DIR + "ImperialAvenueKit.glb",
		"pos": Vector3(4.0, 5.4, -44.0),
		"rot_deg": Vector3.ZERO,
		"scale": Vector3.ONE,
	},
	# Segment 4 — Street-Side Press Pavilion (west-end local origin at X = 0 -> spans X = +59..+77m)
	{
		"name": "PressPavilion",
		"file": ARCH_DIR + "PressPavilion.glb",
		"pos": Vector3(59.0, 6.0, -44.0),
		"rot_deg": Vector3.ZERO,
		"scale": Vector3.ONE,
	},
	# Segment 5 — Mist-Sea Ceremonial Bridge (west-end local origin at X = 0 -> spans X = +77..+127m)
	{
		"name": "CeremonialBridge",
		"file": ARCH_DIR + "CeremonialBridge.glb",
		"pos": Vector3(77.0, 6.0, -44.0),
		"rot_deg": Vector3.ZERO,
		"scale": Vector3.ONE,
	},
	# Segment 6 — Imperial Tower & Forecourt (tower centered X = +175m, forecourt meets bridge at X = +127m)
	{
		"name": "ImperialTower",
		"file": ARCH_DIR + "ImperialTower.glb",
		"pos": Vector3(175.0, 8.0, -44.0),
		"rot_deg": Vector3.ZERO,
		"scale": Vector3.ONE,
	},
	# Hero Airborne Landmark — Winged Steam Airship centered in Cam1 sky canyon
	{
		"name": "WingedAirship_Hero",
		"file": ARCH_DIR + "WingedAirship.glb",
		"pos": Vector3(-2.0, 27.5, -32.0),
		"rot_deg": Vector3(5.0, -24.0, -4.0),
		"scale": Vector3.ONE,
	},
	# Distant Horizon Airship near Imperial Tower (framed cleanly away from Cam4 top-left edge)
	{
		"name": "MemoryFade_WingedAirship_Distant",
		"file": ARCH_DIR + "WingedAirship.glb",
		"pos": Vector3(148.0, 68.0, -86.0),
		"rot_deg": Vector3(2.0, 35.0, 0.0),
		"scale": Vector3(1.45, 1.45, 1.45),
	},
]

## Duo staging synchronized with render_audit.py for duo_key.png dialogue framing.
const CHARACTER_MANIFEST: Array[Dictionary] = [
	{
		"name": "DetectiveRig",
		"file": CHAR_DIR + "DetectiveRig.glb",
		"pos": DETECTIVE_LEDGE_POS,
		"rot_deg": DETECTIVE_LEDGE_ROT_DEG,
		"scale": Vector3.ONE,
	},
	{
		"name": "QuerRig",
		"file": CHAR_DIR + "QuerRig.glb",
		"pos": Vector3(-1.25, 2.4, -19.15),
		"rot_deg": Vector3(0.0, 110.0, 0.0),
		"scale": Vector3.ONE,
	},
]

## 6 Narrative beat Area3D triggers along the prologue spine.
const PROLOGUE_BEAT_TRIGGERS: Array[Dictionary] = [
	{"id": "beat_01_alley_airship", "pos": Vector3(0.0, 1.5, -4.5), "size": Vector3(4.2, 4.0, 5.0)},
	{"id": "beat_02_queer_window_ledge", "pos": Vector3(0.0, 3.8, -19.5), "size": Vector3(4.6, 4.0, 6.5)},
	{"id": "beat_03_archway_reveal", "pos": Vector3(2.2, 6.8, -44.0), "size": Vector3(5.0, 4.5, 5.5)},
	{"id": "beat_04_press_pavilion", "pos": Vector3(68.0, 7.6, -44.0), "size": Vector3(16.0, 5.0, 10.0)},
	{"id": "beat_05_ceremonial_bridge", "pos": Vector3(102.0, 8.2, -44.0), "size": Vector3(20.0, 5.5, 11.0)},
	{"id": "beat_06_imperial_tower_gate", "pos": Vector3(152.0, 10.0, -44.0), "size": Vector3(18.0, 6.5, 18.0)},
]

## 4 Side-street MemoryFadeBoundaryZone soft-turnback Area3D volumes (Z = ±10m..±22m from Z = -44m).
## Strictly non-blocking (no invisible walls): provides gentle deceleration + diegetic sketch turnback cue.
const MEMORY_FADE_BOUNDARY_ZONES: Array[Dictionary] = [
	{"id": "MemoryFadeBoundaryZone_NW", "pos": Vector3(20.0, 7.5, -60.0), "size": Vector3(14.0, 6.0, 12.0)},
	{"id": "MemoryFadeBoundaryZone_NE", "pos": Vector3(44.0, 7.5, -60.0), "size": Vector3(14.0, 6.0, 12.0)},
	{"id": "MemoryFadeBoundaryZone_SW", "pos": Vector3(20.0, 7.5, -28.0), "size": Vector3(14.0, 6.0, 12.0)},
	{"id": "MemoryFadeBoundaryZone_SE", "pos": Vector3(44.0, 7.5, -28.0), "size": Vector3(14.0, 6.0, 12.0)},
]

## Flanking newsprint-sketch memory boundary blocks (placed outside the main spine).
const MEMORY_FADE_SILHOUETTES: Array[Dictionary] = [
	{"name": "MemoryFade_AlleyWest_01", "pos": Vector3(-20.0, 4.0, -10.0), "size": Vector3(10.0, 16.0, 14.0)},
	{"name": "MemoryFade_AlleyWest_02", "pos": Vector3(-21.5, 6.0, -28.0), "size": Vector3(12.0, 18.0, 16.0)},
	{"name": "MemoryFade_AlleyEast_01", "pos": Vector3(20.0, 4.0, -12.0), "size": Vector3(10.0, 17.0, 14.0)},
	{"name": "MemoryFade_AvenueNorth_01", "pos": Vector3(24.0, 8.0, -64.0), "size": Vector3(18.0, 20.0, 12.0)},
	{"name": "MemoryFade_AvenueNorth_02", "pos": Vector3(48.0, 9.0, -66.0), "size": Vector3(16.0, 22.0, 12.0)},
	{"name": "MemoryFade_AvenueSouth_01", "pos": Vector3(26.0, 8.0, -24.0), "size": Vector3(18.0, 19.0, 12.0)},
	{"name": "MemoryFade_AvenueSouth_02", "pos": Vector3(50.0, 9.0, -22.0), "size": Vector3(16.0, 21.0, 12.0)},
]

## 7 Audit camera definitions synchronized with tools/prologue_modeling/render_audit.py.
const AUDIT_CAMERAS: Array[Dictionary] = [
	{
		"name": "Cam1AlleyAirship",
		"pos": Vector3(0.0, 1.8, -2.5),
		"target": Vector3(-0.5, 14.5, -28.0),
		"fov": 66.0,
	},
	{
		"name": "Cam2WindowLedge",
		"pos": Vector3(1.55, 3.85, -16.8),
		"target": Vector3(-1.9, 3.45, -20.0),
		"fov": 52.0,
	},
	{
		"name": "Cam3ArchTurnTower",
		"pos": Vector3(1.1, 7.0, -44.0),
		"target": Vector3(175.0, 40.0, -44.0),
		"fov": 62.0,
	},
	{
		"name": "Cam4BridgeTower",
		"pos": Vector3(79.0, 9.2, -43.5),
		"target": Vector3(175.0, 38.5, -44.0),
		"fov": 72.0,
	},
	{
		"name": "Cam5AvenueMemory",
		"pos": Vector3(14.0, 7.8, -43.0),
		"target": Vector3(68.0, 10.0, -44.0),
		"fov": 58.0,
	},
	{
		"name": "Cam6PavilionInterior",
		"pos": Vector3(61.5, 7.8, -44.0),
		"target": Vector3(125.0, 16.0, -44.0),
		"fov": 58.0,
	},
	{
		"name": "Cam7AerialSpine",
		"pos": Vector3(-62.0, 64.0, -148.0),
		"target": Vector3(86.0, 32.0, -42.0),
		"fov": 71.0,
	},
]

var _memory_fade_shader: Shader = null
var _loaded_assets: PackedStringArray = PackedStringArray()
var _skipped_assets: PackedStringArray = PackedStringArray()
var _audit_cameras: Array[Camera3D] = []
var _airship_tracks: Array[Dictionary] = []
var _triggered_beats: Dictionary = {}
var _active_boundary_occupants: Dictionary = {}
var _generated_collision_count: int = 0
var _memory_fade_bound_count: int = 0
var _anim_time: float = 0.0


func _ready() -> void:
	_memory_fade_shader = _load_shader_safe(MEMORY_FADE_SHADER_PATH)
	_configure_atmosphere_and_lighting()
	_build_warm_point_light_pools()
	_build_three_layer_mist_sea()
	_assemble_manifest_group("Architecture", ARCHITECTURE_MANIFEST)
	_generated_collision_count = _generate_architecture_collisions()
	if OS.get_cmdline_user_args().has("--prologue-cloud-review"):
		preload("res://levels/prologue_imperial_tower/CloudPrologueReview.gd").apply(self)
	_assemble_manifest_group("Characters", CHARACTER_MANIFEST)
	set_detective_at_window_ledge(detective_start_at_ledge)
	_build_memory_fade_silhouettes()
	_build_prologue_beat_triggers()
	_build_memory_fade_boundary_zones()
	_setup_audit_cameras()
	_register_airship_tracks()
	_memory_fade_bound_count = apply_memory_fade_to_prefixed_nodes(self)
	switch_audit_camera(active_audit_camera_index)
	print("[PrologueImperialTower] Assembly complete: loaded=%d, pending_skipped=%d, collisions=%d, memory_fade_meshes=%d, warm_lights=%d, cameras=%d, beats=%d, fade_zones=%d" % [
		_loaded_assets.size(),
		_skipped_assets.size(),
		_generated_collision_count,
		_memory_fade_bound_count,
		WARM_POINT_LIGHT_POOLS.size(),
		_audit_cameras.size(),
		PROLOGUE_BEAT_TRIGGERS.size(),
		MEMORY_FADE_BOUNDARY_ZONES.size(),
	])


func _process(delta: float) -> void:
	if not animate_airships or _airship_tracks.is_empty():
		return
	_anim_time += delta
	for track in _airship_tracks:
		var node: Node3D = track["node"]
		if not is_instance_valid(node):
			continue
		var phase: float = track["phase"]
		var bob_amp: float = track["bob_amp"]
		var drift_amp: float = track["drift_amp"]
		var speed: float = track["speed"]
		var base_pos: Vector3 = track["base_pos"]
		var base_rot: Vector3 = track["base_rot"]
		var forward_dir: Vector3 = track["forward_dir"]

		var t := _anim_time * speed + phase
		var vertical_bob := sin(t) * bob_amp
		var cruise_drift := sin(t * 0.35) * drift_amp
		node.position = base_pos + forward_dir * cruise_drift + Vector3(0.0, vertical_bob, 0.0)
		node.rotation_degrees = base_rot + Vector3(
			cos(t * 0.85) * 1.4,
			sin(t * 0.28) * 1.8,
			sin(t * 0.65) * 1.1
		)
		var propellers: Array = track["propellers"]
		for prop in propellers:
			if is_instance_valid(prop):
				(prop as Node3D).rotate_z(delta * 8.5)


func _physics_process(delta: float) -> void:
	if _active_boundary_occupants.is_empty():
		return
	for zone_id in _active_boundary_occupants.keys():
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
			# Fallback for CharacterBody3D consumers without a controller movement hook.
			var damp := clampf(1.0 - intensity * 2.6 * delta, 0.35, 1.0)
			cb.velocity.x *= damp
			cb.velocity.z *= damp
			if intensity > 0.72:
				var back_dir_z := signf(AVENUE_SPINE_Z - cb.global_position.z)
				cb.velocity.z += back_dir_z * (intensity - 0.72) * 8.5 * delta
			memory_boundary_approached.emit(String(zone_id), intensity)
		if bodies.is_empty():
			_active_boundary_occupants.erase(zone_id)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		var idx := int(key_event.keycode) - KEY_1 + 1
		if idx >= 1 and idx <= AUDIT_CAMERAS.size():
			active_audit_camera_index = idx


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
	return _audit_cameras[index - 1]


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
	if intensity > 0.0 and world_pos.x >= 4.0 and world_pos.x <= 59.0:
		var ns := "N" if world_pos.z < AVENUE_SPINE_Z else "S"
		var ew := "W" if world_pos.x < 32.0 else "E"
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
		"memory_fade_shader_ready": _memory_fade_shader != null,
		"generated_collision_count": _generated_collision_count,
		"memory_fade_bound_count": _memory_fade_bound_count,
		"warm_light_pool_count": WARM_POINT_LIGHT_POOLS.size(),
		"audit_camera_count": _audit_cameras.size(),
		"animated_airships": _airship_tracks.size(),
		"beat_trigger_count": PROLOGUE_BEAT_TRIGGERS.size(),
		"memory_boundary_zone_count": MEMORY_FADE_BOUNDARY_ZONES.size(),
	}


func _generate_architecture_collisions() -> int:
	var arch := get_node_or_null("Architecture")
	if arch == null:
		return 0
	var created := 0
	for root_name in COLLIDABLE_ARCHITECTURE_ROOTS:
		var root_node := arch.get_node_or_null(root_name)
		if root_node == null:
			continue
		created += _create_trimesh_collisions_recursive(root_node)
	return created


func _create_trimesh_collisions_recursive(node: Node) -> int:
	if String(node.name).begins_with(MEMORY_FADE_PREFIX):
		return 0
	var created := 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if _should_generate_collision_for_mesh(mi):
			if mi.name == &"Avenue_North02EntranceLanding":
				var hull := mi.get_aabb()
				var body := StaticBody3D.new()
				var collision := CollisionShape3D.new()
				var solid := BoxShape3D.new()
				solid.size = hull.size
				mi.add_child(body)
				collision.position = hull.get_center()
				collision.shape = solid
				body.add_child(collision)
			else:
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


func _compute_avenue_fade_intensity(world_pos: Vector3) -> float:
	var lateral := absf(world_pos.z - AVENUE_SPINE_Z)
	return clampf(
		(lateral - MEMORY_FADE_Z_MIN_OFFSET) / maxf(0.01, MEMORY_FADE_Z_MAX_OFFSET - MEMORY_FADE_Z_MIN_OFFSET),
		0.0,
		1.0
	)


func _build_prologue_beat_triggers() -> void:
	var root := _ensure_container("PrologueBeatTriggers")
	for spec in PROLOGUE_BEAT_TRIGGERS:
		var beat_id := String(spec["id"])
		if root.get_node_or_null(beat_id) != null:
			continue
		var area := Area3D.new()
		area.name = beat_id
		area.position = spec["pos"]
		area.monitoring = true
		area.monitorable = false
		area.collision_mask = PLAYER_COLLISION_MASK
		area.set_meta(&"beat_id", beat_id)

		var shape_node := CollisionShape3D.new()
		shape_node.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = spec["size"]
		shape_node.shape = box
		area.add_child(shape_node)

		area.body_entered.connect(_on_beat_trigger_body_entered.bind(beat_id))
		root.add_child(area)


func _on_beat_trigger_body_entered(body: Node3D, beat_id: String) -> void:
	# Generated architecture and props cannot reach a story beat.
	if not body is CharacterBody3D or _triggered_beats.has(beat_id):
		return
	_triggered_beats[beat_id] = true
	prologue_beat_reached.emit(beat_id)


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
	if not body is CharacterBody3D:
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


## Fade resists movement away from the avenue while preserving tangential and
## returning input. A positive speed floor keeps this a cue, never a wall.
func _modify_fade_motion(body: ShoulderPlayer3D, target: Vector2) -> Vector2:
	for occupants in _active_boundary_occupants.values():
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
	if body is ShoulderPlayer3D:
		var active_elsewhere := false
		for occupants_in_zone in _active_boundary_occupants.values():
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


func _assemble_manifest_group(container_name: String, manifest: Array[Dictionary]) -> void:
	var container := _ensure_container(container_name)
	for entry in manifest:
		var node_name := String(entry["name"])
		if container.get_node_or_null(node_name) != null:
			continue
		var asset_path := String(entry["file"])
		if not ResourceLoader.exists(asset_path):
			_skipped_assets.append(asset_path)
			print("[PrologueImperialTower] Pending asset (skipped): %s" % asset_path)
			continue
		var res := load(asset_path)
		if res is PackedScene:
			var inst := (res as PackedScene).instantiate()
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
		else:
			_skipped_assets.append(asset_path)
			push_warning("[PrologueImperialTower] Asset is not a PackedScene: %s" % asset_path)


func _register_airship_tracks() -> void:
	_airship_tracks.clear()
	var arch := get_node_or_null("Architecture")
	if arch == null:
		return
	var specs := [
		{"name": "WingedAirship_Hero", "phase": 0.0, "bob_amp": 0.55, "drift_amp": 2.8, "speed": 0.42},
		{"name": "MemoryFade_WingedAirship_Distant", "phase": 2.1, "bob_amp": 0.95, "drift_amp": 5.5, "speed": 0.26},
	]
	for spec in specs:
		var ship := arch.get_node_or_null(String(spec["name"])) as Node3D
		if ship == null:
			continue
		var yaw_rad := deg_to_rad(ship.rotation_degrees.y)
		var forward_dir := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad)).normalized()
		var propellers: Array[Node3D] = []
		for child in ship.find_children("*", "Node3D", true, false):
			var lower := String(child.name).to_lower()
			if "prop" in lower or "rotor" in lower or "fan" in lower:
				propellers.append(child as Node3D)
		_airship_tracks.append({
			"node": ship,
			"base_pos": ship.position,
			"base_rot": ship.rotation_degrees,
			"forward_dir": forward_dir,
			"phase": float(spec["phase"]),
			"bob_amp": float(spec["bob_amp"]),
			"drift_amp": float(spec["drift_amp"]),
			"speed": float(spec["speed"]),
			"propellers": propellers,
		})


func _build_warm_point_light_pools() -> void:
	var root := _ensure_container("WarmLightPools")
	for spec in WARM_POINT_LIGHT_POOLS:
		var light_name := String(spec["name"])
		if root.get_node_or_null(light_name) != null:
			continue
		var omni := OmniLight3D.new()
		omni.name = light_name
		omni.position = spec["pos"]
		omni.light_color = WARM_POOL_COLOR
		omni.light_energy = float(spec["energy"])
		omni.omni_range = float(spec["range"])
		omni.omni_attenuation = float(spec["attenuation"])
		omni.shadow_enabled = false
		root.add_child(omni)


func _configure_atmosphere_and_lighting() -> void:
	# Seamless peacock-blue sky (#165E7A zenith -> #3E9EB5 mid -> #F2D399 golden horizon)
	# + volumetric golden mist sea + soft cinematic glow (threshold 1.15)
	var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.08
	env.tonemap_white = 4.6

	var sky := Sky.new()
	var sky_shader := _load_shader_safe(STREET_SKY_SHADER_PATH)
	if sky_shader != null:
		var sky_mat := ShaderMaterial.new()
		sky_mat.shader = sky_shader
		sky_mat.set_shader_parameter(&"zenith", Color(0.086, 0.369, 0.478))   # #165E7A deep peacock blue
		sky_mat.set_shader_parameter(&"horizon", Color(0.949, 0.827, 0.600))  # #F2D399 warm golden horizon
		sky_mat.set_shader_parameter(&"cloud", Color(1.0, 0.965, 0.890))      # soft sunlit cumulus
		sky_mat.set_shader_parameter(&"ground", Color(0.835, 0.790, 0.715))
		sky_mat.set_shader_parameter(&"coverage", 0.38)
		sky.sky_material = sky_mat
	else:
		var proc_sky := ProceduralSkyMaterial.new()
		proc_sky.sky_top_color = Color(0.086, 0.369, 0.478)
		proc_sky.sky_horizon_color = Color(0.949, 0.827, 0.600)
		proc_sky.ground_horizon_color = Color(0.835, 0.790, 0.715)
		proc_sky.ground_bottom_color = Color(0.640, 0.600, 0.540)
		sky.sky_material = proc_sky
	env.sky = sky

	# Cool, restrained shadow ambient to sharpen contrast with dramatic golden sun & warm point pools
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.54
	env.ambient_light_color = Color(0.42, 0.66, 0.78)
	env.ambient_light_energy = 0.48

	# Exponential + height golden mist sea (safe across Forward+ and Compatibility / headless)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.965, 0.875, 0.715)
	env.fog_light_energy = 1.12
	env.fog_density = 0.0022
	env.fog_sun_scatter = 0.48
	env.fog_height = 2.2
	env.fog_height_density = 0.028
	env.fog_sky_affect = 0.30

	# Volumetric golden mist & cinematic soft glow (auto-guarded in headless dummy mode)
	var can_use_volumetrics := (
		DisplayServer.get_name() != "headless"
		and RenderingServer.get_current_rendering_method() == "forward_plus"
	)
	env.volumetric_fog_enabled = can_use_volumetrics
	env.volumetric_fog_density = 0.0075
	env.volumetric_fog_albedo = Color(0.975, 0.905, 0.765)
	env.volumetric_fog_emission = Color(0.955, 0.825, 0.585)
	env.volumetric_fog_emission_energy = 0.09
	env.volumetric_fog_anisotropy = 0.56
	env.volumetric_fog_length = 185.0

	env.glow_enabled = true
	env.glow_hdr_threshold = 1.15
	env.glow_intensity = 0.42
	env.glow_strength = 0.68
	env.glow_bloom = 0.14
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.adjustment_enabled = true
	env.adjustment_saturation = 0.96
	env.adjustment_contrast = 1.07
	env.adjustment_brightness = 1.01

	world_env.environment = env

	# Dramatic late-afternoon oblique key sun (35° elevation, warm gold #FFD99E)
	var key_sun := get_node_or_null("KeySun") as DirectionalLight3D
	if key_sun == null:
		key_sun = DirectionalLight3D.new()
		key_sun.name = "KeySun"
		add_child(key_sun)
	key_sun.light_color = Color(1.0, 0.85, 0.62)
	key_sun.light_energy = 2.85
	key_sun.shadow_enabled = true
	key_sun.shadow_bias = 0.04
	key_sun.shadow_normal_bias = 1.4
	key_sun.directional_shadow_max_distance = 260.0
	key_sun.rotation_degrees = Vector3(-35.0, -38.0, 0.0)


func _build_three_layer_mist_sea() -> void:
	var mist_root := _ensure_container("MistLayers")
	if mist_root.get_child_count() > 0:
		return

	var layers: Array[Dictionary] = [
		{"name": "MistLayer_DeepAbyss", "y": -11.5, "alpha": 0.94, "color": Color(0.86, 0.88, 0.89)},
		{"name": "MistLayer_MidSea", "y": -5.5, "alpha": 0.56, "color": Color(0.96, 0.90, 0.78)},
		{"name": "MistLayer_UpperVeil", "y": 1.4, "alpha": 0.28, "color": Color(0.99, 0.94, 0.83)},
	]

	for layer in layers:
		var mesh_inst := MeshInstance3D.new()
		mesh_inst.name = String(layer["name"])
		var plane := PlaneMesh.new()
		# The upper veil belongs over the distant bridge and basin, not between
		# the camera and the player at the low alley spawn.
		var is_upper_veil := mesh_inst.name == &"MistLayer_UpperVeil"
		plane.size = Vector2(250.0, 150.0) if is_upper_veil else Vector2(560.0, 420.0)
		mesh_inst.mesh = plane
		mesh_inst.position = Vector3(143.0 if is_upper_veil else 115.0, float(layer["y"]), -44.0)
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

	for item in MEMORY_FADE_SILHOUETTES:
		var mi := MeshInstance3D.new()
		mi.name = String(item["name"])
		var box := BoxMesh.new()
		box.size = item["size"]
		mi.mesh = box
		mi.position = item["pos"]
		fade_root.add_child(mi)


func _setup_audit_cameras() -> void:
	var cam_root := _ensure_container("AuditCameras")
	_audit_cameras.clear()
	for idx in range(AUDIT_CAMERAS.size()):
		var spec: Dictionary = AUDIT_CAMERAS[idx]
		var cam_name := String(spec["name"])
		var cam := cam_root.get_node_or_null(cam_name) as Camera3D
		if cam == null:
			cam = Camera3D.new()
			cam.name = cam_name
			cam_root.add_child(cam)
		cam.position = spec["pos"]
		cam.fov = float(spec["fov"])
		cam.near = 0.1
		cam.far = 1800.0
		cam.look_at(spec["target"], Vector3.UP)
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


func _apply_memory_fade_recursive(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mat := ShaderMaterial.new()
		mat.shader = _memory_fade_shader
		mat.set_shader_parameter(&"spine_a0", Vector2(0.0, 0.0))
		mat.set_shader_parameter(&"spine_a1", Vector2(0.0, AVENUE_SPINE_Z))
		mat.set_shader_parameter(&"spine_b0", Vector2(0.0, AVENUE_SPINE_Z))
		mat.set_shader_parameter(&"spine_b1", Vector2(175.0, AVENUE_SPINE_Z))
		mat.set_shader_parameter(&"fade_start", MEMORY_FADE_Z_MIN_OFFSET)
		mat.set_shader_parameter(&"fade_end", 24.0)
		mat.set_shader_parameter(&"fog_end", 44.0)
		var source_mat: Material = mi.get_active_material(0)
		if source_mat is StandardMaterial3D:
			var std := source_mat as StandardMaterial3D
			mat.set_shader_parameter(&"albedo_color", std.albedo_color)
			if std.albedo_texture != null:
				mat.set_shader_parameter(&"base_texture", std.albedo_texture)
			mat.set_shader_parameter(&"base_roughness", std.roughness)
			mat.set_shader_parameter(&"base_metallic", std.metallic)
		mi.material_override = mat
		count += 1
	for child in node.get_children():
		count += _apply_memory_fade_recursive(child)
	return count

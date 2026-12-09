extends SceneTree
## Builds res://levels/chapter1/chapter1_north_wing/chapter1_north_wing.tscn — Formal Chapter 1 North Wing
## (N-01 Porch & Sea Gallery + Obs Glass -> N-02 Sunken Archive & Pump Floodgate ->
## Loop Corridor -> N-03 Stopped Clocks -> N-03 Anchored Duty Room).
## Uses ArchBuilder pieces (SmartFloorZone3D, SmartWall3D, SmartStair3D, LevelMover3D),
## Env*3D field nodes, EnvSensor3D instruments, and StagedTeammate3D routes.
## Run: Godot --headless --path . -s res://levels/chapter1/chapter1_north_wing/build_north_wing.gd

const OUT := "res://levels/chapter1/chapter1_north_wing/chapter1_north_wing.tscn"
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Wall := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const FloorZone := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const Stair := preload("res://world/building/recipes/Stairs/SmartStair3D.gd")
const Mover := preload("res://world/structure/LevelMover3D.gd")
const Note := preload("res://world/structure/LevelNote3D.gd")
const RoomLight := preload("res://world/structure/RoomLight3D.gd")
const Climate := preload("res://world/environment/EnvClimate3D.gd")
const Pocket := preload("res://world/environment/EnvGaussPocket3D.gd")
const Leak := preload("res://world/environment/EnvLeakSource3D.gd")
const Tide := preload("res://world/environment/EnvFloorTide3D.gd")
const Metric := preload("res://world/environment/EnvMetricZone3D.gd")
const Boundary := preload("res://world/environment/EnvBoundaryEmitter3D.gd")
const AnchorZone := preload("res://world/environment/EnvAnchorZone3D.gd")
const Loop := preload("res://world/environment/EnvLoopCorridor3D.gd")
const Custodian := preload("res://world/environment/CustodianPresence3D.gd")
const Volume := preload("res://world/environment/EnvVolumeItem3D.gd")
const Clock := preload("res://world/instruments/CorridorClock3D.gd")
const Glass := preload("res://world/instruments/GlassPane3D.gd")
const Latch := preload("res://world/instruments/EnvLatch3D.gd")
const Route := preload("res://world/actors/ActorRoute3D.gd")
const Beat := preload("res://world/actors/ActorBeat3D.gd")
const Teammate := preload("res://gameplay/crew/StagedTeammate3D.gd")
const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")
const LevelScript := preload("res://levels/chapter1/chapter1_north_wing/Chapter1NorthWingLevel.gd")
const EnvAudit := preload("res://framework/level/AcademyEnvironmentAudit.gd")

const H := 3.6

var scene: Node3D

func _initialize() -> void:
	build.call_deferred()

func own(n: Node) -> void:
	n.owner = scene
	for c in n.get_children():
		own(c)

func put(parent: Node, n: Node, node_name: String, pos := Vector3.ZERO, yaw := 0.0) -> Node:
	n.name = node_name
	if n is Node3D:
		n.position = pos
		n.rotation.y = yaw
	parent.add_child(n)
	own(n)
	return n

func group(node_name: String) -> Node3D:
	var g := scene.get_node_or_null(node_name) as Node3D
	if g == null:
		g = put(scene, Node3D.new(), node_name)
	return g

func rect(w: float, d: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-w / 2.0, -d / 2.0), Vector2(w / 2.0, -d / 2.0), Vector2(w / 2.0, d / 2.0), Vector2(-w / 2.0, d / 2.0)])

func wall(node_name: String, a: Vector2, b: Vector2, openings := [], y := 0.0, height := H, mat: Material = null) -> Node3D:
	var w = Wall.new()
	w.start_point = Vector3.ZERO
	w.end_point = Vector3(b.x - a.x, 0.0, b.y - a.y)
	w.wall_height = height
	w.wall_thickness = 0.22
	w.grid_snap = 0.0
	w.skirting_enabled = true
	if mat != null:
		w.wall_material = mat
	var ops: Array[Dictionary] = []
	for o in openings:
		var d := {"from": o[0] - o[1] / 2.0, "to": o[0] + o[1] / 2.0, "bottom": o[2], "top": o[3]}
		if o.size() > 4:
			d["open"] = o[4]
		ops.append(d)
	w.openings = ops
	return put(group("Walls"), w, node_name, Vector3(a.x, y, a.y))

func floor_room(room_id: String, x0: float, z0: float, x1: float, z1: float, y := 0.0, ceil_h := H, col := Color(0.28, 0.31, 0.35), ceiling := true) -> Node3D:
	var f = FloorZone.new()
	f.room_id = room_id
	f.polygon = rect(x1 - x0, z1 - z0)
	f.floor_thickness = 0.16
	f.show_grid = false
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.88
	f.floor_material = m
	f.ceiling_enabled = ceiling
	f.ceiling_height = ceil_h
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.21, 0.20, 0.18)
	cm.roughness = 0.94
	f.ceiling_material = cm
	return put(group("Floors"), f, "Floor_" + room_id, Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5))

func lamp(node_name: String, pos: Vector3, kind := "lamp") -> void:
	var l = RoomLight.new()
	l.kind = kind
	l.omni_range = 8.5 if kind == "lamp" else 6.0
	l.light_energy = 1.4 if kind == "lamp" else 2.2
	l.shadow_enabled = kind == "lamp"
	put(group("Lamps"), l, node_name, pos)

func note_plaque(num: String, title: String, body: String, pos: Vector3, yaw := 0.0) -> Node3D:
	var n = Note.new()
	n.number = num
	n.title = title
	n.body = body
	n.show_in_game = true
	n.plaque_size = Vector2(1.1, 0.7)
	n.stand_height = 0.9
	return put(group("Notes"), n, "Plate_" + num, pos, yaw)

func add_volume_item(item_name: String, vclass: String, pos: Vector3, mat_preset: String, sz: Vector3) -> Node3D:
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	box.mesh = bm
	box.material_override = FurnitureCatalog.material(mat_preset)
	put(group("Props"), box, item_name, pos)
	var v = Volume.new()
	v.volume_class = vclass
	put(box, v, "VolumeTag", Vector3(0, sz.y * 0.5, 0))
	return box

func door_mover(node_name: String, pos: Vector3, yaw: float, size: Vector3, rot_deg := Vector3(0, 95, 0), offset := Vector3.ZERO, preset := "walnut_matte") -> Node3D:
	var mv = Mover.new()
	mv.open_offset = offset
	mv.open_rotation_degrees = rot_deg
	mv.duration = 0.8
	mv.plan_size = Vector2(size.x, size.z)
	put(group("Movers"), mv, node_name, pos, yaw)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = FurnitureCatalog.material(preset)
	put(mv, mi, "Panel", Vector3(size.x * 0.5, size.y * 0.5, 0.0) if rot_deg != Vector3.ZERO else Vector3(0, size.y * 0.5, 0))
	var sb := AnimatableBody3D.new()
	sb.sync_to_physics = false
	put(mv, sb, "Collider", mi.position)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	put(sb, cs, "Shape")
	return mv

func build() -> void:
	scene = Structure.new()
	scene.name = "Chapter1NorthWing"
	scene.template_id = "chapter1_north_wing"
	scene.room_label = "North Wing N-01 ~ N-03"

	var wall_stone := FurnitureCatalog.material("slate_honed")
	var wall_oak := FurnitureCatalog.material("oak_aged")

	# ── N-01 Porch (x: 0..8, z: 28..40, y=0) ──
	floor_room("n01_porch", 0, 28, 8, 40, 0.0, H, Color(0.28, 0.30, 0.34))
	wall("N01_South", Vector2(0, 40), Vector2(8, 40), [], 0.0, H, wall_stone)
	wall("N01_West", Vector2(0, 28), Vector2(0, 40), [], 0.0, H, wall_stone)
	# North end faces N-02 pit through a barred slit window; players bypass East.
	wall("N01_NorthBarred", Vector2(0, 28), Vector2(8, 28), [[4.0, 2.2, 1.3, 2.6, false]], 0.0, H, wall_stone)
	wall("N01_EastPorch", Vector2(8, 28), Vector2(8, 40), [[4.0, 2.4, 0.0, 2.8, true]], 0.0, H, wall_oak)
	lamp("Lamp_N01_Porch", Vector3(4.0, 3.0, 34.0))
	note_plaque("N01", "N-01 北翼门廊", "北翼例行登记廊；N-02 正门机件卡死，需经海侧与玻璃观测廊绕行进入上层。", Vector3(6.2, 0.0, 29.0), 0.0)

	# ── N-01 Sea Gallery (x: 8..22, z: 28..35, y=0) ──
	floor_room("n01_sea_gallery", 8, 28, 22, 35, 0.0, H, Color(0.26, 0.31, 0.33))
	wall("N01_SeaSouth", Vector2(8, 35), Vector2(22, 35), [], 0.0, H, wall_oak)
	wall("N01_SeaNorth", Vector2(8, 28), Vector2(22, 28), [[6.0, 3.0, 0.9, 2.8, true]], 0.0, H, wall_stone)
	wall("N01_ObsEntry", Vector2(22, 28), Vector2(22, 35), [[3.5, 2.4, 0.0, 2.8, true]], 0.0, H, wall_oak)
	var sea_win = Glass.new()
	sea_win.size = Vector2(3.0, 1.9)
	sea_win.exterior = true
	sea_win.reflect = true
	put(group("Instruments"), sea_win, "N01_SeaWindow", Vector3(14.0, 1.85, 28.0), 0.0)
	var shutter = door_mover("SeaShutter_N01", Vector3(14.0, 0.9, 28.18), 0.0, Vector3(3.1, 1.9, 0.08), Vector3.ZERO, Vector3(0, 1.85, 0), "walnut_varnish")
	shutter.start_open = true
	lamp("Lamp_N01_Sea", Vector3(15.0, 3.0, 31.8))
	lamp("Win_N01_Sea", Vector3(14.0, 2.2, 26.8), "window")

	# ── N-01 Obs Glass Ramp Corridor (x: 22..26, z: 20..35, y=0 -> +2.4) ──
	floor_room("n01_obs_glass", 22, 20, 26, 35, 0.0, 5.2, Color(0.25, 0.28, 0.31))
	wall("Obs_East", Vector2(26, 20), Vector2(26, 35), [], 0.0, 5.2, wall_stone)
	wall("Obs_South", Vector2(22, 35), Vector2(26, 35), [], 0.0, 5.2, wall_stone)
	wall("Obs_WestLower", Vector2(22, 20), Vector2(22, 28), [[3.5, 4.0, 0.8, 2.8, false]], 0.0, 5.2, wall_stone)
	wall("Obs_NorthLower", Vector2(22, 20), Vector2(26, 20), [], 0.0, 2.4, wall_stone)
	wall("Obs_NorthUpper", Vector2(22, 20), Vector2(26, 20), [[2.0, 2.4, 0.0, 2.5, true]], 2.4, 2.8, wall_stone)
	var obs_glass = Glass.new()
	obs_glass.size = Vector2(4.0, 2.0)
	obs_glass.reflect = true
	obs_glass.exterior = false
	put(group("Instruments"), obs_glass, "N01_ObsGlass", Vector3(22.0, 1.8, 23.5), PI / 2.0)
	var obs_stair = Stair.new()
	obs_stair.start_point = Vector3.ZERO
	obs_stair.end_point = Vector3(0.0, 2.4, -5.8)
	obs_stair.stair_width = 1.8
	obs_stair.has_left_railing = true
	obs_stair.has_right_railing = true
	obs_stair.stair_material = wall_oak
	put(group("Walls"), obs_stair, "ObsGlassStair", Vector3(24.0, 0.0, 27.6))
	lamp("Lamp_N01_Obs", Vector3(24.0, 4.1, 24.5))

	# ── N-02 Sunken Archive Pit (x: 8..22, z: 16..28, y=0) & Upper Ring (x: 8..26, z: 10..16 & 22..26, z: 16..20, y=2.4) ──
	floor_room("n02_archive_pit", 8, 16, 22, 28, 0.0, 5.6, Color(0.24, 0.25, 0.28))
	floor_room("n02_upper_ring", 8, 10, 26, 16, 2.4, 3.2, Color(0.32, 0.29, 0.25), false)
	floor_room("n02_upper_bridge", 22, 16, 26, 20, 2.4, 3.2, Color(0.32, 0.29, 0.25), false)
	var west_stair = Stair.new()
	west_stair.start_point = Vector3.ZERO
	west_stair.end_point = Vector3(0.0, -2.4, 5.2)
	west_stair.stair_width = 1.6
	west_stair.has_left_railing = true
	west_stair.has_right_railing = true
	west_stair.stair_material = wall_oak
	put(group("Walls"), west_stair, "N02_WestStair", Vector3(10.0, 2.4, 16.2))
	wall("N02_West", Vector2(8, 10), Vector2(8, 28), [], 0.0, 5.6, wall_stone)
	wall("N02_EastUpper", Vector2(26, 10), Vector2(26, 20), [], 2.4, 3.2, wall_stone)
	wall("N02_PitEastWall", Vector2(22, 16), Vector2(22, 20), [], 0.0, 2.4, wall_stone)
	wall("N02_PitNorthWall", Vector2(12, 16), Vector2(22, 16), [], 0.0, 2.4, wall_stone)
	# Upper North Divider -> connects to N-02 Loop Corridor (main door latched at x=15, detour east at x=21)
	wall("N02_UpperNorth", Vector2(8, 10), Vector2(26, 10), [[7.0, 1.6, 0.0, 2.4, false], [13.0, 1.8, 0.0, 2.4, true]], 2.4, 3.2, wall_stone)
	var door_n02_latch = door_mover("Door_N02_North", Vector3(14.2, 2.4, 10.0), 0.0, Vector3(1.6, 2.4, 0.14), Vector3(0, -95, 0))
	var latch_n02 = Latch.new()
	latch_n02.wake_threshold = 0.28
	put(door_n02_latch, latch_n02, "Latch", Vector3(0.8, 1.1, 0.25))
	var bolt_n02 := MeshInstance3D.new()
	var bm_bolt := BoxMesh.new(); bm_bolt.size = Vector3(0.2, 0.06, 0.06)
	bolt_n02.mesh = bm_bolt
	bolt_n02.material_override = FurnitureCatalog.material("brass_antique")
	put(latch_n02, bolt_n02, "Bolt")
	door_mover("SeaFloodGate_N02", Vector3(24.0, 2.4, 13.5), 0.0, Vector3(2.2, 2.4, 0.24), Vector3.ZERO, Vector3(0, -2.2, 0), "iron_wrought")
	lamp("Lamp_N02_Pit", Vector3(15.0, 4.8, 22.0))
	lamp("Lamp_N02_UpperW", Vector3(11.5, 4.9, 13.0))
	lamp("Lamp_N02_UpperE", Vector3(19.5, 4.9, 13.0))
	lamp("Lamp_N02_Pump", Vector3(24.0, 4.9, 13.0))
	note_plaque("N02", "N-02 下沉档案廊", "中央档案区有异常空腔，取走总册后须以邻近同档重物补位；上层东侧为配重泵阀台。", Vector3(11.2, 2.4, 15.2), 0.0)

	# Replacements outside N02_ArchiveZone (for F5 audit!)
	add_volume_item("Repl_N02_Small", "small", Vector3(18.6, 0.7, 21.0), "brass_antique", Vector3(0.22, 0.14, 0.22))
	add_volume_item("Repl_N02_Medium", "medium", Vector3(18.6, 0.7, 22.0), "oak_aged", Vector3(0.36, 0.24, 0.30))
	add_volume_item("Repl_N02_Large", "large", Vector3(18.6, 0.7, 23.0), "iron_wrought", Vector3(0.55, 0.42, 0.45))

	# ── N-02 Loop Corridor (x: 12..24, z: 2..10, y=2.4) ──
	floor_room("n02_loop", 12, 2, 24, 10, 2.4, 3.2, Color(0.27, 0.27, 0.30))
	wall("Loop_West", Vector2(12, 2), Vector2(12, 10), [], 2.4, 3.2, wall_stone)
	wall("Loop_North", Vector2(12, 2), Vector2(24, 2), [], 2.4, 3.2, wall_stone)
	wall("Loop_East", Vector2(24, 2), Vector2(24, 10), [[4.0, 2.0, 0.0, 2.4, true]], 2.4, 3.2, wall_oak)
	lamp("Lamp_Loop", Vector3(18.0, 4.9, 6.0))

	# ── N-03 Clocks A (x: 24..30, z: 2..10, y=2.4) & B (x: 30..36, z: 2..10, y=2.4) ──
	floor_room("n03_clocks_a", 24, 2, 30, 10, 2.4, 3.2, Color(0.29, 0.26, 0.24))
	floor_room("n03_clocks_b", 30, 2, 36, 10, 2.4, 3.2, Color(0.31, 0.27, 0.25))
	wall("Clocks_South", Vector2(24, 10), Vector2(36, 10), [], 2.4, 3.2, wall_stone)
	wall("Clocks_Mid", Vector2(30, 2), Vector2(30, 10), [[4.0, 2.0, 0.0, 2.4, true]], 2.4, 3.2, wall_oak)
	wall("Clocks_NorthA", Vector2(24, 2), Vector2(28, 2), [], 2.4, 3.2, wall_stone)
	wall("Clocks_NorthB", Vector2(28, 2), Vector2(36, 2), [[5.0, 2.0, 0.0, 2.4, true]], 2.4, 3.2, wall_stone)
	wall("Clocks_EastAlcove", Vector2(36, 2), Vector2(36, 10), [[4.0, 2.0, 0.0, 2.4, true]], 2.4, 3.2, wall_oak)
	var clk_a = Clock.new(); clk_a.start_reading = 3 * 60 + 47
	put(group("Instruments"), clk_a, "Clock_N03_A", Vector3(27.0, 4.1, 2.2), 0.0)
	var clk_b = Clock.new(); clk_b.start_reading = 3 * 60 + 47
	put(group("Instruments"), clk_b, "Clock_N03_B", Vector3(33.0, 4.1, 9.8), PI)
	lamp("Lamp_ClockA", Vector3(27.0, 4.9, 6.0))
	lamp("Lamp_ClockB", Vector3(33.0, 4.9, 6.0))

	# ── N-03 Realign Alcove (x: 36..42, z: 2..10, y=2.4) with bearing wall ──
	floor_room("n03_realign", 36, 2, 42, 10, 2.4, 3.2, Color(0.24, 0.23, 0.26))
	var bearing = wall("BearingWall_N03_North", Vector2(36, 2), Vector2(42, 2), [], 2.4, 3.2, wall_stone)
	wall("Realign_South", Vector2(36, 10), Vector2(42, 10), [], 2.4, 3.2, wall_stone)
	wall("Realign_East", Vector2(42, 2), Vector2(42, 10), [], 2.4, 3.2, wall_stone)
	lamp("Lamp_Realign", Vector3(39.0, 4.9, 6.0))
	add_volume_item("Repl_N03_Small", "small", Vector3(34.5, 3.1, 4.5), "brass_antique", Vector3(0.20, 0.14, 0.20))
	add_volume_item("Repl_N03_Medium", "medium", Vector3(34.5, 3.1, 6.0), "oak_aged", Vector3(0.35, 0.24, 0.28))
	add_volume_item("Repl_N03_Large", "large", Vector3(34.5, 3.1, 7.5), "iron_wrought", Vector3(0.55, 0.40, 0.42))

	# ── N-03 Anchored Duty Room (x: 28..38, z: -8..2, y=2.4) ──
	floor_room("n03_duty", 28, -8, 38, 2, 2.4, 3.4, Color(0.34, 0.30, 0.24))
	wall("Duty_West", Vector2(28, -8), Vector2(28, 2), [], 2.4, 3.4, wall_oak)
	wall("Duty_North", Vector2(28, -8), Vector2(38, -8), [], 2.4, 3.4, wall_stone)
	wall("Duty_East", Vector2(38, -8), Vector2(38, 2), [], 2.4, 3.4, wall_oak)
	wall("Duty_SouthExtra", Vector2(36, 2), Vector2(38, 2), [], 2.4, 3.4, wall_stone)
	var master_clk = Clock.new(); master_clk.start_reading = 3 * 60 + 52
	put(group("Instruments"), master_clk, "MasterClock", Vector3(33.0, 4.2, -7.8), 0.0)
	door_mover("DormIsolateGate_N03", Vector3(37.8, 2.4, -3.0), PI / 2.0, Vector3(1.8, 2.6, 0.2), Vector3(0, -95, 0), Vector3.ZERO, "iron_wrought")
	lamp("Lamp_Duty", Vector3(33.0, 5.1, -3.0))
	note_plaque("N03", "N-03 北翼值班室", "母钟与大厅总控释放杆所在地，连接东宿舍隔离门。", Vector3(31.5, 2.4, -6.5), 0.0)

	# ── Environment Sources ──
	var climate = Climate.new()
	climate.danger_phase = Climate.DangerPhase.MAIN
	put(group("Environment"), climate, "Climate")

	var horn = Boundary.new()
	horn.rhythm = Boundary.Rhythm.PULSE
	horn.telegraph_seconds = 1.8
	put(group("Environment"), horn, "N01_SeaHorn", Vector3(14.0, 1.8, 28.2))
	horn.window_path = horn.get_path_to(sea_win)
	horn.shutter_path = horn.get_path_to(shutter)

	var leak = Leak.new()
	leak.salt = true
	leak.drift_item = true
	leak.strength = 0.25
	put(group("Environment"), leak, "N01_DriftLeak", Vector3(15.2, 0.9, 28.8))

	var obs_metric = Metric.new()
	obs_metric.polygon = rect(3.6, 9.0)
	obs_metric.glass_lag = 0.55
	put(group("Environment"), obs_metric, "N01_ObsGlassMetric", Vector3(24.0, 0.0, 24.5))

	var pocket = Pocket.new()
	pocket.peak = 1.2
	pocket.sigma = 1.5
	pocket.centre_height = 0.9
	put(group("Environment"), pocket, "N02_Pocket", Vector3(15.0, 2.4, 13.0))

	var tide = Tide.new()
	tide.polygon = rect(13.4, 11.4)
	tide.start_height = 0.12
	tide.rise_rate = 0.04
	tide.max_height = 1.45
	tide.zone_height = 2.3
	put(group("Environment"), tide, "N02_Tide", Vector3(15.0, 0.0, 22.0))

	var anchor_n02 = AnchorZone.new()
	anchor_n02.polygon = rect(4.2, 4.2)
	anchor_n02.cavity_grace = 4.5
	put(group("Environment"), anchor_n02, "N02_ArchiveZone", Vector3(15.0, 0.0, 22.0))

	var cust = Custodian.new()
	cust.path = PackedVector3Array([Vector3(18.0, 2.4, 13.2), Vector3(21.2, 2.4, 13.2), Vector3(16.0, 2.4, 11.2)])
	cust.loop = true
	cust.active = true
	put(group("Environment"), cust, "N02_Custodian", Vector3.ZERO)

	var loop = Loop.new()
	loop.segment_length = 6.0
	loop.segments = 3
	loop.width = 4.0
	loop.active = true
	put(group("Environment"), loop, "N02_LoopCorridor", Vector3(18.0, 2.4, 6.0))

	var clk_m_a = Metric.new()
	clk_m_a.polygon = rect(5.6, 7.6)
	clk_m_a.time_rate = 0.0
	put(group("Environment"), clk_m_a, "N03_ClockMetricA", Vector3(27.0, 2.4, 6.0))

	var clk_m_b = Metric.new()
	clk_m_b.polygon = rect(5.6, 7.6)
	clk_m_b.time_rate = 0.0
	put(group("Environment"), clk_m_b, "N03_ClockMetricB", Vector3(33.0, 2.4, 6.0))

	var anchor_n03 = AnchorZone.new()
	anchor_n03.polygon = rect(5.4, 7.4)
	anchor_n03.cavity_grace = 3.5
	put(group("Environment"), anchor_n03, "N03_RealignZone", Vector3(39.0, 2.4, 6.0))
	var bearing_paths: Array[NodePath] = [anchor_n03.get_path_to(bearing)]
	anchor_n03.bearing_walls = bearing_paths

	# ── Hale & Authored Route ──
	var hale = Teammate.new()
	hale.foreshadow = 4.0
	put(scene, hale, "Hale", Vector3(4.6, 0.0, 35.8))
	var route = Route.new()
	route.actor_id = "hale"
	route.actor_name = "霍铎 (Hale)"
	put(group("Actors"), route, "HaleRoute")
	hale.route_path = hale.get_path_to(route)
	var beats := [
		["N01_Porch", Vector3(4.2, 0.0, 31.0), "核对 N-01 门牌并警戒正前侧门", "Rule-03", false, 0.0, "n01_enter_cue"],
		["N01_SeaWin", Vector3(14.0, 0.0, 30.2), "闻远海汽笛低头拉百叶（演示 H2）", "H2", false, 0.0, "n01_foghorn_cue"],
		["N02_Shadow", Vector3(18.2, 2.4, 13.0), "遇无主黑影起意回头（需喊停）", "Rule-05", true, 4.0, "n02_shadow_mistake_cue"],
		["N03_ClockWatch", Vector3(33.0, 2.4, 6.0), "双停钟前临近整点欲掏怀表（需喊停）", "Rule-08", true, 4.0, "n03_clock_watch_mistake_cue"],
	]
	for b in beats:
		var beat = Beat.new()
		beat.action = b[2]
		beat.rule_tag = b[3]
		beat.is_rule_mistake = b[4]
		beat.foreshadow_sec = b[5]
		beat.dialogue_id = b[6]
		put(route, beat, b[0], b[1])

	# ── Level Controller (extends AcademyLevelBase) ──
	var level_node := Node3D.new()
	level_node.name = "Level"
	level_node.set_script(LevelScript)
	put(scene, level_node, "Level")

	var packed := PackedScene.new()
	var perr := packed.pack(scene)
	assert(perr == OK, "pack chapter1_north_wing failed: %d" % perr)
	var serr := ResourceSaver.save(packed, OUT)
	print("Saved %s: %s (%d nodes)" % [OUT, error_string(serr), scene.find_children("*", "", true, false).size()])

	# Audit live environment graph (re-loaded to exercise real runtime _ready + EnvAudit)
	var inst: Node = (load(OUT) as PackedScene).instantiate()
	root.add_child(inst)
	await process_frame
	var lvl: Node = inst.get_node("Level")
	print("NorthWing LevelAudit ok=%s errors=%s" % [str(lvl.audit_report.ok), str(lvl.audit_report.errors)])
	print("NorthWing EnvAudit ok=%s checked=%s errors=%s warnings=%s" % [str(lvl.env_audit_report.ok), str(lvl.env_audit_report.checked), str(lvl.env_audit_report.errors), str(lvl.env_audit_report.warnings)])
	assert(lvl.audit_report.ok, "NorthWing LevelAudit failed: %s" % str(lvl.audit_report.errors))
	assert(lvl.env_audit_report.ok, "NorthWing EnvAudit failed: %s" % str(lvl.env_audit_report.errors))
	var ok: bool = bool(lvl.audit_report.ok) and bool(lvl.env_audit_report.ok)
	inst.queue_free()
	scene.queue_free()
	await process_frame
	quit(0 if ok else 1)

extends SceneTree
## Builds levels/sandbox/test_rule_env/test_rule_env.tscn — the rule / environment test house: every
## field source, instrument and rule of the initial rule set in one walkable block, built from
## ordinary ArchBuilder pieces (walls, floors, movers, notes), catalog furniture and the Env*3D
## field nodes. After building it is a normal authored scene: open it in the editor and drag.
##   Godot --headless --path . -s levels/sandbox/test_rule_env/build_rule_env_testbed.gd
##
## Plan (x → east, z → north; 10 × 8 m cells, walls 3 m):
##   z 16–24 │ glass gallery │ archive (dry)  │ anomaly zone   │ loop corridor (x 30–34, z 8–26)
##   z  8–16 │ wet corridor  │ C2 numbered    │ clock room B   │
##   z  0– 8 │ hall fragment │ C1 numbered    │ clock room A   │ duty room (x 30–36)

const OUT := "res://levels/sandbox/test_rule_env/test_rule_env.tscn"
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Wall := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const FloorZone := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const Mover := preload("res://world/structure/LevelMover3D.gd")
const Note := preload("res://world/structure/LevelNote3D.gd")
const Anchor := preload("res://world/structure/LevelAnchor3D.gd")
const RoomLight := preload("res://world/structure/RoomLight3D.gd")
const Furniture := preload("res://world/hall/props/HallFurniture3D.gd")
const Pendulum := preload("res://world/hall/props/FoucaultPendulum3D.gd")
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
const Lantern := preload("res://world/instruments/LanternFlame3D.gd")
const Clock := preload("res://world/instruments/CorridorClock3D.gd")
const Glass := preload("res://world/instruments/GlassPane3D.gd")
const Latch := preload("res://world/instruments/EnvLatch3D.gd")
const Route := preload("res://world/actors/ActorRoute3D.gd")
const Beat := preload("res://world/actors/ActorBeat3D.gd")
const Teammate := preload("res://gameplay/crew/StagedTeammate3D.gd")
const LevelScript := preload("res://levels/sandbox/test_rule_env/RuleEnvTestbedLevel.gd")
const Visitor := preload("res://world/building/gallery/GalleryVisitor.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const Hotspot := preload("res://framework/interaction/AcademyHotspot.gd")

const KAY := "res://assets/furniture/kaykit_cc0/"
const H := 3.0
const DOOR := 1.2

var scene: Node3D

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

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
	return PackedVector2Array([Vector2(-w / 2, -d / 2), Vector2(w / 2, -d / 2), Vector2(w / 2, d / 2), Vector2(-w / 2, d / 2)])

## Wall from a to b (plan XZ); openings: [[centre along the wall, width, bottom, top, open?]].
func wall(node_name: String, a: Vector2, b: Vector2, openings := []) -> Node3D:
	var w = Wall.new()
	w.start_point = Vector3.ZERO
	w.end_point = Vector3(b.x - a.x, 0, b.y - a.y)
	w.wall_height = H
	w.wall_thickness = 0.2
	w.grid_snap = 0.0
	w.skirting_enabled = false
	var ops: Array[Dictionary] = []
	for o in openings:
		var d := {"from": o[0] - o[1] / 2.0, "to": o[0] + o[1] / 2.0, "bottom": o[2], "top": o[3]}
		if o.size() > 4:
			d["open"] = o[4]
		ops.append(d)
	w.openings = ops
	return put(group("Walls"), w, node_name, Vector3(a.x, 0, a.y))

func door(c: float) -> Array:
	return [c, DOOR, 0.0, 2.2]

func floor_room(room_id: String, x0: float, z0: float, x1: float, z1: float, colour: Color) -> Node3D:
	var f = FloorZone.new()
	f.room_id = room_id
	f.polygon = rect(x1 - x0, z1 - z0)
	f.floor_thickness = 0.15
	f.show_grid = false
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 0.9
	f.floor_material = m
	var res := put(group("Floors"), f, "Floor_" + room_id, Vector3((x0 + x1) / 2, 0, (z0 + z1) / 2))
	var ceil_h := 6.2 if room_id == "hall" else H
	var ceil_box := CSGBox3D.new()
	ceil_box.size = Vector3(x1 - x0, 0.16, z1 - z0)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.22, 0.21, 0.2)
	cm.roughness = 0.95
	ceil_box.material = cm
	put(group("Ceilings"), ceil_box, "Ceiling_" + room_id, Vector3((x0 + x1) / 2, ceil_h + 0.08, (z0 + z1) / 2))
	return res

func lamp(node_name: String, pos: Vector3) -> void:
	var l = RoomLight.new()
	l.kind = "lamp"
	l.omni_range = 7.0
	l.light_energy = 1.1
	l.light_color = Color(1.0, 0.85, 0.62)
	l.shadow_enabled = true
	put(group("Lamps"), l, node_name, pos)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	var em := StandardMaterial3D.new()
	em.emission_enabled = true
	em.emission = Color(1.0, 0.82, 0.5)
	em.emission_energy_multiplier = 3.0
	sm.material = em
	bulb.mesh = sm
	put(l, bulb, "Bulb")

func note(num: String, title: String, body: String, pos: Vector3, yaw := 0.0) -> Node3D:
	var n = Note.new()
	n.number = num
	n.title = title
	n.body = body
	n.show_in_game = true
	n.plaque_size = Vector2(1.5, 1.0)
	n.stand_height = 0.5
	return put(group("Notes"), n, "Note_" + num, pos, yaw)

func furniture(node_name: String, glb: String, pos: Vector3, preset := "oak_aged", scale := 1.0, yaw := 0.0, parent: Node = null) -> Node3D:
	var f = Furniture.new()
	f.glb = KAY + glb
	f.preset = preset
	f.uniform_scale = scale
	return put(parent if parent != null else group("Props"), f, node_name, pos, yaw)

func volume(item: Node3D, cls: String) -> void:
	var v = Volume.new()
	v.volume_class = cls
	put(item, v, "Volume")
	interactable(item, {"id": "take_" + str(item.name), "title_zh": str(item.name), "title_en": str(item.name),
		"verb_zh": "拿起（%s）" % {"small": "单手", "medium": "双手", "large": "两人"}[cls],
		"verb_en": "Pick up (%s)" % cls, "action_id": "take", "anchor_offset": Vector3(0, 1.0, 0)})

func clock(node_name: String, pos: Vector3, yaw: float) -> void:
	put(group("Instruments"), Clock.new(), node_name, pos, yaw)

## Authored hotspots (AcademyInteractable + AcademyHotspot scene nodes under `host`); the level
## only answers their action ids. `spec` as AcademyInteractable.attach_to, hotspot offsets local.
func interactable(host: Node3D, spec: Dictionary) -> void:
	var it = Interactable.new()
	it.interactable_id = str(spec.id)
	it.title_zh = str(spec.title_zh)
	it.title_en = str(spec.title_en)
	it.verb_zh = str(spec.get("verb_zh", it.verb_zh))
	it.verb_en = str(spec.get("verb_en", it.verb_en))
	it.action_id = str(spec.get("action_id", ""))
	it.anchor_offset = spec.get("anchor_offset", it.anchor_offset)
	put(host, it, "Interactable")
	for h in spec.get("hotspots", []):
		var hs = Hotspot.new()
		hs.hotspot_id = str(h.id)
		hs.part_zh = str(h.part_zh)
		hs.part_en = str(h.part_en)
		hs.verb_zh = str(h.verb_zh)
		hs.verb_en = str(h.verb_en)
		hs.action_id = str(h.action_id)
		put(it, hs, str(h.id), h.get("offset", Vector3.ZERO))

func numbered(id: String, pos: Vector3) -> void:
	var a = Anchor.new()
	a.anchor_id = id
	a.role = "numbered_passage"
	put(group("Anchors"), a, "Numbered_" + id, pos)

func build() -> void:
	scene = Structure.new()
	scene.name = "RuleEnvTestbed"
	scene.template_id = "rule_env_testbed"
	scene.room_label = "Rule / Environment Testbed"
	scene.lot_size = 40
	put(scene, LevelScript.new(), "Level")
	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color(0.03, 0.035, 0.05)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color(0.14, 0.16, 0.22)
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = we
	put(scene.get_node("Level"), env, "WorldEnvironment")
	var moon := DirectionalLight3D.new()
	moon.light_energy = 0.15
	moon.light_color = Color(0.6, 0.7, 0.95)
	moon.rotation_degrees = Vector3(-55, 30, 0)
	put(scene, moon, "Moon")

	# ── floors (rooms) ──
	floor_room("hall", 0, 0, 10, 8, Color(0.36, 0.33, 0.3))
	floor_room("c1_numbered", 10, 0, 20, 8, Color(0.42, 0.4, 0.36))
	floor_room("clock_a", 20, 0, 30, 8, Color(0.34, 0.32, 0.36))
	floor_room("duty", 30, 0, 36, 8, Color(0.4, 0.36, 0.3))
	floor_room("wet_corridor", 0, 8, 10, 16, Color(0.3, 0.33, 0.34))
	floor_room("c2_numbered", 10, 8, 20, 16, Color(0.42, 0.4, 0.36))
	floor_room("clock_b", 20, 8, 30, 16, Color(0.34, 0.32, 0.36))
	floor_room("glass_gallery", 0, 16, 10, 24, Color(0.33, 0.34, 0.38))
	floor_room("archive", 10, 16, 20, 24, Color(0.38, 0.33, 0.28))
	floor_room("anomaly", 20, 16, 30, 24, Color(0.3, 0.27, 0.3))
	floor_room("loop_corridor", 30, 8, 34, 26, Color(0.4, 0.38, 0.34))

	# ── walls ──
	wall("S_0_30", Vector2(0, 0), Vector2(30, 0))
	wall("S_Duty", Vector2(30, 0), Vector2(36, 0))
	wall("H8_Hall_Wet", Vector2(0, 8), Vector2(10, 8), [door(5)])
	wall("H8_C1_C2", Vector2(10, 8), Vector2(20, 8), [door(5)])
	wall("H8_A_B", Vector2(20, 8), Vector2(30, 8), [door(5)])
	wall("H8_Duty_Loop", Vector2(30, 8), Vector2(36, 8), [door(2)])
	wall("H16_Wet_Glass", Vector2(0, 16), Vector2(10, 16), [door(5)])
	wall("H16_C2_Archive", Vector2(10, 16), Vector2(20, 16), [door(5)])
	wall("H16_B_Anomaly", Vector2(20, 16), Vector2(30, 16), [door(5)])
	wall("N_Glass", Vector2(0, 24), Vector2(10, 24))
	wall("N_Archive", Vector2(10, 24), Vector2(20, 24))
	wall("N_Anomaly_Bearing", Vector2(20, 24), Vector2(30, 24))
	wall("W_Hall", Vector2(0, 0), Vector2(0, 8), [[4.0, DOOR, 0.0, 2.2, true]])
	wall("W_Wet", Vector2(0, 8), Vector2(0, 16))
	wall("W_Glass", Vector2(0, 16), Vector2(0, 24), [[4.0, 1.4, 0.9, 2.3, false]])
	wall("V10_Hall_C1", Vector2(10, 0), Vector2(10, 8), [door(4)])
	wall("V10_Wet_C2", Vector2(10, 8), Vector2(10, 16), [door(4)])
	wall("V10_Glass_Archive", Vector2(10, 16), Vector2(10, 24), [door(4)])
	wall("V20_C1_A", Vector2(20, 0), Vector2(20, 8), [door(4)])
	wall("V20_C2_B", Vector2(20, 8), Vector2(20, 16))
	wall("V20_Archive_Anomaly", Vector2(20, 16), Vector2(20, 24), [door(4)])
	wall("V30_A_Duty", Vector2(30, 0), Vector2(30, 8), [door(4)])
	wall("V30_Loop_West", Vector2(30, 8), Vector2(30, 26))
	wall("V34_Loop_East", Vector2(34, 8), Vector2(34, 26))
	wall("N_Loop", Vector2(30, 26), Vector2(34, 26))
	wall("E_Duty", Vector2(36, 0), Vector2(36, 8))

	# ── lamps (ever-burning wall lamps, F3) ──
	for spec in [["Hall", Vector3(5, 2.5, 0.4)], ["C1", Vector3(15, 2.5, 4)], ["ClockA", Vector3(25, 2.5, 0.4)],
			["Duty", Vector3(33, 2.5, 0.4)], ["WetSouth", Vector3(1, 2.4, 9.5)], ["WetNorth", Vector3(9, 2.4, 14.5)],
			["C2", Vector3(15, 2.5, 12)], ["ClockB", Vector3(25, 2.5, 15.6)], ["Glass", Vector3(5, 2.5, 16.4)],
			["Archive", Vector3(19.6, 2.5, 22)], ["Anomaly", Vector3(25, 2.5, 16.4)]]:
		lamp("Lamp_" + spec[0], spec[1])
	for i in 3:
		lamp("Lamp_Loop%d" % i, Vector3(32, 2.5, 11 + i * 6))
		furniture("LoopBench%d" % i, "bench.glb" if ResourceLoader.exists(KAY + "bench.glb") else "chair.glb", Vector3(33.3, 0, 10 + i * 6), "oak_aged", 0.9, -PI / 2)

	# ── climate & numbered passages ──
	var cl = Climate.new()
	put(group("Environment"), cl, "Climate", Vector3(1.2, 0, 1.2))
	numbered("C1", Vector3(15, 0, 4))
	numbered("C2", Vector3(15, 0, 12))
	var duty_anchor = Anchor.new()
	duty_anchor.anchor_id = "duty_room"
	duty_anchor.role = "duty_room"
	put(group("Anchors"), duty_anchor, "DutyRoom", Vector3(33, 0, 4))
	var high = Anchor.new()
	high.anchor_id = "high_ground"
	high.role = "high_ground"
	put(group("Anchors"), high, "HighGround", Vector3(15, 0.9, 4))
	var spawn = Anchor.new()
	spawn.anchor_id = "player_spawn"
	spawn.role = "spawn"
	put(group("Anchors"), spawn, "PlayerSpawn", Vector3(3, 0, 2.5))
	# Raised platform in C1 with walkable stairs: the nearest high ground (rule 01).
	var plat_mat := StandardMaterial3D.new()
	plat_mat.albedo_color = Color(0.42, 0.36, 0.3)
	plat_mat.roughness = 0.88
	var plat := CSGBox3D.new()
	plat.size = Vector3(3.0, 0.9, 2.0)
	plat.use_collision = true
	plat.material = plat_mat
	put(group("Props"), plat, "HighPlatform", Vector3(15, 0.45, 4))
	for step_i in 4:
		var sh := 0.22 * float(step_i + 1)
		var step := CSGBox3D.new()
		step.size = Vector3(0.42, sh, 1.8)
		step.use_collision = true
		step.material = plat_mat
		put(group("Props"), step, "HighStep%d" % step_i, Vector3(12.2 + float(step_i) * 0.4, sh * 0.5, 4.0))

	# ── 1 hall fragment: g_eff 7.37 (H1), salty seep at the north door ──
	var pend = Pendulum.new()
	pend.ceiling_height = 6.0
	pend.preview_swing = true
	pend.solid_rail = false  # Hale's home and pendulum beat sit inside the compact rail
	put(group("Instruments"), pend, "FoucaultPendulum", Vector3(5, 0, 3.6))
	interactable(pend, {"id": "pendulum", "title_zh": "傅科摆", "title_en": "Foucault pendulum",
		"verb_zh": "对表默数", "verb_en": "Time it", "action_id": "time_pendulum", "anchor_offset": Vector3(0, 0.9, 0)})
	var drift = Metric.new()
	drift.polygon = rect(5, 5)
	drift.zone_height = 6.5
	drift.g_magnitude = 7.365
	drift.curvature = Vector2(0.35, 0.18)
	drift.metric_doppler = 0.25
	drift.anchor_tag = "hall"
	put(group("Environment"), drift, "HallAnchorDrift", Vector3(5, 0, 3.6))
	var seep = Leak.new()
	seep.strength = 0.9
	seep.salt = true
	seep.drift_item = true
	put(group("Environment"), seep, "NorthDoorSeep", Vector3(5, 0, 7.6))
	# H5: actual pickable drift item washed against the north door threshold.
	var drift_prop := furniture("DriftBottle", "bottle_A_brown.glb" if ResourceLoader.exists(KAY + "bottle_A_brown.glb") else "candle_triple.glb", Vector3(4.3, 0, 7.3), "brass_antique", 0.7)
	drift_prop.set_meta(&"drift_item", true)
	interactable(drift_prop, {"id": "drift_bottle", "title_zh": "海盐漂流瓶", "title_en": "Salt-crusted bottle",
		"anchor_offset": Vector3(0, 0.45, 0), "hotspots": [
			{"id": "drift_take", "part_zh": "瓶身", "part_en": "Bottle", "verb_zh": "徒手带入主楼", "verb_en": "Carry inside bare-handed", "action_id": "drift_take"},
			{"id": "drift_push", "part_zh": "铜尺", "part_en": "Brass rule", "verb_zh": "用铜尺拨离通道", "verb_en": "Push aside with brass rule", "action_id": "drift_push", "offset": Vector3(0, 0.18, 0)},
		]})
	var frost := MeshInstance3D.new()
	var fm := PlaneMesh.new()
	fm.size = Vector2(3.6, 3.6)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.88, 0.93, 0.98, 0.45)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.roughness = 0.75
	fm.material = fmat
	frost.mesh = fm
	frost.visible = false
	put(group("Props"), frost, "HallSaltFrost", Vector3(5.0, 0.02, 5.2))
	clock("Clock_Hall", Vector3(9.85, 2.1, 2.0), -PI / 2)
	note("1", "大厅 · 仪器校准", "学院仪器在无外力损坏时不会出错。对表默数傅科摆周期，并留意北门缝渗出的潮冷海盐味。\n西墙外门敞开时，提灯受穿堂风倒向属正常现象。", Vector3(2.0, 0, 6.6), PI)

	# ── 2 wet corridor: floor tide (01), unowned shadow (05) ──
	var tide = Tide.new()
	tide.polygon = rect(10, 8)
	tide.zone_height = 2.0
	tide.start_height = 0.04
	put(group("Environment"), tide, "WetTide", Vector3(5, 0, 12))
	var cust = Custodian.new()
	cust.path = PackedVector3Array([Vector3(0, 0, 0), Vector3(5.5, 0, 4.0)])
	cust.speed = 0.55
	put(group("Environment"), cust, "CustodianWet", Vector3(2.0, 0, 9.6))
	note("2", "潮湿走廊 · 01 / 05", "地面白雾站立无视即可，切勿俯身（C）或裸手触碰；没过鞋面立刻登高（C1 台阶）。\n提灯行进时若斜前方出现无主黑影，切勿转头直视、急跑或久停，保持步速走向下一盏常明壁灯。", Vector3(1.5, 0, 15.0), PI)

	# ── 3 glass gallery: glass lag (06), outside window + boundary (H2) ──
	var lag = Metric.new()
	lag.polygon = rect(10, 8)
	lag.glass_lag = 0.55
	lag.falloff = 0.6
	put(group("Environment"), lag, "GlassLag", Vector3(5, 0, 20))
	var pane = Glass.new()
	pane.size = Vector2(2.4, 1.6)
	put(group("Instruments"), pane, "InnerGlass", Vector3(5, 1.5, 23.85), PI)
	var window = Glass.new()
	window.size = Vector2(1.4, 1.4)
	window.exterior = true
	put(group("Instruments"), window, "SeaWindow", Vector3(0.12, 1.6, 20), PI / 2)
	var shutter = Mover.new()
	shutter.plan_size = Vector2(0.2, 1.6)
	shutter.open_offset = Vector3(0, -1.4, 0)
	shutter.duration = 0.8
	put(group("Movers"), shutter, "SeaShutter", Vector3(0.25, 0, 20))
	interactable(shutter, {"id": "sea_shutter", "title_zh": "百叶窗", "title_en": "Shutter",
		"verb_zh": "拉下 / 拉起", "verb_en": "Draw / raise", "action_id": "shutter", "anchor_offset": Vector3(0.3, 1.6, 0)})
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 1.45, 1.5)
	board.mesh = bm
	put(shutter, board, "Board", Vector3(0, 3.0, 0))
	var bnd = Boundary.new()
	bnd.rhythm = Boundary.Rhythm.PULSE
	bnd.radius = 9.0
	bnd.period = 40.0
	put(group("Environment"), bnd, "SeaHorn", Vector3(-1.5, 0, 20))
	bnd.window_path = bnd.get_path_to(window)
	bnd.shutter_path = bnd.get_path_to(shutter)
	# Consequence stage (rule 07 H2): the light of "the other side" pouring through the window.
	var sea_light := OmniLight3D.new()
	sea_light.light_color = Color(0.7, 0.86, 1.0)
	sea_light.light_energy = 0.0
	sea_light.omni_range = 14.0
	sea_light.shadow_enabled = true
	put(group("Stage"), sea_light, "SeaLight", Vector3(-1.2, 1.6, 20))
	note("3", "玻璃廊 · 06", "室内玻璃若出现慢半拍倒影或陌生人影，勿再直视，压低视线（X）立刻离开房间。\n听见窗外汽笛或窗框微振时，切勿望向窗外，或先拉下百叶窗。", Vector3(8.4, 0, 17.3), 0.0)

	# ── 4 archive: dry pocket (04), latched door to C2 (07) ──
	var pocket = Pocket.new()
	pocket.peak = 1.2
	pocket.sigma = 0.9
	pocket.centre_height = 0.9
	put(group("Environment"), pocket, "ArchivePocket", Vector3(14.5, 0, 20.5))
	var stand_lamp = Lantern.new()
	put(group("Instruments"), stand_lamp, "ArchiveLantern", Vector3(13.6, 0.86, 20.2))
	interactable(stand_lamp, {"id": "archive_lantern", "title_zh": "桌上的提灯", "title_en": "Table lantern",
		"anchor_offset": Vector3(0, 0.2, 0), "hotspots": [
			{"id": "lantern_wick", "part_zh": "灯芯", "part_en": "Wick", "verb_zh": "调大灯芯", "verb_en": "Turn up the wick", "action_id": "wick_up"},
			{"id": "lantern_douse", "part_zh": "灯罩", "part_en": "Hood", "verb_zh": "盖灭", "verb_en": "Put it out", "action_id": "douse", "offset": Vector3(0, 0.15, 0)},
		]})
	# Consequence stage (rule 04): the pocket the wick was turned up in, swollen into view.
	var haze := MeshInstance3D.new()
	var haze_mesh := SphereMesh.new()
	haze_mesh.radius = 1.0
	haze_mesh.height = 2.0
	var haze_mat := StandardMaterial3D.new()
	haze_mat.albedo_color = Color(0.86, 0.92, 1.0, 0.2)
	haze_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze_mesh.material = haze_mat
	haze.mesh = haze_mesh
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze.scale = Vector3.ONE * 1.8
	haze.visible = false
	put(group("Stage"), haze, "PocketHaze", Vector3(14.5, 0.9, 20.5))
	furniture("ArchiveShelf", "shelf_large.glb", Vector3(18.6, 0, 22.8), "walnut_varnish", 1.0, PI)
	furniture("ArchiveTable", "table_long.glb", Vector3(13.6, 0, 20.2), "walnut_varnish", 0.8, PI / 2)
	var adoor = Mover.new()
	adoor.plan_size = Vector2(1.2, 0.15)
	adoor.open_offset = Vector3(1.25, 0, 0)
	adoor.duration = 0.9
	put(group("Movers"), adoor, "ArchiveDoor", Vector3(15, 0, 16))
	var panel := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(1.18, 2.15, 0.07)
	panel.mesh = pm
	put(adoor, panel, "Panel", Vector3(0, 1.08, 0))
	var latch = put(adoor, Latch.new(), "Latch", Vector3(0.45, 1.0, -0.06))
	var bolt := MeshInstance3D.new()
	var bolt_mesh := BoxMesh.new()
	bolt_mesh.size = Vector3(0.16, 0.035, 0.035)
	var bolt_mat := StandardMaterial3D.new()
	bolt_mat.albedo_color = Color(0.72, 0.55, 0.28)
	bolt_mat.metallic = 0.8
	bolt_mat.roughness = 0.35
	bolt_mesh.material = bolt_mat
	bolt.mesh = bolt_mesh
	put(latch, bolt, "Bolt", Vector3(-0.02, 0, 0))
	interactable(adoor, {"id": "archive_door", "title_zh": "档案室门", "title_en": "Archive door",
		"anchor_offset": Vector3(0, 1.2, 0), "hotspots": [
			{"id": "archive_door_shut", "part_zh": "铜门闩", "part_en": "Brass latch", "verb_zh": "亲手关上", "verb_en": "Shut it yourself", "action_id": "door_shut", "offset": Vector3(0.45, 1.0, 0)},
			{"id": "archive_door_open", "part_zh": "门板", "part_en": "Door", "verb_zh": "打开", "verb_en": "Open", "action_id": "door_open", "offset": Vector3(0, 1.4, 0)},
		]})
	var cust2 = Custodian.new()
	cust2.path = PackedVector3Array([Vector3(0, 0, 0), Vector3(6, 0, 0)])
	cust2.speed = 0.5
	cust2.active = false
	put(group("Environment"), cust2, "CustodianDoorway", Vector3(12, 0, 15.3))
	note("4", "干燥档案室 · 04 / 07", "无风室内提灯发白或倒向时，勿调大灯芯，立刻盖灭提灯（R）原地站立待暗适应后缓步撤离。\n亲手关紧的防风铜门闩若自行敞开，切勿再穿过那扇门。", Vector3(11.6, 0, 23.0), PI)

	# ── 5 clock rooms A / B (08) and the duty room ──
	for spec in [["ClockStopA", Vector3(25, 0, 4)], ["ClockStopB", Vector3(25, 0, 12)]]:
		var z = Metric.new()
		z.polygon = rect(10, 8)
		z.time_rate = 0.0
		put(group("Environment"), z, spec[0], spec[1])
	clock("Clock_A", Vector3(25, 2.1, 0.15), 0.0)
	clock("Clock_B", Vector3(28.0, 2.1, 15.85), PI)
	clock("Clock_Duty", Vector3(33, 2.1, 0.15), 0.0)
	clock("Clock_C1", Vector3(15, 2.1, 0.15), 0.0)
	note("5", "挂钟房 A / B · 08", "连续两房挂钟停在同一刻度且滴答声消失时，切勿核对怀表（T），立刻退回东侧值班室候钟。", Vector3(28.4, 0, 6.6), PI)

	# ── 6 anomaly zone (H3 / H4 / H6) ──
	var az = AnchorZone.new()
	az.polygon = rect(10, 8)
	az.seed = 3
	az.cavity_grace = 5.0
	put(group("Environment"), az, "AnomalyZone", Vector3(25, 0, 20))
	var small = furniture("Slot_Candles", "candle_triple.glb", Vector3(22.5, 0, 18.5), "brass_antique", 0.7)
	volume(small, "small")
	var medium = furniture("Slot_Chest", "chest.glb", Vector3(25, 0, 21), "oak_aged", 0.8)
	volume(medium, "medium")
	var large = furniture("Slot_Shelf", "shelf_large.glb", Vector3(28.6, 0, 22.8), "walnut_varnish", 1.0, PI)
	volume(large, "large")
	var shuffle := []
	for i in 3:
		var crate = furniture("Partition%d" % i, "crates_stacked.glb", Vector3(21.8 + i * 3.0, 0, 22.6), "oak_aged", 0.9)
		shuffle.append(crate)
	# Replacements right outside the anomaly doorway in Archive (F5 external check & reachable in 5 s).
	var rs = furniture("Spare_Stool", "stool.glb", Vector3(18.4, 0, 18.2), "oak_aged", 0.74)
	volume(rs, "small")
	var rm = furniture("Spare_Crate", "chest.glb", Vector3(18.4, 0, 21.4), "oak_aged", 0.8)
	volume(rm, "medium")
	var rl = furniture("Spare_Shelf", "shelf_large.glb", Vector3(18.6, 0, 16.8), "walnut_varnish", 1.0, -PI / 2)
	volume(rl, "large")
	var bearing: Array[NodePath] = [az.get_path_to(scene.get_node("Walls/N_Anomaly_Bearing"))]
	az.bearing_walls = bearing
	var paths: Array[NodePath] = []
	for c in shuffle:
		paths.append(az.get_path_to(c))
	az.shuffle_nodes = paths
	var note6 := note("6", "偏翼陈列室", "此处仅可机械抄录刻度，切勿在室内推演分析；取走物件须立刻以西侧档案室同档体积物件补位。\n整点鸣钟前撤离；来不及则紧贴北面承重实墙静立。", Vector3(21.6, 0, 17.0), 0.0)
	# H3: the ink that creeps over the readings while they are worked out (hidden until then;
	# it sits on the tilted board, a hand's breadth in front of its face).
	var ink := MeshInstance3D.new()
	var ink_mesh := SphereMesh.new()
	ink_mesh.radius = 0.5
	ink_mesh.height = 1.0
	var ink_mat := StandardMaterial3D.new()
	ink_mat.albedo_color = Color(0.03, 0.025, 0.02, 0.93)
	ink_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink_mesh.material = ink_mat
	ink.mesh = ink_mesh
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.rotation.x = -deg_to_rad(35.0)
	ink.scale = Vector3(1.7, 1.15, 0.03)
	ink.visible = false
	put(note6, ink, "InkBlot", Vector3(0, 0.927, -0.025))
	interactable(note6, {"id": "anomaly_notes", "title_zh": "刻度记录", "title_en": "Readings",
		"anchor_offset": Vector3(0, 1.2, 0), "hotspots": [
			{"id": "notes_record", "part_zh": "本子", "part_en": "Notebook", "verb_zh": "抄录刻度", "verb_en": "Copy the readings", "action_id": "record"},
			{"id": "notes_analyze", "part_zh": "本子", "part_en": "Notebook", "verb_zh": "推导它们的含义", "verb_en": "Work out what they mean", "action_id": "analyze", "offset": Vector3(0, 0.2, 0)},
			{"id": "notes_close", "part_zh": "本子", "part_en": "Notebook", "verb_zh": "合上本子", "verb_en": "Close the notebook", "action_id": "close_notes", "offset": Vector3(0, 0.4, 0)},
		]})

	# ── 7 loop corridor (03) ──
	var loop = Loop.new()
	loop.segment_length = 6.0
	loop.segments = 3
	loop.width = 4.0
	loop.active = false
	put(group("Environment"), loop, "LoopCorridor", Vector3(32, 0, 8))
	note("7", "北侧连廊 · 03", "若发现眼前走廊与刚走过的一段完全相同，切勿继续前行，立刻原路退回值班室编号通道。", Vector3(31.0, 0, 7.0), 0.0)

	# ── actors: Hale and his route (blind spots 04 / 05 / 07 / 08) ──
	var hale = Teammate.new()
	put(scene, hale, "Hale", Vector3(4.5, 0, 2.0))
	var lamp_hand = Lantern.new()
	put(hale, lamp_hand, "HandLantern", Vector3(0.32, 0.8, 0.25))
	var route = Route.new()
	route.actor_id = "hale"
	route.actor_name = "霍铎 (Hale)"
	put(group("Actors"), route, "HaleRoute", Vector3.ZERO)
	hale.route_path = hale.get_path_to(route)
	var beats := [
		["Hall_Pendulum", Vector3(4.2, 0, 2.4), "对表默数傅科摆", "H1", false, 0.0, "", "", 3.0, "watch_plate"],
		["Archive_Lamp", Vector3(13.8, 0, 19.0), "火焰发白，伸手要拧大灯芯", "Rule-04", true, 4.0, "灯怎么暗了，我调大一点……", "The lamp's going dim — I'll turn it up a little…"],
		["Wet_Shadow", Vector3(5.0, 0, 11.5), "斜前方有影子，要朝那边转头", "Rule-05", true, 4.0, "那边是谁？", "Who's that over there?"],
		["Archive_Door", Vector3(15.0, 0, 14.6), "门自己开了，要直接穿过去", "Rule-07", true, 4.0, "刚才没关紧？走这边近。", "Didn't latch it? This way's shorter."],
		["ClockB_Watch", Vector3(25.0, 0, 12.0), "连续两间停钟，要掏表", "Rule-08", true, 4.0, "我看看表，离整点还有几分钟……", "Let me check my watch — how long to the hour…"],
		["Anomaly_Brace", Vector3(25.0, 0, 23.3), "钟声中贴承重墙静立", "H6", false, 0.0, "", "", 4.0, "listen"],
	]
	for b in beats:
		var beat = Beat.new()
		beat.action = b[2]
		beat.rule_tag = b[3]
		beat.is_rule_mistake = b[4]
		beat.foreshadow_sec = b[5]
		beat.line_zh = b[6]
		beat.line_en = b[7]
		if b.size() > 8:
			beat.hold_sec = b[8]
			beat.pose = b[9]
		if b[4]:
			beat.dialogue_id = "tb_hale_" + str(b[3]).trim_prefix("Rule-")
		put(route, beat, b[0], b[1])

	# ── visitor (first person, "player" group) ──
	put(scene, Visitor.new(), "Visitor", Vector3(3, 0, 2.5), PI)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %d" % err)
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

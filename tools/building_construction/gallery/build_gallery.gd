extends SceneTree
## Builds the demo gallery scene (UE "Content Examples" style): four halls of numbered
## exhibits, each with a plaque explaining it and live GalleryDemo3D demos.
##   1 关卡搭建  – every structure piece: walls, floors, columns, arches, colonnades, windows
##                (incl. the chapter-1 stained-glass kit), stairs, assemblies, triggers…
##   2 渲染器    – every renderer the project uses: stage environment, ink, essence shift,
##                regional atmosphere, screen feedback, toon finish, painted / PBR / kitchen
##                surfaces, furniture presets, character toon, stained glass and time light
##   3 统一界面  – the unified level UI: three-state HUD, two styles, multi-action, captions
##                and voices, unlock conditions, F2 blueprint
##   4 指挥队友  – Hale under the Q wheel: follow / hold / go there / operate / wind-up & stop
##   Godot --headless --path . -s res://tools/building_construction/gallery/build_gallery.gd
## Output: res://tools/building_construction/gallery/StructureGallery.tscn
## The scene is an ordinary LevelStructure3D (open it in the editor and drag any handle, look
## at it in the 2D tab) with a GalleryLevel child that runs it through the unified level
## pipeline when you press F6.

const OUT := "res://tools/building_construction/gallery/StructureGallery.tscn"
const Layout := preload("res://tools/building_construction/gallery/GalleryLayout.gd")
const Structure := preload("res://scenes/components/structure/LevelStructure3D.gd")
const Wall := preload("res://tools/building_construction/BuildingConstruction/Walls/SmartWall3D.gd")
const FloorZone := preload("res://tools/building_construction/BuildingConstruction/Floors/SmartFloorZone3D.gd")
const Stair := preload("res://tools/building_construction/BuildingConstruction/Stairs/SmartStair3D.gd")
const Station := preload("res://scenes/components/structure/LevelStation3D.gd")
const Anchor := preload("res://scenes/components/structure/LevelAnchor3D.gd")
const Column := preload("res://scenes/components/structure/StructureColumn3D.gd")
const Arch := preload("res://scenes/components/structure/StructureArch3D.gd")
const Colonnade := preload("res://scenes/components/structure/Colonnade3D.gd")
const Assembly := preload("res://scenes/components/structure/StructureAssembly3D.gd")
const Trigger := preload("res://scenes/components/structure/LevelTrigger3D.gd")
const Mover := preload("res://scenes/components/structure/LevelMover3D.gd")
const Note := preload("res://scenes/components/structure/LevelNote3D.gd")
const LancetBay := preload("res://scenes/components/hall/GothicLancetBay3D.gd")
const Oculus := preload("res://scenes/components/hall/GothicOculus3D.gd")
const ArchedWindow := preload("res://tools/building_construction/BuildingConstruction/Windows/RecipeArchedWindow.gd")
const RoundWindow := preload("res://tools/building_construction/BuildingConstruction/Windows/RecipeRoundWindow.gd")
const LancetRecipe := preload("res://tools/building_construction/BuildingConstruction/Windows/RecipeGothicLancetBay.gd")
const RoseRecipe := preload("res://tools/building_construction/BuildingConstruction/Windows/RecipeGothicRoseWindow.gd")
const Demo := preload("res://tools/building_construction/gallery/GalleryDemo3D.gd")
const Sample := preload("res://tools/building_construction/gallery/GallerySample3D.gd")
const Visitor := preload("res://tools/building_construction/gallery/GalleryVisitor.gd")
const LevelScript := preload("res://tools/building_construction/gallery/GalleryLevel.gd")
const RenderProfile := preload("res://scenes/components/rendering/AcademyRenderProfile.gd")
const MoverAct := preload("res://scenes/components/structure/actions/MoverAction.gd")
const SetProp := preload("res://scenes/components/structure/actions/SetPropertyAction.gd")

const BAY := Layout.BAY
## Paths from a demo (Gallery/Demos/<demo>) to the stage nodes GalleryLevel creates at runtime.
const ENV_PATH := "../../Level/WorldEnvironment"
const INK_PATH := "../../Level/ExpeditionInk"
const ESSENCE_PATH := "../../Level/EssenceShift"
const VEIL_PATH := "../../Level/FeedbackLayer/NightVeil"

var gallery: Node3D
var oz := 0.0  # z origin of the hall being built
var hall := 0

func _initialize() -> void:
	gallery = Structure.new()
	gallery.name = "StructureGallery"
	gallery.template_id = "structure_gallery"
	gallery.room_label = "Structure Gallery"
	gallery.lot_size = 128
	gallery.editor_grid = 0.25
	root.add_child(gallery)  # inside the tree so NodePaths between pieces resolve
	_environment()
	_corridor()
	for h in 4:
		_hall_shell(h)
	_part1()
	_part2()
	_part3()
	_part4()
	var packed := PackedScene.new()
	var err := packed.pack(gallery)
	if err == OK:
		err = ResourceSaver.save(packed, OUT)
	print("GALLERY_SAVED %s %s nodes=%d" % [OUT, error_string(err), gallery.find_children("*", "", true, false).size()])
	gallery.queue_free()
	quit(0 if err == OK else 1)

func _set_hall(h: int) -> void:
	hall = h
	oz = Layout.hall_z(h)

# ── helpers ───────────────────────────────────────────────────────────────────

func group(title: String) -> Node3D:
	var g := gallery.get_node_or_null(title) as Node3D
	if g == null:
		g = Node3D.new()
		g.name = title
		put(gallery, g)
	return g

## Add `node` under `parent`, owned by the scene (and its authored children).
func put(parent: Node, node: Node, title := "") -> Node:
	if title != "":
		node.name = title
	parent.add_child(node, true)
	node.owner = gallery
	return node

## Place in the current hall: z is relative to the hall origin.
func at(node: Node3D, p: Vector3, yaw := 0.0) -> Node3D:
	node.position = p + Vector3(0, 0, oz)
	node.rotation.y = yaw
	return node

func wall(title: String, a: Vector3, b: Vector3, height := 2.75, openings: Array = []) -> Node3D:
	var w: Node3D = Wall.new()
	w.grid_snap = 0.0
	w.skirting_enabled = false
	w.start_point = Vector3.ZERO
	w.end_point = b - a
	w.wall_height = height
	w.wall_thickness = 0.2
	var typed: Array[Dictionary] = []
	typed.assign(openings)
	w.openings = typed
	at(w, a)
	return put(group("Walls"), w, title)

static func mat(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func floor_zone(title: String, origin: Vector3, poly: PackedVector2Array, pattern := 10, grid := false, colour := Color(0, 0, 0, 0)) -> Node3D:
	var f: Node3D = FloorZone.new()
	if colour.a > 0.0:
		f.floor_material = mat(colour)
	f.polygon = poly
	f.pattern = pattern
	f.floor_thickness = 0.12
	f.show_grid = grid
	at(f, origin)
	return put(group("Floors"), f, title)

func column(title: String, p: Vector3, style := 0, radius := 0.3, height := 3.0) -> Node3D:
	var c: Node3D = Column.new()
	c.style = style
	c.radius = radius
	c.height = height
	at(c, p)
	return put(group("Structure"), c, title)

func sample(title: String, kind: int, p: Vector3, yaw := 0.0, variant := 0) -> Node3D:
	var s: Node3D = Sample.new()
	s.kind = kind
	s.variant = variant
	at(s, p, yaw)
	return put(group("Samples"), s, title)

func station(title: String, p: Vector3, footprint: Vector2, height := 0.9, yaw := 0.0) -> Node3D:
	var s: Node3D = Station.new()
	s.footprint = footprint
	s.height = height
	at(s, p, yaw)
	return put(group("Stations"), s, title)

## Numbered plaque at the front corner of exhibit bay centred at x (row A north of the aisle,
## row B south), with the visitor stop the [ / ] keys jump to.
func plaque(number: String, title: String, body: String, x: float, row_b: bool) -> Node3D:
	var n: Node3D = Note.new()
	n.number = number
	n.title = title
	n.body = body
	n.plaque_size = Vector2(2.1, 1.25)
	n.show_in_game = true
	var bay_x := x - 5.0
	var px := bay_x + (8.9 if row_b else 1.1)
	at(n, Vector3(px, 0, Layout.ROW_B_PLAQUE_Z if row_b else Layout.ROW_A_PLAQUE_Z), (PI + 0.35) if row_b else 0.35)
	put(group("Plaques"), n, "Plaque_" + number.replace(".", "_"))
	n.add_to_group(&"gallery_plaque", true)
	n.set_meta(&"view_from", Vector3(x + (0.9 if row_b else -0.9), 0, oz + (Layout.ROW_B_VIEW_Z if row_b else Layout.ROW_A_VIEW_Z)))
	n.set_meta(&"view_to", Vector3(x, 1.25, oz + (17.5 if row_b else 3.0)))
	return n

func demo(title: String, target: Variant, mode: int, property: String, p: Vector3, caption: String, opts := {}) -> Node3D:
	var d: Node3D = Demo.new()
	d.mode = mode
	d.property = property
	d.caption = caption
	for k in opts:
		d.set(k, opts[k])
	at(d, p)
	put(group("Demos"), d, title)
	d.target = NodePath(target) if target is String else d.get_path_to(target)
	return d

static func rect(w: float, d: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, d), Vector2(0, d)])

## Area-gated demos run while the visitor is in front of exhibit i of `row` in this hall.
func area(row: int, i: int) -> Rect2:
	return Layout.bay_area(hall, row, i)

# ── shell: environment, corridor, halls ──────────────────────────────────────

func _environment() -> void:
	var level := Node3D.new()
	level.set_script(LevelScript)
	put(gallery, level, "Level")
	# The editor shows this environment; at runtime GalleryLevel replaces it with the unified
	# stage (AcademyLevelPipeline.bootstrap_viewport) like every level.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.58, 0.66, 0.74)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.74, 0.8)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	put(level, we, "WorldEnvironment")
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-52, -35, 0)
	put(gallery, sun, "Sun")

func _corridor() -> void:
	_set_hall(0)
	var length := Layout.HALL_PITCH * 4.0
	wall("CorridorWest", Vector3(-9, 0, -2.5), Vector3(-9, 0, length - 2.5), 4.5).wall_material = mat(Color(0.3, 0.33, 0.4))
	plaque("0", "演示长廊",
		"四个展厅沿这条走廊排开，每个编号展台演示一项内容，牌子后面是样例和会动的演示。\n" +
		"1 关卡搭建 · 2 渲染器 · 3 统一界面 · 4 指挥队友。全程用同一套关卡界面：\n" +
		"WASD 走动，E 和面前的演示交互，V 换界面风格，Q 队友轮盘，F2 蓝图。\n" +
		"[ / ] 上一个 / 下一个展台，PgUp / PgDn 换展厅。编辑器里每件都能直接拖手柄改。",
		0.0, false)
	var intro: Node3D = gallery.get_node("Plaques/Plaque_0")
	at(intro, Vector3(-3.2, 0, 13.6), atan2(-0.8, -0.6))
	intro.set_meta(&"view_from", Vector3(-6.0, 0, 11.5))
	intro.set_meta(&"view_to", Vector3(-3.2, 1.0, 13.6))
	var v := CharacterBody3D.new()
	v.set_script(Visitor)
	at(v, Layout.SPAWN, -PI * 0.5)
	put(gallery, v, "Visitor")
	var anchor: Node3D = Anchor.new()
	anchor.anchor_id = "spawn"
	anchor.role = "spawn"
	at(anchor, Layout.SPAWN)
	put(group("Anchors"), anchor, "Spawn")

const HALL_BODIES := [
	"上排 1.1–1.6：墙与门洞、地面、柱、拱、柱廊、窗户与花窗；下排 1.7–1.11：楼梯、结构组、触发器与移动体、站位与锚点、2D 平面。\n每件构件都是场景里的节点：选中它，拖 ■ 手柄或改检视器参数，保存即生效。",
	"项目里所有渲染器：上排是全屏效果（统一舞台、墨线、本质偏移、区域氛围、屏幕反馈），走进展台面对它才开始演示，离开就复原；\n下排是表面与角色（三渲二、平涂 / PBR / 厨房、家具精修、角色 Toon、彩窗与时间光）。",
	"所有关卡共用的交互界面：DualModeInteractionHud 双模三态、底部字幕与共振峰语音、解锁条件、F2 蓝图检视。\n物体只发布交互数据，界面从不认识场景节点——展台的物体和全长廊的演示台用的是同一套。",
	"霍铎听 Q 轮盘的命令：跟随、等待、去那里、拉闸、检查那盏灯、听取建议。\n他做有风险的事前都有至少 3 秒的前摇（头顶倒计时），这段时间里下令「停下」就能拦住他。",
]

func _hall_shell(h: int) -> void:
	_set_hall(h)
	var bays: int = Layout.HALL_BAYS[h]
	var length := bays * BAY + 10.0
	var tag := "H%d_" % (h + 1)
	floor_zone(tag + "Floor", Vector3(-9, 0, -2.5), rect(length, Layout.HALL_PITCH), 11, false, Color(0.36, 0.37, 0.4))
	floor_zone(tag + "Aisle", Vector3(-9, 0.02, 9.0), rect(length, 3.0), 11, false, Color(0.5, 0.2, 0.17))
	for row in 2:
		for i in bays:
			if h == 0 and row == 1 and i == 5:
				continue  # hall 1 row B has five exhibits
			floor_zone("%sPad_%d_%d" % [tag, row + 1, i + 1], Vector3(i * BAY + 0.2, 0.03, -0.8 if row == 0 else 13.2), rect(BAY - 1.4, 8.8), 11, false, Color(0.74, 0.72, 0.68))
	var back := mat(Color(0.3, 0.33, 0.4))
	wall(tag + "BackWallA", Vector3(-2, 0, -1.6), Vector3(bays * BAY - 1.0, 0, -1.6), 4.5).wall_material = back
	wall(tag + "BackWallB", Vector3(-2, 0, 22.6), Vector3(bays * BAY - 1.0, 0, 22.6), 4.5).wall_material = back
	var sign := Label3D.new()
	sign.text = Layout.HALL_TITLES[h]
	sign.pixel_size = 0.006
	sign.font_size = 64
	sign.outline_size = 12
	sign.modulate = Color(1.0, 0.86, 0.55)
	sign.render_priority = 110
	at(sign, Vector3(-2.0, 4.0, 10.5), -PI * 0.5)
	put(group("Signs"), sign, tag + "Sign")
	var n := plaque(str(h + 1), Layout.HALL_TITLES[h], HALL_BODIES[h], 0.0, false)
	at(n, Vector3(-3.2, 0, 7.4), atan2(-0.8, 0.6))
	n.set_meta(&"view_from", Vector3(-6.0, 0, oz + 9.5))
	n.set_meta(&"view_to", Vector3(-3.2, 1.0, oz + 7.4))

# ── hall 1: 关卡搭建 ─────────────────────────────────────────────────────────

func _part1() -> void:
	_set_hall(0)
	_walls_exhibit(0.0)
	_floor_exhibit(BAY)
	_column_exhibit(BAY * 2.0)
	_arch_exhibit(BAY * 3.0)
	_colonnade_exhibit(BAY * 4.0)
	_window_exhibit(BAY * 5.0)
	_stair_exhibit(0.0)
	_assembly_exhibit(BAY)
	_trigger_exhibit(BAY * 2.0)
	_station_exhibit(BAY * 3.0)
	_plan_exhibit(BAY * 4.0)

func _walls_exhibit(x: float) -> void:
	plaque("1.1", "墙与门洞",
		"选中墙：两端 ■ 拖动改长度和方向，靠近别的墙端或柱心会吸上。\n" +
		"2D 里用 D / N 单击墙放门 / 窗；墙中的洞口手柄沿墙滑动，Ctrl+单击删除。\n" +
		"检视器：wall_height 墙高、wall_thickness 墙厚、openings 门窗表。\n" +
		"演示：左墙来回改墙高；长墙轮换门窗组合；右侧两墙在柱心相接。",
		x + 5.0, false)
	var short := wall("Wall_Height", Vector3(x + 0.8, 0, 1.5), Vector3(x + 4.3, 0, 1.5))
	demo("Demo_WallHeight", short, Demo.Mode.SWEEP, "wall_height", Vector3(x + 2.5, 0, 2.0), "墙高", {"sweep_from": 1.2, "sweep_to": 4.0, "period": 3.0, "caption_height": 4.6})
	var door := {"from": 1.2, "to": 2.1, "bottom": 0.0, "top": 2.1}
	var win := {"from": 3.6, "to": 4.8, "bottom": 0.9, "top": 2.1}
	var win2 := {"from": 5.8, "to": 7.0, "bottom": 0.9, "top": 2.1}
	var long := wall("Wall_Openings", Vector3(x + 0.8, 0, 5.8), Vector3(x + 8.8, 0, 5.8), 2.75, [door, win])
	demo("Demo_Openings", long, Demo.Mode.CYCLE, "openings", Vector3(x + 4.8, 0, 6.3), "门窗组合",
		{"values": [[door], [door, win], [door, win, win2], []], "labels": PackedStringArray(["一扇门", "门 + 窗", "门 + 两扇窗", "实墙"]), "period": 2.2})
	column("Column_Corner", Vector3(x + 8.8, 0, 1.0), 0, 0.28, 2.9)
	wall("Wall_CornerA", Vector3(x + 5.6, 0, 1.0), Vector3(x + 8.8, 0, 1.0))
	wall("Wall_CornerB", Vector3(x + 8.8, 0, 1.0), Vector3(x + 8.8, 0, 4.0))

func _floor_exhibit(x: float) -> void:
	plaque("1.2", "地面",
		"选中地面：每个顶点都有 ■ 手柄，拖动改形状。\n" +
		"2D 里 F 工具拖出矩形；Ctrl+单击边加顶点，Ctrl+单击顶点删除。\n" +
		"检视器：polygon 顶点、floor_thickness 厚度、pattern 花纹。\n" +
		"地面决定可走的格子；演示：同一块地面轮换矩形、L 形、六边形。",
		x + 5.0, false)
	var l_shape := PackedVector2Array([Vector2(0, 0), Vector2(6, 0), Vector2(6, 2.5), Vector2(3, 2.5), Vector2(3, 6), Vector2(0, 6)])
	var hexagon := PackedVector2Array()
	for i in 6:
		var a := TAU * float(i) / 6.0
		hexagon.append(Vector2(3, 3) + Vector2(cos(a), sin(a)) * 3.0)
	var f := floor_zone("Floor_Shapes", Vector3(x + 2.0, 0.1, 1.0), l_shape, 10, true)
	demo("Demo_FloorShape", f, Demo.Mode.CYCLE, "polygon", Vector3(x + 5.0, 0, 4.0), "地面形状",
		{"values": [l_shape, rect(6, 6), hexagon], "labels": PackedStringArray(["L 形（6 个顶点）", "矩形（4 个顶点）", "六边形（6 个顶点）"]), "period": 2.5, "caption_height": 2.2})

func _column_exhibit(x: float) -> void:
	plaque("1.3", "柱",
		"柱础 + 柱身 + 柱头，带碰撞；圆心是墙、拱、柱廊的吸附点。\n" +
		"选中柱：半径 ■ 手柄拖动改粗细；2D 里 C 工具单击放柱。\n" +
		"检视器：style 圆 / 方 / 八角 / 束柱、radius、height、柱础与柱头高。\n" +
		"后排四种样式；前左轮换样式，前右拆开看三段组成。",
		x + 5.0, false)
	var names := ["Round", "Square", "Octagonal", "Clustered"]
	for i in 4:
		column("Column_" + names[i], Vector3(x + 1.6 + i * 2.25, 0, 1.6), i, 0.32, 3.2)
	var live := column("Column_Live", Vector3(x + 3.0, 0, 5.6), 0, 0.36, 3.0)
	demo("Demo_ColumnStyle", live, Demo.Mode.CYCLE, "style", Vector3(x + 3.0, 0, 5.6), "柱样式",
		{"values": [0, 1, 2, 3], "labels": PackedStringArray(["圆柱", "方柱", "八角柱", "束柱"]), "period": 1.8, "caption_height": 3.8})
	var parts := column("Column_Exploded", Vector3(x + 7.0, 0, 5.6), 3, 0.36, 3.0)
	demo("Demo_ColumnExplode", parts, Demo.Mode.EXPLODE, "", Vector3(x + 7.0, 0, 5.6), "拆解：柱础 / 柱身 / 柱头",
		{"spread": 0.7, "period": 2.5, "caption_height": 4.6})

func _arch_exhibit(x: float) -> void:
	plaque("1.4", "拱",
		"两点之间的拱，可带门柱和拱肩填充；两端 ■ 拖动改跨度，常吸到柱心。\n" +
		"2D 里 A 工具单击两个支点放拱。\n" +
		"检视器：profile 剖面、spring_height 起拱高、rise 矢高、band 拱圈、fill_to 填充。\n" +
		"后排四种剖面；前左来回扫动矢高，前右轮换剖面。",
		x + 5.0, false)
	var names := ["Round", "Pointed", "Segmental", "Flat"]
	for i in 4:
		var a: Node3D = Arch.new()
		a.profile = i
		a.end_point = Vector3(1.9, 0, 0)
		a.spring_height = 1.9
		a.rise = 0.95
		at(a, Vector3(x + 0.4 + i * 2.4, 0, 1.6))
		put(group("Structure"), a, "Arch_" + names[i])
	var rise: Node3D = Arch.new()
	rise.end_point = Vector3(3.6, 0, 0)
	rise.spring_height = 2.0
	rise.rise = 1.2
	at(rise, Vector3(x + 0.6, 0, 5.6))
	put(group("Structure"), rise, "Arch_Rise")
	demo("Demo_ArchRise", rise, Demo.Mode.SWEEP, "rise", Vector3(x + 2.4, 0, 5.6), "矢高", {"sweep_from": 0.3, "sweep_to": 2.4, "period": 3.0, "caption_height": 5.0})
	var prof: Node3D = Arch.new()
	prof.end_point = Vector3(3.6, 0, 0)
	prof.spring_height = 2.0
	prof.rise = 1.6
	at(prof, Vector3(x + 5.6, 0, 5.6))
	put(group("Structure"), prof, "Arch_Profile")
	demo("Demo_ArchProfile", prof, Demo.Mode.CYCLE, "profile", Vector3(x + 7.4, 0, 5.6), "拱剖面",
		{"values": [0, 1, 2, 3], "labels": PackedStringArray(["半圆拱", "尖拱", "弧拱", "平拱"]), "period": 2.0, "caption_height": 4.6})

func _colonnade_exhibit(x: float) -> void:
	plaque("1.5", "柱廊",
		"一个节点生成一排柱和拱；两端 ■ 拖动改总长，开间自动均分，每根柱心都是吸附点。\n" +
		"2D 里 L 工具单击两点放柱廊（约 2.5 m 一跨）。\n" +
		"检视器：bays 开间、柱样式 / 半径 / 高、拱剖面、rise_ratio 矢高比。\n" +
		"后排轮换开间数；前排把柱廊拆开，看它由哪些柱和拱组成。",
		x + 5.0, false)
	var c: Node3D = Colonnade.new()
	c.end_point = Vector3(8.0, 0, 0)
	c.bays = 3
	at(c, Vector3(x + 1.0, 0, 1.4))
	put(group("Structure"), c, "Colonnade_Bays")
	demo("Demo_Bays", c, Demo.Mode.CYCLE, "bays", Vector3(x + 5.0, 0, 1.4), "开间数",
		{"values": [2, 3, 4, 6], "labels": PackedStringArray(["2 跨", "3 跨", "4 跨", "6 跨"]), "period": 2.0, "caption_height": 4.4})
	var e: Node3D = Colonnade.new()
	e.end_point = Vector3(6.0, 0, 0)
	e.bays = 2
	e.column_style = 3
	at(e, Vector3(x + 2.0, 0, 5.4))
	put(group("Structure"), e, "Colonnade_Exploded")
	demo("Demo_ColonnadeExplode", e, Demo.Mode.EXPLODE, "", Vector3(x + 5.0, 0, 5.4), "拆解：柱 + 拱",
		{"spread": 0.9, "period": 2.5, "caption_height": 5.2})

## Windows: recipe windows placed under a wall cut their own opening (arched, round); the
## chapter-1 gothic kit lines a wall with paired lancets, a rose and an oculus.
func _window_exhibit(x: float) -> void:
	plaque("1.6", "窗户与花窗",
		"把窗户构件拖到一面墙下面（成为墙的子节点），墙按窗的轮廓自动开洞：左墙的拱窗、圆窗就是这样。\n" +
		"后墙是第一章的花窗：成对尖券窗衬板（RecipeGothicLancetBay）与辐射花窗（RecipeGothicRoseWindow），右墙是哥特圆窗。\n" +
		"检视器：拱窗 cols / rows 窗格、圆窗 radius / grid、花窗 spokes 辐条数。\n" +
		"演示：花窗轮换辐条数，拱窗轮换窗格列数。彩窗玻璃与时间光见 2.10。",
		x + 5.0, false)
	var back := wall("Wall_Gothic", Vector3(x + 0.4, 0, 0.6), Vector3(x + 9.4, 0, 0.6), 6.4)
	back.wall_material = mat(Color(0.78, 0.74, 0.66))
	var lancet: Node3D = LancetRecipe.new()
	at(lancet, Vector3(x + 2.6, 0, 0.86))
	put(group("Windows"), lancet, "Window_LancetPair")
	var rose: Node3D = RoseRecipe.new()
	at(rose, Vector3(x + 6.8, 0, 0.86))
	put(group("Windows"), rose, "Window_Rose")
	demo("Demo_RoseSpokes", rose, Demo.Mode.CYCLE, "spokes", Vector3(x + 6.8, 0, 1.6), "花窗辐条",
		{"values": [8, 12, 16], "labels": PackedStringArray(["8 辐", "12 辐", "16 辐"]), "period": 2.4, "caption_height": 6.6})
	var front := wall("Wall_RecipeWindows", Vector3(x + 0.5, 0, 7.0), Vector3(x + 0.5, 0, 2.2), 3.4)
	var arched: Node3D = ArchedWindow.new()
	arched.set("width", 1.0)
	arched.set("height", 2.1)
	arched.set("cols", 3)
	# Children sit along the wall's own direction (here -Z), turned to lie in its plane.
	arched.position = Vector3(0, 0.8, -1.4)
	arched.rotation.y = PI * 0.5
	put(front, arched, "ArchedWindow")
	var round_win: Node3D = RoundWindow.new()
	round_win.set("radius", 0.6)
	round_win.position = Vector3(0, 1.9, -3.5)
	round_win.rotation.y = PI * 0.5
	put(front, round_win, "RoundWindow")
	demo("Demo_ArchedCols", arched, Demo.Mode.CYCLE, "cols", Vector3(x + 1.2, 0, 5.6), "拱窗窗格",
		{"values": [2, 3, 5], "labels": PackedStringArray(["2 列", "3 列", "5 列"]), "period": 2.2, "caption_height": 3.9})
	var stub := wall("Wall_Oculus", Vector3(x + 9.5, 0, 2.2), Vector3(x + 9.5, 0, 5.8), 3.4)
	stub.wall_material = mat(Color(0.78, 0.74, 0.66))
	var oc: Node3D = Oculus.new()
	oc.radius = 0.7
	at(oc, Vector3(x + 9.34, 2.0, 4.0), -PI * 0.5)
	put(group("Windows"), oc, "Window_Oculus")

func _stair_exhibit(x: float) -> void:
	plaque("1.7", "楼梯",
		"从起点到终点的直跑楼梯，踏步按标准步高自动分；两端 ■ 在平面上拖动，高度保持。\n" +
		"2D 里 S 工具单击楼梯底、再单击楼梯顶（默认升高 3 m）。\n" +
		"检视器：start_point / end_point（y 是高度）、stair_width、standard_step_height。\n" +
		"演示：轮换楼梯宽度；可以走上去，平台由四根柱撑着。",
		x + 5.0, true)
	var s: Node3D = Stair.new()
	s.start_point = Vector3.ZERO
	s.end_point = Vector3(4.5, 2.4, 0)
	s.stair_width = 1.4
	at(s, Vector3(x + 0.8, 0, 17.0))
	put(group("Stairs"), s, "Stair")
	demo("Demo_StairWidth", s, Demo.Mode.CYCLE, "stair_width", Vector3(x + 3.0, 0, 17.0), "楼梯宽度",
		{"values": [1.0, 1.4, 2.2], "labels": PackedStringArray(["1.0 m", "1.4 m", "2.2 m"]), "period": 2.2, "caption_height": 4.4})
	floor_zone("Floor_Landing", Vector3(x + 5.3, 2.4, 15.5), rect(3.5, 3.0), 10)
	for p in [Vector2(5.5, 15.7), Vector2(8.6, 15.7), Vector2(5.5, 18.3), Vector2(8.6, 18.3)]:
		column("Landing_Post", Vector3(x + p.x, 0, p.y), 1, 0.15, 2.28)

func _assembly_exhibit(x: float) -> void:
	plaque("1.8", "结构组与暴露参数",
		"多选几件构件，在「关卡结构」面板点「组合选中」，它们就成了一个结构组。\n" +
		"面板里挑成员和属性「暴露」，结构组检视器出现「参数/名字」：一个值驱动所有绑定的成员。\n" +
		"「存为组件场景」保存成 .tscn，可以到处复用，每个实例有自己的参数值。\n" +
		"演示：「参数/高度」同时驱动两根柱高和拱的起拱高。",
		x + 5.0, true)
	var a: Node3D = Assembly.new()
	at(a, Vector3(x + 3.5, 0, 17.0))
	put(group("Structure"), a, "Portal")
	var left: Node3D = Column.new()
	left.radius = 0.3
	put(a, left, "Left")
	var right: Node3D = Column.new()
	right.radius = 0.3
	right.position = Vector3(3.0, 0, 0)
	put(a, right, "Right")
	var top: Node3D = Arch.new()
	top.end_point = Vector3(3.0, 0, 0)
	top.jambs = false
	top.spring_height = 3.0
	top.rise = 1.2
	put(a, top, "Top")
	a.expose("高度", "Left", "height")
	a.expose("高度", "Right", "height")
	a.expose("高度", "Top", "spring_height")
	a.expose("柱半径", "Left", "radius")
	a.expose("柱半径", "Right", "radius")
	a.values["高度"] = 3.0
	a.values["柱半径"] = 0.3
	demo("Demo_PortalHeight", a, Demo.Mode.SWEEP, "参数/高度", Vector3(x + 5.0, 0, 17.0), "结构组参数",
		{"sweep_from": 2.0, "sweep_to": 4.4, "period": 3.0, "caption_height": 6.2})

func _trigger_exhibit(x: float) -> void:
	plaque("1.9", "触发器与移动体",
		"绿色区域是触发器：走进去时按顺序执行动作——打开闸门（MoverAction）、点亮灯（SetPropertyAction）。\n" +
		"闸门是移动体：它下面的节点在静止与打开姿态之间移动；检视器 preview 滑条可在编辑器里预览。\n" +
		"2D 里 T 工具拖出触发区，M 工具拖出移动体；动作在检视器 actions 里加。\n" +
		"运行时走进绿区看闸门升起，穿过门洞离开时闸门落下。",
		x + 5.0, true)
	wall("Wall_Gate", Vector3(x + 0.8, 0, 17.0), Vector3(x + 9.2, 0, 17.0), 3.2, [{"from": 3.6, "to": 5.2, "bottom": 0.0, "top": 2.7}])
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.78, 0.5)
	lamp.light_energy = 0.3
	lamp.omni_range = 6.0
	at(lamp, Vector3(x + 5.2, 3.1, 16.2))
	put(group("Structure"), lamp, "GateLamp")
	var m := gate_mover("Gate", Vector3(x + 5.2, 0, 17.0))
	for spec in [["Trigger_Enter", Trigger.How.ZONE_ENTER, MoverAct.Command.OPEN, "4.0"], ["Trigger_Leave", Trigger.How.ZONE_EXIT, MoverAct.Command.CLOSE, "0.3"]]:
		var t: Node3D = Trigger.new()
		t.trigger_id = "gallery_" + str(spec[0]).to_lower()
		t.how = spec[1]
		t.size = Vector3(3.0, 2.2, 3.0)
		t.once = false
		t.show_in_game = spec[1] == Trigger.How.ZONE_ENTER  # one green box is enough
		t.condition = "参观者走进 / 离开闸门前的绿区"
		at(t, Vector3(x + 5.2, 0, 14.9))
		put(group("Triggers"), t, spec[0])
		var open := MoverAct.new()
		open.mover = t.get_path_to(m)
		open.command = spec[2]
		var light := SetProp.new()
		light.target = t.get_path_to(lamp)
		light.property = "light_energy"
		light.value = spec[3]
		var acts: Array[LevelAction] = [open, light]
		t.actions = acts

## An iron gate that rises 2.5 m (LevelMover3D with a barred leaf and its collision).
func gate_mover(title: String, p: Vector3) -> Node3D:
	var m: Node3D = Mover.new()
	m.open_offset = Vector3(0, 2.5, 0)
	m.duration = 1.2
	m.plan_size = Vector2(1.6, 0.25)
	at(m, p)
	put(group("Movers"), m, title)
	var bars := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.6, 2.7, 0.1)
	bars.mesh = mesh
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.18, 0.17, 0.16)
	iron.metallic = 0.7
	iron.roughness = 0.45
	bars.material_override = iron
	bars.position = Vector3(0, 1.35, 0)
	put(m, bars, "Bars")
	var body := StaticBody3D.new()
	put(bars, body, "Body")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = mesh.size
	shape.shape = box
	put(body, shape, "Shape")
	return m

func _station_exhibit(x: float) -> void:
	plaque("1.10", "站位与锚点",
		"站位是家具、灯、门柱占的地：被占的格子在玩法里不算空地；角点 ■ 拖动改占地。\n" +
		"锚点（黄色菱形）是出生点、讲台、出口等玩法位置，关卡代码按 anchor_id 读取。\n" +
		"两者运行时都看不见：在编辑器 3D 里是半透明盒子和标记，在 2D 平面里是橙色和黄色。\n" +
		"2D 里 B 工具拖出站位，K 工具单击放锚点。演示：轮换站位占地。",
		x + 5.0, true)
	var s := station("Station_Desk", Vector3(x + 2.6, 0, 15.6), Vector2(1.5, 0.8))
	s.show_in_game = true
	demo("Demo_Footprint", s, Demo.Mode.CYCLE, "footprint", Vector3(x + 2.6, 0, 15.6), "站位占地",
		{"values": [Vector2(1.5, 0.8), Vector2(2.4, 1.2), Vector2(1.0, 1.0)], "labels": PackedStringArray(["1.5 × 0.8 m", "2.4 × 1.2 m", "1.0 × 1.0 m"]), "period": 2.2, "caption_height": 2.4})
	var s2 := station("Station_Shelf", Vector3(x + 7.0, 0, 15.6), Vector2(2.0, 1.0), 1.8)
	s2.show_in_game = true
	for spec in [["lectern", 2.0], ["pendulum", 5.0], ["exit", 8.0]]:
		var an: Node3D = Anchor.new()
		an.anchor_id = spec[0]
		an.role = spec[0]
		at(an, Vector3(x + spec[1], 0, 19.5))
		put(group("Anchors"), an, "Anchor_" + spec[0])

func _plan_exhibit(x: float) -> void:
	plaque("1.11", "2D 平面与注释牌",
		"切到 Godot 的 2D 标签：这个长廊的平面图画在 2D 视口上，可以直接画、拖、框选。\n" +
		"工具栏「关卡平面」：选择 V、墙 W、地面 F、门 D、窗 N、柱 C、拱 A、柱廊 L……\n" +
		"F1 开关帮助卡（说明当前工具或选中构件）、Home 适配视图、方向键微移、R 旋转 90°。\n" +
		"注释牌（O 工具）写在关卡里，平面上显示标题。后面这间小屋留给你练手。",
		x + 5.0, true)
	floor_zone("Floor_Practice", Vector3(x + 2.0, 0.08, 14.5), rect(6.0, 5.0), 10, true)
	wall("Practice_Front", Vector3(x + 2.0, 0, 14.5), Vector3(x + 8.0, 0, 14.5), 1.2, [{"from": 2.5, "to": 3.5, "bottom": 0.0, "top": 1.2}])
	wall("Practice_Right", Vector3(x + 8.0, 0, 14.5), Vector3(x + 8.0, 0, 19.5), 1.2)
	wall("Practice_Back", Vector3(x + 8.0, 0, 19.5), Vector3(x + 2.0, 0, 19.5), 1.2)
	wall("Practice_Left", Vector3(x + 2.0, 0, 19.5), Vector3(x + 2.0, 0, 14.5), 1.2)
	column("Practice_Column", Vector3(x + 5.0, 0, 17.0), 0, 0.25, 1.2)
	var n: Node3D = Note.new()
	n.title = "练习：给这间屋加一扇窗"
	n.body = "2D 里按 N，单击右墙。"
	n.plaque_size = Vector2(1.4, 0.6)
	n.show_in_game = true
	at(n, Vector3(x + 3.4, 0.08, 18.6), PI)
	put(group("Notes"), n, "Note_Practice")

# ── hall 2: 渲染器 ───────────────────────────────────────────────────────────

func _part2() -> void:
	_set_hall(1)
	# Row A: whole-screen renderers, each runs while you stand in front of it.
	_stage_exhibit(0.0)
	_ink_exhibit(BAY)
	_essence_exhibit(BAY * 2.0)
	_atmosphere_exhibit(BAY * 3.0)
	_veil_exhibit(BAY * 4.0)
	# Row B: surfaces and characters.
	_toon_exhibit(0.0)
	_surface_exhibit(BAY)
	_furniture_exhibit(BAY * 2.0)
	_character_exhibit(BAY * 3.0)
	_glass_exhibit(BAY * 4.0)

## A small set piece for the whole-screen renderers: colonnade, wall corner, specimens.
func _render_set(x: float, tag: String) -> void:
	var c: Node3D = Colonnade.new()
	c.end_point = Vector3(6.0, 0, 0)
	c.bays = 2
	at(c, Vector3(x + 1.5, 0, 1.2))
	put(group("Structure"), c, tag + "_Colonnade")
	wall(tag + "_WallA", Vector3(x + 7.5, 0, 1.2), Vector3(x + 9.2, 0, 1.2), 3.2)
	wall(tag + "_WallB", Vector3(x + 9.2, 0, 1.2), Vector3(x + 9.2, 0, 5.0), 3.2)
	sample(tag + "_Plain", Sample.Kind.PLAIN, Vector3(x + 3.0, 0, 5.0))
	sample(tag + "_Toon", Sample.Kind.HALL_FINISH, Vector3(x + 6.5, 0, 5.0), 0.0, 1)

static func preset(env: Dictionary) -> Dictionary:
	var out := {}
	for k in env:
		out["environment:" + k] = env[k]
	return out

func _stage_exhibit(x: float) -> void:
	plaque("2.1", "统一舞台（AcademyStage）",
		"每个关卡都经 AcademyLevelPipeline.bootstrap_viewport 拿到同一个舞台：Filmic 色调、SSAO、3 级 SDFGI、柔光辉光、薄雾。\n" +
		"关卡不能自己建环境或后处理（架构审计会拦）；要改只能在 AcademyStage 一处改。\n" +
		"站到展台前面对它：依次关掉 SDFGI、SSAO、辉光、雾，看每一项贡献了什么；离开自动复原。\n" +
		"E：手动下一项。",
		x + 5.0, false)
	_render_set(x, "Stage")
	var full := {"sdfgi_enabled": true, "ssao_enabled": true, "glow_enabled": true, "fog_enabled": true}
	var presets := []
	for off in ["", "sdfgi_enabled", "ssao_enabled", "glow_enabled", "fog_enabled", "all"]:
		var p := full.duplicate()
		for k in p:
			if off == "all" or k == off:
				p[k] = false
		presets.append(preset(p))
	demo("Demo_Stage", ENV_PATH, Demo.Mode.CYCLE, "", Vector3(x + 5.0, 0, 3.6), "统一舞台",
		{"values": presets, "labels": PackedStringArray(["全部开启（默认）", "关 SDFGI 全局光照", "关 SSAO 环境光遮蔽", "关辉光", "关雾", "全部关闭"]), "period": 2.6, "caption_height": 3.6, "active_area": area(0, 0)})

func _ink_exhibit(x: float) -> void:
	plaque("2.2", "墨线描边（HallInk）",
		"原生分辨率的全屏描边：读深度和法线画出轮廓，三渲二画面的线条都来自它。\n" +
		"统一舞台自动挂上（attach_ink）；参数 opacity 浓淡、ink_radius 线宽。\n" +
		"演示：默认、关闭、粗线三档轮换，对比柱廊和样品的轮廓。\n" +
		"需要 Forward+ 渲染（读深度 / 法线缓冲）。",
		x + 5.0, false)
	_render_set(x, "Ink")
	var p := "material_override:shader_parameter/"
	demo("Demo_Ink", INK_PATH, Demo.Mode.CYCLE, "", Vector3(x + 5.0, 0, 3.6), "墨线描边",
		{"values": [{p + "opacity": 0.84, p + "ink_radius": 1.0}, {p + "opacity": 0.0, p + "ink_radius": 1.0}, {p + "opacity": 1.0, p + "ink_radius": 2.4}],
		"labels": PackedStringArray(["默认 opacity 0.84", "关闭 opacity 0", "粗线 ink_radius 2.4"]), "period": 2.4, "caption_height": 3.6, "active_area": area(0, 1)})

func _essence_exhibit(x: float) -> void:
	plaque("2.3", "本质偏移（EssenceShift）",
		"全屏扭曲与红蓝偏移，表示现实不稳定；画在墨线之前，线条保持清晰，界面不受影响。\n" +
		"统一舞台挂上时是隐藏的（attach_essence）；关卡打开 visible 并驱动 instability 0–1。\n" +
		"演示：关、轻、中、强四档。\n" +
		"focus 是扭曲中心（屏幕坐标 0–1）。",
		x + 5.0, false)
	_render_set(x, "Essence")
	var p := "material_override:shader_parameter/instability"
	demo("Demo_Essence", ESSENCE_PATH, Demo.Mode.CYCLE, "", Vector3(x + 5.0, 0, 3.6), "本质偏移",
		{"values": [{"visible": false, p: 0.0}, {"visible": true, p: 0.25}, {"visible": true, p: 0.55}, {"visible": true, p: 0.9}],
		"labels": PackedStringArray(["关", "轻 0.25", "中 0.55", "强 0.9"]), "period": 2.4, "caption_height": 3.6, "active_area": area(0, 2)})

func _atmosphere_exhibit(x: float) -> void:
	plaque("2.4", "区域氛围（atmosphere_for）",
		"AcademyRenderProfile.atmosphere_for(区域, 暗室程度) 给出雾色、雾密度和环境光，按区域分级。\n" +
		"区域：arcade 拱廊、archive 档案、shaft 竖井、underdeck 甲板下……暗室程度把它们压向深蓝。\n" +
		"演示：轮换几个区域与一档暗室。\n" +
		"注意远处柱廊被雾吃掉的程度。",
		x + 5.0, false)
	_render_set(x, "Atmos")
	var values := []
	var labels := PackedStringArray()
	for spec in [["arcade", 0.0, "arcade 拱廊"], ["archive", 0.0, "archive 档案"], ["shaft", 0.0, "shaft 竖井"], ["underdeck", 0.0, "underdeck 甲板下"], ["arcade", 0.8, "arcade + 暗室 0.8"]]:
		var a: Dictionary = RenderProfile.atmosphere_for(spec[0], spec[1])
		values.append(preset({"fog_enabled": true, "fog_light_color": a.fog_color, "fog_density": a.fog_density * 6.0, "ambient_light_energy": a.ambient}))
		labels.append(spec[2])
	demo("Demo_Atmosphere", ENV_PATH, Demo.Mode.CYCLE, "", Vector3(x + 5.0, 0, 3.6), "区域氛围（雾密度 ×6 便于看清）",
		{"values": values, "labels": labels, "period": 2.6, "caption_height": 3.6, "active_area": area(0, 3)})

func _veil_exhibit(x: float) -> void:
	plaque("2.5", "屏幕反馈（NightVeil）",
		"画在界面层的全屏反馈：fracture 碎裂、rainfall 雨幕、unrest 不安，各 0–1。\n" +
		"房间视图在规则受压、夜雨、紧张时驱动它；它不改动 3D 场景本身。\n" +
		"演示：关、碎裂、雨幕、不安四档。\n" +
		"它和本质偏移是两层：一个扭曲画面，一个盖在画面上。",
		x + 5.0, false)
	_render_set(x, "Veil")
	var p := "material:shader_parameter/"
	demo("Demo_Veil", VEIL_PATH, Demo.Mode.CYCLE, "", Vector3(x + 5.0, 0, 3.6), "屏幕反馈",
		{"values": [{"visible": false}, {"visible": true, p + "fracture": 0.8, p + "rainfall": 0.0, p + "unrest": 0.0}, {"visible": true, p + "fracture": 0.0, p + "rainfall": 0.8, p + "unrest": 0.0}, {"visible": true, p + "fracture": 0.0, p + "rainfall": 0.0, p + "unrest": 0.8}],
		"labels": PackedStringArray(["关", "fracture 碎裂", "rainfall 雨幕", "unrest 不安"]), "period": 2.4, "caption_height": 3.6, "active_area": area(0, 4)})

func _toon_exhibit(x: float) -> void:
	plaque("2.6", "三渲二表面（HallFinish）",
		"AcademyRenderProfile.make_hall_finish(颜色, …)：蓝图王子式的色块明暗分级 + 三平面纹理，大厅与远征的不透明表面都用它。\n" +
		"参数：wood 木纹、runner 地毯、pale_wash 拱顶淡彩、toon_on / toon_strength 色阶强度。\n" +
		"左：普通 StandardMaterial3D 对照；右：轮换 HallFinish 的几种用法，最后一档关掉色阶。\n" +
		"柱和墙用的是同一个材质构建函数。",
		x + 5.0, true)
	sample("Toon_Plain", Sample.Kind.PLAIN, Vector3(x + 2.8, 0, 16.5), PI)
	var s := sample("Toon_Live", Sample.Kind.HALL_FINISH, Vector3(x + 6.8, 0, 16.5), PI)
	demo("Demo_Toon", s, Demo.Mode.CYCLE, "variant", Vector3(x + 6.8, 0, 16.5), "HallFinish",
		{"values": [0, 1, 2, 3, 4], "labels": PackedStringArray(["石灰墙面", "胡桃木", "红毯", "拱顶淡彩", "关闭色阶"]), "period": 2.2, "caption_height": 2.7})

func _surface_exhibit(x: float) -> void:
	plaque("2.7", "平涂、PBR 预设与厨房饰面",
		"左：PaintedSurface 平涂（大厅 04 的机械套件，按材质名 walnut / oxblood / paper… 上色）。\n" +
		"中：apply_material_preset 的 PBR 预设：黄铜、铁、玻璃、门漆、砖、粉笔、琥珀灯。\n" +
		"右：热厨的 AcademyTile 地砖 / 墙砖与 KitchenFinish 灰泥 / 木作。\n" +
		"三个样品各自轮换，E 手动换下一种。",
		x + 5.0, true)
	var specs := [["Painted", Sample.Kind.PAINTED, 1.8, 6], ["Pbr", Sample.Kind.PBR_PRESET, 5.0, 7], ["Kitchen", Sample.Kind.KITCHEN, 8.2, 4]]
	for spec in specs:
		var s := sample("Surface_" + spec[0], spec[1], Vector3(x + spec[2], 0, 16.5), PI)
		var vals := []
		for i in spec[3]:
			vals.append(i)
		demo("Demo_Surface" + spec[0], s, Demo.Mode.CYCLE, "variant", Vector3(x + spec[2], 0, 16.5), {"Painted": "平涂", "Pbr": "PBR 预设", "Kitchen": "厨房饰面"}[spec[0]],
			{"values": vals, "period": 2.0, "caption_height": 2.7})

func _furniture_exhibit(x: float) -> void:
	plaque("2.8", "家具精修（AcademyFurnitureCatalog）",
		"所有家具都经统一家具库加载，并按部件名分配 PBR 预设：胡桃木清漆、陈年橡木、拉丝黄铜、锻铁、亚麻、毛呢、皮革、蜂蜡、石板。\n" +
		"后面的桌椅、烛台、书架是关卡清单 objects 里声明的目录件（编辑器里显示为站位框，运行时才生成）。\n" +
		"前面的样品轮换九种预设。\n" +
		"禁止在关卡里绕过家具库或给整件家具平涂一种颜色。",
		x + 5.0, true)
	var s := sample("Furniture_Presets", Sample.Kind.FURNITURE_PRESET, Vector3(x + 7.2, 0, 15.8), PI)
	var vals := []
	for i in 9:
		vals.append(i)
	demo("Demo_FurniturePreset", s, Demo.Mode.CYCLE, "variant", Vector3(x + 7.2, 0, 15.8), "家具材质预设",
		{"values": vals, "period": 1.8, "caption_height": 2.7})
	# Footprints of the catalog furniture GalleryLevel spawns (manifest objects).
	var c := Layout.centre(1, 1, 2) - Vector3(0, 0, oz)
	station("Furniture_Table", c + Vector3(-2.2, 0, -0.5), Vector2(2.2, 0.9), 0.75)
	station("Furniture_Shelf", c + Vector3(1.2, 0, 2.2), Vector2(2.0, 0.5), 2.0)

func _character_exhibit(x: float) -> void:
	plaque("2.9", "角色 Toon（ProductionCast）",
		"正式人形统一写实 6.5 头身，走同一条加载管线：ProductionCast.attach_hero(节点, 角色) 载入模型、上 CastDielectric 饰面、播放 idle。\n" +
		"群众角色用 attach(节点, 体型) 从同一副 R-05 骨架生成。\n" +
		"演示：轮换几位主角。\n" +
		"管线说明见 docs/production/characters.md。",
		x + 5.0, true)
	var s := sample("Character", Sample.Kind.CHARACTER, Vector3(x + 5.0, 0, 16.5), PI)
	demo("Demo_Character", s, Demo.Mode.CYCLE, "variant", Vector3(x + 5.0, 0, 16.5), "角色",
		{"values": [0, 1, 2, 3], "period": 3.0, "caption_height": 2.9})

func _glass_exhibit(x: float) -> void:
	plaque("2.10", "彩窗玻璃与时间光",
		"第一章大厅的彩窗：StainedGlass 玻璃、Tyndall 光柱、光晕三种着色器，外加投影聚光灯。\n" +
		"只有外窗引入时间光：set_hour(h) 传到每个窗构件的 apply_hour(h)，白天光柱和地面光斑亮起，夜里只剩玻璃的微光。\n" +
		"演示：时间从凌晨 4 点扫到正午再回去（E 暂停）。\n" +
		"构件：GothicLancetBay3D 尖券窗开间、GothicOculus3D 圆窗。",
		x + 5.0, true)
	var piece_root := Node3D.new()
	put(group("Windows"), piece_root, "TimeOfDay")
	var bay: Node3D = LancetBay.new()
	bay.length = 4.0
	bay.inward = 1.0
	at(bay, Vector3(x + 1.5, 0, 21.8), PI * 0.5)
	put(piece_root, bay, "LancetBay")
	var oc: Node3D = Oculus.new()
	oc.radius = 0.62
	at(oc, Vector3(x + 7.6, 3.2, 21.7), PI)
	put(piece_root, oc, "Oculus")
	wall("Glass_Backing", Vector3(x + 5.9, 0, 21.9), Vector3(x + 9.3, 0, 21.9), 4.4).wall_material = mat(Color(0.78, 0.74, 0.66))
	demo("Demo_TimeOfDay", piece_root, Demo.Mode.SWEEP, "", Vector3(x + 5.0, 0, 18.0), "时间（apply_hour）",
		{"call_method": "apply_hour", "broadcast": true, "sweep_from": 4.0, "sweep_to": 12.0, "period": 5.0, "caption_height": 3.4})

# ── hall 3: 统一界面 ─────────────────────────────────────────────────────────

static func cx(i: int) -> float:
	return float(i) * BAY + 5.0

func _part3() -> void:
	_set_hall(2)
	plaque("3.1", "交互三态（距离与准星）",
		"每个可交互物体有三档距离：9.5 m 内「可见」，4.6 m 内「可触发」，2.85 m 内且准星对准才「选中」，这时 E 生效。\n" +
		"地上三个圈就是这三档。从过道慢慢走向演示台，看界面标记怎么变化。\n" +
		"物体（AcademyInteractable）只发布数据：标题、热点、动作 id；界面由统一 HUD 画。\n" +
		"距离可在检视器 dist_selected / dist_activatable / dist_potential 里按物体调。",
		cx(0), false)
	sample("UI_Rings", Sample.Kind.RINGS, Vector3(cx(0), 0, 3.5))
	station("UI_DeskFootprint", Vector3(cx(0), 0, 3.5), Vector2(1.6, 0.7), 1.0)
	plaque("3.2", "两种界面风格（V）",
		"C+ 聚合：所有动作集中在屏幕下方一个面板；Detroit 分布：每个热点标在物体上。\n" +
		"按 V 随时切换，选择保存在用户设置里，所有关卡通用。\n" +
		"这个柜子的「切换界面风格」动作和 V 键效果一样。\n" +
		"左上角的风格胶囊显示当前风格。",
		cx(1), false)
	station("UI_CabinetFootprint", Vector3(cx(1), 0, 3.5), Vector2(1.2, 0.6), 2.0)
	plaque("3.3", "一个物体，多个动作",
		"书架有四个热点（AcademyHotspot）：取书、翻阅、放回、记下书名。\n" +
		"C+ 风格里用 1–4 或鼠标滚轮挑动作，E 确认；Detroit 风格里对准哪个热点就是哪个。\n" +
		"热点也可以各自带解锁条件（见 3.5）。\n" +
		"关卡清单里写在 interactables[].hotspots[]。",
		cx(2), false)
	station("UI_ShelfFootprint", Vector3(cx(2), 0, 3.5), Vector2(2.0, 0.5), 2.0)
	plaque("3.4", "底部字幕与共振峰语音",
		"台词统一走 UnifiedDialoguePresenter：屏幕底部字幕 + 按角色配置（voice_profile）合成的嗓音。\n" +
		"台上三个热点：霍铎说话（hale）、居民说话（resident）、内心独白（没有说话人，只有字幕）。\n" +
		"台词写在关卡清单 dialogues[] 里，自动过认知防火墙审计。\n" +
		"热点的 dialogue_id 指向哪句就播哪句。",
		cx(0), true)
	station("UI_VoiceFootprint", Vector3(cx(0), 0, 17.5), Vector2(1.6, 0.7), 1.0)
	plaque("3.5", "解锁条件与提示",
		"左边闸杆：拉下后关卡置位 flag「gallery_chest_unlocked」。\n" +
		"右边木箱的「打开」热点写了 unlock_when = 这个 flag：拉闸之前它根本不出现在界面上。\n" +
		"界面上方的提示条（toast）由关卡调用 runtime.toast() 显示。\n" +
		"同样的机制用来做「先检查再处理」的谜题。",
		cx(1), true)
	var lever := sample("UI_Lever", Sample.Kind.LEVER, Vector3(cx(1) - 1.8, 0, 17.5), PI)
	lever.show_label = false
	station("UI_ChestFootprint", Vector3(cx(1) + 1.8, 0, 17.5), Vector2(1.0, 0.6), 0.7)
	plaque("3.6", "F2 蓝图检视与 Q 轮盘",
		"F2（或黑板的热点）打开设计蓝图：本关所有物体、交互点、触发器、台词、AI 路线和审计结果。\n" +
		"3D 场景里同时显示 AI 路线与前摇节点（橙色）。\n" +
		"Q 打开队友轮盘：鼠标 / 滚轮 / 1–5 选择，E 确认，Esc 取消。第四部分专门演示它。\n" +
		"这两样都是统一管线自带的，关卡不用写一行界面代码。",
		cx(2), true)
	station("UI_BoardFootprint", Vector3(cx(2), 0, 17.5), Vector2(1.6, 0.4), 1.8)

# ── hall 4: 指挥队友 ─────────────────────────────────────────────────────────

func _part4() -> void:
	_set_hall(3)
	plaque("4.1", "Q 轮盘：跟随与等待",
		"霍铎站在这里。按 Q 打开队友轮盘，选「跟随我」，他会跟在你身后穿过展厅；选「原地等待」他就停下。\n" +
		"轮盘里的选项由关卡按情况给出（get_teammate_wheel_options），选中后作为 wheel_<id> 动作交给关卡。\n" +
		"鼠标指向 / 滚轮 / 1–5 选择，E 确认，Esc 或再按 Q 取消。\n" +
		"他走得太远会小跑追上。",
		cx(0), false)
	var spawn: Node3D = Anchor.new()
	spawn.anchor_id = "hale_spawn"
	spawn.role = "spawn"
	at(spawn, Vector3(cx(0) - 1.5, 0, 4.5))
	put(group("Anchors"), spawn, "Anchor_HaleSpawn")
	plaque("4.2", "去那里",
		"看着地面上的某一点，Q →「去那里」：霍铎走到你视线中心对着的地面。\n" +
		"地上三个色块是参考目标，也可以指过道或别的展台。\n" +
		"看向天空时，他会走到你前方 6 米处。\n" +
		"到了之后他停下等待下一条命令。",
		cx(1), false)
	for spec in [["A", Vector3(-2.5, 0, 2.0), Color(0.3, 0.6, 0.9)], ["B", Vector3(0.5, 0, 5.0), Color(0.9, 0.7, 0.25)], ["C", Vector3(3.0, 0, 1.5), Color(0.4, 0.8, 0.45)]]:
		floor_zone("Target_" + spec[0], Vector3(cx(1), 0.05, 3.5) + spec[1] - Vector3(0.6, 0, 0.6), rect(1.2, 1.2), 10, false, spec[2])
	plaque("4.3", "让队友操作机关",
		"Q →「拉闸」：霍铎走到闸杆前，先说出要做什么，头顶倒数 3 秒，然后拉下闸杆，闸门升起。\n" +
		"再下一次「拉闸」会把闸门放下。\n" +
		"闸门是 1.9 那种移动体（LevelMover3D），关卡把它交给队友去操作。\n" +
		"倒数期间下令「停下！」可以取消。",
		cx(2), false)
	wall("Team_GateWall", Vector3(cx(2) - 4.4, 0, 1.2), Vector3(cx(2) + 4.4, 0, 1.2), 3.2, [{"from": 3.6, "to": 5.2, "bottom": 0.0, "top": 2.7}])
	gate_mover("Team_Gate", Vector3(cx(2), 0, 1.2))
	var lever := sample("Team_Lever", Sample.Kind.LEVER, Vector3(cx(2) - 3.0, 0, 2.5))
	lever.show_label = false
	var reward := OmniLight3D.new()
	reward.light_color = Color(0.5, 0.8, 1.0)
	reward.light_energy = 2.0
	reward.omni_range = 3.5
	at(reward, Vector3(cx(2), 1.2, -0.3))
	put(group("Structure"), reward, "Team_GateLight")
	plaque("4.4", "前摇与喊停（AI 规则 ≥ 3 秒）",
		"Q →「检查那盏灯」：霍铎会犯一个错——去拧大发白的灯芯。动手前有 4 秒前摇：头顶倒计时、说出他的打算。\n" +
		"前摇期间 Q →「停下！」就能拦住他；不拦，灯会猛地变红。\n" +
		"关卡审计（AcademyLevelAudit）要求每个「规则失误」节点前摇至少 3 秒，并带规则标签和台词。\n" +
		"F2 里这个节点画成橙色。",
		cx(0), true)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.86, 0.6)
	lamp.light_energy = 1.2
	lamp.omni_range = 5.0
	at(lamp, Vector3(cx(0), 1.6, 17.5))
	put(group("Structure"), lamp, "Team_HazardLamp")
	station("Team_LampFootprint", Vector3(cx(0), 0, 17.5), Vector2(0.6, 0.6), 1.8)
	plaque("4.5", "听取建议",
		"Q →「听取建议」：霍铎讲讲你面前这个展台是做什么的（读它的牌子）。\n" +
		"在真实关卡里，这个选项让队友说出他对当前房间的观察。\n" +
		"他的话走底部字幕和他的嗓音（voice_profile = hale），和 3.4 一样。\n" +
		"在任何展厅都能问他，只要他跟着你。",
		cx(1), true)
	plaque("4.6", "AI 路线（F2）",
		"按 F2：场景里出现霍铎的路线——4.1 待命、4.3 拉闸、4.4 检查那盏灯，橙色球是需要玩家喊停的失误节点。\n" +
		"路线写在关卡清单 ai_routes[]：每个路点有动作、规则标签、前摇秒数、台词。\n" +
		"审计会拒绝前摇不足 3 秒的失误节点——validate_level_pipeline 就测这一条。\n" +
		"蓝图面板里还能看到本关所有物体、交互点和台词。",
		cx(2), true)

extends SceneTree
## Builds the demo gallery scene (UE "Content Examples" style): one numbered exhibit per
## piece type along a walkable aisle, each with a plaque explaining how to edit it, sample
## variants side by side and a live GalleryDemo3D (parameter cycle, sweep or explode view).
##   Godot --headless --path . -s res://tools/building_construction/gallery/build_gallery.gd
## Output: res://tools/building_construction/gallery/StructureGallery.tscn
## The scene is an ordinary LevelStructure3D: open it in the editor and drag any handle,
## look at it in the 2D tab, or press F6 to walk it (GalleryVisitor).

const OUT := "res://tools/building_construction/gallery/StructureGallery.tscn"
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
const Demo := preload("res://tools/building_construction/gallery/GalleryDemo3D.gd")
const Visitor := preload("res://tools/building_construction/gallery/GalleryVisitor.gd")
const MoverAct := preload("res://scenes/components/structure/actions/MoverAction.gd")
const SetProp := preload("res://scenes/components/structure/actions/SetPropertyAction.gd")

const BAY := 11.0
const ROW_A_PLAQUE_Z := 8.4
const ROW_B_PLAQUE_Z := 12.6
## Where a visitor stands for row A / row B exhibits (aisle side).
const ROW_A_VIEW_Z := 12.6
const ROW_B_VIEW_Z := 8.4

var gallery: Node3D

func _initialize() -> void:
	gallery = Structure.new()
	gallery.name = "StructureGallery"
	gallery.template_id = "structure_gallery"
	gallery.room_label = "Structure Gallery"
	gallery.lot_size = 64
	gallery.editor_grid = 0.25
	root.add_child(gallery)  # inside the tree so NodePaths between pieces resolve
	_environment()
	_hall()
	_walls_exhibit(0.0)
	_floor_exhibit(BAY)
	_column_exhibit(BAY * 2.0)
	_arch_exhibit(BAY * 3.0)
	_colonnade_exhibit(BAY * 4.0)
	_stair_exhibit(0.0)
	_assembly_exhibit(BAY)
	_trigger_exhibit(BAY * 2.0)
	_station_exhibit(BAY * 3.0)
	_plan_exhibit(BAY * 4.0)
	var packed := PackedScene.new()
	var err := packed.pack(gallery)
	if err == OK:
		err = ResourceSaver.save(packed, OUT)
	print("GALLERY_SAVED %s %s nodes=%d" % [OUT, error_string(err), gallery.find_children("*", "", true, false).size()])
	gallery.queue_free()
	quit(0 if err == OK else 1)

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

func at(node: Node3D, p: Vector3, yaw := 0.0) -> Node3D:
	node.position = p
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

func plaque(number: String, title: String, body: String, x: float, row_b: bool) -> Node3D:
	var n: Node3D = Note.new()
	n.number = number
	n.title = title
	n.body = body
	n.plaque_size = Vector2(2.1, 1.25)
	n.show_in_game = true
	# Front corner of the bay (the visitor's left), turned a little towards the aisle centre.
	var bay_x := x - 5.0
	var px := bay_x + (8.9 if row_b else 1.1)
	at(n, Vector3(px, 0, ROW_B_PLAQUE_Z if row_b else ROW_A_PLAQUE_Z), (PI + 0.35) if row_b else 0.35)
	put(group("Plaques"), n, "Plaque_" + number.replace(".", "_"))
	n.add_to_group(&"gallery_plaque", true)
	# Visitor stop for this exhibit (GalleryVisitor.go_to): stand in the aisle, look at the bay.
	n.set_meta(&"view_from", Vector3(x + (0.9 if row_b else -0.9), 0, ROW_B_VIEW_Z if row_b else ROW_A_VIEW_Z))
	n.set_meta(&"view_to", Vector3(x, 1.25, 17.5 if row_b else 3.0))
	return n

func demo(title: String, target: Node, mode: int, property: String, p: Vector3, caption: String, opts := {}) -> Node3D:
	var d: Node3D = Demo.new()
	d.mode = mode
	d.property = property
	d.caption = caption
	for k in opts:
		d.set(k, opts[k])
	at(d, p)
	put(group("Demos"), d, title)
	d.target = d.get_path_to(target)
	return d

static func rect(w: float, d: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, d), Vector2(0, d)])

# ── the hall itself ───────────────────────────────────────────────────────────

func _environment() -> void:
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
	put(gallery, we, "Environment")
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-52, -35, 0)
	put(gallery, sun, "Sun")

func _hall() -> void:
	floor_zone("GalleryFloor", Vector3(-9, 0, -2.5), rect(65.0, 26.0), 11, false, Color(0.36, 0.37, 0.4))
	# Aisle runner and one pale pad per bay, like a museum floor.
	floor_zone("Aisle", Vector3(-9, 0.02, 9.0), rect(65.0, 3.0), 11, false, Color(0.5, 0.2, 0.17))
	for row in 2:
		for i in 5:
			floor_zone("Pad_%d_%d" % [row + 1, i + 1], Vector3(i * BAY + 0.2, 0.03, -0.8 if row == 0 else 13.2), rect(BAY - 1.4, 8.8), 11, false, Color(0.74, 0.72, 0.68))
	var back := mat(Color(0.3, 0.33, 0.4))
	wall("BackWallA", Vector3(-2, 0, -1.6), Vector3(54, 0, -1.6), 4.5).wall_material = back
	wall("BackWallB", Vector3(-2, 0, 22.6), Vector3(54, 0, 22.6), 4.5).wall_material = back
	plaque("0", "演示长廊：关卡结构构件",
		"每个编号展台演示一种构件：左右两排，各有样例和一个会动的演示。\n" +
		"编辑器里：直接点构件拖它的 ■ 手柄；切到 2D 标签看平面（F1 帮助卡）。\n" +
		"运行（F6）：WASD 走动，走近展台按 E 切换演示，数字键 1–9 / 0 跳到展台。\n" +
		"上排 1.x：墙、地面、柱、拱、柱廊；下排 2.x：楼梯、结构组、触发器、站位、平面。",
		10.0, false)
	var entrance: Node3D = gallery.get_node("Plaques/Plaque_0")
	at(entrance, Vector3(-4.0, 0, 9.0), -PI * 0.5 + 0.5)
	entrance.set_meta(&"view_from", Vector3(-7.0, 0, 10.5))
	entrance.set_meta(&"view_to", Vector3(10.0, 1.0, 10.5))
	var v := CharacterBody3D.new()
	v.set_script(Visitor)
	at(v, Vector3(-7.0, 0, 10.5), -PI * 0.5)
	put(gallery, v, "Visitor")
	var anchor: Node3D = Anchor.new()
	anchor.anchor_id = "spawn"
	anchor.role = "spawn"
	at(anchor, Vector3(-7.0, 0, 10.5))
	put(group("Anchors"), anchor, "Spawn")

# ── row A: exhibits 1.1 – 1.5 ─────────────────────────────────────────────────

func _walls_exhibit(x: float) -> void:
	plaque("1.1", "墙与门窗",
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

# ── row B: exhibits 2.1 – 2.5 ─────────────────────────────────────────────────

func _stair_exhibit(x: float) -> void:
	plaque("2.1", "楼梯",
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
	plaque("2.2", "结构组与暴露参数",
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
	plaque("2.3", "触发器与移动体",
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
	var m: Node3D = Mover.new()
	m.open_offset = Vector3(0, 2.5, 0)
	m.duration = 1.2
	m.plan_size = Vector2(1.6, 0.25)
	at(m, Vector3(x + 5.2, 0, 17.0))
	put(group("Movers"), m, "Gate")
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

func _station_exhibit(x: float) -> void:
	plaque("2.4", "站位与锚点",
		"站位是家具、灯、门柱占的地：被占的格子在玩法里不算空地；角点 ■ 拖动改占地。\n" +
		"锚点（黄色菱形）是出生点、讲台、出口等玩法位置，关卡代码按 anchor_id 读取。\n" +
		"两者运行时都看不见：在编辑器 3D 里是半透明盒子和标记，在 2D 平面里是橙色和黄色。\n" +
		"2D 里 B 工具拖出站位，K 工具单击放锚点。演示：轮换站位占地。",
		x + 5.0, true)
	var s: Node3D = Station.new()
	s.footprint = Vector2(1.5, 0.8)
	s.height = 0.9
	s.show_in_game = true
	at(s, Vector3(x + 2.6, 0, 15.6))
	put(group("Stations"), s, "Station_Desk")
	demo("Demo_Footprint", s, Demo.Mode.CYCLE, "footprint", Vector3(x + 2.6, 0, 15.6), "站位占地",
		{"values": [Vector2(1.5, 0.8), Vector2(2.4, 1.2), Vector2(1.0, 1.0)], "labels": PackedStringArray(["1.5 × 0.8 m", "2.4 × 1.2 m", "1.0 × 1.0 m"]), "period": 2.2, "caption_height": 2.4})
	var s2: Node3D = Station.new()
	s2.footprint = Vector2(2.0, 1.0)
	s2.height = 1.8
	s2.show_in_game = true
	at(s2, Vector3(x + 7.0, 0, 15.6))
	put(group("Stations"), s2, "Station_Shelf")
	for spec in [["lectern", 2.0], ["pendulum", 5.0], ["exit", 8.0]]:
		var an: Node3D = Anchor.new()
		an.anchor_id = spec[0]
		an.role = spec[0]
		at(an, Vector3(x + spec[1], 0, 19.5))
		put(group("Anchors"), an, "Anchor_" + spec[0])

func _plan_exhibit(x: float) -> void:
	plaque("2.5", "2D 平面与注释牌",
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

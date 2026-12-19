@tool
extends RefCounted
## One source for "how do I edit this piece": the 2D-tab help card, the dock's selection card,
## the demo gallery's plaques (world/building/) and the HTML tutorial
## (addons/archbuilder/README.md) all read these texts.
##
## Each kind: name, what (one line), handles (what each plan / 3D handle does),
## keys (plan shortcuts that act on it), params (Inspector values worth knowing).

const KINDS := {
	"env": {
		"name": "环境场源 Env*3D",
		"what": "环境场的源头（公理 I–VIII）：气囊 / 渗漏 / 地潮 / 度量区 / 边界声源 / 锚定区 / 重复走廊 / 代管者 / 气候。器物只读它们叠出来的场，自己不写怪谈开关。",
		"handles": ["■ 圆形源：半径手柄改影响范围", "■ 区域源：每个顶点；Ctrl+单击边加顶点", "■ 代管者：路线上每个点"],
		"keys": ["「环境场」面板：选通道看热图（2D 网格 / 3D 切片）、探针、时间轴、预演整点重排", "enabled 开关整个源"],
		"params": ["气囊 peak / sigma / centre_height", "地潮 start_height / rise_rate / humidity_bonus", "度量区 g_magnitude（或 hall_pendulum_period）/ curvature / time_rate / glass_lag", "锚定区 bearing_walls / shuffle_nodes / cavity_grace"],
	},
	"route": {
		"name": "角色路线 ActorRoute3D",
		"what": "一名角色的 AI 路线：按顺序经过它下面的路拍（ActorBeat3D）。关卡清单、F2 蓝图和前摇审计都从这里读。",
		"handles": ["拖路拍本身改路线"],
		"keys": ["「环境场」面板：+ 路拍 会加在选中路线的末尾"],
		"params": ["actor_id / actor_name / role"],
	},
	"beat": {
		"name": "路拍 ActorBeat3D",
		"what": "路线上的一拍：去哪、做什么；规则盲区失误按四拍演出（察觉 → 前摇自语 ≥ 3 秒 → 可干预 → 后果）。",
		"handles": ["拖动改位置（2D / 3D）"],
		"keys": [],
		"params": ["action 动作", "rule_tag 规则", "is_rule_mistake 是否盲区失误", "foreshadow_sec 前摇（失误 ≥ 3.0 s）", "line_zh / line_en 自语"],
	},
	"wall": {
		"name": "墙 SmartWall3D",
		"what": "两点之间的一段墙，自带碰撞；门窗是墙上的洞口。",
		"handles": ["■ 两端：拖动改长度和方向，靠近其他墙端、柱心会吸上", "■ 墙中的洞口手柄：沿墙滑动门窗"],
		"keys": ["D / N 工具：单击墙放门 / 窗", "Ctrl+单击洞口手柄：删除门窗", "W 工具：连续单击画墙，Esc 或右键结束"],
		"params": ["wall_height 墙高", "wall_thickness 墙厚", "openings 门窗列表（from / to / bottom / top）", "draw_mesh 关掉只留碰撞"],
	},
	"floor": {
		"name": "地面 SmartFloorZone3D",
		"what": "任意多边形地面，自带碰撞与运行时自动天花板（编辑器内默认隐藏），决定关卡可走的格子。",
		"handles": ["■ 每个顶点：拖动改形状"],
		"keys": ["F 工具：拖出矩形地面", "Ctrl+单击边：在最近的边上加顶点", "Ctrl+单击顶点：删除顶点"],
		"params": ["polygon 顶点", "floor_thickness 厚度", "ceiling_enabled / ceiling_height 天花板", "材质"],
	},
	"column": {
		"name": "柱 StructureColumn3D",
		"what": "柱础 + 柱身 + 柱头，带碰撞；圆心是墙、拱、柱廊的吸附点。",
		"handles": ["■ 半径手柄：拖动改柱半径"],
		"keys": ["C 工具：单击放柱", "R / Shift+R：绕中心旋转 90°"],
		"params": ["style 圆 / 方 / 八角 / 束柱", "radius 半径", "height 高", "base_height / capital_height 柱础、柱头高", "material_key 材质键"],
	},
	"arch": {
		"name": "拱 StructureArch3D",
		"what": "两点之间的拱，可带门柱和拱肩填充。",
		"handles": ["■ 两端：拖动改跨度，常吸到柱心"],
		"keys": ["A 工具：单击两点放拱"],
		"params": ["profile 圆 / 尖 / 弧 / 平", "spring_height 起拱高", "rise 矢高", "band 拱圈厚", "depth 墙厚", "jambs 门柱", "fill_to 拱肩填充到"],
	},
	"colonnade": {
		"name": "柱廊 Colonnade3D",
		"what": "一个节点生成一排柱和拱；每根柱心都是吸附点。",
		"handles": ["■ 两端：拖动改总长，开间自动均分"],
		"keys": ["L 工具：单击两点放柱廊（约 2.5 m 一跨）"],
		"params": ["bays 开间数", "column_style / column_radius / column_height", "arch_profile / rise_ratio 矢高比", "fill_to 拱肩填充"],
	},
	"stair": {
		"name": "楼梯 SmartStair3D",
		"what": "从起点到终点的直跑楼梯，踏步按标准步高自动分。",
		"handles": ["■ 两端：在平面上拖动，保持各自高度"],
		"keys": ["S 工具：单击两点放楼梯（升高 3 m）"],
		"params": ["start_point / end_point（y 就是高度）", "stair_width 宽", "standard_step_height 步高"],
	},
	"trigger": {
		"name": "触发器 LevelTrigger3D",
		"what": "进入 / 离开区域、按 E 交互、开局或由脚本触发，按顺序执行动作列表。",
		"handles": ["■ 角点：拖动改区域大小（对角固定）"],
		"keys": ["T 工具：拖出触发区域"],
		"params": ["how 触发方式", "size 区域", "body_group 触发对象组（默认 player）", "once 只触发一次", "actions 动作列表", "清单：condition / effect / action_id / dialogue_id"],
	},
	"mover": {
		"name": "移动体 LevelMover3D",
		"what": "把它下面的子节点在静止与打开姿态之间移动：闸门、升降台、旋转门。",
		"handles": ["平面上虚线 = 打开后的位置"],
		"keys": ["M 工具：拖出移动体，再把门板等节点拖到它下面"],
		"params": ["open_offset / open_rotation_degrees 打开姿态", "duration / transition / easing", "mode 单次或往返", "preview 滑条：编辑器里预览（保存时复位）"],
	},
	"station": {
		"name": "站位 LevelStation3D",
		"what": "家具、灯、门柱占的地；被占的格子在玩法里不算空地。",
		"handles": ["■ 角点：拖动改占地（对角固定）"],
		"keys": ["B 工具：拖出占位脚印"],
		"params": ["footprint 占地", "height 高", "collision 碰撞"],
	},
	"anchor": {
		"name": "锚点 LevelAnchor3D",
		"what": "出生点、摆锤、门、讲台等玩法位置；关卡代码按 anchor_id 读取。",
		"handles": ["◆ 拖动锚点本身"],
		"keys": ["K 工具：单击放锚点"],
		"params": ["anchor_id 关卡代码用的名字", "role 角色", "label 显示名"],
	},
	"assembly": {
		"name": "结构组 StructureAssembly3D",
		"what": "把几件构件合成一件，挑选成员属性暴露成自己的「参数/名字」。",
		"handles": ["拖动整组；成员各自的手柄在选中成员时出现"],
		"keys": ["面板「组合选中」把多选构件放进新结构组", "面板「存为组件场景」保存成可复用的 .tscn"],
		"params": ["参数/<名字>：一个值驱动所有绑定的成员属性", "bindings 绑定表", "values 当前值"],
	},
	"note": {
		"name": "注释牌 LevelNote3D",
		"what": "写在关卡里的说明牌：平面图上显示标题，3D 里是立牌；默认只在编辑器里出现。",
		"handles": ["拖动整块移动"],
		"keys": ["O 工具：单击放注释"],
		"params": ["number 编号", "title 标题", "body 正文", "show_in_game 运行时也显示"],
	},
	"demo": {
		"name": "展台演示器 GalleryDemo3D",
		"what": "演示长廊用：运行时自动轮换目标构件的某个参数、来回扫动数值，或把构件拆开再合上。",
		"handles": ["拖动整块移动"],
		"keys": ["运行时走近按 E（统一交互界面）：下一个值 / 暂停 / 拆开或合上", "active_area：只在参观者站在区域里并面向它时运行（全屏效果用）"],
		"params": ["target 目标构件", "mode 轮换 / 扫动 / 拆解", "property 属性名（可写 a:b 索引路径）", "call_method / broadcast 调方法", "values / labels 轮换值与名字", "sweep_from / sweep_to 扫动范围", "period 周期"],
	},
	"sample": {
		"name": "演示样品 GallerySample3D",
		"what": "演示长廊的样品：一组形状（或一个角色、地面圈、闸杆）套上项目的某种渲染器；variant 选预设。",
		"handles": ["拖动整块移动"],
		"keys": ["R / Shift+R 旋转 90°"],
		"params": ["kind 渲染器 / 样品种类", "variant 预设序号", "show_label 显示名字"],
	},
	"tea_piece": {
		"name": "茶摊器物 TeaPiece",
		"what": "程序化茶桌器物原型（灯笼、花枝、果盘），局部原点为落座接触点，挂载于 Counter 下时自动抬升到桌面高度。",
		"handles": ["拖动中心手柄移动"],
		"keys": ["R / Shift+R 旋转 90°", "Ctrl+D 复制"],
		"params": ["design 样式（Lantern / Sprig / FruitDish）"],
	},
	"hillside_piece": {
		"name": "山城烘焙件 HillsidePiece",
		"what": "烘焙山城网格构件（长椅、花坛、苗木、货箱等），自动生成运行期碰撞盒并在合批阶段并入 StreetAlloys。",
		"handles": ["拖动中心手柄移动"],
		"keys": ["R / Shift+R 旋转 90°", "Ctrl+D 复制"],
		"params": ["model 烘焙 ArrayMesh 资源"],
	},
	"period_piece": {
		"name": "时代细木构 PeriodPiece",
		"what": "1900 年代参数化细木构件（花格窗、推拉门、柱廊、坡顶、雨棚、栏杆、货架、柜台、招牌等）。",
		"handles": ["拖动角点手柄改宽深（size）", "拖动中心手柄移动（move）"],
		"keys": ["R / Shift+R 旋转 90°", "Ctrl+D 复制"],
		"params": ["recipe 配方", "width / height / depth / section 尺寸与截面", "bays / rows 开间与层数", "opening 开合度", "timber / infill 配色", "solid 碰撞开关"],
	},
	"envelope_piece": {
		"name": "体量研究块 EnvelopePiece",
		"what": "非实体尺寸研究体量（Block / Plant / Glow），用于街道尺度推演与光晕占位。",
		"handles": ["拖动角点手柄改宽深（size）", "拖动中心手柄移动（move）"],
		"keys": ["R / Shift+R 旋转 90°", "Ctrl+D 复制"],
		"params": ["form 形态", "width / height / depth 尺寸", "variant 植栽变体", "tint 色彩"],
	},
	"workshop_piece": {
		"name": "工坊构件 WorkshopPiece",
		"what": "72 种原创街道与建筑细分构件（含柱础、梁架、屋面、墙体与市井器具），支持多级 LOD 与可选网格碰撞。",
		"handles": ["拖动角点手柄改宽深（size）", "拖动中心手柄移动（move）"],
		"keys": ["R / Shift+R 旋转 90°", "Ctrl+D 复制"],
		"params": ["pattern 构件样式", "width / height / depth 尺寸", "bays / rows / curve / profile 细分形态", "tint / luminous 色彩与发光", "solid 碰撞开关"],
	},
	"generic": {
		"name": "普通节点",
		"what": "不是结构构件的 3D 节点（家具、灯、目录构件）；平面上按它的包围盒画。",
		"handles": ["拖动整件移动"],
		"keys": ["R / Shift+R 旋转 90°", "Ctrl+D 复制", "Del 删除"],
		"params": ["在检视器里改"],
	},
}

## Plan tools: [id, label, key, one-line hint, group]
const TOOL_STEPS := {
	"select": ["单击选中；Shift+单击加选；空白处按住拖动框选（左→右只选完全框住的，右→左选碰到框的）；单击空白清空","拖动构件移动，拖动 ■ 手柄改形状", "方向键按网格微移（Shift ×4）"],
	"wall": ["单击起点", "继续单击下一点：每段一面墙，自动首尾相接", "Esc 或右键结束"],
	"floor": ["按住左键拖出矩形", "之后用 Ctrl+单击边加顶点，做出 L 形等"],
	"door": ["单击一面墙：在单击处开 0.9 × 2.1 m 门洞", "再用选择工具拖洞口手柄沿墙滑动"],
	"window": ["单击一面墙：开 1.2 m 宽、离地 0.9 m 的窗洞"],
	"column": ["单击放柱（吸附网格和其他构件的吸附点）"],
	"arch": ["单击第一个支点（常是柱心）", "单击第二个支点"],
	"colonnade": ["单击起点", "单击终点：按 2.5 m 一跨自动分开间"],
	"stair": ["单击楼梯底", "单击楼梯顶：默认升高 3 m，在检视器改"],
	"trigger": ["拖出触发区域", "在检视器 actions 里加动作"],
	"station": ["拖出占位脚印"],
	"mover": ["拖出移动体", "把门板等节点拖到它下面，检视器设打开姿态"],
	"anchor": ["单击放锚点，检视器填 anchor_id"],
	"note": ["单击放一块注释牌，检视器填标题和正文"],
}

## One line per "环境场" dock add button, keyed by its default node name: what it is, when to use it.
const ADD_TIPS := {
	"GaussPocket": "气囊：悬在干燥房间里的一团看不见的重场（公理 III，规则 04）。只有提灯焰会变白、偏向它。要做「灯焰发白/偏斜」的谜题时放。",
	"Leak": "渗漏：门缝或漂流物的点源（公理 II），沿房间图经敞开的门洞扩散；关门或落闸（导通为 0）可隔断。要做咸味渗入、漂流物（H5）时放。",
	"FloorTide": "地潮：地面一层随时间升高的重场（公理 III，规则 01）；够潮湿时凝成白雾，干燥时只有提灯能找到。要做「蹲下会窒息」的雾层时放。",
	"MetricZone": "度量区：一块区域内的有效重力、时间流速和玻璃迟滞（公理 IV，规则 08）。要做摆钟变慢、挂钟走偏的走廊时放。",
	"Boundary": "边界声源：外部边界透进来的汽笛/海浪（公理 V）；脉冲有 1.5–2.0 s 前摇。要做窗外压力（H2）和关百叶窗的玩法时放。",
	"AnchorZone": "锚定区：没挂在四个锚点上的建筑部分（公理 VII），每次整点按种子换位，承重墙不动（H6）。要做整点重排的房间时放。",
	"LoopCorridor": "重复走廊：首尾无缝循环的一段走廊（公理 VII，规则 03），由异象导演开关；全关唯一允许连续两段相同的地方。",
	"Custodian": "代管者：看不见的巡游者（公理 VI），留下无主影子、玻璃里的人影，经过的门闩会被弹开。要做「房间里还有别人」时放，路线点用手柄拖。",
	"Climate": "气候：每关一个，管时钟、昼夜和危险阶段（公理 VIII/IX）。关卡没有它时场用默认时钟；要改开局时间或每分钟秒数时放。",
	"Volume": "体积标签：给可拿起的物品标小/中/大体积（H4）。放在家具或道具下面，锚定区靠它判断「拿走的位置补回同体积的东西」。",
	"Lantern": "提灯焰：把煤油灯的火焰接成场的读数表（规则 04）。选中一盏灯再点它，会挂在那盏灯下面；没选则放到结构里。",
	"Clock": "挂钟：走廊墙钟，跟随局部时间流速（规则 08），在度量区里会和远处钟楼对不上。贴墙放，朝 +Z。",
	"Glass": "玻璃：带反射相机的玻璃/窗（公理 IV/VI，规则 06），能显示代管者的影子和延迟的主角倒影。朝 +Z，size 是宽 × 高。",
	"Latch": "门闩：门上的黄铜闩（规则 07），只被代管者的尾迹弹开。选中一扇 LevelMover3D 门再点它，会挂在门下面。",
	"Route": "角色路线：一名角色的 AI 路线，自带 2 个路拍（拖路拍改路线）。关卡清单、F2 蓝图和前摇审计都读它；下方「角色路线」区可调顺序。",
	"Beat": "路拍：路线上的一拍（去哪、做什么，规则失误要 ≥ 3.0 s 前摇）。先选中一条路线再点它，会加到该路线末尾；要插在中间用「角色路线」区的「在此后插入」。",
}

static func of(kind: String) -> Dictionary:
	return KINDS.get(kind, KINDS.generic)

## Plan kind of a node as the 2D tab classifies it.
static func kind_of(node: Object) -> String:
	if node is LevelAnchor3D:
		return "anchor"
	if is_instance_valid(node) and node.has_method("plan_kind"):
		var k: String = str(node.plan_kind())
		if KINDS.has(k):
			return k
	return "generic"

static func add_tip(node_name: String) -> String:
	return ADD_TIPS.get(node_name, "")

## Plain text for a tooltip or a dock label.
static func text(kind: String) -> String:
	var h := of(kind)
	var lines := PackedStringArray([h.name, h.what, "", "手柄："])
	for s in h.handles:
		lines.append("  " + s)
	lines.append("操作：")
	for s in h.keys:
		lines.append("  " + s)
	lines.append("常用参数：")
	for s in h.params:
		lines.append("  " + s)
	return "\n".join(lines)

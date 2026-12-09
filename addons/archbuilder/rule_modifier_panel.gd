@tool
extends Node
## Data-driven "规则" dock inside ArchBuilder for World-OS rules.
## Adding a new rule (e.g. C-01, U-02, T-01…) only requires registering a group entry in
## `RULE_GROUPS` and its node metadata entries in `NODE_REGISTRY` (or via `register_rule_group` /
## `register_node_spec` at runtime). No hardcoded script-name branching needed.

const ToolTheme := preload("res://world/building/ToolTheme.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")

const COLOR_QUANTUM := Color("5ec8e5")
const COLOR_SPIN := Color("c48df2")
const COLOR_CHECKOUT := Color("e8a849")
const COLOR_CONTAM := Color("6ec47e")
const COLOR_TEMPORAL := Color("f0b44c")
const COLOR_MEDIA := Color("d96b52")
const COLOR_BALANCE := Color("d4a24c")
const COLOR_VOLUME := Color("d95b43")
const COLOR_TRANSIT := Color("cc8844")
const COLOR_BOUNDARY := Color("5fa89a")
const COLOR_WAINSCOT := Color("a875d1")
const COLOR_REGISTRY := Color("5c7ec4")
const COLOR_LITERAL := Color("b89b5e")
const COLOR_TELEGRAPH := Color("d19a47")
const COLOR_HILBERT := Color("c4785a")
const COLOR_SUPERCOOLED := Color("66b8d9")
const COLOR_CELESTIAL := Color("7d8ce0")
const COLOR_DRYPLATE := Color("c9b896")
const COLOR_COUNTING := Color("d9534f")
const COLOR_LINEAR := Color("b8653e")
const COLOR_ESSENCE := Color("9b82c9")
const COLOR_OK := Color("7fd18b")
const COLOR_WARN := Color("f0c665")

## Registered rule groups displayed as badges, tree sections, and quick-add rows.
const DEFAULT_RULE_GROUPS := [
	{
		"id": "S-02",
		"short": "量子",
		"title": "S-02 量子变化",
		"color": COLOR_QUANTUM,
	},
	{
		"id": "S-06",
		"short": "非欧",
		"title": "S-06 非常规空间",
		"color": COLOR_SPIN,
	},
	{
		"id": "C-01",
		"short": "退房",
		"title": "C-01 退房事务",
		"color": COLOR_CHECKOUT,
	},
	{
		"id": "U-02",
		"short": "排异",
		"title": "U-02 错位排异",
		"color": COLOR_CONTAM,
	},
	{
		"id": "T-01",
		"short": "傅科摆",
		"title": "T-01 傅科摆共振",
		"color": COLOR_TEMPORAL,
	},
	{
		"id": "I-03",
		"short": "旧图蜡筒",
		"title": "I-03 不可靠媒介",
		"color": COLOR_MEDIA,
	},
	{
		"id": "B-01",
		"short": "因果天平",
		"title": "B-01 因果平衡天平",
		"color": COLOR_BALANCE,
	},
	{
		"id": "P-03",
		"short": "等体积",
		"title": "P-03 等体积补位",
		"color": COLOR_VOLUME,
	},
	{
		"id": "S-05",
		"short": "过渡换界",
		"title": "S-05 过渡之地换界",
		"color": COLOR_TRANSIT,
	},
	{
		"id": "S-07",
		"short": "体边对应",
		"title": "S-07 边界改写内局",
		"color": COLOR_BOUNDARY,
	},
	{
		"id": "C-02",
		"short": "扶墙连步",
		"title": "C-02 吉位扶墙连步",
		"color": COLOR_WAINSCOT,
	},
	{
		"id": "I-01",
		"short": "签簿避讳",
		"title": "I-01 签客簿避讳防撞名",
		"color": COLOR_REGISTRY,
	},
	{
		"id": "C-03",
		"short": "字面铁牌",
		"title": "C-03 公证铁牌与推车",
		"color": COLOR_LITERAL,
	},
	{
		"id": "I-02",
		"short": "原始电码",
		"title": "I-02 不可译原始电码",
		"color": COLOR_TELEGRAPH,
	},
	{
		"id": "M-01",
		"short": "希尔伯特",
		"title": "M-01 希尔伯特门牌挤房",
		"color": COLOR_HILBERT,
	},
	{
		"id": "P-07",
		"short": "过冷瞬冻",
		"title": "P-07 过冷亚稳态瞬冻",
		"color": COLOR_SUPERCOOLED,
	},
	{
		"id": "T-03",
		"short": "天象潮汐",
		"title": "T-03 天象潮汐石阶与铁匣",
		"color": COLOR_CELESTIAL,
	},
	{
		"id": "M-02",
		"short": "银盐干版",
		"title": "M-02 银盐干版叠拍造门",
		"color": COLOR_DRYPLATE,
	},
	{
		"id": "D-04",
		"short": "计数进程",
		"title": "D-04 计数死循环守护进程",
		"color": COLOR_COUNTING,
	},
	{
		"id": "D-02",
		"short": "直线巡检",
		"title": "D-02 直线寻路与折叠屏风",
		"color": COLOR_LINEAR,
	},
	{
		"id": "E-02",
		"short": "异化阶梯",
		"title": "E-02 不可逆异化阶梯",
		"color": COLOR_ESSENCE,
	},
]

## Data-driven node registry: each entry defines classification, quick-add creation,
## inline editable fields, and fact/wiring hints.
const DEFAULT_NODE_REGISTRY := [
	# ── S-02 量子变化 ──
	{
		"key": "sector",
		"rule_id": "S-02",
		"label": "量子变体",
		"script_path": "res://world/observation/ObservedSector3D.gd",
		"default_name": "ObservedSector",
		"fields": [
			{"type": "str", "label": "sector_id", "prop": "sector_id"},
			{"type": "str_list", "label": "变体名列表", "prop": "variant_names"},
			{"type": "float", "label": "背对漂移 (s)", "prop": "drift_seconds", "min": 0.5, "max": 60.0, "step": 0.5},
			{"type": "float", "label": "闭眼切换 (s)", "prop": "closed_eyes_seconds", "min": 0.5, "max": 15.0, "step": 0.5},
		],
		"hint_kind": "sector",
	},
	{
		"key": "subject",
		"rule_id": "S-02",
		"label": "量子生命周期",
		"script_path": "res://world/observation/QuantumSubject.gd",
		"default_name": "QuantumSubject",
		"is_spatial": false,
		"fields": [
			{"type": "enum", "label": "生命周期", "prop": "lifecycle", "items": ["一次锁死 (ONE_SHOT)", "循环顺序 (CYCLIC)"]},
			{"type": "str", "label": "坍缩形态", "prop": "collapse_variant"},
			{"type": "enum", "label": "确认方式", "prop": "confirm", "items": ["穿过确认 (PASS_THROUGH)", "仪式确认 (RITUAL)"]},
			{"type": "float", "label": "循环间隔 (s)", "prop": "cycle_seconds", "min": 0.0, "max": 60.0, "step": 0.1},
			{"type": "str", "label": "所属区 (zone)", "prop": "zone"},
			{"type": "bool", "label": "持久化存档 (persist)", "prop": "persist"},
		],
		"hint_kind": "subject",
	},
	{
		"key": "anchor",
		"rule_id": "S-02",
		"label": "观测锚点",
		"script_path": "res://world/observation/QuantumAnchor3D.gd",
		"default_name": "QuantumAnchor",
		"fields": [
			{"type": "str", "label": "anchor_id", "prop": "anchor_id"},
			{"type": "enum", "label": "锚定模式", "prop": "mode", "items": ["灯光电路", "镜面视锥", "静态照片"]},
			{"type": "bool", "label": "启用锚定 (engaged)", "prop": "engaged"},
			{"type": "nodepath", "label": "电路灯 (lamp)", "prop": "lamp"},
			{"type": "nodepath", "label": "中继镜 (mirror)", "prop": "mirror"},
		],
		"hint_kind": "anchor",
	},
	{
		"key": "lamp",
		"rule_id": "S-02",
		"label": "开关灯",
		"script_path": "res://world/observation/SwitchLamp3D.gd",
		"default_name": "SwitchLamp",
		"fields": [
			{"type": "str", "label": "lamp_id", "prop": "lamp_id"},
			{"type": "bool", "label": "初始点亮 (lit)", "prop": "lit"},
			{"type": "bool", "label": "可开关 (switchable)", "prop": "switchable"},
			{"type": "float", "label": "强光锚定半径", "prop": "hold_range", "min": 0.0, "max": 30.0, "step": 0.5},
			{"type": "float", "label": "微光可见半径", "prop": "glow_range", "min": 0.0, "max": 40.0, "step": 0.5},
		],
		"hint_text": "作为 S-02 光源或灯光电路锚点驱动（hold_range 强光锚定，glow_range 允许注视）",
	},
	{
		"key": "mirror",
		"rule_id": "S-02",
		"label": "中继镜",
		"script_path": "res://world/observation/RelayMirror3D.gd",
		"default_name": "RelayMirror",
		"fields": [
			{"type": "str", "label": "mirror_id", "prop": "mirror_id"},
			{"type": "bool", "label": "起雾失效 (fogged)", "prop": "fogged"},
			{"type": "float", "label": "转角 (turn_deg)", "prop": "turn_deg", "min": -60.0, "max": 60.0, "step": 5.0},
			{"type": "bool", "label": "实时反射 (reflect)", "prop": "reflect"},
		],
		"hint_text": "折返视线或灯光一次；可在 Inspector 配置 behind_paths 剔除镜后墙体",
	},
	{
		"key": "socket",
		"rule_id": "S-02",
		"label": "铜元/木楔槽",
		"script_path": "res://world/observation/PinSocket3D.gd",
		"default_name": "PinSocket",
		"fields": [
			{"type": "str", "label": "socket_id", "prop": "socket_id"},
			{"type": "str", "label": "槽内钉物 (coin/wedge)", "prop": "pin_kind"},
			{"type": "bool", "label": "仅收纳 (storage_only)", "prop": "storage_only"},
			{"type": "nodepath", "label": "锚定扇区 (sector_path)", "prop": "sector_path"},
		],
		"hint_kind": "socket",
	},
	# ── S-06 非常规空间 ──
	{
		"key": "cut",
		"rule_id": "S-06",
		"label": "绕柱割线",
		"script_path": "res://world/topology/BranchCutPlane3D.gd",
		"default_name": "BranchCut",
		"fields": [
			{"type": "str", "label": "axis_id", "prop": "axis_id"},
			{"type": "int", "label": "模数 (modulus)", "prop": "modulus", "min": 1, "max": 12},
			{"type": "int", "label": "初始相位 (start_phase)", "prop": "start_phase", "min": 0, "max": 11},
			{"type": "float", "label": "滞回防蹭线 (m)", "prop": "hysteresis", "min": 0.0, "max": 1.0, "step": 0.05},
		],
		"hint_kind": "cut",
	},
	{
		"key": "port",
		"rule_id": "S-06",
		"label": "传送缝",
		"script_path": "res://world/topology/PortalPort3D.gd",
		"default_name": "PortalPort",
		"fields": [
			{"type": "str", "label": "port_id", "prop": "port_id"},
			{"type": "str", "label": "所在区 (zone)", "prop": "zone"},
			{"type": "str", "label": "通往区 (leads_to)", "prop": "leads_to"},
			{"type": "nodepath", "label": "对端缝 (link)", "prop": "link"},
			{"type": "bool", "label": "单向传送 (one_way)", "prop": "one_way"},
			{"type": "bool", "label": "安全出口 (safe_exit)", "prop": "safe_exit"},
			{"type": "str", "label": "门禁表达式", "prop": "expression"},
		],
		"hint_kind": "port",
	},
	{
		"key": "switch",
		"rule_id": "S-06",
		"label": "状态切换",
		"script_path": "res://world/topology/FactSwitch3D.gd",
		"default_name": "FactSwitch",
		"fields": [
			{"type": "str", "label": "条件表达式", "prop": "expression"},
			{"type": "str_list", "label": "变体名列表", "prop": "variant_names"},
			{"type": "bool", "label": "防穿帮 (swap_unseen)", "prop": "swap_unseen"},
			{"type": "bool", "label": "触发后锁存 (latch)", "prop": "latch"},
		],
		"hint_text": "支持 phase_* / winding_* / tail_* / variant_* / anchored_* / eyes_closed",
	},
	{
		"key": "indicator",
		"rule_id": "S-06",
		"label": "相位指示",
		"script_path": "res://world/topology/PhaseIndicator3D.gd",
		"default_name": "PhaseIndicator",
		"fields": [
			{"type": "str", "label": "读取表达式", "prop": "expression"},
			{"type": "enum", "label": "显示样式", "prop": "style", "items": ["旋转指针 (ROTATE)", "指示灯 (LAMPS)", "单灯选择 (SELECT)", "灯光染色 (TINT)"]},
			{"type": "nodepath", "label": "指针 (needle)", "prop": "needle"},
			{"type": "nodepath", "label": "灯组 (lamps)", "prop": "lamps"},
			{"type": "nodepath", "label": "染色灯 (tint_light)", "prop": "tint_light"},
		],
		"hint_text": "为绕柱割线提供玩家可见的换叶反馈（每条割线需至少绑定一个指示器）",
	},
	# ── C-01 退房事务 ──
	{
		"key": "checkout_zone",
		"rule_id": "C-01",
		"label": "事务边界",
		"script_path": "res://world/transaction/CheckoutZone3D.gd",
		"default_name": "CheckoutZone",
		"fields": [
			{"type": "str", "label": "hotel_id", "prop": "hotel_id"},
			{"type": "bool", "label": "开局即在住", "prop": "start_checked_in"},
			{"type": "bool", "label": "允许 VIP 暗门", "prop": "allow_vip_exploit"},
			{"type": "float", "label": "越界宽限 (s)", "prop": "breach_grace_sec", "min": 0.0, "max": 3.0, "step": 0.05},
		],
		"hint_kind": "checkout_zone",
	},
	{
		"key": "checkout_desk",
		"rule_id": "C-01",
		"label": "前台铜盘",
		"script_path": "res://world/transaction/CheckoutDesk3D.gd",
		"default_name": "CheckoutDesk",
		"fields": [
			{"type": "str", "label": "hotel_id", "prop": "hotel_id"},
			{"type": "str_list", "label": "必需钥匙列表", "prop": "required_keys"},
			{"type": "str", "label": "交互动作", "prop": "interact_action"},
		],
		"hint_text": "按 E 一键将所持该旅馆房钥投入铜盘（默认 chk_tray:<hotel_id>）",
	},
	{
		"key": "checkout_bell",
		"rule_id": "C-01",
		"label": "退房铜铃",
		"script_path": "res://world/transaction/CheckoutBell3D.gd",
		"default_name": "CheckoutBell",
		"fields": [
			{"type": "str", "label": "hotel_id", "prop": "hotel_id"},
			{"type": "bool", "label": "需钥匙全入盘", "prop": "require_all_keys_in_tray"},
			{"type": "float", "label": "摇铃冷却 (s)", "prop": "ring_cooldown", "min": 0.0, "max": 5.0, "step": 0.1},
		],
		"hint_text": "钥匙入盘后摇铃闭环退房 (-> CLOSED)，立刻解除联营门反锁",
	},
	{
		"key": "room_key",
		"rule_id": "C-01",
		"label": "房钥",
		"script_path": "res://world/transaction/RoomKey3D.gd",
		"default_name": "RoomKey",
		"fields": [
			{"type": "str", "label": "hotel_id", "prop": "hotel_id"},
			{"type": "str", "label": "key_id", "prop": "key_id"},
			{"type": "bool", "label": "开局已持有", "prop": "starts_held"},
			{"type": "bool", "label": "违约发烫发光", "prop": "glow_when_breached"},
		],
		"hint_text": "拾取后进入 CHECKED_IN 在住态；投入前台铜盘并摇铃完成闭环",
	},
	{
		"key": "affiliated_door",
		"rule_id": "C-01",
		"label": "联营门禁",
		"script_path": "res://world/transaction/AffiliatedDoor3D.gd",
		"default_name": "AffiliatedDoor",
		"fields": [
			{"type": "str", "label": "hotel_id", "prop": "hotel_id"},
			{"type": "enum", "label": "门扉角色", "prop": "door_role", "items": ["普通联营门 (AFFILIATED)", "VIP 在住暗门 (VIP_ONLY)", "翻窗逃生口 (EMERGENCY_WINDOW)"]},
			{"type": "bool", "label": "自动生成表达式", "prop": "auto_expression"},
			{"type": "str", "label": "所在区 (zone)", "prop": "zone"},
			{"type": "str", "label": "通往区 (leads_to)", "prop": "leads_to"},
		],
		"hint_kind": "affiliated_door",
	},
	{
		"key": "telegraph_reset",
		"rule_id": "C-01",
		"label": "销号电报亭",
		"script_path": "res://world/transaction/TelegraphReset3D.gd",
		"default_name": "TelegraphReset",
		"fields": [
			{"type": "str", "label": "hotel_id (空=全部)", "prop": "hotel_id"},
			{"type": "int", "label": "因果赤字代价", "prop": "debt_cost", "min": 0, "max": 10},
			{"type": "float", "label": "发报耗时 (s)", "prop": "reset_delay_sec", "min": 0.0, "max": 10.0, "step": 0.25},
		],
		"hint_text": "防死档兜底：翻窗反锁后可在此发送破产急电强制销号解封 (+debt_c01)",
	},
	# ── U-02 错位排异 ──
	{
		"key": "functional_zone",
		"rule_id": "U-02",
		"label": "功能区体积",
		"script_path": "res://world/subconscious/FunctionalZone3D.gd",
		"default_name": "FunctionalZone",
		"fields": [
			{"type": "str", "label": "zone_id", "prop": "zone_id"},
			{"type": "enum", "label": "功能区标签", "prop": "zone_tag", "items": ["玄关 (ENTRY)", "餐厅 (DINING)", "厨房 (KITCHEN)", "书房 (STUDY)", "卧房 (BEDROOM)", "礼拜堂 (SANCTUARY)"]},
			{"type": "str_list", "label": "禁忌标签覆写", "prop": "forbidden_tags"},
			{"type": "float", "label": "宽限时长 (s)", "prop": "grace_duration", "min": 1.0, "max": 60.0, "step": 0.5},
			{"type": "bool", "label": "开局即排异", "prop": "start_tainted"},
		],
		"hint_kind": "functional_zone",
	},
	{
		"key": "tagged_prop",
		"rule_id": "U-02",
		"label": "语义旧物",
		"script_path": "res://world/subconscious/TaggedProp3D.gd",
		"default_name": "TaggedProp",
		"fields": [
			{"type": "str", "label": "prop_id", "prop": "prop_id"},
			{"type": "str", "label": "归属区标签", "prop": "home_zone_tag"},
			{"type": "str", "label": "工具能力", "prop": "tool_capability"},
			{"type": "bool", "label": "可油布包裹", "prop": "wrappable"},
			{"type": "bool", "label": "开局已包裹", "prop": "starts_wrapped"},
		],
		"hint_text": "裸露于禁忌功能区将触发 15s 排异倒计时；包裹油布后可安全跨区偷渡",
	},
	{
		"key": "containment_wrap",
		"rule_id": "U-02",
		"label": "油布皮包",
		"script_path": "res://world/subconscious/ContainmentWrap3D.gd",
		"default_name": "ContainmentWrap",
		"fields": [
			{"type": "str", "label": "wrap_id", "prop": "wrap_id"},
			{"type": "enum", "label": "包裹形态", "prop": "wrap_mode", "items": ["随身油布 (PORTABLE)", "封包工作台 (STATION)"]},
			{"type": "int", "label": "容量", "prop": "capacity", "min": 1, "max": 4},
		],
		"hint_text": "拾取后支持一键包裹/拆开手持跨界旧物（cont_wrap），隔绝 U-02 排异",
	},
	{
		"key": "rejection_indicator",
		"rule_id": "U-02",
		"label": "排异指示器",
		"script_path": "res://world/subconscious/RejectionIndicator3D.gd",
		"default_name": "RejectionIndicator",
		"fields": [
			{"type": "str", "label": "绑定 zone_id", "prop": "zone_id"},
			{"type": "enum", "label": "反馈样式", "prop": "style", "items": ["灯光泛绿 (TINT)", "警报进度灯 (ALARM)", "综合反馈 (COMBINED)"]},
		],
		"hint_text": "读取 zone_grace_<zone> 与 zone_tainted_<zone>，每个功能区须至少绑定一个",
	},
	# ── T-01 傅科摆共振 ──
	{
		"key": "temporal_pendulum",
		"rule_id": "T-01",
		"label": "傅科摆",
		"script_path": "res://world/temporal/TemporalPendulum3D.gd",
		"default_name": "TemporalPendulum",
		"fields": [
			{"type": "str", "label": "pendulum_id", "prop": "pendulum_id"},
			{"type": "bool", "label": "8.1s 畸变共振", "prop": "drifting"},
			{"type": "int", "label": "每 N 次过线双跳", "prop": "double_tick_every_n_half_cycles", "min": 1, "max": 6},
			{"type": "float", "label": "双跳窗时长 (s)", "prop": "double_tick_duration_s", "min": 0.5, "max": 5.0, "step": 0.1},
			{"type": "nodepath", "label": "绑定大厅摆", "prop": "source_pendulum"},
		],
		"hint_kind": "temporal_pendulum",
	},
	{
		"key": "temporal_sync_point",
		"rule_id": "T-01",
		"label": "校表台",
		"script_path": "res://world/temporal/PocketWatchSyncPoint3D.gd",
		"default_name": "PocketWatchSyncPoint",
		"fields": [
			{"type": "str", "label": "pendulum_id", "prop": "pendulum_id"},
			{"type": "bool", "label": "允许手动拨偏", "prop": "allow_manual_offset"},
		],
		"hint_text": "提供对摆校表 (sync_watch) 与主动拨偏 1 格卡双跳 (offset_watch)",
	},
	{
		"key": "temporal_gate",
		"rule_id": "T-01",
		"label": "共振铁门",
		"script_path": "res://world/temporal/TemporalGate3D.gd",
		"default_name": "TemporalGate",
		"fields": [
			{"type": "str", "label": "gate_id", "prop": "gate_id"},
			{"type": "str", "label": "pendulum_id", "prop": "pendulum_id"},
			{"type": "nodepath", "label": "正常落点", "prop": "normal_target"},
			{"type": "nodepath", "label": "错位废翼落点", "prop": "wrong_warp_target"},
			{"type": "str", "label": "锚定防错位表达式", "prop": "anchor_lock_expression"},
		],
		"hint_kind": "temporal_gate",
	},
	# ── I-03 不可靠媒介 ──
	{
		"key": "annotated_map",
		"rule_id": "I-03",
		"label": "透光旧图",
		"script_path": "res://world/cognition/AnnotatedMapBoard3D.gd",
		"default_name": "AnnotatedMapBoard",
		"fields": [
			{"type": "str", "label": "map_id", "prop": "map_id"},
			{"type": "str", "label": "印刷误导文案", "prop": "printed_label"},
			{"type": "str", "label": "铅笔真批注", "prop": "pencil_truth_label"},
			{"type": "bool", "label": "需提灯透光", "prop": "requires_lantern_backlight"},
		],
		"hint_kind": "annotated_map",
	},
	{
		"key": "wax_cylinder",
		"rule_id": "I-03",
		"label": "蜡筒留声机",
		"script_path": "res://world/cognition/WaxCylinderPlayer3D.gd",
		"default_name": "WaxCylinderPlayer",
		"fields": [
			{"type": "str", "label": "cylinder_id", "prop": "cylinder_id"},
			{"type": "int", "label": "安全重播上限", "prop": "safe_replay_limit", "min": 1, "max": 5},
			{"type": "bool", "label": "允许湿绒布净化", "prop": "can_cleanse_with_cloth"},
		],
		"hint_kind": "wax_cylinder",
	},
	{
		"key": "misleading_sign",
		"rule_id": "I-03",
		"label": "污染反转路标",
		"script_path": "res://world/cognition/MisleadingSign3D.gd",
		"default_name": "MisleadingSign",
		"fields": [
			{"type": "str", "label": "sign_id", "prop": "sign_id"},
			{"type": "str", "label": "污染表达式", "prop": "pollution_expression"},
			{"type": "str", "label": "正常文案", "prop": "clean_text"},
			{"type": "str", "label": "污染反转文案", "prop": "polluted_text"},
			{"type": "bool", "label": "背对静默翻转", "prop": "swap_unseen"},
		],
		"hint_text": "当污染表达式为真且玩家背对时静默反转为假路指引，净化后复原",
	},
	# ── B-01 因果平衡天平 ──
	{
		"key": "balance_scale",
		"rule_id": "B-01",
		"label": "铜天平",
		"script_path": "res://world/balance/BrassBalanceScale3D.gd",
		"default_name": "BrassBalanceScale",
		"fields": [
			{"type": "str", "label": "scale_id", "prop": "scale_id"},
			{"type": "int", "label": "红线阈值 (debt_limit)", "prop": "debt_limit", "min": 1, "max": 20},
			{"type": "int", "label": "提前预警格数", "prop": "warning_margin", "min": 1, "max": 5},
			{"type": "int", "label": "开局预设赤字", "prop": "initial_debt", "min": 0, "max": 20},
		],
		"hint_kind": "balance_scale",
	},
	{
		"key": "balance_tray",
		"rule_id": "B-01",
		"label": "平账铜盘",
		"script_path": "res://world/balance/LedgerTributeTray3D.gd",
		"default_name": "LedgerTributeTray",
		"fields": [
			{"type": "str", "label": "tray_id", "prop": "tray_id"},
			{"type": "str", "label": "绑定天平 (scale_id)", "prop": "scale_id"},
			{"type": "int", "label": "单次平账筹码", "prop": "tribute_value", "min": 1, "max": 10},
			{"type": "int", "label": "最大抵押次数", "prop": "max_deposits", "min": 1, "max": 20},
		],
		"hint_text": "支持一键抵押筹码平账 (pay_tribute:<tray_id>)，将净赤字压回红线以下",
	},
	{
		"key": "balance_beacon",
		"rule_id": "B-01",
		"label": "清算警报灯",
		"script_path": "res://world/balance/LiquidationBeacon3D.gd",
		"default_name": "LiquidationBeacon",
		"fields": [
			{"type": "str", "label": "scale_id", "prop": "scale_id"},
			{"type": "str", "label": "触发表达式", "prop": "expression"},
		],
		"hint_text": "读取 balance_warning / balance_liquidation，在走廊同步预警与傲慢清算红灯",
	},
	# ── P-03 等体积补位 ──
	{
		"key": "volume_slot",
		"rule_id": "P-03",
		"label": "体积槽位",
		"script_path": "res://world/thermodynamics/VolumeSlot3D.gd",
		"default_name": "VolumeSlot",
		"fields": [
			{"type": "str", "label": "slot_id", "prop": "slot_id"},
			{"type": "int", "label": "需求体积 (0=自动)", "prop": "required_units", "min": 0, "max": 6},
			{"type": "float", "label": "气蚀宽限 (s)", "prop": "cavity_grace", "min": 1.0, "max": 20.0, "step": 0.5},
			{"type": "int", "label": "坍缩记账 (debt_p03)", "prop": "debt_on_collapse", "min": 0, "max": 6},
			{"type": "bool", "label": "补足可恢复", "prop": "auto_reset_on_refill"},
		],
		"hint_kind": "volume_slot",
	},
	{
		"key": "volume_prop",
		"rule_id": "P-03",
		"label": "体积器物",
		"script_path": "res://world/thermodynamics/VolumeProp3D.gd",
		"default_name": "VolumeProp",
		"fields": [
			{"type": "str", "label": "prop_id", "prop": "prop_id"},
			{"type": "str", "label": "体积档位 (small/medium/large)", "prop": "volume_class"},
			{"type": "bool", "label": "核心取出目标", "prop": "is_key_objective"},
		],
		"hint_text": "离散三档：small=1 / medium=2 / large=3，可组合补位（2+1=3、1+1=2）",
	},
	{
		"key": "volume_zone",
		"rule_id": "P-03",
		"label": "等体积异常区",
		"script_path": "res://world/thermodynamics/VolumeAnomalyZone3D.gd",
		"default_name": "VolumeAnomalyZone",
		"fields": [
			{"type": "str", "label": "zone_id", "prop": "zone_id"},
			{"type": "bool", "label": "坍缩熄灯泛红", "prop": "collapse_extinguish_lamps"},
		],
		"hint_text": "区内任意体积槽坍缩时熄灭/红染区域灯光，补足体积后自动恢复",
	},
	# ── S-05 过渡之地换界 ──
	{
		"key": "liminal_transit",
		"rule_id": "S-05",
		"label": "旋转门/电梯过渡区",
		"script_path": "res://world/topology/LiminalTransitZone3D.gd",
		"default_name": "LiminalTransitZone",
		"fields": [
			{"type": "str", "label": "transit_id", "prop": "transit_id"},
			{"type": "enum", "label": "载体模式", "prop": "mode", "items": ["旋转门 (REVOLVING_DOOR)", "电梯轿厢 (ELEVATOR)"]},
			{"type": "float", "label": "旋转门半径 (m)", "prop": "zone_radius", "min": 1.2, "max": 5.0, "step": 0.1},
			{"type": "int", "label": "错层赤字 (debt_s05)", "prop": "debt_on_displaced", "min": 0, "max": 6},
			{"type": "nodepath", "label": "出口切换器", "prop": "exit_switch_path"},
			{"type": "nodepath", "label": "防软锁回程口", "prop": "return_port_path"},
		],
		"hint_kind": "liminal_transit",
	},
	# ── S-07 边界改写内局 ──
	{
		"key": "boundary_node",
		"rule_id": "S-07",
		"label": "边界工业节点",
		"script_path": "res://world/topology/BoundaryNode3D.gd",
		"default_name": "BoundaryNode",
		"fields": [
			{"type": "str", "label": "room_id", "prop": "room_id"},
			{"type": "str", "label": "node_id", "prop": "node_id"},
			{"type": "enum", "label": "边界构件", "prop": "kind", "items": ["踢脚线铜闸", "窗框滑槽拉环", "地漏黄铜旋阀", "门槛分流器"]},
			{"type": "float", "label": "交互半径 (m)", "prop": "interact_radius", "min": 1.2, "max": 4.0, "step": 0.1},
		],
		"hint_kind": "boundary_node",
	},
	{
		"key": "boundary_busbar",
		"rule_id": "S-07",
		"label": "黄铜导引母线",
		"script_path": "res://world/topology/BoundaryBusbar3D.gd",
		"default_name": "BoundaryBusbar",
		"fields": [
			{"type": "str", "label": "room_id", "prop": "room_id"},
			{"type": "str", "label": "点亮表达式", "prop": "expression"},
		],
		"hint_text": "连接中央死封体与墙边节点，未解时泛琥珀光导引，断开后熄灭为氧化铜绿",
	},
	{
		"key": "boundary_bulk",
		"rule_id": "S-07",
		"label": "中央死封锁体",
		"script_path": "res://world/topology/BulkLock3D.gd",
		"default_name": "BulkLock",
		"fields": [
			{"type": "str", "label": "room_id", "prop": "room_id"},
			{"type": "enum", "label": "解封模式", "prop": "solve_mode", "items": ["断界全灭 (ALL_ZERO)", "通量平衡 (FLUX_SUM)", "自定义表达式 (CUSTOM)"]},
			{"type": "int", "label": "目标通量 (target_flux)", "prop": "target_flux", "min": -10, "max": 10},
		],
		"hint_kind": "boundary_bulk",
	},
	# ── C-02 吉位扶墙连步 ──
	{
		"key": "wainscot_chain",
		"rule_id": "C-02",
		"label": "连续墙裙链",
		"script_path": "res://world/transaction/WainscotChain3D.gd",
		"default_name": "WainscotChain",
		"fields": [
			{"type": "str", "label": "chain_id", "prop": "chain_id"},
			{"type": "float", "label": "扶墙包络 (m)", "prop": "reach_radius", "min": 0.6, "max": 2.5, "step": 0.05},
			{"type": "float", "label": "离墙宽容 (s)", "prop": "coyote_seconds", "min": 0.05, "max": 2.0, "step": 0.05},
			{"type": "int", "label": "缺口段索引 (-1无)", "prop": "bridge_segment_index", "min": -1, "max": 16},
			{"type": "str", "label": "桥接表达式", "prop": "bridge_expression"},
			{"type": "bool", "label": "起点为吉位", "prop": "start_is_auspicious"},
		],
		"hint_text": "发布 chain_active_<id> / chain_progress_<id> / chain_bridged_<id>；起点须位于凶煞禁区外",
	},
	{
		"key": "ominous_ward",
		"rule_id": "C-02",
		"label": "凶煞紫雾禁区",
		"script_path": "res://world/transaction/OminousWard3D.gd",
		"default_name": "OminousWard",
		"fields": [
			{"type": "str", "label": "ward_id", "prop": "ward_id"},
			{"type": "str", "label": "指定墙裙链", "prop": "required_chain_id"},
			{"type": "float", "label": "断链宽容 (s)", "prop": "penalty_grace", "min": 0.1, "max": 3.0, "step": 0.05},
		],
		"hint_text": "发布 ward_entered_<id> / ward_exempt_<id> / ward_breached_<id> / auspicious_chain_broken",
	},
	# ── I-01 签客簿避讳防撞名 ──
	{
		"key": "guest_ledger",
		"rule_id": "I-01",
		"label": "签客簿台",
		"script_path": "res://world/cognition/GuestLedger3D.gd",
		"default_name": "GuestLedger",
		"fields": [
			{"type": "str", "label": "ledger_id", "prop": "ledger_id"},
			{"type": "str_list", "label": "旧档故人名", "prop": "deceased_names"},
			{"type": "str", "label": "正楷全名", "prop": "option_exact_name"},
			{"type": "str", "label": "缺笔避讳名", "prop": "option_taboo_name"},
			{"type": "str", "label": "同音改字名", "prop": "option_homophone_name"},
			{"type": "bool", "label": "允许重签", "prop": "allow_resign"},
		],
		"hint_text": "发布 identity_state / identity_living / identity_voided / ledger_signed_<id>；须配公证复籍台",
	},
	{
		"key": "notary_reissue",
		"rule_id": "I-01",
		"label": "公证复籍台",
		"script_path": "res://world/cognition/NotaryReissueDesk3D.gd",
		"default_name": "NotaryReissueDesk",
		"fields": [
			{"type": "str", "label": "desk_id", "prop": "desk_id"},
			{"type": "str", "label": "补录提示", "prop": "reissue_cost_label"},
			{"type": "float", "label": "冷却 (s)", "prop": "cooldown_seconds", "min": 0.0, "max": 10.0, "step": 0.25},
		],
		"hint_text": "I-01 防软锁兜底节点：清除无籍态，恢复 identity_living = true",
	},
	# ── C-03 公证铁牌与推车 ──
	{
		"key": "literal_plaque",
		"rule_id": "C-03",
		"label": "公证字面铁牌",
		"script_path": "res://world/transaction/LiteralPlaque3D.gd",
		"default_name": "LiteralPlaque",
		"fields": [
			{"type": "str", "label": "plaque_id", "prop": "plaque_id"},
			{"type": "enum", "label": "字面条款", "prop": "clause_type", "items": ["严禁双足踏地 (NO_FEET_ON_FLOOR)", "严禁持明火 (NO_OPEN_FLAME)", "严禁活人入内 (NO_LIVING_ENTRY)", "严禁携铁器 (NO_CARRY_IRON)"]},
			{"type": "float", "label": "误触宽容 (s)", "prop": "grace_seconds", "min": 0.05, "max": 2.0, "step": 0.05},
			{"type": "str", "label": "铁牌铭文", "prop": "plaque_text_zh"},
		],
		"hint_text": "发布 literal_sign_active / plaque_loophole_ok_<id> / plaque_violated_<id> / debt_c03",
	},
	{
		"key": "luggage_cart",
		"rule_id": "C-03",
		"label": "行李手推车",
		"script_path": "res://world/transaction/LuggageCart3D.gd",
		"default_name": "LuggageCart",
		"fields": [
			{"type": "str", "label": "cart_id", "prop": "cart_id"},
			{"type": "float", "label": "最高滑速 (m/s)", "prop": "max_speed", "min": 1.5, "max": 6.0, "step": 0.2},
			{"type": "float", "label": "滑行摩擦", "prop": "coast_friction", "min": 0.5, "max": 4.0, "step": 0.1},
		],
		"hint_text": "发布 on_luggage_cart / feet_off_floor；运动学防翻车并支持 S-06 同步传送",
	},
	# ── I-02 不可译原始电码 ──
	{
		"key": "telegraph_desk",
		"rule_id": "I-02",
		"label": "实体电报台",
		"script_path": "res://world/cognition/TelegraphDesk3D.gd",
		"default_name": "TelegraphDesk",
		"fields": [
			{"type": "str", "label": "desk_id", "prop": "desk_id"},
			{"type": "str", "label": "zone_id", "prop": "zone_id"},
			{"type": "bool", "label": "总机失守 (空点)", "prop": "exchange_hijacked"},
			{"type": "str", "label": "输出指令 Fact", "prop": "command_fact_key"},
			{"type": "float", "label": "急停窗口 (s)", "prop": "abort_window_seconds", "min": 0.5, "max": 6.0, "step": 0.25},
			{"type": "float", "label": "过载断电 (s)", "prop": "overload_duration", "min": 2.0, "max": 30.0, "step": 1.0},
		],
		"hint_text": "发布 <command_fact_key> / exchange_compromised_<id> / grid_overload_<zone> / telegram_blank_dots",
	},
	# ── M-01 希尔伯特门牌挤房 ──
	{
		"key": "hilbert_corridor",
		"rule_id": "M-01",
		"label": "希尔伯特走廊滑轨",
		"script_path": "res://world/matter/HilbertCorridor3D.gd",
		"default_name": "HilbertCorridor",
		"fields": [
			{"type": "str", "label": "corridor_id", "prop": "corridor_id"},
			{"type": "int", "label": "最大顺移 (max_shift)", "prop": "max_shift", "min": 1, "max": 3},
			{"type": "int", "label": "每次赤字 (debt_per_shift)", "prop": "debt_per_shift", "min": 1, "max": 6},
		],
		"hint_text": "发布 doorplates_shifted / hilbert_shift_<id> / hilbert_room1_open_<id> / debt_m01",
	},
	{
		"key": "doorplate_slot",
		"rule_id": "M-01",
		"label": "铜门牌槽",
		"script_path": "res://world/matter/DoorplateSlot3D.gd",
		"default_name": "DoorplateSlot",
		"fields": [
			{"type": "str", "label": "corridor_id", "prop": "corridor_id"},
			{"type": "int", "label": "基准门号 (base_number)", "prop": "base_number", "min": 1, "max": 20},
		],
		"hint_text": "跟随 hilbert_shift_<id> 动态显示 n → n+1 牌号变化",
	},
	# ── P-07 过冷亚稳态瞬冻 ──
	{
		"key": "supercooled_zone",
		"rule_id": "P-07",
		"label": "过冷亚稳态静区",
		"script_path": "res://world/thermodynamics/SupercooledZone3D.gd",
		"default_name": "SupercooledZone",
		"fields": [
			{"type": "str", "label": "zone_id", "prop": "zone_id"},
			{"type": "float", "label": "静步限速 (m/s)", "prop": "safe_speed_limit", "min": 0.5, "max": 3.0, "step": 0.05},
			{"type": "float", "label": "屏息上限 (s)", "prop": "breath_capacity", "min": 3.0, "max": 30.0, "step": 0.5},
		],
		"hint_text": "发布 supercooled_still / supercooled_disturbance_<id> / supercooled_frozen_<id> / breath_holding",
	},
	{
		"key": "fragile_prop",
		"rule_id": "P-07",
		"label": "易碰落成核物",
		"script_path": "res://world/thermodynamics/FragileTriggerProp3D.gd",
		"default_name": "FragileTriggerProp",
		"fields": [
			{"type": "str", "label": "zone_id", "prop": "zone_id"},
			{"type": "str", "label": "prop_id", "prop": "prop_id"},
			{"type": "float", "label": "碰落半径 (m)", "prop": "bump_radius", "min": 0.4, "max": 2.5, "step": 0.1},
		],
		"hint_text": "未屏息疾走靠近即碰落触发全屋瞬冻，亦可主动成核引爆",
	},
	# ── T-03 天象潮汐石阶与铁匣 ──
	{
		"key": "celestial_armillary",
		"rule_id": "T-03",
		"label": "黄铜浑天仪",
		"script_path": "res://world/temporal/CelestialArmillary3D.gd",
		"default_name": "CelestialArmillary",
		"fields": [
			{"type": "str", "label": "armillary_id", "prop": "armillary_id"},
			{"type": "float", "label": "齐列窗口 (s)", "prop": "alignment_window", "min": 30.0, "max": 360.0, "step": 5.0},
			{"type": "float", "label": "渗水预警 (s)", "prop": "warning_threshold", "min": 5.0, "max": 90.0, "step": 5.0},
			{"type": "bool", "label": "初始齐列", "prop": "start_aligned"},
		],
		"hint_text": "发布 stars_aligned_<id> / celestial_window_left_<id> / celestial_warning_<id> / celestial_submerged_<id>",
	},
	{
		"key": "star_chest",
		"rule_id": "T-03",
		"label": "星位铁匣",
		"script_path": "res://world/temporal/StarLockedChest3D.gd",
		"default_name": "StarLockedChest",
		"fields": [
			{"type": "str", "label": "chest_id", "prop": "chest_id"},
			{"type": "str", "label": "绑定浑天仪", "prop": "armillary_id"},
			{"type": "float", "label": "违撬罚时 (s)", "prop": "pry_penalty_seconds", "min": 5.0, "max": 90.0, "step": 5.0},
		],
		"hint_text": "发布 star_chest_opened_<id>；非齐列强撬会震偏星位扣时并触发反噬",
	},
	# ── M-02 银盐干版叠拍造门 ──
	{
		"key": "dry_plate_source",
		"rule_id": "M-02",
		"label": "干版母版/暗房台",
		"script_path": "res://world/matter/DryPlateSource3D.gd",
		"default_name": "DryPlateSource",
		"fields": [
			{"type": "str", "label": "source_id", "prop": "source_id"},
			{"type": "str", "label": "母版类型 (plate_kind)", "prop": "plate_kind"},
			{"type": "bool", "label": "暗房重涂台", "prop": "is_darkroom_station"},
		],
		"hint_text": "发布 dry_plate_loaded / dry_plate_kind；暗房台提供无限重涂防软锁",
	},
	{
		"key": "plate_target_wall",
		"rule_id": "M-02",
		"label": "银盐感光靶墙",
		"script_path": "res://world/matter/PlateTargetWall3D.gd",
		"default_name": "PlateTargetWall",
		"fields": [
			{"type": "str", "label": "wall_id", "prop": "wall_id"},
			{"type": "str", "label": "接收类型 (accepts_kind)", "prop": "accepts_kind"},
			{"type": "float", "label": "衰减时长 (s)", "prop": "exposure_duration", "min": 3.0, "max": 45.0, "step": 1.0},
		],
		"hint_text": "发布 plate_wall_open_<id> / plate_decay_left_<id> / plate_truncated_<id> / debt_m02",
	},
	# ── D-04 计数死循环守护进程 ──
	{
		"key": "counting_daemon",
		"rule_id": "D-04",
		"label": "计数守护进程",
		"script_path": "res://world/daemon/CountingDaemon3D.gd",
		"default_name": "CountingDaemon",
		"fields": [
			{"type": "str", "label": "daemon_id", "prop": "daemon_id"},
			{"type": "float", "label": "停摆时长 (s)", "prop": "stall_duration", "min": 4.0, "max": 24.0, "step": 1.0},
			{"type": "float", "label": "侦测半径 (m)", "prop": "detect_radius", "min": 3.0, "max": 20.0, "step": 0.5},
			{"type": "str", "label": "绑定过冷区 ID", "prop": "freeze_zone_id"},
		],
		"hint_text": "发布 counting_daemon_stalled / daemon_state_<id> / daemon_on_plate_<id> / daemon_frozen_<id>",
	},
	{
		"key": "scatter_supply",
		"rule_id": "D-04",
		"label": "碎币/罂粟籽补给",
		"script_path": "res://world/daemon/ScatterSupply3D.gd",
		"default_name": "ScatterSupply",
		"fields": [
			{"type": "str", "label": "supply_id", "prop": "supply_id"},
			{"type": "int", "label": "补给次数", "prop": "refill_charges", "min": 1, "max": 10},
		],
		"hint_text": "发布 scatter_charges；D-04 防软锁必配补给罐",
	},
	# ── D-02 直线寻路与折叠屏风 ──
	{
		"key": "linear_daemon",
		"rule_id": "D-02",
		"label": "直线巡检进程",
		"script_path": "res://world/daemon/LinearPatrolDaemon3D.gd",
		"default_name": "LinearPatrolDaemon",
		"fields": [
			{"type": "str", "label": "daemon_id", "prop": "daemon_id"},
			{"type": "float", "label": "巡检速度 (m/s)", "prop": "patrol_speed", "min": 1.0, "max": 8.0, "step": 0.2},
			{"type": "float", "label": "巡检跨度 (m)", "prop": "patrol_span", "min": 2.0, "max": 24.0, "step": 0.5},
		],
		"hint_text": "发布 linear_daemon_snagged / stalker_linear_chase / linear_daemon_state_<id> / linear_snag_left_<id>",
	},
	{
		"key": "screen_obstacle",
		"rule_id": "D-02",
		"label": "折叠屏风/半截栅栏",
		"script_path": "res://world/daemon/ScreenObstacle3D.gd",
		"default_name": "ScreenObstacle",
		"fields": [
			{"type": "str", "label": "screen_id", "prop": "screen_id"},
			{"type": "enum", "label": "障碍类型", "prop": "obstacle_kind", "items": ["折叠屏风 (10s)", "半截木栅栏 (18s)"]},
			{"type": "float", "label": "抗震耐久 (s)", "prop": "durability", "min": 4.0, "max": 30.0, "step": 1.0},
			{"type": "bool", "label": "初始展开", "prop": "deployed"},
		],
		"hint_text": "发布 screen_deployed_<id> / screen_collapsed_<id>；100% 卡住 D-02 直线寻路",
	},
	# ── E-02 不可逆异化阶梯 ──
	{
		"key": "arcane_altar",
		"rule_id": "E-02",
		"label": "异化秘法祭坛",
		"script_path": "res://world/essence/ArcaneAltar3D.gd",
		"default_name": "ArcaneAltar",
		"fields": [
			{"type": "str", "label": "altar_id", "prop": "altar_id"},
			{"type": "enum", "label": "本质偏向", "prop": "aspect_kind", "items": ["冬 (WINTER)", "光 (LANTERN)"]},
			{"type": "float", "label": "单次压力", "prop": "strain_per_invoke", "min": 0.2, "max": 1.0, "step": 0.05},
			{"type": "float", "label": "预警窗 (s)", "prop": "warning_window", "min": 3.0, "max": 20.0, "step": 1.0},
		],
		"hint_text": "发布 essence_stage / essence_strain / essence_warning / human_privilege_intact / essence_ascended",
	},
	{
		"key": "tea_smoke_station",
		"rule_id": "E-02",
		"label": "烟茶暂缓台",
		"script_path": "res://world/essence/TeaSmokeStation3D.gd",
		"default_name": "TeaSmokeStation",
		"fields": [
			{"type": "str", "label": "station_id", "prop": "station_id"},
			{"type": "float", "label": "压制幅度", "prop": "soothe_amount", "min": 0.2, "max": 1.0, "step": 0.05},
		],
		"hint_text": "压制急性压力防非自愿跨阶，但不回退已跨过的不可逆 essence_stage",
	},
]

var plugin: EditorPlugin
var dock: Control

var _rule_groups: Array[Dictionary] = []
var _node_registry: Array[Dictionary] = []
var _group_by_id: Dictionary = {}
var _spec_by_key: Dictionary = {}
var _spec_by_file: Dictionary = {}

var _badges: Dictionary = {}
var _status_lbl: Label
var _badge_row: HFlowContainer
var _card_panel: PanelContainer
var _card_box: VBoxContainer
var _tree: Tree
var _add_filter: LineEdit
var _add_toggle_all_btn: Button
var _add_groups: Array[Dictionary] = []
var _all_expanded := false
var _refreshing := false
var _syncing_ui := false


func _init() -> void:
	_reset_registry()


func _reset_registry() -> void:
	_rule_groups.clear()
	_node_registry.clear()
	_group_by_id.clear()
	_spec_by_key.clear()
	_spec_by_file.clear()
	for g in DEFAULT_RULE_GROUPS:
		register_rule_group(g)
	for s in DEFAULT_NODE_REGISTRY:
		register_node_spec(s)


## Register a new rule group (id, short, title, color) so future rules plug into the Dock cleanly.
func register_rule_group(group: Dictionary) -> void:
	var id := str(group.get("id", ""))
	if id == "":
		return
	var entry := group.duplicate(true)
	_group_by_id[id] = entry
	for i in _rule_groups.size():
		if str(_rule_groups[i].get("id", "")) == id:
			_rule_groups[i] = entry
			return
	_rule_groups.append(entry)


## Register a new rule node spec (key, rule_id, label, script_path, default_name, fields, hint_*).
func register_node_spec(spec: Dictionary) -> void:
	var key := str(spec.get("key", ""))
	var path := str(spec.get("script_path", ""))
	if key == "" or path == "":
		return
	var entry := spec.duplicate(true)
	entry["script_file"] = path.get_file()
	_spec_by_key[key] = entry
	_spec_by_file[entry["script_file"]] = entry
	for i in _node_registry.size():
		if str(_node_registry[i].get("key", "")) == key:
			_node_registry[i] = entry
			return
	_node_registry.append(entry)


func registered_groups() -> Array[Dictionary]:
	return _rule_groups


func registered_specs() -> Array[Dictionary]:
	return _node_registry


func setup(p: EditorPlugin) -> void:
	plugin = p
	dock = _build()
	var sel := EditorInterface.get_selection()
	if sel != null and not sel.selection_changed.is_connected(_schedule_refresh):
		sel.selection_changed.connect(_schedule_refresh)
	_schedule_refresh()


func _exit_tree() -> void:
	var sel := EditorInterface.get_selection()
	if sel != null and sel.selection_changed.is_connected(_schedule_refresh):
		sel.selection_changed.disconnect(_schedule_refresh)
	plugin = null


func _px(v: float) -> int:
	return roundi(v * (EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0))


func _build() -> Control:
	var root_scroll := ScrollContainer.new()
	root_scroll.name = "规则"
	root_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_scroll.custom_minimum_size = Vector2(0, _px(120))
	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", _px(6))
	root_scroll.add_child(outer)

	# 1. Header: title + dynamic rule summary badges
	var hdr := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		hdr.add_theme_constant_override("margin_" + s, _px(6))
	var hbox := VBoxContainer.new()
	hbox.add_theme_constant_override("separation", _px(4))
	hdr.add_child(hbox)

	var title_row := HBoxContainer.new()
	var title := Label.new()
	title.text = "规则修改器"
	title.add_theme_font_size_override("font_size", _px(14))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var ref_btn := Button.new()
	ref_btn.text = "刷新"
	ref_btn.flat = true
	ref_btn.pressed.connect(refresh)
	title_row.add_child(ref_btn)
	hbox.add_child(title_row)

	_status_lbl = Label.new()
	_status_lbl.text = "当前场景尚未放置规则，可在下方一键添加"
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.custom_minimum_size.x = _px(180)
	_status_lbl.add_theme_color_override("font_color", ToolTheme.MUTED)
	_status_lbl.add_theme_font_size_override("font_size", _px(12))
	hbox.add_child(_status_lbl)

	_badge_row = HFlowContainer.new()
	_badge_row.add_theme_constant_override("h_separation", _px(10))
	_badge_row.add_theme_constant_override("v_separation", _px(2))
	_badge_row.visible = false
	_badges.clear()
	for g in _rule_groups:
		var gid := str(g.id)
		var lbl := Label.new()
		lbl.add_theme_color_override("font_color", g.color as Color)
		lbl.add_theme_font_size_override("font_size", _px(12))
		lbl.text = "● %s %s 0" % [gid, str(g.short)]
		lbl.visible = false
		_badge_row.add_child(lbl)
		_badges[gid] = lbl
	hbox.add_child(_badge_row)
	outer.add_child(hdr)

	# 2. Selected node modifier card
	var card_margin := MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", _px(6))
	card_margin.add_theme_constant_override("margin_right", _px(6))
	_card_panel = PanelContainer.new()
	_card_panel.add_theme_stylebox_override("panel", ToolTheme.box(ToolTheme.PANEL, _px(6), Vector4(_px(8), _px(8), _px(8), _px(8)), 1))
	_card_box = VBoxContainer.new()
	_card_box.add_theme_constant_override("separation", _px(5))
	_card_panel.add_child(_card_box)
	card_margin.add_child(_card_panel)
	outer.add_child(card_margin)

	# 3. Scene rule nodes list (grouped dynamically by registered rule groups)
	var list_hdr := MarginContainer.new()
	list_hdr.add_theme_constant_override("margin_left", _px(6))
	list_hdr.add_theme_constant_override("margin_right", _px(6))
	var list_lbl := Label.new()
	list_lbl.text = "当前场景规则节点（单击定位）"
	list_lbl.add_theme_color_override("font_color", ToolTheme.MUTED)
	list_hdr.add_child(list_lbl)
	outer.add_child(list_hdr)

	_tree = Tree.new()
	_tree.columns = 2
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_ROW
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.size_flags_stretch_ratio = 1.1
	_tree.custom_minimum_size = Vector2(0, _px(150))
	_tree.set_column_expand(0, true)
	_tree.set_column_expand(1, false)
	_tree.set_column_custom_minimum_width(1, _px(92))
	_tree.item_selected.connect(_on_tree_selected)
	outer.add_child(_tree)

	# 4. Compact, collapsible, searchable quick-add footer for all 21 rule groups
	var add_margin := MarginContainer.new()
	add_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_margin.size_flags_stretch_ratio = 0.9
	for s in ["left", "right", "top", "bottom"]:
		add_margin.add_theme_constant_override("margin_" + s, _px(6))
	var add_box := VBoxContainer.new()
	add_box.add_theme_constant_override("separation", _px(4))
	add_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_margin.add_child(add_box)

	var add_hdr_row := HBoxContainer.new()
	var add_title := Label.new()
	add_title.text = "添加规则节点（共 %d 条）" % _rule_groups.size()
	add_title.add_theme_color_override("font_color", ToolTheme.MUTED)
	add_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_hdr_row.add_child(add_title)
	_all_expanded = false
	_add_toggle_all_btn = Button.new()
	_add_toggle_all_btn.text = "展开全部"
	_add_toggle_all_btn.flat = true
	_add_toggle_all_btn.add_theme_font_size_override("font_size", _px(11))
	_add_toggle_all_btn.pressed.connect(_toggle_all_add_groups)
	add_hdr_row.add_child(_add_toggle_all_btn)
	add_box.add_child(add_hdr_row)

	_add_filter = LineEdit.new()
	_add_filter.placeholder_text = "筛选规则或节点（如 M-01、量子、门牌…）"
	_add_filter.clear_button_enabled = true
	_add_filter.text_changed.connect(_apply_add_filter)
	add_box.add_child(_add_filter)

	var add_scroll := ScrollContainer.new()
	add_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_scroll.custom_minimum_size = Vector2(0, _px(150))
	var add_list := VBoxContainer.new()
	add_list.add_theme_constant_override("separation", _px(2))
	add_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_scroll.add_child(add_list)
	add_box.add_child(add_scroll)

	_add_groups.clear()
	for g in _rule_groups:
		var gid := str(g.id)
		var col: Color = g.color
		var specs := _specs_for_group(gid)
		if specs.is_empty():
			continue
		var grp_box := VBoxContainer.new()
		grp_box.add_theme_constant_override("separation", _px(3))
		grp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var hdr_btn := Button.new()
		hdr_btn.flat = true
		hdr_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		hdr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr_btn.text = "▸ %s (%d)" % [str(g.title), specs.size()]
		hdr_btn.add_theme_color_override("font_color", col)
		hdr_btn.add_theme_color_override("font_hover_color", col.lightened(0.18))
		hdr_btn.add_theme_color_override("font_pressed_color", col)
		hdr_btn.add_theme_font_size_override("font_size", _px(12))
		var idx := _add_groups.size()
		hdr_btn.pressed.connect(_toggle_add_group.bind(idx))
		grp_box.add_child(hdr_btn)

		var row_res := _make_add_row(specs, col)
		var grid: GridContainer = row_res["grid"]
		grid.visible = false
		grp_box.add_child(grid)
		add_list.add_child(grp_box)

		_add_groups.append({
			"id": gid,
			"title": str(g.title),
			"short": str(g.short),
			"color": col,
			"container": grp_box,
			"header_btn": hdr_btn,
			"grid": grid,
			"buttons": row_res["buttons"],
			"search_text": ("%s %s %s" % [gid, str(g.short), str(g.title)]).to_lower(),
			"expanded": false,
		})

	outer.add_child(add_margin)
	return root_scroll


func _specs_for_group(rule_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spec in _node_registry:
		if str(spec.get("rule_id", "")) == rule_id:
			out.append(spec)
	return out


func _make_add_row(specs: Array[Dictionary], accent: Color) -> Dictionary:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", _px(4))
	g.add_theme_constant_override("v_separation", _px(4))
	var btns: Array[Dictionary] = []
	for spec in specs:
		var b := Button.new()
		b.text = "+ " + str(spec.label)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", ToolTheme.box(ToolTheme.PANEL, _px(4), Vector4(_px(6), _px(3), _px(6), _px(3)), 1, Color(accent.r, accent.g, accent.b, 0.45)))
		b.pressed.connect(_add_rule_node.bind(str(spec.key)))
		g.add_child(b)
		btns.append({
			"btn": b,
			"search_text": ("%s %s %s" % [str(spec.label), str(spec.key), str(spec.get("default_name", ""))]).to_lower(),
		})
	return {"grid": g, "buttons": btns}


func _toggle_add_group(idx: int) -> void:
	if idx < 0 or idx >= _add_groups.size():
		return
	var entry: Dictionary = _add_groups[idx]
	entry["expanded"] = not bool(entry.get("expanded", false))
	_sync_toggle_all_label()
	_apply_add_filter(_add_filter.text if is_instance_valid(_add_filter) else "")


func _toggle_all_add_groups() -> void:
	_all_expanded = not _all_expanded
	for entry in _add_groups:
		entry["expanded"] = _all_expanded
	_sync_toggle_all_label()
	_apply_add_filter(_add_filter.text if is_instance_valid(_add_filter) else "")


func _sync_toggle_all_label() -> void:
	var any_collapsed := false
	for entry in _add_groups:
		if not bool(entry.get("expanded", false)):
			any_collapsed = true
			break
	_all_expanded = not any_collapsed
	if is_instance_valid(_add_toggle_all_btn):
		_add_toggle_all_btn.text = "收起全部" if _all_expanded else "展开全部"


func _apply_add_filter(raw: String) -> void:
	var q := raw.strip_edges().to_lower()
	for entry in _add_groups:
		var grp_box: VBoxContainer = entry["container"]
		var hdr_btn: Button = entry["header_btn"]
		var grid: GridContainer = entry["grid"]
		var btns: Array = entry["buttons"]
		var title_text := str(entry["title"])
		if q == "":
			grp_box.visible = true
			for binfo in btns:
				(binfo["btn"] as Button).visible = true
			var exp := bool(entry.get("expanded", false))
			grid.visible = exp
			hdr_btn.text = "%s %s (%d)" % ["▾" if exp else "▸", title_text, btns.size()]
		else:
			var group_match := str(entry["search_text"]).contains(q)
			var shown := 0
			for binfo in btns:
				var matched := group_match or str(binfo["search_text"]).contains(q)
				(binfo["btn"] as Button).visible = matched
				if matched:
					shown += 1
			grp_box.visible = shown > 0
			grid.visible = shown > 0
			hdr_btn.text = "▾ %s (%d)" % [title_text, shown]


func _schedule_refresh() -> void:
	if _refreshing:
		return
	_refreshing = true
	refresh.call_deferred()


func refresh() -> void:
	_refreshing = false
	if not is_instance_valid(_tree):
		return
	var root := EditorInterface.get_edited_scene_root()
	var grouped: Dictionary = {}
	for g in _rule_groups:
		grouped[str(g.id)] = [] as Array[Node]
	if root != null:
		_collect_rules(root, grouped)
	var active_count := 0
	var total_nodes := 0
	for g in _rule_groups:
		var gid := str(g.id)
		var cnt := (grouped[gid] as Array).size()
		if cnt > 0:
			active_count += 1
			total_nodes += cnt
		var lbl: Label = _badges.get(gid)
		if is_instance_valid(lbl):
			lbl.visible = cnt > 0
			if cnt > 0:
				lbl.text = "● %s %s %d" % [gid, str(g.short), cnt]
	if is_instance_valid(_badge_row):
		_badge_row.visible = active_count > 0
	if is_instance_valid(_status_lbl):
		if active_count > 0:
			_status_lbl.text = "已激活 %d / %d 条规则（%d 个节点）" % [active_count, _rule_groups.size(), total_nodes]
		else:
			_status_lbl.text = "当前场景尚未放置规则，可在下方一键添加"
	_rebuild_tree(grouped)
	_rebuild_card(_selected_node())


func classify_node(n: Node) -> Dictionary:
	if n == null or n.get_script() == null:
		return {}
	var sp := str(n.get_script().resource_path)
	var spec: Dictionary = _spec_by_file.get(sp.get_file(), {})
	if spec.is_empty():
		return {}
	var grp: Dictionary = _group_by_id.get(str(spec.rule_id), {})
	return {
		"rule_id": str(spec.rule_id),
		"label": str(spec.label),
		"color": grp.get("color", COLOR_QUANTUM),
		"spec": spec,
	}


func _collect_rules(node: Node, grouped: Dictionary) -> void:
	var info := classify_node(node)
	if not info.is_empty():
		var rid := str(info.rule_id)
		if grouped.has(rid):
			(grouped[rid] as Array).append(node)
	for c in node.get_children():
		_collect_rules(c, grouped)


func _rebuild_tree(grouped: Dictionary) -> void:
	_syncing_ui = true
	_tree.clear()
	var tr := _tree.create_item()
	var sel_node := _selected_node()
	for g in _rule_groups:
		var gid := str(g.id)
		var nodes: Array = grouped.get(gid, [])
		_add_tree_group(tr, str(g.title), g.color as Color, nodes, sel_node)
	_syncing_ui = false


func _add_tree_group(tr: TreeItem, title: String, col: Color, nodes: Array, sel_node: Node) -> void:
	if nodes.is_empty():
		return
	var grp := _tree.create_item(tr)
	grp.set_text(0, "%s (%d)" % [title, nodes.size()])
	grp.set_custom_color(0, col)
	grp.set_selectable(0, false)
	grp.set_selectable(1, false)
	for n in nodes:
		var info := classify_node(n)
		var it := _tree.create_item(grp)
		it.set_text(0, n.name)
		it.set_text(1, str(info.label))
		it.set_custom_color(1, col)
		it.set_metadata(0, n)
		if n == sel_node:
			it.select(0)


func _on_tree_selected() -> void:
	if _syncing_ui:
		return
	var it := _tree.get_selected()
	if it == null:
		return
	var n = it.get_metadata(0)
	if n is Node and is_instance_valid(n):
		var sel := EditorInterface.get_selection()
		sel.clear()
		sel.add_node(n)


func _selected_node() -> Node:
	var sel := EditorInterface.get_selection()
	if sel == null:
		return null
	var arr := sel.get_selected_nodes()
	return arr[0] if arr.size() == 1 else null


func _rebuild_card(n: Node) -> void:
	for c in _card_box.get_children():
		c.queue_free()
	var info := classify_node(n)
	if info.is_empty():
		_card_panel.add_theme_stylebox_override("panel", ToolTheme.box(ToolTheme.PANEL, _px(6), Vector4(_px(8), _px(8), _px(8), _px(8)), 1))
		var hint := Label.new()
		hint.text = "选中任意规则节点，在此直接编辑核心参数、连线与 Fact 关联。"
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size.x = _px(180)
		hint.add_theme_color_override("font_color", ToolTheme.MUTED)
		_card_box.add_child(hint)
		return

	var col: Color = info.color
	var spec: Dictionary = info.spec
	_card_panel.add_theme_stylebox_override("panel", ToolTheme.box(ToolTheme.PANEL, _px(6), Vector4(_px(8), _px(8), _px(8), _px(8)), 1, col))

	var head := Label.new()
	head.text = "● %s · %s「%s」" % [str(info.rule_id), str(info.label), n.name]
	head.add_theme_color_override("font_color", col)
	_card_box.add_child(head)

	var fields: Array = spec.get("fields", [])
	for f in fields:
		_add_field_row(n, f as Dictionary)

	var hint_text := _build_hint_text(n, spec)
	if hint_text != "":
		_add_fact_hint(hint_text)

	if n.has_method(&"rule_warnings"):
		var warns: PackedStringArray = n.rule_warnings()
		for i in mini(2, warns.size()):
			_add_fact_hint("⚠ " + warns[i], COLOR_WARN)


func _add_field_row(node: Node, f: Dictionary) -> void:
	var ftype := str(f.get("type", "str"))
	var label_text := str(f.get("label", ""))
	var prop := str(f.get("prop", ""))
	match ftype:
		"str":
			_add_str_row(label_text, node, prop)
		"nodepath":
			_add_nodepath_row(label_text, node, prop)
		"str_list":
			_add_str_list_row(label_text, node, prop)
		"bool":
			_add_bool_row(label_text, node, prop)
		"int":
			_add_int_row(label_text, node, prop, int(f.get("min", 0)), int(f.get("max", 100)))
		"float":
			_add_float_row(label_text, node, prop, float(f.get("min", 0.0)), float(f.get("max", 100.0)), float(f.get("step", 0.1)))
		"enum":
			_add_enum_row(label_text, node, prop, f.get("items", []))


func _build_hint_text(n: Node, spec: Dictionary) -> String:
	var kind := str(spec.get("hint_kind", ""))
	match kind:
		"sector":
			var sid := Facts.sanitize_id(str(n.fact_id()))
			var q = n.quantum() if n.has_method(&"quantum") else null
			var q_info := ("生命周期: %s" % q.lifecycle_name()) if q != null else "未挂载 QuantumSubject 子节点（默认自由漂移）"
			return "写出 Fact: variant_%s, collapsed_%s, anchored_%s · %s" % [sid, sid, sid, q_info]
		"subject":
			var sec = n.sector() if n.has_method(&"sector") else null
			if sec == null:
				return "需作为 ObservedSector3D 的子节点挂载"
			return "修饰扇区「%s」· 变体: %s" % [sec.name, ", ".join(sec.variant_names)]
		"anchor":
			var tids: PackedStringArray = n.target_ids() if n.has_method(&"target_ids") else PackedStringArray()
			var facts_str := ", ".join(Array(tids).map(func(x): return "anchored_" + Facts.sanitize_id(str(x))))
			var body := ("写出 Fact: " + facts_str) if not tids.is_empty() else "（尚未在 Inspector 绑定 targets）"
			return body
		"socket":
			var sec = n.sector() if n.has_method(&"sector") else null
			return "绑定扇区: " + (sec.name if sec != null else "（未绑定 sector_path 且不在扇区变体内）")
		"cut":
			var cid := Facts.sanitize_id(str(n.fact_id()))
			return "读: anchored_%s · 写: phase_%s, winding_%s, tail_%s" % [cid, cid, cid, cid]
		"port":
			var dst = n.linked() if n.has_method(&"linked") else null
			var arrow := "单向 →" if bool(n.get("one_way")) else "双向 ⇄"
			return "对端连接 (%s): %s" % [arrow, dst.name if dst != null else "（未连接 link，普通门洞）"]
		"checkout_zone":
			var hid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "inn"
			return "写出 Fact: checkout_state_%s, checkout_open_%s, affiliated_locked_%s, keys_returned_%s, checkout_pending, debt_c01" % [hid, hid, hid, hid]
		"affiliated_door":
			var expr := str(n.get("expression")).strip_edges()
			return "门禁表达式: " + (expr if expr != "" else "（翻窗逃生口，穿越即触发 BREACHED）")
		"functional_zone":
			var zid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "dining"
			return "写出 Fact: zone_exposed_%s, zone_grace_%s, zone_tainted_%s, item_out_of_place" % [zid, zid, zid]
		"temporal_pendulum":
			var pid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "hall"
			return "写出 Fact: pendulum_double_tick, pendulum_double_tick_%s, pendulum_period_%s, watch_synced_%s, watch_offset_%s" % [pid, pid, pid, pid]
		"temporal_gate":
			var gid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "main_iron_gate"
			return "读: pendulum_double_tick_%s · 写: temporal_gate_warped_%s" % [str(n.get("pendulum_id")), gid]
		"annotated_map":
			var mid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "east_wing_map"
			return "写出 Fact: old_map_diverges, map_truth_revealed_%s" % mid
		"wax_cylinder":
			var cid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "archivist_tape_01"
			return "写出 Fact: wax_replays_%s, wax_polluted_%s, media_pollution_level" % [cid, cid]
		"balance_scale":
			return "汇总上游 debt_* · 写出: balance_debt, balance_limit, balance_paid, balance_state, balance_warning, balance_liquidation, causal_deficit_high"
		"volume_slot":
			var sid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "slot_a"
			return "写出 Fact: volume_req_%s, volume_cur_%s, volume_state_%s, volume_balanced_%s, volume_collapsed_%s, debt_p03" % [sid, sid, sid, sid, sid]
		"liminal_transit":
			var tid := Facts.sanitize_id(str(n.fact_id())) if n.has_method(&"fact_id") else "revolving"
			return "读: anchored_%s · 写: transit_layer_%s, transit_dwell_%s, in_transitional_space, transit_displaced, pursuit_severed, debt_s05" % [tid, tid, tid]
		"boundary_node":
			var fk := str(n.fact_key()) if n.has_method(&"fact_key") else "boundary_hall_node"
			return "写出 Fact: %s (当前通量值)" % fk
		"boundary_bulk":
			var rk := str(n.room_key()) if n.has_method(&"room_key") else "hall"
			return "写出 Fact: bulk_locked, boundary_flux_%s, boundary_active_%s, boundary_solved_%s" % [rk, rk, rk]
	return str(spec.get("hint_text", "完整参数请在右侧「Inspector」中编辑。"))


func _add_str_row(label_text: String, node: Node, prop: String) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(108)
	r.add_child(l)
	var le := LineEdit.new()
	le.text = str(node.get(prop))
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_submitted.connect(func(v: String): _set_prop(node, prop, v))
	le.focus_exited.connect(func():
		if is_instance_valid(node) and str(node.get(prop)) != le.text:
			_set_prop(node, prop, le.text))
	r.add_child(le)
	_card_box.add_child(r)


func _add_nodepath_row(label_text: String, node: Node, prop: String) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(108)
	r.add_child(l)
	var le := LineEdit.new()
	le.text = str(node.get(prop))
	le.placeholder_text = "NodePath (可在 Inspector 拖选)"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_submitted.connect(func(v: String): _set_prop(node, prop, NodePath(v.strip_edges())))
	le.focus_exited.connect(func():
		if is_instance_valid(node) and str(node.get(prop)) != le.text.strip_edges():
			_set_prop(node, prop, NodePath(le.text.strip_edges())))
	r.add_child(le)
	_card_box.add_child(r)


func _add_str_list_row(label_text: String, node: Node, prop: String) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(108)
	r.add_child(l)
	var le := LineEdit.new()
	var cur: PackedStringArray = node.get(prop) if node.get(prop) is PackedStringArray else PackedStringArray()
	le.text = ", ".join(cur)
	le.placeholder_text = "逗号分隔，如 Wall, Door"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var commit := func(raw: String):
		var out := PackedStringArray()
		for part in raw.split(","):
			var item := part.strip_edges()
			if item != "":
				out.append(item)
		_set_prop(node, prop, out)
	le.text_submitted.connect(commit)
	le.focus_exited.connect(func():
		if is_instance_valid(node):
			var existing: PackedStringArray = node.get(prop) if node.get(prop) is PackedStringArray else PackedStringArray()
			if ", ".join(existing) != le.text:
				commit.call(le.text))
	r.add_child(le)
	_card_box.add_child(r)


func _add_bool_row(label_text: String, node: Node, prop: String) -> void:
	var cb := CheckButton.new()
	cb.text = label_text
	cb.button_pressed = bool(node.get(prop))
	cb.toggled.connect(func(v: bool): _set_prop(node, prop, v))
	_card_box.add_child(cb)


func _add_int_row(label_text: String, node: Node, prop: String, lo: int, hi: int) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(118)
	r.add_child(l)
	var sb := SpinBox.new()
	sb.min_value = lo
	sb.max_value = hi
	sb.step = 1
	sb.value = int(node.get(prop))
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.value_changed.connect(func(v: float): _set_prop(node, prop, int(v)))
	r.add_child(sb)
	_card_box.add_child(r)


func _add_float_row(label_text: String, node: Node, prop: String, lo: float, hi: float, st: float) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(118)
	r.add_child(l)
	var sb := SpinBox.new()
	sb.min_value = lo
	sb.max_value = hi
	sb.step = st
	sb.value = float(node.get(prop))
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.value_changed.connect(func(v: float): _set_prop(node, prop, v))
	r.add_child(sb)
	_card_box.add_child(r)


func _add_enum_row(label_text: String, node: Node, prop: String, items: Array) -> void:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size.x = _px(92)
	r.add_child(l)
	var ob := OptionButton.new()
	for it in items:
		ob.add_item(str(it))
	ob.selected = clampi(int(node.get(prop)), 0, maxi(0, items.size() - 1))
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.item_selected.connect(func(i: int): _set_prop(node, prop, i))
	r.add_child(ob)
	_card_box.add_child(r)


func _add_fact_hint(text: String, color: Color = ToolTheme.MUTED) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = _px(180)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", _px(11))
	_card_box.add_child(l)


func _set_prop(node: Node, prop: String, val) -> void:
	if not is_instance_valid(node) or plugin == null:
		return
	var old_val = node.get(prop)
	if old_val == val:
		return
	var ur := plugin.get_undo_redo()
	ur.create_action("修改规则属性 " + prop)
	ur.add_do_property(node, prop, val)
	ur.add_undo_property(node, prop, old_val)
	ur.commit_action()
	_schedule_refresh()


func _add_rule_node(kind: String) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null or plugin == null:
		return
	var spec: Dictionary = _spec_by_key.get(kind, {})
	if spec.is_empty():
		return
	var script := load(str(spec.script_path)) as Script
	if script == null:
		push_error("RuleModifierPanel: cannot load script %s" % str(spec.script_path))
		return
	var n: Node = script.new()
	n.name = str(spec.get("default_name", kind.to_pascal_case()))
	var parent: Node = _selected_node()
	var is_spatial := bool(spec.get("is_spatial", true))
	if parent == null or (is_spatial and not (parent is Node3D)):
		parent = root
	var ur := plugin.get_undo_redo()
	ur.create_action("添加规则节点 " + n.name)
	ur.add_do_method(parent, &"add_child", n, true)
	ur.add_do_property(n, &"owner", root)
	ur.add_do_reference(n)
	ur.add_undo_method(parent, &"remove_child", n)
	ur.commit_action()
	var sel := EditorInterface.get_selection()
	sel.clear()
	sel.add_node(n)
	_schedule_refresh()

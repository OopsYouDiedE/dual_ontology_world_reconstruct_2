class_name RoomSpecCatalog
extends RefCounted
## Prototype catalog of 7 liminal 1900 roguelike RoomSpec definitions.
## All specs share level in {-1, 0, 1, 2}, pure Chinese display names, <= 2 active mechanisms,
## and strictly exclude pocket watches and lanterns.

@warning_ignore("shadowed_global_identifier")
const RoomSpec := preload("res://world/structure/rogue/RoomSpec.gd")

const LEVEL2_SPEC_IDS: Array[StringName] = [
	&"T_SunkenPump",
	&"I_RelayStair",
	&"L_GravityAqueduct",
	&"Z_ArcSubstation",
	&"Comp_SkylightAtrium",
	&"Comp_VirtualBridgeHall",
]


static func get_all_specs() -> Array[RoomSpec]:
	return [
		_build_t_sunken_pump(),
		_build_i_relay_stair(),
		_build_l_gravity_aqueduct(),
		_build_z_arc_substation(),
		_build_comp_skylight_atrium(),
		_build_comp_virtual_bridge_hall(),
		_build_comp_rail_turntable(),
	]


static func get_spec(spec_id: StringName) -> RoomSpec:
	for spec in get_all_specs():
		if spec.spec_id == spec_id:
			return spec
	return null


static func get_level2_specs() -> Array[RoomSpec]:
	var out: Array[RoomSpec] = []
	for spec in get_all_specs():
		if LEVEL2_SPEC_IDS.has(spec.spec_id):
			out.append(spec)
	return out


static func get_roguelike_pool() -> Array[RoomSpec]:
	return get_all_specs()


## 1. T_SunkenPump — 下沉泵房 (T-shape 4 cells, level 0 & sunken -1, WATER, Tier 1)
static func _build_t_sunken_pump() -> RoomSpec:
	var s := RoomSpec.new()
	s.spec_id = &"T_SunkenPump"
	s.display_name = "下沉泵房"
	s.archetype = &"water_pump"
	s.stage_tier = 1
	s.weight = 12
	s.theme_color = Color(0.28, 0.56, 0.66)
	s.cells = [
		Vector3i(-1, 0, 0),
		Vector3i(0, -1, 0),
		Vector3i(1, 0, 0),
		Vector3i(0, 0, 1),
	]
	s.headroom = {
		"-1,0,0": 1,
		"0,-1,0": 2,
		"1,0,0": 1,
		"0,0,1": 1,
	}
	s.vertical_links = [
		{"from": Vector3i(0, 0, 1), "to": Vector3i(0, -1, 0), "kind": "stair"},
	]
	s.ports = [
		{
			"lx": -1, "lz": 0, "level": 0, "dir": "W",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_WATER,
			"net_role": "pass",
		},
		{
			"lx": 1, "lz": 0, "level": 0, "dir": "E",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_WATER,
			"net_role": "pass",
		},
		{
			"lx": 0, "lz": 1, "level": 0, "dir": "S",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_WATER,
			"net_role": "pass",
		},
		{
			"lx": 0, "lz": 0, "level": -1, "dir": "N",
			"mask": RoomSpec.PORT_WATER,
			"net_role": "valve",
		},
	]
	s.props = [
		{
			"id": "pump_pressure_gauge",
			"kind": "pressure_gauge",
			"lx": 0, "lz": 0, "level": -1,
			"offset": Vector3(-0.6, 1.2, -0.7),
			"label": "黄铜压力表",
			"item_id": "",
		},
		{
			"id": "pump_brass_handwheel",
			"kind": "brass_handwheel",
			"lx": 0, "lz": 0, "level": -1,
			"offset": Vector3(0.45, 0.9, -0.55),
			"label": "黄铜止水手轮",
			"item_id": "",
		},
		{
			"id": "copper_pipe_manifold",
			"kind": "copper_pipe",
			"lx": -1, "lz": 0, "level": 0,
			"offset": Vector3(0.0, 0.4, -0.75),
			"label": "紫铜供水总管",
			"item_id": "",
		},
	]
	return s


## 2. I_RelayStair — 折步电驿厅 (I-shape 3 cells, level 0 -> +1, POWER, Tier 1)
static func _build_i_relay_stair() -> RoomSpec:
	var s := RoomSpec.new()
	s.spec_id = &"I_RelayStair"
	s.display_name = "折步电驿厅"
	s.archetype = &"power_relay"
	s.stage_tier = 1
	s.weight = 12
	s.theme_color = Color(0.76, 0.54, 0.28)
	s.cells = [
		Vector3i(0, 0, -1),
		Vector3i(0, 0, 0),
		Vector3i(0, 1, 1),
	]
	s.headroom = {
		"0,0,-1": 1,
		"0,0,0": 2,
		"0,1,1": 1,
	}
	s.vertical_links = [
		{"from": Vector3i(0, 0, 0), "to": Vector3i(0, 1, 1), "kind": "stair"},
	]
	s.ports = [
		{
			"lx": 0, "lz": -1, "level": 0, "dir": "N",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_POWER,
			"net_role": "pass",
		},
		{
			"lx": 0, "lz": 1, "level": 1, "dir": "S",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_POWER,
			"net_role": "fuse_gate",
		},
		{
			"lx": 0, "lz": 0, "level": 0, "dir": "E",
			"mask": RoomSpec.PORT_VISUAL | RoomSpec.PORT_POWER,
			"net_role": "pass",
		},
	]
	s.props = [
		{
			"id": "porcelain_insulator_line",
			"kind": "porcelain_insulator",
			"lx": 0, "lz": -1, "level": 0,
			"offset": Vector3(-0.75, 2.2, 0.0),
			"label": "瓷瓶架空电线",
			"item_id": "",
		},
		{
			"id": "copper_fuse_cabinet",
			"kind": "fuse_box",
			"lx": 0, "lz": 1, "level": 1,
			"offset": Vector3(0.7, 1.1, 0.0),
			"label": "紫铜保险丝配电箱",
			"item_id": "copper_fuse",
		},
	]
	return s


## 3. L_GravityAqueduct — 高台蓄水廊 (L-shape 4 cells, level +1 -> 0, WATER, Tier 2)
static func _build_l_gravity_aqueduct() -> RoomSpec:
	var s := RoomSpec.new()
	s.spec_id = &"L_GravityAqueduct"
	s.display_name = "高台蓄水廊"
	s.archetype = &"water_aqueduct"
	s.stage_tier = 2
	s.weight = 10
	s.theme_color = Color(0.24, 0.48, 0.68)
	s.cells = [
		Vector3i(0, 1, -1),
		Vector3i(0, 1, 0),
		Vector3i(1, 0, 0),
		Vector3i(2, 0, 0),
	]
	s.headroom = {
		"0,1,-1": 1,
		"0,1,0": 1,
		"1,0,0": 2,
		"2,0,0": 1,
	}
	s.vertical_links = [
		{"from": Vector3i(0, 1, 0), "to": Vector3i(1, 0, 0), "kind": "ramp"},
	]
	s.ports = [
		{
			"lx": 0, "lz": -1, "level": 1, "dir": "N",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_WATER,
			"net_role": "pass",
		},
		{
			"lx": 0, "lz": 0, "level": 1, "dir": "W",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_WATER,
			"net_role": "valve",
		},
		{
			"lx": 2, "lz": 0, "level": 0, "dir": "E",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_WATER,
			"net_role": "sink",
		},
	]
	s.props = [
		{
			"id": "cast_iron_check_valve",
			"kind": "cast_iron_valve",
			"lx": 0, "lz": 0, "level": 1,
			"offset": Vector3(-0.55, 0.85, 0.45),
			"label": "铸铁止水阀",
			"item_id": "",
		},
		{
			"id": "survey_blueprint_desk",
			"kind": "blueprint_table",
			"lx": 2, "lz": 0, "level": 0,
			"offset": Vector3(0.0, 0.0, 0.55),
			"label": "测绘蓝图桌",
			"item_id": "aqueduct_blueprint",
		},
	]
	return s


## 4. Z_ArcSubstation — 弧光变电廊 (Z-shape 4 cells, level +1 -> +2, POWER + arc_powered LIGHT, Tier 2)
static func _build_z_arc_substation() -> RoomSpec:
	var s := RoomSpec.new()
	s.spec_id = &"Z_ArcSubstation"
	s.display_name = "弧光变电廊"
	s.archetype = &"power_arc"
	s.stage_tier = 2
	s.weight = 10
	s.theme_color = Color(0.84, 0.66, 0.30)
	s.cells = [
		Vector3i(-1, 1, 0),
		Vector3i(0, 1, 0),
		Vector3i(0, 2, 1),
		Vector3i(1, 2, 1),
	]
	s.headroom = {
		"-1,1,0": 1,
		"0,1,0": 2,
		"0,2,1": 1,
		"1,2,1": 1,
	}
	s.vertical_links = [
		{"from": Vector3i(0, 1, 0), "to": Vector3i(0, 2, 1), "kind": "stair"},
	]
	s.ports = [
		{
			"lx": -1, "lz": 0, "level": 1, "dir": "W",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_POWER,
			"net_role": "pass",
		},
		{
			"lx": 1, "lz": 1, "level": 2, "dir": "E",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_POWER | RoomSpec.PORT_LIGHT,
			"net_role": "source",
		},
		{
			"lx": 0, "lz": 1, "level": 2, "dir": "S",
			"mask": RoomSpec.PORT_VISUAL | RoomSpec.PORT_LIGHT,
			"net_role": "source",
		},
	]
	s.light_emitters = [
		{
			"lx": 1, "lz": 1, "level": 2,
			"dir": "E", "range": 5, "kind": "arc_powered",
		},
	]
	s.props = [
		{
			"id": "hv_porcelain_switch",
			"kind": "porcelain_switch",
			"lx": 0, "lz": 0, "level": 1,
			"offset": Vector3(0.65, 1.15, -0.45),
			"label": "高压瓷瓶开关",
			"item_id": "",
		},
		{
			"id": "arc_auxiliary_emitter",
			"kind": "arc_emitter",
			"lx": 1, "lz": 1, "level": 2,
			"offset": Vector3(0.3, 1.4, 0.0),
			"label": "二阶弧光副光源",
			"item_id": "",
		},
	]
	return s


## 5. Comp_SkylightAtrium — 采光中庭 (2x2+2 = 6 cells, level 0/+1, headroom=2 atrium, natural LIGHT + prism, Tier 3)
static func _build_comp_skylight_atrium() -> RoomSpec:
	var s := RoomSpec.new()
	s.spec_id = &"Comp_SkylightAtrium"
	s.display_name = "采光中庭"
	s.archetype = &"light_atrium"
	s.stage_tier = 3
	s.weight = 8
	s.theme_color = Color(0.88, 0.82, 0.62)
	s.cells = [
		Vector3i(0, 0, 0),
		Vector3i(1, 0, 0),
		Vector3i(0, 0, 1),
		Vector3i(1, 0, 1),
		Vector3i(0, 1, -1),
		Vector3i(1, 1, -1),
	]
	s.headroom = {
		"0,0,0": 2,
		"1,0,0": 2,
		"0,0,1": 2,
		"1,0,1": 2,
		"0,1,-1": 1,
		"1,1,-1": 1,
	}
	s.vertical_links = [
		{"from": Vector3i(0, 0, 0), "to": Vector3i(0, 1, -1), "kind": "stair"},
	]
	s.ports = [
		{
			"lx": 0, "lz": 0, "level": 0, "dir": "W",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_LIGHT,
			"net_role": "prism",
		},
		{
			"lx": 1, "lz": 1, "level": 0, "dir": "E",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_LIGHT,
			"net_role": "prism",
		},
		{
			"lx": 0, "lz": 1, "level": 0, "dir": "S",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_LIGHT,
			"net_role": "pass",
		},
		{
			"lx": 1, "lz": -1, "level": 1, "dir": "N",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_LIGHT,
			"net_role": "prism",
		},
	]
	s.light_emitters = [
		{
			"lx": 0, "lz": 0, "level": 0,
			"dir": "E", "range": 6, "kind": "natural",
		},
		{
			"lx": 1, "lz": 0, "level": 0,
			"dir": "N", "range": 6, "kind": "natural",
		},
	]
	s.props = [
		{
			"id": "rotary_brass_prism",
			"kind": "brass_prism",
			"lx": 1, "lz": 0, "level": 0,
			"offset": Vector3(0.0, 1.0, 0.0),
			"label": "可旋黄铜分光棱镜",
			"item_id": "",
		},
		{
			"id": "skylight_well_frame",
			"kind": "skylight_well",
			"lx": 0, "lz": 0, "level": 0,
			"offset": Vector3(0.0, 5.8, 0.0),
			"label": "自然采光井",
			"item_id": "",
		},
	]
	return s


## 6. Comp_VirtualBridgeHall — 虚桥光锚厅 (6 cells, level +1/+2, virtual-by-default light_anchors, Tier 3)
static func _build_comp_virtual_bridge_hall() -> RoomSpec:
	var s := RoomSpec.new()
	s.spec_id = &"Comp_VirtualBridgeHall"
	s.display_name = "虚桥光锚厅"
	s.archetype = &"light_bridge"
	s.stage_tier = 3
	s.weight = 8
	s.theme_color = Color(0.54, 0.68, 0.86)
	s.cells = [
		Vector3i(-1, 1, 0),
		Vector3i(0, 2, 0),
		Vector3i(1, 2, 0),
		Vector3i(2, 2, 0),
		Vector3i(0, 2, -1),
		Vector3i(0, 2, 1),
	]
	s.headroom = {
		"-1,1,0": 2,
		"0,2,0": 1,
		"1,2,0": 1,
		"2,2,0": 1,
		"0,2,-1": 1,
		"0,2,1": 1,
	}
	s.vertical_links = [
		{"from": Vector3i(-1, 1, 0), "to": Vector3i(0, 2, 0), "kind": "stair"},
	]
	s.ports = [
		{
			"lx": -1, "lz": 0, "level": 1, "dir": "W",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL,
			"net_role": "pass",
		},
		{
			"lx": 2, "lz": 0, "level": 2, "dir": "E",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_LIGHT,
			"net_role": "sink",
		},
		{
			"lx": 0, "lz": -1, "level": 2, "dir": "N",
			"mask": RoomSpec.PORT_VISUAL | RoomSpec.PORT_LIGHT,
			"net_role": "sink",
		},
		{
			"lx": 0, "lz": 1, "level": 2, "dir": "S",
			"mask": RoomSpec.PORT_VISUAL | RoomSpec.PORT_LIGHT,
			"net_role": "sink",
		},
	]
	s.light_anchors = [
		{"lx": 0, "lz": 0, "level": 2, "virtual_by_default": true},
		{"lx": 1, "lz": 0, "level": 2, "virtual_by_default": true},
	]
	s.props = [
		{
			"id": "obs_railing_north",
			"kind": "cast_iron_railing",
			"lx": 0, "lz": -1, "level": 2,
			"offset": Vector3(0.0, 0.0, -0.85),
			"label": "铸铁观测栏杆",
			"item_id": "",
		},
		{
			"id": "obs_railing_south",
			"kind": "cast_iron_railing",
			"lx": 0, "lz": 1, "level": 2,
			"offset": Vector3(0.0, 0.0, 0.85),
			"label": "铸铁观测栏杆",
			"item_id": "",
		},
		{
			"id": "light_anchor_pylon",
			"kind": "anchor_pylon",
			"lx": 2, "lz": 0, "level": 2,
			"offset": Vector3(0.4, 0.0, -0.55),
			"label": "光锚定基柱",
			"item_id": "",
		},
	]
	return s


## 7. Comp_RailTurntable — 窄轨转盘库 (Cross 5 cells, level 0, 4-way RAIL, Tier 4 roguelike pool)
static func _build_comp_rail_turntable() -> RoomSpec:
	var s := RoomSpec.new()
	s.spec_id = &"Comp_RailTurntable"
	s.display_name = "窄轨转盘库"
	s.archetype = &"rail_turntable"
	s.stage_tier = 4
	s.weight = 9
	s.theme_color = Color(0.52, 0.44, 0.38)
	s.cells = [
		Vector3i(0, 0, 0),
		Vector3i(0, 0, -1),
		Vector3i(1, 0, 0),
		Vector3i(0, 0, 1),
		Vector3i(-1, 0, 0),
	]
	s.headroom = {
		"0,0,0": 1,
		"0,0,-1": 1,
		"1,0,0": 1,
		"0,0,1": 1,
		"-1,0,0": 1,
	}
	s.ports = [
		{
			"lx": 0, "lz": -1, "level": 0, "dir": "N",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_RAIL,
			"net_role": "pass",
		},
		{
			"lx": 1, "lz": 0, "level": 0, "dir": "E",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_RAIL,
			"net_role": "pass",
		},
		{
			"lx": 0, "lz": 1, "level": 0, "dir": "S",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_RAIL,
			"net_role": "pass",
		},
		{
			"lx": -1, "lz": 0, "level": 0, "dir": "W",
			"mask": RoomSpec.PORT_WALK | RoomSpec.PORT_VISUAL | RoomSpec.PORT_RAIL,
			"net_role": "pass",
		},
	]
	s.props = [
		{
			"id": "rail_switch_lever",
			"kind": "switch_lever",
			"lx": 0, "lz": 0, "level": 0,
			"offset": Vector3(-0.7, 0.0, -0.7),
			"label": "道岔扳手",
			"item_id": "",
		},
		{
			"id": "ballast_minecart",
			"kind": "minecart",
			"lx": 1, "lz": 0, "level": 0,
			"offset": Vector3(0.0, 0.0, 0.0),
			"label": "铸铁压重矿车",
			"item_id": "",
		},
	]
	return s

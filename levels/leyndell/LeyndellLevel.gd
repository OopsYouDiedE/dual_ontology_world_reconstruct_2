extends "res://levels/_shared/WhiteboxAcademyLevel.gd"
class_name LeyndellLevel
## Leyndell, Royal Capital (m11_00_00_00) + Subterranean Shunning-Grounds (m35_00_00_00)
## 10-zone modular whitebox level integrated with AcademyLevelBase & WhiteboxZoneLoader3D.


func _whitebox_config() -> Dictionary:
	return {
		"level_id": "leyndell_shunning_grounds_whitebox",
		"title": "罗德尔王城与弃置恶兆的地底 · 10区白盒",
		"structures_dir": "res://levels/leyndell/structures",
		"spec_path": "res://levels/leyndell/leyndell_master_spec.json",
		"default_grace_index": 0,
		"shortcuts": [
			{
				"id": "lift_divine_bridge",
				"title_zh": "城寨至神授桥配重升降机",
				"title_en": "Divine Bridge Counterweight Lift",
				"a": Vector3(-392.0, 29.14, 285.0),
				"b": Vector3(-392.0, -32.61, 285.0),
			},
			{
				"id": "well_drop_to_shunning_grounds",
				"title_zh": "王城枯井竖井（井口 ↔ 地底蓄水池）",
				"title_en": "Royal Well Shaft (Wellhead Rim <-> Cistern)",
				"a": Vector3(-191.2, -56.0, 160.0),
				"b": Vector3(-187.5, -83.55, 160.0),
			},
			{
				"id": "shortcut_gransax_wing_ramp",
				"title_zh": "古龙古兰桑克斯石翼斜道",
				"title_en": "Gransax Dragon Wing Ramp",
				"a": Vector3(-223.0, -11.94, 258.0),
				"b": Vector3(-196.0, -50.0, 196.0),
			},
			{
				"id": "shortcut_erdtree_roots_climb",
				"title_zh": "黄金树巨根攀登道",
				"title_en": "Erdtree Roots Ascent",
				"a": Vector3(-132.21, 29.91, 424.25),
				"b": Vector3(-210.0, -11.94, 278.0),
			},
			{
				"id": "lift_sanctuary_to_avenue_shortcut",
				"title_zh": "黄金树大教堂西阳台升降机",
				"title_en": "Erdtree Sanctuary Shortcut Lift",
				"a": Vector3(-156.0, 31.01, 225.0),
				"b": Vector3(-156.0, -49.9, 225.0),
			},
			{
				"id": "pipe_maze_drop_to_basin",
				"title_zh": "上层下水管道竖井 ↔ 底层积水池",
				"title_en": "Upper Sewer Pipe Hatch <-> Flooded Basin",
				"a": Vector3(-142.0, -109.95, 208.0),
				"b": Vector3(-142.0, -142.0, 212.0),
			},
			{
				"id": "catacombs_recursive_loop_shaft",
				"title_zh": "罗德尔地下墓地三层循环通道",
				"title_en": "Leyndell Catacombs 3-Tier Loop",
				"a": Vector3(-137.408, -143.745, 240.974),
				"b": Vector3(-137.408, -163.745, 240.974),
			},
			{
				"id": "lift_forsaken_depths_double_helix",
				"title_zh": "弃置恶兆地底 240m 双螺旋井中央升降机",
				"title_en": "Forsaken Depths 240m Double-Helix Lift",
				"a": Vector3(-62.0, -102.0, 158.0),
				"b": Vector3(-62.0, -279.01, 158.0),
			},
			{
				"id": "frenzied_flame_coffin_parkour_shaft",
				"title_zh": "癫火封印石棺深井（上层入口 ↔ 封印底层）",
				"title_en": "Frenzied Flame Parkour Shaft (Top Balcony <-> Proscription)",
				"a": Vector3(102.5, -298.487, 71.2),
				"b": Vector3(112.0, -408.535, 68.0),
			},
		],
	}

extends "res://levels/_shared/WhiteboxAcademyLevel.gd"
class_name StormveilLevel
## Stormveil Castle (m10_00_00_00) 10-zone modular whitebox level
## integrated with AcademyLevelBase & WhiteboxZoneLoader3D.


func _whitebox_config() -> Dictionary:
	return {
		"level_id": "stormveil_castle_whitebox_v2",
		"title": "史东薇尔城 · 10区立体白盒",
		"structures_dir": "res://levels/stormveil/structures",
		"spec_path": "res://levels/stormveil/stormveil_master_spec.json",
		"default_grace_index": 2,
		"shortcuts": [
			{
				"id": "elevator_A_liftside",
				"title_zh": "升降机旁房间 1F ↔ 2F 北翼城墙升降机",
				"title_en": "Elevator A: Liftside Chamber 1F <-> 2F North Rampart",
				"a": Vector3(-270.0, 71.57, -244.0),
				"b": Vector3(-268.0, 84.50, -240.0),
			},
			{
				"id": "elevator_B_rampart_to_grafted",
				"title_zh": "城墙塔 3F SE ↔ 接肢大厅 1F SW 升降机",
				"title_en": "Elevator B: Rampart Tower 3F SE <-> Grafted Hall 1F SW",
				"a": Vector3(-253.0, 98.46, -112.0),
				"b": Vector3(-253.0, 68.00, -112.0),
			},
			{
				"id": "elevator_C_rampart_to_crucible",
				"title_zh": "城墙塔 3F SW ↔ 坩埚骑士八角塔 1F 升降机",
				"title_en": "Elevator C: Rampart Tower 3F SW <-> Crucible Octagonal Tower 1F",
				"a": Vector3(-269.0, 98.46, -112.0),
				"b": Vector3(-269.0, 56.00, -112.0),
			},
			{
				"id": "dark_tower_ladder",
				"title_zh": "暗室塔楼长梯",
				"title_en": "Dark Tower Long Ladder",
				"a": Vector3(-236.0, 48.0, -44.0),
				"b": Vector3(-236.0, 68.0, -44.0),
			},
			{
				"id": "claw_watchtower_ladder",
				"title_zh": "爪护符瞭望塔长梯",
				"title_en": "Claw Talisman Watchtower Ladder",
				"a": Vector3(-228.0, 93.5, -124.25),
				"b": Vector3(-228.0, 106.5, -122.0),
			},
			{
				"id": "tree_spirit_depths_ladder",
				"title_zh": "腐烂树灵地底 ↔ 2F 罗杰尔教堂长梯",
				"title_en": "Underground Tree Spirit <-> 2F Rogier Chapel Ladder",
				"a": Vector3(-206.0, 32.0, -151.0),
				"b": Vector3(-206.0, 78.0, -151.0),
			},
		],
	}

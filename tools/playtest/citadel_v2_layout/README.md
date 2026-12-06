# tools/playtest/citadel_v2_layout/ · 城堡 V2 布局与换位舱工具

- 放：流送布局的开发与验收脚本——`citadel_v2_layout_audit.gd`（分区碰撞体穿插审计）、`citadel_v2_footprint.gd`（分区真实足迹）、`citadel_v2_booth_search.gd`（物理查询找换位舱空位）、`citadel_v2_swap_check.gd`（真人走入每个舱验证换位）、`citadel_v2_slices.gd`（分区俯视切片）、`citadel_v2_wallprobe.gd`（墙体探测）。
- 不放：评测机器人与批跑（在上一级 `citadel_v2_run.gd`、`citadel_v2_batch.py`）。
- 运行：`godot --headless --fixed-fps 60 --path . -s res://tools/playtest/citadel_v2_layout/<脚本>`。

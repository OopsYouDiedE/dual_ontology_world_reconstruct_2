# levels/leyndell/ · 罗德尔王城与弃置恶兆的地底 ArchBuilder 关卡

- 放：`LeyndellLevel.gd`（继承 `WhiteboxAcademyLevel` / `AcademyLevelBase`）、`leyndell.tscn`、主规格 `leyndell_master_spec.json` 与 `structures/zone_01..10.tscn`（10 个独立可编辑 `LevelStructure3D` 结构场景）。
- 不放：通用构件脚本（放 `world/structure/` 与 `world/building/`）、测试（放 `tests/levels/`）。
- 入口：运行 `res://levels/leyndell/leyndell.tscn`（或直接打开 `structures/zone_XX.tscn` 在 2D/3D ArchBuilder 视口编辑、`F6` 单独预览）；数字键 `1-9, 0, F5-F8` 传送赐福点，`E` 使用捷径/升降机，`F` 切换飞行巡检，`F2` 打开设计蓝图检视器。

# levels/chapter1/ · 第一章

- 放：第一章房间关卡类，如 `Chapter1R01Level.gd`（R-01 参考房间，严格基于 `AcademyLevelBase` 与 `define_level_manifest()`）。
- 不放：测试与通用构件。清单设计稿见 `docs/design/manifests/`。

- `wake_room.tscn`：首次值夜入口，ArchBuilder 休息室、G-01 值夜廊、G-01S 旁通走廊、G-02 无风储藏间与 G-03 双层锁闸室。其 `Level` 节点使用 `WakeRoomLevel.gd`，通过统一清单声明交互、触发与霍铎状态迁移（共享守则、慌乱失准与喊停）。
- `chapter1_north_wing.tscn`：第一章正式北翼关卡（`N-01` → `N-02` → `N-03`），由 `build_north_wing.gd` 通过 ArchBuilder 与 `AcademyFurnitureCatalog` 生成，挂载 `Chapter1NorthWingLevel.gd`（继承 `AcademyLevelBase`），作为公共大厅北门默认出征目标。
- G-01 碰头与两条指挥路线见 `docs/design/wake-room-first-duty.md`；完整入厅与北翼出征从 `res://app/Run.tscn` 测试。

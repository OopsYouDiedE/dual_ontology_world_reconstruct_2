# levels/chapter1/ · 第一章

- 放：第一章房间关卡类，如 `Chapter1R01Level.gd`（R-01 参考房间，严格基于 `AcademyLevelBase` 与 `define_level_manifest()`）。
- 不放：测试与通用构件。清单设计稿见 `docs/design/manifests/`。

- `wake_room.tscn`：首次值夜入口，ArchBuilder 休息室、文具过道与值夜廊。其 `Level` 节点使用 `WakeRoomLevel.gd`，通过统一清单声明交互、触发与霍铎的走位。
- G-01 碰头与两条指挥路线见 `docs/design/wake-room-first-duty.md`；完整入厅从 `res://app/Run.tscn` 测试。

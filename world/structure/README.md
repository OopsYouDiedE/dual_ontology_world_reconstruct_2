# world/structure/ · 结构件与触发

- 放：关卡结构的可编辑节点：根 `LevelStructure3D.gd`、构件基类 `StructurePiece3D.gd`（墙、拱、柱、组合件）、锚点 / 触发 / 移动件 / 灯 / 机关插槽 `StageSocket3D.gd`，以及触发动作 `actions/`。
- 不放：关卡专属逻辑。ArchBuilder（`addons/archbuilder/`）编辑这些节点。测试：`tests/world/structure_update_test.gd`。

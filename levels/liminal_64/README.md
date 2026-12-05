# levels/liminal_64

1900 阈限世界 64 套终选建筑结构（`F01–F64`）的独立 `LevelStructure3D` / `ArchBuilder` 实现目录。

- `LiminalPort3D.gd`：3D 开放截面与四总线（`WaterBus` / `PressureBus` / `ClockPulse` / `OpticPulse`）拼接端口标记节点。
- `LiminalStructure3D.gd`：继承 `LevelStructure3D` 的公共建筑结构基类，提供 4m 模数地板、厚墙、斜坡/楼梯、柱/拱、确定性机械 `LevelMover3D`、总线端口与灯光构建辅助方法。
- `batch_01/` .. `batch_08/`：按每批 8 套结构分目录存放 `F01–F64` 的独立脚本（`FxxStructure3D.gd`）与打包场景（`fxx_structure.tscn`），满足单目录 ≤ 25 文件契约。
- `liminal_64_blueprints.json` & `build_64_liminal_world.gd`：64 套结构排布蓝图与无头批量构建/拼接总世界入口脚本。
- `pack_structure.gd`：单脚本无头打包辅助工具（供批量验证与场景生成使用）。

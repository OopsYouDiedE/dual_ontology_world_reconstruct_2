# tools/whitebox/ · 白盒关卡 Blender 构建工具

- 放：共享白盒几何工具 `whitebox_kit.py`，以及 `leyndell/`、`stormveil/` 分区建筑生成、合批与蓝图导出脚本。
- 不放：运行时代码或断言测试（测试放 `tests/levels/`）。
- 输出规范：GLB 导出到 `assets/architecture/<series>/`，临时 `.blend`、清单与截图输出到 `.runtime/whitebox/<series>/`。

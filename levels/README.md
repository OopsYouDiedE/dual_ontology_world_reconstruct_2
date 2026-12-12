# levels/ · 关卡内容

- 放：实际场景与试验舞台内容：
  - `levels/sandbox/`：单机制、交互与光照/控制器试验场（如 `test_controller_showcase/`、`test_wake_light_anchor/` 及辅助搭建工具 `ObservationBuildKit.gd`）。
  - `levels/_shared/`：多场景复用的公共建筑与舞台构建脚本（如 `MonolithicStairBuilder.gd`）。
- 不放：自动化测试脚本（`tests/`）、通用构件库（`world/`）及独立交互道具预制体（`interactables/`）。
- 新增正式关卡需继承 `AcademyLevelBase` 并通过 `define_level_manifest()` 声明，提测前运行 `tests/architecture/validate_level_pipeline.gd`。

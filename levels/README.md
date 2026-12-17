# levels/ · 关卡内容

本目录按“技术试验场 / 互联城区 / 公共构建器”组织，详细搭建流程见 [工程与内容工作流手册](../docs/WORKFLOW.md)（SOP-3），度量红线见 [关卡度量与空间设计圣经](../docs/design/level_design_metrics_and_campaign_bible.md)。

## 目录职责

- **`levels/sandbox/`**：综合交互演示厅与各专项技术试验场（`test_controller_showcase/`、`test_print_inspection/`、`test_street_print/` 及综合交互演示厅，均支持 F6 独立运行）。
- **正式关卡通用契约**：所有正式关卡统一使用全小写 ASCII 命名，根节点继承 `AcademyLevelBase` 并覆写 `define_level_manifest()` 与 `_on_level_action()`；壳体由 `LevelStructure3D` 与 `ArchBuilder` 组件实存至 `.tscn`，严守度量真空禁区与防软锁规则。
- **`levels/_shared/`**：跨关卡复用的公共建筑与舞台构建脚本（如 `MonolithicStairBuilder.gd`）。

## 边界与验收

- **不放**：自动化回归脚本（放 `tests/`，交互物单测放 `tests/interactables/`）、通用建筑构件库（放 `world/`）及独立可复用交互道具预制体（放 `interactables/`）。
- **提测门禁**：新增或修改关卡后，运行统一门禁 `python3 tools/repo/run_all_checks.py`（包含 `tests/architecture/validate_level_pipeline.gd` 与 `addons/path_guard/check.gd`）。

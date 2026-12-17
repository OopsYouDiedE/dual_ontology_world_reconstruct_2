# 东方梦华录 · 東方夢華録 · East of Babel

Godot 4.8（Forward+，GDScript）白模交互框架、角色工程与立体解谜空间开发仓库。

## 核心文档导航

- **工程与内容工作流 SOP**：[docs/WORKFLOW.md](docs/WORKFLOW.md)（环境搭建、`run_all_checks.py` 单命令门禁、六大管线 SOP）
- **关卡度量与空间设计圣经**：[docs/design/level_design_metrics_and_campaign_bible.md](docs/design/level_design_metrics_and_campaign_bible.md)（3C 度量红线、无文字教学与长解谜空间标准）
- **仓库地图与硬契约**：[AGENTS.md](AGENTS.md) ｜ [关卡目录说明](levels/README.md) ｜ [交互物体制作规则](interactables/AGENTS.md)
- **角色与服装工程**：[tools/character_fit/README.md](tools/character_fit/README.md)
- **首发语言与宣传视频发布约定**：[docs/trailer/release.md](docs/trailer/release.md)

## 项目结构概览

- **技术试验场与公共构建器**：`levels/sandbox/` 承载控制器、综合交互演示厅与印刷检验试验场；`levels/_shared/` 提供跨区域公共构建脚本。
- **核心玩法与 9×9 房间拼图**：主角控制器与 3C 手感（`gameplay/player/`）、9×9 多联骨牌房间拼图系统（`gameplay/room_puzzle/`、`world/structure/RoomPuzzleBoard3D.gd`、`world/structure/rogue/`、`addons/room_puzzle_board/`）及可复用交互道具库（`interactables/`）。
- **运行时框架与报刊体系**：空间背包、辐射菜单 HUD、声明式关卡底座 `AcademyLevelBase` 与 53 刊权威架构（`framework/inventory/`、`framework/ui/`、`framework/level/`、`framework/documents/`）。
- **编辑器插件与自动化测试**：`addons/`（`archbuilder`、`editor_layout_manager`、`path_guard`、`room_puzzle_board`）与 `tests/`（含 `tests/interactables/`、`tests/gameplay/`、`tests/framework/`、`tests/architecture/`、`tests/repo/` 等）。

## 快速验证（Single-Command QA Gate）

在仓库根目录执行单一命令即可运行资源导入、断链审计、架构与目录契约检查、报刊 SSOT 校验及全量无头回归测试：

```bash
# 安装本地 pre-commit hook（首次克隆执行一次）
python3 tools/repo/install_hooks.py

# 完整 QA 门禁
python3 tools/repo/run_all_checks.py

# 快速增量校验
python3 tools/repo/run_all_checks.py --changed --fast
```

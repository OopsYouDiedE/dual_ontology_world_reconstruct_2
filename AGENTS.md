# Repository Map — 东方梦华录 · 東方夢華録 · East of Babel

Godot 4.8 (Forward+, GDScript) 白模、交互机制与立体解谜空间制作仓库。  
完整工程与内容 SOP 见 [docs/WORKFLOW.md](docs/WORKFLOW.md)；关卡度量与空间设计圣经见 [docs/design/level_design_metrics_and_campaign_bible.md](docs/design/level_design_metrics_and_campaign_bible.md)。

## Stage Completion & Git Sync
- At the end of every work stage, including documentation and audits, verify with `python3 tools/repo/run_all_checks.py` and sync with GitHub. Commit only the completed stage's changes; preserve unrelated or unfinished work, including staged changes.
- Pull the current branch's upstream with `git pull --ff-only`, then push completed commits to the same branch. For a new branch, fetch `origin`, check for an existing remote branch of the same name, and pull from it if present; otherwise verify base branch updates before `git push -u origin HEAD`.
- Confirm the remote branch tip matches local `HEAD` and report branch, commit, and sync status. Never force-push as part of routine sync.

## Hard Engineering Contracts
1. **桌面指针安全**：自动化验收优先无头运行。任何图形窗口测试或录屏脚本**必须在 `--` 后传 `--no-mouse-capture`**。手动 F6 试玩默认捕获鼠标。
2. **安全文件迁移**：严禁手工 `mv` 受控资源或脚本。在编辑器内使用 FileSystem 面板（启用 `path_guard`），或关闭编辑器后用无头 `addons/path_guard/move.gd`（先 `--preview` 预览）。
3. **交互物体规范**：遵循 [interactables/AGENTS.md](interactables/AGENTS.md)（独占全小写目录、`InteractablePropBase.gd`、正式 `.tscn`、可 F6 直跑的 `test_<目录名>.tscn` 继承 `InteractableTest.gd`，无头回归归口 `tests/interactables/` 与 `tests/gameplay/interactable_library_test.gd`）。
4. **报刊 SSOT 契约**：`framework/documents/EmpireSystemSchema.gd`（53 刊：`NP-01..NP-52` + `SP-01`）为唯一权威源；严禁架空词渗入 `docs/knowledge_base/`，严禁已废止年号。
5. **宣传视频交付要求**：严格按 [视频发布约定](docs/trailer/release.md) 执行。读报视频满幅呈现、正文不叠加导读/页脚/角标/边框；末两秒直接在原镜头上居中淡入两行「东方梦华录」（ShopBrush）/「EAST OF BABEL」（StationRoman），密集报文先用 0.5 秒深青半透明遮罩压暗原镜头并改米金色配底部「架空世界独立游戏 · 开发中」；禁止换背景、切片尾卡或加底板，导出后对照末两秒前后帧确认连续性。

## Directory Layout (Contract: [layout.toml](layout.toml))
- `levels/`: 幻梦之城互联长解谜地区、技术试验场 `levels/sandbox/`（`test_controller_showcase`、`test_print_inspection`、`test_street_print` 及综合交互演示厅）与跨关卡公共构建器 `levels/_shared/`。详见 [levels/README.md](levels/README.md)。
- `gameplay/`: 主角控制器（`player/`）、白模骨架加载器（`crossing/`）与 9×9 房间拼图控制器（`room_puzzle/`）。
- `interactables/`: 可复用交互道具（`furniture/`、`lighting/`、`mechanisms/`、`pickups/`、`props/`）与 `InteractablePropBase.gd`。
- `framework/`: 核心运行时模块（`audio/`、`documents/`、`input/`、`interaction/`、`inventory/`、`level/`、`minigames/`、`rendering/`、`rules/`、`ui/`）。
- `world/`: 建筑构件与 3D 拼图盘（`structure/`、`structure/rogue/`）、程序化建筑配方（`building/`）与家具目录（`furniture/`）。
- `addons/`: 编辑器插件（`archbuilder`、`editor_layout_manager`、`path_guard`、`room_puzzle_board`）。
- `assets/`: 角色模型与动画、字体与通用美术资产。
- `docs/`: 工程手册（`WORKFLOW.md`）、设计文档（`design/`）、真实史料参考（`knowledge_base/`）、53 刊档案（`newspaper/`）、世界观（`worldbuilding_eastern_empire_v2/`）、渲染（`rendering/`）与宣发约定（`trailer/`）。
- `mcp/game/`: 运行时自动化桥接服务。
- `tests/`: 自动化测试套件（`addons/`、`architecture/`、`e2e/`、`framework/`、`gameplay/`、`interactables/`、`repo/`、`world/`）。
- `tools/`: 维护与生产管线（`repo/`、`inspect/`、`playtest/`、`capture/`、`character_fit/`、`press/`、`publish/`）。

## Single-Command Verification Gate
- **安装 Git Hook（每克隆一次）**：`python3 tools/repo/install_hooks.py`
- **全量 QA 门禁（默认 / CI）**：`python3 tools/repo/run_all_checks.py`
- **快速增量校验（高频开发）**：`python3 tools/repo/run_all_checks.py --changed --fast`
- **常用单项命令**：
  - 资源导入：`godot --headless --path . --import`
  - 断链校验：`godot --headless --path . -s res://addons/path_guard/check.gd`
  - 架构与目录审计：`godot --headless --path . -s res://tools/repo/architecture_audit.gd`
  - 报刊 SSOT 校验：`python3 -X utf8 tests/repo/ssot_lint.py`

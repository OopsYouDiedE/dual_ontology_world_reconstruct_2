# 仓库维护说明

- 仅在本仓库工作。交付使用 `main`；完成检查后提交、推送。临时输出放 `.runtime/`。
- 首次值夜从休息室醒来，收齐装备后与霍铎汇合并进入公共大厅；营地、折返闸和天文台的位置与机制固定。种子决定沿途房牌与可选连线，玩家可见文字以英文为测试基准。
- 建筑工具使用项目原有的 ArchBuilder；营地自主决策由项目自研，出征由队长指挥。
- Godot 使用 4.7.2 .NET / .NET 8、Forward+、SDFGI 与原分辨率三渲二 Toon。美术以《蓝图王子》为主、《巴别塔圣歌》补充建筑色面，房间连接与事件节奏参考《邪恶冥刻》。正式人形统一写实 6.5 头身，走同一加载管线（见 docs/production/）；室内氛围与时间光分开，只有外窗引入时间光。通过项目游戏 MCP 操作和检查真实画面；无头模式用于逻辑检查。
- `goal.md` 的运行窗口只在用户明确授权时修改。当前入口、运行和测试见 README。
- 项目生图首选 `image-2.6-sunburst`（已验证供应商的请求模型 ID：`gpt-image-2.6-sunburst`，`quality=high`）。使用项目已配置的专用生图接口，勿走当前会话接口或 `/v1/responses`。带参考图的编辑走供应商的 `/v1/images/edits`，调用方式见 [热厨生图记录](docs/design/kitchen-paintover/README.md#本机已验证的生图路径)。若专用接口未配置或无法确认，先向用户确认，再发起调用。
- 全关卡统一构建流水线、操作、渲染、台词与队友交互铁律：所有现有关卡与未来新增关卡必须经 `AcademyLevelRuntime.install()` 接入、渲染经 `AcademyLevelPipeline.bootstrap_viewport()`，场景可选物品用 `AcademyInteractable` / 交互描述数据与 UI 解耦，`tests/architecture/architecture_unity_test.gd` 的架构审计必须通过；统一走 `AcademyLevelPipeline`（`AcademyStage` 渲染/相机 + `AcademyUnifiedInput` 无冲突键位 + `DualModeInteractionHud` 双模三态交互 + `UnifiedDialoguePresenter` 底部字幕与共振峰语音；队友与物体共用同一套交互：每名队友挂 `TeammateInteractable`，他当下能执行的命令就是这一组热点，Q 只负责把最近的队友叫到 HUD 上），仅通过显式 `level_capabilities` 声明关卡特例（如大厅 `allow_jump = false`），详见 `docs/design/unified-level-ui-and-render-contract.md`。
- 家具与器物资产铁律：第一章与主线及未来所有关卡统一通过 `world/furniture/AcademyFurnitureCatalog.gd` 加载家具并执行分部件 PBR 材质精修（胡桃木清漆 / 陈年橡木 / 拉丝黄铜 / 锻铁 / 亚麻 / 毛呢 / 蜂蜡），禁止在单关卡内绕过统一家具库或平涂覆盖整件家具。
- 不可绕过的新关卡声明式管线铁律：所有未来新增关卡必须 `extends AcademyLevelBase` 并通过 `define_level_manifest()` 声明 `objects / interactables / triggers / dialogues / ai_routes`，自动通过 `AcademyLevelAudit`（认知防火墙 + 统一家具库 + AI 前摇 ≥3.0s 硬校验）并支持 `F2` 实机蓝图与 3D AI 路线可视化；提测前必须运行 `tests/architecture/validate_level_pipeline.gd`。

## 目录与放置

目录结构契约写在仓库根 [`layout.toml`](layout.toml)（允许的顶层目录、分层依赖、单目录文件数上限、禁止项、README 要求），由架构审计 `layout.*` 规则执行；完整规范见 [项目结构与放置规范](docs/production/project-structure.html)。每个顶层与第二层目录都有一份简短 README。

| 目录 | 放什么 |
|---|---|
| `app/` | 主场景 `Run.tscn` 与 C# 桥（csproj 只编译 `app/**/*.cs`） |
| `gameplay/` | 玩法系统：`player/ crossing/ camp/ crew/ room_view/ rulebook/`（规则书）`screenplay/`（剧本） |
| `levels/` | 关卡内容：`chapter1/` 关卡类、`expedition_01/`、`_shared/{structures,stages}/` 共享房间结构与种子机关、`sandbox/` 试验关卡 |
| `world/` | 可复用构件：`structure/ environment/ instruments/ actors/ hall/{gothic,props,atmosphere}/ props/ furniture/ building/`（ArchBuilder 配方与展厅） |
| `framework/` | 统一管线：`level/ ui/ interaction/ rendering/ environment/ rules/ story/ audio/` |
| `tests/` | 全部断言型测试，按被测层分：`architecture/ framework/ world/ gameplay/ levels/{hall,expedition}/ addons/ repo/ e2e/ fixtures/` |
| `tools/` | 非测试脚本：`inspect/ capture/ character_pipeline/ expedition/ playtest/ repo/`（含 git hook） |
| `core/` `assets/` `addons/` `mcp/` `docs/` | 纯 C# 逻辑 / 原始美术 / 编辑器插件（`archbuilder/ path_guard/ story_director/`）/ 游戏 MCP / 文档 |

- 依赖只能向左：`framework ← world ← gameplay ⇄ levels ← app`；运行时代码不引用 `tests/ tools/ mcp/`。由架构审计 `layout.*` 规则检查，新增例外须登记在 `layout.toml`（或审计规则的 `allow`）并写明原因。
- 单目录直接放的文件不超过 25 个（`.uid` / `.import` 不计）；`*_test.gd` 只放 `tests/`；不提交 `__pycache__`、`*.pyc` 与空目录；新增顶层或第二层目录时同时写 README。
- 移动或改名文件、目录必须用 `addons/path_guard`（编辑器 FileSystem 拖动，或无头 `addons/path_guard/move.gd`），不要手工 `git mv`；提交前 `addons/path_guard/check.gd` 必须通过。`python tools/repo/install_hooks.py` 安装的 pre-commit 会依次跑 `check.gd` 与架构审计。
- 跨目录一律用 `res://` 绝对路径，同目录可写文件名；`.uid` / `.import` 随本体一起提交和移动。
- 命名：目录与内容场景 snake_case，类脚本 PascalCase（3D 节点加 `3D`），新测试 `*_test.gd`。

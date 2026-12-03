# 沉睡学院 · The Sleeping Academy

规则怪谈肉鸽。首次值夜从休息室醒来，收齐桌面装备，跟霍铎进入公共大厅。之后在固定大地图上选路，用途中带走的物资解机关，最后到同一座天文台敲响晨钟。

**[现役制作文档](docs/production/README.md)** · [路线与事件](docs/production/gameplay.md) · [单房与楼层布局](docs/production/layout.md) · [三渲二美术](docs/production/art.md) · [写实 6.5 头身人物](docs/production/characters.md) · [运行与测试](docs/production/verification.md)

## 开始游戏

主场景：[app/Run.tscn](app/Run.tscn)。开场路线与触发见[值夜休息室设计](docs/design/wake-room-opening.md)。已有首次出征完成存档的玩家延续大厅流程。准备好 Godot 4.7.2 .NET 与 .NET 8 后，在仓库根运行：

```powershell
dotnet build DualOntologyWorldReconstruct2.csproj
& .runtime/godot/4.7.2/Godot_v4.7.2-stable_mono_win64.exe --path . -- --run-seed=1
```

WASD 移动，鼠标转动视角（释放后可点击画面重新捕获），E 操作或过门，Tab 查手册，Esc 放下文件。可以独行或在大厅先招募居民。看路线图选西边的毛毡或东边的棘轮；到折返闸后可继续，也可回营休整一次，再从原处出发。

## 开发入口

- **[项目结构与放置规范](docs/production/project-structure.html)**：各目录放什么、分层依赖方向、命名与路径约定。目录结构契约写在仓库根 [`layout.toml`](layout.toml)，由架构审计 `layout.*` 规则检查；每个顶层与第二层目录都有简短 README。
- **提交前检查**：`python tools/repo/install_hooks.py` 一次性把 git hook 指向 `tools/repo/hooks/`，之后每次提交自动跑 `addons/path_guard/check.gd` 与架构审计（`tools/repo/architecture_audit.gd`），找不到 Godot 时只提示并跳过；见 [tools/repo/README.md](tools/repo/README.md)。
- **[工具图解](docs/production/tools-guide.md)**：ArchBuilder、组件库（物品属性与交互配置）、F2 蓝图检视器、`inspect_level.py`，附实机截图。
- **平面图导出**：`tools/inspect/archbuilder_dump.gd` 把关卡平面（构件轮廓、环境场、AI 路线、触发器、锚点、交互物）导成 JSON 与 SVG，AI 和脚本与 2D 标签用同一份数据；用法见[工具图解 §8](docs/production/tools-guide.md#8-平面图导出ai-与脚本看到的关卡平面)，测试 `tests/addons/structure_dump_test.gd`。
- **剧情**：所有台词出自同一份脚本 [`gameplay/screenplay/AcademyStoryScript.gd`](gameplay/screenplay/AcademyStoryScript.gd)（场景、物体变量、触发、时钟都在里面声明，`framework/story/` 编译与裁决）；编辑器右下「剧情」Dock 按当前场景、时间与变量筛出此刻能播的台词，运行中可跟随游戏实时状态。开局剧本与对照见 [docs/design/opening-0338-story.md](docs/design/opening-0338-story.md)，测试 `tests/framework/story_script_test.gd`、`tests/levels/hall/hall_story_test.gd`。
- **自动试玩录像**：`python tools/playtest/record_hall.py` 让五种玩法的“人”用真实鼠标键盘玩开场，录成带触发面板的 MP4 和逐条时间线，供人工或 Gemini 检查台词触发方式；`python tools/playtest/hall_batch.py run` 则无头批量跑几百局有习惯变化的试玩，统计触发规则、台词时间与顺序、人物认知变化和路线，汇总成一份 HTML 报告，并为每种人格自动录一段代表局 MP4；`python tools/playtest/hall_batch.py play` 记录真人试玩，并入同一份报告对比；见 [tools/playtest/README.md](tools/playtest/README.md)。
- 建筑工具：Godot 原生插件 ArchBuilder（`addons/archbuilder/`）。[参数与生成代码](world/building/production/README.zh-CN.md)按线控结构、规则构件、复合装配分类。
- **移动文件或目录**：用 [path_guard](addons/path_guard/README.md)（编辑器拖放时自动补改引用；无头时用 `addons/path_guard/move.gd`），它会改对全仓的 `res://`、根相对路径、Markdown 链接和相对 preload。`addons/path_guard/check.gd` 检查断链，测试 `tests/addons/path_guard_test.gd`。
- 设计参考：《蓝图王子》主导第一人称三渲二，《巴别塔圣歌》补充建筑色面与高差导向；《邪恶冥刻》主导分支连接与事件节奏。[视频帧与出处](docs/research/expedition/README.md)供同机位比对。
- [项目 MCP](mcp/game/README.md)从正式入口操作实机。实验场景独立启动；正式玩法和美术以制作文档为准。

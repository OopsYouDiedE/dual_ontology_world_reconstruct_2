# 《东方梦华录 · 東方夢華録 · East of Babel》工程与内容工作流手册

> **适用仓库**：`dual_ontology_world_reconstruct_2`（Godot 4.8 Forward+ / GDScript）  
> **基准日期**：2026-12-17  
> **配套圣经**：[关卡度量与空间设计圣经](design/level_design_metrics_and_campaign_bible.md) ｜ [交互物体制作规则](../interactables/AGENTS.md) ｜ [宣传视频发布约定](trailer/release.md) ｜ [角色拟合工程说明](../tools/character_fit/README.md)

本手册是全仓唯一的工程与内容标准作业程序（SOP），涵盖环境搭建、单一命令 QA 门禁、六大核心管线与产物磁盘治理。

## 一、环境搭建与一次性初始化

### 1.1 核心工具链版本基线

| 工具 | 基线版本 | 用途与说明 |
| :--- | :--- | :--- |
| **Godot Engine** | **4.8 Mono（Forward+）** | 引擎运行、场景编辑、无头验证与资源导入（项目代码为纯 GDScript，兼容 Mono 控制台版） |
| **.NET Runtime / `DOTNET_ROOT`** | `.NET 8+` | Linux/WSL 下运行 Godot 4.8 Mono 控制台版时需正确设置 `DOTNET_ROOT`，避免启动阶段反复寻找 `hostfxr` |
| **Blender** | **5.3.1** | 角色素体校准、衣层间隙修整、母版缝线校验与预渲染镜头 |
| **Python** | **3.11+** | 统一 QA 门禁、报刊排版与 SSOT 校验、磁盘产物保留治理、关卡检查与角色裁片导出（所有命令建议附 `-X utf8`） |
| **Node.js** | **20+ / 26** | 角色试衣网格导出、Playwright 图文对照打印、多平台宣传投稿台（`tools/publish/`） |
| **FFmpeg** | 任意稳定版 | 角色换装样片与宣传片成片合成 |

### 1.2 Godot 4.8 与 `DOTNET_ROOT` 配置

在 Linux / WSL 环境下建议在 shell 初始化文件中配置：

```bash
export DOTNET_ROOT="$HOME/.dotnet"
export PATH="$DOTNET_ROOT:$PATH"
export GODOT_BIN="/home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux.x86_64"
```

仓库内自动化脚本统一按以下优先级解析 Godot 4.8 可执行文件（并校验版本号以 `4.8.` 开头）：

1. 命令行显式参数 `--godot <path>`
2. 环境变量 `GODOT` → `GODOT_BIN` → `DV_GODOT`
3. 仓库本地 `.runtime/godot/4.8/`（按操作系统区分 Windows `*_console.exe` 与 Linux `*_linux.x86_64`）
4. 主克隆目录 `.runtime/godot/4.8/`（兼容 `git worktree`）
5. Linux 开发者约定路径 `/home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux.x86_64`
6. 系统 `PATH` 中的 `godot` / `godot4`

### 1.3 克隆后一次性初始化

1. **安装本地 Git Hook**：
   ```bash
   python3 tools/repo/install_hooks.py
   ```
2. **首次无头导入资源**（确保 `.godot/imported/` 完整，防止后续无头测试因字体或资源未导入而挂起）：
   ```bash
   "$GODOT_BIN" --headless --path . --import
   ```
3. **启用编辑器插件**：打开 Godot 4.8 编辑器后，确认 `addons/archbuilder`、`addons/editor_layout_manager`、`addons/path_guard` 与 `addons/room_puzzle_board` 处于启用状态。

---

## 二、单一命令 QA 门禁（`run_all_checks.py`）

全仓验证统一收口至 `python3 tools/repo/run_all_checks.py`（零外部 Python 依赖，跨 Windows / Linux / WSL 通用）。

### 2.1 常用运行模式

```bash
# 完整 QA 门禁（提交前 / CI 默认：Import + 静态审计 + Python/Node 校验 + 全量无头 Godot 测试）
python3 -X utf8 tools/repo/run_all_checks.py

# 快速模式（高频迭代 / pre-commit：跳过重型交互压测）
python3 -X utf8 tools/repo/run_all_checks.py --fast

# 增量变更模式（仅跑当前改动相关套件）
python3 -X utf8 tools/repo/run_all_checks.py --changed --fast

# 按套件精确执行（逗号分隔）
python3 -X utf8 tools/repo/run_all_checks.py --suite import,static,repo,addons,architecture,framework,world,gameplay,publish

# 严格模式（将 known_missing、Godot WARNING 或缺失可选依赖均判为失败）
python3 -X utf8 tools/repo/run_all_checks.py --strict

# 导出机器可读 JSON 报告
python3 -X utf8 tools/repo/run_all_checks.py --json .runtime/ci/last_check.json
```

### 2.2 六阶段验证流水线

| 阶段 | Suite 名 | 核心检查内容 | 失败判定 |
| :--- | :--- | :--- | :--- |
| **Stage 0** | `import` | `godot --headless --path . --import` | 退出码非 0，或 stderr 出现 `Parse Error` / `Failed loading resource` 时即刻中止后续 Godot 测试 |
| **Stage 1** | `static` | `addons/path_guard/check.gd`（断链审计，`missing=0`）与 `tools/repo/architecture_audit.gd`（`layout.toml` 契约与管线规范） | 任一失败即标 `FAIL` |
| **Stage 2** | `repo` | `tests/repo/ssot_lint.py`、`press_plan_test.py`、`press_typeset_test.py`、`artifacts_retention_test.py` | 任一退出码非 0 即 `FAIL` |
| **Stage 3** | `godot-core` | 无头执行 `tests/architecture/`、`tests/addons/`、`tests/framework/`、`tests/world/` | 非 0 退出、超时，或输出命中 `SCRIPT ERROR:` / `SHADER ERROR:` / `Failed to instantiate an autoload` |
| **Stage 4** | `gameplay` | 无头执行 `tests/gameplay/` 与 `tests/interactables/` 下的 `*_test.gd`（自动跳过 `*_fixture.gd` 基类） | 同 Stage 3；交互物体库测试额外校验 `0 failures` |
| **Stage 5** | `publish` | 若本机具备 Node 环境：`tools/publish/run.mjs --check`、`test.mjs`、`overseas.test.mjs` | 退出码非 0 即 `FAIL`（无 Node 时默认 `SKIP`，`--strict` 下判 `FAIL`） |

### 2.3 测试编写与桌面指针安全硬契约

- **桌面指针安全**：自动化验收优先无头运行；任何带图形窗口的测试或录屏脚本，**必须在 Godot `--` 分隔符后传入 `--no-mouse-capture`**（无头测试一并传 `--fixed-fps 60 -- --no-mouse-capture --no-rule-save`）。手动 F6 试玩默认捕获鼠标，Esc / `` ` `` 释放，单击或 F1 恢复。
- **命名契约**：所有可执行无头测试统一以 `*_test.gd` 或 `*_test.py` 命名；测试夹具基类统一以 `*_fixture.gd` 命名（如 `tests/gameplay/gallery_fixture.gd`）。
- **无害日志区分**：退出时的 `ObjectDB instances were leaked` 提示属于引擎已知退出清理噪声，不代表逻辑失败；任何 `Parse Error`、`SCRIPT ERROR` 或断言失败均为真实阻断。
- **导出安全禁令**：严禁在运行时业务逻辑中使用 `DirAccess` 扫描 `res://` 加载关卡、报刊或道具（导出 `.pck` 后资源将转为 `.remap`）；必须使用显式资源清单 `.tres` 或静态注册表。

---

## 三、六大核心管线标准作业程序（SOP）

### SOP-1：安全文件与目录迁移（`MovePlanner.gd` & `layout.toml`）

**适用场景**：任何受控脚本、场景、资源或文档的重命名、跨目录移动与目录重构。**严禁**手工 `mv` 或在操作系统文件管理器直接拖拽含 `res://` 引用的文件。

1. **遵循 `layout.toml` 顶层目录契约**：
   - 仓库根下仅允许 [layout.toml](../layout.toml) 中 `[roots].allowed` 声明的顶层目录（`addons`、`assets`、`docs`、`framework`、`gameplay`、`interactables`、`levels`、`mcp`、`tests`、`tools`、`world`）。
   - 严禁提交 `[forbidden].patterns` 所列临时产物（`__pycache__`、`*.pyc`、`.DS_Store`、`Thumbs.db`），可复现构建物一律写入 `artifacts/`，本地缓存写入 `.runtime/`。
2. **选择迁移入口**：
   - 编辑器已打开且仅移动少量资源：确认 `path_guard` 插件已启用，先保存全部未保存场景，再使用 Godot FileSystem 面板移动。
   - 批量重组、跨目录迁移、路径互换或含 `.glb` 提取贴图：**关闭 Godot 编辑器**，使用无头 `addons/path_guard/move.gd`（底层由 `MovePlanner.gd` 与 `PathRewriter.gd` 驱动）。
3. **先预览（`--preview`），再执行**：
   ```bash
   # 单对迁移预览
   "$GODOT_BIN" --headless --path . --script res://addons/path_guard/move.gd -- <old_path> <new_path_or_dir/> --preview

   # 批量映射预览（.runtime/moves.json 格式为 {"old/a.gd": "new/a.gd"}）
   "$GODOT_BIN" --headless --path . --script res://addons/path_guard/move.gd -- --map .runtime/moves.json --preview
   ```
   人工核对输出的引用改写清单、动态目录前缀警告及 Python `Path(__file__).parents[N]` 深度提示，确认无误后去掉 `--preview` 执行（高风险迁移附 `--strict`）。
4. **退出码判读与收尾验证**：
   - `0` 成功；`1` 产生新断链；`2` 参数或路径冲突（未改盘）；`3` `--strict` 警告拦截；`4` 写入失败；`5` 自动 `--import` 失败。
   - 完成后运行 `python3 -X utf8 tools/repo/run_all_checks.py --suite static,godot-core` 确认 `PATH_GUARD_CHECK PASS missing=0` 与 `Architecture Audit: PASS`。

---

### SOP-2：交互物体创建与验收（`interactables/AGENTS.md` + `tests/interactables/`）

**适用场景**：在 `interactables/` 五大分类（`furniture`、`lighting`、`mechanisms`、`pickups`、`props`）下新增可复用交互道具。完整细则见 [interactables/AGENTS.md](../interactables/AGENTS.md)。

1. **目录与强制三件套**：
   - 独占全小写 ASCII 目录 `interactables/<分类>/<物体名>/`。
   - 必须同批提交：
     1. `<PascalName>.gd`（继承 `res://interactables/InteractablePropBase.gd`，所有导出参数标明物理单位 m/kg/deg/s）；
     2. `<PascalName>.tscn`（正式预制体 PackedScene，采用统一白模材质与物理配置）；
     3. 同目录 `test_<物体名>.tscn` 及测试脚本（继承 `res://interactables/InteractableTest.gd`，物体专属逻辑仅写在 `_on_level_ready()` 与 `_on_level_action()`，必须能直接 F6 试玩）。
2. **场景与接口规范**：
   - 将 `LevelStructure3D`、`SmartWall3D`、`SmartFloorZone3D`（坡道用 `StructureRamp3D`）实际保存进测试场景，确保 `ArchBuilder` 可直接选中编辑；保留名为 `Player` 的 `ShoulderPlayer3D`。
   - 统一通过 `framework/ui/player/PlayerInterface.gd` 绑定角色、背包与 HUD，**禁止复制公共 HUD**；桌面与抽屉复用 `bind_surface` / `bind_drawer`，手持放置走 `WorldPlacement` 校验。
   - 测试覆盖参数极值、重置、取消与重复交互。
3. **自动化回归与测试归口**：
   - 为复杂交互逻辑在 `tests/interactables/` 补充无头自动化回归脚本（`*_test.gd`），并同步通过全库测试：
   ```bash
   "$GODOT_BIN" --headless --path . --fixed-fps 60 -s res://tests/gameplay/interactable_library_test.gd -- --no-rule-save
   python3 -X utf8 tools/repo/run_all_checks.py --suite gameplay
   ```

---

### SOP-3：正式关卡搭建与验收（`AcademyLevelBase` + `ArchBuilder` + 度量红线 + Manifest 审计）

**适用场景**：创建或迭代幻梦之城互联长解谜区域，或在 `levels/sandbox/` 维护技术试验场。设计标准详见 [关卡度量与空间设计圣经](design/level_design_metrics_and_campaign_bible.md)。

1. **目录定位与编辑器就绪**：
   - 互联城区与长解谜区域使用全小写 ASCII 命名（不以制作阶段命名目录，避免白模转灰模时大面积搬迁）；隔离机制试验场留在 `levels/sandbox/`。
   - 在编辑器内启用 `addons/archbuilder`、`addons/editor_layout_manager` 与 `addons/room_puzzle_board`（如含 9×9 房间拼图），按需切换至「预制体摆盘」或「2D/3D 双视口」布局。
2. **白模搭建与度量红线（Metrics Cutoff Rules）**：
   - 以 `LevelStructure3D` 统辖空间壳体，配合 `SmartWall3D`、`SmartFloorZone3D`、`StructureRamp3D`、`SmartRailing3D` 及 `ArchBuilder` 预制体浏览器摆放 `interactables/` 预制体并直接保存进 `.tscn`。
   - **严格执行“真空禁区”度量红线**：禁止在正式关卡出现贴近角色能力极限的灰色高度/距离（例如跳跃可达台面上限 `2.0m` vs 阻断墙体下限 `2.5m`，严禁 `2.05m–2.45m` 模糊区间；滑翔、抓钩与折叠梯跨沟同样保留明确安全裕度）。
   - 落实“问题先于解法”、房间常规出入口 `≤ 3`、门效应区块分隔、白盒期即放占位家具、无文字可读性与防软锁自愈机制。
3. **声明式关卡脚本与 Manifest 契约**：
   - 关卡根节点脚本必须 `extends AcademyLevelBase`（`res://framework/level/AcademyLevelBase.gd`）。
   - 覆写 `define_level_manifest() -> Dictionary`，完整声明 `level_id`、`title`、`capabilities`（由 `AcademyLevelPipeline.capabilities_for(...)` 生成）、`objects[]`、`interactables[]`、`triggers[]`、`dialogues[]`、`ai_routes[]`（凡标记 `is_rule_mistake` 的巡逻节点必须提供 `foreshadow_sec >= 3.0` 前摇）。
   - 覆写 `_on_level_action(action_id, ctx)` 处理关卡业务（尊重 `WorldRuleHost` 优先响应）。运行时按 **F2** 核对蓝图叠加层与 3D AI 路径 Gizmo。
4. **Manifest 审计与无头验收**：
   ```bash
   python3 -X utf8 tools/inspect/inspect_level.py --scene <scene_key_or_path>
   "$GODOT_BIN" --headless --path . -s res://tools/inspect/archbuilder_dump.gd
   "$GODOT_BIN" --headless --path . -s res://tests/architecture/validate_level_pipeline.gd
   ```
   配合 `tools/playtest/blind_sandbox_runner.gd` 做无头 3-raycast 通畅性盲测，并在提测前运行 `python3 -X utf8 tools/repo/run_all_checks.py`。

---

### SOP-4：角色与服装管线（Character / Wardrobe Pipeline）

**适用场景**：更新角色素体校准、服装裁片、衣层间隙、四权重蒙皮导出及步态/换装回归。脚本分类与详细参数见 [tools/character_fit/README.md](../tools/character_fit/README.md)。

1. **阶段 1 — 素体校准与逐件试衣（Node + Blender 5.3.1）**：
   先确认 `artifacts/figure_fit/` 已存在，依次执行：
   ```bash
   node tools/character_fit/dress_rest.cjs
   blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/dress_clearance.py
   node tools/character_fit/check_dressing.cjs --proof
   blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/check_dressing.py
   ```
   **硬门禁**：`artifacts/figure_fit/look_report.json` 中 `body`（衣物与皮肤相交三角面配对数）**必须为 `0`**。
2. **阶段 2 — 裁片展开与游戏皮肤导出（Node + Python + Godot 4.8）**：
   ```bash
   node tools/character_fit/cut_source.cjs
   python3 tools/character_fit/cut_chart.py
   python3 tools/character_fit/game_export.py
   "$GODOT_BIN" --headless --path . --import -- --no-mouse-capture
   ```
3. **阶段 3 — 52 骨不变量与动态换装无头回归（Godot 4.8）**：
   ```bash
   "$GODOT_BIN" --headless --path . --fixed-fps 60 -s res://tests/gameplay/scholar_rig_test.gd -- --no-mouse-capture
   "$GODOT_BIN" --headless --path . --fixed-fps 60 -s res://tests/gameplay/wardrobe_motion_test.gd -- --no-mouse-capture
   "$GODOT_BIN" --headless --path . --fixed-fps 60 -s res://tests/gameplay/detective_gait_test.gd -- --no-mouse-capture
   ```
   核心门禁：四人切换（`hale` / `quer` / `lucian` / `detective`）与三层服装切换均满足 **52 骨蒙皮绑定不变量**、骨架实例不重建、驱动范围与复位无异常。
4. **阶段 4 — 图形证据链与母版复核（按需图形设备）**：
   - 视觉样片：运行 `player_proof.gd`（必传 `-- --no-mouse-capture --cast`）并用 FFmpeg 合成 `garment-motion.mp4`。
   - 若修改 `Transfer.blend` 母版，额外依次运行 `verify_blend.py` → `verify_pattern.py` → `verify_seams.py` → `check_intersections.py -- --production --frames 13`。

---

### SOP-5：帝国报刊排版与 SSOT 校验（Empire Press Typesetting & SSOT Lint）

**适用场景**：维护 53 份帝国规范报刊（`NP-01..NP-52` + `SP-01`）设定、逐期稿件、版式参数与游戏内报刊阅览器。

1. **SSOT 权威信源维护**：
   - 刊名与编号唯一权威源为 `framework/documents/EmpireSystemSchema.gd`，必须与 [帝国城市、港口、特产与报刊总览 §4.1](worldbuilding_eastern_empire_v2/26_imperial_cities_ports_specialties_and_qinghai_tibet_press_atlas.md) 严格同步。
   - 逐期总表与版式参数分别维护在 `docs/newspaper/代表期/逐期总表.csv` 与 `docs/newspaper/代表期/版式参数.json`。
   - **隔离红线**：严禁将架空设定虚构词写入真实史料库 `docs/knowledge_base/`，严禁使用已废止年号。
2. **排版生成（输出落 `artifacts/press/`，不入库打包）**：
   ```bash
   # 单期快速重排
   python3 -X utf8 tools/press/typeset.py --issue NP-20@1922-04-19

   # 索引字段变更或全量重排
   python3 -X utf8 tools/press/typeset.py
   ```
3. **四重自动化验证与视觉抽检**：
   ```bash
   python3 -X utf8 tests/repo/ssot_lint.py
   python3 -X utf8 tests/repo/press_plan_test.py
   python3 -X utf8 tests/repo/press_typeset_test.py
   "$GODOT_BIN" --headless --path . -s res://tests/framework/empire_press_system_test.gd -- --no-mouse-capture
   "$GODOT_BIN" --headless --path . -s res://tests/framework/press_selection_test.gd -- --no-mouse-capture
   "$GODOT_BIN" --headless --path . res://levels/sandbox/test_print_inspection/test_print_inspection.tscn -- --verify-proofs --no-mouse-capture
   ```
   完成后可打开 `levels/sandbox/test_print_inspection/test_print_inspection.tscn` 按 F6 人工抽检图版、1912 宪章与「按期阅读」交互。

---

### SOP-6：开发日志与宣传片发布规范（`docs/trailer/release.md`）

**适用场景**：制作「东方梦华录 · 東方夢華録 · East of Babel」实机/读报/预渲染宣传视频并同步国内外多平台投稿。完整规则以 [docs/trailer/release.md](trailer/release.md) 为准。

1. **素材录制与合成（`tools/capture/`）**：
   - 读报系列：先截取原排版报页，再分别按中英文文字方向取景合成成片，确保两版翻页节奏与 foley 音效一致。
   - Godot 实机录屏：执行 `tools/capture/` 下录屏脚本时**必须传入 `--no-mouse-capture`**。
2. **画面与片尾零容忍质检**：
   - 读报视频按原报比例满幅呈现；正文期间**不得叠加**上下导读、页脚、角标、字幕或边框。
   - **末 2 秒片尾规范**：在原镜头上直接居中淡入两行片名（上行「东方梦华录」用 `ShopBrush`，下行「EAST OF BABEL」用 `StationRoman`）；密集报文背景先用 `0.5s` 深青半透明遮罩压暗原镜头，片名改用米金色并附底部小字「架空世界独立游戏 · 开发中」。
   - **绝对禁止**：换背景、加底板、切独立片尾卡、另加期号或装饰线。导出后必须逐帧对照最后 2 秒前后的画面，确认背景连续无跳切。
   - 含 AI 生成合成内容时，国内平台须依法主动声明并启用平台标识功能。
3. **稿件配置、离线校验与发布**：
   - 成片放入 `docs/trailer/`，记录 SHA-256 并更新本期中文/英文发布配置 JSON。
   - 发布前运行离线校验：
     ```bash
     cd tools/publish && node run.mjs --check && node --test test.mjs && node --test overseas.test.mjs
     ```
   - 全平台人工终审由账号本人完成最终发布；海外三站直发模式先干跑预览再加 `--send`，并核对防重回执防止重复投稿。

---

## 四、产物保留与磁盘治理

- **`artifacts/`**：存放全部可复现的构建、排版、截帧与拟合产物（git-ignored），新脚本统一接入 `tools/repo/artifacts.py` 的 `artifact_dir(category, tag)` 规范命名，便于自动轮转。
- **`.runtime/`**：存放本地 Godot 二进制、CI 报告（`.runtime/ci/last_check.json`）、批量迁移映射与审计草稿（git-ignored）。
- **定期安全清理**：
  ```bash
  # 1. 干跑扫描并审阅 .runtime/artifacts_retention/report.md
  python3 -I tools/repo/artifacts_retention.py

  # 2. 核对 16 位计划哈希后执行清理
  python3 -I tools/repo/artifacts_retention.py --apply --confirm <plan_hash>
  ```

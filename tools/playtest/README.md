# 自动试玩（公共大厅开场）：录像 + 无头批量统计 + 真人试玩记录

三种用法共用同一个驾驶员（`HumanPilot.gd`）和同一套人格（`HallPersonas.gd`）：

| 用法 | 命令 | 产出 |
|---|---|---|
| 录像评审 | `python tools/playtest/record_hall.py` | 每个人格一段 MP4 + 时间线，给人或 Gemini 看画面 |
| 无头批量统计 | `python tools/playtest/hall_batch.py run` | 几十到几百局只算物理不渲染的试玩，汇总成一份 HTML 报告；跑完每种人格自动录一段代表局 MP4 |
| 真人试玩记录 | `python tools/playtest/hall_batch.py play --name 名字` | 真人开窗玩一局，驾驶员只观察，记录并入同一份报告（人格“真人”） |

## 录像评审

让程序像真人一样玩 03:38 开场：用真实的鼠标移动、WASD、E / 数字键 / 滚轮、Q、T、Tab、V 操作，同时用 Godot 的 Movie Maker 录下画面，再用 ffmpeg 压成 H.264 MP4。录像用来检查剧情台词的触发方式（凝视 / 交互 / 进入区域 / 时间 / 对话选项），可以直接交给 Gemini 评审。

```powershell
python tools/playtest/record_hall.py
```

```powershell
python tools/playtest/record_hall.py reader chaotic --seed 7
```

输出到 `.runtime/playtest/<日期-时间>/`：

| 文件 | 内容 |
|---|---|
| `<人格>.mp4` | 1280×720 @ 30 fps，H.264 CRF 28 + AAC 64k，带 faststart；右上角叠加评审面板 |
| `<人格>.timeline.md` / `.json` | 逐条时间线：意图、按键、剧情触发（台词 ← 触发方式）、上屏字幕、钩子、检查结果；结尾列出本场景没播的台词和挡下它的条件 |
| `GEMINI_REVIEW.md` | 给 Gemini 的评审说明：面板怎么读、触发规则、要回答的问题和输出格式 |
| `index.md` | 本批录像一览（时长、大小、检查 ✓/△/✗、结束阶段） |

参数：`--seed N`、`--no-overlay`（干净画面）、`--crf N`（越大越小，默认 28）、`--size 1280x720`、`--fps 30`、`--keep-avi`、`--out 目录`。环境变量 `GODOT` / `FFMPEG` 可指定程序路径。录制时游戏开窗口运行，但不锁定鼠标、不抢键盘焦点，点击会穿透到后面的窗口（驾驶员直接转视角，不经过系统鼠标），可以边录边用电脑；一个人格约等于实际时长。

## 无头批量统计

```powershell
python tools/playtest/hall_batch.py run --seeds 1-30 --jobs 8 --name big
```

```powershell
python tools/playtest/hall_batch.py run wanderer --seeds 1-100
```

```powershell
python tools/playtest/hall_batch.py replay .runtime/hall_batch/big reader 17
```

- 每局都是一个独立的 Godot 进程：`--headless --fixed-fps 60`，不画画面，物理和剧情照常计算，约 5 倍速。加上 `--play-intro`，无头时也从床上醒来。
- 默认 `--vary`：每个种子给人格一套不同习惯（阅读速度、转头速度、犹豫、过冲、是否耐心、冲刺、滚轮），按种子可原样复现。`--no-vary` 关闭。
- 第六种人格漫游型 `wanderer` 不按剧本走，每一步随机选做什么，用来扫覆盖面。
- 可以续跑：已完成的局会跳过；`--redo` 全部重跑，`--retry-failed` 只重跑失败的局。`replay` 用同一人格、种子和变种参数开窗口录成 MP4。
- 跑完后自动为每种人格挑一局**代表局**录成 MP4（`videos/<人格>.mp4`，报告里可直接播放）：先看多数局是否出了门，取同类里期望检查 ✗ 最少的，再取游戏时长最接近中位数的那局。录像是开窗实时重跑（不占用鼠标），6 种人格同时开窗并行录（`videos --jobs N` 限制同时几段），总耗时约等于最长那一段；`--no-videos` 跳过，之后可单独运行：

```powershell
python tools/playtest/hall_batch.py videos .runtime/hall_batch/big
```

## 真人试玩记录

```powershell
python tools/playtest/hall_batch.py play --name 小王
```

- 开窗正常玩开场；推开北门 4 秒后自动结束，中途关窗也会保存，最长 30 分钟（`--max-seconds`）。`--skip-intro` 跳过醒来过场。
- 驾驶员不操作，只记录：玩家自己的按键 / 鼠标键 / 滚轮、每 0.2 秒的位置和视角、每句台词的触发方式和是否上屏、七条触发规则的独立核对、人物认知的每次变化。每 10 秒存盘一次。
- 存到 `.runtime/hall_players/<名字>-<时间>/`：`human.timeline.json` / `.md`（逐条时间线）、`case.json`（提交号、未提交文件）。
- 一键完成：默认同时录像（Movie Maker 以 30 fps 逐帧录 1280×720，游戏每录一帧走一步，渲染不足 30 fps 时会变慢），结束后转成 `human.mp4`（H.264，与评审录像同一编码），再重新生成最新一份批量报告，录像嵌在“真人试玩记录”一节。`--no-video` 不录像，`--report <批次目录>` 换报告，`--report none` 不生成。
- 之后生成的每份批量报告都会自动并入这些记录：所有图表多一类“真人”（紫色），“真人试玩记录”一节列出每局时长、结果、规则违例、霍铎信任、最像哪种 AI 人格（台词重合度），以及 **AI 从没触发过、真人触发了**的台词（驾驶员没覆盖到的玩法）和 AI 常见而真人没触发的台词。`--players <目录>` 换记录目录，`--no-players` 不并入；`play --report <批次目录>` 玩完直接重新生成那份报告。

输出 `.runtime/hall_batch/<名字>/`：

| 文件 | 内容 |
|---|---|
| `*.story.md` | **剧情记录**：每局（含代表局录像、真人试玩）一份，只按先后顺序列出玩家的动作〔拿起怀表〕和每句中文台词，没有秒数和英文 id；排了队却没来得及上屏的台词会标出来。报告里每段录像和真人记录旁的“剧情”链接直达。单独生成：`python tools/playtest/story_log.py <timeline.json>` |
| `report.html` | **批量报告**：总览、触发规则核对、期望检查、台词时间线（可切换录像秒 / 游戏钟点）、每句台词的触发时间、先后顺序矩阵、剧情流向（可按人格切换）、字幕节奏、人物认知变化、路线俯视图、瞄准失败与未播台词。悬停看细节，顶部勾选框按人格筛选 |
| `summary.md` | 文字版摘要 |
| `findings.md`（可选，手写） | 人工分析结论；如果存在，`report` 会把它渲染成报告里的“分析结论”一节（重新生成：`python tools/playtest/hall_batch.py report <目录>`） |
| `runs.csv` `lines.csv` `checks.csv` `rules.csv` `cognition.csv` | 每局、每句台词、每项检查、每条规则违例、每次认知变化 |
| `cases/<人格>-<种子>/` | 该局的完整时间线 JSON、`case.json`（进程状态、耗时）、`run.log` |
| `videos/` | 每种人格一段代表局 MP4、对应时间线、`videos.json`（挑选理由、录像与无头那局台词是否一致） |

### 驾驶员如何独立核对触发方式

驾驶员不读引擎的计时器，只用自己每帧记下的视线、按键、位置和字幕栏状态，核对每一句放出的台词：

| 规则 | 核对 |
|---|---|
| `gaze_hold` | 凝视台词出现前 0.9 s，视线 ≥85% 的时间落在目标上（点目标 ±17°，抬头 / 低头按俯仰角） |
| `quiet` | 被动台词（凝视、进入区域、时间）出现前，字幕栏已经安静 ≥2.3 s |
| `key` | 交互、对话选项、推门的台词前 0.8 s 内按过键 |
| `zone` | 进入区域的台词出现时，人确实在区域内 |
| `once` | 没标 REPEAT 的台词不会播第二次 |
| `shown` / `cut_in` | 放出的台词上了屏；交互台词 0.45 s 内顶上屏幕 |
| `dropped`（只统计） | 等待中的台词被下一次交互清掉（规则允许，但玩家可能错过回话） |

### 人物认知

剧本自己写入的变量都算“认知”：角色知道什么、拿着什么、身体有什么感觉、对彼此是什么态度（例如 `player.amnesia`、`player.knows_gravity`、`rules.read`、`hale.trust`）。计时、所在区域之类由游戏代码维护的变量不算。每次变化都记下时间、钟点、旧值、新值和引起变化的 cue。报告里画出每项认知什么时候形成、各人格的达成率、霍铎信任的变化曲线、每项认知由哪些台词引起，以及关键认知最常见的获得顺序。

## 人格

| 人格 | 玩法 | 主要检查 |
|---|---|---|
| 细读型 `reader` | 每句读完、停顿后再动；有意识地盯着每样东西看；翻手册；和霍铎聊完所有话题；认真掐摆 | 凝视台词逐一触发；交互台词；进中殿招呼；对话接话；掐摆成功；悬点、值班簿、门缝、开门 |
| 速通型 `rusher` | Esc 跳过开场，不看字幕，冲刺，连按 E，直奔北门 | 交互立刻顶掉字幕；缺抄本时提醒一次，再推开门 |
| 探索型 `explorer` | 切到底特律分散式交互（V），先环顾、绕床走、看高窗、北门、书案，空手见霍铎，回头拿表 | 出西廊、凝视北门 / 书案、空手招呼、没表不能掐摆、见过霍铎后的隔壁床、掐摆失手一次 |
| 莽撞型 `chaotic` | 视线乱扫、字幕播着就按、没人时按 Q、不拿灯冲门、话没听完就走、掐摆失手两次 | 扫一眼不触发凝视；打断字幕；无灯被拦（可重复）；掐摆失败纠正 |
| 发呆型 `idler` | 长时间站着不动，时不时看表，03:50 后才进中殿，等钟声 | 时间线台词（03:45 呼唤、03:50、03:54、04:00 钟）；无视呼唤后的招呼；04:00 后的值班簿 |
| 漫游型 `wanderer` | 没有计划，每一步按权重随机选：走动、盯着看、扫一眼、抬头、摆弄 HUD 提供的物品、找霍铎、T / Tab / V、掐摆、推门（越到后面越想出门） | 只靠触发规则核对；用来扫覆盖面，找剧本没写到的走法 |

## 怎样像真人

| 方面 | 做法 |
|---|---|
| 视角 | 最小加加速度曲线的扫视，幅度越大越久，会略微冲过头再回正；盯住一点时随走动平滑追随；静止时有手的微小漂移和呼吸起伏；走路时视线领先沿路转向 |
| 走路 | 按房间可走格和物理碰撞做 A* 寻路；按 8 方向键相对镜头朝向走（边走边看别处就是侧移）；接近目标时点按；被挡住会侧移重找路 |
| 交互 | C+ 模式瞄向分组标记后按 E 或数字键（探索型用滚轮切换）；底特律模式瞄准具体热点（包括霍铎身上的每条命令）按 E；按键前有按人格不同的犹豫；提示没亮就走近或绕到另一侧再瞄，最多 3 次 |
| 阅读 | 每句按人格的每秒字数读；耐心型等字幕栏清空后再停顿一下；速通型完全不读 |
| 掐摆 | 盯着摆锤，按人的反应误差在最低点附近按下 |

## 文件

| 文件 | 作用 |
|---|---|
| `hall_autoplay.gd` | 入口（SceneTree）：开游戏、挂驾驶员和面板、写时间线；`--human` 真人试玩时只观察 |
| `HumanPilot.gd` | 驾驶员：眼（鼠标）、脚（寻路 + 按键）、手（按键）、阅读、检查 |
| `HallPersonas.gd` | 五种人格的参数和流程 |
| `PlaytestOverlay.gd` | 录进画面的评审面板 |
| `record_hall.py` | 批量录制 + 转码 + 写评审说明（`--vary` 录变种） |
| `hall_batch.py` | 无头批量：并行调度、续跑、汇总统计、复现、代表局录像（`videos`）、真人试玩（`play`） |
| `hall_report.py` | 批量 HTML 报告（纯 SVG，无外部依赖） |

剧情引擎发出的每条台词带 `trigger` 字段（如 `gaze rules`、`interact lamp`、`choice ask_who`、`after ask_who`、`tick`），录像面板和时间线据此标出触发方式。

## 大厅检视截图

`capture_hall_views.gd` 在真实 Forward+ 窗口里依次截取：开场交还视角后的第一眼、床头柜近景、从床尾回看床头、北翼门（含一句分页后的霍铎字幕）、门缝白雾、掐表圆环、值班书案。PNG 默认写到 `.runtime/hall_review/`，可用 `--out=<目录>` 改。

```powershell
& .runtime/godot/4.7.2/Godot_v4.7.2-stable_mono_win64_console.exe --path . --rendering-method forward_plus --windowed --resolution 1280x720 -s res://tools/capture/capture_hall_views.gd -- --run-seed=1
```

## 阈限世界耐久试玩（liminal_64 结构 · 无头 · 长时间）

对 `levels/liminal_64/batch_*/f*/*.tscn` 的结构场景跑长时间 AI 漫游，统计卡死、掉出世界、穿墙、NaN、嵌入碰撞体、慢帧、对象泄漏，以及上层锚点的可达性。驾驶员是**真实的 `RoguePlayer`**（第一人称、不加载人形），用真实 `Input` 动作移动、`request_jump()` 起跳，所以测的是游戏本身的碰撞手感。结构是纯建筑模块，不依赖大厅、剧情或 HUD。

```powershell
python tools/playtest/liminal_soak.py list
python tools/playtest/liminal_soak.py run --seeds 1-3 --jobs 6 --duration 600 --name nightly
python tools/playtest/liminal_soak.py run --scenes f02,f05 --personas wanderer --seeds 1-20 --duration 3600
python tools/playtest/liminal_soak.py run --wall-minutes 480 --endless --jobs 6 --duration 1800 --name overnight
python tools/playtest/liminal_soak.py report .runtime/liminal_soak/nightly
python tools/playtest/liminal_soak.py rerun .runtime/liminal_soak/nightly f02_var_a_canonical-tourist-0001 --windowed
```

- 每局一个独立 Godot 进程（`--headless --fixed-fps 60`），槽位隔离 `APPDATA`，墙钟超时会杀进程；续跑、`--redo`、`--retry-failed` 同大厅批量。无头约 30–80 倍速：3600 游戏秒约 45 秒墙钟，27 场景 × 3 人格 × 300 秒约 2 分钟。
- `--wall-minutes N` 给总墙钟预算，到点不再派发新局；`--endless` 配合它在种子用完后继续换新种子循环整张矩阵（跑一夜）。
- 输出 `.runtime/liminal_soak/<名字>/`：`summary.md`（总览 / 按场景 / 按人格 / 严重事件 / 不可达锚点 / 失败局与复现命令）、`report.html`（verdict 热力表、每场景俯视轨迹热图）、`runs.csv` `events.csv` `scenes.csv`、`cases/<场景>-<人格>-<种子>/{soak.json,case.json,run.log}`。
- 单局直接跑：`Godot --headless --fixed-fps 60 -s res://tools/playtest/liminal_soak.gd -- --scene=res://… --persona=wanderer --seed=3 --out=<目录> --max-seconds=300`；每 60 游戏秒中途存一次（`partial: true`），被杀的长局也留有数据。

| 人格 | 玩法 |
|---|---|
| 漫游型 `wanderer` | 在导航网格上随机取点，走过去；随机停顿、起跳、冲刺 |
| 游客型 `tourist` | 按随机顺序逐个走向 `anchors`（`spawn_entry` / `entry_*`），测可达性；走完后转漫游 |
| 乱按型 `chaos` | 不用导航：随机朝向与按键组合、贴最近的墙走、跳跃连发、冲刺；压碰撞与边缘 |

导航网格由 `NavigationMeshGenerator` 从结构的静态碰撞体烘焙（agent 半径 0.3、高 1.4、爬升 0.4、坡度 45°，与玩家胶囊一致或略严）。从 `spawn_entry` 到每个锚点的路径可达性写入 `reach`；`tourist` 对不可达锚点记 `nav_fail`。导航网格走不通而真人也走不通是真问题；两者不一致时按卡点坐标人工复核。

### 事件与判定

| 事件 `kind` | 严重度 | 含义 |
|---|---|---|
| `fell` | bad | 从结构内部掉到最低层地板 6 m 以下（楼板有洞 / 缺碰撞） |
| `edge_fall` | warn | 从结构轮廓边缘（开放的拼接截面）走出去掉落；拼进大世界前属预期，仍计数 |
| `stuck` | warn / bad | 3 秒几乎没位移；先侧移加跳，再重规划；同一 3 m 内累计 4 次（或乱按型 30 秒推不动）记 bad = 被困，随后放回安全点 |
| `tunnel` | bad | 一个物理帧位移 > 0.9 m（未放回） |
| `nan` | bad | 位置或速度不是有限数 |
| `spawn_no_floor` | bad | `spawn_entry` 下方没有地面 |
| `embedded` | warn | 零位移测试里与碰撞体重叠 > 0.08 m（每 20 帧查一次） |
| `physics_slow` | warn | 单个物理帧 > 60 ms（最多记 10 条） |
| `leak` | warn | 一分钟后到结束，对象数或静态内存明显增长 |
| `clear` | info | 本局第一次通关（每个 anchor 都摸到过） |
| `nav_fail` | warn | 导航网格烘焙为空 / 锚点不可达 / 目标无路径 |
| `goal_timeout` | warn | 目标在按路程估算的时限内没走到 |
| `respawn` | info | 被放回（掉落、被困、NaN 之后） |

`verdict` = 整局最差的 bad 事件：`nan` > `fell` > `stuck` > `error`；没有 bad 则 `ok`；场景加载失败为 `load_fail`。

### 通关时长（游戏内时间，未加速）

一圈（“通关”）= 玩家从 `spawn_entry` 出发，走遍该结构**全部 anchor**（各 1.5 m 内、高差 <1.6 m）；一圈结束后放回入口重新开始，一局可累计多圈（≤500）。`summary.md` 第 4 节、`report.html`、`clears.csv`（每圈一行）、`clear_stats.csv`（范围汇总）给出圈数、平均时长、**P5 / P95 时长**及它们**占平均值的比例**，分全部 / 人格 / 场景三级。

- 时长按**游戏时间**计：物理步数 ÷ 60（玩家走 2.4 m/s、冲刺 3.9 m/s）。无头 `--fixed-fps 60` 比真实时间快几十倍，但墙钟不参与任何通关统计。
- 只统计**干净圈**（圈内没有掉落 / 被困 / NaN 导致的放回，`clean=true`）。有 anchor 不可达的场景无法通关，不出现在表里——所以通关统计也是可达性修复的验收。
- 圈数 <20 的行标 ⚠，P5 / P95 参考价值有限。游客型按随机顺序、40% 冲刺、随机停顿走，漫游型靠随机撞到所有 anchor（圈数极少，常为空），所以基准看游客型；真人通常更慢，这里是“AI 路线下限”。

### 3D 视图（report.html 内，自动生成）

每个场景卡片上的「3D 视图」按钮展开一个可旋转的 WebGL2 视图：几何是该结构**全部静态碰撞体的真实三角面**（与导航网格同源），**不透明实面 + 深度测试**；轨迹点（贴地小圆片）、anchor（绿 = 已到访、灰 = 可达未到访、红 = 不可达）、stuck / fell 事件标记都画在表面上，被楼板和墙挡住时**不显示**（不是透视叠加）。操作：左键旋转、右键 / Shift+左键平移、滚轮缩放；「剖切高度」把 y 以上的几何连同其上的点切掉，看里层；按钮「俯视 / 斜视 / 侧视」和 anchor 名字按钮（点击飞到该 anchor，不可达的红色按钮便于直接定位被埋住的点）。

数据流：`liminal_mesh.gd` 无头导出碰撞体三角面 → `.runtime/liminal_soak/_mesh_cache/<场景>-<tscn 哈希>.bin`（场景改了自动重导，其余命中缓存）→ `liminal_soak.py` 焊接 / 量化 / zlib 压缩后用 `<script type="text/plain">` **内联进 `report.html`**（单文件，72 场景约 4 MB；点击时才解码）→ `liminal_viewer.js` 渲染。`run` 与 `report` 都会自动生成；导出失败或没有 numpy 时只退回 2D 俯视图。

### `soak.json`

`scene scene_id structure variant seed persona` · `game_seconds frames partial verdict` · `events[{t kind severity pos detail}]`（≤200）· `counters{goals_reached goals_failed stuck fell edge_falls respawns jumps distance_m level_changes}` · `coverage{cells_visited cells_total levels_visited levels_total anchors_visited anchors_total}`（格 = 2 m × 楼层，只统计站在地面上）· `clears[{t duration distance_m respawns clean}]`（每圈的游戏秒时长）· `anchor_first{锚点: 首次到达的游戏秒}` · `reach{锚点: bool}` · `anchor_pos{锚点: [x,y,z]}` · `nav_ok nav_polys` · `perf{step_ms_avg step_ms_p99 step_ms_max load_s wall_s mem[{t objects mem_mb nodes}]}` · `track[[t,x,y,z]]`（约 1 Hz，≤2000 点，超出时抽稀）。

### 文件

| 文件 | 作用 |
|---|---|
| `liminal_soak.gd` | 入口（SceneTree）：加载一个结构场景、挂驾驶员、写 `soak.json` |
| `liminal_mesh.gd` | 无头导出一个结构的碰撞体三角面（供报告 3D 视图） |
| `liminal_viewer.js` | 报告里的 3D 查看器（内联进 `report.html`） |
| `LiminalWalker.gd` | 驾驶员：烘焙导航网格、真实玩家、三种人格、事件与覆盖率统计 |
| `liminal_soak.py` | 并行调度、续跑、预算 / 无限循环、报告（`summary.md` / `report.html` / CSV）、复现 |

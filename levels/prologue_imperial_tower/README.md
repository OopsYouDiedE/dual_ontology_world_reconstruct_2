# 帝都高塔序章：布景与试玩

`PrologueImperialTower.tscn` 是既有布景入口。数字键 1–7 切换检视机位。工程的默认启动场景没有改变。

打开 `ProloguePlayerPreview.tscn` 按 F6，默认操控雀儿。使用 Godot 4.8，从工程根目录分别启动两位角色的独立试玩：

```sh
godot --path . res://levels/prologue_imperial_tower/ProloguePlayerPreview.tscn -- --prologue-preview=detective --no-mouse-capture --no-rule-save
godot --path . res://levels/prologue_imperial_tower/ProloguePlayerPreview.tscn -- --prologue-preview=quer --no-mouse-capture --no-rule-save
```

试玩使用项目原有控制器、角色骨架和相机。仅隐藏所选角色的布景替身，保留另一位主角。展厅的 F7 换人调试键在这里停用。六处地点信号和记忆褪色区域可验证，但本入口不把到达地点算作完成剧情任务；未接入的任务不会自动标记完成。

塔前广场可左右绕行；最后一个地点信号在朝塔门走的中央入口触发，不代表踏入广场就已到门前。门目前为固定布景，预览止于门外，未连接塔内场景。

自动回归：

```sh
godot --headless --path . -s res://tests/gameplay/prologue_preview_test.gd -- --no-mouse-capture --no-rule-save
```

街边报摊只在隔离试玩预览中接入。报纸与日用品可买可不买；不消费不阻断动线。暂用试玩余额和日用品定价，尚未接入正式剧情与存档。

Godot 4.8 回归：先导入资源，再在可写的隔离工作树运行 `python3 tools/qa/run_prologue_smoke.py . /tmp/prologue-qa-results`（输出目录须不存在）。无头回归不验收美术；看图检查表见 `tools/qa/REVIEW.zh.md`。

全量回归默认包含默认入口和序章布景启动，以及两位角色分别不消费从出生点走到塔门外、另起场景买报并在原背包打开同一期报纸、退出后恢复操作。结果汇总到 `result.json`，原始日志分项保留；该测试不等同正式剧情通关、车辆通行或人工画面验收。

### 云端建筑、美术与路面候选（可选）

默认入口与正式剧情不变。Godot 4.8 导入后，可打开隔离序章场景：

```text
godot --path . res://levels/prologue_imperial_tower/ProloguePlayerPreview.tscn -- --prologue-preview=detective --prologue-cloud-review --no-mouse-capture
```

将 `detective` 改为 `quer` 可测试雀儿。包含去栏杆贴石基的坡巷、阶梯状独立台基、东西立面与拱门、V2 单层错缝车道、大道 V3 和独立招牌。报亭外观和提示框沿用原交易入口；不会改变正式序章目标或塔门通行。

- `tests/gameplay/cloud_prologue_review_test.gd`：检查 6 车道材质、20 个招牌网格不参与碰撞和地面采样；传入 `--prologue-cloud-review` 可走实际启动分支。
- `tools/qa/prologue_acceptance.py`：严格区分试玩和正式序章；运行时指定项目目录和 Godot 二进制。未配置批准的目标表与正式出入口时，不能报告正式通过。
- 候选仍需完整同光照场景、连续实走画面复核；源调研是以香港坡街与同期沿街铺面为参考，不是逐寸复刻。有意不含未定稿的灯位、NPC 外部包、独立衣装分支、未跑通的正式剧情或桌面弹窗修复。

### 漫绘城市与立体构景审计（S1–S10）

`PrologueImperialTower.tscn` 默认启用 `painted_city` 和夜间测试 `night_city`。F6 直接看夜景；取消勾选 `night_city` 或传 `--day-city` 看 16:30，`--night-city` 强制夜景（与日间参数同时传入时优先日间）。启动时读取，非运行中时钟。夜景使用月光、按楼层变化的蓝雾、逐户亮窗、街灯和廊灯的静态暖色漫反射，保留 8 盏真实局部光源。关闭 `painted_city`，或在 `--` 后加 `--plain-city` 对照同一装配的普通材质。`--prologue-cloud-review` 仍用候选原材质。只对序章建筑和街具转换不透明标准材质；保留专用着色器、角色、印刷物、透明与已有法线/ORM 贴图的材质。`CityGouache.gd` 配置材质、镜头墨线与峡谷天空；`CityGouache.gdshader` 按世界米制生成笔触、砌缝与叶色，保留金属度、粗糙度、高光与局部灯光响应。

- 配件库：`world/structure/StreetKit.gd` 按 GLB 网格名选配、对称排布、分批实例化；`ProloguePropScatterManifest.gd` 负责地点与数量。模型原点必须对齐底座或壁挂点，库网格需烘焙本地变换。`PrologueStreetParts.gd` 的尺寸依次为半宽、半深、高、可选 X/Z 偏心，供 Props 层实体和审计共用。树冠、链条、挂布不作实心盒。改动配件后同步核对 `StreetPlacement.gd` 允许的承载构件。
- `StreetJoint.gd` 为指定静态网格生成局部变体；`PrologueChongqingManifest.fit_joints` 定义 S7/S8 接口及不同表面间的进退。重新导出 GLB 后核对网格名、材质名与局部坐标。只裁完全处于开口内的三角形，不改源文件。
- 路口：`StreetClosures.gd` 同步生成地板、护栏和 World 碰撞；S5 南侧旧石栏由新转角取代，S8 西北骑楼与碰撞同向收进，给三孔牌坊让位。`StreetPlacement.passage` 在 A* 路径中心及左右各 22 cm 复核可见网格（不只看碰撞）。`test_city_space.gd` 独立复核 15 处栏杆与 9 处路面，包括牌坊两侧通道。
- 背景：`BasinDistrict.gd` 以固定种子在 X<120 的城市端生成分层街坊、支墩与堡坎，`TerraceMesh.gd` 复用坡顶、檐口和开间。四个记忆边界体使用同一构件并保留原 SDF 渐隐。背景不参与行走碰撞，纳入构景射线。护栏和街坊各占一张合批表面，已计入建筑预算。

```sh
godot --headless --path . -s res://tools/qa/prologue_space.gd -- --no-mouse-capture --faces
```

输出 `artifacts/ink/space_faces.json`，省略 `--faces` 则跳过全场共面扫描，写 `space.json`。`tests/prologue/test_city_space.gd` 同时验正反例与完整场景，纳入全量门禁。

1. `legs` 按剧情 19 个航点分段，`offset/count` 索引 `route` 的 XYZ 米制坐标。以各段左右 1.6 m、间隔不超过 0.4 m 搜索，按预计楼层上下各 1.6 m 寻地，用角色配置的胶囊和 World + Props 扫掠、步高、坡度及中点支持判定后做 A*。胶囊上提 7.5 cm 免坡道擦地。不是任意起终点的全图导航，也不能代替控制器实走。断段不连线。
2. `views` 是 16:9 透视镜头的 64×36 首命中网格。`visible` 每条为 `[列,行,节点或实例名,X,Y,Z,距离,全局三角形号]`，左上起算。几何 BVH 包括建筑、飞艇初始姿态与 MultiMesh，排除角色、雾层、UI，不模拟透明度、动态蒙皮或像素遮蔽。面号仅在本次快照内有效。
3. `issues` 检查装配挂点、五点落地（±6.5 cm）、上方穿插、附墙支撑、允许承载面、楼层、核心包围盒冲突及路径侵入。斜放家具采用保守世界包围盒；装饰枝叶和附件细部仍需看图。
4. `faces` 在 0.6 m 空间格里筛选三角形，投影裁切确认共面正面积相交（容差 0.15 mm，面积下限 0.00001 m²）。按节点对列最大重叠和抽样命中的面号、位置、面积、材质名。反向接触另计。默认阻断错放、断路、空机位、机位采样命中的异名材质重叠；`--strict-faces` 则任意同向重叠都返回非零，包括旧模型内部接缝。采样未命中不等于全场无叠面。

同姿态、固定机位、Forward+ 原图对照（先执行上面的 `--faces` 审计）：

```sh
godot --path . --resolution 1280x720 --fixed-fps 60 --audio-driver Dummy -s res://tools/capture/prologue_views.gd -- --no-mouse-capture --plain-city
godot --path . --resolution 1280x720 --fixed-fps 60 --audio-driver Dummy -s res://tools/capture/prologue_views.gd -- --no-mouse-capture --day-city
godot --path . --resolution 1280x720 --fixed-fps 60 --audio-driver Dummy -s res://tools/capture/prologue_views.gd -- --no-mouse-capture --night-city
godot --path . --resolution 1280x720 --fixed-fps 60 --audio-driver Dummy -s res://tools/capture/prologue_views.gd -- --no-mouse-capture --night-city --repeat
python3 tools/qa/prologue_contact_sheet.py
python3 tools/qa/prologue_contact_sheet.py --night
```

在同一目录打开 `artifacts/ink/day-night.html`（日夜漫绘）或 `artifacts/ink/review.html`（日间普通与漫绘），切换机位、拖动材质对照、查看深度和世界坐标。原始 PNG 及复拍保留在旁边，不入库。静帧不证明动画、角色换装或交易 UI 通过美术验收。

## ArchBuilder：序章的 2D / 3D 联动编辑

推荐打开 `CityStructure.tscn`（`LevelStructure3D`），在「2D/3D 双视口」布局或 Godot 的 2D、3D 标签间切换。`PrologueImperialTower.tscn` 与 `ProloguePlayerPreview.tscn` 也已展开可编辑实例路径。要让两个入口共用修改，请保存到 `CityStructure.tscn` 或对应子场景；在父场景改的是该实例的覆盖值。不要把 GLB 设为本地或展开生成的 `Preview`。

- 2D 按 Home 取景，V 选择；PgUp/PgDn 调整高度切片。拖轮廓移动，方向键微调，Alt 暂停吸附，Ctrl+Z 撤销。3D 选同名构件，拖橙色轮廓上的手柄平移，或用原生变换工具改高度、旋转。两边共享同一 Transform。世界坐标烘焙的建筑应拖视觉中心手柄，而非远处的原点。
- `Junctions` 按路段分组。`Rail_*` 两个端点保留各自高度，检查器 `end_offset.y` 改高差；`existing_guard` 只在已有实体护栏时打开。`Landing_*` 拖中心移动、角点改尺寸。请用尺寸与端点调形，不要对碰撞构件做非均匀缩放。
- `UrbanBotanicalProps` 按类别分组，单件 `part` 下拉换型。`BasinDistrict` 按整片编辑，`city_seed` 改排布，框线内部留给街景点选。`S10_CeremonialForecourt` 整体移动，细节及配套碰撞在 `Forecourt.tscn` 编辑。
- `AuditCameras` 和 `WarmLightPools` 拖有名称的父构件；子节点 `Device` 调镜头、灯色和能量。夜间测试按原方案对暖光乘 1.55。
- 用 `ProloguePlayerPreview.tscn` F6 试玩。街具和接缝在运行时合批，镜头与灯光恢复兼容路径。主建筑挂点仍有独立 QA 基准；移动后要复查连接处、净空、剧情航点和构景，不会自动移动相邻路段。角色、飞艇动画、雾和剧情触发仍由序章脚本管理。

## W22 通用陈设迁移与模型分析

分析基线：Chaotic-Pendulum/Gensokyo-3D `0f4b4c13c4bd850d8136ff0e98b4234c78c7b6a1`，以本地生成器和引擎源码为准，并非对全部分包逐件解包。仅移植通用生成方法，按重庆茶摊重新设计，不依赖外部仓库、Blender、原版 PAK、角色或第三方贴图。

| 上游实现 | 模型与算法 | 本项目取舍 |
|---|---|---|
| `Generators/torifune/w22_mesh.py`、`w22_shrine.py` | 米制 Z 向上，环带连面、柱体、椭球及分件材质；灯框、灯罩、铜檐分层，器皿上配置枝叶 | `world/structure/TeaForms.gd` 以 Y 向上、落点为原点，统一断面环生成四棱灯檐、瓶身和盘沿；省掉贴桌底盖，避免叠面。果碟换为三枚柑橘。 |
| `w22_grove.py` | 原型复用，枝干路径插值后扫管；叶脉抛物线、正弦叶宽和边缘卷曲 | 移植叶片公式，改用封闭菱形截面，背面也可见；缓存三类本地原型，未引入整片森林。 |
| `Generators/terrain/terrain.py`、`torifune/w22_plan.py` | 控制点距离加权叠加分区细节，场地压平；路径按平面距离加密后求高 | 同一平面坐标可能有桥上、桥下两个标高，保留序章现有分层碰撞和 A*，不拿单值高度场代替通行测试。 |
| `Engine/src/regions.cpp`、`renderer.cpp` | 多区预取、粗层页面常驻，超预算按访问年龄回收；网格预算按显存比例再限幅 | 小物件不另建流式系统。编辑时独立实例，运行时写入现有 `StreetClosures` 静态表面，UV2 存金属度与粗糙度，顶点 alpha 为 0 的灯纸在夜间自发光，不增真实光源。 |

从 `CityStructure.tscn` 展开 `UrbanBotanicalProps/BambooTeaStool_Table/BambooTeaStool_Table_00` 至 `_05`。每桌 `Lantern`、`Sprig`、`FruitDish` 各一，均为独立 `TeaPiece.tscn`，在 ArchBuilder 局部放大后移动，或改 `design`。第一桌高度切片可用 12.9 m。桌面局部 Y=0.76 m，半宽 0.42 m，留出原盖碗和壶的位置。整体挪桌移动父节点；换成非桌街具时应移除桌饰。仅为静态陈设，沿用桌体碰撞，不是拾取道具。运行时合批只收集 `UrbanBotanicalProps` 内的可见陈设。

上游生成算法许可（仅适用于上述来源部分）：

```text
MIT License

Copyright (c) 2026 Chaotic Pendulum

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## 山城配件库：批量生成和使用

- 直接打开 `HillsideLibrary.tscn`，F6 看 33 件实物；在 ArchBuilder 平面或 3D 中选择、复制到 `CityStructure.tscn`。也可实例化 `HillsidePiece.tscn`，将 `assets/architecture/hillside/` 下任意 `.res` 拖入 `model`。修改摆放请保存场景，不要直接改烘焙网格。
- `S10_CeremonialForecourt` 下是 2 张长椅、4 个花盆、4 组嵌套植株。移动花盆会带动植株，移动 `Flowers` 可单调。静态网格在开场并入街道表面，运行中不支持动态搬运；长椅、木箱、花盆及树干带简化碰撞，低矮植被不阻路。
- 生成器、种子、材质与来源见 `tools/prologue_modeling/w22/README.md`。只有修改原型或换种子才需要重烘焙。

## 可调木作、街铺和尺寸样本

1. 打开 `JoineryLibrary.tscn`（可 F6）：前方是 12 类独立构件，后方的 `TeaKiosk.tscn`、`ParcelOffice.tscn` 是两套组合样板。要调内部构件，请从库入口展开实例，选子节点而不是 `Preview`。往关卡中放整套样板时，在结构根下实例化并打开“可编辑子节点”；父节点控制整套位置。两套样板不是已部署到主路段的建筑。
2. 用 `PeriodPiece.tscn` 新建，或复制一个接近的预设。ArchBuilder 中心手柄平移，角手柄同步改 `width/depth`，检查器 `height` 改高度，单位米。参数保存在实例上，不用 Blender 或 Python 重新烘焙。生成网格及物理核心不写入场景。`CityStructure.tscn` 的 `S10_CeremonialForecourt/NorthSeat`、`SouthSeat` 已使用此配方。旧 `HillsideLibrary.tscn` 烘焙资源仍可用。
3. `section` 是目标杆件截面，密集分格时会自动缩小。`timber`、`infill` 调双色，`solid` 切换简化碰撞。`bays`/`rows` 按类型控制分格、屋面立缝/檩条、货格、座板/靠背、木板/箍带等。柱廊只用 `bays`。对开门 `opening` 为 0 时闭合，1 时两扇完全退至洞口两侧，需在两边各留半个门宽；百叶窗同参数调叶片角度。它们都是静态设计参数，不是交互开门逻辑。
4. 货架 `stock_density`、`stock_seed` 控制陈设数量和样式。直接挂在 `Counter` 下的 `TeaPiece` 按柜面高度偏移，局部 Y=0 即贴面；平面位置仍由用户控制。修改整个组合的单件尺寸时，不会自动挪动其他独立构件，请复核屋面、开口和相邻路面。屋面 `height` 为升高量、局部 Y=0 为檐口；杆件和包边可略超名义尺寸。序章运行时静态合批，不支持开场后动态改参。
5. `SizeStudies.tscn` 是九类尺寸试样，每类 P25/P50/P75 三件。它们是同一配方的不同参数，不是另外 27 种模型。取样方法及来源见 `tools/prologue_modeling/w22/README.md`。

### 全量配方选样

打开 `ShapeStudies.tscn` 可在 ArchBuilder 中试调九种尺寸匹配木作及三类代理。节点名含归档号与序号，检查器元数据 `source_id` 可回查。`EnvelopePiece` 中心手柄移动、角手柄调宽深，检查器调高度、色调、形态与植株变体。代理只供构景，不代表已复原物品。按 ID、区域或配方批量创建新场景见 [目录工具](../../tools/prologue_modeling/w22/README.md#逐条程序生成记录离线可单独使用)。

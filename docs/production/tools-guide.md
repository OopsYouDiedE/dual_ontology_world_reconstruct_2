# 工具图解：关卡搭建、物品属性与关卡检视

本页截图都是实机窗口截的。

> 注：旧版独立编辑器 `BuildingSimulator.tscn` 与组件库 `ComponentLibrary.tscn` 已下线，由 Godot 原生插件 `addons/archbuilder/` 取代（见第 4–6 节）；对应的旧章节、截图与截图脚本 `tool_tour_capture.gd` 已一并移除。

## 总览：一件物品从搭建到进游戏

| 步骤 | 工具 | 产出 |
|---|---|---|
| 1. 搭房间：墙、地面、门窗、楼梯、家具 | **ArchBuilder** 原生插件（`addons/archbuilder/`） | 建筑文档 JSON/YAML，可导出 Godot 场景 |
| 2. 摆物品并配置属性，包括可交互属性 | Godot 检视器 + `AcademyInteractable` 节点（旧组件库已下线） | 候选场景，物品上带 `Interactable` 节点 |
| 3. 写进关卡 | 关卡清单（`AcademyLevelBase`）的 `objects[]` / `interactables[]` | 运行时自动生成物品和交互点 |
| 4. 进游戏查看 | 关卡运行时（统一交互 UI）+ **F2 蓝图检视器** / `python tools/inspect/inspect_level.py` | 实机提示、设计清单、门禁结果 |

关卡与编辑器读的是同一份物品目录（`ComponentFactory.load_catalog()`）。物品只存数据，提示框由所在关卡的运行时统一绘制。

---


## 1. 物品进游戏后的样子

关卡清单里写的物品（`objects[]`，可带 `interaction: {from_catalog = true, action_id = ...}`）和交互点（`interactables[]`），都会生成 `AcademyInteractable` 节点。交互 UI 只读取这些节点发布的数据。

| C+ 集合式（右下角语境条） | 底特律分散式（物品上的菱形热点） |
|---|---|
| ![C+](media/tools/05_level_runtime_prompt.jpg) | ![底特律](media/tools/05b_level_runtime_detroit.jpg) |

同一份场景数据，按 **V** 键在两种样式之间切换。左边的木箱就是用 `from_catalog` 挂上交互的目录物品。走近、并且准星对准时，它会进入“当前选择”状态，按 **E** 执行；同一件物品有多个动作时，用滚轮或 `1-4` 切换。

公共大厅用的是同一套运行时：

| 大厅 · C+ | 大厅 · 底特律 |
|---|---|
| ![大厅 C+](media/tools/07_hall_cplus.jpg) | ![大厅底特律](media/tools/08_hall_detroit.jpg) |

---

## 2. 关卡检视

### F2 蓝图检视器（游戏内）

基于 `AcademyLevelBase` 的关卡在运行时按 **F2**，或在关卡提供的检视入口（如长廊 3.6 的黑板）打开：

![F2 蓝图检视器](media/tools/06_level_f2_inspector.jpg)

左侧面板依次列出：校验结果（认知防火墙 / 家具库 / AI 前摇）、能力开关、1. 场景物体、2. 可交互点（包括物品自带的交互）、3. 触发方式、4. 台词清单、5. AI 动作路线。场景里同时会画出队友 AI 路线、路径点和动作标签；橙色点表示“误踩规则前摇”。

### 单命令检视 + 统一架构门禁（命令行）

```powershell
python tools/inspect/inspect_level.py --scene r01
```

`--scene` 可选 `hall`、`r01`、`expedition`。输出依次是：当前关卡、运行管线、能力开关、**依赖唯一门禁**、**统一架构门禁**（有违规时逐条列出文件和行号）、门拓扑、物体、可交互候选（带三态）、AI 路线。加 `--json` 输出原始数据。

完整的分层规则见 [统一契约](../design/unified-level-ui-and-render-contract.md)。

---

## 3. 现状：关卡结构接入进度

2026-11-28 盘点：关卡**家具**大多已走统一家具库（`AcademyFurnitureCatalog` → `ComponentFactory`），但**建筑结构**（墙、地面、门窗、拱顶）基本都是各关卡自己用代码或其他格式搭的，没有读 ArchBuilder 文档。

| 关卡 | 结构从哪来 | 家具从哪来 | 读 ArchBuilder 文档 |
|---|---|---|---|
| 公共大厅（FirstWatch 营地） | **已迁入（2026-11-28）**：`levels/_shared/structures/public_nave.tscn` 里的 154 个可编辑构件（拱顶、柱、窗间、山墙玫瑰窗、高侧窗、地面、灯、傅科摆、家具），见第 7 节 | 统一家具库，作为 `HallFurniture3D` 节点摆在场景里 | 是（场景即数据） |
| 战役房间（clinic、dining、lecture、service_stair、valve_gallery） | **已完整迁入（2026-11-29）**：`levels/_shared/structures/*.tscn` 里有墙、地面、锚点、机关插槽 `StageSocket3D`、房间灯 `RoomLight3D`；机关是 `levels/_shared/stages/<关卡类型>.tscn` 独立场景 | 锚点的 `model` 字段走统一家具库（床、桌、椅、柜、落地灯 `floor_lamp`、盆栽 `potted_plant`），不再有剪影占位 | 是（场景即数据） |
| Expedition-01 | `ExpeditionKit.gd` / `Masonry.gd` 代码拼方块 | 主要手写，只有书架走家具库 | 否 |
| 第一章 R01 | `Chapter1R01Level.gd` 里一块地板两面墙的占位 | 关卡清单 `objects[]` 走家具库 | 否 |

旧桥接代码（厨房 `HotKitchen.gd`、`RoomBlockout.gd`、`WallPathGeometry`）已随清理下线，新房间直接用 ArchBuilder 构件搭建。


### 战役房间与机关：在编辑器里看到的就是游戏里的

| 想改什么 | 打开哪个场景 | 改哪里 |
|---|---|---|
| 房间的墙、地面、门 | `levels/_shared/structures/<房间>.tscn` | 墙与地面节点（2D/3D 都能拖） |
| 家具 | 同上，`Anchors` 下带 `model` 的锚点 | 拖动或旋转锚点；检视器里 `Model` 组换家具（下拉列出统一家具库的全部条目）、材质预设和参数 |
| 机关放在哪 | 同上，`StageSocket` 节点 | 拖动或旋转（机关正面朝 +Z，玩家出生在正面 2.2 m 处）；`preview_stage` 下拉选一种关卡类型，在房间里直接预览该机关（仅编辑器内显示，不会保存进房间） |
| 灯 | 同上，`RoomLights` 下的 `RoomLight3D` | 位置、范围、颜色；`kind`：lamp 随关卡氛围变色，window 跟时间光，hearth 闪烁，fill 保持原样 |
| 机关本身（模型、铭牌、聚光灯、碰撞、三个交互点、幸存者站位） | `levels/_shared/stages/<关卡类型>.tscn` | 直接改节点；`Targets/Approach0–2` 是三个交互点 |

种子只决定“哪个房间配哪种机关”，运行时把对应机关场景装进房间的 `StageSocket`，随运行变化的只有铭牌上的变体文字和来访幸存者。路线门牌与门仍按种子在运行时生成。迁移是一次性的，之后以场景为准（迁移脚本已执行并删除，见提交历史）；回归测试是 `tests/gameplay/room_scene_test.gd`。单独按 F6 运行任一结构场景，会自动加上统一渲染管线和自由相机预览（`StructurePreview.gd`）。

## 4. 在 Godot 编辑器里编辑公共大厅

大厅不再由代码生成：打开 `levels/_shared/structures/public_nave.tscn`，`PublicHallGothic` 节点下就是整座大厅的构件。选中任何一个，在检视器里改参数、用移动手柄挪位置，保存后进游戏即生效。

![Godot 编辑器里的公共大厅：选中西侧第一个窗间，检视器显示 Length / Inward / Variant / Window Top 等参数](media/tools/11_hall_in_godot_editor.jpg)

| 分组 | 构件（`world/hall/`） | 可调参数举例 |
|---|---|---|
| `Nave` | 三层立面，开间 4.00 m × 5：`GothicPier3D` 束柱 ×12（径 0.72 m，深色大理石柱身，柱头 3.40 m，附墙细柱升到 8.20 m）、`GothicNaveArcade3D` 主拱（0–5.60 m，净跨 3.28 m，拱尖 5.25 m，原点在开间起点的柱心线地面）、`GothicTriforium3D` 楼廊（5.60–7.70 m，两组双联小拱 + 四叶饰，原点在楼廊窗台的开间中心）、`GothicClerestory3D` 高侧三联窗（7.70–10.60 m，窗花靠外、墙内斜面窗洞，原点同上）、`GothicVault3D` 四分肋拱顶（中殿 8.20 → 12.60 m；侧廊 3.40 → 5.10 m，同一个类换参数）、`Aisles` 侧廊：`GothicAisleWall3D` 外墙（厚 0.85 m，护墙板 1.40 m，每跨选窗 / 门 / 实墙）+ `GothicLancetBay3D` 双联彩窗（窗台 1.50 m，装在外侧）、`GothicEndWall3D` 端墙、`GothicPortal3D` 门廊、`GothicGableWall3D` 山花、`GothicRoseWindow3D` 玫瑰窗、`GothicBlindArcade3D` 端墙盲拱廊 | 尺寸、开间数、朝向、标高、彩窗贴图与分格、开口类型；两翼（宿舍、食堂）在侧廊外，经 1.8 m 拱门进出 |
| `Floor` | `NavePaving3D` 分格石带、`HallRug3D` 走道与地毯 | 尺寸、避让区、厚度、包边材质 |
| `FoucaultPendulum` | `FoucaultPendulum3D`（含地面刻度盘） | 悬挂高度、刻度盘格数、是否漂移、编辑器里预览摆动 |
| `Lighting` | `HallLantern3D` 吊灯、`HallFloorLamp3D` 落地灯、`HallLight3D` 光池 / 日光补光 / 常亮补光 | 亮度、范围、白天/夜晚亮度 |
| 各功能区 | `HallFurniture3D`（家具库配方或 GLB）、`HallCot3D`、`HallBox3D` | 配方、参数、材质预设、占地（自动生成碰撞并阻挡寻路） |
| `Anchors` | `LevelAnchor3D`：`spawn`、`cot`、`north_gate`、`lectern` | 位置（出生点、醒来床位、北门、值班书案） |

验证：`tests/levels/hall/hall_parity_test.gd` 把场景与原程序化大厅逐个比对，2259 个网格、1212 个碰撞体、28 盏灯、23 个占地全部一致（唯一差异是书架书脊颜色的循环顺序，原版依赖引擎运行时的节点编号）。改造前后实机对比：

![左：原程序化大厅；右：构件场景。上起：中殿、北侧书房与客厅、西翼宿舍、东翼餐厅](media/tools/10_hall_before_after.jpg)

## 5. 在 Godot 编辑器里搭关卡：平面、3D 手柄、柱拱组合、触发器与动画

所有构件都继承 `StructurePiece3D`（`world/structure/`），3D 视口、Godot 自带的 **2D 标签**和检视器改的是同一组导出参数，保存即生效；每次拖动都是一步撤销。

### 三种编辑方式

| 方式 | 怎么用 | 说明 |
|---|---|---|
| 3D 视口 | 直接点构件（点到它生成的任何网格都会选中构件本身）；选中后出现橙色轮廓与手柄 | 墙/拱/楼梯/柱廊两端、地面顶点、门窗位置、柱半径、触发器/站位角点都能拖；手柄在水平面上移动，吸附结构网格和邻居的吸附点（按住 Alt 关闭）；用移动工具挪整个构件时，端点靠近邻居 0.2 m 内会自动贴上（`LevelStructure3D.editor_magnet`） |
| 2D 标签 | 打开含 `LevelStructure3D` 的场景后切到 2D：平面图直接画在 2D 视口上（1 m = 20 像素，X 向右、Z 向下）；左键选 / 拖 / 框选（规则见下方段落）；空格 + 左键拖动交给 Godot 自己的平移，滚轮缩放和中键平移也沿用 Godot；在 2D 里点选会停留在 2D | 2D 工具栏多出「关卡平面」一组按钮：网格 0.05–1 m、吸附开关，工具：选择 V、墙 W（连续画）、地面 F（拖矩形）、门 D、窗 N（点在墙上）、柱 C、拱 A、柱廊 L、楼梯 S、触发器 T、站位 B、移动体 M、锚点 K；Del 删除、R / Shift+R 旋转 90°、Ctrl+D 复制、Ctrl+单击边加顶点或单击顶点/门窗删除、G 吸附开关、Esc 或右键结束画墙；拖动中按右键或 Esc 取消拖动 |
| 检视器 | 选中后改参数 | 所有尺寸、剖面、材质键、动作列表都在这里 |

Godot 的 2D 编辑器本身只显示 2D 节点，关卡结构是 3D 节点，所以平面图由插件画上去（`addons/archbuilder/plan_view.gd`）。平面图上的显示与 3D 不同（例如门画成开启弧线、楼梯画踏步线、移动体用虚线画出打开后的位置），这是有意的：两边是同一份节点数据的两种视图。

2D 平面的选择与拖动（`addons/archbuilder/plan_view.gd`）：在空白处按住左键拖动才出现选框，拖动超过 4 像素才算拖动；拖动过程中不改变选择，松开左键才提交。左→右拖（蓝色实线框）只选中完全被框住的构件；右→左拖（绿色虚线框）选中轮廓被框碰到的构件，所以整块地面只有框碰到它的边时才会被选中。松开时按住 Shift 为加选 / 减选（已选中的被取消，未选中的加入）。单击空白处（没有拖动）清空选择；按住 Shift 单击空白不清空。多选后单击其中一个构件（不拖动）只保留这一个；按住拖动则整体移动，一次拖动是一个撤销步。框选或 Shift 加选的全部构件都进入编辑器选择（检查器里是多节点编辑），平面仍然接管鼠标。细墙、路线这类很窄的图形，点在轮廓线 6 像素以内即可选中；路线（折线）优先于它下面的地面。拖动中按右键或 Esc 取消：框选直接取消，移动 / 手柄拖动恢复原位；没有可取消的东西时 Esc 交还给 Godot。如果松开鼠标发生在 2D 视口之外（切窗口、移到别的面板），下一次鼠标移动时自动结束拖动：已完成的移动保留为一个撤销步，未完成的选框或矩形丢弃。

### 新构件

| 构件 | 作用 | 主要参数 |
|---|---|---|
| `StructureColumn3D` 柱 | 柱础、柱身、柱头与碰撞；圆心是吸附点 | 样式（圆/方/八角/束柱）、半径、高度、柱础/柱头高度、材质键 |
| `StructureArch3D` 拱 | 两点之间的拱，可带门柱与拱肩填充 | 剖面（圆/尖/弧/平）、起拱高、矢高、拱圈厚、墙厚、门柱、填充到 |
| `Colonnade3D` 柱廊 | 一个节点生成一排柱子和拱 | 开间数、柱样式/半径/高、拱剖面/矢高比、拱圈、墙厚、填充 |
| `StructureAssembly3D` 结构组 | 把任意构件组合成一个，挑选成员属性暴露为自己的「参数/名字」 | 在「关卡结构」面板选成员与属性→暴露；同名参数一起驱动；「存为组件场景」保存到 `world/assemblies/` 并换成实例，各实例保留自己的参数值 |
| `SmartStair3D` 楼梯、`LevelStation3D` 站位 | 现在也是 `StructurePiece3D`，有平面手柄 | 起止点、宽度；占地尺寸 |
| `LevelTrigger3D` 触发器 | 区域进入/离开、按 E 交互、关卡开始时、由脚本触发 | 区域尺寸、触发对象组（默认 `player`）、只触发一次、动作列表；清单字段（条件、效果、`action_id`、台词 id） |
| `LevelMover3D` 移动体 | 把它下面的节点在静止姿态与打开姿态之间移动：闸门、升降台、旋转门 | 打开偏移/旋转、时长、缓动、单次或往返循环、自动播放；`preview` 滑条在编辑器里预览，保存时自动复位 |

### 触发器动作（检视器里 `actions` → 新建）

| 动作 | 做什么 |
|---|---|
| `SetPropertyAction` | 设置节点属性（支持 `position:y` 这类子属性；值写成 `1.5`、`true`、`Vector3(0, 2, 0)`） |
| `TweenPropertyAction` | 把属性在一段时间内动画到目标值（可相对、可等待完成） |
| `PlayAnimationAction` | 播放 AnimationPlayer 里的动画（用 Godot 自带的动画面板制作） |
| `MoverAction` | 打开 / 关闭 / 切换 / 播放一个移动体 |
| `CallMethodAction` | 调用节点方法 |
| `LevelEventAction` | 发 `action_id` 给关卡（`AcademyLevelBase._on_level_action`）、设置解锁标记、播放已声明的台词 |

动作按顺序执行，每个可设延迟。触发器会自动进入关卡清单（`AcademyLevelBase` 把结构里的 `LevelTrigger3D` 合并进 `triggers[]`，照常过 `AcademyLevelAudit` 和 F2 蓝图），结构根节点同时发出 `trigger_fired(trigger_id, action_id, ctx)`。

### 性能与点选的修复

| 问题 | 原因 | 修复 |
|---|---|---|
| 3D 视口里点物体没反应 | Godot 只给「属于当前场景」的节点建可点选的 gizmo；构件运行时生成的网格没有 owner | 插件把生成的网格过继给所属构件（`structure_adopt.gd`）：点网格即选中构件；场景树里不显示，也不会被保存 |
| 切换场景标签卡顿约 0.9 秒 | 场景离开树时，每个构件都重建一次邻居索引（154 个构件 × 5500 个节点） | 改为在下一次重建时统一处理，整个场景离开时什么都不做：0.9 s → 4 ms |
| 每次点选都卡一下 | 面板在每次选择变化时遍历整个结构生成统计 | 改为每帧最多刷新一次，只显示缓存的统计 |

验证：`tests/addons/structure_editor_test.gd`（柱、拱、柱廊、结构组参数、楼梯/站位/门窗/地面顶点手柄、触发器动作链、移动体、清单审计、点选过继、退出耗时），以及下方实机截图。

实机截图（真实编辑器窗口，`--archbuilder-editor-capture`）：

![在公共大厅 3D 视口中央模拟一次鼠标单击：选中的是拱顶构件 Vault（GothicVault3D），检视器显示它的参数](media/tools/12_click_selects_piece.jpg)

![2D 标签里的公共大厅：203 个构件、墙与门洞、锚点标签；2D 工具栏多出「关卡平面」工具；模拟单击西侧束柱 PierW1 后选中它并停留在 2D](media/tools/13_plan_tab_hall.jpg)

![新构件在 3D 视口：四跨尖拱柱廊（选中，两端手柄）、半圆拱、束柱、楼梯、墙上的门窗洞、绿色触发区与闸门移动体](media/tools/14_columns_arches_triggers_3d.jpg)

![同一结构在 2D 标签里：门的开启弧线、窗、楼梯踏步、柱、触发区（绿色虚线）、闸门；选中的墙显示端点与门窗手柄](media/tools/15_plan_tab_tools.jpg)

命令行实机检视：`Godot --editor --path . -- --archbuilder-editor-capture=<scene.tscn>,<out.jpg>[,<node path>[,<view>]]`。`view` 可取 `3d`（默认）、`2d`（2D 标签里的平面）、`pick`（点击 3D 视口中央并报告选中）、`auto`、`autofit`、`ui` / `uicheck`（面板巡检，见 6.4），以及 `box`：在真实编辑器的 2D 标签里用真实鼠标事件做一次框选自检（如 `--archbuilder-editor-capture=<scene.tscn>,<out.jpg>,,box`），输出一行 `box2d before=… during=… banding=… after=… expected=… editor=… lost_release_ended=… click_empty=…`，并另存一张拖动中的截图 `<out>_drag.jpg`。

## 6. 编辑器 UI 改进与演示长廊

### 6.1 2D 平面与面板的改进

| 改进 | 说明 |
|---|---|
| 工具栏分组 | 「关卡平面」按用途分为：选择、绘制（墙 / 地面 / 楼梯 / 门 / 窗）、构件（柱 / 拱 / 柱廊）、玩法（触发器 / 移动体 / 站位 / 锚点 / 注释）、网格与吸附、适配 / 帮助 |
| 帮助卡（F1 或「帮助」） | 平面左下角说明当前工具的步骤；选中一个构件时改为说明它的手柄、快捷键和常用参数。文字来自 `addons/archbuilder/piece_help.gd`，面板卡片、按钮提示和长廊说明牌也用这一份 |
| 尺寸标注 | 选中的墙、拱、柱廊、楼梯显示长度（柱廊加开间数，楼梯加升高），柱显示半径，矩形类显示宽 × 深 |
| 手柄反馈 | 鼠标停在手柄上时手柄放大，并显示名字：起点、终点、半径、角点、门 1、窗 2、顶点 3 等 |
| 吸附提示 | 吸到其他构件的吸附点（柱心、墙端、柱廊柱位）时，显示青色圆圈 |
| 方向键微移 | 按一个网格步长移动选中构件，Shift 时 ×4，每次一步撤销 |
| 适配视图 | 按 Home 或点「适配」，平面图铺满 2D 视口；Home 在有选中时只框选中构件 |
| 高度切片 | 2D 视口左侧的「切片高度」面板（滑条、数值框、开关；PgUp / PgDn 每次 ±0.25 m）。平面图在这个高度被水平切开：几何穿过切片高度的构件正常着色，可以点选、悬停和框选；其余构件显示为灰色，鼠标不会选中。默认 1.2 m；关掉开关后所有构件都可以选 |
| 注释牌 `LevelNote3D`（O） | 写在关卡里的说明牌：平面上显示标题卡，3D 里是立牌；默认只在编辑器显示，`show_in_game` 打开后运行时也显示 |
| 面板「关卡结构」 | 见 6.4：标题行、三段切换、添加前预览、唯一的主按钮「添加到场景」 |

### 6.2 打开房间场景时视口是空的（已修复）

`levels/_shared/structures/` 下的诊疗室、餐厅、门厅、讲堂、客厅、服务楼梯、阀门廊都在使用中：战役里每个房间都由 `FirstWatch.gd` 按房型加载这些场景，所以不能删。它们的墙和地面在 12–21 m 处，而 Godot 默认的编辑器镜头绕原点转、离原点只有 4 m，所以打开后什么也看不到。

插件现在会在打开结构场景时检查。如果整个结构都不在镜头里，或者这个场景的镜头从来没有动过，就自动对准整个结构。Godot 没有给插件开放直接设置镜头的接口，具体做法如下：

1. 在结构中心放一个临时标记；
2. 用 3D 视图自带的「聚焦选中」把镜头中心移过去；
3. 模拟滚轮把镜头拉远，直到包围盒全部进入画面。

第一次切到 2D 时同理：如果平面图不在视口里，就自动执行「适配」。

![诊疗室打开即对准整个房间（以前镜头停在原点，画面是空的）](media/tools/21_room_auto_framed.jpg)

### 6.3 演示长廊

打开方式：「关卡结构」面板 →「打开演示长廊」，或直接打开 `world/building/gallery/StructureGallery.tscn`。仿照 UE 的 Content Examples：四个展厅沿一条入口走廊排开，每个编号展台演示一项内容，有一块说明牌、并排的样例和会动的演示（`GalleryDemo3D`）。

全程同一套界面、同一种搭法：

- **界面**：长廊按正式关卡运行。根节点下的 `Level` 节点是 `GalleryLevel`（继承 `AcademyLevelBase`），所以和所有关卡一样：清单要过审计，渲染走 `bootstrap_viewport`，交互用统一 HUD（双模三态），台词走底部字幕，队友和物体一样用 E 交互（Q 叫队友），F2 打开蓝图。每个演示本身也是 `AcademyInteractable`，按 E 走的就是这套 HUD。
- **搭法**：展台全部用 `build_gallery.gd` 生成，由结构构件节点组成，编辑器里可以直接拖手柄。家具、可交互点、台词和 AI 路线写在关卡清单里。

| 展厅 | 编号 | 内容 |
|---|---|---|
| 第一部分 · 关卡搭建 | 1.1–1.11 | 墙与门洞、地面、柱、拱、柱廊、**窗户与花窗**、楼梯、结构组、触发器与移动体、站位与锚点、2D 平面 |
| 第二部分 · 渲染器 | 2.1–2.10 | 项目里用到的所有渲染器（见下表） |
| 第三部分 · 统一界面 | 3.1–3.6 | 交互三态、两种界面风格（V）、一物多动作、字幕与语音、解锁条件、F2 蓝图与 Q 叫队友 |
| 第四部分 · 指挥队友 | 4.1–4.6 | 霍铎和物体用同一套交互，命令是他身上的热点：跟随 / 等待、去那里、拉闸、前摇与喊停、听取建议、F2 里的 AI 路线 |

演示有三种：

| 演示 | 做什么 |
|---|---|
| 轮换 | 每隔几秒换一个参数值或一组预设，比如柱的样式、渲染器的开关组合、样品的材质预设 |
| 扫动 | 让数值来回变化，比如墙高、结构组的「参数/高度」，或者调用 `apply_hour` 扫动时间 |
| 拆解 | 把构件生成的部件拉开再合上 |

全屏效果（统一舞台、墨线、本质偏移、区域氛围、屏幕反馈）会改变整个画面，所以设了 `active_area`：参观者站进展台并面向它时才开始演示，离开后自动复原。

#### 1.6 窗户与花窗

| 位置 | 内容 |
|---|---|
| 后墙 | 第一章的花窗套件：成对尖券窗衬板 `RecipeGothicLancetBay` 和辐射花窗 `RecipeGothicRoseWindow`（演示：轮换辐条数 8 / 12 / 16） |
| 左墙 | 拱窗 `RecipeArchedWindow` 和圆窗 `RecipeRoundWindow`。它们是墙的子节点，墙按窗的轮廓自动开洞（演示：轮换拱窗窗格列数） |
| 右墙 | 哥特圆窗 `GothicOculus3D` |

彩窗玻璃、光柱和时间光在 2.10 展示。

#### 第二部分：渲染器

| 编号 | 渲染器 | 演示 |
|---|---|---|
| 2.1 | 统一舞台 `AcademyStage`（Filmic、SSAO、SDFGI、辉光、雾） | 依次关掉 SDFGI、SSAO、辉光、雾，最后全部关闭 |
| 2.2 | 墨线描边 `HallInk` | 默认、关闭、粗线三档 |
| 2.3 | 本质偏移 `EssenceShift` | 关，以及 instability 0.25 / 0.55 / 0.9 |
| 2.4 | 区域氛围 `atmosphere_for` | arcade / archive / shaft / underdeck，加一档暗室 0.8（雾密度 ×6，便于看清） |
| 2.5 | 屏幕反馈 `NightVeil` | fracture 碎裂 / rainfall 雨幕 / unrest 不安 |
| 2.6 | 三渲二表面 `HallFinish` | 左边是 StandardMaterial3D 对照；右边轮换石灰、胡桃木、红毯、拱顶淡彩，最后一档关掉色阶 |
| 2.7 | 平涂 `PaintedSurface` / PBR 预设 / 厨房 `AcademyTile`、`KitchenFinish` | 三个样品各自轮换 |
| 2.8 | 家具精修 `AcademyFurnitureCatalog` | 九种材质预设；桌椅、烛台、书架是清单里的目录件 |
| 2.9 | 角色 Toon `ProductionCast` | 轮换霍铎、侦探、奎尔、卢西安 |
| 2.10 | 彩窗玻璃与时间光（`GothicLancetBay3D`、`GothicOculus3D`） | 时间从凌晨 4 点扫到正午，再扫回去 |

所有样品都是同一个构件 `GallerySample3D`：用 `kind` 选渲染器，`variant` 选预设。它和结构构件一样在编辑器里生成，所见即运行时所得。

#### 第三、四部分：统一界面与指挥队友

- 第三部分用的家具和可交互点都写在 `GalleryLevel` 的清单里，和正式关卡一样声明。例如 3.5：拉下闸杆后置位 flag，木箱的「打开」热点这时才出现。
- 第四部分的霍铎是 `GalleryTeammate`，模型用 `ProductionCast.attach_hero(…, "hale")` 加载。项目里原本没有可复用的队友类，Expedition 里的霍铎是手写的，所以长廊自带一个最小实现。他接受这些命令：
  - 跟随、等待、去那里（你视线中心对着的地面）；
  - 拉闸：先说出打算，倒数 3 秒，再拉下闸杆开门；
  - 检查那盏灯：4 秒前摇，期间下令「停下！」能拦住他，不拦灯就变红；
  - 听取建议：读你面前展台的说明牌。
- 每个有风险的动作至少有 3 秒前摇，和 `AcademyLevelAudit` 对 AI 路线的要求一致。他的路线写在清单的 `ai_routes` 里，按 F2 能看到。

#### 使用方式

| 怎么用 | 说明 |
|---|---|
| 在编辑器里 | 长廊就是一个普通的 `LevelStructure3D` 场景：点任何构件都能拖手柄，也可以切到 2D 标签看平面。演示只在运行时动 |
| 运行（F6） | WASD 走动，单击窗口后鼠标环视，Esc 释放，Shift 快走。其余是统一界面：E 交互，V 切换界面风格，Q 叫队友，F2 打开蓝图。长廊专用键：`[` / `]` 上一个 / 下一个展台，PgUp / PgDn 换展厅。走到展台前会弹出提示条，显示展台编号和名字 |
| 重新生成 | `Godot --headless --path . -s res://world/building/gallery/build_gallery.gd`。说明牌文字也在这个文件里；布局常量在 `GalleryLayout.gd` |

验证：`tests/world/structure_gallery_test.gd` 共 74 项，覆盖：

- 33 块说明牌；
- 每个演示都能找到目标，轮换的每个值或预设都能写进去；
- 全屏演示只在站进展台时运行，离开后复原；
- 拱窗和圆窗会在墙上开出轮廓洞口；
- 窗构件随时间变亮变暗；
- 所有样品种类都能生成；
- 第三部分的交互、解锁和 E 键路径；
- 霍铎的每一条命令，以及喊停。

另外在真实窗口里逐个展台截图检查过。截图中发现并修复了两个问题：全屏后处理会盖掉说明牌文字（已把长廊文字的绘制顺序排到后处理之后），以及看对面展台时 HUD 会锁到身后的演示。

![长廊俯瞰：四个展厅沿左侧入口走廊排开，自上而下依次是关卡搭建、渲染器、统一界面、指挥队友](media/tools/16_gallery_overview.jpg)

![入口：第一部分的标题和说明牌，走道两侧是展台](media/tools/22_gallery_entrance.jpg)

![1.6 窗户与花窗：后墙是成对尖券窗和 16 辐花窗，左墙是自动开洞的圆窗，右墙是哥特圆窗](media/tools/23_gallery_windows.jpg)

![2.10 彩窗玻璃与时间光：正午时尖券窗开间的彩窗与右侧圆窗](media/tools/24_gallery_stained_glass_noon.jpg)

![2.8 家具精修：前面的样品轮换九种预设，后面是清单里的目录家具](media/tools/25_gallery_furniture.jpg)

![3.3 一物多动作，Detroit 分布式界面：四个热点各自标在书架上](media/tools/26_gallery_ui_detroit.jpg)

![4.1 按 Q 叫霍铎：他的命令（跟随我、去那里、拉闸、检查那盏灯、听取建议）作为一组热点出现在交互界面里](media/tools/35_gallery_hale_orders.jpg)

![4.3 让队友操作机关：霍铎在闸杆前倒数「拉闸 1.8 s」，底部字幕是他的台词](media/tools/28_gallery_telegraph.jpg)

![F2 蓝图检视：本关物体、交互点与审计结果；3D 里的蓝线是霍铎的 AI 路线](media/tools/29_gallery_f2.jpg)

![编辑器 2D 标签里的长廊平面：选中长墙后，显示 8.00 m 尺寸标注、端点和门窗手柄；左下角是帮助卡，右侧面板是同一份说明卡](media/tools/19_gallery_plan_help_card.jpg)

![编辑器 3D 视口：第一次打开长廊时自动对准整个长廊](media/tools/20_gallery_editor_3d.jpg)

### 6.4 「关卡结构」面板：先预览，再添加

面板默认停在编辑器右侧，与「检视器」「历史记录」同一栏。从上到下按主次排列：

| 区域 | 内容 |
|---|---|
| 标题行 | 结构名；「2D 平面」按钮；「⋯」菜单里是不常用的「打开演示长廊」「重建结构」「新建结构根」 |
| 状态 | 一行构件统计，一行当前选中（如「已选 1 个：墙「S_Duty」」）；「怎么改它」默认折叠，展开是该构件的手柄、快捷键和常用参数 |
| 三段切换 | 结构（墙 / 地面 / 楼梯 / 柱 / 拱 / 柱廊）、机关与标记（触发器 / 移动体 / 站位 / 锚点 / 注释）、目录（按类别和搜索找家具与器物）。当前段和当前选中的磁贴有亮边 |
| 预览 | 单击一个磁贴或目录项，只在这里显示它：慢速转动的实物渲染（与真正添加用的是同一个工厂函数）、名字、宽 × 深 × 高（米）和一两句用途。场景不变 |
| 落点 | 一行文字写明会放在哪里：选中构件旁边，或地块中央，带 X / Z 坐标。同时 2D 平面上在落点处画一个薄荷色虚线轮廓，标着「待添加 · 墙」 |
| 主按钮 | 蓝色的「添加到场景」是面板上唯一的强调色按钮；没有选要加的东西时不可用，下方说明原因。旁边的「去 2D 里画」切到 2D 标签并选好对应的绘制工具 |
| 组合结构 | 选中两个以上构件时自动展开：「组合选中」「存为组件场景」和暴露参数 |

操作约定两侧面板一致：单击预览，双击直接添加，再点一次或按 Esc 取消；每次添加是一步撤销，添加后自动选中新节点。

![「关卡结构」面板：选中「墙」磁贴后的预览、尺寸、落点和主按钮](media/tools/40_structure_dock_preview.png)

![整个编辑器：右侧是「关卡结构」，左下是「环境场」，2D 平面左上角的薄荷色虚线是待添加的墙的落点](media/tools/42_editor_docks_ghost.jpg)

**历史记录里的名字。** 插件的每个操作在 Godot 自带的「历史记录」面板里都是「动词 + 对象」，对象带类型和节点名，例如：添加墙「Wall」、移动地面「Floor」、拖动墙「Wall」的终点、在墙「Wall」上开门、给地面「Floor」加一个顶点、反向旋转墙「Wall」90°、把选中的 2 个构件组合为结构组、添加气囊「GaussPocket」、上移路拍「Archive_Lamp」。名字由 `structure_ops.gd` 的 `describe()` 生成。

**用实机截图检查面板。** `view` 取 `ui` 时，插件在真实编辑器里把两侧面板的每一页、每一种构件的预览都截一遍（PNG，按面板裁切），存到 `<out>` 同目录，文件名以 `<out>_structure_` 和 `<out>_env_` 开头：

```
Godot --editor --path . -- "--archbuilder-editor-capture=res://levels/sandbox/rule_env_testbed.tscn,res://.runtime/ui_tour/editor.jpg,Walls/S_Duty,ui"
```

同时输出两行自检：`TOUR_STRUCTURE_CHECK`（用鼠标和键盘事件点右侧面板：单击只预览、再点取消、Esc 取消、双击添加并落在落点、主按钮添加后的轮廓与虚线一致、目录件添加、每步都能撤销）和 `TOUR_ENV_CHECK`（左侧面板的添加、路拍限制、路线增删移）。每个 `TOUR_KIND` 行报告一种构件在预览画框里的范围。`view` 取 `uicheck` 只跑右侧的输入自检和历史名，不截图。巡检结束时场景恢复原状，不保存。

## 7. 环境场、规则与怪谈测试屋

依据：[认知防火墙与底层公理](../design/initial-rules-and-epistemic-firewall.md) 第四至六节、[编辑器场结构计划](../design/editor-field-structure-plan.md)。器物不写怪谈开关，只读所在位置的环境采样 `EnvSample`；采样器 `AcademyEnvironmentSystem` 在编辑器和游戏里是同一个，所以编辑器里看到的场就是运行时的场。

### 构件

| 类别 | 节点 | 作用 | 在编辑器里怎么改 |
|---|---|---|---|
| 场源 | `EnvGaussPocket3D` 气囊 | 干燥室内透明的局部浓团（规则 04） | 半径手柄；`peak` / `sigma` / `centre_height` |
| | `EnvLeakSource3D` 渗漏 | 门缝渗漏、漂流物（`salt`、`drift_item`） | 衰减半径手柄 |
| | `EnvFloorTide3D` 地潮 | 贴地浓层上沿；潮湿时显成白雾（规则 01） | 多边形顶点；`start_height` / `rise_rate`（≤ 0.05 m/s，P5） |
| | `EnvMetricZone3D` 度量区 | 等效重力、时间流速、玻璃迟滞 | 多边形；`hall_pendulum_period` 直接按摆的周期填 g |
| | `EnvBoundaryEmitter3D` 边界声源 | 汽笛 / 涛声的脉冲、潮汐、常驻；关联窗户与百叶窗（H2） | 半径手柄；`window_path` / `shutter_path` |
| | `EnvAnchorZone3D` 锚定区 | 未锚定子图：整点重排、体积守恒、承重墙（H4 / H6） | 多边形；`bearing_walls` / `shuffle_nodes`；`preview_chime` 预演（不保存） |
| | `EnvLoopCorridor3D` 重复走廊 | 拓扑循环（规则 03） | 终点手柄改段长 |
| | `CustodianPresence3D` 代管者 | 无主影子、玻璃里的人、门口尾迹（05 / 06 / 07） | 路线点手柄 |
| | `EnvClimate3D` 气候 | 每关一个：开局时刻、时间比例（P1）、昼夜、危险阶段 | 检视器 |
| | `EnvVolumeItem3D` 体积标签 | 挂在可拿的家具下：单手 / 双手 / 两人（P2） | `volume_class` |
| 器物 | `LanternFlame3D` 提灯焰 | 发白看 φ，倒向看「风 + k·(−∇φ)」 | — |
| | `CorridorClock3D` 走廊挂钟 | 只在与主钟楼对照时显出 `time_rate`（08） | — |
| | `GlassPane3D` 玻璃 | 自带反射相机，能拍到只在玻璃里的图层（06） | `size`、`exterior` |
| | `EnvLatch3D` 铜门闩 | 挂在门（`LevelMover3D`）下，尾迹压开弹簧（07） | — |
| | `FoucaultPendulum3D` 傅科摆 | 周期 = 2π√(12.24 / g)，偏心来自 g 的水平分量 | 大厅的 8.1 s 来自场景里的 `HallAnchorDrift` 度量区 |
| 角色 | `ActorRoute3D` + `ActorBeat3D` | AI 路线与路拍。路拍的 `hold_sec` 生效：队友走到非失误路拍后停留这么多秒，并播放路拍的 `pose` 片段（examine / listen / watch_plate / peek / ward / signal / interact / repair，默认 examine），`hold_sec = 0` 直接走过。盲区失误按四拍演出（前摇 ≥ 3.0 s）：前摇期间队友做对应动作（04 伸手拧灯芯、05 抬臂指向影子、07 推门、08 抬腕看表），头顶倒计时保留，关卡可选钩子 `actor_focus(actor, rule_id)` 指定他转向的点；后果发生时关卡调用 `collapse(recover_at, down_sec)`，他踉跄、跪倒，起身后自己走回指定位置并发出 `recovered`。队友移动时按真实地面速度播放 walk / run（步行 1.6 m/s，离目标超过 6 m 起跑 4.4 m/s，接近时减速），转身有速率限制 | 拖路拍；自动并入关卡清单、F2 和审计。对应测试 `tests/gameplay/teammate_motion_test.gd` |

### 「环境场」面板

在编辑器左下（与「文件系统」同一栏），「关卡结构」面板在右侧（与「检视器」「历史记录」同一栏）。面板顶部是四个页签，一次只显示一页：

| 页签 | 用法 |
|---|---|
| 看场 | 选通道（下拉里是中文名加符号，如「浓度 φ (phi)」）；下面是该通道的色带图例和量程；「2D 热图」「3D 切片」「探针」是三个开关按钮；切片高度用滑条或四个预设（0.1 鞋面 · 0.8 灯焰 · 1.0 蹲伏口鼻 · 1.55 站立口鼻）；白色短线是提灯会倒向的方向。打开「探针」后在 2D 平面上单击，或选中节点后按「取选中节点的位置」：列出完整采样、由此推出的现象，以及主角和霍铎各自此时成立的规则、盲区、禁止项和应做的事 |
| 时间 | 拖滑条改关卡时间（日照跟着变）；「播放」让时间在编辑器里走；「预演整点重排」让锚定区换位，松开复原；序章 / 正篇切换影响探针里的后果 |
| 添加 | 左边是分组列表（场源、仪器、角色），右边是预览。单击一项只预览、不改场景；预览下方写明落点（选中节点旁边，或路线末尾）；底部的蓝色按钮「添加「气囊」到场景」才真正添加，双击列表项等同于按它；再点一次同一项或按 Esc 取消。路拍必须先选中一条路线或它的路拍，否则按钮不可用并说明原因 |
| 路线 | 每条路线一组，列出各拍的名字、动作和失误前摇；前摇不足 3.0 s 的标红。选中一拍后可上移、下移、删除、后插；没有选中时四个按钮不可用 |

![「环境场」面板的添加页：左侧分组列表，右侧预览与尺寸，下面是落点和主按钮](media/tools/41_env_dock_add.png)

![编辑器 2D 标签里的测试屋平面：场源画成彩色圈和区域，代管者与霍铎的路线是折线；选中档案室气囊时左下角帮助卡和右侧面板显示「环境场源」说明](media/tools/30_env_plan_heatmap.jpg)

截图时可用命令行直接打开热图：`--archbuilder-env=phi,0.8`（与 `--archbuilder-editor-capture=…` 同用）。

### 规则

规则写成类型化 DSL（`gameplay/rulebook/AcademyRuleBook.gd`），启动时由 `RuleDslCompiler` 编译成 `RuleAstRule`，词表在 `framework/rules/RuleVocabulary.gd`。`RuleAstEngine` 的裁决：禁止项全部同时生效；瞬时动作（盖灯、压低视线、合上笔记）一起执行；移动与姿态动作按 01 > 04 > H6 > 06 > 05 > 07 > 03 > 08 取最高者。角色只受自己知道的规则约束，成立但不知道的规则记为「盲区」：霍铎缺 04 / 05 / 07 / 08，踩进去时有 ≥ 3 秒前摇，期间他的交互组只剩一个强制选中的「停下！」。

### 怪谈测试屋

打开 `levels/sandbox/rule_env_testbed.tscn`，F6 运行。十一个房间各触发一条或几条规则：

| 房间 | 规则 | 怎么试 |
|---|---|---|
| 大厅片段 | H1 / 02 | 傅科摆 8.1 s 且偏心；E「对表默数」。西墙外门开着，提灯在风里倒向不算 04 |
| 潮湿走廊 | 01 / 05 | F6 让地潮上涨；代管者沿虚线走，提灯斜前方出现无主影子 |
| 玻璃廊 | 06 / H2 | 倒影慢 0.55 s；西窗汽笛脉冲前窗框先抖 1.8 s，拉下百叶窗挡住视线 |
| 干燥档案室 | 04 / 07 | 桌上提灯发白、倒向；亲手关南门后按 F7 让代管者经过门口 |
| 挂钟房 A / B、值班室 | 08 | 两间挂钟停在同一刻度，这时按 T 看怀表就是违规 |
| 异常区 | H3 / H4 / H6 | 拿走东西要同档补位（补位物在 C2 北侧）；F4 跳到整点前 30 秒，钟声里贴北墙不动 |
| 重复走廊 | 03 | F9 打开后往北走会一再进入同一段，退一段即出 |

按键：WASD 走动，E 交互，Q 叫霍铎，R 提灯，T 怀表，X 压低视线，F2 蓝图；测试面板 F3 序章 / 正篇、F4 跳到整点前 30 秒、F5 立即鸣钟、F6 地潮上涨、F7 代管者经过档案室门、F9 重复走廊、F10 昼夜、F11 霍铎按路线排查、G 把气囊移到准星处。违规或物理后果在序章里是昏迷并重置回 03:38，正篇里显示写明的致死后果。

![档案室：门窗关着、没有雾，桌上的提灯在透明气囊里发白并倒向；右下角是它的两个热点](media/tools/32_testbed_archive_lantern.jpg)

![潮湿走廊：地潮上涨后显成分层白雾，状态行显示守则 01 生效](media/tools/33_testbed_wet_tide.jpg)

![挂钟房 B：霍铎连续经过两间停钟房，伸手掏表（盲区 08），头顶倒数前摇，交互组只剩强制选中的「停下！」](media/tools/34_testbed_hale_stop.jpg)

重新生成：`Godot --headless --path . -s res://levels/sandbox/build_rule_env_testbed.gd`（生成后就是普通场景，可以直接在编辑器里改）。

验证：`tests/world/env_field_test.gd`、`tests/framework/rule_ast_test.gd`、`tests/framework/teammate_interaction_test.gd`、`tests/e2e/rule_env_testbed_test.gd`。截图脚本：`tools/capture/capture_rule_env_testbed.gd`（需要窗口）。

## 8. 平面图导出：AI 与脚本看到的关卡平面

2D 标签里的关卡平面图只有编辑器里的人看得到。`tools/inspect/archbuilder_dump.gd` 把同一份数据导成 JSON 和 SVG：构件的收集规则与 `plan_view.gd` 的 `_collect()` 一致（只收场景里手作的节点，跳过生成的辅助节点；`plan_kind()` / `plan_outline()` / `plan_handles()` / `plan_label()`、锚点菱形、通用节点按可见包围盒），实现在 `addons/archbuilder/structure_dump.gd`（纯静态，不依赖 `EditorInterface`，无头可跑）。

```powershell
& .runtime/godot/4.7.2/Godot_v4.7.2-stable_mono_win64_console.exe --headless --path . --script res://tools/inspect/archbuilder_dump.gd -- res://levels/sandbox/rule_env_testbed.tscn [--json 路径] [--svg 路径]
```

默认输出 `.runtime/archbuilder_dump/<场景名>.json` 与 `.svg`，stdout 打印各 kind 数量、路线与节拍数和发现的问题。场景加载失败退出码 2，场景里没有 `LevelStructure3D` 退出码 3。

| 字段 | 内容 |
|---|---|
| `scene` / `structure` | 场景路径；结构名、`editor_grid`、平面包围范围（米，X 向右、Z 向下，相对 `LevelStructure3D`） |
| `pieces` | 与平面图同一批构件：`path`、`class`、`kind`、`label`、`outline`、`handles`、`open`（折线）、`y` 与 `heights`（`wall_height`、`zone_height`、楼梯起止 Y 等）；没有轮廓的构件（灯、光晕）补一个 0.3 m 方块并标 `point: true` |
| `environment` | `world/environment/` 与 `world/instruments/` 下的场源和器物：类、`group`（field / instrument）、`env_kind`、位置、标签、颜色、全部导出参数 |
| `routes` | 每条 `ActorRoute3D` 的节拍：位置、`action`、`is_rule_mistake`、`rule_tag`、`foreshadow_sec`、`hold_sec`、台词；`problems` 含规则失误前摇 < 3.0 s（error），以及缺台词、缺 `rule_tag`、缺 `action`、节拍落在所有地面之外（warn） |
| `triggers` / `anchors` | 触发器的清单项、位置、尺寸；锚点的 id、role、model、位置、朝向 |
| `interactables` | `AcademyInteractable` / `TeammateInteractable`：id、标题、位置、可用命令（热点的动词与 `action_id`；队友是当下 `teammate_orders()`） |
| `problems` | 所有路线问题汇总 |

SVG 是文本，可直接打开或读：每个构件一个 `class="piece k-<kind>"` 图形（`<title>` 里有节点路径），配色取自 `plan_view.gd` 的 `COLORS`，路线节拍带序号（`beat-no`，规则失误为橙色），1 m 网格、每 5 m 一条粗线并标坐标，左下角比例尺。局限：编辑器里的选中态、手柄悬停、门窗开口与楼梯踏步不画；运行时才出现的内容（`StagedTeammate3D` 的实时订单、触发器的 `Interactable`）只反映场景刚实例化的状态。测试：`tests/addons/structure_dump_test.gd`。

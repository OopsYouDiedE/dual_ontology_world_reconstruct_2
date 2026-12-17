# 交互物体白模测试

在 Godot 4.8 中打开物体目录下的 `test_<目录名>.tscn`，按 **F6** 单独运行。建议先试 `props/handcart/test_handcart.tscn`，在同一个房间里体验搬箱、推车和跳上车板。按 R 可以将车和货物归位。

当前交互物体库共包含 **20** 个可复用交互物体：

| 类别 | 数量 | 测试内容 |
| --- | --- | --- |
| furniture | 5 | 国际象棋残局、木箱、抽屉柜、网格桌、转椅 |
| lighting | 2 | 台灯、提灯 |
| mechanisms | 1 | 滑轮吊篮 |
| pickups | 2 | 黑马棋子、侦探挎包 |
| props | 10 | 平衡球、折叠梯、左腕钩索、手推车、滚桶、跷跷板、连跳床垫、秋千、左腕伞、跳水与回流 |

## 新物体的提交要求

1. 每个物体独占 `interactables/<分类>/<物体目录名>/`。放入一个正式预制体、同名 .gd 脚本和同目录的 `test_<物体目录名>.tscn`。例如 `pickups/chess_knight/` 下有 `ChessKnightPickup.tscn`、`ChessKnightPickup.gd` 和 `test_chess_knight.tscn`。独立 `SceneTree` 自动化单元测试脚本另存于 `tests/interactables/`。
2. 用 ArchBuilder 的「交互物体」页放置正式预制体。测试场景必须实际引用本目录的预制体。浏览器自动排除 test_ 场景。
3. 在场景中保存 LevelStructure3D 及其 SmartFloorZone3D 和 SmartWall3D 子节点。检查墙、地面重建后的碰撞和出生点。坡道使用 StructureRamp3D，坡面端点对齐地面和平台。
4. 保留名为 Player 的 ShoulderPlayer3D，使用 whitebox 角色。场景脚本继承 `InteractableTest.gd`，在 `_on_level_ready` 和 `_on_level_action` 中处理物体专属行为。共用背包、交互导演及 HUD，在 `TestHud.gd` 补充操作提示。界面和输入由 `framework/ui/player/` 与 `gameplay/player/GameFeel.tres` 统一管理。
5. 在 `tests/gameplay/interactable_library_test.gd`（或穿行类 `tests/gameplay/traversal_props_test.gd`）中为新物体添加行为断言。手动检查靠近、操作、取消、重复使用和重置，尤其检查背包关闭后能否继续操作。

## 通用操作

手动 F6 试玩时自动捕获鼠标，移动鼠标即可转向。打开背包、桌面或抽屉会临时释放，退出后恢复之前的状态。Esc 或切出窗口会释放鼠标，单击游戏画面或按 F1 可重新捕获。自由模式下可按住右键拖动视角，用中键查看提灯。

Esc 和反引号键功能相同，界面中也可按右键逐层返回。拖动时先取消拖动。鼠标已释放时按 Esc 或单击右上角的「菜单」，可继续、重新开始或退出测试。F2 保留给蓝图检查器。

键位由 `gameplay/player/GameFeel.tres` 统一驱动：WASD 移动，Shift 冲刺，空格跳跃，C / Ctrl 下蹲，E 交互，Tab 切换主手与腰挂，Shift+Tab 交换主副手，1 / 2 / 3 快拔腰挂工具，I 或 B 查看背包。普通物品左键放置，主手提灯左键开关、折叠梯左键架设；功能物品与佩戴工具用 Q 放下或卸下（也可触发水柱弹射）。桌面与推车可按 R 旋转或换格。可投掷物体点右键轻投，按住右键蓄力，松开投出；蓄力中按左键取消并保留物品。顶部提示会随物体、骑乘状态和手持状态变化。

- F3 展开或收起诊断面板，棋局设置也在这里。
- F4 在探索时切换第一与第三人称视角，V 切换交互提示模式。
- Shift + Backspace 重载当前测试场景。打开菜单时先关闭菜单。

## 物体操作

| 物体 | 操作 |
| --- | --- |
| 木箱与网格桌 | E 搬起场景中的箱子。抱着 40 厘米箱靠近桌子按 E，左键放置或取回，R 旋转 / 换格。背包中双击快放。80 厘米箱可搬运，放稳后空手面向箱体按空格攀上。 |
| 平衡球 | E 搬运，左键放置，右键轻投或长按蓄力抛球，空格骑乘大球。 |
| 提灯 | E 提起，主手左键开关，中键查看，Tab 切换腰挂，Q 放下。 |
| 手推车 | E 抓住扶手推拉，空格踏上车板。抱箱靠近车斗移动或转向选格（左上示意图以车头为上方，黄格已占用，绿格可放，红格受阻），左键装车，R 换格 / 复位。 |
| 折叠梯 | 按 E 搬起，面向上层平台或沟沿。出现展开预览后按左键或 F 架设，Q 放下。按 E 上梯，W / S 攀爬，Shift 加速，空格跳离，E 离开。站到岸上按 R 折叠。 |
| 转椅 | E 坐下，WASD 沿视角滑行，Q / C 转动座位，R / F 升降（再按停），空格连椅跳，E 起身；空椅按 P 推椅。 |
| 秋千 | 可抱着球或木箱按 E 坐下。W / S 借力，右键抛物（左键取消），空格跃出，E 平稳离开。 |
| 左腕伞 | E 佩戴，左键开合，Q 卸下。移动伞沿可回球，空中撑伞滑翔，收伞修补伞面。 |
| 左腕钩索 | E 佩戴，左键抛钩 / 收回，Q 卸下。瞄准墙面、管道或箱球触发牵引。 |
| 跷跷板 | 跳上空端弹飞另一侧物体；E 搬箱，长按右键抛箱压板。 |
| 连跳床垫 | 跳上床垫连续弹高，WASD 调整落点，Ctrl 停止连跳。 |
| 跳水与回流 | 空格跳水入池，Q 或右键触发水柱弹射，Shift 冲游，圈内按空格回跳台。 |

投掷时虚线估算飞行轨迹，圆环标记预计首次接触点。方箱使用近似碰撞半径，实际落点会受旋转和其他物体移动影响。

## 调参入口

在 Inspector 中编辑下列资源。调整单个实例时先将对应资源设为独立，避免改动所有引用者。

| 资源路径 | 负责内容 |
| --- | --- |
| `gameplay/player/GameFeel.tres` | 主角手感与全库统一按键配置（移动、交互、放置、投掷、背包与腰挂） |
| `framework/rendering/WhiteboxStyle.tres` | 暖白主体、木质结构、钢铁、橡胶、黄铜操作件和焦点色。用 hardware() 创建可高亮的独立材质，保留镜面及灯光的专用材质 |
| `framework/ui/WhiteboxHudTheme.tres` | 白模提示的底色、文字、强调色和间距 |
| `framework/interaction/InteractionProfile.tres` | 交互目标选择 |
| `gameplay/player/PlayerFeelProfile.tres` | 行走、加速、制动、转向与空中控制 |
| `gameplay/player/CameraFeelProfile.tres` | 镜头与视角参数 |
| `gameplay/player/CarryProfile.tres` | 搬运和投掷 |
| `interactables/PropPhysicsProfile.tres` | 球和木箱尺寸预设上的质量、摩擦、阻尼、回弹倍率 |

## 回归检查

从项目根目录运行。库级回归自动发现全部 20 个物体并检查场景、插件索引、结构碰撞、人物、界面与交互；独立单元测试位于 `tests/interactables/`；截图检查写入 `.runtime/interactable_review/`。

```sh
godot --headless --path . --fixed-fps 60 -s res://tests/gameplay/interactable_library_test.gd -- --no-rule-save
godot --headless --path . --fixed-fps 60 -s res://tests/gameplay/traversal_props_test.gd -- --no-rule-save
godot --headless --path . -s res://tests/interactables/test_swing.gd
godot --path . --windowed --resolution 1280x720 --fixed-fps 60 -s res://tests/gameplay/interactable_library_test.gd -- --no-rule-save --no-mouse-capture --capture
```

仓库的 `tools/repo/hooks/pre-commit` 模板在暂存相关改动时会运行交互库检查。未启用模板的工作副本可直接运行以上命令。

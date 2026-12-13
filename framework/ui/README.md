# 玩家界面与交互

`player/PlayerInterface.gd` 是白模关卡的共用入口。16 个物体测试场景与人物控制器展示场使用同一个入口。场景负责提供人物、物体和操作文案。HUD、背包和暂停菜单均由入口创建。

## 绑定顺序

1. 在人物已进入场景树后创建 PlayerInterface，调用 `bind(self, player, [标题, 操作提示])`。从实例的 inventory、bag 和 hud 获取背包数据、背包界面和操作提示。背包模型继续使用 `framework/inventory/SlotInventory.gd`。
2. 关卡完成 `AcademyLevelRuntime` 初始化后，调用 `attach(ui_layer)`。交互卡片仅由 `DualModeInteractionHud.gd` 绘制，字幕和系统通知交给 `UnifiedDialoguePresenter.gd`。
3. 按需要调用 `bind_surface(table, snap_to_free)` 或 `bind_drawer(drawer)`，将返回的组件保存在场景中。网格桌与木箱共用 SurfacePlacement，物体实例化和交互锚点由关卡的 `_build_prop_node` 与 `_attach_table_item_interactable` 提供。双手物体还需处理取回与失败回滚。参考 `interactables/furniture/crate/`。
4. 玩家端风格由 `WhiteboxHudTheme.tres` 控制。标题、按键提示、手持快捷栏、背包、放置反馈及暂停菜单共用色板和字体。F3 显示物体自己的诊断数据。

## 输入与退出

- PlayerInputRouter 在 GUI 处理后转发相机、跳跃和人物输入。右键拖动视角，只有 F1 主动捕获鼠标。关闭菜单和丢失焦点后保持指针可见。
- WindowFocusMouseGuard 管理弹窗和 Esc。优先取消拖动，再依次关闭背包与桌面。在探索状态按 Esc 打开暂停菜单，选择「退出测试」退出当前游戏进程。
- SurfacePlacement 处理投影、格子占用、预览、旋转、快放和回滚。背包打开时停靠在右侧，桌面镜头使用剩余空间。DrawerPlacement 处理抽屉中的单击取放与长按拖动。背包命中检测统一由 InventoryHud 完成。
- 测试入口为 `tests/gameplay/interactable_library_test.gd`。自定义参数 `--capture` 保存图形截图，`--exit-check` 单独验证暂停菜单的退出按钮，会在验证期间结束测试进程。

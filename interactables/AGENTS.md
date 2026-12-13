# 交互物体制作规则

每个可复用物体独占一个 `分类/物体名/` 目录，必须同时提交同名脚本与正式预制体，以及同目录的 `test_<物体目录名>.tscn`。公共基类、配置和测试工具放在物体目录之外。

- 测试场景必须能直接 F6 运行，实例化本目录的正式 PackedScene。场景脚本继承 `res://interactables/InteractableTest.gd`，物体专属逻辑写在 `_on_level_ready` 和 `_on_level_action`。独立的 SceneTree 自动化脚本不得代替可玩场景。
- 将 LevelStructure3D、SmartWall3D 和 SmartFloorZone3D 实际保存进场景，支持 ArchBuilder 选择、编辑、重建。坡道使用 StructureRamp3D，起终点对齐两端地面。沟槽、机关触发器可另加专用碰撞。保留名为 Player 的 ShoulderPlayer3D。
- 使用统一交互、背包、输入和白模材质。不要复制公共 HUD，避免同一动作由场景和人物重复轮询。调参标明单位，并检验极值、重置、取消及重复交互。
- 使用 `framework/ui/player/PlayerInterface.gd` 绑定角色、背包和 HUD。手动 F6 进入探索时自动捕获鼠标。菜单与桌面临时释放，Esc、反引号或窗口失焦后保持释放，单击游戏画面或按 F1 恢复。自动化运行必须禁用鼠标捕获，带窗口测试在 `--` 后传入 `--no-mouse-capture`。桌面与抽屉复用 bind_surface 和 bind_drawer，右键逐层退出界面。手持放置使用 WorldPlacement 的网格和空间校验。
- 提交前运行 `godot --headless --path . -s res://tests/gameplay/interactable_library_test.gd -- --no-rule-save` 与对应物体回归测试。

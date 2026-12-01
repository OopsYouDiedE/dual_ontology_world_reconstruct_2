# addons/archbuilder/ · ArchBuilder 关卡结构编辑器

- 放：编辑器插件本体：入口 `archbuilder_plugin.gd`，2D 平面 `plan_view.gd`、3D 手柄 `structure_gizmo.gd`、共享操作 `structure_ops.gd`、「环境场」Dock `env_dock.gd`、添加预览 `add_preview.gd`、构件帮助 `piece_help.gd`、点击选取 `structure_adopt.gd`、平面导出 `structure_dump.gd`、面板截图 `ui_capture.gd`。
- 不放：被编辑的节点类型（`world/structure/`、`world/environment/`、`world/instruments/`）与配方（`world/building/`）。
- 测试：`tests/addons/structure_editor_test.gd`、`tests/addons/structure_dump_test.gd`；图解见 `docs/production/tools-guide.md`。

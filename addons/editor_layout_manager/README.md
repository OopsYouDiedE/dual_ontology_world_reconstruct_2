# Editor Layout Manager (`addons/editor_layout_manager`)

基于 Godot 4.8 原生 `EditorDock` 体系的自动窗口布局管理器（纯编辑器 `@tool` 插件）：

- **解锁内置 Dock 停靠权限**：启动时通过 `EditorInterface.get_dock_by_name()` 自动解锁 `Debugger`、`Output`、`MSBuild`、`2D`、`3D`、`Script` 等面板的 `available_layouts`，支持自由停靠侧栏与浮动窗口。
- **1280×720 嵌入式游戏测试联动**：监听 `EditorDebuggerSession` 启停，游戏启动测试时自动切换至 `调试侧栏 (720p)` 布局——将 `Debugger`（上）与 `Output` 终端（下）移至右侧栏，同时在中间保留 `≥1280px` 宽度确保 720p 游戏视口 1:1 完整显示；停止后自动还原。
- **多工作模式一键切换**：顶部工具栏提供 `常规编辑`、`预制体摆盘`、`调试侧栏 (720p)`、`2D/3D 双视口`、`脚本 + 3D 视口对照`、`剧情/关卡检查`，并自动同步至 Godot 原生 `Editor -> Editor Layout` 菜单。
- **双分辨率基线**：自动适配 `2560×1440 (100%)` 宽屏双右列与 `1920×1080 / 2K 缩放` 紧凑单右列。

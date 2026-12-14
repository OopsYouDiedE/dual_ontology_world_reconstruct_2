# addons/ · Godot 编辑器插件

- 放：在 `project.godot` 启用的编辑器插件：`archbuilder/`（关卡结构编辑）、`path_guard/`（移动文件时改对引用、检查断链）、`story_director/`（「剧情」Dock）。
- 不放：运行时玩法代码；插件不得引用 `tests/`、`tools/`。
- [路径迁移](path_guard/README.md)优先用 Godot 4.8 FileSystem 面板，保持 path_guard 启用。批量迁移先用 `move.gd --preview`，提交前运行 `check.gd`。

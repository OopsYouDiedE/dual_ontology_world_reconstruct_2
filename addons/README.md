# addons/ · Godot 编辑器插件

- 放：在 `project.godot` 启用的编辑器插件：`archbuilder/`（关卡结构编辑）、`path_guard/`（移动文件时改对引用、检查断链）、`story_director/`（「剧情」Dock）。
- 不放：运行时玩法代码；插件不得引用 `tests/`、`tools/`。
- 移动任何文件都用 `path_guard/`（编辑器拖动或 `move.gd`），提交前 `check.gd` 须通过。

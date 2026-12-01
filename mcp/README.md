# mcp/ · 项目游戏 MCP

- 放：实机测试桥：`game/GameControl.gd`（`project.godot` 自动加载，测试参数缺席时休眠）与 Python stdio 服务 `game/server.py`、`game/environment.py`。
- 不放：玩法代码；运行时目录不得引用 `mcp/`（只经 autoload 接入）。
- 用法见 `game/README.md`。

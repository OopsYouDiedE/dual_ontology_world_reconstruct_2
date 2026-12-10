# framework/minigames/ · 场景内嵌小游戏框架

- 放：确定性规则引擎与 3D 桌面控制器——`ChessEndgameEngine.gd`（黑方先手两步绝杀残局规则引擎与合法着法校验）、`ChessboardMiniGameController.gd`（绑定棋盘节点的 3D 桌面相机机位、程序化棋子同步、格位高亮与鼠标射线/键盘双操作）。
- 不放：特定关卡的剧情演出、房间结构拼装或直接依赖 `gameplay/` / `levels/` 的业务逻辑。
- 验证：`tools/playtest/test_chess_endgame.gd`、`tools/capture/capture_chess_and_hud_showcase.gd`。

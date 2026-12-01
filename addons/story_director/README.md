# addons/story_director/ · 剧情调试 Dock

- 放：编辑器插件：入口 `story_plugin.gd`、「剧情」Dock `story_dock.gd`（按场景、时间与变量筛出此刻能播的台词）、与运行中游戏的实时联动 `story_debugger.gd`（游戏侧为 `StoryEngine.attach_debugger`）。
- 不放：剧本（`gameplay/screenplay/AcademyStoryScript.gd`）与剧情引擎（`framework/story/`）。
- 测试：`tests/framework/story_script_test.gd`。

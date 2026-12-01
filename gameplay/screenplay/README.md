# gameplay/screenplay/ · 剧本

- 放：`AcademyStoryScript.gd`：全游戏唯一的剧情脚本（场景、物体变量、触发、时钟、台词），由 `framework/story/` 编译与执行，编辑器「剧情」Dock 读取同一份。
- 不放：剧情引擎（`framework/story/`）。测试：`tests/framework/story_script_test.gd`、`tests/levels/hall/hall_story_test.gd`。

# tests/ · 断言型测试

- 放：全部自动化验证，按被测层分目录：`architecture/ framework/ world/ gameplay/ levels/{hall,expedition}/ addons/ repo/`，Python 端到端在 `e2e/`，基准数据在 `fixtures/`。
- 不放：会被运行时引用的代码；录制、截图、检视脚本（放 `tools/`）。`*_test.gd` / `*_test.py` 只能出现在这里（`layout.test_location`）。
- 约定：`extends SceneTree`，失败时非零退出；新测试命名 `snake_case_test.gd`。总闸：`architecture/architecture_unity_test.gd`。

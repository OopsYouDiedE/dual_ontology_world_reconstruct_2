# tools/ · 开发脚本（非测试）

- 放：`inspect/`（关卡检视与平面导出）`capture/`（实机截图）`character_pipeline/`（人物网格比对与拟合）`expedition/`（出征验收入口 `verify.py`）`playtest/`（自动试玩录像与批量统计）`repo/`（仓库维护：产物保留、架构审计入口、git hook）。
- 不放：断言型测试（放 `tests/`）；生成的图片与日志（放 `.runtime/`）。
- 运行时代码不得引用 `tools/`。

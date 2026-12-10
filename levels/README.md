# levels/ · 关卡内容

- 放：写进场景的关卡内容：`whitebox/`（正式白模关卡：`1-1` 卧房与悬空廊、`1-2` 中心测绘厅、`1-3` 断电配给室）、`_shared/`（多关卡共用的房间结构与种子机关舞台）、`sandbox/`（单机制/规则/控制器/黑焦油循环试验关卡）。
- 不放：测试（`tests/`）、通用构件脚本（`world/`）。
- 正式关卡必须 `extends AcademyLevelBase` 并用 `define_level_manifest()` 声明，提测前跑 `tests/architecture/validate_level_pipeline.gd`。

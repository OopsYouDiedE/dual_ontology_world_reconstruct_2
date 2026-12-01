# levels/ · 关卡内容

- 放：写进场景的关卡：`chapter1/`（`AcademyLevelBase` 子类）、`expedition_01/`（第一次出征）、`_shared/`（多关卡共用的房间结构与种子机关舞台）、`sandbox/`（规则 / 环境试验关卡）。
- 不放：测试（`tests/levels/`）、通用构件脚本（`world/`）。
- 新关卡必须 `extends AcademyLevelBase` 并用 `define_level_manifest()` 声明，提测前跑 `tests/architecture/validate_level_pipeline.gd`。

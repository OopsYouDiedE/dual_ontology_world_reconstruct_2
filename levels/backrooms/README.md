# levels/backrooms/ · 后室（The Backrooms）专题关卡

- 放：基于 `AcademyLevelBase` 声明式管线构建的后室关卡子目录：
  - `level_0/` — Level 0 "Threshold"（阈值 / 黄色大厅）
  - `level_37/` — Level 37 "Sublimity"（崇高 / 泳池房）
  - `level_94/` — Level 94 "Motion"（定格小镇与透明山浮空城）
  - `level_1_1/` — Level 1.1 "Corrupted Corridor"（腐化回廊：500m 压缩版 + 补全 Sector 5）
  - `level_1_5/` — Level 1.5 "Inverted"（反转地）
  - `level_37_1/` — Level 37.1 "The Sanguine Reservoir"（猩红蓄水池 · 心理恐怖子关卡）
- 规范：所有关卡 `extends "res://framework/level/AcademyLevelBase.gd"`，通过 `define_level_manifest()` 声明交互物、触发器、台词与 AI 路线，遵循认知防火墙与 `layout.toml` 分层依赖（`framework ← world ← gameplay ⇄ levels`）。
- 截图验证脚本位于 `tools/capture/`，临时截图输出至 `.runtime/backrooms_shots/`。

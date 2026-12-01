# framework/ · 统一管线

- 放：所有关卡共用的底层：`level/`（关卡基类、管线、运行时、审计、输入）`ui/` `interaction/` `rendering/` `environment/` `rules/` `story/` `audio/`。
- 不放：任何具体关卡、玩法、房间名；framework 只可引用 `assets/` 与 `world/furniture/` 家具库入口。
- 入口：`level/AcademyLevelRuntime.gd`（`install()`）、`level/AcademyLevelPipeline.gd`（`bootstrap_viewport()`）、`level/AcademyArchitectureAudit.gd`（架构审计 + `layout.toml` 目录契约）。

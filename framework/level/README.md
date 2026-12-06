# framework/level/ · 关卡管线

- 放：关卡基类 `AcademyLevelBase.gd`、管线 `AcademyLevelPipeline.gd`、运行时 `AcademyLevelRuntime.gd`、输入 `AcademyUnifiedInput.gd`、审计（`AcademyLevelAudit.gd`、`AcademyEnvironmentAudit.gd`、`AcademyArchitectureAudit.gd` 含 `layout.toml` 目录契约）、剧情演出 `StoryDirector.gd`、手感 `FeelProfile.gd`。
- 不放：具体关卡。测试：`tests/architecture/`。
- 子目录：`streaming/`（UE5 式关卡流送：分区、换位舱、让位切割、布局审计，见其 README）。

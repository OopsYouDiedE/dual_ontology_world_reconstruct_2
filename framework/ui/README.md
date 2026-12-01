# framework/ui/ · 统一 UI

- 放：双模三态交互 HUD `DualModeInteractionHud.gd`、底部字幕与语音 `UnifiedDialoguePresenter.gd`（包装 `AcademyCaptions.gd`、`VoiceSynth.gd`）、主题 `UiTheme.gd`、本地化 `R18n.gd`。
- 不放：关卡自建 UI；HUD 与字幕只由 `AcademyLevelRuntime.install()` 创建。

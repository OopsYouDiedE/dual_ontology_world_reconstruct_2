# framework/rendering/ · 渲染

- 放：渲染舞台 `AcademyStage.gd`、材质与氛围预设 `AcademyRenderProfile.gd`，以及 `surfaces/`（表面 shader）`post/`（后处理 Pass）`actors/`（角色 shader）`feedback/`（反馈遮罩）；关卡自有画风 `AcademyLook.gd`（资源）、`AcademyLookBlender.gd`（切换 / 脉冲）与预设 `looks/`，由关卡能力 `render_look` 声明。
- 不放：只服务某类构件的 shader（随构件放，如彩窗在 `world/hall/atmosphere/`）。后处理只由 `AcademyStage` 挂载。

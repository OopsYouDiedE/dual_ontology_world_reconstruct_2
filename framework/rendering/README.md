# framework/rendering/ · 渲染

- 放：渲染舞台 `AcademyStage.gd`、材质与氛围预设 `AcademyRenderProfile.gd`，以及 `surfaces/`（表面 shader）`post/`（后处理 Pass）`actors/`（角色 shader）`feedback/`（反馈遮罩）。
- 不放：只服务某类构件的 shader（随构件放，如彩窗在 `world/hall/atmosphere/`）。后处理只由 `AcademyStage` 挂载。

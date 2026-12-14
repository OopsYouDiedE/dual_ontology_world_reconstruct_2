# 东方梦华录 · 主页素材

[选定的透明原图](avatar.png) 为 480 × 480。方形展示可用[高清渲染](avatar-hd.png)，圆形头像优先选[留边版](avatar-round.png)，给左上方的翼尖留出空间。三份均为透明 PNG。

| 主页构图 | 静态 | 动态 |
| --- | --- | --- |
| 3∶1，适合 [X 头图](https://help.x.com/en/managing-your-account/common-issues-when-uploading-profile-photo) | [1500 × 500](wide.jpg) | [宽幅](wide.mp4) |
| 16∶9 通用封面 | [1920 × 1080](cover.jpg) | [封面](cover.mp4) |
| 6∶1 窄长页眉 | [1920 × 320](strip.jpg) | [页眉](strip.mp4) |
| [YouTube 频道横幅](https://support.google.com/youtube/answer/10456525) | [2560 × 1440](youtube.jpg) | 使用静态版 |

MP4 为 8 秒无声循环，采用原模型的机械翼动作和轻微的镜头移动。仅在支持视频的展示位使用。上传前查看平台的裁切预览。

## 重新渲染

从仓库根目录运行。需要 Blender 5.3、OptiX 或 CPU、Node.js 和带 drawtext 的 FFmpeg。中间帧写入 .runtime/airship。选定原图单独保留，脚本只更新衍生版本。

```powershell
foreach ($mode in '--portrait','--sky','--movie') {
  .runtime/blender/blender.exe -b --factory-startup --disable-autoexec docs/trailer/Kumotori_IV.blend --python-exit-code 1 -P tools/capture/render_avatar.py -- $mode
  if ($LASTEXITCODE -ne 0) { throw $mode }
}
node tools/capture/banner.mjs
node tools/capture/banner.mjs --movie
```

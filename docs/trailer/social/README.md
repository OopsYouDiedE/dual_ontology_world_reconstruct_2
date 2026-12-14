# 东方梦华录 · 主页素材

推荐上传 [1024 像素头像](avatar-round.png)。另有 [480 像素版](avatar.png) 和 [2048 像素版](avatar-hd.png)。三份都是不透明 RGB 方图，保留了圆形裁切所需的翼尖边距。

| 主页构图 | 静态 | 动态 |
| --- | --- | --- |
| 3∶1，适合 [X 头图](https://help.x.com/en/managing-your-account/common-issues-when-uploading-profile-photo) | [1500 × 500](wide.jpg) | [宽幅](wide.mp4) |
| 16∶9 通用封面 | [1920 × 1080](cover.jpg) | [封面](cover.mp4) |
| 6∶1 窄长页眉 | [1920 × 320](strip.jpg) | [页眉](strip.mp4) |
| [YouTube 频道横幅](https://support.google.com/youtube/answer/10456525) | [2560 × 1440](youtube.jpg) | 使用静态版 |

MP4 为 8 秒无声循环，采用原模型的机械翼动作和轻微的镜头移动。仅在支持视频的展示位使用。上传前查看平台的裁切预览。

## 重新渲染

从仓库根目录运行。需要 Blender 5.3、OptiX 或 CPU、Node.js 和带 drawtext 的 FFmpeg。先按[宣传片说明](../README.md)准备本地场景 `.runtime/pv2257/open_sky/Overhead.blend`。横幅和头像均使用 Blender 渲染的飞艇、程序天空、山脊和石梯街建筑。中间帧及透明飞艇层写入 `.runtime/airship`，由 FFmpeg 合成背景与项目字体。

```powershell
foreach ($mode in '--portrait','--sky','--movie') {
  .runtime/blender/blender.exe -b --factory-startup --disable-autoexec docs/trailer/Kumotori_IV.blend --python-exit-code 1 -P tools/capture/render_avatar.py -- $mode
  if ($LASTEXITCODE -ne 0) { throw $mode }
}
node tools/capture/banner.mjs
node tools/capture/banner.mjs --movie
```

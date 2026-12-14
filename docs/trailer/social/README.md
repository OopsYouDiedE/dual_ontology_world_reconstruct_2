# 东方梦华录 · 主页素材

推荐上传 [1024 像素头像](avatar-round.png)。另有 [480 像素版](avatar.png) 和 [2048 像素版](avatar-hd.png)。三份都是不透明 RGB 方图，保留了圆形裁切所需的翼尖边距。

| 主页构图 | 静态 | 动态 |
| --- | --- | --- |
| 3∶1，适合 [X 头图](https://help.x.com/en/managing-your-account/common-issues-when-uploading-profile-photo) | [1500 × 500](wide.jpg) | [宽幅](wide.mp4) |
| 16∶9 通用封面 | [1920 × 1080](cover.jpg) | [封面](cover.mp4) |
| 6∶1 窄长页眉 | [1920 × 320](strip.jpg) | [页眉](strip.mp4) |
| [YouTube 频道横幅](https://support.google.com/youtube/answer/10456525) | [2560 × 1440](youtube.jpg) | 使用静态版 |

本次仅更新静态横幅。动态文件仍是旧版，未应用本次招牌与片名修改。

## 静态横幅来源

[渲染脚本](../../../tools/capture/render_avatar.py) 在同一套 Cycles 灯光、AgX 中高对比度和 −0.05 曝光下处理四个工程。石梯街与无限城直接引用 [Kumotori IV](../Kumotori_IV.blend) 的黄铜、铸铁、木材、玻璃和灯罩材质。砖石、灰泥、招牌等保留各自的场景材质。室内中庭额外补入天光。

- 头像保留飞艇侧前方机位，背景用首支宣传片的石梯街仰视天空，渲染时隐藏街景中原有的飞行模型。
- 横幅左侧沿用 Hill1915 的原始相机，右侧在无限城 V3 的中庭横向取景，保留侧墙商铺、悬桥和错向楼梯。
- [排版脚本](../../../tools/capture/banner.mjs) 用 FFmpeg 合成头像、两侧镜头与项目字体。中间文件位于 `.runtime/airship`。输出图像可直接使用。

## 重新渲染

从仓库根目录运行。需要 Blender 5.3、Node.js 和带 drawtext 的 FFmpeg。另需以下本地工程，未随仓库分发。默认素材根目录为 `~/Documents/learn_rebuilt`，可通过环境变量 `LEARN_REBUILT` 修改。

- `hill1915_kumotori_video/Hill1915_Kumotori_Styled.blend`
- `multigravity_kowloon/MultiGravity_Kowloon_Master_V3_Cinematography.blend`
- 按[宣传片说明](../README.md)准备仓库下的 `.runtime/pv2257/open_sky/Overhead.blend`。

```powershell
.runtime/blender/blender.exe -b --factory-startup --disable-autoexec --python-exit-code 1 -P tools/capture/render_avatar.py -- hill atrium --still
if ($LASTEXITCODE -ne 0) { throw 'Banner render failed' }
node tools/capture/banner.mjs --banners-only
```

[招牌脚本](../../../tools/capture/social_signs.py) 使用项目中的霞鹜文楷重排本镜头可见的牌匾，保留字形曲线。无限城面片编号对应 V3 总工程，改动场景拓扑或换机位后需要重新核对牌面。重新拍摄这四幅横幅只需 Hill1915 和无限城 V3。Overhead 工程仅用于头像背景。

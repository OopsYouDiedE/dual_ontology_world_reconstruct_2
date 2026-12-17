# 宣传片 · 第一镜「巨物压顶」

《东方梦华录》 · 『東方夢華録』 · East of Babel　｜　[三语署名与视频发布约定](release.md)

[播放 9 秒发布版](Overhead_release.mp4)　·　[8 秒无字原片](Overhead.mp4)　·　[独立飞艇模型](Kumotori_IV.blend)　·　[艇体侧前视图](Kumotori_IV.jpg)

发布版从原始 Blender 布景重新渲染，1920 × 1080，30 帧／秒，共 270 帧。蓝调暮色里保留暖霞、窗灯和船腹金边，远处用深度雾降低对比。右下角以无描边白色无衬线字标注「开发中实机画面 · 非最终效果」。

| 发布版时间 | 画面与声音 |
| --- | --- |
| 0–3 秒 | 石梯街口仰望，两扇侧窗补木格栅。街风、金属轻响和机件声先后入场。 |
| 3–5 秒 | 相机轻颤，翼膜在翼骨之间起伏。机件声随距离变化降调，叠入布面扑打和低频气流。 |
| 4–7 秒 | 《铁道与山水游览报》和《北疆电报》在远处翻卷。《沪江纱布与市井晚报》第 618 号在约 5.3–6.1 秒掠过左侧，能看清报头和两侧竖排文字，接次日「帝国读报」。 |
| 6.6–9 秒 | 尾翼退向上沿时片名淡入，镜头连续回落。「东方帝国 · 01」沿用第一章和首日编号。钟声在 6.7 秒进入，伴随长音淡出。 |

开场从石梯街口仰望。先留出完整的天空，等观众看清飞艇的翼展，再让船腹越过画框。整镜为 Blender 预渲染。街巷取自 `learn_rebuilt` 的自有街巷组合版，建筑是按这个机位搭建的布景。片中不据此宣称玩家可以驾驶飞艇、登艇或探索整座城区。

![无字原片街口仰视，第22帧](skyline.jpg)

## 无字原片的取景和节奏

[石梯街上空 · 八张描线重绘稿](../rendering/stepped_alley/index.html)取自无字原片每秒的中点，按时间顺序展示飞艇从街口接近、越过头顶到尾翼出画的过程。

8 秒，24 帧／秒，1280 × 720。单一连续镜头。焦距按 36 毫米传感器宽度设置，16–18.8 毫米之间缓慢变化。镜头仰过天顶时保持画面方向，避免朝向约束翻转。两座横桥和独立穹顶仅在新布景中退出取景范围。

| 帧 | 画面及声音 | 验收 |
| --- | --- | --- |
| 1–44 | 左侧木楼与街灯作尺度，迎面看清船头、翼尖、尾翼。近处有轻微金属声。 | 连续约 1.83 秒完整入画。第 44 帧的纵向最小余量约 5 像素，做其他画幅时重新检查。 |
| 45–72 | 船首先越过上边，街道退至角落。机件声和气流增强。 | 第 72 帧两侧翼尖仍在框内，避免把建筑遮挡当成飞近。 |
| 73–128 | 镜头昂起，翼根、吊舱、灯列与收束的龙骨压顶而过。 | 第 96 帧翼展的屏幕投影约为画面宽度的 122%。双翼有意出画。 |
| 129–192 | 视线不再追赶，尾翼退出后回落至街口。 | 预留下一个镜头的声音入口。机件声远去，街边金属声重新出现。 |

## 飞艇模型

[独立 Blender 工程](Kumotori_IV.blend) 中保留 96 米级原型、原有翼骨和动力机构，去掉街景与整艇位移。相机和检查灯光放于 Studio 集合。将 `Kumotori_TypeIV_96m` 集合追加到其他布景时，以 `Kumotori_Armature` 为移动根节点，本地 +Y 为船首，+Z 朝上。工作名沿原文件 Kumotori IV，尚未定正式片名与艇名。

![艇体与吊舱的侧前视图](Kumotori_IV.jpg)

- 原版船首与运动方向相背。新航线沿艇首方向穿过镜头，稍离中线，留出看清一侧翼根和舷侧检修道的角度。
- 取消气囊表面的两排发光舷窗，保留驾驶室、锅炉区与吊舱的灯光。翼膜改用半透织物，朱红集中到首尾两道色带。
- 五道半环框连接艇腹和吊舱，翼根前后加斜撑，艇底补纵向护轨、横框、龙骨、检修灯和格栅。新增结构绑定在 Hull 骨上，随艇体起伏，与活动翼分开。
- 复用原有曲柄、活塞、扑翼、翼尖滞后与尾桨动画。一个原始扑翼周期从 4.5 秒放慢至 8 秒，保持各部分相位关系。此处解决镜头里的形体、悬挂和运动逻辑，未核算浮力、载荷或推进效率。

## 复现

在仓库根目录运行。使用 Blender 5.3、FFmpeg、带 NumPy 的 Python 3。预览和正片只读取原布景。若 `learn_rebuilt` 存放位置不同，在第一条或第二条命令的双横线后追加 `--source "路径/OurAlley_Kumotori_HisRenderStyle.blend"`。

```powershell
.runtime/blender/blender.exe -b --factory-startup --disable-autoexec --python-exit-code 1 -P tools/capture/open_sky.py -- --frames 1,24,44,72,96,128,160,192
.runtime/blender/blender.exe -b --factory-startup --disable-autoexec --python-exit-code 1 -P tools/capture/open_sky.py -- --final --frames all
.runtime/blender/blender.exe -b --factory-startup --disable-autoexec --python-exit-code 1 -P tools/capture/check_open_sky.py -- --export
python tools/capture/mix_open_sky.py
```

生成发布版时保留上一步的 Overhead.blend 和 overhead.wav。另需 Pillow 和支持 OptiX 的显卡。发布脚本按原工程 24 帧／秒的时间轴采样子帧，另存到 twilight 目录，保留无字原片。合成输出为 `.runtime/pv2257/open_sky/release.mp4`，验看后复制为本目录的 `Overhead_release.mp4`。

```powershell
.runtime/blender/blender.exe -b --factory-startup --disable-autoexec .runtime/pv2257/open_sky/Overhead.blend --python-exit-code 1 -P tools/capture/overhead_tail.py -- all
python tools/capture/overhead_release.py
```

- [发布版重渲染](../../tools/capture/overhead_tail.py) 直接读取 [NP-29](../newspaper/proofs/np_29.webp)、[NP-19](../newspaper/proofs/np_19.webp)、[NP-06](../newspaper/proofs/np_06.webp) 三张 1800 像素宽的报页，按原比例贴到可弯曲的纸面。可把 `all` 换成从零开始的帧号列表（如 `0 120 165 198 269`）。[发布版合成](../../tools/capture/overhead_release.py) 按尾桨轨迹生成蒸汽，合成字幕并混音。加 `--preview 165 269` 可只导出对应静帧和混音。
- [布景与模型脚本](../../tools/capture/open_sky.py) 默认读取 `~/Documents/learn_rebuilt/hill1915_kumotori_video/OurAlley_Kumotori_HisRenderStyle.blend`。全景工程、逐帧 PNG、WAV 和 MP4 输出至 `.runtime/pv2257/open_sky/`，保留原版。
- [构图检查与独立导出](../../tools/capture/check_open_sky.py) 对变形后的模型做投影，前 75 帧每帧检查 36 条轮廓采样射线。第 145 帧以后视线回落，仅记高度，避免把镜头后方的顶点投影到画面。结果见 `framing.csv`。轮廓采样须配合成片目检。
- [声音与合成](../../tools/capture/mix_open_sky.py) 生成 48 kHz 立体声，使用合成风噪、机件节拍、铰链摩擦和短回声。原片未混入配乐或对白，便于后续剪辑。

## 已录制的玩法素材

[录制脚本](../../tools/capture/capture_pv2257.gd) 在三个现有的 Godot 测试场地输入操作，保留真实碰撞和 HUD，包含滑翔伞、抓钩和水池借力三段。其余镜头的取舍和次序待剪，场景预渲染与实机原型分开标注。

```powershell
.runtime/godot/4.8/Godot_v4.8-stable_mono_win64_console.exe --path . --windowed --resolution 1280x720 --fixed-fps 30 --disable-vsync --audio-driver Dummy --log-file .runtime/pv2257/record.log -s res://tools/capture/capture_pv2257.gd -- --no-mouse-capture --no-rule-save
```

输出在 `.runtime/pv2257/` 下各机制同名目录，共 510 帧，30 帧／秒。`--sample` 只写每 15 帧中的一帧，会覆盖同名帧，不能混用为完整镜头。

## 制作复盘

[《幽默老米》改稿记](mhyyyy.md) · 从 68 页分镜到 16 页讲义，记录手改页、口播重写和游戏报样的选用。

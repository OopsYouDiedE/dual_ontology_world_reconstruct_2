# 宣传片 · 第一镜「巨物压顶」

《东方梦华录》 · 『東方夢華録』 · East of Babel　｜　[三语署名与视频发布约定](release.md)

[播放 10 秒发布版](Overhead_release.mp4)　·　[8 秒无字原片](Overhead.mp4)　·　[独立飞艇模型](Kumotori_IV.blend)　·　[艇体侧前视图](Kumotori_IV.jpg)

发布版沿用原始 192 帧，在同一 Blender 工程中增加 48 帧。镜头继续下俯，百刻星盘、中文标题和英文名在天空中显现。第 195–213 帧将街景渐隐至暖白纸色，避开布景边缘，最后停在片名页。片标为本镜头试排，未更改应用图标。原声末尾叠入一声短钟鸣。右下角用 15 像素仿宋小字说明项目制作方式，保留字影，不铺底色。

开场从石梯街口仰望。先留出完整的天空，等观众看清飞艇的翼展，再让船腹越过画框。整镜为 Blender 预渲染。街巷取自 `learn_rebuilt` 的自有街巷组合版，建筑是按这个机位搭建的布景。片中不据此宣称玩家可以驾驶飞艇、登艇或探索整座城区。

![街口仰视，第22帧](skyline.jpg)

## 取景和节奏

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

生成发布版时保留上一步的逐帧文件、Overhead.blend 和 overhead.wav。另需 Pillow。合成输出为 `.runtime/pv2257/open_sky/release.mp4`，验看后复制为本目录的 `Overhead_release.mp4`。

```powershell
.runtime/blender/blender.exe -b --factory-startup --disable-autoexec .runtime/pv2257/open_sky/Overhead.blend --python-exit-code 1 -P tools/capture/overhead_tail.py
python tools/capture/overhead_release.py
```

- [布景与模型脚本](../../tools/capture/open_sky.py) 默认读取 `~/Documents/learn_rebuilt/hill1915_kumotori_video/OurAlley_Kumotori_HisRenderStyle.blend`。全景工程、逐帧 PNG、WAV 和 MP4 输出至 `.runtime/pv2257/open_sky/`，保留原版。
- [构图检查与独立导出](../../tools/capture/check_open_sky.py) 对变形后的模型做投影，前 75 帧每帧检查 36 条轮廓采样射线。第 145 帧以后视线回落，仅记高度，避免把镜头后方的顶点投影到画面。结果见 `framing.csv`。轮廓采样须配合成片目检。
- [声音与合成](../../tools/capture/mix_open_sky.py) 生成 48 kHz 立体声，使用合成风噪、机件节拍、铰链摩擦和短回声。原片未混入配乐或对白，便于后续剪辑。

## 已录制的玩法素材

[录制脚本](../../tools/capture/capture_pv2257.gd) 在四个现有的 Godot 测试场地输入操作，保留真实碰撞和 HUD。拍下通道、展开、走入、取回副本中的球连续录制 14 秒。另有滑翔伞、抓钩和水池借力三段。其余镜头的取舍和次序待剪，场景预渲染与实机原型分开标注。

```powershell
.runtime/godot/4.8/Godot_v4.8-stable_mono_win64_console.exe --path . --windowed --resolution 1280x720 --fixed-fps 30 --disable-vsync --audio-driver Dummy --log-file .runtime/pv2257/record.log -s res://tools/capture/capture_pv2257.gd -- --no-mouse-capture --no-rule-save
```

输出在 `.runtime/pv2257/` 下各机制同名目录，共 930 帧，30 帧／秒。`--sample` 只写每 15 帧中的一帧，会覆盖同名帧，不能混用为完整镜头。

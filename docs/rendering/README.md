# 帝国街景 · Godot 美术基准

打开 [WhiteboxStyle.tres](../../framework/rendering/WhiteboxStyle.tres) 即可在检查器中调色、换字和调整轮廓。沿用原有资源路径，已经绑定它的道具继续读取同一份资源。参考画面来自 Godot 4.8 Forward+ 实机，延续[宣传片首镜](../trailer/README.md)的暖日光、冷阴影、薄墨边与木石配色。离线镜头和实时渲染的反射与间接光会有差异。

## 同一铺面，两个时段

![江海印社日景](street.jpg)

![江海印社灯下](night.jpg)

在 [test_street_print.tscn](../../levels/sandbox/test_street_print/test_street_print.tscn) 按 F6。用 1 看街面，2 看告示，3 仰看天际，N 切换日夜。布景由脚本生成，镜头固定。街屋取自项目已有的 `learn_rebuilt/godot_taisho_showcase/assets/taisho_modular_kit.glb`，仓库内保存为 `assets/architecture/StreetKit.glb`。建筑的材质槽经 `architecture()` 映射到朱漆、青铜、靛布、石灰和木料。保留模型细部，隐藏原占位字。

## 街景角色贴图测试

打开 [test_street_cast.tscn](../../levels/sandbox/test_street_print/test_street_cast.tscn) 按 F6，或在原街景按 4、5 进入角色模式。两人以静态建模姿势站在印社前，使用街景主相机、环境、灯光和后处理。此测试依赖仓库内的原画和雕刻 GLB，供编辑器本地检查。

| 按键 | 操作 |
| --- | --- |
| 4 / 5 / Tab | 侦探 / 雀儿 / 切换角色 |
| 6 / 7 / 8 | 正面 / 侧面 / 背面 |
| 左右方向键 / 空格 | 连续旋转 / 切换全身和近景 |
| T / B | 对比原画投影与 UV 图集 / 开关肌肉法线 |
| N / 1–3 | 切换日夜 / 退出角色模式并恢复街景机位 |

身体材质按锁骨、胸、脐、裆和膝的高度校准正背面投影。侧向、马尾遮挡和泳装区域沿用原 UV 图集。测试不改写模型。运行 `godot --headless --path . -s res://tests/framework/street_cast_test.gd -- --no-mouse-capture` 检查切换。导出实机对照时去掉 `--headless` 并在末尾加 `--capture`，图片保存在 `.runtime/look-review/`。

## 关卡与材质

- 正式关卡走 `AcademyLevelPipeline.bootstrap_viewport()`。从样式的 `daylight` 复制可变的 Environment。通过其 Sky 调整天光和云量。标准主光保留角度与能量，特殊光色可用 `preserve_color` 元数据保留。切换到夜景时对副本调用 `CoolDarkroomVisuals.apply_cool_darkroom_environment()`。
- `ProjectLook` 随项目启动，给独立运行的场景提供缺省环境与 AgX 色调映射。主相机切换时只显示当前相机的轮廓层。镜面反射相机排除第 20 层。无窗口与 `--render-lite` 测试跳过自动描边。
- 木器和黄铜使用样式的 `wood()`、`hardware()`。白盒测量格保留。已有的水面、镜子、人物衣料、曝光变化和交互提示各自保留功能。

![实机交互演示厅](gallery.jpg)

## 街面用字

![印社告示，右起竖读](notice.jpg)

给 Label3D 挂 [StreetLettering3D.gd](../../framework/rendering/StreetLettering3D.gd)，在检查器里填写 `inscription` 和 `role`。运行中更新匾额也改 `inscription`，让程序重新检查整块牌。程序生成的普通 Label3D 可调用 `STYLE.letter(label, "本社敬啟", &"sign")`。

| 用途 | role | 本地字源 | 处理 |
| --- | --- | --- | --- |
| 商号题匾 | shop | 马善政 | 大字，字距按匾面调整 |
| 竖招、路牌 | sign | 霞鹜文楷 | 同时负责缺字时整块换字 |
| 印刷告示 | notice | 朱雀仿宋 | 小字略加重，直排按右起分栏 |
| 门牌号与西文 | roman | Old Standard Bold | 仅用于确有需要的编号与西文 |
| 操作界面 | ui | Noto Sans SC | 本地子集，另配文楷补字 |

五份字库均禁用系统回退。场景题字先检查全文，首选字库缺字就整牌改用文楷。文楷仍缺字时输出警告，需补字或改文案。未指定字体的普通 Label3D 入树时自动选字。已独立排版的报刊保持各自的铅字和缺墨处理。

[运行字体与各自的 OFL 许可](../../assets/typography/) 随项目提交，正常导入无需下载原字体。仅重新制作字库时需要本地 `docs/newspaper/fonts` 的原件和 fontTools 4.69.1，执行 `python tools/repo/build_scene_fonts.py`。构建脚本重命名字体，保留文楷全字库，并补入操作符号。

## 回归

```sh
godot --headless --path . --fixed-fps 60 -s res://tests/framework/project_look_test.gd -- --no-mouse-capture --no-rule-save
godot --path . --windowed --resolution 1280x720 --fixed-fps 60 -s res://tests/framework/project_look_test.gd -- --capture --no-mouse-capture --no-rule-save
```

第二条命令在 `.runtime/look-review/` 保存六张 PNG。对照街面、灯下、告示、[仰视天空](sky.jpg)、演示厅入口和展位近景，检查檐口遮挡、暗部轮廓、字间距和交互提示。

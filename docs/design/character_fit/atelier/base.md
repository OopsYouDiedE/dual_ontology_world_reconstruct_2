# 内搭和下装

[量体依据](cutting.md) · [计算方法](method.md)

颜色图保留项目原有的头发、素体和鞋，线框图只显示新做的布片。红线是缝接或闭合的边。袖衩是独立开口，扣眼和扣子不切断主体经纬。图中还没安装袖衩贴边、纽扣、背带扣和鞋罩。

| 角色 | 纸样 | 裁片数 | 穿好后边长绝对偏差 P90 |
| --- | --- | --- | --- |
| [侦探试穿](detective-base.png) | [衬衫](detective-shirt-flat.png) · [西裤](detective-pants-flat.png) | 12、8 | 5.93%、1.47% |
| [海尔试穿](hale-base.png) | [背心](hale-tank-flat.png) · [背带裤](hale-overalls-flat.png) | 8、16 | 7.69%、1.45% |
| [雀儿试穿](quer-base.png) | [立领衫](quer-blouse-flat.png) · [长袜](quer-stockings-flat.png) · [六片裙](quer-skirt-flat.png) | 10、2、8 | 4.77%、2.70%、2.10% |
| [诗人试穿](lucian-base.png) | [立领衬衫](lucian-shirt-flat.png) · [西裤](lucian-pants-flat.png) | 10、8 | 5.21%、1.93% |

每件同名 JSON 的 `finish` 字段记录最终三角面相交对数、缝合误差和边长偏差。边长取四边形两个方向，统计中位、P90、P99 和最大值。P90 只描述 90% 的样本，局部收褶和接缝的偏差会更大。九件的自交、与皮肤和各自列出的其他障碍物相交均为零。按由内到外的顺序计算，每层固定前层。长袜与靴子未在这一步做接触求解。只检查静态站姿。

[可复算的网格](mesh/)按件保留毫米单位的二维净样、初始引导、穿着后三维坐标、四边形、缝接点对应、标记和支撑。布片之间按同坐标对应，按纸样保留边界和 UV。西裤与裙子在衬衫外重新计算，早期单穿图仅供看裁片，不对应这次叠穿坐标。海尔单裤为独立试验，日常穿搭使用连胸背带裤。

在[前置环境](method.md)下运行 `python tools/character_fit/atelier/basis.py base_trial`，用一个新目录名替换 `base_trial` 即可复算。三条单裤的复算另用 `trousers.py`，单裤网格只写入试验目录。

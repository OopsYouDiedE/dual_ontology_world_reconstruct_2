# 侦探的西裤与燕尾服裁片考证

这两张图给下一次打版确定分片依据。图中各组各自缩放，颜色表示局部缝合关系，不提供缝份、实际长度、吃势或网格顶点。尚未用素体试穿。用安装了 Pillow、NumPy 和微软雅黑的 Python 运行 `python tools/character_fit/formal_reference.py` 可重绘。

## 礼服西裤

![四片裤身及辅件](evidence/detective-trousers-reference.png)

参照 Vincent [西裤裁剪书图 7–10](https://www.cuttersguide.com/pdf/References/uploads/april2025/pdf/The_Cutters_Practical_Guide_to_the_Cutting_and_Making_all_Kinds_of_Trousers_Breeches_and_Knickers.pdf#page=15)、[图版 4–6](https://www.cuttersguide.com/pdf/References/uploads/april2025/pdf/The_Cutters_Practical_Guide_to_the_Cutting_and_Making_all_Kinds_of_Trousers_Breeches_and_Knickers.pdf#page=23) 和[礼服裤一节](https://www.cuttersguide.com/pdf/References/uploads/april2025/pdf/The_Cutters_Practical_Guide_to_the_Cutting_and_Making_all_Kinds_of_Trousers_Breeches_and_Knickers.pdf#page=44)。四片裤身和门襟方向按图版 4，袋口、腰里和扣合关系见图版 5、6。选用侧缝袋，省略可选侧饰带。图中袋布折裁是一种简化。另见 [Ourlette 的现代西裤裁片表](https://ourlette.com/patterns/chinos)，该版有连裁门襟延伸、独立挡布和另裁腰头，不能把两种门襟同时加上。

| 部位 | 对早期 12 片草案的判断 |
|---|---|
| 裤身 | 保留左右前后四片及后腰省。前片对同侧后片，膝位对齐。后中腰斜度、裆深和后裆伸量须重定，后腰省收至一点。 |
| 腰口 | 原图可见腰里和上缘包边。早期 35 mm 独立外腰头属另选做法。侦探另有腰带，采用外腰头时还需单独决定裤袢位置。 |
| 门襟 | 按穿着者左侧缝门襟、右侧缝里襟。按各自前裆曲线放样，保留可开区，扣件独立。原来的直条不能直接定稿。 |
| 侧袋 | 侧缝留口，袋布在内侧闭合。补袋口贴边和止伸处理。对折与两片袋布均可实现，计件数会变。 |

原书图版 5 讨论了归拔和分区吃势。对应边可以同数，仍需记录每段原长和对位点。把所有段强制等长会丢掉有意保留的立体量。

## 晚礼服燕尾服

![燕尾服单侧衣身与配套件](evidence/detective-tailcoat-reference.png)

核对 Vincent [成衣与前身说明](https://en.wikisource.org/wiki/Page:Vincent%27s_systems_of_cutting_all_kinds_of_tailor-made_garments.djvu/91)、[裙摆和驳头说明](https://en.wikisource.org/wiki/Page:Vincent%27s_systems_of_cutting_all_kinds_of_tailor-made_garments.djvu/92) 和[原书第 79 页图 90、90½](https://en.wikisource.org/wiki/Page:Vincent%27s_systems_of_cutting_all_kinds_of_tailor-made_garments.djvu/93)。图 91 为另一种领型。另参照 [Evening Dress Coat 图 28](https://www.internationalschooloftailoring.com/_files/ugd/5a0d44_1b5f5476d5f5496ea5d2e9fcecd61b73.pdf?index=true#page=150)，其前身较短，尾摆向下渐窄。两书版本不同，本图衣身选用 Vincent。

1. A 后中长片经肩缝接 C，弧形背缝接 B。左右 A 的后中线缝至开衩点，以下分开。腰线穿过 A，不能因此横切整片。
2. B 与 C 接侧缝，二者下缘接 E 上缘。E 后缘接 A 腰下纵边。前腰窄条与 E 连裁，前腰有布，前中敞开。
3. D 沿 C 前缘接合。图示取分裁驳头，原文也允许连裁。卷折线留在布片内部。省道可选。
4. F 大袖与小袖的前后袖缝分别相接，袖山按前后对位装进组合袖窿。G 采用一片领面和两半领底的[常见夹克领做法](https://www.threadsmagazine.com/2020/06/12/collar-stand-construction-techniques)。F、G 是配套示意，不从图 90 反推精确弧线。挂面、胸衬、袋件、里布和尾衩折量仍待展开。

[现有造型生成代码](recut.js#L80) 从腰圈向下生成两尾，再从前腰向下延伸并与尾片共边。它保留了前腰布和后中开衩，但没有表达 A 纵向连裁及 E 连前腰条的纸样关系。若选图 90，需按上述分片重排裁片边界。现役模型、素体和求解器未改动。

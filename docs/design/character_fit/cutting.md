# 人物裁片与穿衣方式

当前游戏版本见[领片及缝边对照](cuts.html)和[四人试衣](dressing.html)。侦探改为[燕尾服](https://minervapatterns.com/blog/history-of-the-tailcoat)，雀儿改为[六片裙](https://minervapatterns.com/model/5030?t=4)。下表的长大衣和裙裤保留作早期转台记录。

沿用[四人分件画稿](studies/prompts.md)确定款式、长短和装饰。下列资料用于决定主裁片、缝合关系和开口。裁片尺寸来自本项目的三维量体结果。不同纸样的细节允许变化。

| 款式 | 主布片选择与穿法 | 参考 |
| --- | --- | --- |
| 翻领和立领衬衫 | 两个带门襟的前片、后片、后育克、左右各一片袖。袖筒沿腋下合缝。前中线和领座留开口，解扣后穿袖，合拢时扣点配对。 | [Lekala 6054 裁剪清单和工序](https://www.lekala.co/files/models/1349/1349_instruction_pdf_9472.pdf)、[Fairfield 门襟](https://threadtheory.ca/blogs/sew-alongs/118573445-fairfield-sew-along-apply-interfacing-sew-the-placket) |
| 针织短袖 | 整前、整后、左右各一片袖、独立领条。套头，肩线稳定，领口允许伸展。 | [短袖裁剪与装袖](https://elina-patykova.ru/wp-content/uploads/2023/06/tutorial-basic-t-shirt.pdf#page=3) |
| Hale 针织背心 | 整前、整后、领条和两条袖窿包边。保持肩缝和侧缝，依靠针织与包边回弹。 | [针织背心裁片与包边](https://ourlette.com/blog/sew-a-tank-top) |
| Lucian 西装马甲 | 左右分前片、背片。保留前开口，和衬衫分开。门襟和内衬可按款式变化。 | [马甲结构示例](https://www.lekala.co/files/models/1358/1358_instruction_pdf_9202.pdf) |
| 侦探长大衣 | 左右前、侧、后片和大袖小袖。后中缝在开衩处终止。保留原稿单排扣。 | [Chesterfield 大衣主布片](https://patternindex.app/patterns/chesterfield-coat/) |
| 雀儿短夹克 | 每侧前中片、侧前片、后片、大袖与小袖。通过前分割缝包容胸廓，布料跨过前中线，下方逐渐收腰。 | [Lekala 2202 裁片表与缝合次序](https://www.lekala.co/instructions/2202/en/fcaff8ed) |
| Lucian 礼服外套 | 上身分前、侧、背片，分腰线接下摆，保留后开衩。披肩为搭接层。 | [Garment Cutting in the Twentieth Century，第 129 页](https://upload.wikimedia.org/wikipedia/commons/3/3f/Garment_cutting_in_the_twentieth_century_%28IA_garmentcuttingin01hert%29.pdf#page=129) |
| 长裤、短裤、裙裤 | 左右前后共四片，分开内缝、外缝和裆缝。裙裤在每片内保留放量，褶裥与另一条裤腿互不焊接。 | [新墨西哥州立大学制裤工序](https://pubs.nmsu.edu/_c/C227/index.html)、[裙裤制作示例](https://www.sister-mag.com/content/uploads/sm32_en_divided-skirt.pdf) |

## 物理依据

[Seams and Bending in Cloth Simulation](https://diglib.eg.org/items/1e040067-1e01-478c-9cab-77943f5b7935) 研究了接缝附近抗弯性能的变化。[True Seams](https://filedn.eu/l8vDXhPLwQPyaW6XewVeXCk/publications/trueseams/paper.pdf) 区分了缝线、缝份和缝制次序。项目用缝边与跨缝约束近似加强带。约束参数属于造型试验，未经真实织物拉伸或弯曲测试。

## 制作工程与验证范围

在 [Transfer.blend](models/Transfer.blend) 打开默认隐藏的 `Unsewn panels` 集合，可检查 45 件主布面（含扎入裤腰的背心变体），共 235 片、7,607 对缝边。裁片保留三维预摆形状。独立缝边通过 `stitch_pair` 配对并在成衣上共用顶点。门襟、开衩和独立衣层保留自由边。尚未反展成可直接裁布的平面纸样，口袋、纽扣等附件也没有完整缝份。

- [标记接缝](studio.html#group/detective/25/100//2//clay//seams/0)可定位跨缝加强的位置。四人各自从站姿到目标动作，梭织和针织缝边的最大伸长分别为 3.42% 和 8.64%。这里只限制缝边拉长。局部压缩仍偏大，侦探大衣个别缝边在动作末端缩短约 81%。296 个衣件采样未发现主布面自交，部分衣物与皮肤、其他层仍有交叉。
- [雀儿衬衫](studio.html#dress/quer/10/0//2//clay/shirt/seams/100)的两边门襟独立，解扣试样中间距增量的中位数约 199 毫米。[Hale 背心](studio.html#dress/hale/0/0//2//clay/vest/seams/100)通过针织领口伸展，试样领宽增加约 21%。滑块演示两种开口的形变，未模拟人体穿过开口的轨迹。饰件跟随仍需复核。

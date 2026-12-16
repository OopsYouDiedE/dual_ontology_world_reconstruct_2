# 四人衣橱 · 量体与裁剪依据

本次按项目的四套日装分别制版。沿用已确认的燕尾服、单下摆六片裙、卷袖工装与长礼服配短披肩。旧图中的长大衣、分腿裙裤只提供色彩与穿搭线索。训练装另列。以下是裁剪选择，试穿结果以实算记录为准。

## 量体

从当前四个角色的 A 姿势逐个取样。只导出皮肤、头颈、手足和鞋等保留件，量围时去掉鞋、手、头发等。给三角形与水平面求交，按连通轮廓分开胳膊和身躯，再量凸包周长，近似不勒进凹陷的软尺。膝和踝取单腿。腰口是设计佩戴高度，肩顶沿肩关节所在的矢状面取上缘，袖长经肘关节到腕关节。臂根与裆底分别取手臂、双腿开始分离的截面。记录均为模型毫米，未套用真人均码。

| 人物 | 领围 | 胸围 | 腰口围 | 臀围 | 单膝 | 单踝 | 肩顶经肘至腕 | 腋下高度 | 裆底高度 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 侦探 | 331 | 869 | 627 | 809 | 322 | 189 | 563 | 1317 | 871 |
| Hale | 375 | 1086 | 871 | 1086 | 443 | 207 | 574 | 1350 | 872 |
| 雀儿 | 264 | 731 | 514 | 837 | 300 | 173 | 483 | 1244 | 841 |
| Lucian | 331 | 896 | 625 | 885 | 333 | 193 | 581 | 1402 | 950 |

[查看截面尺寸、取样高度、关节点和素体校验值](body.json)。在项目根目录依次运行 `node tools/character_fit/atelier/body.cjs` 和 `python tools/character_fit/atelier/body.py` 可重取样。Python 需 NumPy 与 SciPy。

## 结构来源与取舍

| 角色与衣物 | 取用的裁剪关系 | 原资料 |
| --- | --- | --- |
| 侦探正装衬衫 | 左右前身、后身与过肩分开。门襟在前片折出。袖口开衩后装克夫，领座接领圈，翻领接领座。 | [Thread Theory · Fairfield](https://threadtheory.ca/blogs/sew-alongs/118573381-fairfield-sew-along-cut-into-your-fabric) · [Lekala 6054](https://www.lekala.co/files/models/1349/1349_instruction_pdf_9472.pdf) |
| 侦探与 Lucian 西裤 | 分前后裤片、侧缝、下裆、前后浪与腰头。分别按臀围、裆深和鞋口定宽度。 | [新墨西哥州立大学 · Making Perfect Pants](https://pubs.nmsu.edu/_c/C227/index.html) |
| 侦探燕尾服 | 按图册区分前身和腰节以下的构造。保留前腰横带、收窄的前角和两条独立后尾，后开衩不封死。 | [Vincent 晚礼服](https://en.wikisource.org/wiki/Page:Vincent%27s_systems_of_cutting_all_kinds_of_tailor-made_garments.djvu/92) · [项目历史图版](../formal-reference.md) |
| 侦探领带 | 沿斜纹取宽窄差和尖端。保留项目领带夹与礼服饰品。 | [iThinkSew 领带](https://ithinksew.com/files/product/1283_MELVINMENSNECKTIE_52380615.pdf) |
| Hale 汗背心 | 针织前后片围出领圈、袖窿，包边独立处理。 | [Nantes 男背心](https://fabrico.design/nantes-mens-tank-top-sewing-tutorial-2/) |
| Hale 背带裤 | 胸兜及围兜接前腰，背带从后腰交叉过肩，前端用扣件。裤脚按原画加翻边。 | [Megan Nielsen · Flint](https://blog.megannielsen.com/2019/01/flint-free-add-on-overalls/) |
| Hale 工装夹克 | 过肩、拼接衣身、袋盖、袖片、腰边和袖口。卷袖和露出的反面按立绘改短。 | [Lekala 牛仔夹克 5489](https://www.lekala.co/files/models/811/811_instruction_pdf_8766.pdf) |
| 雀儿及 Lucian 内衫 | 袖身放量收进窄袖口。两人保留不同高度的立领。 | [Lekala 衬衫 2666](https://www.lekala.co/files/models/3234/3234_instruction_pdf_56726.pdf) |
| 雀儿六片裙及袜筒 | 从腰到臀调收放，六片一圈，一个下摆，另留开口。袜筒沿后缝闭合，靴内部分简化。 | [Bharat Skills · 六片裙](https://bharatskills.gov.in/pdf/E_Books/Dress_Making_Volume_I_of_II_Practical.pdf#page=95) · [历史长袜复原](https://pmc.ncbi.nlm.nih.gov/articles/PMC11750143/) |
| 雀儿短夹克 | 利用中心片和侧片分配胸腰差，保留两片袖、双排扣和翻折前襟。 | [Lekala 2202](https://www.lekala.co/instructions/2202/en/fcaff8ed) |
| Lucian 马甲 | V 口、收腰、尖角下摆，扣合与后调节分开。 | [Lekala 5954](https://www.lekala.co/files/models/336/336_instruction_pdf_10310.pdf) · [Lekala 2756](https://www.lekala.co/files/models/3325/3325_instruction_pdf_58141.pdf) |
| Lucian 礼服和披肩 | 长礼服裙摆从腰节分剪，前短后长。披肩沿衣领与肩斜另取，后过肩不与袖子缝死。 | [Vincent 长礼服](https://en.wikisource.org/wiki/Page:Vincent%27s_systems_of_cutting_all_kinds_of_tailor-made_garments.djvu/88) · [披肩](https://en.wikisource.org/wiki/Page:Vincent%27s_systems_of_cutting_all_kinds_of_tailor-made_garments.djvu/220) |
| Lucian 鞋罩、领巾及雀儿丝巾 | 鞋罩外侧开合。领巾收窄中部、两端展开，结心和自由飘带分区。 | [The Dash Spat](https://www.sewmarkfrancis.com/sewingpatterns/p/pklzqjlzwjcnhwozn7lgwc84okjhch) · [Reading Museum 领巾藏品](https://collections.readingmuseum.org.uk/pdfs/H59A.pdf) |
| 训练衣与短裤 | 针织衫取前后片、领边和短袖。短裤取弹性腰与贴身裤脚。 | [新西兰技术课程 T 恤排料](https://technology.tki.org.nz/content/download/38883/198802/file/Year%2010%20T-shirt%20design%20worksheets%20and%20programme%20of%20learning.pdf#page=44) · [Jalie 3242](https://jalie.com/products/underwear-for-men-women-and-children-sewing-pattern) |

资料用于确认结构和连接顺序。所有尺寸、放量和接缝采样按项目素体重算。模拟纸样以净缝线为界，翻折、粘合衬与里布按需要约成一层中面。扣眼、车线和纽扣独立标记或锚定，不为扣子扭曲主布网格。实体裁制还需缝份、里布、面料实测与试样。

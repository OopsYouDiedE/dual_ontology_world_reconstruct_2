# 换乘层 · 人物拟合研究

[36 页对照报告](review.html)　·　[游戏实机](review.html#game-layers)　·　[三维转台](studio.html#group)　·　[重建实测](methods.html)　·　[原画拟合台](index.html)　·　[定位数据](atlas.js)　·　[原画与提示词](prompts.md)

在本目录直接用浏览器打开 `index.html`。本组以长衣四人稿为准。侦探、Hale、雀儿和诗人已接入[玩家控制器](../../../assets/characters/scholar/README.md)，游戏沿用原有动画库。其余五人为造型和试衣样本。没有取用项目中的交互物品外观。人物年龄感、内搭、服装背面、侧向厚度和除侦探以外的身高都是拟合提案。

## 侦探走跑与前襟

[三方向动作视频](evidence/detective-gait.mp4) · [逐件穿衣](evidence/dressing-detective.png) · [控制器与复测](../../../assets/characters/animations/README.md)

视频用游戏动画树在固定位置演示站立、慢走、正常行走、跑步、加速和停步。日常行走以 1.85 米/秒为基准。侦探保留原画的单排扣，前片过腰后收出两个下角，在侧腰与后尾共用十段缝边。款式属于项目改版，前角、弧度和长度为造型选值。下方四人动作视频与四人游戏截图记录前一版，侦探更新以本节为准。

### 侦探衬衫与燕尾服

[试衣](dressing.html)可在系领带前勾选「解开侦探衬衫」，也能翻起衣领、隐藏纽扣、单独看一件。下图使用同一组网格。[Blender 工程](models/DetectiveTailoring.blend)默认打开第 40 帧，展示开襟。第 1 帧扣合，第 80 帧翻起衣领。两件衣服在 A 姿下并排摆放，每片布和每颗扣都能单独选取。红线为接缝，边属性 `stitch_pair` 在同一件衣服内配对。游戏使用扣合版，翻领与解扣只用于检查结构，未模拟扣子穿过扣眼的过程。

| 衣物 | 连接与开口 | 五金 |
| --- | --- | --- |
| [衬衫](evidence/fastening-shirt.png) | [衣身接领座、领座接翻领](evidence/neck-shirt.png)各 32 段。[门襟](evidence/edge-shirt.png)和底襟各接一侧前片，前中可[解开](evidence/shirt-open.png) | 7 颗前扣和 2 颗袖扣均有对应开口 |
| [燕尾服](evidence/fastening-coat.png) | [底领](evidence/neck-coat.png)沿前后片接 34 段，左右驳头各接 21 段。[门襟](evidence/edge-coat.png)与底襟分开 | 2 颗前扣有对应开口，6 颗袖扣为装饰 |

每颗扣独立使用 9 个顶点、4 个四边面。先排完整布面，再沿既有横边切短口，开口两端保持相连。纽扣和扣眼均不改变衣身走线。门襟、袖口与领子保留较细的结构。二维裁片图按叠穿状态展开，单穿衬衫和叠穿时局部细分数会有差异。

[肩部](evidence/shoulder-shirt.png)在领根和袖山之间留出空间。单穿时放松贴身凹凸，叠穿时保留燕尾服下方的间隙。[单扣袖口](evidence/cuff-shirt.png)沿前臂向手腕收窄，开衩位于外后侧。游戏绑定姿势下两端均垂直于各自前臂，轴向宽 37 毫米。此处采用普通单扣袖口，[法式双层袖口](https://www.etonshirts.com/us/en/page/cuff)另有回折。

| 主布面四边形边长的第 10 至 90 百分位 | 旧三维源网格 | 新试衣网格 | 游戏绑定姿势 |
| --- | ---: | ---: | ---: |
| 衬衫 | 7.7–23.8 mm | 8.0–16.1 mm | 8.2–16.5 mm |
| 燕尾服 | 8.2–39.6 mm | 7.1–17.2 mm | 7.1–17.9 mm |

统计主布面每个四边形的四条边，排除三角化对角线和独立辅件。旧网格已含不均匀分段。版型和面数已改变，这些分布不能直接解释为面料拉伸率。腋下仍有短边，领口、腋下、腰带和领带等衣层会局部相交。

在仓库根目录运行 `node tools/character_fit/cut_source.cjs` 和 `python tools/character_fit/cut_chart.py`。使用含 NumPy、SciPy 和 trimesh 的环境，从 `tools/character_fit` 导入 `game_export` 并调用 `export('detective')`。再运行 `python tools/character_fit/verify_tailoring.py` 核对 GLB 的缝边、权重、袖口和扣眼。用 Blender 后台执行 `tools/character_fit/fastening_blend.py` 生成工程并回读三种姿势。用 `node tools/character_fit/fastening_proof.cjs` 更新近景。

### 衬衫平铺与静态约束试穿

[高清裁片图](evidence/shirt-flat.png)按同一比例展开 12 片中面。[试穿对照](evidence/shirt-drape.png)左列为原网格，右列为约束结果。未替换游戏资源。

从已有三维衬衫沿缝边拆片，先做共形展开，再拟合边长和同缝两侧的长度。平面三角形方向一致，未检出边界交叉。袖片腋下仍有过密的短边。平面尺寸是反推值，不能用作实裁纸样。

以原穿着位置初始化，用平面边长与对角线限制拉伸和剪切。缝边共用求解点，袖口固定，另加弯曲、位置、腋下分离和皮肤距离约束。对比同一批布边相对平面长度的绝对偏差，第 90 百分位从 11.90% 降至 5.29%，最大偏差仍有 29.61%。Blender 检测的非相邻布面相交三角形对从 230 降至 89，与裤腰相交从 59 降至 38，与素体均为 0。此实验只验证静态 A 姿。

从仓库根目录运行 `node tools/character_fit/cut_source.cjs`，再用带 Pillow 的角色拟合环境运行 `python tools/character_fit/shirt_drape.py`。使用 `node tools/character_fit/shirt_drape.cjs` 出对照图，用 Blender 后台运行 `tools/character_fit/check_shirt_drape.py` 复核相交数。

### 侦探头肩与摆臂

以[四人正面稿](studies/company.png)左一和[游戏待机图](evidence/player-layers.png)左一对照。发顶到鞋底记为 100%，沿水平线量外轮廓。头部高度不变，脸侧、耳廓、镜架和鬓角一起调整。领座和肩片一起下移，袖口不再套用衣摆的放量。修正只应用在游戏导出和侦探动作库中。

| 投影量 | 正面稿 | 调整前 a7653ff1 | 调整后 |
| --- | ---: | ---: | ---: |
| 发顶下 8% 处的耳侧宽 | 8.8% | 7.8% | 8.7% |
| 发顶下 20% 处的肩袖宽 | 25.0% | 30.3% | 28.2% |
| 离中线左右各 10% 处，发顶至肩线的平均距离 | 17.0% | 16.1% | 16.7% |

游戏颈部和四肢恢复到 a7653ff1 的轮廓。旧版 8a517207 把肩袖压到 24.8% 时也压窄了上臂。现在按素体限制衣物内收量。按[分层原画](plates/detective.png)核对，发顶下 20% 处衬衫为 27.6%，原画为 23.7%。训练服随肩臂恢复，现为 26.6%，原画为 23.2%。

原画为 A 姿，游戏为待机姿势，表中数据反映画面比例。正常步行每周期等距采样 36 次，两腕关节沿角色左右轴的间距从约 47.6–47.7 厘米变为 41.1–45.3 厘米。前摆向内收，经过胯侧时留出空间。[头肩近景](evidence/player-heads.png) · [动作截图](evidence/player-actions.png)

## 领口、裁片和游戏服装

[侦探](cuts.html#detective/neck) · [Hale](cuts.html#hale/neck) · [雀儿](cuts.html#quer/neck) · [诗人](cuts.html#lucian/neck) · [四人动作视频](evidence/garment-motion.mp4) · [正面](evidence/player-cast.png) · [背面](evidence/player-reverse.png) · [跨步](evidence/player-stride.png) · [跑步](evidence/player-run.png)

选择「领子修订」查看领窝净长、后中及左右肩位。七处领口沿模型边界取点，三维领片从相同顶点起缝。二维图采用项目自选领高和曲率，领座两端给门襟留位。肩位按各衣身网格选点，标出的长度沿边累计。挂面和后领贴边为示意，实裁需随衣身描取。翻折量还要随面料厚度打样。实时模型共用面领和底领的中面，侦探驳头沿前片翻折线连接。

- 侦探燕尾服、雀儿短夹克、诗人礼服选用[前片连驳头和斜裁底领](https://patternmakerpro.com/academy/docs/pattern-drafting/necklines-collars/notched-lapels/)，底领在后中合缝，面领接[挂面及后领贴边](https://blog.closetcorepatterns.com/sewing-the-collar-and-lapel-sienna-maker-jacket-sewalong/)。
- 侦探的[衬衫领](https://threadtheory.ca/blogs/sew-alongs/118574021-fairfield-sew-along-the-collar)与 Hale 的[夹克领](https://www.threadsmagazine.com/2020/06/12/collar-stand-construction-techniques)分出内外领座、面领和底领。雀儿和诗人的[立领](https://www.lekala.co/files/models/2844/2844_instruction_pdf_40245.pdf)只保留内外两片。

点击衣名可查看按网格缝线展开的 129 片主布面，含训练服。点击接缝可核对两侧，展示的是网格边段。领片单列，装饰件及部分附件未展开。二维展开会产生伸缩，未加缝份、粘衬和整烫量。[四张生图初稿](studies/cuts.md)保留供配色和款式参考，其中的领片和编号已停用。

游戏中将玩家的 `hero_id` 设为 `detective`、`hale`、`quer` 或 `lucian`，按 O 依次切换训练服、内搭和全套服装。游戏按同一控制器身高缩放。羊毛、帆布、棉布、丝料、针织各用一组惯性和阻尼参数，接缝附近限制摆幅。参数为视觉调校值，未做实布力学测量。动作测试覆盖驱动、权重和回稳，不判断每帧是否穿插。

## 侦探镜框与脸型

[眼镜正面近景](detective.html#0/rim)　·　[斜侧](detective.html#45)　·　[眼镜侧面近景](detective.html#90/rim)　·　[Godot 实机](evidence/player-heads.png)

正式模型保留原镜圈形状，线径由 1.30 增至 2.60 毫米。以原画侧面为参考，头部摆正时，两个镜圈共面，下缘向脸侧倾斜 7°。镜桥中心线保持原位，加粗后最近的镜桥顶点距皮肤约 0.60 毫米。镜腿经过耳廓上方，动作时眼镜跟随头部。页面可单独试调下颌、鼻唇和眉眼，试修未写入正式模型。

## 原画素体三视图

[四人校准台](anatomy.html)　·　[正面](studies/anatomy_front.png)　·　[背面](studies/anatomy_back.png)　·　[正侧面](studies/anatomy_side.png)　·　[原画来源与生成记录](studies/anatomy.md)

正面使用初始四人立绘和 [A 姿原画](studies/company.png)，背面和侧面再参照正面。三张画稿均未使用模型截图。选择“校准前”或“校准后”可调节画稿叠加，查看骨架和网格。方位按人物自身旋转，角色顺序固定。

赤脚对齐地面，按正背两面估算横向宽度，侧面估算厚度，三向膝位取中位数。保留四人身高差、头颈、脚形和手指。40 个截面测量值相对画稿的平均绝对差从约 25.0 毫米降到 8.9 毫米。它衡量选定位置的投影差，不能代表全身解剖误差。Hale 肩背的侧面厚度和诗人膝高仍有偏差，调整有限幅。

[动作转台](studio.html#group/detective/0/0//4//color//hair/walk)的“素体校准”默认开启，可切回原始绑定。该转台的服装继续沿用原来的人体。Blender 在共享网格上保留可选形态键 `Bare anatomy study`，默认值 0。在第四层 A 姿查看时可调到 1，返回服装层前复位。转台的赤脚落地平移单独处理。

## 校准后逐件试衣

[从素体开始](dressing.html#daily/0/0/all)　·　[穿齐](dressing.html#daily/6,6,7,8/0/all)　·　[训练服](dressing.html#training/2/0/all)　·　[四人正面](evidence/dressing-cast.png)

| 逐步对照图 | 出场服顺序 |
| --- | --- |
| [侦探](evidence/dressing-detective.png) | 衬衫、长裤、腰带、领带、皮鞋、燕尾服 |
| [Hale](evidence/dressing-hale.png) | 针织背心、背带裤、腰带、腰巾、工装靴、工装夹克 |
| [雀儿](evidence/dressing-quer.png) | 立领衬衫、长袜、六片裙、腰带、系带靴、短夹克、围巾 |
| [诗人](evidence/dressing-lucian.png) | 衬衫、长裤、马甲、领结、皮鞋、鞋罩、礼服外套、披肩 |

独立页面使用校准后的四人 A 姿和既有分件网格。每一步都保留完整素体和已穿的主衣片，穿裤装时收下摆，穿外套时收紧内搭，穿鞋后按鞋底落地。雀儿的长袜在穿靴前补出独立的袜脚，靴内沿用原来的袜筒。训练服独立试穿。素体上的深灰遮挡仍是预览材质。

39 个静态状态包含 4 个素体、27 步出场服及 8 步训练服。对浏览器输出的 118 个衣件样本进行三角形相交检查，未检出衣物与素体相交。衣层之间仍有局部交叉，包括衬衫与领带、裤腰及燕尾服，夹克与背带裤、围巾与领口、礼服外套与马甲。播放逐步切换静态结果，不模拟穿衣路径。游戏读取新版试衣网格，旧动作转台与 Transfer.blend 保留原方案。

## 素体动作与发型

[三栏同步比较](drivers.html#quer/brace)提供简化驱动 A、完整蒙皮 B、完整蒙皮加 SOMA-X 姿势修正 C。默认输入相同的角度参数，三栏同步播放。切换“左栏还原上一版”可看旧角度和减幅修正。旧版屈膝 78°、当前 61°，直接比较发布版本会混入姿势深浅的差异。

| 动作末端 | A 与 C 平均距离 | B 与 C 平均距离 | B 与 C 最大距离 |
|---|---:|---:|---:|
| [举手](drivers.html#hale/wave) | 8.61–10.98 mm | 1.42–1.53 mm | 31.52–33.80 mm |
| [屈膝](drivers.html#quer/brace) | 18.75–20.59 mm | 3.05–3.13 mm | 45.00–48.47 mm |
| [迈步](drivers.html#lucian/walk) | 19.96–24.88 mm | 1.66–1.81 mm | 27.54–29.30 mm |

表中范围取四人的最小和最大结果。每人计算 18,056 个对应顶点的空间距离，不按表面积加权，包含整体平移。A 用左右脚各自贴地和近似关节中心，B 与 C 共用拟合后的关节与整体高度调整。只有 B、C 之间的差异能单独归因于姿势修正。灰模近景可见抬臂时肩峰变低，屈膝时臀部轮廓上移，膝后过渡更平顺。

[打开骨架转台](studio.html#group/detective/45/100//4//color//hair/brace//rig)　·　[骨架透视图](evidence/body-rig.png)　·　[8 秒动作片](evidence/body-motion.mp4)　·　[四人着色图](evidence/body-actions.png)　·　[头发与肩颈近景](evidence/body-portrait.png)　·　[各自动作](evidence/body-signature.png)

在[迈步](studio.html#group/detective/-35/100//4//color//hair/walk)、[屈膝前伸](studio.html#group/detective/45/100//4//color//hair/brace)、[举手示意](studio.html#group/detective/0/100//4//color//hair/wave)和[各自动作](studio.html#group/detective/24/100//4//color//hair/signature)中拖动进度，勾选“骨架”查看关节位置。青色表示主要关节，橙色标出扭转骨。发型和眼球跟随头部。雀儿沿用现有胸线，深色遮挡仅供显示。

在[雀儿侧面灰模](studio.html#dress/quer/-72/100//4//clay//hair/brace)切换“姿势修正”，观察髋前、膝盖与肩部。开关两侧都使用完整蒙皮。开启后，在蒙皮前加入 [SOMA-X](https://nvlabs.github.io/SOMA-X/latest/api/somalayer.html) 按角色和姿势预测的体表变化。[对照图](evidence/body-corrections.png)每排前两格为 Hale，后两格为雀儿，每组左关右开。

四人使用各自的拟合 A 姿和完整原生权重。离线计算关节变换和姿势修正，转台按当前进度插值并逐顶点蒙皮。为减轻关节折叠，调整了屈膝、举手的幅度，专属动作重新摆姿。没有模拟肌肉受力、接触或脚底锁定。上述既有对照图、动作片和三栏算法比较保留校准前绑定，供复核。

## 素体与裁片检查

- [四人正面](evidence/base-front.png)和[五向转身](evidence/base-views.png)来自校准前等比例网格，顺序为侦探、Hale、雀儿、Lucian。可在[素体转台](studio.html#group/detective/0/0//4//color//bare/signature)旋转查看。深灰色只用于预览遮挡，皮肤保留独立材质。
- [雀儿高度对照](evidence/base-height.png)上排红点是早期拟合的胸部最前点，距地 1202 毫米。下排青点是垂直上移 35 毫米的试样，保持横向与前后坐标。虚线标出另一排的高度。项目从肩线向下取肩至髋距离的 23% 作为胸线，换算为 1237 毫米。[侧面原稿](plates/turn_quer.png)画了外套，只能粗估。试样没有写入母版。[新画稿与两版投影](quer_fit.html)以肩顶和腰线、肩顶和裆点分别复核，两者都更接近下排。
- [主裁片表与验证范围](cutting.md)列出各件的缝边和开口。可检查[接缝](studio.html#group/detective/25/100//2//clay//seams/0)、[衬衫开襟](studio.html#dress/quer/10/0//2//clay/shirt/seams/100)及[弹力背心](studio.html#dress/hale/0/0//2//clay/vest/seams/100)。此处转台记录早期裁片研究。

## 对照资料

- [动作中的衣物](garment_motion.html)汇总穿着实验、物理与学习方法，附裁片改造前的[九人布面数据](cloth_measurements.csv)。[素体](studio.html#group/detective/0/0//4//clay)保留完整身体，深色遮挡仅用于显示。[布面形变](studio.html#group/detective/30/100/10/2//strain)显示相对站姿的主方向伸缩。[裙裤单件](studio.html#dress/quer/30/100/10/2//strain/culottes)可以拖动检查动作中段。
- [离线报告](../../../output/pdf/CharacterReview.pdf)的第 1–4 页比较正面、动作、合装和无发头像，第 5–7 页是 Godot 实机，第 8–19 页逐人比较主角，第 20–29 页检查配角。第 30–35 页检查[眼睛](review.html#eyes)、[耳廓](review.html#ears)、[双轴俯视](review.html#down45)、[内搭接口](review.html#seams)、[训练服](review.html#training)与[裤裆](review.html#hip)。第 36 页汇总轮廓指标。
- [俯视四人](studio.html#group/detective/45/0/down)的镜头水平绕转 45°，同时从上方俯看 45°。原始无发六视图的第六格仍是水平斜前。新增[俯视补图和提示词](studies/down45.md)使用了网格构图引导，不能作为独立精度证据。
- [内搭灰模](studio.html#group/detective/45/0/down/2/yoke/clay)可以切换到训练服并打开布线。领肩和腰胯可单独近看。[裤裆动作检查](studio.html#group/detective/30/100/10/3/hip/clay)便于拖动动作滑条。袖窿沿同件衣身接合。门襟、背带、马甲和披肩在搭接处保留独立边。
- [原始网格工程](models/Transfer.blend)含九人四层以及四位主角的眼部示意。时间轴第 1、25、49 帧分别为 A 姿、各自的拟合动作和复位。[查看转身影片](models/ensemble.mp4)。
- [侦探头像](studio.html#turn/detective/0/0/match)可独立旋转，与成衣立绘和合装原稿并排。取消发型与眼镜会同时切换到无发头部设定。[六面校形](studio.html#six/detective)支持查看原生布线。
- [制作与复现](../../../tools/character_fit/README.md)列出依赖、模型署名和实验范围。服装研究使用动作褶线，玩家皮肤使用固定笔触和骨骼蒙皮。五名配角只有基础头形和服装，未做主角级眼球和表情。

## 分件与动作

四位主角沿用各自的四层立绘和配对侧背图。新增[分件与动作原稿记录](studies/prompts.md)。选择整页或一个小格可放大查看。分件格各自缩放，量尺寸时用穿在人物身上的原稿。

| 角色 | 衣物拆分 | 动作四视图 | 重点 |
| --- | --- | --- | --- |
| 侦探 | [长呢衣与内搭](index.html#detective/wardrobe) | [跨阶](index.html#detective/pose) | 抬膝牵开前襟，背衩随之打开 |
| Hale | [夹克与背带裤](index.html#hale/wardrobe) | [双掌承托](index.html#hale/pose) | 卷袖与手腕留出活动空间 |
| Quer | [短夹克与裙裤](index.html#quer/wardrobe) | [快步](index.html#quer/pose) | 双尾围巾、独立的宽裤管 |
| Lucian | [长衣、马甲与短披肩](index.html#lucian/wardrobe) | [抚胸](index.html#lucian/pose) | 前臂压住领结，右肩抬起 |

## 如何判断拟合

1. 选“正面叠图”，拖动滑条。先让瞳线、肩、肘、腕、髋、膝、踝对齐，再考虑衣服。肩线的端点取上臂转动中心，腰线取衣物腰带或收腰位置。骨点示意中的颏点只作头高参照。
2. 选“四层并排”。从左向右依次为完整造型、内搭方案、贴身训练服与表层肌群示意。四列是同姿绘制的造型对照。训练服用于观察体积，成衣下不强制套上所有试衣层。肌群线标在不透明的人台上，只说明主要体积和走向。
3. 选“正侧背”比较纵深。侧面为垂臂，背面与正面为低 A 姿。衣长、前后错位与中心线优先于随机产生的细褶。不同原画存在少量姿势和比例漂移。切换到原画可检查边界。两人共用一张侧背图，穿披肩的老妇另有一对去披肩图。

| 成衣与三个内层 | 侧背原画 | 发顶至地面试值 | 先保留的特征 |
| --- | --- | ---: | --- |
| [侦探](plates/detective.png) | [左组](plates/turn_detective.png) | 1760 mm | 长直门襟、黑绒翻领、后中衩 |
| [Hale](plates/hale.png) | [右组](plates/turn_detective.png) | 1810 mm | 短夹克、卷袖、背带、右侧腰巾 |
| [Quer](plates/quer.png) | [左组](plates/turn_quer.png) | 1640 mm | 双尾围巾、高腰、两条阔裤管 |
| [Lucian](plates/lucian.png) | [右组](plates/turn_quer.png) | 1850 mm | 领结、短披肩、前短后长的衣尾 |
| [搬运工](plates/porter.png) | [左组](plates/turn_porter.png) | 1720 mm | 扎带、断环背纹和绑腿 |
| [工科生](plates/student.png) | [右组](plates/turn_porter.png) | 1730 mm | 小立领、眼镜、斜向的书包带 |
| [售票员](plates/conductor.png) | [左组](plates/turn_conductor.png) | 1660 mm | 帽檐、束腰、箱褶长裙 |
| [老妇人](plates/elder.png) | [两组](plates/turn_elder.png) | 1530 mm | 腰封、垂袖和披肩两边的流苏 |
| [职员](plates/official.png) | [右组](plates/turn_conductor.png) | 1800 mm | 圆顶帽、敞开的呢衣、马甲表链 |

## 量法与边界

`atlas.js` 的坐标以 1774 × 887 原图左上角为原点，单位为像素。正面用各列中轴配准，左右肢体取对称平均。侧背按发顶或帽顶、鞋底等比缩放。离地估值 = (鞋底行 − 定位行) × 试设身高 ÷ (鞋底行 − 发顶行)。结果取至 5 mm 供比较，不代表制作公差。头身比以图上发顶至颏点的距离估算。帽子另计，发型、鞋底和透视仍会影响结果。各人的比例没有硬套成相同头身。

长衣侦探正面膝点约高 580 mm，原白模为约 473 mm。前者来自立绘投影，后者来自绑定矩阵。姿势重定向之前应先验脚底、膝盖弯曲方向和掌点，不能直接用插画量值改动共用骨架。画稿未锁定时，先在本目录比较造型。

## 后续关键帧目录

下列是拟合要预留的活动区域和接触点。当前四人各完成一组动作。表中更多交互尚未逐一重绘或做布料修形。

| 动作 | 独立定格时最值得比较的节点 |
| --- | --- |
| 上楼、下楼 | 前脚落阶、单腿承重、后脚离地、膝顶开前摆。下楼单画降重心和足尖越阶 |
| 搬运与操作 | 探手、接触、受力、卸重、离手。比较同一肘角轻重两版 |
| 下棋 | 手悬停、指尖夹子、腕移、棋子触盘、指尖分离 |
| 狂奔推车 | 掌心持续贴住握点，交替蹬地、跨步与回收，减速时转换支撑 |
| 伞降与钩索飞行 | 虚构滑翔时的展开与减速，绳索由松到紧、绕支点摆过最低点、释放 |
| 踩球、滚筒 | 球面多向纠偏，滚筒沿单一轴转动，各自检查触点速度和髋部反向配平 |
| 搬梯、架梯 | 扛起、换握、梯脚着地、绕梯脚转起、末端就位 |
| 跳水与轻物跃升 | 入水、冲量传递、轻物离水、顶点、回落。数十米效果需单独核算能量和传递机制 |
| 台灯或提灯与镜子 | 固定光与手持光分别取样，镜面反射按法线两侧等角作图，检查手遮光 |
| 秋千 | 前后极点、经过最低点、收腿与伸腿、衣摆相对速度变化 |

所有交互只以通用几何体安排接触。以上为游戏构想，尤其是高空和水面动作。

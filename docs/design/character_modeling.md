# 人物建模定案 V2

> 当前玩家外观已改用[长衣侦探](character_fit/review.html#game-layers)。下文保留此前短衣首样的设计依据。现行比例、衣层和游戏验证以[人物拟合台](character_fit/README.md)为准。

2026-12-13　｜　东方帝国 · 承宪十一年　｜　适用于侦探、近景人物与街巷居民

**风格选定有明确体面转折的风格化写实。** 以石梯街的建筑体量、边缘厚度和环境光为准。脸部转折最柔和，头发按束塑形，厚呢衣保留宽阔折面，硬边留给领口、覆肩和袖口。画报只影响配色与造型，表面由场景光连续塑形，首样取消外描边。

**人体解剖是所有角色的验收条件。** 每种体型先完成一套完整、可动的人体母版，分别在无衣和穿衣状态下检查同一动作。肌肉结构、关节位置与受力关系保持一致，外观随体型、皮下组织和衣料厚度变化。6.5 头身只约束侦探首样。

**制作选定 Blender 四边面人体、解剖与姿势修正、纸样制衣与离线布料模拟、手工重拓扑。** 共用现有骨架，GLB 经 Godot 编辑器导入。四边面服务于变形和修形，最终轮廓由体积、衣料与光决定。先完成一名能走、能蹲、能握物的侦探，再扩展居民。详见[动作与衣褶制作](./character_cloth_motion.md)。

## 一　人物长什么样

![石梯街目标效果，放松与负重](./detective_cloth_target.png)

**成品观感以这张场景图为准。** 这是用项目画面生成的目标图，未在引擎内实拍。重点看肩背的光、衣料离体的空间和肘弯的折面。托箱手势需要单独制作。

![侦探造型参考。正侧背、面部与手部](./detective_concept.png)

图中青年侦探是本次选定的首样。发型、面相、服装和配色属于美术决定，具体身世与剧情身份留给叙事设定。**上图只取造型与材质，插画全身偏长，建模比例以下图为准。** 怀表细节展示手指与金属的关系，游戏内读表时表盘朝镜头。

![正面骨架与背面分块，按毫米标定](./detective_scale.svg)

| 看哪里 | 造型决定 | 在游戏中怎样判断 |
| --- | --- | --- |
| 后脑与肩背 | 偏分短发露后颈，低立领下有一小块枣红布标。浅 V 形覆肩接背中工字褶，衣摆齐胯 | 去掉颜色、挎包与道具，仍能从常用过肩角度认出侦探。转头时领口与下颌分离 |
| 脸与头发 | 直眉、略沉的上眼睑、清晰颧面、收住的嘴角。前额留一绺弯发，侧面露耳。发型用大束体块，发梢少量分叉 | 用眉眼变化表现专注，保留成年人的下颌与鼻梁。眼球有小高光，皮肤无油亮白斑 |
| 前襟与四肢 | 斜襟盘扣短呢衣、窄袖口、褶裥收脚裤、系带短靴。肘膝只留受力主褶，磨损收在袖边、鞋尖 | 左手提灯、右手看表、双手抱箱时，能读出指尖和抓握方向。肩背不挂大件，膝前不垂长摆 |
| 用光与材质 | 大色面区分羊毛、棉、皮和金属。用下颌、发束与衣片的体面转折接光。年代感来自配色与剪裁 | 暖灯下肤色和纸张分得开，冷巷里深衣与黑发分得开。纸纹、印刷噪点和投影不画进底色贴图 |

**首样色板**　下列 sRGB 色值作为中性光下的起点，进引擎后用同一套灯光复核。

| 墨发 | 深青呢衣 | 米白内领 | 暖灰褐裤 | 栗色皮靴 | 枣红布标 | 旧黄铜道具 |
| --- | --- | --- | --- | --- | --- | --- |
| `#272525` | `#33484A` | `#E0CDB0` | `#554D47` | `#463C36` | `#A64A37` | `#AF854C` |

**同一画风下的居民。** 按[第 05 卷的生活与服制](../worldbuilding_eastern_empire_v2/05_society_post_plague_customs_and_lifestyle_press.md)区分职业。书生以磨边立领学生服、旧学帽和腰间密封盒识别，码头工以靛蓝短褂、绑腿和肩上汗巾识别。远景先保留帽形、肩宽、衣长与重心，再删指节、线迹和面部细节。红标与尖角覆肩这组特征留给侦探。依据[第 25 卷](../worldbuilding_eastern_empire_v2/25_systemic_risk_whistleblowers_and_infinite_city.md)，日常人物遵循普通物理。进入异向重力场景时，由脚底接触、姿态和衣褶表现局部上下方向。

## 二　怎样从首样做到可用角色

### 1. 先固定尺寸和动作

使用 [whitebox_controller_anims.glb](../../assets/characters/animations/whitebox_controller_anims.glb) 的副本。Blender 按 1 单位 = 1 米，导入骨骼选择 `BLENDER`，切到 Rest Position。保留骨名、父子层级、绑定矩阵和 31 个动作。白模只有 264 个三角面，只用于定位关节和比对动作。新建可变形的四边面人体母版，沿原骨架塑形。

| 项目 | 采用值 | 依据 |
| --- | --- | --- |
| 鞋底到头顶主轮廓 | 1760 mm，6.5 头身，每头约 271 mm，下巴高约 1489 mm | [控制器](../../gameplay/player/ShoulderPlayer3D.gd)的比例与首样换算 |
| 眼线、镜头枢轴 | 1620、1540 mm | 控制器默认值，镜头枢轴与头骨关节分别定位 |
| 骨盆根、头骨轴、上臂轴 | 距地约 917、1512、1380 mm | 原 GLB 绑定矩阵，见比例图 |
| 手腕、膝、踝 | 距地约 873–876、473、65 mm | 左右细小差异随原骨架保留 |

以鞋底落地和握点对齐为准。原白模网格最低点约为 −41 mm，不能直接照抄包围盒或整体缩放骨架。先用简模验证转头、屈肘、抬膝与握持，避免到精修后才发现关节错位。

### 2. 先验人体解剖，再试衣

**静态检查。** 以正面、侧面、背面和斜后方的中性灰模核对骨点。先定位锁骨、肩峰、胸廓、骨盆、肘尖、髌骨和内外踝，再按主要肌群的起止点、跨过的关节、肌腹和肌腱走向塑造体积，最后加皮下组织和皮肤。放松时保留自然软组织过渡。骨点位置要能从多角度互相印证，不能用贴图补偿错误的轮廓。

**动态检查。** 每组动作都要看准备、受力、峰值、还原，左右侧分别复核。使用相同骨架、相同帧、相同相机依次查看完整人体、衣片半透明叠加和成衣。人体修正先在无衣状态独立通过。

| 动作 | 完整人体要检查什么 | 穿衣后要保留什么 |
| --- | --- | --- |
| 向前抱箱、侧抬手、爬梯高举 | 区分肩胛前移和上回旋。核对锁骨、肩峰、三角肌、胸大肌与背阔肌在腋前后形成的轮廓。抬高手臂时肩带参与，肩头不掉量，腋窝不夹成尖洞 | 抱合时背褶展开，高举时袖山随肩上移。领口留在颈根，厚呢跨过小凹陷 |
| 手心翻转、屈肘看表、同角度空手与托重 | 同时检查肱二头肌、肱肌、肱三头肌和前臂肌群。保持肘尖可定位，前臂旋转平顺过渡至腕部。固定相同肘角比较轻重，防止把弯曲角直接当作发力强度 | 上臂留袖管余量，肘内侧受压、外侧展开。袖口保持结构，腕部不拧细 |
| 负重转身、单手提灯 | 对照胸廓与骨盆的相对方向，核对斜方肌、腹斜肌及背部的左右拉伸和压缩。转身时腰部体积连续 | 肩线与腰线可相对转动，衣身有斜向牵拉，厚衣下不逐块显出腹肌 |
| 深蹲、跨阶、单脚承重、蹬地 | 骨盆随支撑腿转移，检查臀肌、大腿前后侧肌群、髌骨、膝窝、小腿肚至跟腱的衔接。屈髋时臀部不削平，深屈膝时大腿和小腿接触处自然压缩 | 裤腰随骨盆，膝前展平，膝后积褶。大腿抬起能顶开衣摆，鞋跟与足部同步 |

**同角度不同负荷。** 姿势修正负责关节周围的形状和体积。若相同姿势在轻重两版需要不同的肌肉紧张感，另用握持、承重阶段和负荷参数控制局部差量。不能仅凭关节角推算肌力。先看支撑、重心和接触，再看肌腹变化。自然的软组织压缩允许局部轮廓变化。

**当前骨架边界。** 原白模 31 段动作均带左右 `Shoulder` 旋转通道，52 根骨中没有独立肩胛骨，网格没有形变键。保留原有动画骨架，先用肩带与上臂相对胸廓的运动制作肩胛、三角肌和腋下修形。单骨角度无法区分前伸、外展与复合负重时，需增加组合驱动。现有 [CharacterRig](../../gameplay/crossing/CharacterRig.gd) 的扭转分配与[姿势修正器](../../framework/rendering/actors/CorrectivePoseDriver3D.gd)提供接入点。当前白模尚不能验证肌肉形变。

**复核资料。** 上肢肌群的起止与作用参照 [OpenStax 肩带和上肢肌群](https://openstax.org/books/anatomy-and-physiology-2e/pages/11-5-muscles-of-the-pectoral-girdle-and-upper-limbs)。高举时的肩胛联动参照[肩胛运动学系统综述](https://pubmed.ncbi.nlm.nih.gov/40845626/)，不同角色与动作不硬套同一角度比例。髌骨和大腿前后侧肌群的关系参照 [NCBI 膝部解剖](https://www.ncbi.nlm.nih.gov/books/NBK500017/)。

### 3. 在 Blender 完成可编辑母版与成衣

1. **体块与拓扑。** 先搭头、手、靴、上衣和裤子的体块。正背面通过后细修脸手。眼口做闭环，肩、髋、肘、膝与指节留变形环线。外衣先按裁片缝合和试姿，再提炼主要折面并重拓扑。生成图只作视觉参考。
2. **拆件。** 头脸、眼、发、手、上衣、裤、靴分件制作，共用一套骨架。领口、袖口、覆肩和盘扣保留厚度。源文件和无衣验收版本保留完整人体与修形。只在成衣运行副本中隐藏经全动作确认始终遮住的体面。换装时按衣物恢复对应区域。灯、表、可拾取挎包仍由交互系统管理，空手造型独立成立。
3. **蒙皮与表情。** 自动权重只作起点，每顶点最多 4 项归一化权重。手修虎口、肩窝、袖口和胯部。短发随头骨，短衣以蒙皮为基础，从日常屈肘到极限姿态逐级添加衣褶修正。首批表情键用 `blink_l`、`blink_r`、`brow_up`、`brow_down`、`smile`、`mouth_open`，与 [FaceExpression](../../gameplay/crossing/FaceExpression.gd) 对齐。
4. **材质。** 脸手和衣物分别展开 UV，贴图先画固有色，布料按需补法线和 ORM（R 遮蔽、G 粗糙、B 金属）。首样控制在约 3–5 万三角面，脸手与衣物各一套 2K 主贴图。此为试制预算，居民数量和裁减距离由实机场景测量后确定。

| 导出材质名示例 | 当前加载器的处理 |
| --- | --- |
| `Detective_Skin`、`Detective_Hair` | 保留 `CastDielectric`，省略 `_Ink`，不触发额外描边 |
| `Detective_Eye` | 保持 `_Eye` 结尾，启用湿润高光 |
| `Wardrobe_Jacket`、`Wardrobe_Trousers` | `Wardrobe_` 前缀进入 `WardrobeCloth`。正式人物接入时单独关闭 `toon_on`，降低衣物 `contour_strength`，用几何和布面掠射光表达折面 |

### 4. 导出与接入

源文件保存在 Godot 导入目录之外。制作首样时，在[角色资源目录](../../assets/characters/)下新建 `detective` 文件夹，将模型导出为 `detective.glb`，单骨架、同文件带动作，移除白模几何。以 Blender 的 `ACTIONS` 模式采样导出 GLB，经 Godot 编辑器导入为 PackedScene，保持名称后缀处理与[现有导入配置](../../assets/characters/animations/whitebox_controller_anims.glb.import)一致。

**已验证的路线。** 使用项目内 Blender 5.3.1 和 Godot 4.8 对原白模做一次导入、重导出、独立工程再导入。52 根骨骼名称与层级一致，绑定姿势下关节最大位置差约 0.002 mm，31 段动画名称及片长一致。编辑器导入后 `idle-loop` 为 `idle`，直接使用 `GLTFDocument` 解析时仍为 `idle-loop`。该验证只覆盖白模数据往返，正式网格变形与画面待首样制作后验收。

**接入首样时的检查。** 当前项目尚未接入正式人物，正式材质和姿势修正仍需按[制作说明](./character_cloth_motion.md)配置。

- [ProductionCast.attach_hero](../../gameplay/crossing/ProductionCast.gd) 固定加载 `WHITEBOX_SCENE`。增加 `detective` 到新 GLB 的映射，保留白模默认路径，核对返回的 `Skeleton3D`、`AnimationPlayer` 和材质分支。只换文件名或角色 ID 不能切换模型。
- [ShoulderPlayer3D](../../gameplay/player/ShoulderPlayer3D.gd) 在白模测试场中会强制换回白模。用独立验收场景，在玩家进入场景树前设置 `whitebox_mode=false` 元数据和 `hero_id="detective"`，显式开启 `allow_crouch` 与 `allow_controller_actions`。核实 `Visual` 的 `model_source`，保留原白模测试场不变。

### 5. 首样通过后再做居民

| 验收场景 | 通过条件 |
| --- | --- |
| 同帧无衣、叠加、成衣对照 | 第二节各组动作均通过。保留正侧背和最大受力帧对照，记录动作、帧号、承重侧和修正项。人体有错先返修母版，不能通过遮挡或裁面过关 |
| 中性光正侧背、暖灯、冷巷 | 比例图与模型眼线、下巴、鞋底一致。脸部明暗随转头稳定，后领、覆肩和工字褶在暗处仍能辨认 |
| 默认过肩、窄巷换肩、第一人称查看 | 用默认 1.35 m 和窄巷 1.05 m 臂长复核。头肩不遮交互目标，切第一人称时头发、眼球与衣领无悬浮残影 |
| 提灯、看表、抱箱、爬梯 | 指根贴合握点，袖口不吞手，表盘可读。抬臂时覆肩不脱离背部 |
| 跑、蹲、坐、翻越、上下楼 | 脚底不持续悬空或滑移，衣摆不穿大腿，膝肘不塌陷。动作跨段切换不跳回绑定姿势 |

通过后先做书生与码头工各一名，检验同一母版能否通过脸型、发型、体态和衣片变化区分人物。需要大幅改变四肢比例时单独校验步幅、脚底和握点，再扩展批量造型。

<details>
<summary>造型参考图的生成记录</summary>

使用内置 imagegen 生成。保留首版作服装与面部参考，尺寸由独立绘制的 SVG 给出。下为入选图的原始提示词。

```text
Use case: stylized-concept
Create a beautiful, precise, landscape 3:2 production character model sheet for an original 3D narrative mystery game set in an alternate 1922 Chinese port city. On plain warm ivory stock, left two thirds show three equally sized head-to-sole orthographic views, front, exact profile and straight back, aligned on a baseline. Stand relaxed, slight low A pose, separated arms, bare empty hands, feet apart, fully visible. The right third is devoted to a large, exquisitely modeled three-quarter portrait of the very same character showing the face, hair and collar; below this an isolated detail study of a cuff and fingers holding a small worn brass pocket watch. Generous clear spacing. No words, labels, logos, borders or numbers.
An observant young adult East Asian detective with a quiet androgynous elegance, lean but grounded, slightly oversized head (6.5 heads total), short ink-black side-parted hair grouped into sculpted locks with a single curved forelock, exposed ears and a clear nape, straight expressive brows, almond-shaped dark eyes with slightly heavy lids, angular cheekbones, subtle tiredness, composed intelligent expression. A distinctive hip-length dark petrol blue-green wool jacket with a low standing collar over a narrow visible ivory shirt band, asymmetric Chinese diagonal front closure with understated dark cord fastenings, fitted cuffs, two welt pockets. Across the BACK a very characteristic angular storm yoke forming a shallow downward point at the spine, ending above one center inverted box pleat. A tiny oxblood-red rectangular stitched tab centered immediately below the back collar. Pleated warm charcoal tapered trousers and worn dark chestnut lace-up ankle boots. No hat, no gloves, no cape, no bag, no strap, no gears, no fantasy elements. Keep all designs identical across views.
Render as a premium real-time 3D game character with softly stepped cel shadows, matte gouache color planes, restrained fine warm ink edges only on chosen contours, simplified but convincing facial anatomy, directional studio light, soft contact shadows under boots. Evoke a hand-colored lithographic portrait from an early Chinese illustrated periodical through restrained pigment and shape. Crisp sculptural volume, legible large folds, no photographic skin texture, no oversized anime eyes, no thick black outlines, no sketchy hatching, no clutter.
```

</details>

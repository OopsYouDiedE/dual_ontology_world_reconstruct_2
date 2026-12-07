# 人物｜一套写实 6.5 头身制作管线

正式大厅、出征伙伴和暗房留影共用 [Roster](../../gameplay/crossing/Roster.gd) → [ProductionCast](../../gameplay/crossing/ProductionCast.gd) → **主角 GLB + CastDielectric Toon**。角色 ID、职业、证词、招募和行动规则沿用原数据；旧编号小人、手办材质和 MPFB2 R-05 正装模型已退出运行与测试。


| 项目 | 约定 |
|---|---|
| 比例 | 中立直立、赤足。身高除以颏底到裸颅顶的高度为 **6.5**；发型、帽饰和鞋底不计。提交测量记录。统一缩放只改变身高。 |
| 造型与材质 | 依锁骨、肘、腰和膝重新安排衣片；发型、外套轮廓和主色承担远景辨识。按[正式美术](art.md)处理 Toon 明暗。 |
| 绑定与动作 | 同一骨架和播放协议统一站立、行走、跑步和短时操作。新增独立体型或坐姿时，核对脚底接地、手到交互点及衣领袖口穿插。 |
| 关卡接入 | 保留角色 ID；在营地招募和出征/折返回归中核对身份。所有最终导入的角色走同一个加载器，服装变体有自己的材质配方。 |

**例外：** 侦探的 MPFB2 重建版（`detective_mpfb.glb`，见[侦探重设计](detective-redesign.md)）按用户指定取 **7.5** 头身，颅顶口径，头高 23.3 cm。

正式人形只有主线角色（侦探、Hale、雀儿、卢西安、恶魔）的成衣 GLB，位于 `assets/characters/heroes/`，统一通过 `ProductionCast.attach_hero` 加载；侦探不再有回退模型。

沿途居民（16 名名册中的非主角）暂时没有身体模型：`Roster.attach` 返回 false，场景中仍保留带名牌、位置和台词数据的节点，不播放动画。等待新的居民管线接入。MPFB2 参数化人脸拟合正在 `tools/character_pipeline/` 中单独评估，尚未进入正式管线。

## 正式成衣贴合

四位角色沿用同一 Skeleton3D 和生产加载器。在导出资产上只对服装的被遮挡内层做渐变内收；需要跟随迈步的卢西安外套下摆补做局部权重过渡。外套静止造型、卷袖边、正面服装开口、挂件与贴图保持原样。最大顶点偏移是霍铎内搭的 15.23 mm。四个 GLB 的动作、骨架、表情形变、贴图数据保持原样，无运行时软体开销。

用 Blender BVH 在原有蒙皮动作上抽样对比；以每个动作 9 个样本的相关三角面交叠对数为几何指标（含原有接缝重叠，非屏幕可见穿模个数）：

| 角色 | 行走取样检查 |
|---|---|
| 侦探 | 外套与马甲侧片：1290 → 1080 |
| 霍铎 | 夹克与内搭：667 → 4 |
| 雀儿 | 外袖与内袖：289 → 32；裙下与袜面：5348 → 5126 |
| 卢西安 | 外衣与腰带：2927 → 1855；下摆与裤腿：411 → 281 |

验收先用 Godot Forward+ 跑 `res://tests/levels/expedition/production_cast_test.gd`；静站正反面、行走与互动的对照图输出到 `.runtime/toon-cast/`。弯腰等大幅度动作仍有局部交叠，后续可针对具体镜头补姿势矫正，避免为极端姿势放大日常服装轮廓。

## 角色网格检视与 MPFB2 脸型拟合（`tools/character_pipeline/`）

| 脚本 | 用途 |
|---|---|
| `compare_meshes.py` | 并排比较任意 GLB：面数、部件、骨骼、表情键、贴图、开放边与非流形边 |
| `meshkit.py` | 共用函数：按静止姿势蒙皮读取 GLB、正面高度场五官检测、拓扑统计、软件渲染 |
| `mpfb_face_fit.py` | 先在 Blender 4.2 + MPFB 2.0.18 中导出基础人体和 176 个脸型滑杆（`blender -b --python tools/character_pipeline/mpfb_face_fit.py -- export --gender 1.0 --out .runtime/mpfb/base_male.npz`，女性用 `--gender 0.0` 输出 `base_female.npz`），再用 `python -I tools/character_pipeline/mpfb_face_fit.py fit` 为四位主角求解滑杆权重；配方与对比图写到 `.runtime/mpfb_fit/<角色>/` |

拟合以主角的唇缝开口定位嘴部，用同一检测器找鼻尖、内眼角和下巴，然后迭代"匹配主角皮肤 → 有界最小二乘求滑杆 → 更新相似变换"。结果仅供评估，尚未接入运行时。

### 分区缝合与固定套装遮挡

新衣物重做时使用 [Blender 分区缝合与遮挡烘焙](../../tools/character_pipeline/README.md#分区缝合与内层遮挡烘焙blender)。衣身和袖管先独立绑骨，接缝只焊对应边；素体/内搭仅将经过各姿势覆盖检查的面列入裁切预览。工具已通过 Blender 几何夹具测试，正式四人的分片与覆盖包络需逐件制备、实机验收，再替换当前 GLB。

### 成衣重拓扑参考：真实纸样与原始网格

袖窿设计使用两类可核查的资料：

- **真实裁缝纸样：** W. D. F. Vincent 的 [《Vincent’s Systems of Cutting》，Overcoats 章](https://en.wikisource.org/wiki/Page:Vincent%27s_systems_of_cutting_all_kinds_of_tailor-made_garments.djvu/145)。扫描页 146–147 对照真实人体定位前后袖窿；[扫描页 151](https://en.wikisource.org/wiki/Page:Vincent%27s_systems_of_cutting_all_kinds_of_tailor-made_garments.djvu/151) 对照普通大衣袖（图 250）。用纸样确定各片连接关系、肘部转向和腋下余量；尺寸重新取自项目本人的骨架和体型。
- **可直接看布线的网格：** [MakeHuman 官方 CC0 系统包](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html)。已打开原始 OBJ，查看 `male_casualsuit05` 夹克、`male_elegantsuit01` 西装外套、`male_worksuit01` 工作装、`male_casualsuit06` 贴身短袖、`female_elegantsuit01` 女装上衣和 `female_casualsuit01` 女装短袖。前三种主要看袖根、袖筒与肘部，后几种用于比较窄腋窝和短袖收口。源 OBJ 保留四边面，参考图和下载物放 `.runtime/wardrobe_references/`，没有导入正式关卡。下载的 CharacterCreator 长外套是夹克加程序下摆的衍生样件，不作为历史版型依据。
- **可核对缝线关系的数据：** [ETH GarmentCode 的上衣装配代码](https://github.com/maria-korosteleva/GarmentCode/blob/d449629979028123a5c4dc9e732a2ec19b7fce31/assets/garment_programs/bodice.py#L265-L291) 配合 [实际裁片 JSON](https://github.com/maria-korosteleva/GarmentCode/blob/d449629979028123a5c4dc9e732a2ec19b7fce31/assets/Patterns/shirt_mean_specification.json)：前后衣身分别开出袖窿曲线，合起来与袖山连接；袖管另有自己的纵向缝线。上衣示例用于校对连接关系，大衣造型以裁缝纸样为准。

**侦探实机复盘。** 提灯姿势下，原版腰侧受到了前臂权重；一条腋腰附近的边从约 32 mm 拉到 100 mm。上一版沿合批网格切开大三角后，露出了袖根和腰侧的断边。该预览可以作为对照，不作为下一版的袖窿底网。四边面是便于重拓扑和编辑的源数据；游戏 GLB 的三角化本身并非故障，关键是腋下的边线要围绕正确的袖窿，衣身顶点不能跨到前臂的蒙皮区。

| 角色 | 下一版的实际裁片/网格边界 |
|---|---|
| 侦探 | 前身、后身及侧片接成闭合袖窿；每只袖做上袖与下袖，中间按肘部弯曲布线。领口、门襟、袋盖和长下摆保留原造型；里层马甲保留独立。 |
| 霍铎 | 工装外套按前后片和袖管做，卷袖是独立的翻折边环，外套和背带裤/胸兜分别绑定。 |
| 雀儿 | 参照女装上衣的袖根做窄袖窿；裙摆、袖内层和围巾各自维护，不靠整体外扩腾空间。 |
| 卢西安 | 合体外套建立独立的闭合袖窿；披肩单独从肩部附着，外套、腰带和披肩使用彼此独立的权重和遮挡条件。 |

侦探先做一件样衣：从项目角色骨架上重建**闭合袖窿和完整的袖管**，并把小臂权重隔离在袖管；以实机垂臂、提灯、拾物、行走的正/斜侧/背面检查。不允许在腋下出现非设计开边、残片或腰侧被袖口牵动。样衣通过再套用同样的检验给其余三人；内层遮挡烘焙在外套结构通过后执行。

更多实物、大衣纸样和异形衣物的固定边、活动边与开口设计，见 [大衣与特殊服装结构参考](outerwear-structure.md)。

# 人物｜一套写实 6.5 头身制作管线

正式大厅、出征伙伴和暗房留影共用 [Roster](../../gameplay/crossing/Roster.gd) → [ProductionCast](../../gameplay/crossing/ProductionCast.gd) → **主角 GLB + CastDielectric Toon**。角色 ID、职业、证词、招募和行动规则沿用原数据；旧编号小人、手办材质和 MPFB2 R-05 正装模型已退出运行与测试。


| 项目 | 约定 |
|---|---|
| 比例 | 中立直立、赤足。身高除以颏底到裸颅顶的高度为 **6.5**；发型、帽饰和鞋底不计。提交测量记录。统一缩放只改变身高。 |
| 造型与材质 | 依锁骨、肘、腰和膝重新安排衣片；发型、外套轮廓和主色承担远景辨识。按[正式美术](art.md)处理 Toon 明暗。 |
| 绑定与动作 | 同一骨架和播放协议统一站立、行走、跑步和短时操作。新增独立体型或坐姿时，核对脚底接地、手到交互点及衣领袖口穿插。 |
| 关卡接入 | 保留角色 ID；在营地招募和出征/折返回归中核对身份。所有最终导入的角色走同一个加载器，服装变体有自己的材质配方。 |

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

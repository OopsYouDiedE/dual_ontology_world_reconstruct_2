# 侦探首样 · 动作与衣褶制作

配合[人物建模定案 V2](./character_modeling.md)使用。先做一件能随双臂改变形状的厚呢短衣，以空手、抱箱和放下三个时刻判断人物能否融入石梯街。

![同一件衣服的放松和负重状态](./detective_cloth_target.png)

这是美术目标图。左图看领口怎样离开脖颈，右图看覆肩下的阴影、打开的背褶与受压的袖子。图中手指和箱底只表达托举意图，握点按实际道具校准。

## 画面依据

在相邻工作区 `learn_rebuilt` 对照了以下原件。采用石梯街的视觉风格，九龙走廊用于检验同一角色在暗处是否仍然清楚。

| 原件 | 观察 | 人物上的取舍 |
| --- | --- | --- |
| `hill1915_kumotori_video/frames_plan_b/frame_0045.png` | 连桥的黑铁边、木板厚度和砖墙分层在逆光下仍清晰。暖灯照亮朝下的木面 | 冷青上衣对暖砖木，袖口翻边、覆肩下沿和下摆做出厚度。面部平滑过渡，头发按大束分面 |
| `kowloon_walled_city_fullscale/v5/renders/31.png` 和 `work/occupied_frames/kwc_0600.png` | 水槽旁的挂布靠几道实际起伏在侧光里显形，暗部高频纹理容易消失 | 主褶必须改变轮廓或投影。次褶顺着主褶消退，织纹只在近距离出现。挂布等距的竖褶不搬到关节上 |
| `multigravity_kowloon_v4/mod_10_inhabitants_steam/build_mod_10.py` | 远景人物用少量截面、帽形和动作表现职业与重力 | 延续概括体块的方式，近景额外给脸、手和活动裁片足够面数。避免把远景六边形裤腿直接放大 |

**验收方法**　同一台相机下，先给人物统一灰材质，在移动侧光里看领、肩、肘和背褶，再开贴图。关掉贴图就消失的大褶需要补几何。脸上每一小块多边形都跳光则需调整法线与转折。

## 从布料到网格

**试衣前提。** 先通过[人体母版的静态与动态解剖检查](./character_modeling.md)。从已修形的同一人体生成布料碰撞代理，保留肩峰、肩胛、胸廓、臀髋和屈膝时的主要体积变化。逐帧叠看人体、代理、衣片。人体有误先修人体，代理偏离先修代理，最后才调衣片余量、碰撞与褶皱。薄衣能传达局部起伏，厚呢主要通过接触、撑起和拉力方向表现底下的身体。

**选缩绒厚呢短上衣，配中厚斜纹棉裤。** 上衣的挺度集中在有衬的地方。手臂放松时，肩峰到袖山有连续弧面，袖管中间留出空气，衣摆能从髋部稍微撑开。领子即使离开颈部也能自立。松开双手后，背褶应收拢，肘窝留少量穿着造成的余褶。

1. **做纸样。** 在 Blender 建前后片、两片袖、后覆肩、工字褶、领座和袖口。袖子预留轻微前弯，肩胛的活动量藏在工字褶里。用缝合边组织裁片，先试静立和向前抱合。若手抬起就把整件外套拖上去，先修袖窿、袖山和后背余量。
2. **试布。** 用相同尺寸、网格密度和重力比较样布。固定上沿，自垂，再从下方推起一角并释放。先调抗拉，让衣长和袖长稳定，再调剪切使斜向受力能让位，最后调抗弯与阻尼，找到宽折、有限回弹的状态。重力方向只在稳定后切换。抗弯越高通常越倾向于宽大的褶。见 [Blender 布料物理参数](https://docs.blender.org/manual/en/latest/physics/cloth/settings/physical_properties.html)。
3. **分区。** 领座、门襟、袖口用双层或等效衬布提高抗弯，覆肩下沿保留窄暗缝。大身和袖管保持中等抗弯，肘窝与腋下靠余量折叠，膝盖正面留展平空间。衬衫更软，露出的袖边也不能越过手掌。用同一屈肘动作比较材料，避免只靠颜色区分呢与棉。
4. **离线模拟与整理。** 用平滑身体代理、箱体和衣片自碰撞试姿，从无交叠的初态缓慢进入动作。先修起始相交与裁片余量，再调碰撞间距及子步。间距过大会让衣服悬空。参考 [Blender 碰撞与烘焙](https://docs.blender.org/manual/en/5.3/physics/cloth/settings/collisions.html)。模拟提供形体参考，去掉抖动、重复碎褶和偶然夹折。
5. **手工重拓扑。** 人体四边面沿肌肉与关节走线，衣服另建网格，沿裁片、褶峰、褶谷与消失方向留线。领、肩和下摆在有可见厚度的地方做回边。把主褶放进几何，把细绒和缝线留给贴图。冻结顶点次序和三角化方式后再制作形变键。各姿势以同一张网格回到绑定空间，减去已有蒙皮造成的变形，仅保存修正差量，防止二次弯曲。

## 让动作和衣服一起受力

商业工具各解决一个环节。[Epic 动画样例](https://dev.epicgames.com/documentation/unreal-engine/game-animation-sample-project-in-unreal-engine)根据姿势和轨迹选取已有动画，[Cascadeur 的支点工具](https://cascadeur.com/help/tools/physics_tools/fulcrum_points)可以识别或手动指定接触支点。[衣物碰撞](https://dev.epicgames.com/documentation/unreal-engine/clothing-tool-in-unreal-engine---properties-reference?lang=en-US)需要配置碰撞代理与自碰撞。[Epic 的衣物学习形变模型](https://dev.epicgames.com/documentation/en-us/unreal-engine/ml-deformer-framework-in-unreal-engine)也有训练和适用范围。首样沿用 Godot 动画混合，专门补足搬运起落、握持与负重过渡。先用姿势修正覆盖可重复的动作，不要求全衣实时解算。

| 时刻 | 身体与接触 | 应当出现的布面变化 |
| --- | --- | --- |
| 靠近、预备 | 脚先站定，髋膝屈曲，肩胛前移。双手接触后，箱子才离开支撑面 | 背中褶开始张开，肩胛间拉平，腹前衣摆受挤，裤膝前侧展开，膝窝聚褶 |
| 托起、持稳 | 箱子靠身，腿髋伸展带动躯干和箱子一起升起。重箱起步更慢，稳定站立时看人与箱的合成重心投影是否落在双脚支撑区 | 肘外弧长而顺，肘内侧压出两三道深浅不一的楔形褶，袖口仍成圈。肩背出现斜拉面，覆肩下缘仍能投影 |
| 负重迈步 | 换支撑脚时骨盆随步转移，双手相对箱体保持稳定。楼梯以踩中的踏面和实际负重腿为准 | 抬腿侧衣摆被顶开，落腿后才回落。两条裤腿的褶皱随各自膝角变化 |
| 放下、离手 | 箱体接触台面后卸力，手离开，肩背放松。做轻、重两版比较动作时序 | 袖肘压褶减弱，背褶回收，厚呢短摆只做小幅滞后。停住时领口和袖口不能颤动 |

**接触策略。** 现有 [CarryHandPose3D](../../gameplay/player/CarryHandPose3D.gd) 使用箱宽与中心算双侧掌点，适用于夹持。图示重箱另设左右下缘托点和掌向，按道具局部坐标锁定。先把躯干和箱子移到手臂可达范围，再解肘腕与手指。推车另用把手支点，脚向后蹬、躯干向前倾，不能沿用托箱的后移配重。以上为制作要求，尚未修改控制器。

## 白模采样与运行时约束

使用 Godot 4.8 直接播放原 GLB 导入的 31 段动画，按每秒 30 次从第 0 帧采至片尾前，记录左右肘膝共 124 行。[查看完整数据](./cloth_pose_samples.csv)。只测原片，未叠加脚部、持物或爬梯 IK。下表角度单位为度，取各自区间。

| 样姿 | 关节 | 肢段弯曲角 | 驱动器 swing | 用途 |
| --- | --- | --- | --- | --- |
| push | 左肘 | 15.1–16.1 | 9.1–9.7 | 展开袖管，消退压褶 |
| idle | 左肘 | 42.4–47.0 | 26.3–30.6 | 常态余褶 |
| walk_carry | 左肘 | 68.6–71.6 | 53.1–56.3 | 搬运中度折叠 |
| run | 左肘 | 92.6–107.0 | 75.9–96.2 | 快速反复屈肘 |
| roll | 左肘 | 40.1–150.1 | 26.2–149.4 | 袖管极限挤压 |
| crouch_idle | 右膝 | 134.8–135.5 | 128.2–128.8 | 静态深蹲与裤腰 |
| slide_exit | 左膝 | 51.1–156.5 | 44.5–149.9 | 极限膝弯与衣摆 |

**两套角度不能互填。** 弯曲角取上臂到前臂、前臂到腕两段同向骨向量的夹角，腿部同理，伸直为 0°。驱动角取绑定局部旋转的逆乘当前局部旋转，用 [CorrectivePoseDriver3D](../../framework/rendering/actors/CorrectivePoseDriver3D.gd) 以局部 +Y 分解出 swing。两者峰值可能不在同一帧。先按上表选样姿，装配后用最终姿态重新标定。

- **肘膝。** 左右独立。首轮在肘 swing 约 30°、55°、95°、145° 和膝约 20°、75°、125°、150°取样，分别修形。现有驱动器按单骨角度渐变，采用不同名字的递进差量键，后一级只添加前一级缺少的变化。同名键多条写入会互相覆盖。
- **背褶与衣摆。** 背褶随两上臂相对胸廓的前伸共同打开，另用抬臂方向区分前抱和外展。下摆随同侧屈髋和躯干弯曲修正。需要组合驱动。后续再给自由摆端加有限摆动与腿部碰撞，换重力或传送时重置惯性。领、门襟、袖口保持结构稳定。
- **执行顺序。** 基础动作与负重姿态 → 手脚接触和爬梯求解 → 扭转与局部摆动 → 衣褶修正。核对 [CharacterRig](../../gameplay/crossing/CharacterRig.gd) 和 [ShoulderPlayer3D](../../gameplay/player/ShoulderPlayer3D.gd) 的实际子节点顺序。爬梯修改器按需追加，有排在修正器之后的风险。缺失的形变键会被跳过，要检查每个键的实际绑定和权重。
- **光照。** [ProductionCast](../../gameplay/crossing/ProductionCast.gd) 当前会开启分阶着色。首样单独设 `toon_on=false`，布面 `contour_strength` 先试 0.08，厚呢粗糙度试 0.8–0.9。保持贴图细节克制，侧光下能看到褶谷、回边和接触阴影即可。均为试制起点。

**验收边界。** 同时看正侧背、常用过肩和换肩视角。以正常速度和逐帧检查起落、急停转身、楼梯、爬梯、深蹲、滑步退出、翻滚和切重力。检查颈领、腋窝、肘窝、手腕、腹部与箱体、髋腿和下摆。验收动作中不得出现可见穿插、掌点漂移、支撑脚滑动、褶面翻转或突然弹跳。只裁去始终不可见的内层体面，衣片自交和道具穿插单独处理。现阶段只验证了原动画角度，成衣需在正式网格上复验。

<details>
<summary>场景对照图生成记录</summary>

内置 imagegen，以侦探首版造型、石梯街第 45 帧和九龙走廊 31 号图依次作参考。

```text
Create one wide landscape 3:2 two-panel game art direction image, two equal adjacent views, no text, no border, no labels, no inset. Image 1 is the identity and costume of the same young adult Chinese detective in both views, preserve his distinctive side parted short black hair, deep petrol wool Chinese jacket with a pointed back shoulder yoke, tiny oxblood rectangle under the back collar, inverted pleat, structured stand collar, narrow button cuffs and pleated brown pants. Image 2 and 3 are references for the actual game world's rendered stylization, physical lighting, materials and bevels. Both panels are set in the SAME brick and wood steep alley from image 2, same camera, same character, same size, same raking light. Reconstruct the scenes as convincing, slightly faceted hand-modeled 3D game engine renders, NOT a drawing. Strong simple shapes, soft bevels, clear shadow contact with light catching the top of folds. Mid-poly sculpted hair clumps, subtle painterly color variation in physical materials, no ink lines or paper effect. Restrained daylight with amber lantern side light and cool sky fill. No new readable signs.
A very clear A/B demonstration of cloth under load. Both views: camera a little behind him from his left rear three-quarter side, slightly more side than back, looking toward his partial profile facing right. Frame from hair down to knees, jacket dominates. Left panel: relaxed standing, shoulders resting, nearest arm hanging nearly straight, hands empty. The jacket is impeccably tailored thick heavy fulled wool that bridges air gaps: the collar stands up independently, yoke has a distinct raised edge and casts a thin shadow, the back box pleat is closed, generous sleeves with one or two sculptural resting folds, structured crisp cuffs, lightly flared hem stands away from hips. Right panel: he has just lifted a substantial plain wooden crate and now carries it close against his lower chest, both hands under its bottom edges, elbow deeply bent about ninety degrees, shoulders brought forward, knees softened, hips counterbalance the weight, hands making plausible contact. His back box pleat opens and upper back pulls broad and taut, yoke stays structured. Show the nearest sleeve prominently: smooth tension over the OUTSIDE of the bent elbow, 2 or 3 wedge-shaped compression folds inside the elbow crease, diagonal tension from armhole toward back, same rigid cuff as first panel. The wool holds its shape rather than bunching into shiny creases. No backpacks, no extra straps, no cape, no rubber, no skin tight spandex, no crumpled paper or random wrinkles. The detective and the environment must look like they were made by the same 3D modeling team.
```

</details>
